defmodule PolymarketClob.API.Gamma do
  @moduledoc """
  Polymarket **Gamma API** wrappers — the public markets/events catalog
  (`gamma-api.polymarket.com`).

  This is the right surface for market **discovery**: every market and
  event, with rich filters (active/closed, slug, series, tags, volume
  ordering), including the high-frequency recurring series (e.g. the
  5-minute "BTC Up or Down" markets) that the CLOB `sampling-markets`
  endpoint — which only lists reward-bearing liquidity markets — does
  not return.

  Thin wrappers over `PolymarketClob.HTTP` with the host pointed at the
  Gamma API. Responses are JSON arrays (events/markets) rather than the
  CLOB's `%{"data" => [...]}` envelope.

  ## Notable response fields

    * an **event** has `slug`, `title`, `active`, `closed`, `markets`
      (array), `series` (array, with `recurrence` like `"5m"`), `tags`;
    * a **market** has `question`, `conditionId`, `clobTokenIds` (a
      JSON-encoded string array of the two token ids), `outcomes`
      (e.g. `["Up","Down"]`), `active`, `closed`.
  """

  alias PolymarketClob.{Config, Error, HTTP}

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  List events. Common params: `active: true`, `closed: false`,
  `slug: "..."`, `series_id: ...`, `tag: "..."`, `limit:`, `offset:`,
  `order: "volume24hr"`, `ascending: false`.
  """
  @spec get_events(keyword(), keyword()) :: result()
  def get_events(params \\ [], opts \\ []), do: gamma_get("/events", params, opts)

  @doc """
  List markets. Same filter vocabulary as `get_events/2` plus
  `clob_token_ids:` / `condition_ids:` to fetch specific markets.
  """
  @spec get_markets(keyword(), keyword()) :: result()
  def get_markets(params \\ [], opts \\ []), do: gamma_get("/markets", params, opts)

  @doc "Fetch a single event by slug (returns the matching event(s))."
  @spec get_event_by_slug(String.t(), keyword()) :: result()
  def get_event_by_slug(slug, opts \\ []) when is_binary(slug),
    do: gamma_get("/events", [slug: slug], opts)

  @doc "List series (recurring market groups). Params: `active:`, `closed:`, `slug:`."
  @spec get_series(keyword(), keyword()) :: result()
  def get_series(params \\ [], opts \\ []), do: gamma_get("/series", params, opts)

  defp gamma_get(path, params, opts) do
    opts =
      opts
      |> Keyword.put_new(:host, Config.gamma_host())
      |> Keyword.put(:params, params)

    HTTP.public_request(:get, path, opts)
  end
end
