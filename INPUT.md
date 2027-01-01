# Input and navigation contract

This is the single source of truth for keyboard and mouse behavior. If a change
to a handler intentionally changes behavior, update this file and the matching
tests in `tests/smoke_ui.lua` in the same change.

## Canonical navigation keys

List panels must map these aliases through `ns.Keys.Navigation(token)` in
`Util/Keys.lua`; do not re-list the aliases in individual `Key` handlers.

| Action | Keys | Canonical token |
| --- | --- | --- |
| Move down | `j`, `s`, `Down` | `Down` |
| Move up | `k`, `w`, `Up` | `Up` |
| Next tab/page | `l`, `d`, `Tab` | `Tab` |
| Previous tab/page | `h`, `a`, `S-Tab` | `S-Tab` |

Panel-specific exceptions:

- `A` and `C` apply and clear filters. Uppercase is never a movement alias.
- `a`/`d` switch Settings/Plugins sidebar pages, matching main-tab movement.
- Inside Settings, `w`/`s` move by row and `a`/`d` switch sidebar pages.
- Plugin pages receive canonical `Up`/`Down` for `w`/`s`; `h`/`l`/`a`/`d` and
  `Tab`/`S-Tab` are owned by the panel for page switching.
- Text editors consume their own keys before navigation; typing letters or
  digits in an editor must never move rows or switch tabs.

## Gamepad

Gamepad buttons arrive through `OnGamePadButtonDown` on the focused input frame
and are translated by `Util/Gamepad.lua` into the same `Keymap:OnKey` tokens as
keyboard input. Do not add controller-specific navigation to panels.

| Button | Action |
| --- | --- |
| D-pad up/down | `Up`/`Down`; hold repeats after a delay |
| D-pad left/right, LB/RB | `S-Tab`/`Tab` |
| LT/RT | `PageUp`/`PageDown` |
| A / Cross | `Enter`; accepts normal prompts and opens/actions rows |
| B / Circle, View/Back | Back: closes the active panel/prompt or returns from item detail; never exits the window |
| Start/Menu | Exit: closes ActionHouse and cancels staged operations |
| X / Square | `v`; toggle visual mode |
| Y / Triangle | `b`; bid or visual buy |

- Controller activity switches confirmation hints to controller labels; a
  keyboard press switches them back. Keyboard and mouse remain active.
- Directional hold-repeat never runs in prompts, numeric editors, normal
  confirmations, protected prompts, or while the list is hidden. Confirmations,
  numeric edits, and visual toggles fire once per physical press.
- Repeat verifies the physically held button state each tick and stops when the
  mapped controller state explicitly reports the button released, or on a
  missed release when no controller API is available, capture or focus loss,
  keyboard/mouse input, prompt/protected popup/scan lock, hide, or controller
  disconnect. Unavailable or unreadable mapped state does not cancel a held
  repeat. Repeated Down events for the same held button are idempotent; a
  different repeatable Down switches target.
- Numeric prompts and numeric editors adjust with left/right; A commits and B
  cancels. Free-text fields still require a keyboard.
- The title bar exposes clickable Back and Exit buttons using the same actions
  as controller Back and Start/Menu. Exit is distinct from Back and closes the
  addon window even when a panel is open.
- On Blizzard's `CANCEL_AUCTION`, `BUYOUT_AUCTION`, and `BID_AUCTION` popups,
  A follows the same hardware-event confirmation path as keyboard `y`, and B
  follows the cancel path. Confirming is still one press per listing, never
  repeated, and still subject to the existing protected-action and
  blocked-action guards.
- Gamepad button capture is enabled only while the ActionHouse UI is shown.
  Hiding/closing ActionHouse disables capture on its catcher and editors,
  restores keyboard propagation, clears focus, stops repeat, and resets
  controller hints so other addons' controller bindings keep working.
- New input tests use `InputSim.simulateGamepadButton` (including the optional
  hold timings), not private scripts.

## Focus and precedence

Key precedence is fixed in `Core/Keymap.lua`:

1. Scan lock, key-test and paused modes.
2. Open prompt or a numeric/text editor (the editor owns every key).
3. Cancel confirmation prompt.
4. Zoom chords.
5. Active modal panel/page (`Confirm`, `Help`, `Tutorial`, `SellForm`,
   `ThemePicker`, `History`, `Board`, `Filters`, `Settings`, `Plugins`).
6. Protected action key capture.
7. Main list and global commands.

Focused prompt and editor EditBoxes consume keyboard propagation while active
so typed characters such as `/` go into the field and never reach client chat
or movement bindings. Focused prompt input re-asserts its focus while open;
closing or finishing an editor restores propagation and returns focus to the
key catcher on the next frame. Do not call `SetFocus()` directly from an
`OnKeyDown`/`OnMouseDown` handler; use the deferred focus helpers.

While the scan lock is active, ActionHouse keeps focus on the key catcher so
`Esc` (and gamepad B/Back) dismisses the scan lock instead of reaching
Blizzard's Escape handling; the auction house remains open.

`Esc` never closes ActionHouse. Only `q`/`Q`, the `:q` command, and the title
bar Exit control close it. In every state `Esc` backs out at most the topmost
prompt/panel/editor (for example closing only the buy quantity prompt or a
numeric editor) and then keeps ActionHouse open with focus returned to the key
catcher; when nothing is open to back out of, `Esc` is a consumed no-op.
Focused keyboard frames keep keyboard propagation disabled through the entire
Escape event and restore it on a deferred frame, so the client's default Escape
handling cannot close Blizzard's auction house behind ActionHouse.

## Mouse rules

- Convert mouse button arguments through `ns.Keys.IsLeftClick`,
  `ns.Keys.IsRightClick`, or `ns.Keys.IsMiddleClick`. WoW may pass either a
  button name (`"RightButton"`) or a number (`2`); tests cover both forms.
- One physical click or wheel notch must mutate state at most once.
  Mouse events can reach both a child hit target (`valueHit`) and its row or
  panel. Do not patch double handling with a timestamp debounce.
- Pointer ownership is decided by the deepest visible frame under the mouse.
  A child hit target handles the event; ancestors check the hover state
  (`valueHovered`/`IsValueHovered`) and return without repeating the action.
  Wheel over a value box adjusts only that value and never also scrolls its
  row or panel. Wheel outside a value box scrolls the panel.
- Middle-click on any ActionHouse-bound frame (except the blocker) maps to
  `Backspace`/back exactly once per physical click. It does not use
  `GetMouseFocus` or `OnEnter`/`OnLeave` hover ownership, and a click-lifecycle
  latch prevents a child-then-ancestor event chain from firing twice. The
  blocker keeps its middle click as a consumed no-op, and middle click cancels
  any armed row drag.
- A numeric value box opens its editor on `Enter`, `i`/`e`, right-click, or a
  direct digit typed while its row or value box is hovered.
- List row children (`nameBox`, text regions) are click-transparent and forward
  wheel events to the list scroll handler (including `Ctrl`+wheel zoom); do not
  rely on wheel bubbling from a child frame to its parent. Because setting
  `OnEnter`/`OnLeave`/`OnMouseDown`/`OnMouseUp` scripts implicitly enables
  mouse clicks in WoW, explicitly keep click-through row overlays disabled
  after installing any hover scripts and do not bind key-focus hooks to them.
  `Esc` or middle-click closes the open prompt (including the buy quantity
  prompt) without closing the auction house and restores key-catcher focus. In
  the buy quantity prompt, pressing `Backspace` twice within 0.5 seconds also
  closes only the prompt and restores key-catcher focus; a single `Backspace`
  still edits the text, and search or command prompts keep normal Backspace
  editing.
- Plain row mouse selection is never gated by the background scan lock state;
  only prompts and modal modes block row mouse input. A new mouse press, a
  list refresh, or a row enter after the left button is released cancels any
  stale drag state so a plain click always selects immediately.
- While ActionHouse is shown live, its root frame is created at a high
  `FULLSCREEN_DIALOG` frame level before any children/panels, and its
  full-screen blocker is created one level below the root. Every row, panel,
  and prompt is relative to that root, so ActionHouse sits permanently above
  Blizzard's `AuctionHouseFrame` and its interactive descendants. Clicks outside
  the ActionHouse window hit the blocker, never Blizzard auction house widgets
  behind it; clicks inside ActionHouse hit rows/buttons. Blizzard's auction
  house frame is never hidden, its strata/levels are never modified, and
  show-time mouse suppression is only a minimal best-effort fallback that is
  never re-applied from click, focus, refresh, periodic, or event handlers.
  Blizzard `StaticPopup` action dialogs are raised above the ActionHouse frame
  and blocker so buyout/bid/cancel confirmations stay clickable.

## Numeric editors

- Opening an editor fixes the target value, renders the editor, clears the
  inline value, and sets the initial text once.
- Editor focus is deferred with `ns.Keys.DeferEditorFocus` until the initiating
  key event has finished. This prevents the opening key or digit from being
  echoed into the newly focused `EditBox` (duplicate digits). Opening key `4`
  must leave exactly one `4`.
- A token (`editorToken`) invalidates stale focus callbacks when the editor is
  reopened or closed before the deferred callback runs.
- `Enter` commits, `Esc` cancels without closing the containing panel, digits
  only, bounded length, `-`/`=`/`+` step the current value, and closing returns
  focus to the key catcher.

## Required invariants

Every panel/mode should satisfy these; contract tests in `tests/smoke_ui.lua`
exercise them through simulated input, not by reading private script tables.

- Main list, Filters, Settings, Plugins/PluginManager, History, Board,
  ThemePicker, SellForm, and plugin pages respond consistently to the
  canonical navigation aliases in the table above.
- Settings sidebar pages switch on `h`/`l`/`a`/`d`/`Tab`/`S-Tab` without
  changing the main Buy/Sell/Owned/Bids tab.
- Filters closes on apply/clear/escape as documented and switches main tabs
  with `h`/`l`/`a`/`d`/`Tab`/`S-Tab` (not uppercase `A`/`C`).
- Right-clicking a value box or row with either button representation toggles
  or opens the editor exactly once per click.
- A wheel notch over a Settings/Filters value box changes/opens only that
  value and leaves panel scroll unchanged; a wheel notch over the panel
  scrolls unless the pointer is over a value box.
- A single click on a row selects it; dragging across rows enters visual mode;
  middle click still maps to Backspace/back.
- Gamepad D-pad and shoulder aliases reach the same panels through the shared
  canonical tokens; held directions stop on release, hide, focus loss, and
  disconnects.
- No movement aliases are handled only in one panel when another list panel
  shares the same action.
- Plugin-contributed main tabs use the same main-list navigation, filter, sort,
  mouse, and wheel behavior; pressing Enter/Space or right-click on their rows
  hands the selected item to the normal Buy flow.
- In visual mode on a plugin-contributed main tab, `b`/`B`/`Enter`/`Space` or
  right-click queues purchases for the selected rows. Each live purchase is
  verified against the row's displayed price and remains confirmation-gated by
  the normal hardware-key prompt.
- In visual mode on Buy item rows, `b`/`B`/`Enter`/`Space` or right-click buys
  every available item in the selected rows without opening the quantity
  prompt, then asks `y` for each individual auction. Normal item buys still
  open the quantity prompt at `1`.
- Deal Finder filter panels mirror the Buy Filters panel: staged changes with
  `A` apply / `C` clear / `Esc` cancel, shared numeric money editors with
  deferred focus, and the same mouse/wheel value ownership rules.

## Testing requirements

`tests/smoke_ui.lua` includes simulated input helpers (`InputSim.simulateClick`,
`InputSim.simulateWheel`, `InputSim.simulatePointer`, `InputSim.pressKey`). Use
them for new input tests so child-to-parent propagation, both mouse button
forms, hover enter/leave, focus and deferred timers are exercised the way the
client delivers them.
Also assert layout invariants where relevant: visible value hit targets must be
inside their row, cover the rendered value, and not overlap minus/plus
controls.

Do not add:

- a new raw `button == 2` / `button == 1` / `button == "RightButton"` check in
  ActionHouse runtime code; use `ns.Keys.Is*Click`;
- a new per-panel copy of the `j/k/s/w/a/d/h/l` alias list; use
  `ns.Keys.Navigation`;
- a timestamp/window debounce such as `ConsumeValueWheel` or `_rightClickAt`
  to hide duplicate propagation; fix event ownership instead;
- a direct `editorBox:SetFocus()` while handling the opening key; use
  `ns.Keys.DeferEditorFocus`.
