defmodule PolymarketClob.Order.Signing do
  @moduledoc """
  EIP-712 signing for Polymarket CLOB exchange orders.

  This module signs fully specified order maps. Use `PolymarketClob.Order.Builder` for
  Python-parity amount calculation and local limit/market order construction.
  """

  alias PolymarketClob.EIP712

  @domain_name "Polymarket CTF Exchange"
  @domain_version "2"

  @domain_type_hash EIP712.hash(
                      "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
                    )

  @order_type_hash EIP712.hash(
                     "Order(uint256 salt,address maker,address signer,uint256 tokenId,uint256 makerAmount,uint256 takerAmount,uint8 side,uint8 signatureType,uint256 timestamp,bytes32 metadata,bytes32 builder)"
                   )

  @domain_name_hash EIP712.hash(@domain_name)
  @domain_version_hash EIP712.hash(@domain_version)

  @typed_data_order_fields [
    %{"name" => "salt", "type" => "uint256"},
    %{"name" => "maker", "type" => "address"},
    %{"name" => "signer", "type" => "address"},
    %{"name" => "tokenId", "type" => "uint256"},
    %{"name" => "makerAmount", "type" => "uint256"},
    %{"name" => "takerAmount", "type" => "uint256"},
    %{"name" => "side", "type" => "uint8"},
    %{"name" => "signatureType", "type" => "uint8"},
    %{"name" => "timestamp", "type" => "uint256"},
    %{"name" => "metadata", "type" => "bytes32"},
    %{"name" => "builder", "type" => "bytes32"}
  ]

  @typed_data_domain_fields [
    %{"name" => "name", "type" => "string"},
    %{"name" => "version", "type" => "string"},
    %{"name" => "chainId", "type" => "uint256"},
    %{"name" => "verifyingContract", "type" => "address"}
  ]

  @doc """
  Returns official-client-compatible EIP-712 typed data for an unsigned order.
  """
  @spec typed_data(map(), integer(), String.t()) :: map()
  def typed_data(order, chain_id, exchange_address) do
    %{
      "primaryType" => "Order",
      "types" => %{
        "EIP712Domain" => @typed_data_domain_fields,
        "Order" => @typed_data_order_fields
      },
      "domain" => %{
        "name" => @domain_name,
        "version" => @domain_version,
        "chainId" => chain_id,
        "verifyingContract" => exchange_address
      },
      "message" => %{
        "salt" => int!(order["salt"]),
        "maker" => order["maker"],
        "signer" => order["signer"],
        "tokenId" => int!(order["tokenId"]),
        "makerAmount" => int!(order["makerAmount"]),
        "takerAmount" => int!(order["takerAmount"]),
        "side" => int!(order["side"]),
        "signatureType" => int!(order["signatureType"]),
        "timestamp" => int!(order["timestamp"]),
        "metadata" => order["metadata"],
        "builder" => order["builder"]
      }
    }
  end

  @doc """
  Signs an unsigned order with the supplied exchange domain.
  """
  @spec sign(map(), String.t() | binary(), integer(), String.t()) :: String.t()
  def sign(order, private_key, chain_id, exchange_address) do
    order
    |> digest(chain_id, exchange_address)
    |> EIP712.sign_hash(EIP712.private_key!(private_key))
  end

  @doc """
  Returns the EIP-712 order hash used by the official Python client.
  """
  @spec order_hash(map(), integer(), String.t()) :: String.t()
  def order_hash(order, chain_id, exchange_address) do
    "0x" <> Base.encode16(digest(order, chain_id, exchange_address), case: :lower)
  end

  @doc false
  @spec digest(map(), integer(), String.t()) :: binary()
  def digest(order, chain_id, exchange_address) do
    EIP712.hash(
      <<0x19, 0x01>> <> domain_separator(chain_id, exchange_address) <> struct_hash(order)
    )
  end

  @doc false
  @spec domain_separator(integer(), String.t()) :: binary()
  def domain_separator(chain_id, exchange_address) do
    EIP712.hash(
      @domain_type_hash <>
        @domain_name_hash <>
        @domain_version_hash <>
        EIP712.uint256(chain_id) <>
        EIP712.address(exchange_address)
    )
  end

  @doc false
  @spec struct_hash(map()) :: binary()
  def struct_hash(order) do
    EIP712.hash(
      @order_type_hash <>
        EIP712.uint256(order["salt"]) <>
        EIP712.address(order["maker"]) <>
        EIP712.address(order["signer"]) <>
        EIP712.uint256(order["tokenId"]) <>
        EIP712.uint256(order["makerAmount"]) <>
        EIP712.uint256(order["takerAmount"]) <>
        EIP712.uint8(order["side"]) <>
        EIP712.uint8(order["signatureType"]) <>
        EIP712.uint256(order["timestamp"]) <>
        EIP712.bytes32(order["metadata"]) <>
        EIP712.bytes32(order["builder"])
    )
  end

  defp int!(value) when is_integer(value), do: value
  defp int!(value) when is_binary(value), do: String.to_integer(value)
end
