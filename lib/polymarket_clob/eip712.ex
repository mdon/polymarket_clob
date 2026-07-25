defmodule PolymarketClob.EIP712 do
  @moduledoc false

  @spec hash(binary()) :: binary()
  def hash(data), do: ExKeccak.hash_256(data)

  @spec sign_hash(binary(), binary()) :: String.t()
  def sign_hash(<<_::binary-size(32)>> = message_hash, <<_::binary-size(32)>> = private_key) do
    case ExSecp256k1.sign_compact(message_hash, private_key) do
      {:ok, {r_s, recovery_id}} ->
        "0x" <> Base.encode16(r_s <> <<recovery_id + 27>>, case: :lower)

      {:error, reason} ->
        raise RuntimeError, "secp256k1 signing failed: #{inspect(reason)}"
    end
  end

  @spec private_key!(String.t() | binary()) :: binary()
  def private_key!(<<"0x", hex::binary>>), do: private_key!(hex)

  def private_key!(<<_::binary-size(32)>> = private_key), do: private_key

  def private_key!(hex) when is_binary(hex) do
    with {:ok, key} <- Base.decode16(hex, case: :mixed),
         32 <- byte_size(key) do
      key
    else
      _ -> raise ArgumentError, "private key must be 32 bytes of hex"
    end
  end

  @spec uint256(String.t() | integer()) :: binary()
  def uint256(value) when is_binary(value), do: value |> String.to_integer() |> uint256()
  def uint256(value) when is_integer(value) and value >= 0, do: <<value::unsigned-big-256>>

  @spec uint8(String.t() | integer()) :: binary()
  def uint8(value) when is_binary(value), do: value |> String.to_integer() |> uint8()
  def uint8(value) when is_integer(value) and value in 0..255, do: uint256(value)

  @spec address(String.t()) :: binary()
  def address("0x" <> hex), do: address(hex)

  def address(hex) when is_binary(hex) do
    # An Ethereum address is exactly 20 bytes / 40 hex chars. Enforce the length
    # so a short or oversized value can never be silently encoded and signed as
    # the verifyingContract / maker / signer (fail closed, not open).
    with 40 <- String.length(hex),
         {int, ""} <- Integer.parse(hex, 16) do
      uint256(int)
    else
      _ -> raise ArgumentError, "address must be 20 bytes (40 hex chars)"
    end
  end

  @spec bytes32(String.t()) :: binary()
  def bytes32("0x" <> hex), do: bytes32(hex)

  def bytes32(hex) when is_binary(hex) do
    with 64 <- String.length(hex),
         {:ok, bytes} <- Base.decode16(hex, case: :mixed),
         32 <- byte_size(bytes) do
      bytes
    else
      _ -> raise ArgumentError, "bytes32 value must be 32 bytes of hex"
    end
  end

  @spec string_hash(String.t()) :: binary()
  def string_hash(value), do: hash(to_string(value))
end
