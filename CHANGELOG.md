# NPayed Changelog

## 2026-12-30 — Batch Scan Radar & Buy-Speed Pack

### Batch Scan Radar (`SearchForItemKeys`)
- Added optional batch scanning (`batchScan = true`, `batchMinItems = 4`) in `Core/Config.lua` and `Core/Engine.lua`.
- Uses `C_AuctionHouse.SearchForItemKeys` (up to 100 items per chunk, rotating across passes) to check the entire enabled watchlist in one throttled AH query and update every item's `lastLow`, `totalQty`, `checkCount`, and price history.
- When one or more items dip to `minPrice <= maxPrice`, immediately queues targeted `SendSearchQuery` drill-downs ordered by highest discount % first to verify non-own stock, quantity tiers, and trigger the normal 2-tap buy flow.
- Includes safeguards:
  - `LOCK ON` bypasses batch scanning to query the locked item directly.
  - Own-listing false-positive cooldown (`5s` per item at the same `minPrice` when `containsOwnerItem` is true and drill-down finds no non-own cheap stock).
  - Autocomplete priority: pending `SendBrowseQuery` clears `batchScanning` so browse results never mix with batch results.
  - Automatic circuit-breaker fallback to round-robin `SendSearchQuery` if `SearchForItemKeys` is unavailable, errors, or times out twice consecutively.
- Lights up all rows in the active batch with the amber scan tick in `UI/Terminal.lua`.
- Added `/np batch [min]` command in `Main.lua` to toggle batch scanning or adjust `batchMinItems` (resets the circuit breaker when turned back on).

### Buy-Speed & Reliability Pack
- Dispatched `StartCommoditiesPurchase` and `ConfirmCommoditiesPurchase` **before** calling `FireUpdate()` in `E.ActionClick()` (`Core/Engine.lua`) so taps hit the server before UI listeners run.
- Added shared `E.IsSnipeActive()` helper and paused `P.RefreshPopouts()` / `P.RefreshTools()` in `UI/Popups.lua` during active snipes (keeping only `P.UpdateBuyPopup()` live).
- Triggered `E.SendNextScan()` (and queued browse queries) directly on `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` instead of waiting for `OnUpdate`.
- Lowered default `scanInterval` from `0.25s` to `0.05s` with a one-time `fastScanMigrated` upgrade for existing SavedVariables and preserved it against Sweep's legacy `0.25s` during `ImportFromSweepDB()`.
- Added `ChainLockScan()` to immediately re-scan `lockItemID` after purchase success, failure, price-unavailable, or exhausted price-jump cancel when throttle is ready.
- Added hardware-event-safe partial-quantity retry (`partialRetryMax = 2`) when a multi-unit quote jumps over `maxUnitPrice`, halving `qty` down to `minQty` and showing `RETRY <qty>` instead of discarding the entire order on the first jump.
- Added `/np scan <0.02-2.0>` and `/np retry <0-5>` commands in `Main.lua`.

### Verification
- `luac -p` syntax check passed across all modified Lua files.
- Headless `luajit` suites passed:
  - `test_batch_scan.lua`: 9/9 checks passed (single-batch query, missing-item handling, best-discount drill ordering, own-listing cooldown, `LOCK ON` bypass, below-threshold round-robin, error fallback, timeout circuit breaker, autocomplete isolation).
  - `test_buy_speed.lua`: 9/9 checks passed (legacy migration, throttle dispatch, API-before-UI order, partial-qty retries, no false price-rise warning, lock-scan chaining, pop-out/tools pause, Sweep sync guard).
