defmodule PolymarketClob.Client do
  @moduledoc """
  Client configuration for Polymarket CLOB calls and signing.
  """

  alias PolymarketClob.{Config, EIP712}

  @type t :: %__MODULE__{
          private_key: binary(),
          address: String.t(),
          chain_id: Config.chain_id(),
          api_key: String.t() | nil,
          api_secret: String.t() | nil,
          api_passphrase: String.t() | nil,
          funder: String.t() | nil,
          signature_type: 0 | 1 | 2 | 3,
          host: String.t(),
          data_api_host: String.t()
        }

  # Redact all signing/auth secrets from Inspect so a stray `inspect/1`,
  # `IO.inspect`, Logger metadata, or crash report never leaks the private key,
  # API secret, or passphrase in the clear.
  @derive {Inspect, except: [:private_key, :api_secret, :api_passphrase]}
  defstruct [
    :private_key,
    :address,
    :api_key,
    :api_secret,
    :api_passphrase,
    :funder,
    chain_id: 137,
    signature_type: 0,
    host: Config.clob_host(),
    data_api_host: Config.data_api_host()
  ]

  @doc """
  Builds a client from a private key and optional API credentials.

  If API credentials are present and `:signature_type` is not explicitly provided, the
  client defaults to signature type `2` (`POLY_GNOSIS_SAFE`), matching normal
  browser-derived Polymarket proxy wallets. Without API credentials it defaults to `0`
  (`EOA`).
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    validate_api_credentials!(opts)

    private_key =
      opts
      |> Keyword.fetch!(:private_key)
      |> EIP712.private_key!()

    %__MODULE__{
      private_key: private_key,
      address: derive_address(private_key),
      chain_id: Keyword.get(opts, :chain_id, 137),
      api_key: Keyword.get(opts, :api_key),
      api_secret: Keyword.get(opts, :api_secret),
      api_passphrase: Keyword.get(opts, :api_passphrase),
      funder: Keyword.get(opts, :funder),
      signature_type: signature_type(opts),
      host: Keyword.get(opts, :host, Config.clob_host()),
      data_api_host: Keyword.get(opts, :data_api_host, Config.data_api_host())
    }
  rescue
    KeyError -> raise ArgumentError, "missing required option :private_key"
  end

  @doc """
  Returns the funder address, falling back to the signer address.
  """
  @spec funder_address(t()) :: String.t()
  def funder_address(%__MODULE__{funder: nil, address: address}), do: address
  def funder_address(%__MODULE__{funder: funder}), do: funder

  @doc """
  Returns whether all L2 API credential fields are present.
  """
  @spec has_api_credentials?(t()) :: boolean()
  def has_api_credentials?(%__MODULE__{} = client) do
    present?(client.api_key) and present?(client.api_secret) and present?(client.api_passphrase)
  end

  @doc """
  Derives the EIP-55 checksum address for a raw private key.
  """
  @spec derive_address(binary()) :: String.t()
  def derive_address(<<_::binary-size(32)>> = private_key) do
    case ExSecp256k1.create_public_key(private_key) do
      {:ok, <<0x04, xy::binary-size(64)>>} ->
        <<_::binary-size(12), address_bytes::binary-size(20)>> = ExKeccak.hash_256(xy)
        checksum_address(address_bytes)

      {:ok, other} ->
        raise RuntimeError, "unexpected public key byte size: #{byte_size(other)}"

      :error ->
        raise RuntimeError, "failed to derive public key"
    end
  end

  defp signature_type(opts) do
    signature_type =
      if Keyword.has_key?(opts, :signature_type) do
        Keyword.fetch!(opts, :signature_type)
      else
        if complete_api_credentials?(opts) do
          Config.sig_type_poly_gnosis_safe()
        else
          Config.sig_type_eoa()
        end
      end

    if signature_type in 0..3 do
      signature_type
    else
      raise ArgumentError, "signature_type must be one of 0, 1, 2, or 3"
    end
  end

  defp validate_api_credentials!(opts) do
    present_keys =
      [:api_key, :api_secret, :api_passphrase]
      |> Enum.filter(&(Keyword.get(opts, &1) |> present?()))

    case present_keys do
      [] ->
        :ok

      [:api_key, :api_secret, :api_passphrase] ->
        :ok

      _ ->
        missing =
          [:api_key, :api_secret, :api_passphrase]
          |> Enum.reject(&(&1 in present_keys))
          |> Enum.map_join(", ", &inspect/1)

        raise ArgumentError,
              "partial API credentials are not allowed; missing #{missing}"
    end
  end

  defp complete_api_credentials?(opts) do
    present?(Keyword.get(opts, :api_key)) and
      present?(Keyword.get(opts, :api_secret)) and
      present?(Keyword.get(opts, :api_passphrase))
  end

  defp present?(value), do: is_binary(value) and value != ""

  defp checksum_address(address_bytes) do
    lower = Base.encode16(address_bytes, case: :lower)
    hash = ExKeccak.hash_256(lower) |> Base.encode16(case: :lower)

    checksummed =
      lower
      |> String.graphemes()
      |> Enum.with_index()
      |> Enum.map_join(fn {char, index} ->
        if String.at(hash, index) >= "8" do
          String.upcase(char)
        else
          char
        end
      end)

    "0x" <> checksummed
  end
end
