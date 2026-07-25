defmodule PolymarketClob.API.Orders do
  @moduledoc """
  Private CLOB order management endpoint wrappers.

  These functions post already-built signed order maps. They do not build orders, fetch
  market metadata, calculate tick sizes, or perform allowance writes.
  """

  alias PolymarketClob.{Client, Error, HTTP}

  @type result :: {:ok, term()} | {:error, Error.t()}
  @type signed_order :: map()

  @doc """
  Posts one already-built signed order to `POST /order`.
  """
  @spec post_order(Client.t(), signed_order(), keyword()) :: result()
  def post_order(%Client{} = client, signed_order, opts \\ []) when is_map(signed_order) do
    HTTP.private_request(client, :post, "/order", Keyword.put(opts, :body, signed_order))
  end

  @doc """
  Posts already-built signed orders to `POST /orders`.
  """
  @spec post_orders(Client.t(), [signed_order()], keyword()) :: result()
  def post_orders(%Client{} = client, signed_orders, opts \\ []) when is_list(signed_orders) do
    HTTP.private_request(client, :post, "/orders", Keyword.put(opts, :body, signed_orders))
  end

  @doc """
  Cancels one order by order ID via `DELETE /order`.
  """
  @spec cancel_order(Client.t(), String.t(), keyword()) :: result()
  def cancel_order(%Client{} = client, order_id, opts \\ []) when is_binary(order_id) do
    body = %{"orderID" => order_id}
    HTTP.private_request(client, :delete, "/order", Keyword.put(opts, :body, body))
  end

  @doc """
  Cancels multiple orders by order ID via `DELETE /orders`.
  """
  @spec cancel_orders(Client.t(), [String.t()], keyword()) :: result()
  def cancel_orders(%Client{} = client, order_ids, opts \\ []) when is_list(order_ids) do
    HTTP.private_request(client, :delete, "/orders", Keyword.put(opts, :body, order_ids))
  end

  @doc """
  Cancels all open orders via `DELETE /cancel-all`.
  """
  @spec cancel_all(Client.t(), keyword()) :: result()
  def cancel_all(%Client{} = client, opts \\ []) do
    HTTP.private_request(client, :delete, "/cancel-all", opts)
  end

  @doc """
  Cancels open orders for a market and/or asset via `DELETE /cancel-market-orders`.

  Accepted params mirror the Python client: `:market` and `:asset_id`.
  """
  @spec cancel_market_orders(Client.t(), keyword() | map(), keyword()) :: result()
  def cancel_market_orders(%Client{} = client, params, opts \\ []) do
    HTTP.private_request(
      client,
      :delete,
      "/cancel-market-orders",
      Keyword.put(opts, :body, market_cancel_body(params))
    )
  end

  # Manual JSON construction is intentional. The L2 HMAC in
  # `PolymarketClob.HTTP.private_request/4` signs the exact body bytes that
  # are sent on the wire. `Jason.encode!/1` on a map does not guarantee a
  # specific key order across runtime versions, so handing a plain map to
  # the encoder risks producing bytes that differ from the audited
  # `py-clob-client-v2` body shape — which would cause CLOB-side signature
  # rejection without any local error.
  #
  # By assembling the JSON string ourselves with a fixed key order and then
  # passing the binary through `HTTP.encode_body/1` (which short-circuits on
  # binaries), we guarantee `{"market":...,"asset_id":...}` byte order
  # regardless of caller param order, Jason version, or BEAM hash seed.
  #
  # Phase 2 leaves this as-is until a parity fixture for this endpoint
  # exists. If a future fixture proves `Jason.encode!/1` of a map produces
  # bytes acceptable to CLOB v2, this can be replaced with a plain map.
  defp market_cancel_body(params) do
    [
      {"market", param_value(params, :market)},
      {"asset_id", param_value(params, :asset_id)}
    ]
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Enum.map_join(",", fn {key, value} -> Jason.encode!(key) <> ":" <> Jason.encode!(value) end)
    |> then(&("{" <> &1 <> "}"))
  end

  defp param_value(params, key) do
    cond do
      # Keyword lists only ever hold atom keys, so the string-key fallback used
      # for maps is invalid here — passing a string to `Keyword.get/2` raises a
      # FunctionClauseError. Look up the atom key only (e.g.
      # `cancel_market_orders(client, asset_id: "x")` with no `:market`).
      Keyword.keyword?(params) -> Keyword.get(params, key)
      is_map(params) -> Map.get(params, key) || Map.get(params, to_string(key))
      true -> nil
    end
  end
end
