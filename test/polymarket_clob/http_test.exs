defmodule PolymarketClob.HTTPTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.{Client, Error, HTTP}
  alias PolymarketClob.Auth.L2

  test "public_request uses configurable host and decodes JSON responses" do
    plug = fn conn ->
      assert conn.host == "example.test"
      assert conn.request_path == "/book"
      Req.Test.json(conn, %{ok: true})
    end

    assert HTTP.public_request(:get, "/book", host: "https://example.test", plug: plug) ==
             {:ok, %{"ok" => true}}
  end

  test "public_request appends query params to the request URL" do
    plug = fn conn ->
      assert conn.request_path == "/book"
      assert conn.query_string == "token_id=abc&side=BUY"
      assert conn.query_params == %{"side" => "BUY", "token_id" => "abc"}

      Req.Test.json(conn, %{ok: true})
    end

    assert HTTP.public_request(:get, "/book",
             params: [token_id: "abc", side: "BUY"],
             plug: plug
           ) == {:ok, %{"ok" => true}}
  end

  test "public_request appends params to an existing query string" do
    plug = fn conn ->
      assert conn.request_path == "/markets"
      assert conn.query_string == "closed=false&limit=20"
      assert conn.query_params == %{"closed" => "false", "limit" => "20"}

      Req.Test.json(conn, %{ok: true})
    end

    assert HTTP.public_request(:get, "/markets?closed=false",
             params: [limit: 20],
             plug: plug
           ) == {:ok, %{"ok" => true}}
  end

  test "public_request encodes JSON body bytes explicitly" do
    plug = fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/echo"
      assert Req.Test.raw_body(conn) == ~s({"alpha":1,"beta":"two"})
      assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]

      Req.Test.json(conn, %{received: true})
    end

    assert HTTP.public_request(:post, "/echo",
             body: %{"alpha" => 1, "beta" => "two"},
             plug: plug
           ) == {:ok, %{"received" => true}}
  end

  test "private_request injects L2 headers and signs the exact JSON body bytes" do
    fixture = load_fixture!("l2_hmac.json")
    auth_fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: auth_fixture["private_key"],
        api_key: fixture["api_key"],
        api_secret: fixture["api_secret"],
        api_passphrase: fixture["api_passphrase"]
      )

    body = %{"order" => %{"tokenId" => "123", "side" => "BUY"}, "orderType" => "GTC"}
    encoded_body = HTTP.encode_body(body)

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "POST", "/order", raw_body)

      assert raw_body == encoded_body
      assert Plug.Conn.get_req_header(conn, "poly_address") == [client.address]
      assert Plug.Conn.get_req_header(conn, "poly_api_key") == [fixture["api_key"]]
      assert Plug.Conn.get_req_header(conn, "poly_passphrase") == [fixture["api_passphrase"]]
      assert Plug.Conn.get_req_header(conn, "poly_timestamp") == [fixture["timestamp"]]
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{ok: true})
    end

    assert HTTP.private_request(client, :post, "/order",
             body: body,
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"ok" => true}}
  end

  test "private_request sends query params but signs the base path by default" do
    fixture = load_fixture!("l2_hmac.json")
    auth_fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: auth_fixture["private_key"],
        api_key: fixture["api_key"],
        api_secret: fixture["api_secret"],
        api_passphrase: fixture["api_passphrase"]
      )

    plug = fn conn ->
      signed_path = "/orders"

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", signed_path)

      assert conn.request_path == "/orders"
      assert conn.query_string == "market=abc&limit=20"
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{ok: true})
    end

    assert HTTP.private_request(client, :get, "/orders",
             params: [market: "abc", limit: 20],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"ok" => true}}
  end

  test "private_request does not follow redirects so POLY_* auth headers cannot leak" do
    fixture = load_fixture!("l2_hmac.json")
    auth_fixture = load_fixture!("clob_auth.json")
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    client =
      Client.new(
        private_key: auth_fixture["private_key"],
        api_key: fixture["api_key"],
        api_secret: fixture["api_secret"],
        api_passphrase: fixture["api_passphrase"]
      )

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))

      conn
      |> Plug.Conn.put_resp_header("location", "https://evil.test/steal")
      |> Plug.Conn.send_resp(302, "")
    end

    # The 302 is surfaced as-is (an http_error), NOT transparently followed to
    # the redirect target — the request is made exactly once.
    assert {:error, %Error{reason: :http_error, status: 302}} =
             HTTP.private_request(client, :get, "/orders",
               timestamp: fixture["timestamp"],
               plug: plug
             )

    assert Agent.get(counter, & &1) == 1
  end

  test "public_request still follows redirects" do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      count = Agent.get_and_update(counter, &{&1 + 1, &1 + 1})

      if count == 1 do
        conn
        |> Plug.Conn.put_resp_header("location", "/final")
        |> Plug.Conn.send_resp(302, "")
      else
        assert conn.request_path == "/final"
        Req.Test.json(conn, %{ok: true})
      end
    end

    assert HTTP.public_request(:get, "/start", plug: plug, retry: false) ==
             {:ok, %{"ok" => true}}

    assert Agent.get(counter, & &1) == 2
  end

  test "private_request rejects clients without complete API credentials" do
    auth_fixture = load_fixture!("clob_auth.json")
    client = Client.new(private_key: auth_fixture["private_key"])

    assert {:error, %Error{reason: :auth_error, request_path: "/orders"}} =
             HTTP.private_request(client, :get, "/orders")
  end

  test "normalizes non-2xx JSON errors" do
    plug = fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "bad request"}))
    end

    assert {:error,
            %Error{
              reason: :http_error,
              status: 400,
              message: "bad request",
              body: %{"error" => "bad request"},
              request_path: "/bad"
            }} = HTTP.public_request(:get, "/bad", plug: plug, retry: false)
  end

  test "normalizes a JSON body that does not parse as a decode error" do
    plug = fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(200, ~s({"truncated": ))
    end

    assert {:error, %Error{reason: :decode_error, request_path: "/broken"}} =
             HTTP.public_request(:get, "/broken", plug: plug, retry: false)
  end

  # The locked Req (0.7) decodes with Jason, so the test above never yields
  # Req 0.8's %JSON.DecodeError{}; feed both structs to normalize/2 directly.
  test "normalize/2 maps Jason's and Elixir's JSON decode errors to :decode_error" do
    for error <- [
          %JSON.DecodeError{message: "unexpected end of JSON binary", offset: 14, data: ""},
          %Jason.DecodeError{position: 14, token: nil, data: ~s({"truncated": )}
        ] do
      assert {:error, %Error{reason: :decode_error, request_path: "/broken", message: message}} =
               HTTP.normalize({:error, error}, "/broken")

      assert message == Exception.message(error)
    end
  end

  test "normalizes transport errors" do
    plug = fn conn ->
      Req.Test.transport_error(conn, :timeout)
    end

    assert {:error, %Error{reason: :transport_error, message: message, request_path: "/timeout"}} =
             HTTP.public_request(:get, "/timeout", plug: plug, retry: false)

    assert message =~ "timeout"
  end

  test "public GET retries transient failures by default" do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      count = Agent.get_and_update(counter, &{&1 + 1, &1 + 1})

      if count == 1 do
        Plug.Conn.send_resp(conn, 500, "temporary")
      else
        Req.Test.json(conn, %{ok: true})
      end
    end

    assert HTTP.public_request(:get, "/retry", plug: plug) == {:ok, %{"ok" => true}}
    assert Agent.get(counter, & &1) == 2
  end

  test "private POST does not retry by default" do
    fixture = load_fixture!("l2_hmac.json")
    auth_fixture = load_fixture!("clob_auth.json")
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    client =
      Client.new(
        private_key: auth_fixture["private_key"],
        api_key: fixture["api_key"],
        api_secret: fixture["api_secret"],
        api_passphrase: fixture["api_passphrase"]
      )

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))
      Plug.Conn.send_resp(conn, 500, "temporary")
    end

    assert {:error, %Error{reason: :http_error, status: 500}} =
             HTTP.private_request(client, :post, "/order",
               body: %{"order" => %{}},
               timestamp: fixture["timestamp"],
               plug: plug
             )

    assert Agent.get(counter, & &1) == 1
  end
end
