defmodule PolymarketClob.Order.Rounding do
  @moduledoc """
  Float-based rounding helpers ported from `py-clob-client-v2`.

  These helpers intentionally use floats, not Decimal, because order amount parity with
  the official client is more important than decimal arithmetic aesthetics.
  """

  @type tick_size :: String.t()
  @type round_config :: %{
          price: non_neg_integer(),
          size: non_neg_integer(),
          amount: non_neg_integer()
        }

  @configs %{
    "0.1" => %{price: 1, size: 2, amount: 3},
    "0.01" => %{price: 2, size: 2, amount: 4},
    "0.001" => %{price: 3, size: 2, amount: 5},
    "0.0001" => %{price: 4, size: 2, amount: 6}
  }

  @doc "Returns the Python-client rounding config for a tick size."
  @spec config!(tick_size()) :: round_config()
  def config!(tick_size) do
    Map.fetch!(@configs, tick_size)
  end

  @doc "Rounds down to `sig_digits` decimal places."
  @spec round_down(number(), non_neg_integer()) :: float()
  def round_down(value, sig_digits) do
    factor = 10 ** sig_digits
    floor(value * factor) / factor
  end

  @doc "Rounds normally to `sig_digits` decimal places."
  @spec round_normal(number(), non_neg_integer()) :: float()
  def round_normal(value, sig_digits) do
    factor = 10 ** sig_digits
    # py-clob-client's `round_normal` uses Python 3's built-in `round`, which is
    # round-half-to-even (banker's rounding), NOT Elixir's `Kernel.round/1`
    # (round-half-away-from-zero). On an exact 0.5 tick tie the two disagree
    # (`round(2.5)` is `2` in Python but `3` in Elixir), which would produce a
    # different maker/taker amount and break byte parity. Match Python exactly.
    round_half_to_even(value * factor) / factor
  end

  # Round-half-to-even on a float, matching CPython's `float.__round__` for the
  # single-argument case. Ties (exactly .5) go to the even neighbour; every
  # other value rounds to nearest. Verified against Python `round/1` across the
  # order-amount value range, including negatives and exact ties.
  defp round_half_to_even(value) when is_float(value) do
    floor = Float.floor(value)
    floor_int = trunc(floor)
    diff = value - floor

    cond do
      diff < 0.5 -> floor_int
      diff > 0.5 -> floor_int + 1
      rem(floor_int, 2) == 0 -> floor_int
      true -> floor_int + 1
    end
  end

  defp round_half_to_even(value) when is_integer(value), do: value

  @doc "Rounds up to `sig_digits` decimal places."
  @spec round_up(number(), non_neg_integer()) :: float()
  def round_up(value, sig_digits) do
    factor = 10 ** sig_digits
    ceil(value * factor) / factor
  end

  @doc "Converts a float token amount to CLOB 6-decimal integer units."
  @spec to_token_decimals(number()) :: integer()
  def to_token_decimals(value) do
    scaled = value * 1_000_000
    scaled = if decimal_places(scaled) > 0, do: round_normal(scaled, 0), else: scaled
    trunc(scaled)
  end

  @doc "Returns the number of decimal places in the shortest float string."
  @spec decimal_places(number()) :: non_neg_integer()
  def decimal_places(value) when is_integer(value), do: 0

  def decimal_places(value) when is_float(value) do
    value
    |> :erlang.float_to_binary([:short])
    |> decimal_places_from_string()
  end

  # Matches Python's `abs(Decimal(str(x)).as_tuple().exponent)`. Erlang's
  # `float_to_binary/2` `[:short]` and Python's `str(float)` emit the SAME
  # shortest round-trip significant digits, but format small/large magnitudes
  # differently: Erlang writes `1.0e-5` where Python writes `1e-05`. The naive
  # "split on the dot" count is therefore wrong for scientific notation (it
  # returned 4 for `1.0e-5` instead of 5). Handle both forms so precision is
  # correct for small order amounts.
  defp decimal_places_from_string(value) do
    case String.split(value, "e", parts: 2) do
      [mantissa, exp] ->
        # Scientific notation. Erlang always keeps a dot in the mantissa, so its
        # trailing zero (`1.0e-5`) is pure formatting; strip trailing zeros to
        # recover the significant fractional-digit count, then shift by the
        # base-10 exponent.
        frac = mantissa |> fractional_part() |> String.replace_trailing("0", "")
        max(0, String.length(frac) - String.to_integer(exp))

      [mantissa] ->
        # Plain decimal form (`949.0`, `0.567`): count fractional digits verbatim,
        # exactly like Python's Decimal exponent (which keeps a lone trailing `.0`).
        mantissa |> fractional_part() |> String.length()
    end
  end

  defp fractional_part(mantissa) do
    case String.split(mantissa, ".", parts: 2) do
      [_whole, fractional] -> fractional
      [_whole] -> ""
    end
  end
end
