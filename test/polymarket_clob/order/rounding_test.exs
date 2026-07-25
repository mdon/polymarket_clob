defmodule PolymarketClob.Order.RoundingTest do
  use ExUnit.Case, async: true

  alias PolymarketClob.Order.Rounding

  test "decimal_places follows Python shortest float string behavior" do
    assert Rounding.decimal_places(949.9970999999999) == 13
    assert Rounding.decimal_places(949) == 0
  end

  test "decimal_places counts scientific-notation floats like Python's Decimal(str(x))" do
    # Erlang float_to_binary/[:short] renders these in scientific notation
    # ("1.0e-5"); the count must still match Python's str()-based decimal_places.
    assert Rounding.decimal_places(0.00001) == 5
    assert Rounding.decimal_places(1.5e-5) == 6
    assert Rounding.decimal_places(1.23e-4) == 6
    assert Rounding.decimal_places(2.0e-8) == 8
    assert Rounding.decimal_places(1.0e-7) == 7

    # Whole-number floats keep Python's lone trailing ".0" (decimal_places == 1).
    assert Rounding.decimal_places(949.0) == 1
    assert Rounding.decimal_places(100.0) == 1
  end

  test "rounding helpers match Python fixture examples" do
    assert Rounding.round_down(0.567, 2) == 0.56
    assert Rounding.round_normal(0.567, 2) == 0.57
    assert Rounding.round_up(0.561, 2) == 0.57
    assert Rounding.to_token_decimals(11.7824) == 11_782_400
  end

  test "round_normal uses banker's rounding (round-half-to-even) like Python round/1" do
    # Exact 0.5 ties resolve to the even neighbour, matching Python 3's round().
    # Elixir's Kernel.round/1 would give 3 / 4 / 4 here.
    assert Rounding.round_normal(2.5, 0) == 2.0
    assert Rounding.round_normal(3.5, 0) == 4.0
    assert Rounding.round_normal(4.5, 0) == 4.0
    assert Rounding.round_normal(0.5, 0) == 0.0
    assert Rounding.round_normal(-2.5, 0) == -2.0

    # Non-tie values still round to nearest.
    assert Rounding.round_normal(2.6, 0) == 3.0
    assert Rounding.round_normal(2.4, 0) == 2.0
  end
end
