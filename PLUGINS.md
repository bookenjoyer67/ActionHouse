# ActionHouse plugins

Plugins can contribute two independent things:

- **Settings** — a plugin-owned tab inside the **Settings** panel.
- **A page** — a plugin-owned tab inside the separate **Plugins** panel, such as Cheap Upgrades.

Neither appears in the main Buy, Sell, Owned, and Bids strip or in `h`/`l`, `gt`/`gT`, and `:tab`. The separate `ActionHouse_Auctionator` and `ActionHouse_CheapUpgrades` addons ship in the ActionHouse release zip and use this same interface.

## Requirements

- Plugins are normal WoW addons. ActionHouse does not download or discover code.
- A plugin addon should declare `## Dependencies: ActionHouse` so the API exists when its files load. Plugin-specific requirements, such as `Auctionator` or `CheapUpgrades`, belong in the same `Dependencies` line so the plugin only loads when they are enabled. If ActionHouse is optional, use `OptionalDeps` and skip registration when the API is absent.
- Plugins use the public `_G.ActionHouseAPI` table. Do not depend on ActionHouse internal tables or call them directly.
- The current public API version is `1`.

## Registering

Call `RegisterPlugin` after ActionHouse has loaded. A plugin must provide `create`, `settings`, or both:

```lua
local api = rawget(_G, "ActionHouseAPI")
if type(api) == "table" and api.APIVersion == 1 and type(api.RegisterPlugin) == "function" then
    local handle = api.RegisterPlugin({
        id = "author.my-plugin",
        name = "My Plugin",
        version = "1.0",
        apiVersion = api.APIVersion,
        description = "Short description for users and plugin authors.",
        -- Optional. Return false to hide the plugin's Plugins page.
        available = function()
            return true
        end,
        -- Optional. Called after the user enables or disables the plugin.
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
end
```

The id must be unique and may contain letters, digits, dots, dashes, and underscores. Registration rejects invalid descriptors, duplicate ids, incompatible API versions, and invalid settings schemas. The returned handle has `handle:Unregister()` to remove the plugin's settings and page tabs. Registration, availability, settings, and page failures are isolated from ActionHouse and other plugins.

## Enabling and disabling

Plugins are enabled by default. Users can enable or disable a registered plugin from **Settings → Plugins**, or with `:plugins enable|disable <id|name>`. The choice persists account-wide in ActionHouse settings.

While disabled, apart from the single `onEnabledChanged(false)` notification, a plugin receives no ActionHouse callbacks: its page and settings tabs are removed, active pages are hidden, and page, key, render, layout, theme, and settings getter/setter callbacks are skipped. The management row remains so the plugin can be enabled again without reloading.

Disabling is an ActionHouse integration control, not an addon unload. A plugin's own event handlers and saved variables continue to exist. Plugins should check `ActionHouseAPI.IsPluginEnabled(id)` or use the optional `onEnabledChanged(enabled)` callback to suspend their own optional work while disabled. Callback errors are contained and reported without undoing the persisted state.

The public API provides:

- `ActionHouseAPI.APIVersion`
- `ActionHouseAPI.RegisterPlugin(descriptor)`
- `ActionHouseAPI.UnregisterPlugin(id)`
- `ActionHouseAPI.GetPlugins()` — includes each plugin's `enabled`, `hasPage`, and `hasSettings` state.
- `ActionHouseAPI.IsPluginEnabled(id)`

## Plugin settings

Each plugin with a `settings` table gets one named tab in the Settings panel. A plugin with only settings gets no Plugins page; a plugin with only `create` gets no settings tab. Two plugins may use the same local setting ids because every tab has its own provider and namespace.

`settings` must contain a non-empty `items` array. Each item supports:

- `id` — unique within the plugin; letters, digits, dots, dashes, and underscores.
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
- `context.scale(value)` — scales a layout size using ActionHouse's current text scale.
- `context.createFont(parent, layer, template)` — creates a font string tracked by ActionHouse text scaling.
- `context.colors()` — returns a copy of the current theme colors. Call it again in `ApplyTheme`; do not cache it forever.
- `context.setMessage(text, isError)` — puts a message in the Plugins footer.
- `context.close()` — closes the Plugins panel.
- `context.searchBuy(itemName)` — closes Plugins and runs the normal Buy search for that item. ActionHouse checks auction-house availability and throttle rules.
- `context.toggleFavorite(item)` — requests a favorite toggle for `{ name, itemID, itemLink, level }`. Returns whether the core request succeeded.
- `context.openPrompt(options, onSubmit)` — opens ActionHouse's text prompt and returns whether it opened. `options` accepts `prefix`, `text` (or `initialText`), `historyKey`, `completion`, `selectAll`, `suggest`, `onChange`, and `onClosed`; `onSubmit(text)` runs when the user submits. ActionHouse closes the prompt and restores keyboard focus around the submission.

Plugin pages must not register global key bindings or call auction functions directly. They cannot buy, bid, post, cancel, confirm, or invoke protected calls through this API. Requests such as `searchBuy` are performed by ActionHouse using its normal checks and confirmation flows.

## Keys and mouse

A page receives key tokens such as `j`, `k`, `Enter`, `Space`, `Left`, `Right`, `Up`, and `Down`. `Esc` closes the panel, and `h`/`l` switch panel tabs, so pages should use arrow keys for internal left/right movement. Route mouse clicks and wheel events on your own controls; ActionHouse does not interpret them for plugin content.

The separate `ActionHouse_CheapUpgrades` addon is the reference implementation for a scrollable page, sorting, selection, mouse controls, prompts, tooltips, and the `searchBuy` and `toggleFavorite` requests. The separate `ActionHouse_Auctionator` addon contributes settings and external market/scan services without a page.
