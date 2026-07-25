defmodule PolymarketClob.FixtureHelpers do
  @moduledoc false

  def load_fixture!(name) do
    path = Path.expand("../fixtures/parity/#{name}", __DIR__)

    path
    |> File.read!()
    |> Jason.decode!()
  end
end
