defmodule PolymarketClobTest do
  use ExUnit.Case, async: true

  import PolymarketClob.FixtureHelpers

  alias PolymarketClob.Client

  test "version/0 reports the package version from the application spec" do
    expected = Application.spec(:polymarket_clob, :vsn) |> to_string()

    assert PolymarketClob.version() == expected
    # Sanity-check it is a real, non-empty semver-ish string, not the old
    # hardcoded "0.1.0" placeholder that had drifted from mix.exs.
    assert expected =~ ~r/^\d+\.\d+\.\d+/
  end

  test "client/1 delegates to Client.new/1 and returns the same struct" do
    fixture = load_fixture!("clob_auth.json")

    facade = PolymarketClob.client(private_key: fixture["private_key"])
    direct = Client.new(private_key: fixture["private_key"])

    assert %Client{} = facade
    assert facade.address == direct.address
    assert facade.signature_type == direct.signature_type
    assert facade.private_key == direct.private_key
    assert facade.chain_id == direct.chain_id
  end

  test "client/1 forwards keyword opts unchanged" do
    fixture = load_fixture!("clob_auth.json")

    client =
      PolymarketClob.client(
        private_key: fixture["private_key"],
        api_key: "key",
        api_secret: "secret",
        api_passphrase: "passphrase",
        chain_id: 80_002
      )

    assert client.chain_id == 80_002
    assert Client.has_api_credentials?(client)
    assert client.signature_type == 2
  end
end
