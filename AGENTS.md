# AGENTS.md

ActionHouse is a Lua 5.1 addon for **WoW Forever only**. It uses the modern
`C_AuctionHouse` API and targets the Forever client described by
`ActionHouse.toc`. Do not add retail, Classic, or other flavor support unless
explicitly requested.

This file applies to the entire repository.

## Working in this repository

- Start with `git status --short`. The checkout may contain unrelated or
  concurrent work; preserve it and never revert files outside your task.
- Keep changes focused. Do not reformat whole files or perform unrelated cleanup.
- Commit each completed task once its checks pass and the addon has been
  imported. Keep each commit focused on the task with a clear message. Do not
  push, create tags, or publish releases unless explicitly asked.
- Never commit secrets or print token values. The CurseForge token exists only
  as the GitHub `release` environment secret `CF_API_TOKEN`.
- Update `CHANGELOG.md` for user-visible changes when appropriate.
- Keep documentation accurate when behavior, commands, or workflows change.

## Required checks

Run both suites before handing off behavior changes:

```bash
lua5.1 tests/run.lua
lua5.1 tests/smoke_ui.lua
```

CI also checks every Lua file with `luac5.1 -p`, builds the addon without
uploading it, and verifies the packaged zip.

After the checks pass, import the changed addon into the active WoW Forever
client so it can be tested in game:

```bash
./install.sh
```

If the active client uses a different AddOns path, set `WOW_FOREVER_ADDONS` to
its `Interface/AddOns` directory before running `./install.sh`. Use `/reload`
in the client after importing.

### Version bumps

A version bump is a local metadata commit. It does not publish a release, push,
or create a tag. Make one only when the user explicitly asks to bump the
version; do not bump automatically when a task or tests finish.

Before bumping:

1. Run `git fetch origin` and inspect `git status --short`.
2. Compare the version in `ActionHouse.toc`,
   `ActionHouse_Auctionator/ActionHouse_Auctionator.toc`,
   `ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc`,
   `ActionHouse_DealJournal/ActionHouse_DealJournal.toc`, and `Core.lua` in
   the working tree with the versions in those files on `origin/main`.
3. Bump only when the versions are equal and the local version is not already
   higher than `origin/main`.

The working tree may legitimately contain unpushed task commits ahead of
`origin/main`. Being "based on the latest release" means the working tree's
version still matches the latest released version; it does not mean `HEAD` must
equal the release commit or `origin/main`.

Examples:

- `origin/main` is `0.10.2`, local files are `0.10.2`, and local has two unpushed
  commits: bumping to `0.10.3` is allowed.
- `origin/main` is `0.10.3` and local files are `0.10.2`: sync first; do not
  bump.
- `origin/main` is `0.10.2` and local files are already `0.10.3`: already
  bumped; do not bump again.

When bumping, choose the next patch version unless the user specifies another
version. Add the relevant changelog entries under the new version, update all
version references in `ActionHouse.toc`,
`ActionHouse_Auctionator/ActionHouse_Auctionator.toc`,
`ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc`,
`ActionHouse_DealJournal/ActionHouse_DealJournal.toc`, and `Core.lua`, rerun
the required checks, import the updated addon into the active client, and
commit the bump separately.

Behavior changes need matching coverage. Put parsing, planning, state, and
non-UI logic tests in `tests/run.lua`; put UI, keymap, prompt, and workflow
tests in `tests/smoke_ui.lua`. Do not weaken existing tests to make a change
pass.

## Input and navigation changes

Read `INPUT.md` before changing `Keymap.lua`, any `:Key`/`EditingKey` handler,
`OnMouseDown`/`OnMouseWheel`, hitboxes, focus, or numeric editors.

- Use `ns.Keys.Navigation(token)` for row movement and tab/page aliases instead
  of listing `j/k/s/w/a/d/h/l` in a handler.
- Use `ns.Keys.IsLeftClick/IsRightClick/IsMiddleClick` for mouse button
  checks; WoW passes either names or numbers and tests must cover both.
- Use `ns.Keys.DeferEditorFocus` when opening a numeric/text editor. Never
  focus an editor during the initiating key event.
- Every physical click/wheel notch mutates state at most once. Fix ownership
  at the hit target/ancestor level using hover state; never add a timestamp
  debounce (`ConsumeValueWheel`, `_rightClickAt`, or similar).
- Add or update simulated-input coverage in `tests/smoke_ui.lua` using the
  input simulation helpers (`InputSim.simulateClick`, `InputSim.simulateWheel`,
  `InputSim.simulatePointer`, `InputSim.pressKey`), including the
  movement-alias contract matrix for every affected panel. Do not test by
  invoking private `__scripts` handlers directly for new behavior.
- Keep `INPUT.md`, `README.md`, `UI/Help.lua`, and `PLUGINS.md` consistent with
  intentional input behavior changes.

Formatting uses `stylua.toml`; linting uses `selene.toml`. Do not introduce
unrelated formatting churn.

## Repository layout

- `Core.lua`: addon namespace, runtime version, initialization.
- `Actions.lua`: buy/post/observe action flows, quote guards, posting rules.
- `Sell.lua`, `Manage.lua`, `Scan.lua`, `Auction.lua`: auction-house flows.
- `CancelService.lua`: shared cancellation queue state machine (pending rows,
  prompts, skipping, stopping, cleanup).
- `ProtectedActions.lua`: keyboard/protected-call dispatch and Blizzard
  `CANCEL_AUCTION` popup lifecycle/key handling.
- `State.lua`, `History.lua`, `Memory.lua`: state and persistence.
- `Targets.lua`, `Kits.lua`, `Value.lua`: target board, shopping kits, value lens.
- `Tutorial.lua`, `Demo.lua`, `Theme.lua`, `Fonts.lua`: tutorial, demo, appearance.
- `Compat.lua`, `Throttle.lua`: client/API compatibility and throttle handling.
- `Commands.lua`, `Keymap.lua`, `UI/`: command handling, keyboard input, frames.
- `Util/`: shared helpers.
- `Bindings.xml`: key-binding declarations.
- `tests/run.lua`, `tests/smoke_ui.lua`: headless Lua 5.1 test suites with WoW
  API stubs. They must not require a running game client.
- `.github/workflows/`, `.github/scripts/`: CI and release automation.
- `release.sh`: one-command local release helper (preflight, metadata commit,
  CI wait, tag, Release watch). It is development tooling and must not ship.
- `ActionHouse.toc`: shipped files and load order.
- `ActionHouse_Auctionator/`: standalone plugin addon with its own TOC,
  requiring ActionHouse and Auctionator. It supplies fallback prices, scanning,
  history, shopping-list commands, and settings through ActionHouse's public
  extension hooks and can be disabled in the AddOns list.
- `ActionHouse_CheapUpgrades/`: standalone plugin addon with its own TOC,
  requiring ActionHouse and CheapUpgrades. It ships in the same release zip as
  a separate top-level addon folder and can be disabled in the AddOns list.
- `ActionHouse_DealJournal/`: standalone plugin addon with its own TOC,
  requiring only ActionHouse. It logs selected items and notes in an
  account-wide journal through the public plugin API and ships in the same
  release zip as a separate top-level addon folder.
- `.pkgmeta`: files excluded from release packages and the `move-folders`
  mapping that places the companion addon folders beside `ActionHouse/` in the
  release zip.

Read the nearby code before changing a module. Follow its existing patterns
rather than introducing a parallel abstraction.

## Lua and addon conventions

- Use Lua 5.1 syntax only. Do not use Lua 5.2+ features or external libraries.
- Use four-space indentation and local declarations. Do not add globals; keep
  addon code under the existing namespace pattern.
- Prefer direct, local code over new abstractions. Do not add a shared module,
  wrapper, generic helper, base class, event bus, or configuration/manager layer
  for a single caller or one-off case; keep one-off helpers local and accept
  small duplication across modules. Introduce an abstraction only when multiple
  real callers share state or invariants (as `CancelService` and
  `ProtectedActions` do), and avoid pass-through wrappers and re-export layers.
  Extend the existing `ns` module and panel patterns rather than inventing a new
  generic framework.
- Route client-version differences through existing compatibility helpers rather
  than scattering version checks.
- Keep WoW API access working in the headless test environment; use the existing
  mocks and guards.
- Do not broaden `AllowLoadGameType`, `Interface`, or `X-Compatible-With` beyond
  WoW Forever without explicit instruction.
- Preserve user-safety behavior:
  - Commands stage forms or quotes; they do not bypass confirmation.
  - Purchases, posts, bids, and cancellations remain confirmation-gated.
  - Do not bypass Blizzard's auction-house throttle or protected-call rules.
  - Do not add unrequested network communication, telemetry, or data sharing.
- New ActionHouse runtime Lua files must be listed in `ActionHouse.toc` in the
  correct load order. Plugin addon files must be listed in their own TOC
  (`ActionHouse_Auctionator/ActionHouse_Auctionator.toc`,
  `ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc`, or
  `ActionHouse_DealJournal/ActionHouse_DealJournal.toc`). CI rejects
  packages where packaged Lua files and TOC entries differ.
- Development-only files must be excluded through `.pkgmeta`; `install.sh` reads
  the same ignore list so local installs match release zips. The release zip
  always contains the `ActionHouse/`, `ActionHouse_Auctionator/`,
  `ActionHouse_CheapUpgrades/`, and `ActionHouse_DealJournal/` top-level
  folders.

## WoW Forever auction data semantics

- `C_AuctionHouse.GetItemSearchResultInfo` returns **price buckets of identical
  auctions**, not one auction with a stack quantity. In an item result row,
  `quantity` is how many items/auctions are available at that price, and
  `buyoutAmount` is the buyout price of **one** item/auction, not of the whole
  row. Do not multiply or divide these in the wrong direction, and do not treat
  the row as an indivisible stack.
- `C_AuctionHouse.PlaceBid(auctionID, buyoutAmount)` buys one auction/item.
  Buying a requested quantity from a price bucket requires repeated purchases
  of that many auctions, checking the selected price and refreshing the item
  results between purchases to obtain the next `auctionID`. Never try to buy
  the whole row at once or reject a partial quantity as a "whole lot" problem.
- Normal (non-visual) non-commodity quantity purchases must remain restricted to
  the selected price bucket. Visual mode may spend across selected price rows.
- `PlaceBid`, `CancelAuction`, and the other mutating auction-house API calls
  are protected. They work from keyboard events on the key catcher (`y`), but
  ordinary addon mouse handlers (`Frame:OnMouseDown`, plain `Button:OnClick`)
  are rejected or silently dropped as addon actions, and `/run` inside a macro
  is still insecure Lua. Cancellation therefore uses Blizzard's native
  `CANCEL_AUCTION` static popup (`StaticPopup_Show`) as the confirmation UI:
  ActionHouse adds `y`/`Y` confirm and `n`/`N`/`Esc` cancel bindings while the
  popup is open, keyboard confirm uses the hardware-key path, and mouse accept
  lets Blizzard's own popup button call `C_AuctionHouse.CancelAuction`. Do not
  reintroduce a hidden proxy/auto-click layer or call `CancelAuction` from
  plain addon mouse handlers. Owned single/bulk cancels and own-lot cancels
  share `CancelService`, show one Blizzard popup per listing, and wait for
  `AUCTION_CANCELED` before showing the next. Bulk non-commodity buying uses
  one `y` confirmation per auction; never call `PlaceBid` from a timer or event
  callback to advance the queue.
- If a protected cancel call is refused or fails, abort and clear the cancel
  job and close its prompt so a later attempt does not report that a bulk
  cancel is still in progress. Also watch `ADDON_ACTION_BLOCKED` /
  `ADDON_ACTION_FORBIDDEN` and abort active cancel jobs instead of pretending
  they are still progressing.
- Commodity results use a different API/model (`GetCommoditySearchResultInfo`
  and `StartCommoditiesPurchase`); do not apply item-bucket assumptions to
  commodities.
- Tests for item bulk buying must model grouped price rows, update the bucket's
  `auctionID` after each settled purchase, assert `quantity × unit buyout` cost,
  and verify that normal mode never crosses into another price.

## Packaging and releases

- Never commit build output. `.release/`, `dist/`, `.release-notes.md`, and
  `.release-pkgmeta.yaml` are generated and ignored.
- CI runs on pull requests and `main`. It never receives repository secrets.
- Releases are cut only from annotated tags named `X.Y.Z` with no `v` prefix,
  reachable from `main`, with a matching `## X.Y.Z` section in `CHANGELOG.md`.
- The tag is the version source of truth for a published release. A local
  version bump is not a release. Use `./release.sh X.Y.Z` only when the user
  explicitly requests a release; it updates release metadata in `CHANGELOG.md`,
  `ActionHouse.toc`, `ActionHouse_Auctionator/ActionHouse_Auctionator.toc`,
  `ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc`,
  `ActionHouse_DealJournal/ActionHouse_DealJournal.toc`, and `Core.lua` as
  part of the release commit, then pushes and tags it. Never use `./release.sh` merely to perform or undo a local
  version bump, and never push, tag, or publish unless explicitly asked.
- The release workflow verifies the commit, preflights and checks the package,
  then uses one packager run so CurseForge and the GitHub Release receive the
  same zip. The changelog section is used as release notes.
- `CF_API_TOKEN` is required. A missing or rejected token must fail the release,
  never silently produce a GitHub-only release.
- `workflow_dispatch` with `skip_curseforge` is recovery-only, for when
  CurseForge already accepted the file but the GitHub upload failed. Never rerun
  a normal release after both uploads succeeded; it creates a duplicate
  CurseForge file.
- Keep workflow actions pinned to immutable revisions and keep secrets scoped to
  the publish job/environment.

See `README.md` for local install and release instructions.
