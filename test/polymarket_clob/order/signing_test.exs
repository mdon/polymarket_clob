defmodule PolymarketClob.Order.SigningTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.Order.Signing

  test "builds typed data compatible with the official Python v2 client" do
    fixtures = load_fixture!("orders.json")["fixtures"]

    for fixture <- fixtures do
      assert Signing.typed_data(
               fixture["unsigned_order"],
               fixture["chain_id"],
               fixture["exchange_address"]
             ) == fixture["typed_data"]
    end
  end

  test "hashes orders compatible with the official Python v2 client" do
    fixtures = load_fixture!("orders.json")["fixtures"]

    for fixture <- fixtures do
      assert Signing.order_hash(
               fixture["unsigned_order"],
               fixture["chain_id"],
               fixture["exchange_address"]
             ) == fixture["order_hash"]
    end
  end

  test "signs orders compatible with the official Python v2 client" do
    fixtures = load_fixture!("orders.json")["fixtures"]

    for fixture <- fixtures do
      assert Signing.sign(
               fixture["unsigned_order"],
               fixture["private_key"],
               fixture["chain_id"],
               fixture["exchange_address"]
             ) == fixture["signature"]
    end
  end
end
