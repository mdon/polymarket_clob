defmodule PolymarketClob.EIP712Test do
  use ExUnit.Case, async: true

  alias PolymarketClob.EIP712

  describe "address/1" do
    test "encodes a valid 20-byte address as left-padded uint256" do
      addr = "0xea413aEcF68483beA57a8Ce8D491953AeEb9Fc7A"

      encoded = EIP712.address(addr)

      assert byte_size(encoded) == 32
      # 12 leading zero bytes, then the 20 address bytes.
      assert <<0::96, addr_bytes::binary-size(20)>> = encoded
      assert addr_bytes == Base.decode16!("ea413aEcF68483beA57a8Ce8D491953AeEb9Fc7A", case: :mixed)
    end

    test "accepts an address without the 0x prefix" do
      with_prefix = EIP712.address("0xea413aEcF68483beA57a8Ce8D491953AeEb9Fc7A")
      without_prefix = EIP712.address("ea413aEcF68483beA57a8Ce8D491953AeEb9Fc7A")

      assert with_prefix == without_prefix
    end

    test "rejects an address that is too short (fails closed)" do
      # 39 hex chars — one nibble short of 20 bytes.
      assert_raise ArgumentError, ~r/address must be 20 bytes/, fn ->
        EIP712.address("0x413aEcF68483beA57a8Ce8D491953AeEb9Fc7A")
      end
    end

    test "rejects an address that is too long" do
      # 42 hex chars — two nibbles too many.
      assert_raise ArgumentError, ~r/address must be 20 bytes/, fn ->
        EIP712.address("0xea413aEcF68483beA57a8Ce8D491953AeEb9Fc7AFF")
      end
    end

    test "rejects non-hex characters" do
      assert_raise ArgumentError, ~r/address must be 20 bytes/, fn ->
        EIP712.address("0xZZ413aEcF68483beA57a8Ce8D491953AeEb9Fc7A")
      end
    end
  end
end
