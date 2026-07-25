# polymarket_clob Package Plan

Status: planned standalone Hex package.

Purpose: low-level Polymarket CLOB client for Elixir.

Use this package if you want to trade or read from the Polymarket CLOB without using the
full SDK or the bot.

## Responsibilities

- Client struct and config.
- CLOB HTTP wrapper.
- L1 API-key auth with v2 `nonce`.
- L2 HMAC request auth.
- v2 EIP-712 order builder and signer.
- Python/TypeScript parity fixtures for auth and orders.
- Order placement, cancellation, and queries.
- Fills and order status.
- Balance and allowance endpoints.
- CLOB market parameters:
  - tick size
  - neg risk
  - clob market info / fee parameters
- Public order book and price endpoints.
- CLOB market/user WebSockets.

## Non-Responsibilities

- Gamma market discovery.
- Data API normalization.
- RTDS.
- CTF redeem/merge/split.
- pUSD wrap/unwrap.
- Paper trading.
- Bot strategies, guardrails, dashboard, Telegram, Oban, or Ecto persistence.

## V2 Blockers

- Signed order parity with official v2 clients.
- ClobAuth parity with `POLY_NONCE`.
- Request body shape for v2 `/order`.
- Fee model transition away from signed `feeRateBps`.
- Response-shape fixtures for balances, order placement, fills, and market info.

## Publish Bar

- `mix format`
- `mix compile --warnings-as-errors`
- `mix test`
- `mix credo --strict`
- parity fixtures checked in
- public docs/specs for public functions
- examples for auth, order book, and placing/cancelling orders

