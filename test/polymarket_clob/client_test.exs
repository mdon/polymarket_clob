defmodule PolymarketClob.ClientTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.{Client, Config, EIP712}

  test "derives signer address from hex private key" do
    fixture = load_fixture!("clob_auth.json")

    client = Client.new(private_key: fixture["private_key"])

    assert client.address == fixture["address"]
    assert client.private_key == EIP712.private_key!(fixture["private_key"])
  end

  test "accepts a raw 32-byte private key binary" do
    fixture = load_fixture!("clob_auth.json")
    private_key = EIP712.private_key!(fixture["private_key"])

    client = Client.new(private_key: private_key)

    assert client.address == fixture["address"]
    assert client.private_key == private_key
  end

  test "defaults to EOA signature type without API credentials" do
    fixture = load_fixture!("clob_auth.json")

    client = Client.new(private_key: fixture["private_key"])

    assert client.signature_type == Config.sig_type_eoa()
    refute Client.has_api_credentials?(client)
  end

  test "defaults to Gnosis Safe signature type when API credentials are present" do
    fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: fixture["private_key"],
        api_key: "key",
        api_secret: "secret",
        api_passphrase: "passphrase"
      )

    assert client.signature_type == Config.sig_type_poly_gnosis_safe()
    assert Client.has_api_credentials?(client)
  end

  test "allows explicit signature type override" do
    fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: fixture["private_key"],
        signature_type: Config.sig_type_poly_1271()
      )

    assert client.signature_type == Config.sig_type_poly_1271()
  end

  test "rejects invalid explicit signature type" do
    fixture = load_fixture!("clob_auth.json")

    assert_raise ArgumentError, ~r/signature_type must be one of 0, 1, 2, or 3/, fn ->
      Client.new(private_key: fixture["private_key"], signature_type: 4)
    end
  end

  test "rejects partial API credentials" do
    fixture = load_fixture!("clob_auth.json")

    assert_raise ArgumentError, ~r/partial API credentials/, fn ->
      Client.new(private_key: fixture["private_key"], api_key: "key")
    end

    assert_raise ArgumentError, ~r/partial API credentials/, fn ->
      Client.new(
        private_key: fixture["private_key"],
        api_key: "key",
        api_secret: "secret"
      )
    end
  end

  test "funder address defaults to signer address" do
    fixture = load_fixture!("clob_auth.json")

    client = Client.new(private_key: fixture["private_key"])

    assert Client.funder_address(client) == fixture["address"]
  end

  test "uses configured funder address" do
    fixture = load_fixture!("clob_auth.json")
    funder = "0x1111111111111111111111111111111111111111"

    client = Client.new(private_key: fixture["private_key"], funder: funder)

    assert Client.funder_address(client) == funder
  end

  test "inspect redacts signing secrets" do
    fixture = load_fixture!("clob_auth.json")

    client =
      Client.new(
        private_key: fixture["private_key"],
        api_key: "public-key",
        api_secret: "SUPERSECRET",
        api_passphrase: "TOPSECRETPASS"
      )

    inspected = inspect(client)

    # Secrets must never appear in the clear.
    refute inspected =~ "SUPERSECRET"
    refute inspected =~ "TOPSECRETPASS"
    refute inspected =~ Base.encode16(client.private_key, case: :lower)
    assert inspected =~ "..."

    # Non-secret fields should still be visible for debugging.
    assert inspected =~ "public-key"
    assert inspected =~ client.address
  end
end
