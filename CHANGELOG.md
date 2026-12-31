# NPayed Changelog

## 2026-12-30 — README Screenshots

### Added
- Added three in-game screenshots under `docs/images/`:
  - `charts-grid.png` (2×2 multi-chart trading terminal)
  - `history-ledger.png` (execution ledger with `BUY` / `POST` / `SOLD` realized P&L)
  - `best-times.png` (Best Times analytics with day-of-week filters)
- Embedded them in `README.md` with a hero banner and Screenshots section.

## 2026-12-30 — Day-of-Week Support in Best Times

### Added
- Added `U.LocalWeekday()`, `U.WeekdayShort()`, and `U.WeekdayName()` helpers in `Core/Util.lua` (`1=Sun`..`7=Sat`).
- Added `weekdayHourlyStats[1..7][0..23]` in `Core/Config.lua` (also included in `ImportFromSweepDB()` and cleared by `ClearTimeStats()`).
- Updated `C.RecordHourlyCheck()`, `C.RecordHourlyEvent()`, and `C.RecordHourlyBuy()` to record into both the all-days `hourlyStats` rollup (preserving existing historical data) and `weekdayHourlyStats`.
- Extended `C.GetBestScanTimes(metric, dayFilter)` to support `"all"`, `"weekday"` (Mon–Fri), `"weekend"` (Sat–Sun), or individual days `1..7`, and to return `bestDay` and `weekdaySummary[1..7]`.
- Added day-of-week filter pills (`All`, `Wk`, `End`, `Sun`–`Sat`) with per-day hover tooltips, today highlight, dynamic chart/header labels, and a `Best Day` readout inside the **Best Times** tab (`UI/Terminal.lua`).

### Verification
- `luac -p` syntax check passed across all modified Lua files.
- Headless `luajit` suites passed (`test_best_times.lua`, `test_leave_one.lua`, `test_batch_scan.lua`, `test_buy_speed.lua`).

## 2026-12-30 — GitHub Repository Setup & Documentation

### Added
- Connected local repository to `git@github.com:itspaul-a/NPayed.git` (`origin/main`), preserving full commit history.
- Expanded `README.md` with full feature breakdown, installation & Sweep sync steps, complete slash commands & keybindings tables, CSV export schemas, project layout, and compliance notes.
- Added `.gitignore` for macOS metadata, editor files, and logs.

## 2026-12-30 — Optional Leave 1 Bait Unit Toggle

### Added
- Added global `leaveOneBait = false` option in `Core/Config.lua` (also respects optional per-item `entry.leaveOneBait`).
- Updated `E.EvaluateCommodityResults()` (`Core/Engine.lua`) to cap `sweepQty` to `underMaxQty - 1` when `leaveOneBait` is enabled and the sweep would otherwise clear every unit under `maxPrice`. Subtracts `lastTakenPrice` (top swept unit, matching WoW's lowest-first purchase order) so `sweepCost` and `sweepAvg` stay exact, and leaves lone 1-unit bait listings untouched (`sweepQty = 0`).
- Added **`Leave 1 Bait Unit`** checkbox in **`TOOLS` → Settings & Safety** (`UI/Popups.lua`).
- Added **`/np leave1`** (alias **`/np bait`**) command in `Main.lua`.

### Verification
- `luac -p` syntax check passed across all modified Lua files.
- Headless `luajit` tests passed (`test_leave_one.lua`, `test_batch_scan.lua`, `test_buy_speed.lua`).

## 2026-12-30 — Make Batch Scan Opt-In with UI Toggle & Empty-Result Guard

### Fixes & Changes
- Made `batchScan` **off by default** (`false`) with a one-time `batchOptInMigrated` check in `Core/Config.lua` so players who got the initial auto-on default return immediately to direct round-robin `SendSearchQuery` (no extra drill-down hop or stale browse-cache misses).
- Added clickable **`BATCH`** toggle button directly in the watchlist filter header (`UI/Terminal.lua`) with tooltip, plus a **`Batch Scan Radar`** checkbox in **`TOOLS` → `Settings & Safety`** (`UI/Popups.lua`). Both share `E.SetBatchScan()` / `E.ToggleBatchScan()` in `Core/Engine.lua` along with `/np batch`.
- Fixed a silent 0-hit bug in `E.ProcessBatchResults()` (`Core/Engine.lua`): if `SearchForItemKeys` returns `{}` or zero matching `itemKey` rows (`seenCount == 0`), it previously reset `batchFailStreak = 0` and marked every item as `0` supply forever. It now preserves existing prices, logs `Batch matched 0/N items (raw rows: R)` to the tape, and auto-disables `batchScan` back to round-robin after 2 consecutive empty responses.
- Added a one-time diagnostic tape line (`Batch radar matched X/N items (D dips)`) on the first successful batch scan when toggled on so you can verify live WoW Forever (`16001`) results immediately.

### Verification
- `luac -p` syntax check passed across all modified Lua files.
- `test_batch_scan.lua`: 11/11 checks passed (including opt-in migration, empty-result guard preserving `lastLow` + auto-disabling after 2 misses, and clean live toggling back to round-robin).
- `test_buy_speed.lua`: 9/9 checks passed.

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
