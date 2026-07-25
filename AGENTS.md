# polymarket_clob — Standalone CLOB Client

This is the first implementation target.

`polymarket_clob` should be a standalone Hex package for the Polymarket CLOB v2 API.
It is useful for developers who want trading/orderbook/auth functionality without the full
SDK or bot.

## Responsibilities

- Client struct and config.
- CLOB HTTP wrapper.
- L1 API-key auth with v2 `nonce`.
- L2 HMAC request auth.
- v2 EIP-712 order builder and signer.
- Python/TypeScript parity fixtures for auth and orders.
- Order placement, cancellation, query, and fills.
- Balance and allowance endpoints.
- CLOB market info:
  - tick size
  - neg risk
  - market fee parameters
- Public order book and price endpoints.
- CLOB market/user WebSockets where they are CLOB-specific.

## Non-Responsibilities

- Gamma market discovery.
- Data API activity normalization.
- RTDS.
- CTF redeem/merge/split.
- pUSD wrap/unwrap.
- Paper trading.
- Bot strategies.
- Ecto/Phoenix/Oban/Telegram/guardrails.

## Critical Rules

- Match official Python/TypeScript v2 clients byte-for-byte for signing/auth fixtures.
- Do not change proven float rounding semantics to Decimal.
- Keep dependencies minimal.
- Do not depend on `polymarket`, `paper_ex`, `paper_ex_polymarket`, or the bot.
- Fail closed on uncertain signing inputs such as neg-risk/market fee data.

## Fixture Policy

Before trusting live usage, generate and check in official-client fixtures for:

- v2 signed orders;
- ClobAuth with nonce;
- typed-data domain/message where possible;
- balance/allowance response shape;
- market info / fee response shape;
- order placement response shape if safely obtainable.

Python/TypeScript are temporary fixture generators only, not runtime dependencies.

## Source Material

Read-only source material:

- `/Users/maxdon/Desktop/Elixir/polymarket_clob/`
- `/Users/maxdon/Desktop/Elixir/polymarket_bot/lib/polymarket_bot/clients/clob_trading.ex`
- `/Users/maxdon/Desktop/Elixir/polymarket_bot/lib/polymarket_bot/clients/clob.ex`

Copy/extract code. Do not modify the existing bot or old client unless explicitly asked.

## Publish Bar

- `mix format`
- `mix compile --warnings-as-errors`
- `mix test`
- `mix credo --strict`
- public docs/specs for public APIs
- checked-in parity fixtures
- examples for auth, order book, and placing/cancelling orders

