# ActionHouse plugins

Plugins can contribute independent capabilities:

- **Settings** — a plugin-owned tab inside the **Settings** panel.
- **A page** — a plugin-owned tab inside the separate **Plugins** panel, such as Cheap Upgrades.
- **Main tabs** — optional plugin-owned list tabs in the main tab strip, such as Flip and Vendor from Deal Finder.
- **Commands** — `:name` commands with aliases and completion.
- **Events** — subscriptions to documented ActionHouse lifecycle events.
- **Market data / scan providers** — integration services such as Auctionator's fallback prices and scanner.
- **Status lines** — diagnostics shown by `:probe`.

Plugin pages never appear in the main Buy, Sell, Owned, and Bids strip or in `h`/`l`, `gt`/`gT`, and `:tab`. A plugin can explicitly contribute main-window tabs through `AddMainTab`; those tabs join the normal tab cycle and `:tab` completion and are removed when the plugin is disabled or unregistered. The separate `ActionHouse_Auctionator`, `ActionHouse_CheapUpgrades`, and `ActionHouse_DealFinder` addons ship in the ActionHouse release zip and use this same interface.

## Requirements

- Plugins are normal WoW addons. ActionHouse does not download or discover code.
- A plugin addon should declare `## Dependencies: ActionHouse` so the API exists when its files load. Plugin-specific requirements, such as `Auctionator` or `CheapUpgrades`, belong in the same `Dependencies` line so the plugin only loads when they are enabled. If ActionHouse is optional, use `OptionalDeps` and skip registration when the API is absent.
- Plugins use the public `_G.ActionHouseAPI` table. Do not depend on ActionHouse internal tables or call them directly.
- The current public API version is `2`. API version `1` descriptors remain accepted; new plugins should pass `apiVersion = api.APIVersion`.

## Registering

Call `RegisterPlugin` after ActionHouse has loaded. A version 2 plugin may register with no page or settings and add capabilities through the returned handle:

```lua
local api = rawget(_G, "ActionHouseAPI")
if type(api) == "table" and type(api.APIVersion) == "number" and api.APIVersion >= 1 and type(api.RegisterPlugin) == "function" then
    local handle = api.RegisterPlugin({
        id = "author.my-plugin",
        name = "My Plugin",
        version = "1.0",
        apiVersion = api.APIVersion,
        description = "Short description for players and plugin authors.",
        -- Optional. Return false to hide the plugin's page/settings/availability.
        available = function()
            return true
        end,
        -- Optional. Called after a player enables or disables the plugin.
        onEnabledChanged = function(enabled)
            MyPlugin:SetActionHouseIntegrationEnabled(enabled)
        end,
        settings = {
            title = "My Plugin", -- Optional; defaults to the plugin name.
            items = {
                {
                    id = "enabled",
                    label = "Enable feature",
                    description = "Use my plugin's extra feature.",
                    kind = "switch",
                    get = function()
                        return MyPluginDB.enabled
                    end,
                    set = function(value)
                        MyPluginDB.enabled = value
                    end,
                },
            },
        },
        create = function(context)
            return MyPluginPage(context)
        end,
    })

    handle:AddCommand({
        name = "myfeature",
        aliases = { "mf" },
        usage = "myfeature [status]",
        desc = "Run my plugin's feature.",
        complete = function(rest)
            return { "status" }
        end,
        run = function(rest)
            -- Plugin behavior. Never call protected auction APIs directly.
        end,
    })

    handle:On("auction_house_show", function(payload)
        -- React to the auction house opening.
    end)

    handle:AddStatusLines(function()
        return "feature ready"
    end)
end
```

API version 1 descriptors still require `create`, `settings`, or both. Version 2 descriptors may be capability-only or rely entirely on handle methods.

The id must be unique and may contain letters, digits, dots, dashes, and underscores. Registration rejects invalid descriptors, duplicate ids, incompatible API versions, duplicate command names, and invalid settings schemas. Registration, availability, command, event, provider, status, settings, and page failures are isolated from ActionHouse and other plugins. The returned handle has `handle:Unregister()` to remove everything the plugin registered.

## Plugin handles

- `handle:Unregister()` — remove the plugin, its commands, events, status callbacks, provider registration, settings, and page.
- `handle:AddCommand(descriptor)` — register a `:command`; returns `true` or `false, message`.
- `handle:AddMainTab(descriptor)` — add a plugin-owned main-window list tab; returns `true` or `false, message`.
- `handle:On(eventName, callback)` — subscribe to an event; returns an unsubscribe function.
- `handle:Off(eventName, callback)` — remove one subscription, or all subscriptions for the event when `callback` is omitted.
- `handle:ProvideMarketData(provider)` — register the plugin as the active market/fallback-price provider.
- `handle:ProvideScanner(provider)` — register the plugin as the active scan provider.
- `handle:AddStatusLines(callback)` — contribute one or more `:probe` diagnostic lines.

`handle.id` and `handle.apiVersion` are available for diagnostics.

## Enabling and disabling

Plugins are enabled by default. Players can enable or disable a registered plugin from **Settings → Plugins**, or with `:plugins enable|disable <id|name>`. The choice persists account-wide in ActionHouse settings.

While disabled, apart from the single `onEnabledChanged(false)` notification, a plugin receives no ActionHouse callbacks: its page, main tabs, and settings tabs are removed, active pages/tabs are hidden or fall back to Buy, commands are removed from completion and report that the plugin is disabled if run, events are skipped, providers are inactive, status lines are omitted, and page, tab, key, render, layout, theme, and settings callbacks are skipped. The management row remains so the plugin can be enabled again without reloading.

Disabling is an ActionHouse integration control, not an addon unload. A plugin's own event handlers and saved variables continue to exist. Plugins should check `ActionHouseAPI.IsPluginEnabled(id)` or use the optional `onEnabledChanged(enabled)` callback to suspend their own optional work while disabled. Callback errors are contained and recorded without undoing the persisted state.

## Public API

- `ActionHouseAPI.APIVersion` — current API version (`2`).
- `ActionHouseAPI.RegisterPlugin(descriptor)` — registers a plugin and returns a scoped handle.
- `ActionHouseAPI.UnregisterPlugin(id)` — unregisters a plugin.
- `ActionHouseAPI.GetPlugins()` — plugin metadata: `id`, `name`, `version`, `description`, `apiVersion`, `enabled`, `available`, `hasPage`, `hasSettings`, `mainTabs`, `commands`, `capabilities`, `lastError`.
- `ActionHouseAPI.GetPlugin(id)` — metadata for one plugin, or `nil`.
- `ActionHouseAPI.IsPluginEnabled(id)` — whether a plugin is enabled.
- `ActionHouseAPI.IsPluginAvailable(id)` — whether a plugin is registered and available.
- `ActionHouseAPI.OpenMainTab(id)` — open an enabled plugin's main tab; returns `true` or `false, message`.
- `ActionHouseAPI.GetStatusLines()` — enabled plugin status lines.

## Commands

Registered commands integrate with ActionHouse's command parser, completion, `:help`, and scan-lock rules:

- `name` and `aliases` use lowercase letters, digits, dots, dashes, or underscores and must not collide with core ActionHouse commands or another plugin command.
- `usage` defaults to the command name; `desc` is shown in documentation/help.
- `complete(rest)` receives the text after the command name and returns candidate suffixes; ActionHouse filters them by prefix.
- `run(rest)` runs the command. Errors are contained and attributed to the plugin in the footer.
- `allowDuringScan = true` permits the command while an auction scan holds the action lock. Default is blocked during scan lock.

Commands belonging to disabled plugins are omitted from completion and report `Plugin <name> is disabled.` when run.

## Events

Event callbacks receive a shallow copy of the payload table (or scalar value). Subscriptions are automatically removed on unregister, and callbacks are skipped while the plugin is disabled. The core emits:

- `plugin_enabled_changed` — `{ pluginId, enabled }`
- `plugin_unregistered` — `{ pluginId }`
- `external_data_changed` — emitted after an external data refresh, with `{ revision }`
- `auction_house_show` — `{ open = true }`
- `auction_house_closed` — `{ open = false }`
- `tab_changed` — `{ tab, previous }`
- `theme_changed` — `{ name, preview }`

Treat payloads as read-only. Errors in event callbacks are contained and stored as the plugin's `lastError`.

## Status lines

`AddStatusLines(callback)` callbacks return a string or an array of strings. They are included in `:probe` under `Plugin status` while the plugin is enabled. Callback errors are caught and shown as a failed line.

## Market data and scan providers

For plugins that integrate another auction-data addon:

- `ProvideMarketData(provider)` registers the single active market-data provider. Provider methods include `Available()`, `ShouldUsePrices()`, `Price(itemID, opts)`, `PriceKey(itemID, link, key)`, `FormatAge(age)`, `Label(info)`, `History(itemID, opts)`, `AllHistoryKeys(skipSort)`, `Init()`, `ResetCache()`, `StatusLines()`, and shopping-list helpers such as `ListNames()`, `GetListItems(name)`, `CreateList(name, items)`, `ParseListEntry(text)`, `FormatListEntry(name, quantity, maxPrice)`, and `MultiSearch(terms, exact)`.
- `ProvideScanner(provider)` registers the single active scanner. Provider methods include `Available()`, `Start(mode, opts)`, `Poll()`, `IsRunning()`, `IsScanning()`, `GetSnapshot()`, `GetRevision()`, `GetDiagnostics()`, `Status()`, `ScheduleAutoStart()`, `ScheduleAutoScan(reason, delay)`, `NotifyAuctionAction()`, `CheckPeriodic()`, `OnAuctionHouseShow()`, `OnAuctionHouseClosed()`, and `OnDisabled()`.

A second plugin cannot replace an already registered provider; registration returns `false, message`. Unregistering the plugin clears its provider.

## Plugin settings

Each plugin with a `settings` table gets one named tab in the Settings panel. A plugin with only settings gets no Plugins page; a plugin with only `create` gets no settings tab. Two plugins may use the same local setting ids because every tab has its own provider and namespace.

`settings` must contain a non-empty `items` array. Each item supports:

- `id` — unique within the plugin; letters, digits, dots, dashes, and underscores.
- `aliases` — optional additional `:set` keys for the same setting.
- `label` — row label.
- `description` — optional explanation shown for the selected row.
- `group` — optional section heading; defaults to the plugin’s settings title.
- `kind` — `switch`, `choice`, or `number`.
- `get` — returns the current value.
- `set(value)` — applies the value. Return nothing or `true` for success, or `false, message` to reject it.
- `unavailable` — optional function returning true to mark the row unavailable.

Choices add `choices = { { value = "a", label = "A" }, ... }`. Integer number settings add `min`, `max`, optional integer `step` (default `1`), and optional `suffix`.

ActionHouse provides the Settings UI, input validation, exact numeric entry, keyboard and mouse controls, and descriptions. Plugins own storage and side effects: ActionHouse never writes plugin values into `ActionHouseDB`. Changes apply immediately, and ActionHouse refreshes the displayed value from `get` after a successful `set`.

Getter errors are contained and shown as an error row. Setter errors and `false, message` rejections are contained and shown in the footer without closing Settings or affecting ActionHouse settings.

## The plugin page and context

`create(context)` is called once when the Plugins page is first opened. It must return a page table. Every lifecycle method is optional:

| Method | Purpose |
| --- | --- |
| `page:Show()` | Page became active. Load data and update the page. |
| `page:Hide()` | Page or Plugins panel closed. |
| `page:Layout()` | Window size, text size, or available space changed. |
| `page:Render()` | Repaint the page. Called after layout and during UI refreshes. |
| `page:ApplyTheme()` | ActionHouse theme changed. Re-read colors using `context.colors()`. |
| `page:UpdateShiftComparison(shift)` | Shift comparison state changed while the page is active. |
| `page:Key(token, isRepeat)` | The page is active and a key was pressed. Handle navigation and actions here. |

ActionHouse owns the page frame and reserves `Esc`, `h`, `l`, `a`, `d`, `w`, `s`, `[`, `]`, `Tab`, `Shift-Tab`, and `:`. Those keys are not sent to the page as-is; `w`/`s` are translated to canonical `Up`/`Down` for list movement, while `h`/`l`/`a`/`d`/`Tab`/`Shift-Tab` switch panel pages. Other keys are sent only while the plugin page is active. Return values from `Key` are ignored.

The context is deliberately small:

- `context.frame` — the content frame to build the page inside.
- `context.apiVersion` / `context.pluginId` — API version and plugin id.
- `context.scale(value)` — scales a layout size using ActionHouse's current text scale.
- `context.createFont(parent, layer, template)` — creates a font string tracked by ActionHouse text scaling.
- `context.colors()` — returns a copy of the current theme colors. Call it again in `ApplyTheme`; do not cache it forever.
- `context.setMessage(text, isError)` — puts a message in the Plugins footer.
- `context.close()` — closes the Plugins panel.
- `context.searchBuy(itemName)` — closes Plugins and runs the normal Buy search for that item. ActionHouse checks auction-house availability and throttle rules.
- `context.toggleFavorite(item)` — requests a favorite toggle for `{ name, itemID, itemLink, level }`. Returns whether the core request succeeded.
- `context.openPrompt(options, onSubmit)` — opens ActionHouse's text prompt and returns whether it opened. `options` accepts `prefix`, `text` (or `initialText`), `historyKey`, `completion`, `selectAll`, `suggest`, `onChange`, and `onClosed`; `onSubmit(text)` runs when the player submits. ActionHouse closes the prompt and restores keyboard focus around the submission.
- `context.getAuctionHouseState()` — read-only snapshot `{ open, shown, demo, live, scanLocked }`.
- `context.getSelection()` — copy of the selected row's public fields, or `nil`.
- `context.getTab()` / `context.getMode()` — current main tab and UI mode.
- `context.getItemInfo(itemIDOrLink)` — `{ name, link, quality, itemLevel, minLevel, class, subclass, stackCount, equipLoc, icon }` or `nil`.
- `context.formatMoney(copper)` — compact money text using ActionHouse formatting.
- `context.itemIcon(itemID, itemLink)` — resolved item icon path or `nil`.
- `context.isPluginEnabled(pluginId)` — whether another registered plugin is enabled.

Plugin pages must not register global key bindings or call auction functions directly. They cannot buy, bid, post, cancel, confirm, or invoke protected calls through this API. Requests such as `searchBuy` are performed by ActionHouse using its normal checks and confirmation flows.

## Main-window tabs

A plugin can add standard list tabs to the main window with `handle:AddMainTab(descriptor)`:

```lua
handle:AddMainTab({
    id = "flip",              -- unique lowercase tab id; core ids are reserved
    name = "Flip",            -- tab label
    columns = {
        { key = "index", label = "#", width = 0.06, align = "RIGHT" },
        { key = "name", label = "ITEM", width = 0.34, align = "LEFT" },
        { key = "qty", label = "QTY", width = 0.08, align = "RIGHT" },
        { key = "buy", label = "BUY", width = 0.14, align = "RIGHT" },
        { key = "profit", label = "EST PROFIT", width = 0.38, align = "RIGHT" },
    },
    defaultSort = { field = "profit", asc = false },
    hint = "Flip: Enter opens the selected item in Buy.",
    emptyText = "No Flip candidates.",
    getRows = function(context)
        local rows = {}
        for _, row in ipairs(context.getBuyRows()) do
            -- compute plugin rows from the read-only Buy snapshot
        end
        return rows
    end,
    -- Optional schema-driven filter panel (core renders it like Buy Filters):
    filters = {
        title = "Flip Filters",
        fields = {
            { id = "categories", kind = "multi", label = "Category", options = { { value = "materials", label = "Materials" } } },
            { id = "minProfit", kind = "number", label = "Minimum profit", min = 0, max = 99999999, step = 100, money = true, zeroIsAny = true },
            { id = "trend", kind = "choice", label = "Trend", options = { { value = "any", label = "Any" }, { value = "nofalling", label = "Exclude falling" } } },
        },
        get = function() return state end,
        set = function(draft) state = draft; return true end,
        clear = function() state = defaults; return true end,
        validate = function(draft) return true end,
        summary = function(draft) return "summary" end,
    },
    -- Optional expression/keys hooks:
    getFilter = function() return "" end,
    setFilter = function(expression) end,
})
```

- Core renders rows with the normal list, including navigation aliases, local filters, sorting, mouse selection, wheel scrolling, and details. Supported column keys include `index`, `name`, `qty`, `buy`, `vendor`, `typical`, `pct`, `net`, `profit`, `source`, `status`, `time`, and `value`; row fields with those names are rendered by core.
- `defaultSort.field` can name any row field, including custom numeric fields such as `profit`.
- `context.getBuyRows()` returns copies of the current Buy rows with item identity, unit price, quantity, vendor price, and a `value` summary (`typical`, `pct`, `count`, `span`, `auctionatorCount`) when confident history exists. Plugins cannot mutate live rows.
- `context.getDealUniverse()` returns a cached snapshot merging all live Buy rows, all scanned Auctionator keys, and ActionHouse history without an arbitrary item cutoff. Each entry includes item identity, vendor price, item metadata (`itemType`, `itemSubType`, `classID`, `subclassID`, `equipLoc`, `level`, `quality`), `quote` (`price`, `qty`, `source` = `buy`/`auctionator`/`history`, `age` in seconds), and `history.recent`/`history.thirty` summaries (`current`, `median`, `count`, `trend`, `slopePct`, last quote time/qty). Snapshots are cached by data revisions and returned as copies; plugins cannot mutate live data.
- `context.getDealUniverseView()` returns the shared read-only deal universe view without copying it. Use it for large snapshot reads such as Deal Finder row builders; plugins must treat it as read-only and must not retain or mutate it across revision changes. `context.getDealUniverse()` remains the copy-returning API for plugins that need isolated tables.
- `context.getDataRevisions()` returns the read-only revision token fields `{ history, market, marketProvider, buyRows, itemMeta, nowBucket }`. Plugins that cache `getRows` candidates should include these values together with their own filter and settings state in the cache key so tab switches reuse work without returning stale data.
- `context` also provides `tabId`, `pluginId`, `apiVersion`, `formatMoney`, `notify`, `setMessage`, `openPrompt`, `refreshTab`, `getTab`, `getMode`, `getAuctionHouseState`, and `isPluginEnabled`.
- `filters` declares a schema-driven filter panel rendered by core with the same staged Apply/Clear, mouse, wheel, numeric-editor, and keyboard controls as Buy Filters. Core owns presentation; the plugin owns `get`/`set`/`clear`/`validate`/`summary` state callbacks. `getFilter`/`setFilter` integrate `:filter` expressions into the same plugin-owned state. `onKey` is still available for plugin-specific keys.
- `Enter`/`Space` and right-click on a plugin tab row open the selected item in the normal Buy flow through ActionHouse’s existing search/confirmation handling. In visual mode, `b`/`B`/`Enter`/`Space` and right-click queue purchases for the selected rows through core; core searches each item, verifies a live listing at or below the row’s displayed price, and confirmation-gates every purchase. Plugin tabs do not receive direct protected auction calls.
- Plugin main tabs are always placed to the right of the core Buy, Sell, Owned, and Bids tabs, in plugin registration order. The placement is standard for every plugin addon; descriptors do not choose a core-tab insertion point.
- Main tabs are shown only while the plugin is enabled and available. Disabling or unregistering removes them, removes them from `:tab` completion, and falls back to Buy if the active tab disappears. `ActionHouseAPI.OpenMainTab(id)` opens an enabled tab by id.
- Tab ids must be unique and cannot use core ids `buy`, `sell`, `owned`, or `bids`.

## Keys and mouse

A page receives key tokens such as `j`, `k`, `Enter`, `Space`, `Left`, `Right`, `Up`, and `Down`. Gamepad buttons are translated by core into these same tokens, so pages do not handle controller buttons separately. `Esc` closes the panel, and `h`/`l` switch panel tabs, so pages should use arrow keys for internal left/right movement. Route mouse clicks and wheel events on your own controls; ActionHouse does not interpret them for plugin content. See `INPUT.md` for the shared input and navigation contract.

The separate `ActionHouse_CheapUpgrades` addon is the reference implementation for a scrollable page, sorting, selection, mouse controls, prompts, tooltips, and the `searchBuy` and `toggleFavorite` requests. The separate `ActionHouse_DealFinder` addon is the reference implementation for plugin main tabs, read-only Buy snapshots, settings, commands, status lines, and disable/unregister cleanup. The separate `ActionHouse_Auctionator` addon contributes settings, commands/status, and market/scan providers without a page.
