# ActionHouse plugins

Plugins add their own tabs to the **Settings & Plugins** panel. They never add tabs to the main Buy, Sell, Owned, and Bids strip, and they are never reached by `h`/`l`, `gt`/`gT`, or `:tab`.

The bundled Cheap Upgrades integration uses this same interface. A plugin may ship inside another addon that depends on ActionHouse.

## Requirements

- Plugins are normal WoW addons. ActionHouse does not download or discover code.
- A plugin addon should declare `## Dependencies: ActionHouse` so the API exists when its files load. If ActionHouse is optional, use `OptionalDeps` and skip registration when the API is absent.
- Plugins use the public `_G.ActionHouseAPI` table. Do not depend on ActionHouse internal tables or call them directly.
- The current public API version is `1`.

## Registering a tab

Call `RegisterPlugin` after ActionHouse has loaded:

```lua
local api = rawget(_G, "ActionHouseAPI")
if type(api) == "table" and api.APIVersion == 1 and type(api.RegisterPlugin) == "function" then
    local handle = api.RegisterPlugin({
        id = "author.my-plugin",
        name = "My Plugin",
        version = "1.0",
        apiVersion = api.APIVersion,
        description = "Short description shown to plugin authors and users.",
        -- Optional. Return false to hide the tab until the dependency is ready.
        available = function()
            return true
        end,
        create = function(context)
            return MyPluginPage(context)
        end,
    })
end
```

The id must be unique and may contain letters, digits, dots, dashes, and underscores. Registration rejects invalid descriptors, duplicate ids, and incompatible API versions. The returned handle has `handle:Unregister()` if the plugin needs to remove its tab. Registration and availability failures are isolated from ActionHouse and other plugins.

## The page and context

`create(context)` is called once when the tab is first opened. It must return a page table. Every lifecycle method is optional:

| Method | Purpose |
| --- | --- |
| `page:Show()` | Tab became active. Load data and update the page. |
| `page:Hide()` | Tab or panel closed. |
| `page:Layout()` | Window size, text size, or available space changed. |
| `page:Render()` | Repaint the page. Called after layout and during UI refreshes. |
| `page:ApplyTheme()` | ActionHouse theme changed. Re-read colors using `context.colors()`. |
| `page:Key(token, isRepeat)` | The tab is active and a key was pressed. Handle navigation and actions here. |

ActionHouse owns the page frame and reserves `Esc`, `[`, `]`, `Tab`, `Shift-Tab`, and `:`. Those keys are not sent to the page. Other keys are sent only while the plugin tab is active. Return values from `Key` are ignored.

The context is deliberately small:

- `context.frame` — the content frame to build the page inside.
- `context.scale(value)` — scales a layout size using ActionHouse's current text scale.
- `context.createFont(parent, layer, template)` — creates a font string tracked by ActionHouse text scaling.
- `context.colors()` — returns a copy of the current theme colors. Call it again in `ApplyTheme`; do not cache it forever.
- `context.setMessage(text, isError)` — puts a message in the panel footer.
- `context.close()` — closes the panel.
- `context.searchBuy(itemName)` — closes the panel and runs the normal Buy search for that item. ActionHouse checks auction-house availability and throttle rules.
- `context.toggleFavorite(item)` — requests a favorite toggle for `{ name, itemID, itemLink, level }`. Returns whether the core request succeeded.

Plugin pages must not register global key bindings or call auction functions directly. They cannot buy, bid, post, cancel, confirm, or invoke protected calls through this API. Requests such as `searchBuy` are performed by ActionHouse using its normal checks and confirmation flows.

## Keys and mouse

A page receives key tokens such as `j`, `k`, `Enter`, `Space`, `Left`, `Right`, `Up`, `Down`, and `Esc` is reserved for closing the panel. Route mouse clicks and wheel events on your own controls; ActionHouse does not interpret them for plugin content. Keep keyboard capture in mind: after a mouse action, call a core request such as `context.searchBuy` or let the user continue pressing keys while the panel stays focused.

The bundled `Plugins/CheapUpgrades.lua` is the reference implementation for a scrollable list, sorting, selection, mouse controls, and the `searchBuy` and `toggleFavorite` requests.
