defmodule PolymarketClob.API.MarketDataTest do
  use ExUnit.Case, async: true

  alias PolymarketClob.API.MarketData
  alias PolymarketClob.Error

  test "get_order_book calls /book with token_id param" do
    plug = fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/book"
      assert conn.query_string == "token_id=token-123"

      Req.Test.json(conn, %{market: "abc", bids: [], asks: []})
    end

    assert MarketData.get_order_book("token-123", plug: plug) ==
             {:ok, %{"asks" => [], "bids" => [], "market" => "abc"}}
  end

  test "get_order_books posts exact JSON body bytes to /books" do
    body = [%{"token_id" => "token-123"}, %{"token_id" => "token-456"}]
    expected_body = ~s([{"token_id":"token-123"},{"token_id":"token-456"}])

    plug = fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/books"
      assert Req.Test.raw_body(conn) == expected_body
      assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]

      Req.Test.json(conn, [%{market: "abc", bids: [], asks: []}])
    end

    assert MarketData.get_order_books(body, plug: plug) ==
             {:ok, [%{"asks" => [], "bids" => [], "market" => "abc"}]}
  end

  test "get_price calls /price with token_id and normalized side" do
    plug = fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/price"
      assert conn.query_params == %{"side" => "BUY", "token_id" => "token-123"}

      Req.Test.json(conn, %{price: "0.55"})
    end

    assert MarketData.get_price("token-123", :buy, plug: plug) == {:ok, %{"price" => "0.55"}}
  end

  test "get_prices posts exact JSON body bytes to /prices" do
    body = [
      %{"side" => "BUY", "token_id" => "token-123"},
      %{"side" => "SELL", "token_id" => "token-123"}
    ]

    expected_body =
      ~s([{"side":"BUY","token_id":"token-123"},{"side":"SELL","token_id":"token-123"}])

    plug = fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/prices"
      assert Req.Test.raw_body(conn) == expected_body

      Req.Test.json(conn, %{"token-123" => %{"BUY" => "0.55", "SELL" => "0.56"}})
    end

    assert MarketData.get_prices(body, plug: plug) ==
             {:ok, %{"token-123" => %{"BUY" => "0.55", "SELL" => "0.56"}}}
  end

  test "get_clob_market_info uses condition ID path segment" do
    plug = fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/clob-markets/condition-123"
      Req.Test.json(conn, %{condition_id: "condition-123", fd: %{r: 0}})
    end

    assert MarketData.get_clob_market_info("condition-123", plug: plug) ==
             {:ok, %{"condition_id" => "condition-123", "fd" => %{"r" => 0}}}
  end

  test "get_prices_history forwards query params using Python client names" do
    plug = fn conn ->
      assert conn.method == "GET"
      assert conn.request_path == "/prices-history"

      assert conn.query_params == %{
               "market" => "market-1",
               "startTs" => "100",
               "endTs" => "200",
               "fidelity" => "60"
             }

      Req.Test.json(conn, %{history: []})
    end

    assert MarketData.get_prices_history(
             [market: "market-1", startTs: 100, endTs: 200, fidelity: 60],
             plug: plug
           ) == {:ok, %{"history" => []}}
  end

  test "get_spreads posts exact JSON body bytes to /spreads" do
    body = [%{"token_id" => "token-123"}, %{"token_id" => "token-456"}]
    expected_body = ~s([{"token_id":"token-123"},{"token_id":"token-456"}])

    plug = fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/spreads"
      assert Req.Test.raw_body(conn) == expected_body

      Req.Test.json(conn, %{"token-123" => "0.01", "token-456" => "0.02"})
    end

    assert MarketData.get_spreads(body, plug: plug) ==
             {:ok, %{"token-123" => "0.01", "token-456" => "0.02"}}
  end

  test "get_last_trades_prices posts exact JSON body bytes to /last-trades-prices" do
    body = [%{"token_id" => "token-123"}, %{"token_id" => "token-456"}]
    expected_body = ~s([{"token_id":"token-123"},{"token_id":"token-456"}])

    plug = fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/last-trades-prices"
      assert Req.Test.raw_body(conn) == expected_body

      Req.Test.json(conn, %{"token-123" => "0.55", "token-456" => "0.45"})
    end

    assert MarketData.get_last_trades_prices(body, plug: plug) ==
             {:ok, %{"token-123" => "0.55", "token-456" => "0.45"}}
  end

  test "public endpoint wrappers preserve HTTP error normalization" do
    plug = fn conn ->
      assert conn.request_path == "/midpoint"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(404, Jason.encode!(%{message: "not found"}))
    end

    assert {:error, %Error{reason: :http_error, status: 404, message: "not found"}} =
             MarketData.get_midpoint("missing-token", plug: plug, retry: false)
  end

  test "public batch POST wrappers preserve HTTP error normalization" do
    plug = fn conn ->
      assert conn.request_path == "/prices"

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "bad batch"}))
    end

    assert {:error, %Error{reason: :http_error, status: 400, message: "bad batch"}} =
             MarketData.get_prices([%{"token_id" => "missing", "side" => "BUY"}],
               plug: plug
             )
  end

  test "public batch POST wrappers do not retry by default" do
    {:ok, counter} = Agent.start_link(fn -> 0 end)

    plug = fn conn ->
      Agent.update(counter, &(&1 + 1))
      Plug.Conn.send_resp(conn, 500, "temporary")
    end

    assert {:error, %Error{reason: :http_error, status: 500}} =
             MarketData.get_order_books([%{"token_id" => "token-123"}], plug: plug)

    assert Agent.get(counter, & &1) == 1
  end

  # ── Phase 3: low-risk endpoint wrappers ──

  describe "get_simplified_markets" do
    test "calls /simplified-markets with next_cursor query" do
      plug = fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/simplified-markets"
        assert conn.query_params == %{"next_cursor" => "MA=="}

        Req.Test.json(conn, %{data: [], next_cursor: "LTE="})
      end

      assert MarketData.get_simplified_markets([next_cursor: "MA=="], plug: plug) ==
               {:ok, %{"data" => [], "next_cursor" => "LTE="}}
    end

    test "no params yields a bare path" do
      plug = fn conn ->
        assert conn.request_path == "/simplified-markets"
        assert conn.query_string == ""

        Req.Test.json(conn, %{data: []})
      end

      assert MarketData.get_simplified_markets([], plug: plug) == {:ok, %{"data" => []}}
    end
  end

  describe "get_sampling_markets" do
    test "calls /sampling-markets with next_cursor query" do
      plug = fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/sampling-markets"
        assert conn.query_params == %{"next_cursor" => "MA=="}

        Req.Test.json(conn, %{data: [%{condition_id: "0xabc"}], next_cursor: "LTE="})
      end

      assert MarketData.get_sampling_markets([next_cursor: "MA=="], plug: plug) ==
               {:ok, %{"data" => [%{"condition_id" => "0xabc"}], "next_cursor" => "LTE="}}
    end
  end

  describe "get_sampling_simplified_markets" do
    test "calls /sampling-simplified-markets with next_cursor query" do
      plug = fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/sampling-simplified-markets"
        assert conn.query_params == %{"next_cursor" => "MA=="}

        Req.Test.json(conn, %{data: [], next_cursor: "LTE="})
      end

      assert MarketData.get_sampling_simplified_markets([next_cursor: "MA=="], plug: plug) ==
               {:ok, %{"data" => [], "next_cursor" => "LTE="}}
    end
  end

  describe "get_market_trades_events" do
    test "uses condition_id path segment under /markets/live-activity" do
      plug = fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/markets/live-activity/0xcondition"
        assert conn.query_string == ""

        Req.Test.json(conn, %{events: []})
      end

      assert MarketData.get_market_trades_events("0xcondition", plug: plug) ==
               {:ok, %{"events" => []}}
    end

    test "preserves HTTP error normalization" do
      plug = fn conn ->
        assert conn.request_path == "/markets/live-activity/0xmissing"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(404, Jason.encode!(%{message: "not found"}))
      end

      assert {:error, %Error{reason: :http_error, status: 404, message: "not found"}} =
               MarketData.get_market_trades_events("0xmissing", plug: plug, retry: false)
    end
  end

  describe "get_midpoints" do
    test "posts exact JSON body bytes to /midpoints" do
      body = [%{"token_id" => "token-123"}, %{"token_id" => "token-456"}]
      expected_body = ~s([{"token_id":"token-123"},{"token_id":"token-456"}])

      plug = fn conn ->
        assert conn.method == "POST"
        assert conn.request_path == "/midpoints"
        assert Req.Test.raw_body(conn) == expected_body
        assert Plug.Conn.get_req_header(conn, "content-type") == ["application/json"]

        Req.Test.json(conn, %{"token-123" => "0.55", "token-456" => "0.45"})
      end

      assert MarketData.get_midpoints(body, plug: plug) ==
               {:ok, %{"token-123" => "0.55", "token-456" => "0.45"}}
    end

    test "preserves HTTP error normalization" do
      plug = fn conn ->
        assert conn.request_path == "/midpoints"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(400, Jason.encode!(%{error: "bad batch"}))
      end

      assert {:error, %Error{reason: :http_error, status: 400, message: "bad batch"}} =
               MarketData.get_midpoints([%{"token_id" => "missing"}], plug: plug)
    end

    test "does not retry POST by default" do
      {:ok, counter} = Agent.start_link(fn -> 0 end)

      plug = fn conn ->
        Agent.update(counter, &(&1 + 1))
        Plug.Conn.send_resp(conn, 500, "temporary")
      end

      assert {:error, %Error{reason: :http_error, status: 500}} =
               MarketData.get_midpoints([%{"token_id" => "token-123"}], plug: plug)

      assert Agent.get(counter, & &1) == 1
    end
  end
end
