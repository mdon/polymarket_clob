defmodule PolymarketClob.Config do
  @moduledoc """
  Polymarket CLOB contract addresses and protocol constants.
  """

  @type chain_id :: 137 | 80_002

  @polygon %{
    exchange: "0xE111180000d2663C0091e4f400237545B87B996B",
    neg_risk_exchange: "0xe2222d279d744050d28e00520010520000310F59",
    collateral: "0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB",
    conditional_tokens: "0x4D97DCd97eC945f40cF65F87097ACe5EA0476045"
  }

  @amoy %{
    exchange: "0xE111180000d2663C0091e4f400237545B87B996B",
    neg_risk_exchange: "0xe2222d279d744050d28e00520010520000310F59",
    collateral: "0xC011a7E12a19f7B1f670d46F03B03f3342E82DFB",
    conditional_tokens: "0x69308FB512518e39F9b16112fA8d994F4e2Bf8bB"
  }

  @clob_host "https://clob.polymarket.com"
  @data_api_host "https://data-api.polymarket.com"
  @gamma_host "https://gamma-api.polymarket.com"
  @pre_cutover_clob_host "https://clob-v2.polymarket.com"

  @doc """
  Returns the current contract configuration for a supported chain.
  """
  @spec contract_config(chain_id()) :: map()
  def contract_config(137), do: @polygon
  def contract_config(80_002), do: @amoy

  def contract_config(chain_id) do
    raise ArgumentError, "unsupported chain_id: #{inspect(chain_id)}"
  end

  @doc """
  Returns the standard or negative-risk exchange address for EIP-712 order signing.
  """
  @spec exchange_address(chain_id(), keyword()) :: String.t()
  def exchange_address(chain_id, opts \\ []) do
    config = contract_config(chain_id)

    if Keyword.get(opts, :neg_risk, false) do
      config.neg_risk_exchange
    else
      config.exchange
    end
  end

  @doc "Current production CLOB host."
  @spec clob_host() :: String.t()
  def clob_host, do: @clob_host

  @doc "Current production Data API host."
  @spec data_api_host() :: String.t()
  def data_api_host, do: @data_api_host

  @doc """
  Gamma API host — the markets/events catalog. This is where market
  *discovery* lives (active markets, recurring series like the 5-minute
  BTC Up/Down markets); the CLOB host only serves order books, prices,
  and the reward-bearing `sampling-markets` subset.
  """
  @spec gamma_host() :: String.t()
  def gamma_host, do: @gamma_host

  @doc "Temporary pre-cutover CLOB host retained for fixture/debug workflows."
  @spec pre_cutover_clob_host() :: String.t()
  def pre_cutover_clob_host, do: @pre_cutover_clob_host

  @doc "EOA signature type."
  @spec sig_type_eoa() :: 0
  def sig_type_eoa, do: 0

  @doc "Polymarket proxy signature type."
  @spec sig_type_poly_proxy() :: 1
  def sig_type_poly_proxy, do: 1

  @doc "Polymarket Gnosis Safe signature type."
  @spec sig_type_poly_gnosis_safe() :: 2
  def sig_type_poly_gnosis_safe, do: 2

  @doc "EIP-1271 smart contract wallet signature type."
  @spec sig_type_poly_1271() :: 3
  def sig_type_poly_1271, do: 3

  @doc "Buy side constant."
  @spec side_buy() :: 0
  def side_buy, do: 0

  @doc "Sell side constant."
  @spec side_sell() :: 1
  def side_sell, do: 1

  @doc "Zero bytes32 value used by the official clients for empty metadata/builder."
  @spec bytes32_zero() :: String.t()
  def bytes32_zero do
    "0x0000000000000000000000000000000000000000000000000000000000000000"
  end
end
