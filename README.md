# NPayed

A standalone **day-trader style commodity Auction House terminal** for **World of Warcraft Forever** (`Interface: 16001`), inspired by Interactive Brokers Desktop.

> `NPayed` runs independently of `Sweep` with its own SavedVariables (`NPayedDB`, `NPayedCharDB`), keybindings (`NPAYED_*`), and slash commands (`/np`, `/npayed`). You can import an existing `SWEEP1` watchlist directly via **`TOOLS` → `Import List (or SWEEP1)`**.

## Features

- **2×2 Multi-Chart Grid**
  - Each of the 4 panes shows a **different watchlist item** with persisted pinned slots (`chartSlots`).
  - Switch any pane live between **Line + Area** (`L`) and **OHLC Candlesticks** (`C`).
  - Shared timeframe cycle (`15M` / `1H` / `4H` / `1D`) and page arrows (`<` / `>`) to flip through your watchlist 4 tickers at a time.
  - **Double-click** any pane to maximize `1×1 ↔ 2×2`.
  - **Right-click** any pane for `Item Settings`, `Scan Now`, `Pop Out`, `Switch Line/OHLC`, `Maximize / Grid`, and `Pause / Enable`.
  - Live **green border + `HIT` badge** when a pane's item is under `Max`, plus blue focus ring (`#2176ff`).
  - Both line and candle charts plot `Floor` (`F`), `Max` (`M`), and buy-zone tint; candles also plot `Avg Buy` (`B`), `Avg Sell` (`S`), SMA(5), `B`/`S` execution markers, and volume bars.
- **Pop-Out Multi-Window Charts**
  - Pooled up to 12 resizable pop-out chart windows with cascading layout, `<`/`>` cycling, `Clone`, and optional layout restore (`Keep`).
- **Favorites Watchlist**
  - Filter pills (`All` / `ON` / `Grp`), sorting (`manual` / `discount` / `hit` / `name`), sparklines, `[1]`–`[4]` chart pin indicators, live-scan amber tick bar, drift warnings (`!`), and right-click quick menu.
- **Right Quote & Order Entry Panel**
  - Live quote, depth, `Buy Order` / `Release` (2-tap sniping with `[!]` price-increase warning), 2×3 mode toggles (`AUTO`, `SUGGEST`, `LOCK ON`, `SKIP SCN`, `POST`, `SCAN`), clickable `Floor` / `Max Buy` quick-edit metrics, and a **scrollable `NPayed Tape`**.
- **Full Ledger & Analytics Tabs**
  - **Post:** Bag commodity seller, undercut scanner, `12h`/`24h`/`48h` duration, copper undercut control, and one-click cancel (`Cxl`).
  - **History:** Execution log with **Estimated P&L** and **Realized P&L** (auto-captured from sold owned auctions with `auctionID` deduplication) + CSV export.
  - **Progress & Leaderboard:** Cumulative P&L curve, hoverable daily P&L bars, and sortable per-item ROI leaderboard.
  - **Best Times:** Hoverable 24-hour local hit-rate and profit bars with best hour and 2-hour window recommendations.
  - **Gold:** Multi-character Net Liquidation curve, hoverable daily gold earned bars, and CSV export.
- **Safety, Alerts & Tools**
  - **Optional batch radar scanning** (`BATCH` toggle in watchlist header / Tools / `/np batch`, **off by default**): queries your enabled watchlist (`>= 4` items, up to 100 per chunk) via `C_AuctionHouse.SearchForItemKeys`, then drills down with `SendSearchQuery` in best-discount order (own-listing cooldown, `LOCK ON` bypass, empty-result guard, and automatic round-robin fallback).
  - **Low-latency buy pipeline:** dispatches `StartCommoditiesPurchase` / `ConfirmCommoditiesPurchase` before UI listeners, pauses pop-out charts and Tools redraws during active snipes, triggers scans directly on `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` (`0.05s` default floor), chains immediate `LOCK ON` re-scans, and offers hardware-event-safe smaller-quantity retries (`RETRY <qty>`) on price jumps.
  - **Optional `Leave 1` bait protection** (`leaveOneBait`, off by default, in **`TOOLS`** / `/np leave1`) caps `sweepQty` to `underMaxQty - 1` whenever you would otherwise clear the last under-max unit, keeping at least 1 unit visible on the AH (and skipping lone 1-unit bait listings).
  - ROI-driven `SUGGEST` mode (auto-scan + auto-apply safe `maxPct` nudges).
  - Gold reserve, session spend cap, adaptive scan backoff, and **one-click `Sync Drifting Floors`**.
  - Floating buy alert popup, Master-channel alert dings, BetterFishing-style `Mute Other Audio at AH`, and keybindable Mailbox Helper (`MAIL`).
  - Bottom-right proportional scale grip (`0.70`–`1.40`).

## Slash Commands

| Command | Description |
| --- | --- |
| `/np` or `/npayed` | Toggle the NPayed trading terminal |
| `/np add <item>` | Add item by name, ID, or link |
| `/np charts\|post\|history\|progress\|best\|gold` | Open a specific tab |
| `/np tools` | Open Settings & Safety modal |
| `/np suggest` | Preview ROI-driven `maxPct` suggestions |
| `/np export` / `/np import` | Export or import `NPAYED1`, `SWEEP1`, or Auctionator lists |
| `/np scale <0.7-1.4>` | Set terminal UI scale |
| `/np sound` / `/np mute` | Toggle alert dings / AH audio mute |
| `/np reserve <amt>` / `/np cap <amt>` / `/np roi <pct>` | Configure safety caps & target ROI |
| `/np scan <0.02-2.0>` | Show or set throttle-paced scan floor (default `0.05s`) |
| `/np retry <0-5>` | Show or set partial-qty retries on price jump (default `2`) |
| `/np batch [min]` | Toggle `SearchForItemKeys` batch radar (or set min items, default `4`) |
| `/np leave1` | Toggle `Leave 1 Bait Unit` (keep 1 under-max unit on the AH) |

## Keybindings (`ESC → Keybindings → NPayed`)

- `NPAYED_ACTION` — Buy Order (Get Price / Confirm)
- `NPAYED_RELEASE` — Release Lock / Cancel Order
- `NPAYED_TOGGLE` — Toggle NPayed Terminal
- `NPAYED_MAIL` — Mailbox Helper (Track & Soft-Interact)
