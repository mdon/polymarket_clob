defmodule PolymarketClob.API.AccountTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.API.Account
  alias PolymarketClob.{Client, Error}
  alias PolymarketClob.Auth.L2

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

  test "get_balance_allowance includes signature_type and optional params", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/balance-allowance")

      assert conn.method == "GET"
      assert conn.request_path == "/balance-allowance"

      assert conn.query_params == %{
               "asset_type" => "CONDITIONAL",
               "signature_type" => "2",
               "token_id" => "token-123"
             }

      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{balance: "10.0", allowance: "20.0"})
    end

    assert Account.get_balance_allowance(
             client,
             [asset_type: "CONDITIONAL", token_id: "token-123"],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"allowance" => "20.0", "balance" => "10.0"}}
  end

  test "update_balance_allowance mirrors Python GET write query and signs base path", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/balance-allowance/update")

      assert conn.method == "GET"
      assert conn.request_path == "/balance-allowance/update"
      assert Req.Test.raw_body(conn) == ""

      assert conn.query_params == %{
               "asset_type" => "CONDITIONAL",
               "signature_type" => "2",
               "token_id" => "token-123"
             }

      assert Plug.Conn.get_req_header(conn, "content-type") == []
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{updated: true})
    end

    assert Account.update_balance_allowance(
             client,
             [asset_type: "CONDITIONAL", token_id: "token-123"],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"updated" => true}}
  end

  test "get_open_orders forwards read filters and signs base endpoint path", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/data/orders")

      assert conn.method == "GET"
      assert conn.request_path == "/data/orders"

      assert conn.query_params == %{
               "asset_id" => "asset-1",
               "market" => "market-1",
               "next_cursor" => "MA=="
             }

      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{data: [], next_cursor: "LTE="})
    end

    assert Account.get_open_orders(
             client,
             [market: "market-1", asset_id: "asset-1", next_cursor: "MA=="],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"data" => [], "next_cursor" => "LTE="}}
  end

  test "get_order uses order id path segment", %{client: client, fixture: fixture} do
    plug = fn conn ->
      signed_path = "/data/order/order-123"

      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", signed_path)

      assert conn.method == "GET"
      assert conn.request_path == "/data/order/order-123"
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{id: "order-123"})
    end

    assert Account.get_order(client, "order-123", timestamp: fixture["timestamp"], plug: plug) ==
             {:ok, %{"id" => "order-123"}}
  end

  test "get_trades forwards read filters", %{client: client, fixture: fixture} do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/data/trades")

      assert conn.method == "GET"
      assert conn.request_path == "/data/trades"
      assert conn.query_params == %{"after" => "100", "before" => "200", "market" => "market-1"}
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{data: [%{id: "trade-1"}]})
    end

    assert Account.get_trades(
             client,
             [market: "market-1", after: 100, before: 200],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"data" => [%{"id" => "trade-1"}]}}
  end

  test "get_notifications sends signature_type query but signs base endpoint path", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/notifications")

      assert conn.method == "GET"
      assert conn.request_path == "/notifications"
      assert conn.query_params == %{"signature_type" => "2"}
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, [%{id: "notification-1"}])
    end

    assert Account.get_notifications(client, timestamp: fixture["timestamp"], plug: plug) ==
             {:ok, [%{"id" => "notification-1"}]}
  end

  test "drop_notifications sends comma-joined ids query and signs base endpoint path", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      expected_signature =
        L2.sign(fixture["api_secret"], fixture["timestamp"], "DELETE", "/notifications")

      assert conn.method == "DELETE"
      assert conn.request_path == "/notifications"
      assert conn.query_string == "ids=notification-1%2Cnotification-2"
      assert conn.query_params == %{"ids" => "notification-1,notification-2"}
      assert Req.Test.raw_body(conn) == ""
      assert Plug.Conn.get_req_header(conn, "content-type") == []
      assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

      Req.Test.json(conn, %{deleted: true})
    end

    assert Account.drop_notifications(
             client,
             [ids: ["notification-1", "notification-2"]],
             timestamp: fixture["timestamp"],
             plug: plug
           ) == {:ok, %{"deleted" => true}}
  end

  test "private endpoint wrappers preserve HTTP error normalization", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      assert conn.request_path == "/auth/api-keys"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(401, Jason.encode!(%{error: "unauthorized"}))
    end

    assert {:error, %Error{reason: :http_error, status: 401, message: "unauthorized"}} =
             Account.get_api_keys(client,
               timestamp: fixture["timestamp"],
               plug: plug,
               retry: false
             )
  end

  test "allowance write wrapper preserves HTTP error normalization", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      assert conn.request_path == "/balance-allowance/update"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "allowance update failed"}))
    end

    assert {:error,
            %Error{
              reason: :http_error,
              status: 400,
              message: "allowance update failed",
              request_path: "/balance-allowance/update?signature_type=2"
            }} =
             Account.update_balance_allowance(client, [],
               timestamp: fixture["timestamp"],
               plug: plug,
               retry: false
             )
  end

  test "drop_notifications preserves HTTP error normalization", %{
    client: client,
    fixture: fixture
  } do
    plug = fn conn ->
      assert conn.request_path == "/notifications"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "drop failed"}))
    end

    assert {:error,
            %Error{
              reason: :http_error,
              status: 400,
              message: "drop failed",
              request_path: "/notifications?ids=notification-1"
            }} =
             Account.drop_notifications(client, [ids: ["notification-1"]],
               timestamp: fixture["timestamp"],
               plug: plug
             )
  end

  test "drop_notifications does not retry by default", %{client: client, fixture: fixture} do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))
      Plug.Conn.send_resp(conn, 500, "temporary")
    end

    assert {:error, %Error{reason: :http_error, status: 500}} =
             Account.drop_notifications(client, [ids: ["notification-1"]],
               timestamp: fixture["timestamp"],
               plug: plug
             )

    assert Agent.get(counter, & &1) == 1
  end

  # ── Phase 3: low-risk endpoint wrappers ──

  describe "get_trades_paginated" do
    test "forwards read filters and signs the base /data/trades path", %{
      client: client,
      fixture: fixture
    } do
      plug = fn conn ->
        expected_signature =
          L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/data/trades")

        assert conn.method == "GET"
        assert conn.request_path == "/data/trades"

        assert conn.query_params == %{
                 "after" => "100",
                 "before" => "200",
                 "market" => "market-1",
                 "next_cursor" => "MA=="
               }

        assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

        Req.Test.json(conn, %{
          trades: [%{id: "trade-1"}],
          next_cursor: "LTE=",
          limit: 100,
          count: 1
        })
      end

      assert Account.get_trades_paginated(
               client,
               [market: "market-1", after: 100, before: 200, next_cursor: "MA=="],
               timestamp: fixture["timestamp"],
               plug: plug
             ) ==
               {:ok,
                %{
                  "trades" => [%{"id" => "trade-1"}],
                  "next_cursor" => "LTE=",
                  "limit" => 100,
                  "count" => 1
                }}
    end

    test "is callable with empty params", %{client: client, fixture: fixture} do
      plug = fn conn ->
        assert conn.request_path == "/data/trades"
        assert conn.query_string == ""

        Req.Test.json(conn, %{trades: [], next_cursor: nil, limit: 100, count: 0})
      end

      assert {:ok, %{"trades" => []}} =
               Account.get_trades_paginated(client, [],
                 timestamp: fixture["timestamp"],
                 plug: plug
               )
    end
  end

  describe "is_order_scoring" do
    test "calls GET /order-scoring with optional order_id and signs base path", %{
      client: client,
      fixture: fixture
    } do
      plug = fn conn ->
        expected_signature =
          L2.sign(fixture["api_secret"], fixture["timestamp"], "GET", "/order-scoring")

        assert conn.method == "GET"
        assert conn.request_path == "/order-scoring"
        assert conn.query_params == %{"order_id" => "0xorder1"}
        assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

        Req.Test.json(conn, %{scoring: true})
      end

      assert Account.is_order_scoring(
               client,
               [order_id: "0xorder1"],
               timestamp: fixture["timestamp"],
               plug: plug
             ) == {:ok, %{"scoring" => true}}
    end

    test "is callable with no params", %{client: client, fixture: fixture} do
      plug = fn conn ->
        assert conn.request_path == "/order-scoring"
        assert conn.query_string == ""

        Req.Test.json(conn, %{scoring: false})
      end

      assert {:ok, %{"scoring" => false}} =
               Account.is_order_scoring(client, [],
                 timestamp: fixture["timestamp"],
                 plug: plug
               )
    end

    test "preserves HTTP error normalization", %{client: client, fixture: fixture} do
      plug = fn conn ->
        assert conn.request_path == "/order-scoring"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(401, Jason.encode!(%{error: "unauthorized"}))
      end

      assert {:error, %Error{reason: :http_error, status: 401, message: "unauthorized"}} =
               Account.is_order_scoring(client, [order_id: "0xorder1"],
                 timestamp: fixture["timestamp"],
                 plug: plug,
                 retry: false
               )
    end
  end

  describe "are_orders_scoring" do
    test "posts exact JSON list body and signs POST /orders-scoring", %{
      client: client,
      fixture: fixture
    } do
      order_ids = ["0xorder1", "0xorder2"]
      expected_body = ~s(["0xorder1","0xorder2"])

      plug = fn conn ->
        raw_body = Req.Test.raw_body(conn)

        expected_signature =
          L2.sign(
            fixture["api_secret"],
            fixture["timestamp"],
            "POST",
            "/orders-scoring",
            raw_body
          )

        assert conn.method == "POST"
        assert conn.request_path == "/orders-scoring"
        assert raw_body == expected_body
        assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]
        assert Plug.Conn.get_req_header(conn, "poly_signature") == [expected_signature]

        Req.Test.json(conn, %{"0xorder1" => true, "0xorder2" => false})
      end

      assert Account.are_orders_scoring(client, order_ids,
               timestamp: fixture["timestamp"],
               plug: plug
             ) == {:ok, %{"0xorder1" => true, "0xorder2" => false}}
    end

    test "preserves HTTP error normalization", %{client: client, fixture: fixture} do
      plug = fn conn ->
        assert conn.request_path == "/orders-scoring"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "bad request"}))
      end

      assert {:error, %Error{reason: :http_error, status: 400, message: "bad request"}} =
               Account.are_orders_scoring(client, ["0xorder1"],
                 timestamp: fixture["timestamp"],
                 plug: plug
               )
    end

    test "does not retry POST by default", %{client: client, fixture: fixture} do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      plug = fn conn ->
        Agent.update(counter, &(&1 + 1))
        Plug.Conn.send_resp(conn, 500, "temporary")
      end

      assert {:error, %Error{reason: :http_error, status: 500}} =
               Account.are_orders_scoring(client, ["0xorder1"],
                 timestamp: fixture["timestamp"],
                 plug: plug
               )

      assert Agent.get(counter, & &1) == 1
    end
  end
end
