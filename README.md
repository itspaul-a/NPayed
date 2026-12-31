# NPayed

> A day-trader style commodity Auction House terminal for **World of Warcraft Forever** (`Interface: 16001`), inspired by Interactive Brokers Desktop.

`NPayed` runs independently with its own SavedVariables (`NPayedDB`, `NPayedCharDB`), keybindings (`NPAYED_*`), and slash commands (`/np`, `/npayed`). It supports optional external price hints from **Auctionator** / **TradeSkillMaster** and one-way watchlist/history sync from **Sweep**.

![NPayed 2×2 Multi-Chart Trading Terminal](docs/images/charts-grid.png)

*2×2 live multi-chart terminal mixing **Line + Area** and **OHLC Candlestick** charts with `SMA(5)`, `B`/`S` execution markers, volume bars, `Floor` / `Max` / `Avg Buy` / `Avg Sell` reference tags, watchlist sparklines, `BATCH` toggle, quote panel, and the live **NPayed Tape**.*

---

## Screenshots

### Execution Ledger (`History`)
Tracks every `BUY`, `POST`, and auto-captured `SOLD` fill with **Estimated P&L**, **Realized P&L**, and one-click **Export CSV**.

![NPayed Execution History Ledger](docs/images/history-ledger.png)

### Best Times to Scan (`Best Times`)
24-hour local hit-rate and profit bars with empirical-Bayes smoothing, rolling 2-hour window highlights, `Best Day` readout, and day-of-week filter pills (`All` / `Wk` / `End` / `Sun`–`Sat`).

![NPayed Best Times Analytics](docs/images/best-times.png)

---

## Features

### Multi-Chart Trading Terminal
- **2×2 Multi-Chart Grid** — Each pane displays a distinct watchlist item with persisted pinned slots (`chartSlots`).
  - Switch any pane live between **Line + Area** (`L`) and **OHLC Candlesticks** (`C`).
  - Shared timeframe cycle (`15M` / `1H` / `4H` / `1D`) and page arrows (`<` / `>`).
  - **Double-click** any pane to toggle `1×1 ↔ 2×2` maximize.
  - **Right-click** any pane for `Item Settings`, `Scan Now`, `Pop Out`, `Switch Line/OHLC`, `Maximize / Grid`, and `Pause / Enable`.
  - Live green border + `HIT` badge when an item is under `Max`, plus blue focus ring (`#2176ff`).
  - Plots `Floor` (`F`), `Max` (`M`), buy-zone tint, `Avg Buy` (`B`), `Avg Sell` (`S`), optional `SMA(5)`, execution markers, and volume bars.
- **Pop-Out Multi-Window Charts** — Pooled up to 12 resizable pop-out chart windows with cascading placement, `<`/`>` ticker cycling, `Clone`, and optional layout restore (`Keep`).

### Watchlist & Order Execution
- **Favorites Watchlist** — Filter pills (`All` / `ON` / `Grp`), sorting (`manual` / `discount` / `hit` / `name`), sparklines, `[1]`–`[4]` chart pin indicators, amber live-scan tick bar, drift warnings (`!`), and right-click quick menu.
- **Live AH Browse Autocomplete** — Typing in the add-item bar queries `SendBrowseQuery` (when AH is open) and indexes up to 1,500 known items.
- **Right Quote & Order Entry Panel** — Live quote, depth (`Ask≤Max`, `5%`, `10%`), `Buy Order` / `Release`, 2×3 mode toggles (`AUTO`, `SUGGEST`, `LOCK ON`, `SKIP SCN`, `POST`, `SCAN`), clickable `Floor` / `Max Buy` quick-edit metrics, `search / price / buy` latency readout, and a scrollable **NPayed Tape**.
- **Low-Latency 2-Tap Buy Pipeline**
  - Dispatches `StartCommoditiesPurchase` / `ConfirmCommoditiesPurchase` **before** UI listeners (`FireUpdate()`) run.
  - Pauses the 2×2 grid, pop-out charts, and Tools modal during active snipes — only the floating **Buy Alert Popup** updates.
  - Event-driven scanning triggered directly on `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` (`0.05s` default floor, tunable via `/np scan`).
  - Immediate `LOCK ON` re-scan chaining (`ChainLockScan()`) after buy success, failure, price-unavailable, or exhausted retry.
  - **Partial-quantity retries** (`RETRY <qty>`, default `2` via `/np retry`) halve `qty` down to `minQty` on multi-unit price jumps instead of discarding the entire order immediately.
  - Surfaces exact Blizzard rejection and UI error messages in the tape and chat.
- **Optional Batch Scan Radar (`BATCH`)** — Off by default (toggle in the watchlist header, **`TOOLS`**, or `/np batch [min]`). Queries enabled items (`>= 4` items, up to 100 per chunk) via `C_AuctionHouse.SearchForItemKeys`, then drills down dips with `SendSearchQuery` in best-discount order. Includes a 5s own-listing cooldown, `LOCK ON` bypass, autocomplete isolation, empty-result protection, and automatic fallback to direct round-robin.
- **Optional Leave 1 Bait Unit (`leaveOneBait`)** — Off by default (toggle in **`TOOLS`** or `/np leave1`). Caps `sweepQty` to `underMaxQty - 1` whenever a sweep would otherwise clear every under-max unit, leaving 1 unit visible on the AH (and skipping lone 1-unit bait listings). Supports per-item overrides (`entry.leaveOneBait`).

### Selling, Ledger & Analytics Tabs
- **Post** — Bag commodity seller with undercut scanner, `12h` / `24h` / `48h` duration, copper undercut control (defaults to `0c` for LIFO matching), floor clamping (`postFloorPct`), and one-click cancel (`Cxl`).
- **History** — Execution log tracking `BUY` and `POST` records, **Estimated P&L** (net of 5% AH cut vs. Floor), and **Realized P&L** (auto-captured from sold owned auctions with `auctionID` deduplication) + CSV export.
- **Progress & Leaderboard** — Cumulative P&L curve, hoverable daily P&L bars, and sortable per-item ROI leaderboard + CSV export.
- **Best Times** — Hoverable 24-hour local hit-rate and profit bars with day-of-week filtering (`All` / `Wk` Mon–Fri / `End` Sat–Sun / `Sun`–`Sat`), hover tooltips per weekday, `Best Day` readout, and best hour / 2-hour window highlights.
- **Gold** — Multi-character Net Liquidation curve, daily OHLC/flow tracking, and CSV export.

### Safety, Alerts & Quality of Life
- **ROI-Driven `SUGGEST` Mode** — Auto-scans and applies bounded `maxPct` nudges (snapshots and restores your baseline defaults when toggled off).
- **Safety Caps** — Configurable `goldReserve`, `sessionSpendCap`, adaptive empty-item scan backoff, and one-click **`Sync Drifting Floors`**.
- **Alerts & Audio** — Floating Buy Alert Popup with countdown bar and `[!]` price-rise warning, Master-channel dings, and BetterFishing-style **Mute Other Audio at AH** with crash-recovery CVar restoration.
- **Mailbox Helper (`MAIL`)** — One-click / keybindable minimap mailbox tracking and soft-interact helper.
- **Proportional Scale Grip** — Bottom-right resize handle (`0.70`–`1.40`).

---

## Installation

1. Clone or copy this repository into your WoW Forever AddOns directory so the folder is named **`NPayed`**:
   ```bash
   cd "/Applications/World of Warcraft/_forever_/Interface/AddOns"
   git clone git@github.com:itspaul-a/NPayed.git NPayed
   ```
   *(On Windows, clone into `<WoW>\_forever_\Interface\AddOns\NPayed`.)*
2. Restart World of Warcraft or run `/reload`.
3. Open the Auction House — or run `/np` to toggle the terminal anytime.

### Optional Migration from `Sweep`
- If **Sweep** is loaded and `NPayed` hasn't synced yet, `NPayed` performs an automatic one-way copy of your watchlist, ledger, candles, gold history, and stats from `SweepDB` (never modifying `SweepDB`).
- Re-sync manually via **`TOOLS` → `Sync from Sweep`** or **`/np syncsweep`**.
- You can also paste `NPAYED1`, `SWEEP1`, or Auctionator lists via **`TOOLS` → `Import List (or SWEEP1)`** or **`/np import`**.

---

## Slash Commands (`/np` or `/npayed`)

| Command | Description |
| --- | --- |
| `/np` / `/np toggle` | Toggle the NPayed terminal |
| `/np show` / `/np hide` | Show or hide the terminal |
| `/np add <item>` | Add an item by name, ID, or link |
| `/np charts\|post\|history\|progress\|best\|gold` | Open a specific terminal tab |
| `/np tools` | Open Settings & Safety modal |
| `/np export` / `/np import` | Export or import `NPAYED1`, `SWEEP1`, or Auctionator lists |
| `/np scale <0.7-1.4>` | Set terminal UI scale |
| `/np reserve <amt>` | View or set gold reserve (e.g. `50g`, `10g50s`) |
| `/np cap <amt>` | View or set session spend cap (`0` = unlimited) |
| `/np roi <pct>` | View or set target minimum ROI % |
| `/np scan <0.02-2.0>` | View or set throttle-paced scan floor (default `0.05s`) |
| `/np retry <0-5>` | View or set partial-qty retries on price jump (default `2`) |
| `/np batch [min]` | Toggle `SearchForItemKeys` batch radar (or set min items, default `4`) |
| `/np leave1` / `/np bait` | Toggle `Leave 1 Bait Unit` (keep 1 under-max unit on AH) |
| `/np suggest` | Preview ROI-driven `maxPct` suggestions |
| `/np group <name> [on\|off]` | Enable or disable a watchlist group |
| `/np sound` | Toggle hit/buy alert sounds |
| `/np mute` | Toggle muting other game audio while AH is open |
| `/np syncsweep` | Manually re-sync data from `SweepDB` |
| `/np release` | Release active lock / cancel pending quote |
| `/np reset` | Reset session statistics |
| `/np autoshow` | Toggle auto-opening with the Auction House |

---

## Keybindings (`ESC → Keybindings → NPayed`)

| Binding | Action |
| --- | --- |
| `NPAYED_ACTION` | Buy Order (`GET PRICE` / `BUY ORDER` 2-tap action — works great on a fast key or mouse wheel) |
| `NPAYED_RELEASE` | Release Lock / Cancel Order |
| `NPAYED_TOGGLE` | Toggle NPayed Terminal |
| `NPAYED_MAIL` | Mailbox Helper (Track & Soft-Interact) |

---

## CSV Exports

All money values in exported CSVs are **raw copper** (`100` = `1s`, `10000` = `1g`). Divide by `10000` in a spreadsheet to display gold.

### Ledger CSV (`History` tab)
`timestamp,date,kind,itemID,name,qty,unitPrice,totalPrice,floor,estProfit,tag`
- One row per `BUY` or `POST` event. `estProfit` accounts for the 5% AH cut against the active `floor` (`0` for `POST`).

### Gold CSV (`Gold` tab)
`date,open,close,high,low,earned,spent,net`
- Daily OHLC balance and cash-flow summary across tracked characters.

### Leaderboard CSV (`Progress` → `Items` view)
`itemID,name,boughtQty,soldQty,spent,estProfit,roiPct,avgBuy,avgSell,netSpread`
- Sorted by `estProfit` descending. `soldQty` reflects posted units from `POST` records / `sellStats`; `netSpread` is `round(avgSell × 0.95) − avgBuy` per unit.

---

## Project Structure

```text
NPayed/
├── NPayed.toc          # Addon manifest (Interface 16001, SavedVariables, load order)
├── Bindings.xml        # Blizzard keybinding definitions
├── Main.lua            # Event wiring, AH toggle button, keybind entrypoints, slash commands
├── Core/
│   ├── Util.lua        # Palette, money/time formatters, item/external price helpers
│   ├── Config.lua      # SavedVariables defaults, watchlist, candles, ledger, CSV & Sweep sync
│   └── Engine.lua      # State machine, throttle-paced scanner, batch radar, order & post logic
├── UI/
│   ├── Theme.lua       # Shared obsidian terminal backdrops, buttons, typography helpers
│   ├── Charts.lua      # Line, OHLC candlestick, sparkline, bar & curve renderers
│   ├── Popups.lua      # Item settings, Tools/Safety modal, import/export, pop-outs, buy popup
│   └── Terminal.lua    # Main 1040×580 terminal window, watchlist, tabs, quote & live tape
├── CHANGELOG.md        # Running changelog of updates and verification notes
├── docs/
│   └── images/         # README screenshots (charts-grid, history-ledger, best-times)
└── README.md           # Documentation
```

---

## Technical & Compliance Notes

- **Hardware-event compliant:** `ConfirmCommoditiesPurchase` always requires a real user click or keypress. `NPayed` minimizes client-side latency around the 2-tap flow without automating prohibited transactions.
- **Copper precision:** Prices and totals are tracked directly in copper with no rounding to `100c`.
- **SavedVariables:** Account-wide data lives in `NPayedDB`; per-character data lives in `NPayedCharDB`.
- **External data:** Optionally reads market prices from `Auctionator` (`GetAuctionPriceByItemID`) or `TradeSkillMaster` (`DBMarket`) when no manual Floor is set.

---

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for the full history of updates and verification notes.
