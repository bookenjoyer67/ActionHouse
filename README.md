# ActionHouse

Vim-style keyboard control for the auction house in **World of Warcraft: Forever**.

ActionHouse replaces the auction house with a keyboard-first window: move with `j`/`k`, search with `/`, run commands with `:`, and buy, sell, manage, and cancel without reaching for the mouse.

Author: Argus

## Requirements

- World of Warcraft: Forever
- Interface `16001`

This build is for Forever only. It does not target retail or other Classic clients.

## Install

1. Download the latest release zip.
2. Extract it into `Interface/AddOns` so the folders sit at `Interface/AddOns/ActionHouse`, `Interface/AddOns/ActionHouse_Auctionator`, `Interface/AddOns/ActionHouse_CheapUpgrades`, and `Interface/AddOns/ActionHouse_DealFinder`.
3. `/reload` — the client rescans `AddOns` on a UI reload and picks the new folders up. If they are still missing, tick **ActionHouse** in the AddOns list at character select. Its companion addons are optional; **ActionHouse: Deal Finder** starts disabled and must be enabled there to try it.
4. Open the auction house, or type `/ahv`.

## Quick start

- `/ahv` — show or hide ActionHouse.
- Open the auction house — ActionHouse opens automatically to your favorites by default.
- `/` — search; a grey suffix previews a recent search, `Tab` accepts it, `Shift-Tab` restores the previous prefix. A zero-result search from Sell, Owned, or Bids switches to Buy and searches there.
- `A` — search the selected item in Auctionator (when installed) and switch to Auctionator's auction house UI.
- `:blizzard` — hide ActionHouse and return to Blizzard's auction house.
- `/ahv demo` — try every screen with fixture data. Demo mode never sends real auction house actions.
- `/ahv status` — show load, query, throttle, and UI diagnostics.

Type `?` in the window for the full keymap, or `:help`.

## Interactive tutorial

The first time ActionHouse opens normally on an account, the interactive tutorial starts automatically and plays every lesson in order. Progress is stored account-wide in `ActionHouseDB`, so lessons stay completed across characters. When a tutorial update adds or changes core material, accounts that have already seen the tutorial receive a one-time message pointing them to `:tutorial` to review it.

- Lessons run in demo mode with fixture data and never send real auction house requests.
- The tour covers navigation and mouse controls, search and filters, buying and confirmations, visual mode and bulk buying, item inspection, selling, owned auctions, bids, help and commands, themes, favorites and price history, and settings and diagnostics. Perform the action described in the coach card to continue; informational steps use **Continue**.
- Lessons are one continuous sequence with no separate core or optional tracks. The **Contents** button next to **Skip** opens a scrollable table of contents listing every lesson; choose any lesson to jump straight to it. Use `j`/`k` or the mouse wheel to scroll the list.
- The themes lesson runs `:theme` to open the theme picker, lets you choose a palette with `j`/`k`, and applies the selected theme with `Enter`; the choice is kept.
- **Skip** advances past the current step. Finishing or skipping the last step of a lesson automatically starts the next lesson, and the final completion screen appears after the last lesson.
- Typing and shortcuts are never captured during a lesson. `Esc` closes the tutorial panel without closing ActionHouse; combat pauses the lesson. Closing ActionHouse or switching to live pauses the tour at the current step.
- Exiting or finishing returns to the live or demo view you came from. A tour opened outside the auction house can leave demo mode open for practice.

```
/ahv tutorial                       open the tutorial table of contents
:help                               use the "Take the tour" button
:tutorial                           open the tutorial table of contents
:tutorial start                     start or replay from the first lesson
:tutorial start themes              start or replay a specific lesson, then continue from there
:tutorial stop                      pause and return to the previous view
:tutorial reset                     clear account-wide tutorial progress
:tutorial status                    print progress to chat
```

Lesson IDs are `core` (Getting around, including visual mode), `themes`, `history`, and `power` (Settings and diagnostics).

## Features

### Buy

- Live auction house search and browse results.
- Category search with a leading `@` path in `/`: `@weapon`, `@weapon/sword`, `@weapon/one-handed/sword-1h`, or `@weapon/sword copper`. The sheet and resolver import Blizzard's complete `AuctionCategories` tree, including nested inventory slots: `@armor/mail/feet boots` searches mail boots, and `@armor/mail/boots` is accepted as an alias for `Feet`. Use `@clear` to remove the category while keeping the text query; text-only searches preserve an active category. Categories use the auction house's native class/inventory filters, and `@` completion lists classes and nested paths. Opening `/` on live Buy also pops up a small corner box that follows what you type. Plain or quoted text shows matching items from the persistent item index (seeded from price history, targets, kits, posting rules, Auctionator’s scanned database, and every live item seen) with a gray inline suffix completed by `Tab`/`Shift-Tab`; `@...` input shows the Blizzard category tree at that path: `@armor` shows Armor’s children, `@armor/mail` shows its slots, and partial segments narrow to matching entries, including aliases like `boots` → `Feet` (the active category opens automatically). Rapid repeated searches are single-flight and latest-wins: only the newest queued query is sent after the current response, and superseded results are skipped without replacing the visible list.
- Native Buy filters in the `Results | Filters` switch, `F`, or `:filters`: level range, Uncollected Only, Usable Only, and rarity checkboxes. Changes are staged; `A` or the clickable **Apply** button applies them with one fresh query, `C` or **Clear** clears, and `Esc` closes. Mouse wheel or `-`/`+` over a level adjusts it (Shift-wheel by 5), right-click toggles boolean/rarity rows, and left-click selects. Exact level entry uses a filter-owned numeric editor: digits only, Enter commits, Esc cancels the edit without closing Filters, and focus returns to the key catcher. `:filters clear` clears server filters directly. Active filters are summarized in the search bar.
- Exact item search with quotation marks: `"Copper Ore"` uses the native exact-match filter and also enforces exact case-insensitive item-name matching client-side (excluding partial results like “Copper Claymore”); `"2770"` or a quoted item link opens that exact item’s lots directly via its item key.
- Drill into an item to see its lots and commodity quantities.
- Sort by name or price; load more results with `m`.
- Bid, buy out, and buy quantities with a quantity prompt. Press `Enter` or `Space` to accept it, or `Esc`/middle-click to cancel it without closing the auction house. Commodity quantities default to the amount available at the selected price (toggle with `:set buyqty=on|off`). For non-commodity items, WoW Forever groups identical auctions into one price row: QTY is how many items are available there and BUYOUT is the price of one. The prompt is prefilled with `1`; entering a quantity buys that many individual auctions at the selected price, one Blizzard `BUYOUT_AUCTION` confirmation each, and refreshes the row between purchases. Bid-only and own listings are excluded.
- Visual-buy multiple commodity price lots or non-commodity item auctions at once: select rows with `v`/`V` and press `b`, `B`, or `Enter`. Commodity buys go through the native cheapest-first quote; non-commodity visual buys skip the quantity prompt, buy every available auction in the selected rows (all different prices included), and buy the selected auctions sequentially with one Blizzard `BUYOUT_AUCTION` confirmation for each purchase so every protected buyout uses Blizzard's secure popup. If a commodity selection includes your own listings, ActionHouse cancels them through Blizzard's `CANCEL_AUCTION` dialog (`y` confirms, `n`/`Esc` cancels) and then continues buying the remaining selected quantity from other sellers.
- Opening the auction house defaults to the Buy tab's favorites view. If you have no favorites yet, it stays there and tells you to press `f` on an item to add one.
- Toggle auction favorites with `f` on a Buy item (marked with `*` in the list), or from the Cheap Upgrades plugin, and search them with `:favorites`.
- Reads the server throttle and reports query errors instead of failing silently.

### Sell

- Lists auctionable items from your bags.
- Searching the bag list with no matches automatically switches to Buy and searches the auction house for the same text.
- Posting form for quantity, duration, starting bid, buyout, and unit price. Use `j`/`k` or `W`/`S`/`Tab` to select a field, and choose duration from the clickable `2h`/`8h`/`24h` options. Price rows show separate gold, silver, and copper numeric inputs labelled with the in-game coin icons instead of `g`/`s`/`c` suffixes. `h`/`l` or `A`/`D` step the selected duration or move left/right between price values, `+` (`=`) / `-` adjust the selected value by one unit, and the mouse wheel adjusts the hovered value or quantity/duration row. Entering price input starts at the hovered value—or the row's first non-zero value—then typing replaces the number directly: `Tab` saves and moves Gold → Silver → Copper → Gold, `Enter` saves and exits, and `Esc` discards.
- Auto-price from the lowest matching listing minus 1c when Blizzard's auto-price is available. The selected Sell bag row is prefetched after a short debounce and its live quote is cached briefly; opening the form reuses a fresh quote or attaches to the in-flight request. The form immediately shows `fetching live price...` (or `estimate - fetching live...` from Auctionator when available) and sends the price query directly without waiting on Owned market probes; it resumes when an Auctionator scan finishes. `vendor default` is only shown when live pricing genuinely fails. If the lowest bucket is your own listing, the price is applied immediately (matching it safely) while owned listings refresh in the background. If another seller is found at that exact price, it adjusts once to 1c below and labels it `competitive own listing - 1c`; stale owned data never triggers a self-undercut, an uncontested own price is matched, and manual edits are never overwritten.
- Shows deposit, expected total, and the price source.
- Handles both item and commodity posting, including Blizzard's post-confirmation dialog.
- Batch-post multiple bag stacks of the same item in one action by selecting them in visual mode (`v`/`V`) and pressing `p` or `Enter`. The Quantity field is the total items to post across the selected stacks and can be reduced below the full amount.
- Posting shows a progress panel with native queue/sending/confirmation/multi-sell states and locks form input while the client posts. The overall bar appears only when the client reports real multi-sell counts; indeterminate waits are shown as status text without a fake progress fill. Press `Esc` during posting to cancel the remaining multi-sell stacks.

### Owned and Bids

- Owned auctions with status, cancel fee, and cancellation. Press `x`, `Enter`, `Space`, or right-click to cancel the selected auction(s), including a visual selection. Cancelling opens Blizzard's native confirmation dialog with ActionHouse keys: `y` confirms and `n`/`Esc` cancels.
- Active bids with raise-bid and buyout actions.

### Cheap Upgrades plugin

- The plugin is the separate **ActionHouse: Cheap Upgrades** addon (`ActionHouse_CheapUpgrades`) included in the ActionHouse release zip. It requires ActionHouse and Cheap Upgrades, so it only loads when both are enabled. When enabled, the **Plugins** panel includes a **Cheap Upgrades** tab; it is a plugin page, not one of the main Buy/Sell/Owned/Bids tabs.
- Uncheck **ActionHouse: Cheap Upgrades** in the client's AddOns list to disable it completely: it does not load, register, or receive callbacks. ActionHouse and Cheap Upgrades keep working normally. You can also disable the registered plugin from **Settings → Plugins** while the addon is loaded.
- Results are read from Cheap Upgrades; ActionHouse does not start scans or send extra auction house queries.
- The page keeps the original Upgrades list presentation: item icons, relative line numbers, `# ITEM SLOT SPEC REPLACES UPGRADE PRICE` columns, sortable headers, hover item tooltips, and a DETAIL strip for the selected suggestion. Use `j`/`k` or `w`/`s` to select, `/` to filter locally, `Enter` or right-click to search Buy, `f` to toggle its favorite, `r` to re-read results, and `>`/`<` to cycle or reverse the sort. Scan from `/cu` first if the list is empty.
- Plugin pages register through the public plugin interface described in [PLUGINS.md](PLUGINS.md). They do not appear in the main tab cycle unless the plugin explicitly contributes a main tab.

### Deal Finder plugin

- The plugin is the separate **ActionHouse: Deal Finder** addon (`ActionHouse_DealFinder`) included in the ActionHouse release zip, but disabled by default so it costs nothing unless tried. It requires only ActionHouse and adds **Flip**, **Vendor**, and **Disenchant** tabs to the right of the core main tabs. Enable **ActionHouse: Deal Finder** in the client's AddOns list, then reload or restart, to use it. Unchecking it there fully disables it and prevents it from loading. Disabling it under **Settings → Plugins** while loaded only unregisters it there; the addon still loads.
- All tabs use a read-only, category-agnostic deal universe combining current Buy results, all scanned Auctionator items, and ActionHouse price history. Each row is labeled with its source and age: live Buy is preferred, then Auctionator scans, then history. They do not run extra scans or auction queries. Enter or right-click opens the item in the normal Buy flow; in visual mode, `b`/`B`/`Enter`/`Space` or right-click queues purchases of the selected rows after searching Buy for each item, buying only live listings at or below each row's displayed price, and asking `y` before every purchase. The plugin itself never buys, bids, posts, vendors, or disenchants automatically.
- **Flip** requires recent history (at least 3 samples in 7 days), excludes falling markets by default, and compares buy price against a conservative recent resale (`min(recent median, recent current)`). Net profit uses a 1c undercut plus the 5% auction-house cut. Total profit uses capped quantity (`flipqty`, default 20), while available quantity is shown separately. Configure with `:set flipdiscount=5-90`, `:set flipmaxage=1-30`, `:set flipqty=1-1000`, and `:set flipfalling=on|off`.
- **Vendor** lists rows whose unit quote is below the NPC vendor sell price, sorted by estimated vendor profit. Live Buy rows use their available quantity; non-live Auctionator/history quotes use a conservative 1-unit estimate until verified in Buy. Items without a positive vendor price are excluded.
- **Disenchant** uses standard Classic item-level/quality yield tables, conservative minimum yields, fresh material prices, and the 5% auction-house cut to estimate armor/weapon disenchant value and profit. It warns when Enchanting or the required skill is missing, and does not hide candidates.
- Press `F` on any Deal Finder tab to open its persistent per-tab filter **panel**, using the same staged Apply/Clear, mouse, wheel, numeric editor, and key controls as Buy Filters. Filter rows cover categories (`materials`, `consumables`, `recipes`, `gems`, `armor`, `weapons`, `containers`, `pets`, `other`), source (`buy`, `auctionator`, `history`), trend, quality, discount, net profit, total profit, min/max buy price, quantity, and quote age. `A` applies, `C` clears, and `Esc` discards staged changes. `:filter <expr>` remains as a shortcut into the same structured filter state; examples: `cat=materials src=auctionator profit>=1g disc>=25 qty>=20 age<=2`.
- Commands: `:flip` (alias `:flips`) opens Flip, `:vendor` opens Vendor, and `:disenchant` (alias `:de`) opens Disenchant. `r` refreshes the active deal tab. Estimates are based on recent historical, scan, vendor, or disenchant-material values and do not guarantee resale.

### Price history

- Viewing an item's live lots records a price sample (lowest, weighted/median market price, quantity, listing count); completed Auctionator scans also update tracked items.
- The value lens reads ActionHouse history only; browsing does not auto-import Auctionator history. Use `:auctionator history`/`sync` or open the history panel to import. Samples are coalesced and stored in compact packed arrays (decoded only for display), pruned by age and count (up to 500 items × 30 samples over 45 days), and stored per realm in `ActionHouseDB.priceHistory`. The suggestion index is capped at 5,000 entries and its session lookup caches are dropped when the auction house closes.
- The selected item's detail line shows a compact recent trend summary.
- `:history` opens a panel for the selected item with a chart, current/previous change, low/high/average/median, trend direction, volatility, and recent samples.
- `:history <itemID|name>` opens a tracked item; `:history clear [itemID|name]` removes recorded history.

### Auctionator integration

The Auctionator integration is the separate **ActionHouse: Auctionator** addon (`ActionHouse_Auctionator`) included in the ActionHouse release zip. It requires ActionHouse and Auctionator, so it only loads when both are enabled. Uncheck **ActionHouse: Auctionator** in the client's AddOns list to remove all Auctionator pricing, scanning, history, command, and settings integration; ActionHouse and Auctionator keep working normally. You can also disable the registered plugin from **Settings → Plugins** while the addon is loaded, and its settings appear in the **Auctionator** settings tab.

Auctionator remains a full companion addon; ActionHouse never edits Auctionator's saved variables directly and only writes shopping lists through Auctionator's API after an explicit command.

- **Fallback prices:** targets, kit estimates, the value lens, item details, and the sell form can use Auctionator's last low with its age when live data or local history is missing. Live quotes always win. A sell form only falls back when Blizzard's price query has no listing or fails, and never overwrites a manual/touched price. Toggle with `:set ator=on|off` (default on).
- **Owned market column:** active Owned rows compare live price buckets for the exact item and subtract your own listings. **competitive** means another seller has the same item at your price, **undercut** means another seller is cheaper, and **best deals anywhere** means no other seller is at or below your price. Row details show the compared price, remaining competitor quantity/count, and check age. Checks run subtly in the background while Owned is open, yield to Auctionator scans and other auction-house work, refresh after listing changes and every 30 seconds; expired values stay visible while being refreshed, and **checking** is used only when a row has never had a result. Leaving Owned and returning keeps the last displayed labels and resumes the existing queue without restarting completed checks; pressing `r` on Owned forces every result to refresh while keeping the old labels until replacements arrive.
- **History import:** Auctionator's daily price history can be imported into ActionHouse history as `auctionator` samples. `:auctionator history [itemID|name]` imports the selected or named item and opens the panel; completed scans also enrich tracked items; `:auctionator sync [tracked|all]` batch-imports known items or the whole Auctionator database.
- **Shopping lists:** `:auctionator lists` lists Auctionator lists; `:auctionator import <list> [as <kit>] [markup <pct>]` imports one as a kit (resolving item names through normal auction searches); `:auctionator export <kit> [as <name>]` writes a kit to an Auctionator list. Replacing an existing kit or Auctionator list asks for confirmation.
- **Navigation and search:** press `A` on a selected Buy, Sell, Owned, Bids, Upgrades, target, kit, or kit-component row to hide ActionHouse and send that item to Auctionator's search UI. On a kit list, `A` sends all kit components. `:auctionator` switches to Auctionator's UI; `:auctionator search <terms>` / `:auctionator exact <terms>` hand searches off to Auctionator. `:auctionator status` reports API availability, price fallback, shopping lists, and scan state.
- **Scan automation:** Automatic incremental Auctionator scans can be enabled for any combination of triggers: when the auction house opens (`autoscan`, existing), after a successful buy/bid/post/cancel finishes and ActionHouse becomes idle (`actionscan`), and periodically while open when the last completed scan is older than `scaninterval` minutes (`periodicscan`). New triggers default off; interval defaults to 60. Due scans wait for prompts, forms, operations, and other scans to finish instead of being dropped, and multiple triggers share one pending scan. Closing the AH cancels pending automatic scans. Owned market checks remain separate and show a compact `market scan 4/12 [####--------]` strip; toggle with `ownedscan` (default on). Database updates from completed Auctionator scans refresh ActionHouse rows, boards, and fallback prices.
- **Diagnostics:** `:probe` reports the Auctionator API functions and integration status.

### Market actions and repeat

- Capped commodity orders from the command line: `:buy 20 "Copper Ore" <= 45s` resolves the exact commodity, loads its lots, and proposes the cheapest quantity within the ceiling.
- The native quote is checked again against `quantity × ceiling`; if the market moved above it, the quote is cancelled before confirmation.
- Ruled posting: `:post 20 "Linen Cloth" under 1c 24h` stages the normal sell form with quantity, duration, and pricing applied. It never submits the form.
- Relative posting rules (`match` or `under N`) are remembered per item after a successful post, along with duration. Rules never store quantity or absolute prices. `:rules` lists them and `:rules forget <item>` removes one. Disable automatic remembering with `:set postrules=off`.
- `.` repeats the last buy ceiling/quantity or posting rule on the current Buy or Sell row, always producing a fresh quote or form. A count (`3.`) overrides the quantity.
- Command-line capped buys remain commodity-only; non-commodity bulk buyouts use the Buy detail quantity prompt or visual selection.

### Target board

- `:want "Copper Ore" <= 45s` adds a realm-scoped price flag; `:wants` opens the target board. Wants track an item and unit-price ceiling only—no quantity.
- A target shows the last observed best price, quantity available at or below its ceiling (information only), and observation age. It is ready when the best observed unit price is at or below its ceiling. Only complete lot checks update the status.
- Opening the board checks stale visible targets after a short idle and only when no query or modal is active. `r` checks the selected target and `R` checks all targets sequentially through the normal auction query and throttle path. Checks stop on cancellation, closing, combat, scan lock, or auction house close and do not add price-history samples.
- `Enter` on a target prompts for the buy quantity at purchase time, prefilled with the amount available at or below the ceiling, then runs the capped buy. `e` edits the ceiling, `d` removes. Targets update opportunistically from normal item views and purchases.

### Kits

- Named account-wide shopping lists with per-component quantities, price ceilings, optional total budget, and bag subtraction (on by default).
- `:kit add flask 20 "Fel Lotus" <= 2g`, `:kit flask` (open), `:kit run flask`, `:kit stop [flask]`, `:kit budget flask 100g`, `:kit bags flask on|off`, `:kit remove flask "Fel Lotus"`, `:kit delete flask`.
- `:kit run` checks every shortfall first and refuses to start if any component is unavailable within its ceiling or the estimate exceeds the remaining budget.
- A run stages one normal buy quote at a time. Each purchase still needs `y`; after confirmation the next missing component is prepared automatically. Quote, cap, budget, cancellation, or auction-house changes pause the run. Re-running the kit resumes from current bag contents.
- Run progress is session-only; kit definitions persist.

### Relative value lens

- Buy rows with enough local price history show a compact comparison such as `-28%` against the 30-day typical lowest unit price (like-for-like, median of historical lowest observations).
- Annotations require at least 3 samples spanning at least an hour; otherwise the row stays unmarked. Item detail shows the typical price and sample count. The lens uses no extra auction queries and only visible rows.
- `:sort value` orders confident discounts first and unknown rows last on live Buy. `:set lens=off` hides annotations and clears them immediately.

### Interface

- Item icons in every list row.
- Search history with grey inline suggestions in the `/` prompt: `Tab` accepts, `Shift-Tab` restores the previous prefix.
- Vim-style navigation and counts (`5j`, `gg`, `G`, `Ctrl-d`, `Ctrl-u`), with relative line numbers in the left gutter: the cursor row shows its absolute line and every other row shows its distance from the cursor.
- Target and kit boards use the same relative-number gutter beside the row text.
- Visual mode for selecting rows with a distinct cursor accent bar/outline and tinted visual-range fill.
- Mouse controls for the main list: left click selects a row, left drag across rows enters visual mode, right click runs the contextual action on Buy (open detail or purchase on item/commodity rows), Sell (post), or Owned (cancel) using the clicked row or active visual range, and middle click goes back like `Backspace`. The mouse wheel scrolls lists (including while hovering over rows), and `Ctrl`+wheel adjusts text size. While ActionHouse is displayed, its root window and relative-level rows/panels sit permanently above Blizzard's auction house, with a full-screen blocker one level below the root; Blizzard's auction house stays open and mouse suppression is only a minimal show-time fallback, never re-applied from click, focus, refresh, or event handlers. Confirmation dialogs have clickable Confirm/Cancel buttons, the Sell form has clickable Post Auction/Close/Cancel Remaining buttons, and clicking inside the addon keeps keyboard capture active.
- **Settings** opens a separate two-pane panel without leaving the current main tab. A left sidebar lists **ActionHouse**, **Plugins** management, and each enabled plugin that declares settings; the right pane shows that page with section headings, descriptions, scroll position, and hover/selection highlighting. Changes apply immediately and match `:set`. Left click selects. The wheel scrolls the pane; only when directly over a setting’s value box does wheel adjust/toggle it; right-click anywhere on a switch/choice row flips it. Hovering the value box uses a thin outline rather than covering the value. Clickable `-`/`+` remain; `Enter` opens a settings-owned digits-only editor with Enter commit and Esc cancel. `j`/`k` and `w`/`s` move and skip headings, `a`/`d` switch sidebar pages, `-`/`=` adjust numeric values, `{`/`}` jump sections, `/` finds a setting across pages by label/description, and mouse wheel scrolls without zooming. The same `-`/`=` adjustment works on selected/editing filter levels. Inside an open panel, `h`/`l`, `[`/`]`, or `Tab`/`Shift-Tab` switch sidebar pages; main-window `h`/`l` cycle the main tabs, including plugin-contributed tabs.
- **Plugins** opens a separate panel with enabled plugin pages such as Cheap Upgrades. Disabling a plugin in ActionHouse removes it from both panels and stops its ActionHouse callbacks without unloading its addon. Disabling the plugin addon in the client's AddOns list prevents it from loading at all. It never includes ActionHouse settings, and plugin pages never appear in Settings. Both panels are outside the main tab strip and `h`/`l` navigation; `Esc` closes the open panel and returns to the same main tab.
- Thirty-seven built-in UI themes: `midnight` (default), `parchment`, `highcontrast`, `nord`, `espresso`, the four Catppuccin flavors (`catppuccin-mocha`, `catppuccin-macchiato`, `catppuccin-frappe`, `catppuccin-latte`), `dracula`, `gruvbox-dark`, `tokyo-night`, and `rose-pine`.
- WoW-inspired themes: `stormwind`, `orgrimmar`, `moonglade`, `icecrown`, `fel`, `molten-core`, `duskwood`, `ironforge`, `thunder-bluff`, `zandalar`, `elwynn`, `dalaran`, `blackrock-spire`, and `ungoro` (aliases `ungoro-crater`, `un'goro`, `un'goro-crater`, `crater`).
- Joke themes: `flash-bang` (blinding light, still readable), `sap` (sleepy stealth green and sap yellow), `murloc` (tidepool teal with a bubble ripple gag), and `hearthstone-inn` (light tavern oak and Hearthstone blue; aliases `hearthstone`, `inn`, `hearth`). Flash Bang, Sap, and Murloc play a one-shot visual gag when selected deliberately with `:theme`, `:set theme=`, or the picker's Enter/click; hover and `j`/`k` previews stay quiet. Hearthstone Inn is static. Disable effects with `:set gags=off`.
- Ryan Gosling-inspired themes: `literally-me` (night-drive noir; aliases `gosling`, `drive`), `kenergy` (candy pink and aqua; aliases `ken`, `barbie`), and `blade-runner-2049` (smog amber and teal; aliases `blade-runner`, `2049`, `br2049`).
- Editor palettes: `kanagawa`, `everforest`, and `solarized-light` (aliases `solarized`, `sol-light`).
- Theme commands accept display names and spaces: `:theme flash bang`, `:theme molten core`, `:theme thunder bluff`, `:theme un'goro crater`, and `:theme literally me` all work.
- `:theme` opens a scrollable modal theme picker with theme swatches, live switching as you highlight, keyboard/mouse support, and custom theme creation/editing.
- Custom themes: `:theme create <name> [from <base>]`, `:theme set <name> <slot> <#rrggbb[aa]>`, `:theme delete <name>`, and `:theme slots`. Custom themes are saved in `ActionHouseDB.customThemes` and appear in the picker.
- Command-line history: the `:` prompt previews recent matching commands as grey inline text; `Tab` accepts/completes and `Shift-Tab` restores the previous prefix.
- Exact quoted searches: `"Copper Ore"` uses ExactMatch with default quality filters; quoted item IDs/links open that exact item directly.
- Search, local filters (`quality=epic qty>=20 -bound`), and sorting.
- Command line with completion and history.
- `y`/`n` confirmations for buying, bidding, and cancelling, with clickable Confirm and Cancel buttons. `Enter` and `Space` also accept, and `n`/`Esc` cancels. Buyouts and bids use Blizzard's secure `BUYOUT_AUCTION` and `BID_AUCTION` popups; cancellations use Blizzard's `CANCEL_AUCTION` popup.
- Keyboard capture pauses in combat.
- Gamepad control maps D-pad/stick directions, face buttons, and shoulders to the same navigation and actions. B/Circle and View/Back go back, while Start/Menu exits ActionHouse; the title bar also has clickable Back and Exit buttons. Hold up/down to repeat, use left/right for numeric prompts and editors, and use A/B to confirm or cancel protected cancellations. Free-text entry still requires the keyboard. See `INPUT.md` for the full mapping.
- Window position, text size, history, and settings persist.

## Keymap

| Key | Action |
| --- | --- |
| `j` / `k`, `s` / `w` | down / up (counts work; unbind movement keys to use `s` / `w`) |
| `gg` / `G` | first / last row |
| `Ctrl-d` / `Ctrl-u` | half page |
| `Ctrl-f` / `Ctrl-b` | full page |
| `H` / `M` / `L` | top / middle / bottom of the screen |
| `gt` / `gT`, `Tab` / `Shift-Tab`, `d` / `a` | next / previous tab |
| `/` | search |
| `?` | help |
| `:` | command line |
| `Enter` / `o` / `Space` | open row or primary action |
| `b` | bid |
| `B` | buyout |
| `p` | post (Sell) |
| `f` | toggle favorite (Buy or a plugin that supports it) |
| `A` | search the selected item (or kit components) in Auctionator |
| `b` / `B` / `Enter` in visual | buy selected commodity lots/non-commodity item auctions, or queue selected plugin-tab rows |
| `x` / `Delete` / `Enter` / `Space` | cancel selected owned auction(s); visual selection cancels all selected, `Nx` cancels `N` from cursor |
| `v` / `V` | visual mode on the current row (in Sell, select stacks before `p`/`Enter` to batch post) |
| left click / left drag | select a row / drag across rows to enter visual mode |
| right click | Buy: open detail or purchase, Sell: post, Owned: cancel (clicked row or visual range) |
| middle click | back (same as `Backspace`) |
| `Ctrl-=` / `Ctrl--`, `Ctrl` + wheel | zoom in / out in 5% steps (50–200%, default 100%, saved) |
| `Backspace` | back |
| `Esc` | back out of the topmost prompt/panel/editor or clear pending keys; never closes ActionHouse (in the buy quantity prompt, `Esc`, middle-click, or double `Backspace` closes only the prompt) |
| `.` | repeat the last buy or posting rule on the current row |
| `q` / `Q` | close ActionHouse / close the auction house (along with `:q`) |

Exact behavior depends on the active tab; press `?` in game for the contextual help.

## Commands

| Command | Description |
| --- | --- |
| `:help` | keymap and command reference |
| `:tutorial [start [lesson]\|stop\|reset\|status]` | account-wide interactive tutorial; `start` accepts `core`, `themes`, `history`, or `power` |
| `:demo [buy\|sell\|owned\|bids]` | fixture data, no real auction house actions |
| `:live` | live Buy view while the auction house is open |
| `:status` | diagnostics |
| `:mem [mark\|gc]` | memory counters; `mark` records a baseline, `gc` collects garbage first |
| `:update [on\|off]` | show or toggle in-game notices when another ActionHouse player has a newer version |
| `:throttle [reset]` | throttle state; `reset` closes the AH and reloads |
| `:reload` | close the AH and reload the UI |
| `:search <text>` | set search text; wrap in quotes for exact name or quoted item ID/link |
| `:filter <expr>` | local filter |
| `:sort <field> [asc\|desc]` | sort (`value` ranks confident Buy discounts first) |
| `:set <key>=<value>` | any setting listed under [Settings](#settings); the same controls are available in the Settings tab |
| `:buy [qty]` | buy the selected commodity quantity |
| `:buy <qty> <item> <= <unit-price>` | capped commodity order with rechecked quote |
| `:post <qty> <item> [under <amount>\|match\|at <price>] [2h\|8h\|24h]` | stage a ruled commodity post |
| `:want <item> <= <unit-price>` | add or update a price flag |
| `:wants` | open the target board |
| `:unwant <item\|itemID>` | remove a target |
| `:rules` | list remembered posting rules |
| `:rules forget <item\|itemID>` / `:rules clear` | forget one or all posting rules |
| `:kits` | open the kit list |
| `:kit <name>` | open a kit board |
| `:kit add <name> <qty> <item> <= <price>` | add or update a kit component |
| `:kit run <name>` / `:kit stop [name]` | start or resume / stop a guided kit run |
| `:kit budget <name> <money>` | set an optional kit budget |
| `:kit bags <name> on\|off` | toggle bag subtraction |
| `:kit remove <name> <item>` / `:kit delete <name>` | edit or delete a kit |
| `:bid [money]` | bid or raise a bid |
| `:raise [money]` | raise the selected bid |
| `:post` | open or submit the sell form |
| `:cancel` | cancel the selected owned auction |
| `:price` | refill the sell form price |
| `:favorites` / `:fav` | search favorite items |
| `:theme [name]` | open the theme picker, or switch directly to a named theme (spaces and aliases accepted) |
| `:theme create <name> [from <base>]` | create a custom theme copied from a base theme |
| `:theme set <name> <slot> <#hex>` | set a custom theme color |
| `:theme delete <name>` | delete a custom theme |
| `:theme slots` | list editable custom theme color slots |
| `:back` | leave item detail or the sell form |
| `:refresh` | refresh the current view |
| `:more` | load more buy results |
| `:scan [incremental\|replicate\|status]` | start an Auctionator scan (when ActionHouse: Auctionator is enabled) |
| `:auctionator [status\|lists\|import ...\|export ...\|history ...\|sync ...\|search ...]` | open Auctionator, share lists, import history, or search items (alias `:ator`; requires ActionHouse: Auctionator) |
| `:history [itemID\|name\|clear]` | show recorded price history and trend for the selected or named item |
| `:settings` | open the Settings panel |
| `:plugins [id\|name]` | open the Plugins panel, optionally selecting a plugin page; `:plugins enable\|disable <id\|name>` changes state, and `:plugins list` reports state |
| `:upgrades` | open the Cheap Upgrades page in the Plugins panel (when its plugin addon is enabled) |
| `:flip` / `:flips` | open the Deal Finder Flip tab (when its plugin addon is enabled) |
| `:vendor` | open the Deal Finder Vendor tab (when its plugin addon is enabled) |
| `:disenchant` / `:de` | open the Deal Finder Disenchant tab (when its plugin addon is enabled) |
| `:tab <name>` | switch among the main tabs, including plugin-contributed tabs |
| `:b` / `:blizzard` | return to Blizzard's auction house |
| `:q` | close ActionHouse and the auction house |
| `:messages` | recent messages |
| `:version` | version and client |

## Settings

Open **Settings** with its button beside the main tabs or with `:settings`. The **ActionHouse** tab groups the preferences below, the **Plugins** tab enables or disables installed plugins, and enabled plugins that declare settings add their own tab to this Settings panel. Disabled plugins keep their management row so they can be enabled again without reloading. Use `[`/`]` or `Tab`/`Shift-Tab` to switch settings tabs. In each tab, `j`/`k` moves, `Enter`/`Space` toggles or cycles, and `Left`/`Right` changes choices and numbers. Numeric rows also have clickable `-`/`+` controls, and `Enter` opens an exact-entry prompt. The Theme row opens the existing theme picker. Changes apply immediately and persist. `Esc` closes the panel without changing the main tab. Commands remain available for ActionHouse settings and use the same validation and effects.

Plugin pages live behind the separate **Plugins** button or `:plugins`; `:upgrades` opens the Cheap Upgrades page there when the **ActionHouse: Cheap Upgrades** addon is enabled. A plugin with both pages and settings appears in each panel independently.

```
:set auto=on|off          open ActionHouse when the auction house opens
:set confirm=always|off   ask y/n before buy, bid, and cancel
:set scrolloff=0-20       rows kept above and below the cursor (default 10)
:set update=on|off        show local notices when another ActionHouse player has a newer version
:set buyqty=on|off        prefill commodity buy qty with available at selected price (default on)
:set gags=on|off          one-shot Flash Bang, Sap, and Murloc effects (default on)
:set lens=on|off          relative value annotations in Buy (default on)
:set postrules=on|off     remember relative posting rules after success (default on)
:set ator=on|off          use Auctionator fallback prices (default on)
:set autoscan=on|off      scan once when the AH opens (default off)
:set actionscan=on|off    scan when idle after successful buys, bids, posts, or cancels
:set periodicscan=on|off  scan periodically while the AH is open (default off)
:set scaninterval=5-1440  minutes between periodic scans (default 60)
:set ownedscan=on|off     auto-check Owned market prices when Owned opens (default on)
:set flipdiscount=5-90    Deal Finder minimum Flip discount (default 30)
:set flipmaxage=1-30      maximum quote age in days for deal tabs (default 7)
:set flipqty=1-1000       Flip quantity cap for total profit estimate (default 20)
:set flipfalling=on|off   allow falling-market Flip candidates (default off)
:set theme=<name>         switch theme, including WoW, joke, Gosling, and custom themes
:set text=50-200          scale ActionHouse text and controls
:theme                    open the theme picker
:theme <name>             switch theme directly; aliases such as gosling and drive work
```

The Settings tab shows confirmation as **Always** or **Off**. `:set confirm=threshold` remains accepted as an alias for `always` because threshold currently has no distinct behavior.

## Sell confirmation

ActionHouse does not add its own confirmation before posting. Press `Enter`, `Space`, or `p` to post. If the client requires confirmation, Blizzard's confirmation dialog appears and the post completes when you accept it.

When batch-posting selected stacks, ActionHouse sends one auction house post request with the selected total quantity; the client splits it into the required stacks and reports multi-sell progress. Each post may show Blizzard's confirmation dialog, and posting stops with a partial-post message if the client reports a failure. The form shows per-stack progress; pressing `Esc` while posting cancels the remaining client multi-sell stacks.

## Update notices

When ActionHouse players share a guild, party, or raid, their clients quietly exchange their addon version over WoW addon messages. A client that sees a newer ActionHouse version prints a one-time local CurseForge update reminder. No regular chat messages are sent, no player names or other data are shared, and notices can be disabled with `:update off`.

## Troubleshooting

Run `/ahv status` first. It prints the addon version, client build, auction state, throttle state, query state, and UI mode. ActionHouse lets the auction house's native throttle queue pace requests instead of rejecting actions locally; the status bar shows `thr: OK`, `thr: QUEUED`, `thr: SENT`, or `thr: WAIT`.

- `thr: STUCK` means Forever's auction house throttle has frozen (`IsThrottledMessageSystemReady` stuck `false`). `/reload` now closes the AH first and clears it; `:throttle reset` does the same on demand.
- `:throttle` prints the throttle state and how long it has been unavailable. `:throttle reset` closes the AH and reloads the UI.

- `:mem` — print Lua heap, price-history counts, browse-row counts, cache sizes, market/session/value cache sizes, and scan snapshot counters. Use `:mem mark` for a baseline and `:mem gc` to collect garbage first. Closing the auction house drops session caches while preserving saved history, targets, kits, and preferences; one forced Lua collection runs 30 seconds later if the auction house remains closed and is cancelled on reopening.
- `:probe` — dump client and API details to chat and `ActionHouseDB`.
- `:probedump` — print the last saved probe.
- `:keytest` — show normalized key tokens; `Esc` exits.

These diagnostics are safe to leave enabled; `:probe` does not make mutating auction house calls.

## Compatibility

ActionHouse uses the modern `C_AuctionHouse` API and Blizzard's auction house frames. Auctionator is supported through the separate ActionHouse: Auctionator addon included in the release zip: ActionHouse can use its prices as labelled fallbacks, import its daily history, share shopping lists as kits, hand searches off to Auctionator, and start scans without replacing Auctionator's UI or settings. Disable that addon in the AddOns list to remove the integration completely. Other auction house addons (TSM, Auctioneer, etc.) may also hook the same APIs. If you see duplicate windows or missing results, try ActionHouse with the other auction house addon disabled. Please report compatibility problems on the CurseForge project page.

## Development

Source of truth: https://github.com/bookenjoyer67/ActionHouse

```bash
./install.sh              # copy into the Forever client; /reload to pick it up
./install.sh --link       # symlink instead, for iteration
lua5.1 tests/run.lua      # unit suite
lua5.1 tests/smoke_ui.lua # headless UI walkthrough
stylua --check .          # formatting
selene Util/Money.lua Util/Keys.lua Core/State.lua Core/Demo.lua
```

`.pkgmeta` lists what is kept out of the release zip; `install.sh` reads that same list so a local install matches a downloaded release.

CI runs on pull requests and pushes to `main`: Lua 5.1 syntax checks, both test suites, a no-upload packager build, and zip verification (TOC entries exist, every Lua file is listed in the TOC, the version and CurseForge project match, and no dev files ship). The verified zip is kept as a short-lived CI artifact. Release zips live on GitHub Releases; `dist/` is not committed.

### Releasing

Commit and push the code you want to ship, then release from a clean `main` with one command:

```bash
./release.sh 0.9.7
```

`release.sh` requires `git`, Lua 5.1 (`lua5.1`), and an authenticated `gh` CLI. It checks that `main` is clean and synced with `origin`, verifies the version and GitHub setup, and then:

1. Uses an existing `## x.y.z` section in `CHANGELOG.md`, or drafts one from commits since the previous release and opens it in your editor.
2. Updates the version metadata in `ActionHouse.toc` and `Core/Core.lua`, then runs the unit and UI smoke suites locally with that version before committing.
3. Commits the changelog and version metadata as `Release x.y.z`, then pushes `main`.
4. Waits for CI on that commit. If CI fails, no tag is pushed; fix the issue, push, and rerun the same command.
5. Creates and pushes the annotated `x.y.z` tag after CI passes.
6. Watches the **Release** workflow and prints the GitHub and CurseForge URLs when it finishes.

Preview without changing anything with `./release.sh 0.9.7 --dry-run`, or supply prewritten notes with `./release.sh 0.9.7 --notes-file notes.md`. The script only commits release metadata; uncommitted code is rejected and never included.

The Release workflow checks that the tag is annotated, reachable from `main`, and documented in `CHANGELOG.md`. It stamps the version into the build workspace (the tag remains the version source of truth), preflights the package without uploading, and requires `CF_API_TOKEN`. One packager run then builds the zip, uploads it to CurseForge and the GitHub Release, and uses that version's `CHANGELOG.md` section as the release notes. A missing or rejected CurseForge token fails the release; the packager does not create a GitHub-only release by accident.

`workflow_dispatch` can re-run the workflow against a tag. Use its `skip_curseforge` input only when CurseForge already accepted the file and the GitHub upload failed—otherwise a rerun uploads a duplicate CurseForge file.

One-time GitHub setup:

- Create an Actions environment named `release`. Restrict it to version tags, optionally require a reviewer, and add the CurseForge API token as its `CF_API_TOKEN` secret. Rotate the secret there when the token changes; never commit it.
- Protect `main` and require the CI `Test and package` check before merging.
- Restrict who can create or push version tags so only maintainers can start a release.

## License

MIT. Copyright (c) 2026 catperson.online. See [LICENSE](LICENSE).

## Links

- CurseForge: https://www.curseforge.com/wow/addons/actionhouse
