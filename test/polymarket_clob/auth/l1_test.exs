defmodule PolymarketClob.Auth.L1Test do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.Auth.L1

  test "signs ClobAuth with nonce like the official Python v2 client" do
    fixture = load_fixture!("clob_auth.json")

    assert L1.sign(
             fixture["private_key"],
             fixture["address"],
             fixture["chain_id"],
             fixture["timestamp"],
             fixture["nonce"]
           ) == fixture["signature"]
  end

  test "builds POLY_NONCE auth headers with an explicit timestamp" do
    fixture = load_fixture!("clob_auth.json")

    assert L1.headers_at(
             fixture["private_key"],
             fixture["address"],
             fixture["chain_id"],
             fixture["timestamp"],
             fixture["nonce"]
           ) == fixture["headers"]
  end
end
