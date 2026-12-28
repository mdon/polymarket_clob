defmodule PolymarketClob.HTTP do
  @moduledoc """
  Thin Req wrapper for Polymarket CLOB HTTP calls.

  Endpoint modules should build on this layer. It owns JSON byte encoding, timeout/retry
  defaults, L2 auth header injection for private requests, and normalized error returns.
  """

  alias PolymarketClob.Auth.L2
  alias PolymarketClob.{Client, Config, Error}

  @default_timeout 15_000
  @default_retries 2

  @type result :: {:ok, term()} | {:error, Error.t()}

  @doc """
  Performs a public unauthenticated request.
  """
  @spec public_request(atom(), String.t(), keyword()) :: result()
  def public_request(method, path, opts \\ []) do
    {body, opts} = Keyword.pop(opts, :body)
    opts = Keyword.put(opts, :body, encode_body(body))
    path = path_with_query(path, Keyword.get(opts, :params))

    request(:public, method, host(opts), path, opts, [])
  end

  @doc """
  Performs a private authenticated request using L2 CLOB credentials.
  """
  @spec private_request(Client.t(), atom(), String.t(), keyword()) :: result()
  def private_request(%Client{} = client, method, path, opts \\ []) do
    if Client.has_api_credentials?(client) do
      {body, opts} = Keyword.pop(opts, :body)
      encoded_body = encode_body(body)
      signed_path = Keyword.get(opts, :sign_path, base_path(path))
      request_path = path_with_query(path, Keyword.get(opts, :params))
      timestamp = Keyword.get(opts, :timestamp, :os.system_time(:second))
      opts = Keyword.delete(opts, :timestamp)

      headers =
        client.address
        |> L2.headers_at(
          client.api_key,
          client.api_secret,
          client.api_passphrase,
          timestamp,
          method |> to_string() |> String.upcase(),
          signed_path,
          encoded_body
        )
        |> Map.to_list()

      opts =
        opts
        |> Keyword.put(:body, encoded_body)
        |> Keyword.update(:headers, headers, &(headers ++ &1))

      request(:private, method, Keyword.get(opts, :host, client.host), request_path, opts, [])
    else
      {:error,
       %Error{
         reason: :auth_error,
         message: "private requests require api_key, api_secret, and api_passphrase",
         request_path: path
       }}
    end
  end

  @doc """
  Encodes request bodies into the exact JSON bytes used for HMAC signing.
  """
  @spec encode_body(term()) :: String.t() | nil
  def encode_body(nil), do: nil
  def encode_body(body) when is_binary(body), do: body
  def encode_body(body), do: Jason.encode!(body)

  defp request(scope, method, host, path, opts, headers) do
    {body, opts} = Keyword.pop(opts, :body)

    headers =
      headers
      |> add_json_headers(body)
      |> Kernel.++(Keyword.get(opts, :headers, []))

    req_opts =
      [
        method: method,
        url: url(host, path),
        body: body,
        headers: headers,
        receive_timeout: Keyword.get(opts, :timeout, @default_timeout),
        retry: Keyword.get(opts, :retry, default_retry(scope, method)),
        max_retries: Keyword.get(opts, :max_retries, @default_retries)
      ]
      |> Kernel.++(redirect_opts(scope))
      |> maybe_put(:plug, Keyword.get(opts, :plug))

    req_opts
    |> Req.request()
    |> normalize(path)
  end

  # Public only so the tests can feed it results the locked Req version
  # cannot produce (Req 0.8's %JSON.DecodeError{}); not part of the API.
  @doc false
  def normalize(result, path)

  def normalize({:ok, %Req.Response{status: status, body: body}}, _path)
      when status in 200..299 do
    {:ok, body}
  end

  def normalize({:ok, %Req.Response{status: status, body: body}}, path) do
    {:error,
     %Error{
       reason: :http_error,
       status: status,
       message: error_message(body, status),
       body: body,
       request_path: path
     }}
  end

  # Req up to 0.7 decodes JSON with Jason; Req 0.8 (Elixir's JSON) returns
  # %JSON.DecodeError{} instead. Both are a body that was not valid JSON.
  def normalize({:error, %struct{} = error}, path)
      when struct in [Jason.DecodeError, JSON.DecodeError] do
    {:error,
     %Error{
       reason: :decode_error,
       message: Exception.message(error),
       request_path: path
     }}
  end

  def normalize({:error, error}, path) do
    {:error,
     %Error{
       reason: :transport_error,
       message: Exception.message(error),
       body: error,
       request_path: path
     }}
  end

  # Never follow redirects on authenticated requests. Req's cross-host
  # credential stripping only removes the standard `authorization` header, not
  # Polymarket's custom `POLY_API_KEY` / `POLY_PASSPHRASE` / `POLY_SIGNATURE`
  # headers, so a 3xx from the CLOB host to another origin would leak the API
  # key and passphrase to the redirect target. The CLOB API does not
  # legitimately redirect. Public (unauthenticated) requests carry no secrets,
  # so they keep Req's default redirect behavior for normal market-data flows.
  defp redirect_opts(:private), do: [redirect: false]
  defp redirect_opts(_scope), do: []

  defp host(opts), do: Keyword.get(opts, :host, Config.clob_host())

  defp url(host, path),
    do: String.trim_trailing(host, "/") <> "/" <> String.trim_leading(path, "/")

  defp path_with_query(path, nil), do: path
  defp path_with_query(path, []), do: path

  defp path_with_query(path, params) do
    query = URI.encode_query(params)

    cond do
      query == "" -> path
      String.contains?(path, "?") -> path <> "&" <> query
      true -> path <> "?" <> query
    end
  end

  defp base_path(path) do
    path
    |> String.split("?", parts: 2)
    |> List.first()
  end

  defp default_retry(:public, method) do
    if method_name(method) == "GET", do: :transient, else: false
  end

  defp default_retry(:private, method) do
    if method_name(method) == "GET", do: :transient, else: false
  end

  defp default_retry(_scope, _method), do: false

  defp method_name(method), do: method |> to_string() |> String.upcase()

  defp add_json_headers(headers, nil), do: headers

  defp add_json_headers(headers, _body) do
    [{"content-type", "application/json"} | headers]
  end

  defp maybe_put(opts, _key, nil), do: opts
  defp maybe_put(opts, key, value), do: Keyword.put(opts, key, value)

  defp error_message(%{"error" => error}, _status) when is_binary(error), do: error
  defp error_message(%{"message" => message}, _status) when is_binary(message), do: message
  defp error_message(body, _status) when is_binary(body) and body != "", do: body
  defp error_message(_body, status), do: "HTTP #{status}"
end
