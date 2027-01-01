# Changelog

## Unreleased

- Move remaining root Lua files into Core/ and update .toc/test paths (no behavior change).
- Group addon Lua files into feature folders (Auction/, Manage/, Sell/, Actions/, Commands/, Plugins/, History/, Tutorial/, Theme/) and update .toc/test paths (no behavior change).
- Split Frame construction (UI/Framework.lua), tabs (UI/Tabs.lua), and show/hide/demo/event lifecycle (UI/Lifecycle.lua) out of UI/Frame.lua (no behavior change).
- Split Categories.lua (no behavior change).
- Split UI/Board.lua into smaller board modules (no behavior change).
- Split UI/Panel.lua into smaller panel modules (no behavior change).
- Split Settings panel construction/rendering and editing/actions out of UI/Settings.lua (no behavior change).
- Split Cheap Upgrades plugin into UpgradeModel.lua and UpgradePage.lua with a thin entry file (no behavior change).
- Split Sell duration helpers (SellDuration.lua), price model/requests (SellPriceModel.lua), and price response handlers (SellPriceEvents.lua) out of SellPricing.lua (no behavior change).
- Split List cell formatting (UI/ListCells.lua), row mouse/drag handling (UI/ListMouse.lua), and row creation/layout (UI/ListRow.lua) out of UI/List.lua (no behavior change).
- Split own-cancel job flow (AuctionOwnCancel.lua) and buyout/bid prompts (AuctionPrompts.lua) out of AuctionBuyout.lua (no behavior change).
- Split tests/smoke_ui.lua into tests/smoke/harness.lua plus ordered test chunk files (same 2362 checks).
- Split tutorial panel construction/layout (UI/TutorialLayout.lua) and highlight/coach/hub view logic (UI/TutorialViews.lua) out of UI/Tutorial.lua (no behavior change).
- Split tutorial lesson data (TutorialLessons.lua) and hub/coach presentation (TutorialPresentation.lua) out of Tutorial.lua (no behavior change).
- Split History persistence/records (HistoryStore.lua) and Auctionator import/scan recording (HistoryAuctionator.lua) out of History.lua (no behavior change).
- Split plugin registry/commands/events/settings (PluginsRegistry.lua) and main-tab handling (PluginsTabs.lua) out of Plugins.lua (no behavior change).
- Split Filters panel construction/render (UI/FiltersLayout.lua) and inline editing/apply logic (UI/FiltersEdit.lua) out of UI/Filters.lua (no behavior change).
- Split command definitions into per-domain tables under Commands*.lua, assembled in original order by Commands.lua (no behavior change).
- Split Frame tutorial glue (UI/TutorialGlue.lua), detail/status/theme (UI/Detail.lua), Blizzard-AH shield (UI/BlizzardShield.lua), and protected actions (UI/Protected.lua) out of UI/Frame.lua (no behavior change).
- Split SellForm widget construction/styling/layout (UI/SellFormLayout.lua) and keyboard/input handling (UI/SellFormInput.lua) out of UI/SellForm.lua (no behavior change).
- Split Actions parsing/rules/repeat (ActionsParse.lua), plugin buy queue (ActionsPluginBuy.lua), and quote/kit callbacks (ActionsKits.lua) out of Actions.lua (no behavior change).
- Split Sell pricing/price handlers (SellPricing.lua), bag refresh (SellBags.lua), form fields/validation (SellFields.lua), and posting job flow (SellPost.lua) out of Sell.lua (no behavior change).
- Split Manage chat notices/owned-status (ManageNotices.lua), market probe (ManageMarket.lua), owned/bid row building (ManageRows.lua), and cancel/bid job handling (ManageCancel.lua) out of Manage.lua (no behavior change).
- Split Auction commodity purchase (AuctionCommodity.lua), item buyout/own-cancel jobs (AuctionBuyout.lua), and event handling (AuctionEvents.lua) out of Auction.lua (no behavior change).
- Split Auction browse query/filter/search (AuctionQuery.lua) and rows/favorites/detail navigation (AuctionRows.lua) out of Auction.lua (no behavior change).
- Split Auction item-meta cache (AuctionCache.lua) and throttle/timeout plumbing (AuctionThrottle.lua) out of Auction.lua (no behavior change).
- Split theme palette data into ThemePalettes.lua (no behavior change).
- Split scan overlay/scan-lock UI (UI/ScanUI.lua) and key catcher/focus/input plumbing (UI/KeyFocus.lua) out of UI/Frame.lua (no behavior change).
- Split row/deal-universe snapshots (UI/Snapshots.lua), theme effects (UI/ThemeEffects.lua), and update driver/periodic sync (UI/UpdateDriver.lua) out of UI/Frame.lua (no behavior change).
- Split panel/help/search/plugin panel handling (UI/Panels.lua) and buyout/bid/quantity/cancel confirm dialogs (UI/Dialogs.lua) out of UI/Frame.lua (no behavior change).

## 1.1.10

- Mouse wheel scrolling (and ctrl+wheel zoom) now works while hovering over list rows and row children.
- `Esc` never closes ActionHouse: only `q`/`Q`, `:q` (`/q` in the command prompt), and the Exit control close it. `Esc` backs out at most the topmost prompt/panel/editor (including the buy quantity prompt, where it closes only the prompt and returns focus to the key catcher), consumes the key so Blizzard's default Escape handling cannot close the auction house, and does nothing when there is nothing to back out of. Middle-click also closes the quantity prompt, and pressing Backspace twice quickly in the quantity prompt (single Backspace still deletes text normally) closes only the quantity prompt and restores key-catcher focus; double-Backspace detection works through both the prompt EditBox (including text-change fallback when keydown events are not delivered) and the ActionHouse key catcher, and shows a status hint after the first press.
- Fix dropped and delayed list row clicks: the commodity name overlay's OnEnter/OnLeave scripts implicitly enabled mouse clicks in WoW, swallowing left/right clicks over the item-name area and losing the row mouse-up so drag state leaked into later clicks. Keep the overlay click-transparent again and stop binding its key-focus hook. Plain row selection now works even while the background scan lock state is active, stale drag state self-heals on a new press, refresh, or row enter after the left button is released, and changing list columns cancels any drag.
- Fix mouse button reliability: ActionHouse's root frame is now created at a high `FULLSCREEN_DIALOG` level before its child rows, panels, prompts, and lists, and its full-screen blocker sits one level below the root. ActionHouse therefore stays permanently above Blizzard's `AuctionHouseFrame` and its descendants (including widgets Blizzard rebuilds later) without fighting or re-layering Blizzard widgets. Blizzard's auction house frame is never hidden, and Blizzard `StaticPopup` buyout/bid/cancel dialogs are raised above the ActionHouse root and blocker so they remain clickable.
- Removed the fragile `GetMouseFocus`/`ownsClickFocus` mouse-ownership gating from the focus bindings. Left and right clicks are handled deterministically by rows and buttons in Buy, Sell, Owned, and Bids, and middle click on any ActionHouse-bound frame (except the blocker) goes back like `Backspace` exactly once per physical click.
- Removed per-click and periodic Blizzard auction-house suppression passes, cached re-application, and Blizzard frame-level lowering from click/focus/event/periodic paths. Suppression is now a single minimal best-effort mouse-inert pass when live ActionHouse is shown, restored on hide; refresh, row clicks, focus changes, and auction-house events never walk or mutate Blizzard's widget tree.
- Fix live Sell tab row clicks: left-clicking a bag row selects it (cursor, highlight, and details), and right-clicking or pressing `p` opens the posting form.
- Tolerate secret booleans on protected Blizzard frames instead of crashing while suppressing/restoring their mouse input.

## 1.1.9

- Keep Blizzard's auction house open while ActionHouse is displayed: block the ConsolePort/gamepad cursor from interacting with Blizzard AH widgets by making the Blizzard auction house frame and its descendants mouse-inert while ActionHouse is displayed, without hiding the frame (which triggers its close handler and closes the auction house session). Blocker stacking changes are reverted so ActionHouse's own gamepad navigation and cursor clicks keep working.
- Stop held gamepad repeat only when the mapped controller state explicitly reports the button released; unavailable or unreadable state no longer cancels a hold.

## 1.1.8

- Stop gamepad direction/trigger auto-repeat from scrolling endlessly when a release event is missed (for example with ConsolePort installed): repeat now verifies the physical button state each tick and stops on capture/focus loss, keyboard or mouse input, prompts, protected popups, scan lock, and controller disconnect.

## 1.1.7

- Fix typing `/` in the search prompt and category paths (such as `@container/...`) opening the chat panel and stealing keyboard focus, which left character movement unlocked and could close the auction house.

## 1.1.6

- Release gamepad input capture, keyboard propagation, focus, and controller hint state when ActionHouse closes so ConsolePort mapped gamepad buttons keep working after exiting ActionHouse.
- Fix Escape during an Auctionator scan to unlock controls instead of closing the auction house; gamepad B/Back also unlocks the scan lock.

## 1.1.5

- Remove the redundant ActionHouse pre-confirmation screen before Blizzard's `BUYOUT_AUCTION` popup for non-commodity item buys, including quantity and visual bulk buyouts and plugin queued buys, so Blizzard's secure popup is the only confirmation per auction.
- Route item buyout and bid confirmations through Blizzard's native `BUYOUT_AUCTION` and `BID_AUCTION` static popups so buying and bidding use the secure client path and no longer fail with "Interface action failed because of an addon"; the bulk buyout queue shows one popup per auction and advances only after the matching purchase settles, aborting cleanly on cancel, timeout, or error.
- Fix non-commodity item buyouts falsely reporting "Bulk buyout complete" when the purchase was not confirmed: purchases now settle only on the matching `AUCTION_HOUSE_PURCHASE_COMPLETED` event, while timeouts, errors, and blocked protected actions abort the queue or single action with an explicit unconfirmed/error message instead of claiming success.

## 1.1.3

- Add Back and Exit controls
- Allow gamepad confirmation of auction cancellations
- Add gamepad navigation and actions


## 1.1.2

- Buy all selected items from visual mode without quantity prompt
- Disable Deal Finder by default
- Retry pending item metadata loads
- Handle item data load results for Deal Finder metadata
- Refresh Deal Finder metadata when item info arrives
- Use compact main tab sizing
- Reduce tab-switch memory and allocation churn
- Add visual bulk buying on plugin tabs
- Reduce tab-switching latency
- Mirror Buy Filters in Deal Finder filter panels
- Add Disenchant tab and Deal Finder filters
- Improve Deal Finder coverage and flip scoring
- Place plugin tabs to the right of core tabs
- Add Deal Finder plugin with Flip and Vendor tabs
- Revert "Add the Deal Journal companion addon"
- Add the Deal Journal companion addon


## 1.1.4

- Fix non-commodity quantity bulk buyouts stopping after a stale item-list refresh by retrying for the next auction ID at the selected price
- Add controller navigation and actions: D-pad rows/tabs, A accept, B back, X visual mode, Y bid/buy, shoulder/page controls, numeric prompt adjustment, device-aware confirmation hints, and repeated-direction handling
- Let controller A confirm the protected auction-cancellation prompt through the same guarded hardware-event path as keyboard y
- Add Back and Exit controls: controller B/View goes back, Start/Menu exits ActionHouse, and the title bar exposes matching clickable buttons
- Buy every available item in selected non-commodity rows from visual mode without a quantity prompt
- Disable the experimental Deal Finder companion addon by default; enable it in the AddOns list to try it
- Add the ActionHouse: Deal Finder companion addon with Flip and Vendor main tabs
- Expand Deal Finder to merge live Buy, Auctionator scan, and ActionHouse history candidates with source/age labels
- Score Flip against conservative recent resale after undercut/cut, exclude falling and stale markets by default, and cap quantity for total estimates
- Expand Vendor candidates across fresh history/Auctionator quotes and conservatively estimate non-live quantities
- Add a Disenchant tab with standard Classic yield tables, material-price valuation, Enchanting warnings, and conservative estimates
- Expand the deal universe without an arbitrary item cutoff and add category-agnostic item metadata
- Add a shared category/source/profit filter panel for Deal Finder tabs mirroring Buy Filters controls, staged Apply/Clear, numeric money editors, and persistent per-tab state; `:filter` expressions map into the same state
- Add public plugin main-tab registration, read-only Buy/deal-universe snapshots (including vendor price, item metadata, recent history, and source/age), filter hooks, and `ActionHouseAPI.OpenMainTab`
- Cache Buy/deal-universe snapshots and Deal Finder candidate rows by data, filter, and settings revisions to reduce tab-switching latency
- Share one read-only deal-universe view across plugin tabs, lazily lay out list rows on tab switches, and avoid per-switch candidate row cloning to cut memory use and GC stalls
- Let visual mode on Deal Finder/plugin main tabs queue purchases for selected rows, verifying live prices and keeping per-purchase hardware-key confirmations
- Request missing item data, retry dropped item loads, and handle both item-info events so Deal Finder rows refresh as names/metadata arrive instead of staying stuck on `Item <id>` placeholders
- Use compact Results/Filters-style sizing for main tabs consistently across plugin tab changes and text scaling

## 1.1.1

- Expand plugin API with scoped handles and capabilities
- Exclude input contract doc from addon packages
- Enforce shared input contract and input regression coverage
- Split Auctionator into a standalone plugin addon
- Bump version to 1.0.7
- Split Cheap Upgrades into a standalone plugin addon
- Edit selected numeric rows and scroll help with wheel
- Show apply hint in filter header
- Adjust numeric values with minus and equals keys
- Open numeric editors from right-click
- Use dedicated filter value hitboxes and hide inline values
- Defer numeric editor focus to prevent duplicate digits
- Open numeric editor from hovered value shortcuts
- Shift filter numeric editor right
- Polish settings value hover and right-click toggles
- Handle real WoW right-click button names
- Standardize WASD movement and settings wheel hit zones
- Redesign settings navigation and fix upgrade tooltips
- Improve scan triggers, filters input, and upgrades page
- Add plugin enable and disable controls
- Separate settings and plugins with plugin settings
- Add settings and plugin panel


## 1.0.7

- Expand the plugin API with scoped handles, API v2 compatibility, plugin commands, events, status lines, provider registration, metadata, and read-only context helpers
- Move Auctionator integration into the separate ActionHouse: Auctionator addon shipped in the same release zip, requiring ActionHouse and Auctionator and disabled by unchecking it in the AddOns list
- Add separate Settings and Plugins panels with keyboard and mouse controls, kept outside the main tab cycle
- Let plugins contribute their own settings tabs and move Cheap Upgrades into a separate ActionHouse: Cheap Upgrades addon shipped in the same release zip, requiring ActionHouse and Cheap Upgrades and disabled by unchecking it in the AddOns list
- Add persistent plugin enable/disable management in Settings and :plugins enable/disable
- Add action-triggered and periodic Auctionator scan options with deferred scheduling
- Add mouse level/toggle controls and isolated numeric editing to Buy Filters
- Allow h/l to switch tabs inside Settings and Plugins panels
- Redesign Settings with sidebar navigation, mouse/wheel controls, section jumps, setting search, and isolated numeric editing
- Fix Cheap Upgrades tooltip ownership and Shift inspection so comparison tooltips do not stack or stick
- Standardize WASD movement aliases across list panels and scroll Settings unless directly over a value box
- Use a thin value-box hover outline and allow row-wide right-click toggles in Settings
- Allow - and = to adjust selected or editing numeric settings and filter levels
- Apply WASD movement consistently across target, history, theme, sell form, and plugin pages
- Make mouse clicks and wheel notches over value boxes and rows act exactly once
- Keep numeric editor focus deferred so the opening digit is never duplicated


## 1.0.6

- Fix audit regressions and complete performance cleanup


## 1.0.5

- Clean remaining compat guards and finish audit coverage
- Cache clock and modifier lookups in Compat
- Expand history and value regression tests
- Finish helper cleanup and expand regression coverage
- Remove dead subtle scan path and test-only APIs
- Cache list cells, value annotations, and panel repaint state
- Memoize detail lines and cache status components
- Cache sell form derived values and progress updates
- Fix cache invalidation edge cases found in audit
- Bound search-driven item index growth and GC scheduling
- Avoid per-lookup cache closure in Auctionator price
- Cache auction status labels and skip unchanged item index rows
- Remove retail duration leftovers and refresh docs
- Consolidate shared helpers and compat wrappers
- Remove dead code and clean up redundant branches
- Guard panel layout and list rebuild work
- Cache scan overlay frame work and update polling
- Cache UI styling and reuse list headers
- Cache remaining list textures and row layout work
- Streamline Value lookups and history indexes
- Remove hot-path table and string allocations
- Bound Auctionator misses and coalesce index refreshes
- Write packed history records in place and batch item limits
- Skip background chat and bag work when inactive
- Cache owned market keys and update probed rows only
- Cache and speed up row history summaries


## 1.0.4

- Avoid resending unchanged auction searches
- Skip redundant status and detail redraws
- Skip redundant auction row rendering
- Stop browse auto-import and collect after search bursts
- Apply own-listing sell price without waiting on owned refresh
- Coalesce rapid searches and prioritize sell price fetch
- Show first-open sell estimate and prioritize sell prefetch
- Prefetch selected sell item prices
- Restore direct sell price lookup flow
- Show fetching state before sell price can be sent
- Prioritize sell price lookup and show fetching feedback
- Bound search-driven caches and collect when idle
- Add delayed and idle garbage collection
- Label competitive own-listing auto prices
- Store packed history without automatic sample hydration
- Revert "Pack price history samples into flat arrays"
- Enforce item index cap during play
- Pack price history samples into flat arrays
- Bound persistent history and item index memory
- Resume owned market scan across tab switches
- Release session caches on auction house close
- Keep previous owned market labels during refresh
- Reset owned market checks when leaving the tab
- Show market scan progress and yield to player actions
- Refresh owned data before pricing and expire stale market labels
- Undercut competitive own listings when posting


## 1.0.3

- Base owned market status on live price buckets


## 1.0.2

- Run subtle Auctionator scan when Owned opens
- Simplify owned market status rules
- Distinguish own listings in owned market status


## 1.0.1

- Rename owned market statuses
- Show Auctionator market status on owned auctions


## 1.0.0

- Stop the value lens from auto-importing Auctionator history during browse searches, release the old browse rows before processing a new result, and run one delayed GC after a search burst goes idle.
- Apply sell prices immediately when the live bucket contains an own listing, refresh owned data in the background, and adjust once to the competitive 1c-undercut price without a second search or retry delay.
- Make rapid Buy searches single-flight and latest-wins: queue only the newest search, skip decoding superseded results, keep the current list visible, and report coalesced/discarded counts in `:mem`.
- Show an immediate Auctionator estimate labelled `estimate - fetching live...` on first sell-form open, prevent Auctionator/Owned scans starting while a sell prefetch or form is active, and report last sell-price fetch latency in `:mem`.
- Prefetch the selected Sell-tab bag item after a short debounce, cache live quotes briefly, and attach the sell form to an in-flight prefetch so pricing is ready before the form opens.
- Sell auto-pricing shows `fetching live price...` from form open, sends directly without waiting on Owned market probes, and resumes immediately when an Auctionator scan finishes.
- Bound search-driven caches: Value summaries/import checks cap at 500 and clear on AH close, Auction per-item caches drop from 2,000 to 500, Owned item-kind cache caps at 2,000, and idle GC can run after browse results settle.
- Run one forced Lua GC 30 seconds after leaving the auction house (cancel if reopened), prune market results for items no longer owned, and report the last forced GC in `:mem`.
- Label auto-priced competitive own listings as `competitive own listing - 1c` instead of claiming they matched the own listing.
- Reduce persistent memory: price history is stored as packed numeric arrays with no sample-table unpacking on reads, capped at 500 items × 30 samples and 45 days; the item index is capped at 5,000 entries at insertion time, and item-index session caches are released when the auction house closes.
- Drop auction-house session caches when the auction house closes, compact Owned market results to per-price summaries, and report market/session cache sizes in `:mem`.
- Switching away from and back to Owned keeps the existing market labels and resumes the background queue without restarting completed checks; manual Owned refresh (`r`) forces a fresh scan.
- Replace the automatic Owned Auctionator scan with an interruptible market scan that shows progress and pause state in the status bar and yields to player auction-house operations.
- Never undercut from stale owned data when auto-pricing: refresh owned listings before applying the competitive self-undercut rule, and fall back to not undercutting if freshness cannot be confirmed.
- Refresh Owned market checks after listing changes and every 30 seconds while keeping the last known label visible until its replacement arrives.
- When auto-pricing a new stack, undercut an own listing by 1 copper if another seller is also at that exact price; untouched manual prices and uncontested own prices stay unchanged.
- Start a subtle background incremental Auctionator scan when the Owned tab opens, with a low-key title progress badge, no overlay/lock/notification, and `:set ownedscan=on|off` (default on).
- Show an Owned **MARKET** column from live price buckets after subtracting your own listings: competitive when another seller matches your price, undercut when another seller is cheaper, or best deals anywhere, with price and check age in row details.
- Remove F6 category sheet overlay
- Add item autocomplete index and tree completion
- Show live category tree hint during search
- Fold category tree and preview selected syntax
- Import full Blizzard category tree
- Handle category sheet binding while editing
- Default category sheet binding to F6
- Add hold-to-view category search cheat sheet


## 0.11.4

- Add Ctrl wheel zoom


## 0.11.3

- Allow Enter and Space to cancel owned auctions
- Accept quantity prompts with Space


## 0.11.2

- Remove legacy zoom keybindings
- Add Ctrl zoom shortcuts and widen zoom range
- Center sell price numbers beside coin icons
- Shift sell price numbers left of coin icons


## 0.11.1

- Allow duration adjustment with h/l and a/d
- Use coin icons for sell price inputs


## 0.11.0

- Pin sold Owned rows to the top
- Cover equals key as plus adjustment
- Adjust sell price input with plus and minus
- Highlight selected sell price input
- Show inline price input hint
- Rework sell price inline input flow
- Add gold silver copper sell price controls
- Adjust all sell form rows with wheel and keyboard


## 0.10.6

- Add WASD navigation aliases


## 0.10.5

- Improved integration with auctionator (meant to compliment not replace).


## Unreleased

- Category search now accepts full Blizzard tree paths with inventory filters (`@armor/mail/feet boots`, alias `@armor/mail/boots`) while preserving legacy aliases. Opening the live `/` search prompt shows a small corner box that updates as you type: `@...` paths display the Blizzard category tree at the current level (filtering partial segments and opening the active category automatically), while plain or quoted text displays matching item names from a persistent item index seeded from ActionHouse data, Auctionator’s scanned database, and live results. Category autocomplete uses the Blizzard tree with aliases (`@armor/mail/b` → `@armor/mail/boots`, `@weapon/one` → `@weapon/one-handed`), and inline gray suggestions are accepted/cycled with `Tab`/`Shift-Tab`.
- Add `Ctrl` + mouse wheel zoom across the main list and panels without scrolling or adjusting values.
- Allow `Enter` and `Space` to cancel selected owned auctions, including visual selections, through the same Blizzard confirmation flow as `x`.
- Accept quantity prompts with `Space` as well as `Enter`.
- Replace the legacy `+`/`-` zoom bindings with `Ctrl-=` / `Ctrl--` (including shifted variants) and expand text zoom from 80–130% to 50–200%. Sell form price adjustment still uses `+`/`-`. Panels and the Sell form now fit smaller windows at high zoom, with the Sell form scrolling to keep the selected field visible.
- Pin sold auctions to the top of the Owned tab regardless of the active sort field or direction, while preserving the chosen sort and stable ordering within the sold and non-sold rows.
- Rework Sell form price entry around direct gold, silver, and copper numeric inputs labelled with the in-game coin icons instead of `g`/`s`/`c` suffixes; zero amounts are left blank. Input starts at the hovered value (or the row's first non-zero value); typing replaces it, `Tab` saves and moves Gold → Silver → Copper → Gold, `Enter` saves and exits, and `Esc` discards. Outside input, `h`/`l` and `A`/`D` step the selected duration or move between price values, `+`/`-` adjust the selected value by 1g/1s/1c, and the mouse wheel adjusts the hovered value or quantity/duration row. While editing, the active value is highlighted as selected (matching Buy quantity) so the next digit overwrites it, `+`/`-` still adjust the pending value by one unit, and a hint below the fields says to type a value and press Tab for the next box.
- Add WASD navigation aliases: `w`/`s` move up/down like `k`/`j`, and `a`/`d` switch to the previous/next tab like `h`/`l`. WoW movement bindings may need to be changed for the client to deliver these keys to ActionHouse.
- Integrate ActionHouse with Auctionator as a companion: a shared bridge uses Auctionator's public API with the `ActionHouse` caller ID, fixes the previous price API call signature, and keeps all Auctionator reads guarded and non-destructive.
- Use Auctionator's last low and age as labelled fallback prices for target/kit estimates, the value lens, item details, and sell-form auto-pricing when live data is unavailable; live quotes and touched manual prices always take precedence. Import Auctionator daily price history (`:auctionator history`, `:auctionator sync`) into ActionHouse history with deduplication, and enrich scan tracking with it.
- Add Auctionator navigation and list sharing: `A` opens the selected item or kit components in Auctionator, `:auctionator` switches to Auctionator's UI, and `:auctionator lists|import|export` shares shopping lists with kits (with confirmation before replacing existing kits/lists). Add `:set ator=on|off` and opt-in `:set autoscan=on|off` incremental scan on auction-house open. Update help, tutorial, README, and probe diagnostics.

## 0.10.4

- Desloping the owned tab.<!-- release.sh: Edit these release notes, save, and close the editor. -->
- Reconcile sold and active owned rows with shared auction IDs
- Keep partially sold commodity listings cancellable in Owned
- Fix Owned refresh dropping and mismatching terminal listings


## 0.10.3

- Refresh the tutorial's core lesson for current controls and workflows: mouse clicks, drag selection and middle-click Back; `Space`/`o` alongside `Enter`; quantity and one-auction-at-a-time item buying; live filters and category searches; Shift cursor-row comparison and the value lens; current Sell form controls; and Blizzard's cancellation popup with visual bulk cancels. New informational steps cover mouse controls, filters, and inspection without requiring live-only actions in demo mode.
- Show accounts that have already started the tutorial a one-time in-game message when the tutorial revision changes, pointing them to `:tutorial` to review the updated lesson.

## 0.10.2

- Bind middle mouse click to go back


## 0.10.1

- Bind Space as an additional confirm and primary-action key


## Unreleased

- Bind `Space` as an additional confirm/primary-action key matching `Enter` across the main list, visual mode, Sell form, target/kit boards, theme picker, filters, tutorial, and confirmation popups. `Space` no longer pages the main list down (`Ctrl-f`/`PageDown` still do), and text prompts keep `Space` as a normal character.
- Bind middle mouse click within the ActionHouse window to go back like `Backspace`, including item detail, the Sell form, theme picker/editor, and kit boards. Text prompts and confirmation popups remain unchanged, and clicking outside the window does not trigger Back.
- Fix Owned refreshes dropping sold or expired auctions that the server stops returning: server-reported terminal rows now stay visible like notification-reported rows. Ambiguous name-only sale/expiry notices wait for the next Owned refresh and resolve against the row that actually disappeared instead of marking an arbitrary same-name listing, and stale pending notices expire.
- Keep partially sold commodity listings active and cancellable in Owned: sale notices no longer override a still-active row that has remaining quantity, fully sold listings still show as sold, and cancelling a partially sold listing clears its retained terminal state.
- Keep Owned sold/expired rows independent from active rows that share the same auction ID: cancelling the active portion no longer hides sold portions, optimistic cancellation clears once no active row remains for that ID, and sold rows are retained separately from active snapshots.

## 0.10.0

Why not?
- Use cursor row as the source for Shift item inspection
- Document commit-per-task and guarded version bump rules for agents


## 0.9.11

- Make the list cursor row the single source for Shift item inspection. Pressing Shift now shows the Blizzard comparison for the cursor row immediately, keyboard/wheel/click cursor changes refresh it, and hovering another row neither overrides nor hides it. Releasing Shift clears the comparison and restores normal hover tooltips.
- Refactor cancellation into a shared `CancelService` job/pending/prompt/cleanup state machine and a single `ProtectedActions` layer. Owned single/bulk cancels and own-lot cancels share that cancellation state and use Blizzard's native `CANCEL_AUCTION` popup as the confirmation dialog, while keeping their own skip and stop behavior.
- Use Blizzard's `CANCEL_AUCTION` dialog for every cancel with visible ActionHouse keybindings: `y`/`Y` confirms and `n`/`N`/`Esc` cancels (key repeat is ignored). The popup is raised above the ActionHouse window and its original frame strata/level are restored when it closes. Mouse accept lets Blizzard's own button perform the protected cancel; keyboard confirm uses the hardware-key path. Bulk and own-lot cancels show one popup per listing and wait for `AUCTION_CANCELED` before showing the next; declining, externally closing, or blocking the popup aborts and clears the cancel job so retries are never stuck.
- Add Confirm and Cancel buttons to non-cancel confirmation dialogs. Confirm and Cancel are clickable and use the same safety and blocked-prompt checks as `y` and `n`/`Esc`; keyboard `y` continues to honor dialog cooldown.
- Add clickable Post Auction, Close, and Cancel Remaining buttons to the Sell form using the same validation, confirmation, and posting flows as `Enter`/`p` and `Esc`.
- Fix Sell form field focus handoff: submitting a field prompt restores catcher focus immediately, and hiding the form closes any open field prompt.
- Make Sell form fields clickable: click Quantity, Unit price, Starting bid, or Buyout to select it and open the same prefilled editor used by `i`/`e`, including hover feedback and the existing posting lock. Duration is now three inline choices (`2h`/`8h`/`24h`) selected by clicking or with `h`/`l` when the Duration row is active. `h`/`l` also lower or raise the selected price by 1c, stopping at zero.
- Keep ActionHouse keyboard capture after mouse clicks anywhere in the addon UI so subsequent keypresses no longer fall through to regular WoW keybindings; open prompts keep their edit-box focus.
- Add mouse controls for the main list: left click selects a row, left dragging across rows enters visual mode, and right click runs the contextual action for Buy (open item detail or prompt purchase on item/commodity rows), Sell (post), or Owned (cancel) on the clicked row or the active visual range. Existing prompts and confirmations still gate every action. Show right-click hints in the Buy/Sell/Owned status and title bars, startup messages, help, and tutorial copy.
- Replace the sell post panel's fake pulsing fill and floating per-stack bars with event-driven progress: the overall bar appears only for real multi-sell `posted / total` counts, indeterminate phases show status text only, and progress titles use singular wording for one stack/item.
- Update the Owned tab locally when WoW Forever reports that one of your auctions sold or expired through formatted notifications, expiry events with a usable auction ID, or the deduplicated chat-frame fallback; `AUCTION_HOUSE_SHOW_NOTIFICATION` triggers an Owned resync. Notices normalize colored item links, fall back to item-name matching when the auction ID is missing or unusable, and are captured even while ActionHouse is hidden. Local sold/expired status survives owned refreshes that still report the auction as active or drop it from the list; owned resyncs still run and defer while another query is pending.

## 0.9.10

- Add quantity-based bulk buying for non-commodity item price rows. Pressing buyout opens a quantity prompt prefilled with 1; normal mode buys only from the selected unit-price bucket, while visual selection can span selected price rows. WoW Forever groups identical auctions into one price row, so the quantity is the number of items to buy at that price; each item is bought as one auction with its own `y` hardware confirmation, results refresh to the next auction ID between purchases, and the flow stops on the first failure.
- Show typed level values live in the active Buy filter row while editing.
- Fix confirming a buyout leaving an empty, queryless item detail screen. The item screen now stays open, keeps the search breadcrumb, verifies an empty refresh before showing a neutral no-lots message, and returns to results only when Backspace is pressed.

## 0.9.9

- Add a Filters subview for live Buy with native level range, Uncollected Only, Usable Only, and rarity filters. Changes are staged and applied with one query; active filters are summarized in the search bar.
- Add categorical buy searches: use `@class` or `@class/subclass` in `/`, such as `@weapon` or `@weapon/sword copper`, to filter live auction results natively. Text and category remain independent; `@clear` removes the category.
- Fix confirming a buyout for the last item lot leaving an empty, queryless detail screen. The window now returns to refreshed search results while keeping the original query visible.

## 0.9.8

- Remove continuous UI updates while idle: the main window only runs frame updates while animations, scan progress, or Shift comparison are active.
- Move background scan detection and Upgrades polling to a lightweight timer, and stop sell-progress animation updates when nothing is animating.
- Coalesce item-info refresh bursts and index browse rows by item ID to avoid repeated full-list scans and refreshes.
- Cache filter parsing, normalized row text, sort keys, and price-history item counts for smoother large-list browsing and scans.

## 0.9.7

- right text editor
- Finishing touches to ci/cd pipeline
- Creating a CI/CD pipeline through Github actions so manually dragging and dropping a zip-file into curse forge isn't needed.


## 0.9.6

- Clean up internal state and UI plumbing across actions, tutorial, prompt completion, sell progress, theme picker, and update checks.
- Keep demo and live bid actions routed to the Bids tab consistently.
- Add CI checks and tag-driven GitHub and CurseForge release publishing.

## 0.9.5

- Fix WoW Forever auction duration mapping: posting durations are now labeled, parsed, and stored as 2h / 8h / 24h instead of the retail 12h / 24h / 48h labels. Selecting 24h now posts a real 24h auction.
- Fix cancel lag and stale owned listings: coalesce cancel/owned update events, avoid unnecessary owned rescans, lazily fetch cancel fees, skip owned rebuilds off-tab, remove redundant list relayout, and resync owned auctions after cancels.
- Keep the Owned cursor stable across delayed updates and optimistic cancellations.
- Add bulk cancel in the Owned tab: visual selection (`v`/`V`) + `x`/`Delete`, plus `Nx` count prefix, with fee confirmation, skipped-row handling, progress, summary, and final resync.
- Make bulk cancel prompt-driven per listing with waiting/ready gating, stale-token checks, key-repeat suppression, and prompt cooldown so fast confirmations cannot misfire or send multiple protected cancel calls.
- Fix item search result time-left formatting to prefer exact remaining seconds and map 1-based `AUCTION_TIME_LEFT*` strings correctly.

## 0.9.4

- Start scrolling lists and boards earlier so more upcoming rows stay visible below the cursor. The default scrolloff is now 10 rows (capped at half the visible rows), and existing databases still on the old default of 3 migrate to 10. Boards use the same half-page margin logic.

## 0.9.3

- Move the relative line-number gutter further left within the existing number column, still leaving item icons and all data columns in place.

## 0.9.2

- Move the relative line-number gutter slightly left so it uses the empty left margin while keeping item icons, names, and every data column at their previous positions.

## 0.9.1

- Simplify wants to item + unit-price ceiling: remove quantity from `:want`, target storage, target status, the board row, and target editing. `:want "Copper Ore" <= 45s` flags a price; pressing `Enter` on the board prompts for buy quantity at purchase time, prefilled with availability at or below the ceiling. The existing `d` / `:unwant` removal path is unchanged.
- Split target price observation from kit quantity costing so kit components keep quantities without requiring them on wants.
- Add Vim-style relative line numbers to list and board gutters: the cursor row shows its absolute line number and other rows show their distance from the cursor. Counts (`5j`, `3k`) now map directly to the gutter.

## 0.9.0

- Add capped commodity order commands: `:buy <qty> <item> <= <price>` resolves the exact item, plans the cheapest lots, and rechecks the native quote against the ceiling before confirmation. Over-cap quotes are cancelled automatically.
- Add ruled post staging: `:post <qty> <item> [under <amount>|match|at <price>] [12h|24h|48h]` opens the normal sell form prefilled with quantity, duration, and pricing. Commands never submit the form.
- Add remembered relative posting rules and `.` repeat for buys and posts, with counts overriding quantity. Rules store duration and relative pricing only, never quantity or absolute prices; manage them with `:rules` and `:set postrules=on|off`.
- Add the target board: `:want`, `:wants`, and `:unwant`. Targets store a realm-scoped quantity and ceiling, show best observed price, available quantity, and observation age, refresh sequentially via `r`/`R` without sitting ahead of player queries, and run capped buys from `Enter`. Observation checks do not add price-history samples.
- Add kits: named account-wide lists with components, ceilings, optional budget, and bag subtraction. `:kit run` preflights every shortfall, then walks a guided checkout that still asks for normal confirmation on every purchase and pauses on cancellation, cap/budget breach, or auction house changes.
- Add the relative value lens in Buy: confident rows show a compact signed comparison against the median 30-day typical lowest price, with sample-count details, `:sort value`, and `:set lens=on|off`. No extra auction queries are made.
- Add database schema version 3, a small command-completion hook, and unit/smoke coverage for parsing, rules, targets, kit planning, value comparison, order/quote guard flows, target refreshes, guided kit runs, posting rules, and dot repeat.

## 0.8.17

- Fix the price history window layout: sample rows anchor inside the panel, headers align with row columns, chart labels stay within the window, and visible rows adapt to text size and short windows.
- Make zero-result searches from any non-Buy tab switch to Buy and search the auction house for the same text.
- Show commodity unit prices and Buy search-result prices in the Buyout column across Buy, Owned, and Bids, leaving the Bid column for item bids; rename the Buy price heading from `UNIT / BID` to `BID`.
- Add an account-wide interactive tutorial that auto-plays every lesson in order on first use in safe demo mode. The first lesson covers navigation, search, buying, visual mode and batch buying, selling, owned auctions, bids, help and commands; the following lessons cover choosing and applying a theme through the `:theme` picker, favorites and price history, and settings and diagnostics. A larger Skip button advances past the current step, and a scrollable Contents button opens the table of contents for every lesson. Progress is stored per account in `ActionHouseDB`, resumes at the current step, and can be managed with `:tutorial [start [lesson]|stop|reset|status]` or the "Take the tour" button in help.

## 0.8.16

- Add adjustable UI text size (`+` / `-` or `:set text=80-130`, default 100%, saved across sessions) with layouts that resize alongside the text.
- Open the live auction house to the Buy tab's favorites view by default; report when favorites are empty or unavailable.
- Make a zero-result Sell search switch to Buy and search the auction house for the same text.
- Offer to cancel your own commodity lots included in a visual bulk buy, then continue buying the remaining selected quantity from other sellers.
- Remove obsolete search throttling, sell confirmation, feature-flag, and fallback throttle code, plus unused helpers and write-only saved state.

## 0.8.14

- Add optional in-game update notices between ActionHouse players: clients quietly share their version over guild, party, or raid addon messages, and older clients print a one-time local CurseForge update reminder when they encounter a newer version. Disable with `:update off` or `:set update=off`; `:update` shows status.

## 0.8.13

- Remove the redundant `LIVE` badge from the title bar; status badges remain for demo mode, key tests, and scanning.
- Add `:mem [mark|gc]` memory diagnostics and reduce runtime memory churn: ignore unsolicited Auctionator scan results in the browse list, append loaded pages instead of rebuilding all rows, drop duplicate raw browse storage, clear and cap session caches, and stop allocating scan snapshots while idle.

## 0.8.12

- Add a blocking scan overlay with live progress, elapsed time, and an indeterminate indicator when Auctionator has not reported progress yet. Auction actions are blocked while the lock is active; `Esc` unlocks controls without stopping the scan, and the title badge keeps showing background scan progress.
- Add price history tracking: live item detail views and completed Auctionator scans record per-item samples in `ActionHouseDB.priceHistory`; the item detail line shows a trend summary and `:history [itemID|name|clear]` opens a chart/statistics panel.
- Add six WoW-inspired built-in themes: `stormwind`, `orgrimmar`, `moonglade`, `icecrown`, `fel`, and `molten-core`.
- Add joke themes `flash-bang` and `sap`, with one-shot visual gags on deliberate selection, plus `:set gags=on|off` to disable them.
- Add Ryan Gosling-inspired themes `literally-me` (`gosling`, `drive`), `kenergy` (`ken`, `barbie`), and `blade-runner-2049` (`blade-runner`, `2049`, `br2049`).
- Accept display names, spaces, and aliases in theme commands, such as `:theme flash bang`, `:theme molten core`, and `:theme literally me`.
- Add eight more WoW-inspired themes: `duskwood`, `ironforge`, `thunder-bluff`, `zandalar`, `elwynn`, `dalaran`, `blackrock-spire`, and `ungoro`.
- Add joke themes `murloc` (with a one-shot bubble ripple gag) and `hearthstone-inn`, plus editor palettes `kanagawa`, `everforest`, and `solarized-light`.

## 0.8.11

- Fix Bids tab querying by passing the required `auctionIDs` table to `C_AuctionHouse.QueryBids`, eliminating the persistent `Bids query failed: bad argument #2` error.

## 0.8.10

- Render cursor and visual row highlights as a single composited background color instead of stacked translucent textures, fixing the cursor appearing to skip alternating rows and keeping cursor contrast consistent across stripes.

## 0.8.9

- Allow `Enter` in Sell visual mode to open the batch posting form for selected stacks, matching `p`.

## 0.8.8

- Fix Rosé Pine uncommon/rare quality colors so green items appear green and rare items appear blue.
- Soften the commodity name box with lower fill and border opacity and slightly tighter padding.

## 0.8.7

- Draw the commodity marker as a small box around the item name (using the theme accent color) instead of a separate `C` badge.
- Replace the favorite star glyph with an ASCII `* ` marker so it renders reliably in WoW fonts.

## 0.8.6

- Fix theme quality color indexing so item-quality colors map correctly to quality levels 0–7; common items no longer inherit the poor-quality gray in themes with quality overrides.

## 0.8.5

- Restore item-quality color for commodity item names and add a commodity marker.

## 0.8.4

- Make visual mode clearly visible across all built-in themes with stronger tinted fills, distinct visual-bar accents, and improved contrast between visual selection and cursor highlighting.

## 0.8.3

- Highlight commodity item names with the theme accent color instead of the muted common-quality gray, while preserving selected-row contrast.

## 0.8.2

- Enforce exact-name quoted searches client-side using resolved item names, excluding partial matches such as “Copper Claymore” when searching `"Copper Ore"`.

## 0.8.1

- Allow lowercase `b` in visual Buy mode to trigger multi-lot commodity buying, matching `B` and `Enter`.

## 0.8.0

- Add built-in themes: `dracula`, `gruvbox-dark`, `tokyo-night`, `rose-pine`.
- Add custom themes saved in `ActionHouseDB.customThemes` with commands (`:theme create`, `:theme set`, `:theme delete`, `:theme slots`) and picker workflows (`c` copy highlighted theme, `e` edit slots, `Delete` remove custom theme).
- Make the theme picker scrollable for larger theme lists.
- Add command-line history previews for `:`: matching recent commands appear as grey suffix text, `Tab` accepts/completes, and `Shift-Tab` restores the previous prefix.

## 0.7.3

- Improve muted text contrast across themes, especially over selected/visual row backgrounds.
- Add theme-aware `selectedText` colors and use them for dim columns on highlighted rows; brighten low-contrast `dim` colors in Catppuccin Frappé/Macchiato/Latte and other themes.

## 0.7.2

- Theme picker now switches themes live as you move the highlight or hover over a theme; Enter or Esc closes the picker.

## 0.7.1

- Rename the `capuchin` theme to `espresso` and migrate saved `capuchin` settings to `espresso`.
- Add all four Catppuccin themes: `catppuccin-mocha`, `catppuccin-macchiato`, `catppuccin-frappe`, and `catppuccin-latte`.
- `:theme` with no argument opens an interactive theme picker with color swatches and keyboard/mouse selection; `:theme <name>` still switches directly.

## 0.7.0

- Fix exact quoted Browse searches returning no results by including Blizzard's default quality filters alongside `ExactMatch`.
- Separate cursor and visual selection rendering: cursor rows use an accent fill, left bar, and outline; visual ranges use a distinct tinted fill.
- Add a central theme system with five themes: `midnight`, `parchment`, `highcontrast`, `nord`, and `capuchin`.
- Add `:theme [name]` and `:set theme=<name>` with live theme switching across all UI panels.

## 0.6.2

- Add quoted exact searches: `"Item Name"` adds the native `AuctionHouseFilter.ExactMatch` filter, while quoted item IDs, `item:<id>`, and item links open that exact item's detail lots directly through its item key.
- Preserve quoted exact search input in the search prompt and reject empty or unclosed quoted queries.

## 0.6.1

- Add auction favorites: press `f` in Buy or Upgrades to toggle a favorite, starred rows in lists, and `:favorites` / `:fav` to search favorites using the native favorites API.
- Add visual multi-lot commodity buying: select commodity price rows with `v`/`V`, then press `B` or `Enter` to buy the combined quantity; the quote confirmation shows multi-lot context and actual total.

## 0.6.0

- Add a shared native auction-house throttle tracker based on `IsThrottledMessageSystemReady` and the `AUCTION_HOUSE_THROTTLED_*` events.
- Allow searches, detail queries, owned/bids queries, auto-price lookups, bids, cancels, and posts to enter the client's native throttle queue instead of being rejected by addon-side busy checks or cross-module locks.
- Start response timeouts only after the native `MESSAGE_SENT` event rather than while a request is queued.
- Replace fixed bid/cancel/post refresh timers with sent/response lifecycle handling and keep the `STUCK` diagnostic only for the real Forever stuck-throttle bug.
- Update the batch sell progress panel with native lifecycle states (waiting/queued/sending/confirming/multisell/posted/failed/cancelled), an overall progress bar, and multi-sell counts from Blizzard events.

## 0.5.9

- Fix batch posting on WoW Forever: send one client post request with the selected total quantity instead of calling restricted post APIs from event callbacks, which triggered `Interface action failed because of an AddOn` and post timeouts.
- Drive sell-form stack progress from Blizzard multi-sell events and cancel remaining client stacks with `CancelSell`.

## 0.5.8

- Add a per-stack progress panel to the sell form while posting, with pending/posting/confirming/posted/failed statuses and an animated bar for the active stack.
- Lock sell-form input while posting so repeated Enter/edits no longer interfere with the queue.
- Press Esc during posting to cancel remaining stacks after the current in-flight stack finishes.

## 0.5.7

- `V` now behaves like `v`, starting visual selection on the current row.
- Batch selling now includes an editable Quantity field for the total items posted across selected stacks, so you can post less than the full selected amount.

## 0.5.6

- Auto-fill the commodity buy quantity prompt with the amount available at the selected price. Toggle with `:set buyqty=on|off` (default on); explicit counts and typed values still override it.
- Batch-post multiple bag stacks of the same item from Sell: select stacks with visual mode (`v`/`V`) and press `p` to open one form and post each stack with the same duration and price.

## 0.5.5

- Add `:scan [incremental|replicate|status]` to start an Auctionator auction house scan when Auctionator is installed.
- Show which watched specs each Upgrades item improves and which equipped item it replaces. Hold Shift to show Blizzard's normal item comparison for the selected or hovered upgrade.
- Preview recent searches as grey inline text in the `/` prompt; Tab accepts, Shift-Tab restores the previous prefix. `/`, `:search`, `*`/`#`, and Upgrades Enter searches share the history.
- Show item icons in Buy, Sell, Owned, Bids, and Upgrades list rows.
- Add a Cheap Upgrades tab when the Cheap Upgrades addon is installed; it reads its results without running scans.
- Keep the Sell cursor on the adjacent row after posting instead of jumping to the top.
- Close the auction house before `ReloadUI` runs, so the first `/reload` clears a stuck auction house throttle instead of needing a second reload or a logout.
- Detect Forever's stuck auction house throttle (`IsThrottledMessageSystemReady` stuck `false`) and surface `thr: STUCK` with a reload/reset instruction instead of waiting forever.
- Add `:throttle reset` and `:reload` to safely close the AH and reload the UI.
- Gate "load more" requests on the throttle and share throttle checks across Buy, Sell, Owned, and Bids.
- Defer Sell auto-price searches until `GetItemKeyInfo` is cached, and use `SendSellSearchQuery` for equipment, avoiding searches Forever can ignore and leave pending.
- Add `:throttle` diagnostics.

## 0.5.0

First public release.

- Vim-style keyboard control for the World of Warcraft: Forever auction house.
- Live Buy: server search, item drill-in, sorting, more results, bids, buyouts, and commodity quantity prompts.
- Sell: bag list, posting form, auto-price, deposit and expected total, duration and quantity, and item and commodity posting.
- Owned: auction list, status, cancel fee, and cancellation.
- Bids: active bids, raise bid, and buyout.
- Demo mode with fixture data that never touches the real auction house.
- Command line with completion and history.
- Configurable auto-open, confirmations, and scrolloff.
- Combat pauses keyboard capture.
- Item and commodity posting use the client's Blizzard post-confirmation path.
- Added README, changelog, MIT license, and CurseForge metadata.
