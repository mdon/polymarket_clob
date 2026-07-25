defmodule PolymarketClob.Auth.L1 do
  @moduledoc """
  Level 1 EIP-712 authentication for CLOB API-key derivation.

  Polymarket's current ClobAuth message includes `nonce`; omitting it produces
  signatures that do not match the official v2 clients.
  """

  alias PolymarketClob.EIP712

  @domain_name "ClobAuthDomain"
  @domain_version "1"
  @message "This message attests that I control the given wallet"

  @domain_type_hash EIP712.hash("EIP712Domain(string name,string version,uint256 chainId)")
  @struct_type_hash EIP712.hash(
                      "ClobAuth(address address,string timestamp,uint256 nonce,string message)"
                    )
  @domain_name_hash EIP712.hash(@domain_name)
  @domain_version_hash EIP712.hash(@domain_version)
  @message_hash EIP712.hash(@message)

  @doc """
  Signs a ClobAuth message and returns a `0x`-prefixed Ethereum signature.
  """
  @spec sign(String.t() | binary(), String.t(), integer(), integer(), integer()) :: String.t()
  def sign(private_key, address, chain_id, timestamp, nonce) do
    domain_separator = domain_separator(chain_id)
    auth_hash = struct_hash(address, timestamp, nonce)
    digest = EIP712.hash(<<0x19, 0x01>> <> domain_separator <> auth_hash)

    private_key
    |> EIP712.private_key!()
    |> then(&EIP712.sign_hash(digest, &1))
  end

  @doc """
  Builds L1 auth headers for an explicit, caller-supplied timestamp.

  Prefer this over `headers/4` whenever you need a specific timestamp: every
  positional argument has a stable meaning here, so the timestamp can never be
  mistaken for the nonce.
  """
  @spec headers_at(String.t() | binary(), String.t(), integer(), integer(), integer()) :: map()
  def headers_at(private_key, address, chain_id, timestamp, nonce) do
    %{
      "POLY_ADDRESS" => address,
      "POLY_SIGNATURE" => sign(private_key, address, chain_id, timestamp, nonce),
      "POLY_TIMESTAMP" => to_string(timestamp),
      "POLY_NONCE" => to_string(nonce)
    }
  end

  @doc """
  Builds L1 auth headers using the current Unix timestamp.

  To supply your own timestamp, use `headers_at/5`. This arity intentionally
  takes only the nonce as its last argument so a caller-supplied timestamp can
  never be silently bound to the wrong positional and replaced by system time.
  """
  @spec headers(String.t() | binary(), String.t(), integer(), integer()) :: map()
  def headers(private_key, address, chain_id, nonce \\ 0) do
    headers_at(private_key, address, chain_id, :os.system_time(:second), nonce)
  end

  @doc false
  @spec domain_separator(integer()) :: binary()
  def domain_separator(chain_id) do
    EIP712.hash(
      @domain_type_hash <>
        @domain_name_hash <>
        @domain_version_hash <>
        EIP712.uint256(chain_id)
    )
  end

  @doc false
  @spec struct_hash(String.t(), integer(), integer()) :: binary()
  def struct_hash(address, timestamp, nonce) do
    EIP712.hash(
      @struct_type_hash <>
        EIP712.address(address) <>
        EIP712.string_hash(to_string(timestamp)) <>
        EIP712.uint256(nonce) <>
        @message_hash
    )
  end
end
