defmodule PolymarketClob.Order.Payload do
  @moduledoc """
  Converts a signed order (as produced by
  `PolymarketClob.Order.Builder`) into the exact `POST /order`
  request body the official Python v2 client sends.

  The builder/signing layer and the HTTP layer both exist; this is
  the missing middle: the official body wraps the order and
  changes two field encodings —

    * `side` — the EIP-712 struct (and therefore the builder)
      uses `0`/`1`; the POST body uses `"BUY"`/`"SELL"`.
    * `salt` — signed as a decimal string; posted as an integer.

  Pinned against the `post_body` entries in
  `test/fixtures/parity/orders.json` (generated from
  py-clob-client-v2), like every other order-shape concern in this
  package.
  """

  @type order_type :: String.t()

  @valid_order_types ~w(GTC GTD FOK FAK)

  @doc """
  Builds the `POST /order` body.

  * `signed_order` — builder output (string-keyed map with
    `"signature"`).
  * `:owner` *(required)* — the L2 API key of the posting account.
  * `:order_type` — `"GTC"` (default), `"GTD"`, `"FOK"`, `"FAK"`.
  * `:defer_exec` — default `false`.
  * `:post_only` — default `false`.
  """
  @spec post_body(map(), keyword()) :: map()
  def post_body(signed_order, opts \\ []) when is_map(signed_order) do
    owner = Keyword.fetch!(opts, :owner)
    order_type = Keyword.get(opts, :order_type, "GTC")

    unless order_type in @valid_order_types do
      raise ArgumentError,
            "order_type must be one of #{inspect(@valid_order_types)}, got: #{inspect(order_type)}"
    end

    %{
      "deferExec" => Keyword.get(opts, :defer_exec, false),
      "order" => wire_order(signed_order),
      "orderType" => order_type,
      "owner" => owner,
      "postOnly" => Keyword.get(opts, :post_only, false)
    }
  end

  defp wire_order(signed_order) do
    signed_order
    |> Map.update!("side", &wire_side/1)
    |> Map.update!("salt", &wire_salt/1)
  end

  defp wire_side(0), do: "BUY"
  defp wire_side(1), do: "SELL"
  defp wire_side("BUY"), do: "BUY"
  defp wire_side("SELL"), do: "SELL"

  defp wire_side(other),
    do: raise(ArgumentError, "signed order side must be 0/1/BUY/SELL, got: #{inspect(other)}")

  defp wire_salt(salt) when is_integer(salt), do: salt
  defp wire_salt(salt) when is_binary(salt), do: String.to_integer(salt)
end
