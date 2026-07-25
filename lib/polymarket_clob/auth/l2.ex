defmodule PolymarketClob.Auth.L2 do
  @moduledoc """
  Level 2 HMAC authentication for authenticated CLOB API requests.

  L2 auth signs `timestamp <> method <> request_path <> body` with the API secret
  returned by CLOB API-key derivation.
  """

  @doc """
  Computes the CLOB HMAC-SHA256 request signature.

  The API secret is URL-safe base64 encoded. The returned signature is also URL-safe
  base64 encoded with padding, matching the official Python client.
  """
  @spec sign(String.t(), String.t() | integer(), String.t(), String.t(), String.t() | nil) ::
          String.t()
  def sign(api_secret, timestamp, method, request_path, body \\ nil) do
    api_secret
    |> decode_secret!()
    |> then(&:crypto.mac(:hmac, :sha256, &1, message(timestamp, method, request_path, body)))
    |> Base.url_encode64(padding: true)
  end

  @doc """
  Builds L2 auth headers with an explicit, caller-supplied timestamp.

  Prefer this over `headers/7` whenever you need a specific timestamp: every
  positional argument has a stable meaning here, so the timestamp can never be
  mistaken for the HTTP method.
  """
  @spec headers_at(
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          String.t() | integer(),
          String.t(),
          String.t(),
          String.t() | nil
        ) :: map()
  def headers_at(
        address,
        api_key,
        api_secret,
        api_passphrase,
        timestamp,
        method,
        request_path,
        body
      ) do
    %{
      "POLY_ADDRESS" => address,
      "POLY_SIGNATURE" => sign(api_secret, timestamp, method, request_path, body),
      "POLY_TIMESTAMP" => to_string(timestamp),
      "POLY_API_KEY" => api_key,
      "POLY_PASSPHRASE" => api_passphrase
    }
  end

  @doc """
  Builds L2 auth headers using the current Unix timestamp.

  To supply your own timestamp, use `headers_at/8`. This arity intentionally
  omits the timestamp so a caller-supplied one can never be silently bound to
  the `method` positional and replaced by system time.
  """
  @spec headers(
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          String.t() | nil
        ) :: map()
  def headers(address, api_key, api_secret, api_passphrase, method, request_path, body \\ nil) do
    headers_at(
      address,
      api_key,
      api_secret,
      api_passphrase,
      :os.system_time(:second),
      method,
      request_path,
      body
    )
  end

  defp message(timestamp, method, request_path, nil) do
    "#{timestamp}#{method}#{request_path}"
  end

  defp message(timestamp, method, request_path, ""),
    do: message(timestamp, method, request_path, nil)

  defp message(timestamp, method, request_path, body) when is_binary(body) do
    "#{timestamp}#{method}#{request_path}#{String.replace(body, "'", ~s("))}"
  end

  defp decode_secret!(secret) do
    case Base.url_decode64(secret) do
      {:ok, decoded} ->
        decoded

      :error ->
        case Base.url_decode64(secret, padding: false) do
          {:ok, decoded} -> decoded
          :error -> raise ArgumentError, "api_secret must be URL-safe base64"
        end
    end
  end
end
