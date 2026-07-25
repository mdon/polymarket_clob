defmodule PolymarketClob.Order.PayloadTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.Order.Payload

  test "builds POST /order bodies byte-identical to the official Python v2 client" do
    fixtures = load_fixture!("orders.json")["fixtures"]
    assert fixtures != []

    for fixture <- fixtures do
      signed = Map.put(fixture["unsigned_order"], "signature", fixture["signature"])

      body =
        Payload.post_body(signed,
          owner: fixture["post_body"]["owner"],
          order_type: fixture["order_type"]
        )

      assert body == fixture["post_body"], "post_body mismatch for #{fixture["name"]}"
    end
  end

  test "defaults and validation" do
    signed = %{"side" => 0, "salt" => "42", "signature" => "0xsig"}

    body = Payload.post_body(signed, owner: "0xowner")
    assert body["orderType"] == "GTC"
    assert body["deferExec"] == false
    assert body["postOnly"] == false
    assert body["order"]["side"] == "BUY"
    assert body["order"]["salt"] == 42

    assert %{"order" => %{"side" => "SELL"}} =
             Payload.post_body(%{signed | "side" => 1}, owner: "0xowner")

    assert_raise KeyError, fn -> Payload.post_body(signed) end

    assert_raise ArgumentError, ~r/order_type/, fn ->
      Payload.post_body(signed, owner: "0xowner", order_type: "YOLO")
    end

    assert_raise ArgumentError, ~r/side/, fn ->
      Payload.post_body(%{signed | "side" => :buy}, owner: "0xowner")
    end
  end
end
