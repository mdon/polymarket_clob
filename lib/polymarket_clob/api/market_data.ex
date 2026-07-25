defmodule PolymarketClob.API.MarketData do
  @moduledoc """
  Public CLOB market, order-book, and price endpoint wrappers.

  These functions are intentionally thin wrappers over `PolymarketClob.HTTP`.
  """

  alias PolymarketClob.{Error, HTTP}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc "Returns CLOB server health."
  @spec ok(keyword()) :: result()
  def ok(opts \\ []), do: HTTP.public_request(:get, "/ok", opts)

  @doc "Returns CLOB server version."
  @spec version(keyword()) :: result()
  def version(opts \\ []), do: HTTP.public_request(:get, "/version", opts)

  @doc "Returns CLOB server time."
  @spec server_time(keyword()) :: result()
  def server_time(opts \\ []), do: HTTP.public_request(:get, "/time", opts)

  @doc "Lists markets."
  @spec get_markets(keyword(), keyword()) :: result()
  def get_markets(params \\ [], opts \\ []) do
    HTTP.public_request(:get, "/markets", Keyword.put(opts, :params, params))
  end

  @doc "Lists simplified markets, paginated by `:next_cursor`."
  @spec get_simplified_markets(keyword(), keyword()) :: result()
  def get_simplified_markets(params \\ [], opts \\ []) do
    HTTP.public_request(:get, "/simplified-markets", Keyword.put(opts, :params, params))
  end

  @doc "Lists markets with sampling, paginated by `:next_cursor`."
  @spec get_sampling_markets(keyword(), keyword()) :: result()
  def get_sampling_markets(params \\ [], opts \\ []) do
    HTTP.public_request(:get, "/sampling-markets", Keyword.put(opts, :params, params))
  end

  @doc "Lists simplified markets with sampling, paginated by `:next_cursor`."
  @spec get_sampling_simplified_markets(keyword(), keyword()) :: result()
  def get_sampling_simplified_markets(params \\ [], opts \\ []) do
    HTTP.public_request(
      :get,
      "/sampling-simplified-markets",
      Keyword.put(opts, :params, params)
    )
  end

  @doc "Gets a market by condition ID."
  @spec get_market(String.t(), keyword()) :: result()
  def get_market(condition_id, opts \\ []) do
    HTTP.public_request(:get, "/markets/#{condition_id}", opts)
  end

  @doc "Gets current CLOB market info by condition ID."
  @spec get_clob_market_info(String.t(), keyword()) :: result()
  def get_clob_market_info(condition_id, opts \\ []) do
    HTTP.public_request(:get, "/clob-markets/#{condition_id}", opts)
  end

  @doc "Gets market metadata by CLOB token ID."
  @spec get_market_by_token(String.t(), keyword()) :: result()
  def get_market_by_token(token_id, opts \\ []) do
    HTTP.public_request(:get, "/markets-by-token/#{token_id}", opts)
  end

  @doc "Gets the live-activity trades stream for a market by condition ID."
  @spec get_market_trades_events(String.t(), keyword()) :: result()
  def get_market_trades_events(condition_id, opts \\ []) do
    HTTP.public_request(:get, "/markets/live-activity/#{condition_id}", opts)
  end

  @doc "Gets the order book for a token ID."
  @spec get_order_book(String.t(), keyword()) :: result()
  def get_order_book(token_id, opts \\ []) do
    HTTP.public_request(:get, "/book", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets order books for multiple token IDs using Python client body shape."
  @spec get_order_books([map()], keyword()) :: result()
  def get_order_books(params, opts \\ []) do
    HTTP.public_request(:post, "/books", Keyword.put(opts, :body, params))
  end

  @doc "Gets the minimum tick size for a token ID."
  @spec get_tick_size(String.t(), keyword()) :: result()
  def get_tick_size(token_id, opts \\ []) do
    HTTP.public_request(:get, "/tick-size", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets the negative-risk flag for a token ID."
  @spec get_neg_risk(String.t(), keyword()) :: result()
  def get_neg_risk(token_id, opts \\ []) do
    HTTP.public_request(:get, "/neg-risk", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets the legacy fee-rate response for a token ID when available."
  @spec get_fee_rate(String.t(), keyword()) :: result()
  def get_fee_rate(token_id, opts \\ []) do
    HTTP.public_request(:get, "/fee-rate", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets the midpoint price for a token ID."
  @spec get_midpoint(String.t(), keyword()) :: result()
  def get_midpoint(token_id, opts \\ []) do
    HTTP.public_request(:get, "/midpoint", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets midpoints for multiple token IDs using Python client body shape."
  @spec get_midpoints([map()], keyword()) :: result()
  def get_midpoints(params, opts \\ []) do
    HTTP.public_request(:post, "/midpoints", Keyword.put(opts, :body, params))
  end

  @doc "Gets a side-specific price for a token ID."
  @spec get_price(String.t(), String.t() | atom() | integer(), keyword()) :: result()
  def get_price(token_id, side, opts \\ []) do
    HTTP.public_request(
      :get,
      "/price",
      Keyword.put(opts, :params, token_id: token_id, side: normalize_side(side))
    )
  end

  @doc "Gets side-specific prices for multiple token IDs using Python client body shape."
  @spec get_prices([map()], keyword()) :: result()
  def get_prices(params, opts \\ []) do
    HTTP.public_request(:post, "/prices", Keyword.put(opts, :body, params))
  end

  @doc "Gets the spread for a token ID."
  @spec get_spread(String.t(), keyword()) :: result()
  def get_spread(token_id, opts \\ []) do
    HTTP.public_request(:get, "/spread", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets spreads for multiple token IDs using Python client body shape."
  @spec get_spreads([map()], keyword()) :: result()
  def get_spreads(params, opts \\ []) do
    HTTP.public_request(:post, "/spreads", Keyword.put(opts, :body, params))
  end

  @doc "Gets the last trade price for a token ID."
  @spec get_last_trade_price(String.t(), keyword()) :: result()
  def get_last_trade_price(token_id, opts \\ []) do
    HTTP.public_request(:get, "/last-trade-price", Keyword.put(opts, :params, token_id: token_id))
  end

  @doc "Gets last trade prices for multiple token IDs using Python client body shape."
  @spec get_last_trades_prices([map()], keyword()) :: result()
  def get_last_trades_prices(params, opts \\ []) do
    HTTP.public_request(:post, "/last-trades-prices", Keyword.put(opts, :body, params))
  end

  @doc "Gets historical prices using CLOB query parameter names."
  @spec get_prices_history(keyword(), keyword()) :: result()
  def get_prices_history(params, opts \\ []) do
    HTTP.public_request(:get, "/prices-history", Keyword.put(opts, :params, params))
  end

  defp normalize_side(:buy), do: "BUY"
  defp normalize_side(:sell), do: "SELL"
  defp normalize_side(0), do: "BUY"
  defp normalize_side(1), do: "SELL"
  defp normalize_side(side) when is_binary(side), do: side
end
