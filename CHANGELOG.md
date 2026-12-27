# Changelog

All notable changes to Market Monitor are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Overnight quotes for US stocks and ETFs, using Yahoo's Blue Ocean ATS
  session (20:00-04:00 ET, Sunday through Thursday). The single quote card,
  watchlist and panel show the overnight price and change when Yahoo publishes
  one; outside that window the last overnight quote is kept according to the
  existing extended-hours setting. Other exchanges never receive an invented
  overnight session.

### Changed

- The chart view uses the same offline banner as the list, and Both mode shows a
  single full-width banner above the columns instead of duplicating it. When the
  network is unreachable and no current cache exists, the banner says so and the
  panel indicator is marked "OFF".
- The single-stock header shows "After-hours" (with the amber dot) while the
  post-market session is running for instruments with extended-hours trading,
  matching "Pre-market" and "Overnight". The extended quote label stays tinted
  only while its session is active, and the multi-stock tooltip and watchlist
  report the overnight session consistently.
- 1D chart replies are reused for extended-hours quotes instead of issuing a
  second chart request per ticker, and overnight quotes for multi-stock
  watchlists are batched into a single Yahoo request.

### Fixed

- The overnight quote is fetched from the Yahoo quote endpoint; quoteSummary no
  longer returns the overnightMarket* fields, so the Blue Ocean session stayed
  empty in the single card, watchlist and panel.
- Overnight change percentages are computed from the overnight and regular
  prices (and properly scaled when falling back to quoteSummary), preventing
  100x too-small percentages; the 20:00-04:00 ET overnight window now activates
  dynamically on the minute clock without waiting for the next refresh.
- Offline handling preserves restored cached quotes in the panel indicator
  instead of replacing them with "—", clears the panel's "OFF" state once a
  single-stock refresh succeeds, ignores stale failures after switching tickers
  or ranges, and shows the offline banner in list-only mode when no cache is
  available.
- Backup export and import include `panelBoldSymbol`, `panelShowMarketStatus`,
  and `showListScrollBar`; importing a settings backup with those panel options
  no longer stops partway through.
- The Symbols & Lists preview labels `TLV.RO` as Banca Transilvania (and
  `EL.RO` as Electrica).

### Security

- News headline hover tooltips are sanitised as plain text before being passed
  to Plasma's `ToolTipArea`, and external news links require a well-formed HTTPS
  URL with a non-empty host.
- JSON backup imports strip prototype-pollution keys (`__proto__`,
  `constructor`, `prototype`), validate lot currencies and colour settings, and
  restrict backup file I/O to local `file://` paths.

## [1.8] - 2026-12-05

### Changed

- The Symbols & Lists page is easier to scan: Chart, List and Both are picked
  from three cards that show the layout each one produces, and the rest of the
  page follows the choice — a single ticker for Chart, the symbol list for List
  and Both, and a row/header preview next to the name and symbol options.
- The symbol format is chosen from four explained options instead of a combo
  box: the full Yahoo symbol, the bare symbol without the market suffix (.RO),
  the exchange badge only for symbols that carry a suffix, and the badge for
  every symbol including US stocks.
- Search results are added to the chart or to the list according to the selected
  mode and open in a dropdown below the search field, so they no longer push the
  page down. The search sits inside the symbols card, the summary bar was
  removed, and the mode cards share the same size without an extra container.
- The settings dialog has six categories instead of eight: the mouse actions are
  grouped with the general behaviour, the panel options with the appearance and
  colours, and the import/export page is now called Backup.

### Fixed

- The portfolio table uses the full width again: an unused three-grid-unit
  reservation left a gap to the right of each row's Options button.
- The portfolio page's quotes use the same FX currency fallback as the watchlist,
  so a lot on a pair Yahoo leaves without a currency (EURRON=X, EURRSD=X)
  converts with the right quote currency.
- The chart keeps the print stamped exactly at the session close, so its last
  point matches the quote again (LHA's chart ended at the 17:28 print of 8.88
  instead of the 8.85 close) and the closing print no longer counts as the first
  after-hours point.
- A move whose amount prints as 0.00 but whose percentage prints as +0.02% (LHA
  at 8.85) is no longer shown as unchanged: the rows, the header, the panel and
  the chart use the same rounding for the colour as for the numbers.

## [1.7] - 2026-12-04

### Added

- A fourth symbol-display option shows exchange badges for US stocks too
  (NASDAQ, NYSE, AMEX, ARCA, …).

### Changed

- The exchange badge tooltip shows the full Yahoo symbol and, when it differs
  from the badge, the full exchange name in a pill instead of repeating the
  badge label.
- The exchange badge tooltip uses the same card surface as the other floating
  cards.
- The panel indicator puts the direction arrow before the symbol, so the row
  reads "▲ EL · CLOSED" instead of "EL ▲ · CLOSED".
- The direction arrows in the watchlist and the single-stock header are drawn
  with the panel's 8 × 9 triangle at the cap height of the name instead of the
  font's ▲/▼ glyphs, which sat below the baseline; a flat day shows the same
  short bar everywhere. The analyst markers use the same 8:9 ratio.

### Fixed

- The separator between list rows has the same visible space above and below it,
  whether or not a ticker has a portfolio summary. The summary line used to be
  centred together with the core row, and the change badge ended flush at its
  border while the name had font leading, so the gap below looked larger.
- The chart's end dot is neutral when the change rounds to 0.00, instead of red
  because the feed's raw close sits a few ten-thousandths below the previous
  close (WINE.RO: 20.899999 against 20.90). The hover colour and the candle
  chart's last-close marker use the same rounding.
- The chart's price axis keeps at least twenty ticks of the printed precision on a
  flat session, instead of stretching a 0.0000004 difference over the whole plot
  and drawing a full-height drop (WINE.RO right after the open). A line that never
  leaves the reference is drawn in the neutral colour.
- FX pairs that Yahoo reports without a currency code (EURRON=X, GBPRON=X, …)
  show the quote currency in front of the price, taken from the pair itself,
  instead of a bare number next to a labelled one (USDRON=X reports "RON").
- The panel's direction arrow is sized from the ticker's cap height and sits in
  that cap box, instead of using the font's ▲/▼ glyph, whose ink hangs about 2 px
  below the baseline on a 44 px panel and made the arrow look low next to the
  ticker. The session tag keeps its smaller type and position.

## [1.6] - 2026-11-26

### Added

- A complete French translation, including the widget description shown in the
  widget chooser.

- The market-data card says when the regular session opens while the market is
  closed, and when it closes while the market is open. The time is the
  exchange's own session boundary shown in the local time zone, labelled
  "today", "tomorrow" or with the weekday name. Symbols without session
  metadata and 24/7 instruments keep the card unchanged.

- The same card also names the next pre-market opening while the market is
  closed, and the end of the running after-hours session, on a second line
  below the regular boundary. Exchanges without extended-hours windows keep the
  single line.

### Fixed

- Portfolio rows are laid out in their columns again, and the row menu's
  **Edit**/**Remove** actions work. The row component had a `page` property that
  shadowed the settings page's `page` id in the table delegate, so the column
  widths and every page-backed value (average cost, date, value, gain) were
  undefined and the actions called into nothing. The row now receives the page
  as `host`.

- The **All** news tab is ordered by date in the "local with English backup"
  language mode. The English headlines were appended as a block after the local
  ones, so an older local headline could appear above a much newer backup
  headline. The local and backup headlines are now merged into one newest-first
  list, and the source filters keep that order.

## [1.5] - 2026-11-22

### Added

- An Appearance option, off by default, that shows a scrollbar on the stock list
  when the rows do not fit. It is drawn like the handle in the analyst details
  popup: a slim draggable thumb on an invisible track. Both scrollbars take a hit
  area twice as wide as the thumb, and pressing beside it jumps there first.

### Fixed

- Moving the cursor quickly across the chart queued a repaint per mouse move, so
  the crosshair fell behind and kept replaying where the pointer had been before
  reaching its current position. Hover repaints are now coalesced to one per
  frame, always at the latest position.

- With the news pane open, selecting a stock showed only the first source that
  answered (`Google`) and added `All` and `Yahoo` a moment later. The filter
  buttons now start from the sources being queried, so the row is stable from the
  first frame.

### Changed

- Selecting a stock repaints the chart once instead of five times: the five chart
  properties that change together scheduled a paint each, drawing the same frame
  repeatedly, and candles repainted even in line mode.

## [1.4] - 2026-11-19

### Added

- A "no chart data" state: when a reply carries no bars, the chart area says so
  instead of showing an endless loading placeholder.
- Mutual funds and other instruments without intraday data no longer have a
  permanently empty 1D chart. Yahoo answers their intraday request with
  metadata only, so the widget now falls back to a month of daily bars, labelled
  `Daily values, last month`. The same fallback covers any range that comes back
  without a single bar.
- The Symbols & Lists page checks what is typed: symbols Yahoo does not know, and
  symbols listed twice, are reported under the field, with a button that removes
  them. The check only marks a symbol when Yahoo answers 404, so a network
  problem never flags a valid ticker.

### Fixed

- The 6 month, YTD, 1 year, 5 year and Max charts of a symbol that started
  trading a few days earlier (a recent IPO) no longer stay blank. Those ranges
  ask Yahoo for a daily (or coarser) series, and a just-listed symbol has a
  single bar, which cannot be drawn. The bar is now seeded with the previous
  close, so the plot shows the move since the reference, and the chart header
  says when the symbol started trading (`Listed …`).
- The price of an instrument that is quoted once a day (a mutual fund) is shown
  during the session. It was hidden behind the "waiting for the first regular
  quote" state, which can never clear for such an instrument because its quote is
  always older than the session open.
- A ticker typed twice in the list keeps one row. The second copy could never be
  filled, because a reply is matched to the row by its ticker, so it stayed on
  "---" while the first row looked right.
- An unknown ticker (HTTP 404 from Yahoo) no longer leaves the previous ticker's
  chart, price and change on screen. The row says `Invalid symbol`, the card says
  `Symbol … not found`, the values are cleared and the retry loop stops.
- The change of a Max chart is computed against the daily close from the meta
  instead of the first bar of the series, which made a Max chart of the Dow read
  "+1,464%" against its 1992 close.
- The panel indicator shows that its ticker is unknown: a warning sign instead of
  the direction arrow, the word `invalid` in the warning colour instead of the
  price, and no change badge, instead of the previous ticker's values.
- Selecting a valid ticker after an unknown one clears the invalid state of the
  panel indicator and of the card immediately, instead of waiting for the next
  reply: the state belongs to the ticker, not to the panel.
- Switching between stocks was slow whenever the in-chart range buttons showed a
  range other than the list's: the row only carries its own chart, so every
  selection fetched the chart again. The last chart of each ticker and range is
  now kept, shown immediately, and refreshed in the background once it is older
  than a refresh cycle.
- Selecting a stock no longer stalls for up to a second while the analyst overlay
  recomputes. Every stored analyst action was mapped to a chart position on each
  chart change — hundreds of actions late in the day, all of them outside a 1D
  window — so the overlay now filters them by the chart's time window first.

## [1.3] - 2026-11-16

### Added

- A "Price Decimals" setting with an Automatic mode that follows Yahoo
  Finance's own precision for each instrument (`priceHint`): two decimals for
  shares and indices, four for exchange rates, and as many as a sub-cent
  cryptocurrency needs. A fixed choice from 0 to 6 decimals is also available.

### Changed

- The old "Remove decimals from stock price" switch was replaced by the
  precision choice. An existing installation that had it enabled is migrated
  to a fixed 0 decimals; everyone else now gets Yahoo's precision instead of a
  hard-coded two decimals.
- Percentages always keep two decimals; price changes follow the instrument's
  precision (with a minimum of two) so a four-decimal exchange-rate move is no
  longer rounded to `0.00`. The chart axis, hover card, panel, tooltips and
  cached quotes all use the same precision.
- The news language picker no longer offers both "Local language only" and
  "English only" when the system locale is English; both resolve to English, so
  only the explicit English and several-languages choices remain. An existing
  local/system choice is migrated to English when the settings are opened.

### Fixed

- Yahoo Finance English headlines for BVB symbols such as WINE.RO now appear
  even though Yahoo's news search endpoint returns nothing for them. For `.RO`
  symbols on the English leg the provider falls back to Yahoo's per-symbol RSS
  feed and keeps only headlines that mention the company or base symbol.
- Exchange rates use the last completed daily close as the previous close.
  Yahoo's FX `previousClose` can be stale (EURRON=X reported 5.3013 while the
  real previous close was 5.3418), which made the daily change read +0.83%
  instead of +0.07%. The 2-day chart response's `chartPreviousClose` supplies
  the value for 1D; longer ranges fetch a short daily series, so the chart's
  "Previous close" line is correct on 5 days, 1 month and every other filter
  too. The correct value is cached per symbol (and reused from the 1-day row),
  so the line no longer flashes the stale intraday value before the daily
  reply arrives. Shares, indices and crypto keep Yahoo's `previousClose`.

## [1.2] - 2026-11-16

### Added

- Yahoo Finance headlines in German, French, Spanish and Italian, alongside
  English. The provider now sends the selected language's `lang`/`region` to
  Yahoo's search endpoint, so every edition keeps the same ticker tags, real
  publisher names and filtering as the English feed. Each item keeps its
  language for the badges and per-language views.

### Changed

- Yahoo Finance is no longer English-only: the source switch is enabled whenever
  the current language mode includes one of the five languages Yahoo localises.
  The same locale-aware search endpoint is used for every language; no separate
  per-language endpoint or title matching is needed.

### Fixed

- A flat change (0.00 / 0.00%, including a flat selected range) now uses the
  same muted grey as the analyst “maintain” markers instead of green: the arrow
  becomes a dash, and the change text (including the compact header), list
  percentage, panel indicator and tooltips all follow the neutral colour. A move
  that rounds to zero is also shown as `0.00` rather than `-0.00`.
- The expanded view refreshes from its own ticker's row even when the panel
  indicator is auto-cycling a different stock, so the header, list row and
  chart stay on the same quote.
- The news footer lists every source present in the visible list: one
  **More on Yahoo Finance** link per Yahoo language, plus **More on BVB** and
  **More on Google** when those sources contributed headlines. Each Yahoo link
  opens its edition's portal with the translated news route. Previously a single
  link followed the newest headline's source, so the **All** tab could show only
  Google even though it contained Yahoo and BVB headlines too.

### Security

- Hardened backup import/export against oversized and malformed files, and
  escaped untrusted quote and news text before rich-text rendering. Remote links
  are restricted to HTTPS.

---

## [1.1] - 2026-11-15

### Added

- News language modes: local only, local with an English backup, English only,
  and a multilingual picker with twenty languages. Google is queried once per
  selected language, Yahoo supplies English, and BVB supplies its Romanian or
  English attachment.
- Language badges on headlines when more than one language is configured,
  including on every source filter.
- Support for BVB articles with several attachments: classify each PDF as
  Romanian or English, choose the one matching the article title and use the
  English file's title in English mode.

### Changed

- The English backup now appends English Google and Yahoo headlines after the
  local ones, instead of appearing only when the local list was empty.
- The English fallback mode is hidden on English locales, where the local
  language is already English; an existing fallback setting is normalized to
  local-only when the settings are opened.
- In multilingual mode, BVB returns both the Romanian and English variants of an
  announcement when both languages are selected, so the BVB source filter shows
  both languages.
- News language settings are included in JSON backups.
- The language picker uses native language names and no longer marks one entry
  as "(local)".

### Fixed

- News dates older than a week now include the year, so an article from
  4 November 2025 is no longer shown as 4 November 2026.
- News sources follow the active locale: Yahoo is available when the local
  language is English, BVB uses Romanian, English or is skipped according to
  the active languages, and headlines are filtered by their actual language
  instead of assuming the local language is Romanian.
- Language badges stay visible on every source filter when several languages
  are configured, and are omitted when only one language is active.
- The panel indicator has three independent responsive modes: horizontal
  two-row scales from the applet height with exact row heights and a
  text-sized percentage pill; horizontal single-row scales from the panel
  height and fits its width to the content; vertical scales to the panel
  thickness with stable rows and smaller fonts for long values.
- The ticker and price stay prominent, the status tag is smaller, and the
  percentage pill and rows no longer overlap.
- Price/percentage alternation applies only to horizontal two-row; single-row
  and vertical show both values.

## [1.0] - 2026-11-15

Initial release of Market Monitor, a stock, crypto and currency widget for KDE
Plasma 6. It continues the Plasma Stock Monitor widget under a new name. The
pre-rename history is in [docs/CHANGELOG-legacy.md](docs/CHANGELOG-legacy.md).

### Added

- Single-stock and multi-stock views, including a side-by-side two-column layout
  with a draggable splitter.
- Unified tooltip cards for the watchlist and single-stock views, with the session
  date, update or cache state and a compact summary in single mode.
- Reference-line and candlestick charts with an optional trading-volume strip,
  ranges from 1D to Max, in-chart range and style controls, hover details, a price
  scale and a time axis.
- Optional analyst price-target markers, with the firm, rating and exact target
  shown on hover and in a details card.
- News from Yahoo Finance, Google and BVB, with per-source filters and configurable
  headline count and refresh interval.
- Pre-market and after-hours quotes, market status, and the last extended quote
  kept after the close.
- Configurable symbol display: full Yahoo Finance symbol, base symbol, or base
  symbol with an exchange badge across the watchlist, header and tooltip.
- Portfolio tracking by purchase lot, with average cost, per-lot currency,
  profit/loss, FX conversion and portfolio totals.
- Panel mode with price and change, optional alternating price/percentage,
  watchlist cycling, middle-click refresh and a transparent indicator option.
- Plasma and Application themes, light/dark/system colours, custom gain/loss
  colours, opacity and contrast handling.
- Configurable refresh interval, market-hours-only updates, weekend skipping, a
  startup retry and cached quotes shown while offline.
- Export and import of the watchlist, portfolio and settings as JSON.
- Configurable mouse actions for the widget.
- Ki18n localization with a complete Romanian translation.
- KDE Store packaging and automatic `.plasmoid` builds for version tags.

### Changed

- Rename the applet id from `io.github.steinhagen.plasmastockmonitor` to
  `io.github.steinhagen.marketmonitor`, and move the translation domain with it.
  Widgets placed under the old id have to be added again; their old settings are
  not migrated. Backups exported with the old id still import.
- Use the analyst cards' rounded, bordered surface for the market status popup.
- Replace the app icon with a Breeze-style candle-chart tile.

### Fixed

- Importing a backup no longer briefly shows the previous watchlist entries next
  to the imported ones.
- Analyst target markers now use a drawn, consistently centred up/down triangle.

[1.1]: https://github.com/Steinhagen/market-monitor-widget/releases/tag/v1.1
[1.0]: https://github.com/Steinhagen/market-monitor-widget/releases/tag/v1.0
