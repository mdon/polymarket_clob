defmodule PolymarketClob.Order.BuilderSaltTest do
  @moduledoc """
  Phase 2 parity-cleanup tests for `PolymarketClob.Order.Builder` salt generation.

  These tests enforce that:

    * the module never reaches into Erlang's seedable PRNG by name (which would
      reintroduce the v1 collision risk fixed by durable invariant R13 #49);
    * generated salts are non-empty integer strings within the documented
      uint64 range; and
    * an explicit `:salt` opt is preserved unchanged through `unsigned_order/4`,
      so the deterministic parity fixtures keep matching `py-clob-client-v2`.
  """

  use ExUnit.Case, async: true

  alias PolymarketClob.{Client, Config}
  alias PolymarketClob.Order.Builder

  @builder_path Path.expand("../../../lib/polymarket_clob/order/builder.ex", __DIR__)
  @builder_source File.read!(@builder_path)

  @uint64_max 18_446_744_073_709_551_616

  defp test_client do
    Client.new(
      private_key: :crypto.strong_rand_bytes(32),
      chain_id: 137
    )
  end

  defp test_amounts do
    %{side: 0, maker_amount: "1", taker_amount: "1"}
  end

  describe "source-scan invariants" do
    test "Order.Builder source does not reference the seedable PRNG module by name" do
      refute @builder_source =~ ~r/:rand\./,
             """
             #{@builder_path} must not call into Erlang's seedable PRNG (`:rand.*`).

             That module's per-process state can repeat across BEAM restarts in the
             same wall-clock second and produce salt collisions → identical order
             hashes → CLOB-side rejection. Use `:crypto.strong_rand_bytes/1`.

             Phase 2 cleanup; durable invariant R13 #49 in polymarket_bot/AGENTS.md.
             """
    end

    test "Order.Builder source uses :crypto.strong_rand_bytes for salt generation" do
      assert @builder_source =~ ":crypto.strong_rand_bytes",
             "expected :crypto.strong_rand_bytes/1 in #{@builder_path} for salt generation"
    end
  end

  describe "generated salt shape" do
    test "salt in unsigned_order is a non-empty uint64 integer string" do
      client = test_client()
      amounts = test_amounts()

      for _ <- 1..50 do
        order = Builder.unsigned_order(client, "1", amounts, [])
        salt = order["salt"]

        assert is_binary(salt), "salt must be a string, got: #{inspect(salt)}"
        assert salt != "", "salt must not be empty"

        assert {n, ""} = Integer.parse(salt),
               "salt must parse as a base-10 integer with no trailing chars, got: #{inspect(salt)}"

        assert n >= 0, "salt must be non-negative, got: #{n}"
        assert n < @uint64_max, "salt must fit in uint64, got: #{n}"
      end
    end

    test "two independent generated salts differ across many draws" do
      client = test_client()
      amounts = test_amounts()

      salts =
        for _ <- 1..256 do
          Builder.unsigned_order(client, "1", amounts, [])["salt"]
        end

      assert MapSet.size(MapSet.new(salts)) == length(salts),
             "expected 256 unique salts; duplicates suggest the RNG is not strong"
    end
  end

  describe "explicit :salt opt is preserved unchanged" do
    test "integer salt is stringified without modification" do
      client = test_client()
      amounts = test_amounts()

      # Construct the integer from the canonical fixture string to avoid the
      # hand-counted integer literal drifting from the fixture salt magnitude.
      canonical = "180000000000000000000000000000000000000001"
      salt_int = String.to_integer(canonical)

      order = Builder.unsigned_order(client, "1", amounts, salt: salt_int)

      assert order["salt"] == canonical
    end

    test "string salt is preserved byte-for-byte" do
      client = test_client()
      amounts = test_amounts()

      order =
        Builder.unsigned_order(
          client,
          "1",
          amounts,
          salt: "170000000000000000000000000000000000000001"
        )

      assert order["salt"] == "170000000000000000000000000000000000000001"
    end

    test "explicit salt over `0` is preserved (sentinel-safe)" do
      client = test_client()
      amounts = test_amounts()

      assert Builder.unsigned_order(client, "1", amounts, salt: 0)["salt"] == "0"
      assert Builder.unsigned_order(client, "1", amounts, salt: "0")["salt"] == "0"
    end
  end

  describe "config sanity check" do
    test "exchange_address still works with the regenerated client" do
      # Smoke check that the test helper produces a Client compatible with the
      # downstream signing path; if it ever stops, the salt tests above would
      # also degrade silently.
      client = test_client()
      assert is_binary(Config.exchange_address(client.chain_id))
    end
  end
end
