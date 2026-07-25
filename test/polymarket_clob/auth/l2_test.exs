defmodule PolymarketClob.Auth.L2Test do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.Auth.L2

  test "signs requests like the official Python client" do
    fixture = load_fixture!("l2_hmac.json")

    assert L2.sign(
             fixture["api_secret"],
             fixture["timestamp"],
             fixture["method"],
             fixture["request_path"],
             fixture["body"]
           ) == fixture["signature"]
  end

  test "builds L2 headers with an explicit timestamp" do
    fixture = load_fixture!("l2_hmac.json")

    assert L2.headers_at(
             fixture["address"],
             fixture["api_key"],
             fixture["api_secret"],
             fixture["api_passphrase"],
             fixture["timestamp"],
             fixture["method"],
             fixture["request_path"],
             fixture["body"]
           ) == fixture["headers"]
  end
end
