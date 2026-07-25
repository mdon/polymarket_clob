defmodule PolymarketClob.API.OrdersTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.API.Orders
  alias PolymarketClob.Auth.L2
  alias PolymarketClob.{Client, Error}

  setup do
    fixture = load_fixture!("l2_hmac.json")
    auth_fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: auth_fixture["private_key"],
        api_key: fixture["api_key"],
        api_secret: fixture["api_secret"],
        api_passphrase: fixture["api_passphrase"]
      )

    %{client: client, fixture: fixture}
  end

  test "post_order sends exact JSON body bytes and signs POST /order", %{
    client: client,
    fixture: fixture
  } do
    signed_order = %{"maker" => "0xabc", "signature" => "0xsig", "tokenId" => "123"}
    expected_body = ~s({"maker":"0xabc","signature":"0xsig","tokenId":"123"})

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "POST", "/order", raw_body)

      assert conn.method == "POST"
      assert conn.request_path == "/order"
      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]
      assert Plug.Conn.get_req_header(conn, "poly_address") == [client.address]
      assert Plug.Conn.get_req_header(conn, "poly_api_key") == [fixture["api_key"]]
      assert Plug.Conn.get_req_header(conn, "poly_passphrase") == [fixture["api_passphrase"]]
      assert Plug.Conn.get_req_header(conn, "poly_timestamp") == [fixture["timestamp"]]
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{success: true, orderID: "order-1"})
    end

    assert Orders.post_order(client, signed_order,
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"orderID" => "order-1", "success" => true}}
  end

  test "post_orders sends exact JSON body bytes and signs POST /orders", %{
    client: client,
    fixture: fixture
  } do
    signed_orders = [
      %{"maker" => "0xabc", "signature" => "0xsig1", "tokenId" => "123"},
      %{"maker" => "0xdef", "signature" => "0xsig2", "tokenId" => "456"}
    ]

    expected_body =
      ~s([{"maker":"0xabc","signature":"0xsig1","tokenId":"123"},{"maker":"0xdef","signature":"0xsig2","tokenId":"456"}])

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "POST", "/orders", raw_body)

      assert conn.method == "POST"
      assert conn.request_path == "/orders"
      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, [%{success: true, orderID: "order-1"}])
    end

    assert Orders.post_orders(client, signed_orders,
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, [%{"orderID" => "order-1", "success" => true}]}
  end

  test "post_order preserves normalized HTTP errors", %{client: client, fixture: fixture} do
    plug = fn conn ->
      assert conn.request_path == "/order"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "invalid order"}))
    end

    assert {:error,
            %Error{
              reason: :http_error,
              status: 400,
              message: "invalid order",
              request_path: "/order"
            }} =
             Orders.post_order(client, %{"maker" => "0xabc"},
               timestamp: fixture["timestamp"],
               plug: plug
             )
  end

  test "post_order does not retry by default", %{client: client, fixture: fixture} do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))
      Plug.Conn.send_resp(conn, 500, "temporary")
    end

    assert {:error, %Error{reason: :http_error, status: 500}} =
             Orders.post_order(client, %{"maker" => "0xabc"},
               timestamp: fixture["timestamp"],
               plug: plug
             )

    assert Agent.get(counter, & &1) == 1
  end

  test "cancel_order sends Python parity body bytes and signs DELETE /order", %{
    client: client,
    fixture: fixture
  } do
    expected_body = ~s({"orderID":"0xorder1"})

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "DELETE", "/order", raw_body)

      assert conn.method == "DELETE"
      assert conn.request_path == "/order"
      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{canceled: ["0xorder1"]})
    end

    assert Orders.cancel_order(client, "0xorder1",
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"canceled" => ["0xorder1"]}}
  end

  test "cancel_orders sends order ID list body and signs DELETE /orders", %{
    client: client,
    fixture: fixture
  } do
    expected_body = ~s(["0xorder1","0xorder2"])

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "DELETE", "/orders", raw_body)

      assert conn.method == "DELETE"
      assert conn.request_path == "/orders"
      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{canceled: ["0xorder1", "0xorder2"]})
    end

    assert Orders.cancel_orders(client, ["0xorder1", "0xorder2"],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"canceled" => ["0xorder1", "0xorder2"]}}
  end

  test "cancel_all signs DELETE /cancel-all without a body", %{client: client, fixture: fixture} do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "DELETE", "/cancel-all")

      assert conn.method == "DELETE"
      assert conn.request_path == "/cancel-all"
      assert Req.Test.raw_body(conn) == ""
      assert Plug.Conn.get_req_header(conn, "content-type") == []
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{canceled: true})
    end

    assert Orders.cancel_all(client, timestamp: fixture["timestamp"], plug: plug) ==
             {:ok, %{"canceled" => true}}
  end

  test "cancel_market_orders preserves Python body field order and signs DELETE path", %{
    client: client,
    fixture: fixture
  } do
    expected_body = ~s({"market":"0xcondition","asset_id":"123"})

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(
          fixture["api_secret"],
          fixture["timestamp"],
          "DELETE",
          "/cancel-market-orders",
          raw_body
        )

      assert conn.method == "DELETE"
      assert conn.request_path == "/cancel-market-orders"
      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{canceled: ["0xorder1"]})
    end

    assert Orders.cancel_market_orders(
             client,
             [market: "0xcondition", asset_id: "123"],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"canceled" => ["0xorder1"]}}
  end

  test "cancel_market_orders accepts a single keyword filter without crashing", %{
    client: client,
    fixture: fixture
  } do
    # Previously raised FunctionClauseError: the string-key fallback was applied
    # to keyword lists, and Keyword.get/2 rejects a string key.
    expected_body = ~s({"asset_id":"123"})

    plug = fn conn ->
      raw_body = Req.Test.raw_body(conn)

      expected_signature =
        L2.sign(
          fixture["api_secret"],
          fixture["timestamp"],
          "DELETE",
          "/cancel-market-orders",
          raw_body
        )

      assert raw_body == expected_body
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{canceled: []})
    end

    assert Orders.cancel_market_orders(
             client,
             [asset_id: "123"],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"canceled" => []}}
  end

  test "cancel_order preserves normalized HTTP errors", %{client: client, fixture: fixture} do
    plug = fn conn ->
      assert conn.request_path == "/order"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(404, Jason.encode!(%{error: "order not found"}))
    end

    assert {:error,
            %Error{
              reason: :http_error,
              status: 404,
              message: "order not found",
              request_path: "/order"
            }} =
             Orders.cancel_order(client, "0xmissing",
               timestamp: fixture["timestamp"],
               plug: plug
             )
  end

  test "cancel_order does not retry by default", %{client: client, fixture: fixture} do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))
      Plug.Conn.send_resp(conn, 500, "temporary")
    end

    assert {:error, %Error{reason: :http_error, status: 500}} =
             Orders.cancel_order(client, "0xorder1",
               timestamp: fixture["timestamp"],
               plug: plug
             )

    assert Agent.get(counter, & &1) == 1
  end
end
