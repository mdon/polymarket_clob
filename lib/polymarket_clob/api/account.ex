defmodule PolymarketClob.API.Account do
  @moduledoc """
  Private CLOB account endpoint wrappers.

  These functions require a `PolymarketClob.Client` with complete L2 credentials and
  are intentionally thin wrappers over `PolymarketClob.HTTP`.
  """

  alias PolymarketClob.{Client, Error, HTTP}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc "Lists API keys for the authenticated account."
  @spec get_api_keys(Client.t(), keyword()) :: result()
  def get_api_keys(%Client{} = client, opts \\ []) do
    HTTP.private_request(client, :get, "/auth/api-keys", opts)
  end

  @doc "Gets closed-only ban status for the authenticated account."
  @spec get_closed_only_mode(Client.t(), keyword()) :: result()
  def get_closed_only_mode(%Client{} = client, opts \\ []) do
    HTTP.private_request(client, :get, "/auth/ban-status/closed-only", opts)
  end

  @doc "Gets a single order by order ID."
  @spec get_order(Client.t(), String.t(), keyword()) :: result()
  def get_order(%Client{} = client, order_id, opts \\ []) do
    HTTP.private_request(client, :get, "/data/order/#{order_id}", opts)
  end

  @doc """
  Gets open orders.

  Accepted params mirror the Python client: `:market`, `:asset_id`, `:id`,
  and `:next_cursor`.
  """
  @spec get_open_orders(Client.t(), keyword(), keyword()) :: result()
  def get_open_orders(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(client, :get, "/data/orders", Keyword.put(opts, :params, params))
  end

  @doc """
  Gets trade history.

  Accepted params mirror the Python client: `:market`, `:asset_id`, `:id`, `:after`,
  `:before`, `:maker_address`, and `:next_cursor`.
  """
  @spec get_trades(Client.t(), keyword(), keyword()) :: result()
  def get_trades(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(client, :get, "/data/trades", Keyword.put(opts, :params, params))
  end

  @doc """
  Gets a single page of trade history.

  Same path and signing scope as `get_trades/3`. This wrapper exposes the
  Python `get_trades_paginated` name for callers that want the explicit page
  shape (`%{"trades" => [...], "next_cursor" => ..., "limit" => ..., "count" => ...}`).
  Both wrappers are direct-page calls; auto-pagination is intentionally not
  provided here (see `ENDPOINT_COVERAGE.md` § Pagination Policy).
  """
  @spec get_trades_paginated(Client.t(), keyword(), keyword()) :: result()
  def get_trades_paginated(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(client, :get, "/data/trades", Keyword.put(opts, :params, params))
  end

  @doc "Gets pre-migration orders directly from the CLOB data endpoint."
  @spec get_pre_migration_orders(Client.t(), keyword(), keyword()) :: result()
  def get_pre_migration_orders(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(
      client,
      :get,
      "/data/pre-migration-orders",
      Keyword.put(opts, :params, params)
    )
  end

  @doc """
  Gets balance and allowance.

  `signature_type` is always included, matching the official client. Optional params:
  `:asset_type` and `:token_id`.
  """
  @spec get_balance_allowance(Client.t(), keyword(), keyword()) :: result()
  def get_balance_allowance(%Client{} = client, params \\ [], opts \\ []) do
    params =
      params
      |> Keyword.put(:signature_type, client.signature_type)

    HTTP.private_request(client, :get, "/balance-allowance", Keyword.put(opts, :params, params))
  end

  @doc """
  Updates balance and allowance via the official `GET /balance-allowance/update` endpoint.

  The current Python client models this write as an L2-authenticated GET with query params.
  `signature_type` is always included. Optional params: `:asset_type` and `:token_id`.
  """
  @spec update_balance_allowance(Client.t(), keyword(), keyword()) :: result()
  def update_balance_allowance(%Client{} = client, params \\ [], opts \\ []) do
    params =
      params
      |> Keyword.put(:signature_type, client.signature_type)

    HTTP.private_request(
      client,
      :get,
      "/balance-allowance/update",
      Keyword.put(opts, :params, params)
    )
  end

  @doc """
  Reports whether a single order is in the scoring (reward-eligible) set.

  Accepts an optional `:order_id` query param. With no params, the endpoint
  returns scoring status for the authenticated account using whatever default
  the CLOB applies; mirror Python by passing `[order_id: id]` for an exact
  query.
  """
  @spec is_order_scoring(Client.t(), keyword(), keyword()) :: result()
  def is_order_scoring(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(client, :get, "/order-scoring", Keyword.put(opts, :params, params))
  end

  @doc """
  Reports scoring (reward-eligibility) status for a list of order IDs.

  The body is a JSON array of order ID strings, matching the Python client's
  `are_orders_scoring(order_ids)` shape.
  """
  @spec are_orders_scoring(Client.t(), [String.t()], keyword()) :: result()
  def are_orders_scoring(%Client{} = client, order_ids, opts \\ []) when is_list(order_ids) do
    HTTP.private_request(client, :post, "/orders-scoring", Keyword.put(opts, :body, order_ids))
  end

  @doc "Gets notifications for the authenticated account."
  @spec get_notifications(Client.t(), keyword()) :: result()
  def get_notifications(%Client{} = client, opts \\ []) do
    HTTP.private_request(
      client,
      :get,
      "/notifications",
      Keyword.put(opts, :params, signature_type: client.signature_type)
    )
  end

  @doc """
  Drops notifications via `DELETE /notifications`.

  Accepted params mirror the Python client: `:ids`, a list of notification IDs joined
  into the `ids` query parameter.
  """
  @spec drop_notifications(Client.t(), keyword() | map(), keyword()) :: result()
  def drop_notifications(%Client{} = client, params \\ [], opts \\ []) do
    HTTP.private_request(
      client,
      :delete,
      "/notifications",
      Keyword.put(opts, :params, drop_notification_params(params))
    )
  end

  defp drop_notification_params(params) do
    case notification_ids(params) do
      nil -> []
      [] -> []
      ids -> [ids: Enum.join(ids, ",")]
    end
  end

  defp notification_ids(params) do
    cond do
      Keyword.keyword?(params) -> Keyword.get(params, :ids) || Keyword.get(params, "ids")
      is_map(params) -> Map.get(params, :ids) || Map.get(params, "ids")
      true -> nil
    end
  end
end
