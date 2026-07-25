defmodule PolymarketClob.Order.BuilderTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.{Client, Config}
  alias PolymarketClob.Order.{Builder, Signing}

  test "limit and market amount calculations match py-clob-client-v2 fixtures" do
    fixtures = load_fixture!("order_builder.json")["amount_fixtures"]

    for fixture <- fixtures do
      input = fixture["input"]

      amounts =
        case fixture["kind"] do
          "limit" ->
            Builder.limit_amounts(
              input["side"],
              input["size_or_amount"],
              input["price"],
              input["tick_size"]
            )

          "market" ->
            Builder.market_amounts(
              input["side"],
              input["size_or_amount"],
              input["price"],
              input["tick_size"]
            )
        end

      assert amounts == %{
               side: fixture["output"]["side"],
               maker_amount: fixture["output"]["maker_amount"],
               taker_amount: fixture["output"]["taker_amount"]
             }
    end
  end

  test "market BUY rejects a price that rounds to zero instead of crashing" do
    # A price of 0.0 (or one that rounds down to 0.0 at the tick) would divide by
    # zero in the taker-amount calculation. Must raise a clear ArgumentError.
    assert_raise ArgumentError, ~r/price must be positive/, fn ->
      Builder.market_amounts("BUY", 10.0, 0.0, "0.01")
    end

    assert_raise ArgumentError, ~r/price must be positive/, fn ->
      # 0.004 rounds down to 0.00 at tick 0.01.
      Builder.market_amounts("BUY", 10.0, 0.004, "0.01")
    end
  end

  test "builds deterministic signed orders matching py-clob-client-v2 fixtures" do
    fixtures = load_fixture!("order_builder.json")["order_fixtures"]

    for fixture <- fixtures do
      input = fixture["input"]

      client =
        Client.new(
          private_key: fixture["private_key"],
          chain_id: fixture["chain_id"],
          funder: input["maker"],
          signature_type: input["signature_type"]
        )

      opts = [
        tick_size: input["tick_size"],
        neg_risk: input["neg_risk"],
        salt: input["salt"],
        timestamp: input["timestamp"],
        expiration: input["expiration"],
        metadata: input["metadata"],
        builder: input["builder"]
      ]

      signed =
        case fixture["kind"] do
          "limit" ->
            Builder.build_limit_order(
              client,
              fixture["unsigned_order"]["tokenId"],
              input["size_or_amount"],
              input["price"],
              input["side"],
              opts
            )

          "market" ->
            Builder.build_market_order(
              client,
              fixture["unsigned_order"]["tokenId"],
              input["size_or_amount"],
              input["price"],
              input["side"],
              opts
            )
        end

      assert signed == fixture["signed_order"]
    end
  end

  test "built unsigned order converts to existing EIP-712 typed data and hash" do
    fixture = load_fixture!("order_builder.json")["order_fixtures"] |> hd()
    input = fixture["input"]

    client =
      Client.new(
        private_key: fixture["private_key"],
        chain_id: fixture["chain_id"],
        funder: input["maker"],
        signature_type: input["signature_type"]
      )

    amounts = %{
      side: fixture["amounts"]["side"],
      maker_amount: fixture["amounts"]["maker_amount"],
      taker_amount: fixture["amounts"]["taker_amount"]
    }

    unsigned =
      Builder.unsigned_order(client, fixture["unsigned_order"]["tokenId"], amounts,
        salt: input["salt"],
        timestamp: input["timestamp"],
        expiration: input["expiration"],
        metadata: input["metadata"],
        builder: input["builder"]
      )

    exchange = Config.exchange_address(fixture["chain_id"], neg_risk: input["neg_risk"])

    assert Signing.typed_data(unsigned, fixture["chain_id"], exchange) == fixture["typed_data"]
    assert Signing.order_hash(unsigned, fixture["chain_id"], exchange) == fixture["order_hash"]
  end
end
