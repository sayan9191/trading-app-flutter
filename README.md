# Trading App (Flutter)

A simulated trading app with a mock real-time market feed: **Watchlists**,
**Live Markets**, a **Buy/Sell ticket** and **Holdings** with live P&L, for
RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL and AXISBANK.

No backend: all prices come from an in-app mock feed. State is saved on the
device.

## Run

Requires Flutter (stable channel).

```bash
flutter pub get
flutter run
```

Tests and static analysis:

```bash
flutter test
flutter analyze
```

The only runtime dependency is `shared_preferences` (local persistence).

## Walkthrough video

> _Add your Loom / screen-recording link here._

## Features

| Tab | What it does |
|---|---|
| **Watchlist** | Multiple watchlists (create / rename / delete from the ⋮ menu, switch with the chips). Add stocks from a picker (+ icon), drag ≡ to reorder, swipe left to remove (with Undo). Tap a row to open the ticket. Everything persists. |
| **Markets** | All 10 stocks with LTP, change, change % and a green/red flash on each tick. The header shows the configured and the measured tick rate. |
| **Holdings** | Qty, avg cost, LTP, current value and P&L (₹ and %) per stock, updating live. Sort by P&L (default, high → low), symbol or current value. A summary at the top shows total invested, current value and total P&L. |
| **Account** | Wallet balance, order history, **tick-rate debug slider** (0.5 → 50 ticks/s per stock) and a portfolio reset. |

The **Buy/Sell ticket** shows the live LTP and order value, validates quantity,
balance (Buy) and held quantity (Sell) inline, fills at the LTP at the moment
you submit, and then shows a confirmation screen.

## Architecture

```
lib/
├── main.dart                     # wires services, starts the feed
├── app.dart                      # MaterialApp + AppScope
├── core/
│   ├── money.dart                # Money: integer paise, exact arithmetic
│   ├── formatters.dart           # ₹ / Indian grouping / % (integer math)
│   ├── config.dart               # tick rate, initial balance, limits
│   ├── app_scope.dart            # InheritedWidget exposing services
│   └── theme.dart                # dark dense theme, tabular figures, colours
├── data/
│   ├── market/
│   │   ├── stocks.dart           # the 10 instruments + start prices
│   │   ├── quote.dart            # immutable Quote snapshot
│   │   └── market_feed.dart      # MarketFeed interface + MockMarketFeed
│   ├── models/                   # Watchlist, Holding, Order (+ JSON)
│   ├── storage/key_value_store.dart  # persistence abstraction
│   └── repositories/             # WatchlistRepository, PortfolioRepository
├── domain/
│   ├── order_validator.dart      # pure validation rules (UI + repo share them)
│   └── portfolio_totals.dart     # aggregate figures
├── features/
│   ├── home_shell.dart           # bottom navigation (IndexedStack)
│   ├── watchlist/  markets/  ticket/  holdings/  account/
└── widgets/                      # QuoteRow, FlashingPrice, EmptyState
```

**State management:** plain Flutter (`ChangeNotifier`, `ValueNotifier`,
`ListenableBuilder`, `InheritedWidget`), with no extra packages. Services live
for the whole app and are passed in through `AppScope`. Each widget listens to
exactly the data it renders.

### The mock market feed (single source of truth)

`MockMarketFeed` is the only place prices come from. The ticket, watchlists,
markets and holdings all read from it.

- **One `ValueNotifier<Quote>` per symbol.** A row subscribes only to its own
  symbol, so a tick on TCS rebuilds only TCS widgets. If two watchlists contain
  the same stock, both bind to the same notifier, so they always show the same
  price.
- **Price model:** a mean-reverting random walk on the NSE ₹0.05 tick grid,
  kept within ±20% of the reference price. The volatility of each tick is
  scaled by `1/√rate`, so prices move about the same amount per second at any
  tick rate.
- **Rate-accurate generation:** ticks owed are worked out from elapsed
  `Stopwatch` time, so timer jitter does not change the effective rate. After
  the app is backgrounded, the step is capped at 1 s so there is no burst on
  resume.
- **Frame-coalesced publishing (correct under load):** ticks are generated at
  the configured rate (for example 50/s per stock = 500/s overall). They are
  published at most once per ~16 ms, and each symbol publishes only its latest
  price. The UI therefore does at most one rebuild per symbol per frame,
  however high the tick rate goes, and never sees prices out of order.
- **Consistent snapshots:** each batch updates every notifier synchronously
  before `onBatch` fires once. Every widget in a frame sees the same set of
  prices, so the Holdings summary always equals the sum of its rows.
- The tick rate is configurable through `AppConfig.defaultTicksPerSecondPerStock`
  or at runtime with the Account tab slider.

### Rendering performance

- `QuoteRow` is a `StatelessWidget`. Only its price block is inside a
  `ValueListenableBuilder`, and each row is wrapped in a `RepaintBoundary`.
- The Markets and Watchlist lists never rebuild on ticks. The Watchlist screen
  rebuilds only when a watchlist changes.
- Holdings re-sorts on each price batch, but calls `setState` only when the
  **order of rows actually changes**. For example, when a row crosses from loss
  to gain under P&L sort, it moves; otherwise only the individual rows update.
- Rows are keyed by symbol. When a row is reordered, its element and its feed
  subscription move with it, so a row never shows another stock's tick.
  `FlashingPrice` also resets, instead of flashing, if it is ever re-bound to a
  different symbol.
- Tabular figures keep numbers from shifting sideways as digits change.

### Money and decimals

- `Money` stores **integer paise**. No `double` is ever used for prices,
  balances, order values or P&L.
- A holding stores its exact **total cost**, not a rounded average. P&L is
  `qty × LTP − totalCost` and is exact. The average cost is derived and rounded
  to the paisa for display only.
- On a partial sell, the average cost stays the same: the remaining cost is
  `totalCost × remaining / qty`, rounded half-away-from-zero to the paisa.
- Percentages are computed in integer basis points.

### Persistence and error handling

- Watchlists (including the selected one) are stored under one key. Wallet,
  holdings and order history are stored together as **one JSON document**, so
  they cannot get out of sync if a write fails partway.
- Writes are chained so they land in order. If a save fails, a snackbar
  appears; the executed order is not rolled back.
- Corrupt or unreadable stored data is logged and the app falls back to
  defaults instead of crashing.
- Order validation is pure (`OrderValidator`). The ticket uses it for inline
  errors, and `PortfolioRepository` runs it again at execution time with the
  LTP at submission. If the price moved past your balance just before you
  tapped, the order is rejected with a message.
- Quantity rules: empty, zero, negative, fractional (`1.5`, `2.`, `1,5`),
  non-numeric and above 1,00,000 are all rejected with a specific message.
  Submitting twice is blocked.

## Requirement coverage (expected scenarios)

| Scenario | How it is handled |
|---|---|
| Watchlists restored after restart | `WatchlistRepository` saves on every change and loads at startup |
| Reorder keeps the price binding correct | Rows keyed by symbol; each row binds `feed.watch(symbol)` |
| Removed stock stops updating and is gone after restart | The row is disposed, which unsubscribes it; the removal is saved immediately |
| Same stock in two watchlists shows identical prices | Both rows share the single per-symbol notifier |
| Empty watchlist / no watchlists | Dedicated empty states with an action |
| Tap a row → pre-filled ticket | `OrderTicketScreen.open(context, symbol)` |
| Only affected cells change | Per-symbol `ValueListenableBuilder` + `RepaintBoundary` |
| Stress: 50+ ticks/s | Account → slider up to 50/s per stock (500/s); publishing is coalesced per frame |
| Up vs down flash | `FlashingPrice`: green for up, red for down, fading over 500 ms |
| Prices current after navigating away | Rows read the live notifier; nothing is cached per screen |
| Live LTP / order value on the ticket | The ticket listens to the symbol's notifier |
| Over-balance buy / over-held sell blocked | Inline error, submit disabled, checked again at execution |
| Fractional / negative / zero quantity | Rejected by `OrderValidator.parseQuantity` |
| No floating-point drift | Integer-paise `Money` everywhere |
| Buy creates or updates a holding; sell to zero removes it | `PortfolioRepository.placeMarketOrder` |
| P&L sort reorders as prices move | Order recomputed per batch; rebuilds only when the order changes |
| Summary equals the sum of rows | Same snapshot, same exact integer math (unit-tested) |

## Tests

`test/` covers:

- `Money` and the formatters
- order validation
- portfolio maths and persistence (buy, average cost, partial and full sell,
  rejections, restart, corrupt data)
- watchlist operations and persistence
- the feed (tick grid, price band, coalescing, per-symbol notifications,
  direction)
- holdings sorting and aggregate consistency
- widget tests for the ticket (inline errors, live order value, fill at LTP)

## Assumptions

- Starting wallet: ₹10,00,000. Start prices are realistic, recent levels and
  also serve as the "previous close" for change / change %.
- Market orders only, filled in full instantly at the LTP. No brokerage or
  taxes.
- The maximum order size is 1,00,000 shares, as a sanity and overflow guard.
- Prices themselves are not persisted. Each launch starts a fresh simulated
  session.
