local ADDON_NAME, ns = ...
local Commands = {}

ns.Commands = Commands

local function findPlugin(query)
    query = tostring(query or ""):lower()
    for _, entry in ipairs(ns.Plugins:List()) do
        if entry.id:lower() == query or entry.name:lower() == query then
            return entry
        end
    end
    return nil
end

local function setPluginEnabled(rest, enabled)
    local id = ns.Compat.Trim(rest)
    if id == "" then
        ns.UI:SetMessage("Usage: :plugins " .. (enabled and "enable" or "disable") .. " <id|name>", true)
        return
    end
    local entry = findPlugin(id)
    if not entry then
        ns.UI:SetMessage("Unknown plugin: " .. id, true)
        return
    end
    local ok, message, callbackError = ns.Plugins:SetEnabled(entry.id, enabled)
    ns.UI:SetMessage(message or "", not ok or callbackError == true)
end

local function listPlugins()
    local entries = ns.Plugins:List()
    if #entries == 0 then
        ns:Print("plugins: none registered.")
        ns.UI:SetMessage("No plugins registered.")
        return
    end
    for _, entry in ipairs(entries) do
        local enabled = ns.Plugins:IsEnabled(entry)
        local available = not enabled or ns.Plugins:IsAvailable(entry)
        ns:Print(
            string.format(
                "plugins: %s (%s) - %s, %s",
                entry.name,
                entry.id,
                enabled and "enabled" or "disabled",
                available and "available" or "unavailable"
            )
        )
    end
    ns.UI:SetMessage("Plugins status printed to chat.")
end

local COMMANDS = {
    {
        name = "help",
        aliases = { "h" },
        usage = "help",
        desc = "Show the keymap and command reference.",
        run = function()
            ns.UI:ShowHelp()
        end,
    },
    {
        name = "tutorial",
        aliases = { "tour" },
        usage = "tutorial [start [lesson]|stop|reset|status]",
        desc = "Open the account-wide interactive tutorial, or start/resume a lesson.",
        complete = function()
            local values = { "start", "stop", "reset", "status" }
            if ns.Tutorial and ns.Tutorial.Lessons then
                for _, lesson in ipairs(ns.Tutorial:Lessons()) do
                    values[#values + 1] = "start " .. lesson.id
                end
            end
            return values
        end,
        run = function(rest)
            local sub, tail = tostring(rest or ""):match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            tail = ns.Compat.Trim(tail)
            if sub == "" or sub == "open" or sub == "menu" then
                ns.Tutorial:OpenHub()
                return
            elseif sub == "start" or sub == "resume" then
                local id = tail ~= "" and tail:lower() or nil
                if sub == "resume" then
                    local position = ns.Tutorial:Position()
                    if not id and position then
                        id = position.lesson
                    end
                    local ok, err = ns.Tutorial:Start(id or "core", { resume = true })
                    if not ok then
                        ns.UI:SetMessage(err or "Could not resume the tutorial.", true)
                    end
                    return
                end
                local lesson = ns.Tutorial:GetLesson(id or "core")
                if not lesson then
                    ns.UI:SetMessage("Unknown tutorial lesson: " .. tostring(id or "core"), true)
                    return
                end
                local ok, err = ns.Tutorial:Start(lesson.id, { resume = false })
                if not ok then
                    ns.UI:SetMessage(err or "Could not start the tutorial.", true)
                end
                return
            elseif sub == "stop" then
                if ns.Tutorial:IsActive() or ns.Tutorial:IsSessionOpen() then
                    ns.Tutorial:Exit()
                else
                    ns.UI:SetMessage("No tutorial is running.")
                end
                return
            elseif sub == "reset" then
                if ns.Tutorial:IsActive() or ns.Tutorial:IsSessionOpen() then
                    ns.Tutorial:Exit()
                end
                ns.Tutorial:Reset()
                ns.UI:SetMessage("Tutorial progress reset for this account.")
                return
            elseif sub == "status" then
                for _, line in ipairs(ns.Tutorial:StatusLines()) do
                    ns:Print("tutorial: " .. line)
                end
                ns.UI:SetMessage("Tutorial status printed to chat.")
                return
            end
            ns.UI:SetMessage("Usage: tutorial [start [lesson]|stop|reset|status]", true)
        end,
    },
    {
        name = "demo",
        usage = "demo [buy|sell|owned|bids]",
        desc = "Show fixture data without touching the real auction house.",
        complete = function()
            return { "buy", "sell", "owned", "bids" }
        end,
        run = function(rest)
            local tab = rest ~= "" and rest or "buy"
            if not ns.State.TAB_LABELS[tab] then
                ns.UI:SetMessage("Unknown demo tab: " .. tab, true)
                return
            end
            ns.UI:ShowDemo(tab)
        end,
    },
    {
        name = "probe",
        usage = "probe [live]",
        desc = "Dump client and API details into chat and SavedVariables.",
        complete = function()
            return { "live" }
        end,
        run = function(rest)
            ns.Compat:Probe(rest:lower() == "live")
        end,
    },
    {
        name = "probedump",
        usage = "probedump",
        desc = "Print the last probe stored in SavedVariables.",
        run = function()
            if not ns.db or not ns.db.probe or not ns.db.probe.lines then
                ns.UI:SetMessage("No saved probe. Run :probe first.", true)
                return
            end
            ns:PrintLong(ns.db.probe.lines)
        end,
    },
    {
        name = "keytest",
        usage = "keytest",
        desc = "Show normalized key tokens. Esc exits.",
        run = function()
            ns.UI:StartKeytest()
        end,
    },
    {
        name = "status",
        usage = "status",
        desc = "Print ActionHouse load, auction, query, and UI state.",
        run = function()
            if ns.Auction then
                ns.Auction:Init()
            end
            ns:Print(string.format("ActionHouse %s | %s", ns.version, ns.Compat:GetBuildString()))
            ns:Print(
                string.format(
                    "UI shown=%s demo=%s tab=%s mode=%s autoShow=%s",
                    tostring(ns.UI:IsShown()),
                    tostring(ns.UI.state.demo),
                    tostring(ns.UI.state.tab),
                    tostring(ns.UI.state.mode),
                    tostring(ns.db.autoShow)
                )
            )
            ns:Print(
                string.format(
                    "AH open=%s focus=%s",
                    tostring(ns.Compat:IsAuctionHouseOpen()),
                    tostring(ns.UI:GetKeyFocusName())
                )
            )
            if ns.Auction then
                for _, line in ipairs(ns.Auction:GetStatusLines()) do
                    ns:Print("  " .. line)
                end
            end
            if ns.Sell then
                for _, line in ipairs(ns.Sell:GetStatusLines()) do
                    ns:Print("  sell." .. line)
                end
            end
            if ns.Manage then
                for _, line in ipairs(ns.Manage:GetStatusLines()) do
                    ns:Print("  manage." .. line)
                end
            end
            if ns.db and ns.db.probe then
                ns:Print("probe saved at " .. tostring(ns.db.probe.at))
            end
        end,
    },
    {
        name = "mem",
        usage = "mem [mark|gc]",
        desc = "Show ActionHouse memory counters. mark records a baseline; gc collects garbage first.",
        complete = function()
            return { "mark", "gc" }
        end,
        run = function(rest)
            local mode = tostring(rest or ""):lower():gsub("%s+", "")
            if mode == "mark" then
                ns.Memory:Mark()
                ns:Print("Memory baseline recorded.")
                return
            elseif mode ~= "" and mode ~= "gc" then
                ns:Print("Usage: :mem [mark|gc]")
                return
            end
            local snapshot
            if mode == "gc" then
                snapshot = ns.Memory:Collect()
            end
            for _, line in ipairs(ns.Memory:Format(snapshot)) do
                ns:Print(line)
            end
        end,
    },
    {
        name = "throttle",
        usage = "throttle [reset]",
        desc = "Show throttle status, or close the AH and reload to clear a stuck throttle.",
        complete = function()
            return { "reset" }
        end,
        run = function(rest)
            if rest:lower() == "reset" then
                if type(_G.ReloadUI) == "function" then
                    ns:Print("closing the auction house and reloading to reset the throttle...")
                    _G.ReloadUI()
                else
                    ns:Print("ReloadUI is unavailable; use /reload.")
                end
                return
            end

            local auction = ns.Auction
            if auction then
                auction:Init()
            end
            if ns.Throttle then
                ns.Throttle:Init()
                ns.Throttle:RefreshReady()
                ns:Print(string.format("AH open=%s", tostring(ns.Compat:IsAuctionHouseOpen())))
                for _, line in ipairs(ns.Throttle:GetStatusLines()) do
                    ns:Print("  throttle." .. line)
                end
                if ns.Throttle:GetState().stuck then
                    ns:Print("Run :throttle reset to close the AH and reload.")
                end
            end
        end,
    },
    {
        name = "reload",
        aliases = { "rl" },
        usage = "reload",
        desc = "Close the auction house and reload the UI.",
        run = function()
            if type(_G.ReloadUI) == "function" then
                _G.ReloadUI()
            else
                ns:Print("ReloadUI is unavailable; use /reload.")
            end
        end,
    },
    {
        name = "back",
        usage = "back",
        desc = "Return from item detail to search results.",
        run = function()
            ns.UI:Back()
        end,
    },
    {
        name = "refresh",
        usage = "refresh",
        desc = "Refresh live auction results, owned data, or demo data.",
        run = function()
            ns.UI:RefreshAll()
        end,
    },
    {
        name = "price",
        usage = "price",
        desc = "Refill the open Sell form from the lowest matching listing.",
        run = function()
            ns.Sell:RefreshPrice()
        end,
    },
    {
        name = "live",
        usage = "live",
        desc = "Show the live Buy view while the auction house is open.",
        run = function()
            if not ns.Compat:IsAuctionHouseOpen() then
                ns.UI:SetMessage("Open the auction house first.", true)
                return
            end
            ns.UI:ShowReal({ favorites = false })
        end,
    },
    {
        name = "toggle",
        usage = "toggle",
        desc = "Show or hide the ActionHouse window.",
        run = function()
            ns.UI:Toggle()
        end,
    },
    {
        name = "focus",
        usage = "focus",
        desc = "Return keyboard focus to ActionHouse.",
        run = function()
            ns.UI:FocusKeys()
            ns.UI:SetMessage("Keyboard focus requested.")
        end,
    },
    {
        name = "q",
        aliases = { "quit", "close" },
        usage = "q",
        desc = "Close ActionHouse and the auction house.",
        run = function()
            ns.UI:CloseAH()
        end,
    },
    {
        name = "blizzard",
        aliases = { "default", "b" },
        usage = "blizzard | b",
        desc = "Hide ActionHouse and return to the normal AH UI.",
        run = function()
            ns.UI:ShowBlizzard()
        end,
    },
    {
        name = "tab",
        usage = "tab <name>",
        desc = "Switch tabs.",
        complete = function()
            if ns.UI and ns.UI.GetTabs then
                return ns.UI:GetTabs()
            end
            return { "buy", "sell", "owned", "bids" }
        end,
        run = function(rest)
            local tab = rest:lower()
            if not ns.UI:TabAvailable(tab) then
                ns.UI:SetMessage("Unknown tab: " .. rest, true)
                return
            end
            ns.UI:SetTab(tab)
        end,
    },
    {
        name = "sell",
        usage = "sell",
        desc = "Switch to the Sell tab.",
        run = function()
            ns.UI:SetTab("sell")
        end,
    },
    {
        name = "owned",
        usage = "owned",
        desc = "Switch to the Owned auctions tab.",
        run = function()
            ns.UI:SetTab("owned")
        end,
    },
    {
        name = "bids",
        usage = "bids",
        desc = "Switch to the Bids tab.",
        run = function()
            ns.UI:SetTab("bids")
        end,
    },
    {
        name = "upgrades",
        aliases = { "cu" },
        usage = "upgrades",
        desc = "Open the Cheap Upgrades plugin page, when its addon is installed and enabled.",
        run = function()
            local entry = ns.Plugins:Get("actionhouse.cheap-upgrades")
            if not entry then
                ns.UI:SetMessage(
                    "Cheap Upgrades plugin addon is not installed or is disabled in the AddOns list.",
                    true
                )
                return
            end
            if not ns.Plugins:IsEnabled(entry) then
                ns.UI:SetMessage("Cheap Upgrades plugin is disabled. Enable it in Settings > Plugins.", true)
                return
            end
            if not ns.Plugins:HasPage(entry) or not ns.Plugins:IsAvailable(entry) then
                ns.UI:SetMessage("Cheap Upgrades addon is not available. Enable it in the AddOns list.", true)
                return
            end
            ns.UI:OpenPlugins(entry.id)
        end,
    },
    {
        name = "settings",
        aliases = { "prefs" },
        usage = "settings",
        desc = "Open ActionHouse and plugin settings.",
        run = function()
            ns.UI:OpenSettings()
        end,
    },
    {
        name = "plugins",
        usage = "plugins [id|name] | plugins enable|disable <id|name> | plugins list",
        desc = "Open a plugin page, enable or disable a plugin, or list plugin status.",
        complete = function()
            local result = { "list", "enable ", "disable " }
            for _, entry in ipairs(ns.Plugins:List()) do
                result[#result + 1] = entry.id
            end
            return result
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            local sub, tail = rest:match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            if sub == "enable" then
                setPluginEnabled(tail, true)
                return
            elseif sub == "disable" then
                setPluginEnabled(tail, false)
                return
            elseif sub == "list" then
                listPlugins()
                return
            end
            if rest == "" then
                for _, entry in ipairs(ns.Plugins:List()) do
                    if
                        ns.Plugins:HasPage(entry)
                        and ns.Plugins:IsEnabled(entry)
                        and ns.Plugins:IsAvailable(entry)
                    then
                        ns.UI:OpenPlugins(entry.id)
                        return
                    end
                end
                ns.UI:OpenPlugins()
                return
            end
            local entry = findPlugin(rest)
            if not entry then
                ns.UI:SetMessage("Unknown plugin: " .. rest, true)
                return
            end
            if not ns.Plugins:HasPage(entry) then
                ns.UI:SetMessage(entry.name .. " has no plugin page. Its settings are in Settings.", true)
                return
            end
            if not ns.Plugins:IsEnabled(entry) then
                ns.UI:SetMessage(entry.name .. " is disabled. Enable it in Settings > Plugins.", true)
                return
            end
            if not ns.Plugins:IsAvailable(entry) then
                ns.UI:SetMessage(entry.name .. " is unavailable.", true)
                return
            end
            ns.UI:OpenPlugins(entry.id)
        end,
    },
    {
        name = "raise",
        usage = "raise [money]",
        desc = "Raise the selected bid.",
        run = function(rest)
            local amount
            if rest ~= "" then
                local err
                amount, err = ns.Money.Parse(rest)
                if not amount then
                    ns.UI:SetMessage(err or "Invalid money.", true)
                    return
                end
            end
            if ns.UI.state.demo then
                ns.UI:PrimaryAction("bid", 1)
            else
                ns.UI:BidSelected(amount)
            end
        end,
    },
    {
        name = "search",
        usage = "search <text>",
        desc = "Set the current search text.",
        run = function(rest)
            ns.UI:SetSearch(rest)
            ns.UI:SetMessage(rest == "" and "Search cleared." or ("Search: " .. rest))
        end,
    },
    {
        name = "filter",
        usage = "filter <expression>",
        desc = "Filter rows locally: quality=epic kind=commodity qty>=20 -bound.",
        run = function(rest)
            if ns.UI:IsLive() then
                ns.UI:SetFilter(rest)
                return
            end
            ns.UI:SetFilter(rest)
            ns.UI:SetMessage(rest == "" and "Filter cleared." or ("Filter: " .. rest))
        end,
    },
    {
        name = "clear",
        usage = "clear",
        desc = "Clear search and filter.",
        run = function()
            if ns.UI:IsLive() then
                ns.UI:SetMessage("Use :search to change the live query; Backspace returns from detail.")
                return
            end
            ns.UI.state.search = ""
            ns.UI.state.filter = ""
            ns.UI.state:ApplyView(true)
            ns.UI:SetMessage("Search and filter cleared.")
            ns.UI:Refresh()
        end,
    },
    {
        name = "sort",
        usage = "sort <price|buyout|value|name|level|qty|time|status|spec|replaces> [asc|desc]",
        desc = "Sort the current list.",
        complete = function()
            return {
                "price",
                "buyout",
                "value",
                "name",
                "level",
                "qty",
                "time",
                "status",
                "pct",
                "slot",
                "rank",
                "spec",
                "replaces",
                "profit",
                "vendor",
                "buy",
                "typical",
            }
        end,
        run = function(rest)
            local field, direction = rest:match("^(%S+)%s*(%S*)$")
            field = (field or ""):lower()
            direction = (direction or ""):lower()
            if not field:match("^[%a_]+$") then
                ns.UI:SetMessage("Usage: :sort <field> [asc|desc]", true)
                return
            end
            if direction ~= "" and direction ~= "asc" and direction ~= "desc" then
                ns.UI:SetMessage("Direction must be asc or desc.", true)
                return
            end
            if ns.UI:IsLive() and field ~= "name" and field ~= "price" and field ~= "value" then
                ns.UI:SetMessage("Live Buy sorting supports name, price, or value.", true)
                return
            end
            if direction == "" and field == "value" then
                direction = "asc"
            end
            ns.UI:SetSort(field, direction ~= "desc")
            ns.UI:SetMessage("Sort: " .. field .. " " .. (direction == "desc" and "desc" or "asc"))
        end,
    },
    {
        name = "set",
        usage = "set <key>=<value>",
        desc = "Change ActionHouse or enabled plugin settings.",
        complete = function()
            local values = {
                "auto=",
                "confirm=",
                "scrolloff=",
                "buyqty=",
                "gags=",
                "update=",
                "theme=",
                "text=",
                "lens=",
                "postrules=",
                "ownedscan=",
            }
            if ns.Plugins and type(ns.Plugins.SettingCompletions) == "function" then
                for _, item in ipairs(ns.Plugins:SettingCompletions()) do
                    values[#values + 1] = item
                end
            end
            return values
        end,
        run = function(rest)
            local key, value = rest:match("^([%w_]+)%s*=%s*(.*)$")
            if not key then
                ns.UI:SetMessage("Usage: :set <key>=<value>", true)
                return
            end
            key = key:lower()
            value = value:lower():gsub("%s+$", "")
            local ok, message = ns.Settings:SetByKey(key, value)
            if
                not ok
                and type(message) == "string"
                and message:find("Unknown setting:", 1, true) == 1
                and ns.Plugins
                and type(ns.Plugins.FindSetting) == "function"
            then
                local _, provider = ns.Plugins:FindSetting(key)
                if provider then
                    ok, message = provider:SetByKey(key, value)
                end
            end
            ns.UI:SetMessage(message or "", not ok)
            if ok and ns.UI.RefreshPluginPanels then
                ns.UI:RefreshPluginPanels()
            end
        end,
    },
    {
        name = "messages",
        usage = "messages",
        desc = "Print the recent ActionHouse message log.",
        run = function()
            local log = ns.UI:GetLog()
            local start = math.max(1, #log - 20)
            if #log == 0 then
                ns.UI:SetMessage("No messages.")
                return
            end
            for index = start, #log do
                ns:Print(log[index])
            end
        end,
    },
    {
        name = "version",
        usage = "version",
        desc = "Show the addon version and target client.",
        run = function()
            ns:Notify(string.format("ActionHouse %s for WoW Forever %s", ns.version, ns.Compat:GetBuildString()))
        end,
    },
    {
        name = "update",
        usage = "update [on|off]",
        desc = "Show or change in-game notices when another ActionHouse player has a newer version.",
        complete = function()
            return { "on", "off" }
        end,
        run = function(rest)
            local mode = tostring(rest or ""):lower():gsub("%s+", "")
            if mode == "on" or mode == "off" then
                local ok, message = ns.Settings:Set("update", mode)
                ns.UI:SetMessage(ok and ("update notices = " .. mode) or message, not ok)
                return
            elseif mode ~= "" and mode ~= "status" then
                ns.UI:SetMessage("Usage: :update [on|off]", true)
                return
            end
            local status = ns.UpdateCheck and ns.UpdateCheck:Status() or ("version " .. tostring(ns.version))
            ns:Print(status)
            if ns.UI and ns.UI:IsShown() then
                ns.UI:SetMessage(status)
            end
        end,
    },
    {
        name = "buy",
        usage = "buy [qty] | buy <qty> <item> <= <unit-price>",
        desc = "Buy the selected commodity quantity, or run a capped commodity order.",
        run = function(rest)
            if rest ~= "" and rest:find("<=", 1, true) then
                local spec, err = ns.Actions:ParseBuy(rest)
                if not spec then
                    ns.UI:SetMessage(err or "Invalid buy order.", true)
                    return
                end
                ns.Actions:Start(spec, { source = "command", allowBoard = true })
                return
            end
            local quantity
            if rest ~= "" then
                local err
                quantity, err = ns.Money.ParseQuantity(rest, 999999)
                if not quantity then
                    ns.UI:SetMessage(err or "Invalid quantity.", true)
                    return
                end
            end
            if ns.UI:IsLive() then
                ns.UI:BuySelected(quantity)
            else
                ns.UI:PrimaryAction("buy", quantity or 1)
            end
        end,
    },
    {
        name = "bid",
        usage = "bid [money]",
        desc = "Bid on the selected Buy auction or raise the selected bid.",
        run = function(rest)
            local amount
            if rest ~= "" then
                local err
                amount, err = ns.Money.Parse(rest)
                if not amount then
                    ns.UI:SetMessage(err or "Invalid money.", true)
                    return
                end
            end
            if not ns.UI.state.demo and (ns.UI:IsLive() or ns.UI.state.tab == "bids") then
                ns.UI:BidSelected(amount)
            else
                ns.UI:PrimaryAction("bid", 1)
            end
        end,
    },
    {
        name = "post",
        usage = "post | post <qty> <item> [under <amount>|match|at <price>] [2h|8h|24h]",
        desc = "Open the posting form or submit it, or stage a ruled commodity post.",
        run = function(rest)
            if rest ~= "" then
                local spec, err = ns.Actions:ParsePost(rest)
                if not spec then
                    ns.UI:SetMessage(err or "Invalid post order.", true)
                    return
                end
                ns.Actions:Start(spec, { source = "command", allowBoard = true })
                return
            end
            if ns.UI.sellForm and ns.UI.sellForm:IsShown() then
                ns.UI.sellForm:Post()
                return
            end
            ns.UI:PrimaryAction("post", 1)
        end,
    },
    {
        name = "cancel",
        usage = "cancel",
        desc = "Cancel the selected owned auction.",
        run = function()
            ns.UI:PrimaryAction("cancel", 1)
        end,
    },
    {
        name = "more",
        usage = "more",
        desc = "Load more browse or item results.",
        run = function()
            ns.UI:RequestMore()
        end,
    },
    {
        name = "auctionator",
        aliases = { "ator" },
        usage = "auctionator [status|lists|import <list> [as <kit>] [markup <pct>]|export <kit> [as <name>]|history [item]|sync [tracked|all]|search <terms>|exact <terms>]",
        desc = "Open Auctionator, share shopping lists, or import Auctionator price data.",
        complete = function()
            local values = { "status", "lists", "import", "export", "history", "sync", "search", "exact" }
            if ns.Market and type(ns.Market.ListNames) == "function" then
                local ok, names = pcall(ns.Market.ListNames, ns.Market)
                if ok and type(names) == "table" then
                    for _, name in ipairs(names) do
                        values[#values + 1] = "import " .. name
                    end
                end
            end
            if ns.Kits and type(ns.Kits.List) == "function" then
                for _, kit in ipairs(ns.Kits:List()) do
                    values[#values + 1] = "export " .. kit.name
                end
            end
            return values
        end,
        run = function(rest)
            local text = ns.Compat.Trim(rest)
            local sub, tail = text:match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            tail = ns.Compat.Trim(tail)
            local Auctionator = ns.Market
            if not Auctionator or not Auctionator:Available() then
                local message = "Auctionator is not installed or not loaded."
                if not Auctionator or not Auctionator:Provider() then
                    message = "ActionHouse: Auctionator plugin addon is not enabled."
                end
                ns.UI:SetMessage(message, true)
                return
            end
            if sub == "" then
                ns.UI:ShowAuctionator()
                return
            elseif sub == "status" then
                local lines = Auctionator:StatusLines()
                ns:PrintLong(lines)
                ns.UI:SetMessage(lines[1] or "Auctionator status printed to chat.")
                return
            elseif sub == "lists" then
                local names = Auctionator:ListNames()
                if #names == 0 then
                    ns.UI:SetMessage("No Auctionator shopping lists found.")
                    return
                end
                for _, name in ipairs(names) do
                    ns:Print("Auctionator list: " .. name)
                end
                ns.UI:SetMessage(string.format("%d Auctionator shopping list%s printed to chat.", #names, #names == 1 and "" or "s"))
                return
            end
            if
                ns.UI.state
                and ns.UI.state.demo
                and (sub == "search" or sub == "exact" or sub == "history" or sub == "sync" or sub == "import" or sub == "export")
            then
                ns.UI:SetMessage("Auctionator search, history, and list sync are unavailable in demo mode.", true)
                return
            end
            if sub == "search" or sub == "exact" then
                local query = tail
                if query == "" then
                    local row = ns.UI.state and ns.UI.state:GetSelected()
                    query = row and row.name or ""
                end
                if query == "" then
                    ns.UI:SetMessage("Usage: :auctionator " .. sub .. " <terms>", true)
                    return
                end
                ns.UI:ShowAuctionatorSearch(query, sub == "exact")
                return
            elseif sub == "history" then
                local itemID
                local itemKey
                local name
                local itemLink
                if tail == "" then
                    local row = ns.UI.state and ns.UI.state:GetSelected()
                    if row and row.itemID then
                        itemID = tonumber(row.itemID)
                        itemKey = row.itemKey
                        name = row.name
                        itemLink = row.itemLink
                    end
                else
                    local numericID = tonumber(tail)
                    if numericID then
                        itemID = numericID
                        local _, record = ns.History:FindRecord(numericID)
                        if record then
                            itemKey = record.itemKey
                            name = record.name
                        end
                    else
                        local track = ns.History:FindByName(tail)
                        if track then
                            local record = ns.History:GetRecordByKey(track.key)
                            itemID = tonumber(track.itemID or (record and record.itemID))
                            itemKey = record and record.itemKey
                            name = track.name or (record and record.name)
                        elseif ns.Targets then
                            local target = ns.Targets:Find(tail)
                            if target then
                                itemID = tonumber(target.itemID)
                                name = target.name
                            end
                        end
                        if not itemID and ns.Kits then
                            for _, kit in ipairs(ns.Kits:List()) do
                                for _, component in ipairs(kit.components or {}) do
                                    if tostring(component.name or ""):lower():find(tail:lower(), 1, true) then
                                        itemID = tonumber(component.itemID)
                                        name = component.name
                                        break
                                    end
                                end
                                if itemID then
                                    break
                                end
                            end
                        end
                    end
                end
                if not itemID then
                    ns.UI:SetMessage("No tracked item matches: " .. (tail ~= "" and tail or "selected row"), true)
                    return
                end
                local added = ns.History:ImportAuctionatorHistory(itemID, itemKey, name, { itemLink = itemLink })
                if (tonumber(added) or 0) > 0 then
                    ns:Print(string.format("Imported %d Auctionator history day%s for %s.", added, added == 1 and "" or "s", tostring(name or itemID)))
                end
                local key = ns.History:KeyFor(itemID, itemKey)
                if key and ns.History:GetRecordByKey(key) then
                    ns.UI:OpenHistory({ key = key })
                else
                    ns.UI:OpenHistory(itemID)
                end
                return
            elseif sub == "sync" then
                local scope = (tail == "" and "tracked" or tail:lower())
                if scope ~= "tracked" and scope ~= "all" then
                    ns.UI:SetMessage("Usage: :auctionator sync [tracked|all]", true)
                    return
                end
                local result = ns.History:SyncAuctionator(scope)
                ns.UI:SetMessage(
                    string.format(
                        "Auctionator history sync (%s): %d checked, %d updated, %d samples.",
                        scope,
                        result.checked or 0,
                        result.updated or 0,
                        result.samples or 0
                    )
                )
                return
            elseif sub == "import" then
                local markup
                local markupText
                local lastSpace = tail:match("^(.-)%s+[Mm][Aa][Rr][Kk][Uu][Pp]%s+(%S+)$")
                if lastSpace then
                    tail = lastSpace:gsub("%s+$", "")
                    -- The marker pattern consumed the markup value; recover it.
                    local original = tostring(rest or "")
                    markupText = original:match("[Mm][Aa][Rr][Kk][Uu][Pp]%s+(%S+)%s*$")
                end
                if markupText then
                    markup = tonumber(markupText)
                    if not markup or markup < 0 or markup > 10000 then
                        ns.UI:SetMessage("Markup must be a percentage from 0 to 10000.", true)
                        return
                    end
                end
                local listPart, kitPart = tail:match("^(.-)%s+[Aa][Ss]%s+(.+)$")
                local listName = listPart or tail
                local kitName = kitPart or listName
                listName = listName:gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
                kitName = kitName:gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
                if listName == "" then
                    ns.UI:SetMessage("Usage: :auctionator import <list> [as <kit>] [markup <pct>]", true)
                    return
                end
                local items = Auctionator:GetListItems(listName)
                if type(items) ~= "table" or #items == 0 then
                    ns.UI:SetMessage("No Auctionator shopping list named " .. listName .. ".", true)
                    return
                end
                local entries = {}
                for _, rawItem in ipairs(items) do
                    local entry = Auctionator:ParseListEntry(rawItem)
                    if entry then
                        entries[#entries + 1] = entry
                    end
                end
                if #entries == 0 then
                    ns.UI:SetMessage("No importable entries in " .. listName .. ".", true)
                    return
                end
                local function start()
                    ns.Actions:StartAuctionatorImport(kitName, entries, {
                        replace = ns.Kits:Get(kitName) ~= nil,
                        markup = markup or 0,
                    })
                end
                if ns.Kits:Get(kitName) then
                    ns.UI:OpenConfirm(
                        string.format("Replace kit %s with Auctionator list %s (%d entries)?", kitName, listName, #entries),
                        start,
                        function()
                            ns.UI:SetMessage("Auctionator import cancelled.")
                        end
                    )
                else
                    start()
                end
                return
            elseif sub == "export" then
                local kitPart, namePart = tail:match("^(.-)%s+[Aa][Ss]%s+(.+)$")
                local kitName = kitPart or tail
                kitName = kitName:gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
                if kitName == "" then
                    ns.UI:SetMessage("Usage: :auctionator export <kit> [as <name>]", true)
                    return
                end
                local kit = ns.Kits:Get(kitName)
                if not kit then
                    ns.UI:SetMessage("No kit named " .. kitName .. ".", true)
                    return
                end
                local targetName = namePart or ("ActionHouse - " .. kit.name)
                targetName = targetName:gsub('^"', ""):gsub('"$', ""):gsub("^'", ""):gsub("'$", "")
                local searchStrings = {}
                for _, component in ipairs(kit.components or {}) do
                    local textValue = Auctionator:FormatListEntry(component.name, component.quantity, component.maxPrice)
                    if textValue then
                        searchStrings[#searchStrings + 1] = textValue
                    end
                end
                if #searchStrings == 0 then
                    ns.UI:SetMessage("Kit " .. kit.name .. " has no exportable components.", true)
                    return
                end
                local exists = false
                for _, name in ipairs(Auctionator:ListNames()) do
                    if name == targetName then
                        exists = true
                        break
                    end
                end
                local function write()
                    local ok, err = Auctionator:CreateList(targetName, searchStrings)
                    if not ok then
                        ns.UI:SetMessage("Auctionator export failed: " .. tostring(err), true)
                        return
                    end
                    ns.UI:SetMessage(string.format("Exported kit %s to Auctionator list %s.", kit.name, targetName))
                end
                if exists then
                    ns.UI:OpenConfirm(
                        string.format("Replace existing Auctionator list %s with kit %s?", targetName, kit.name),
                        write,
                        function()
                            ns.UI:SetMessage("Auctionator export cancelled.")
                        end
                    )
                else
                    write()
                end
                return
            end
            ns.UI:SetMessage("Usage: :auctionator [status|lists|import|export|history|sync|search|exact]", true)
        end,
    },
    {
        name = "scan",
        usage = "scan [incremental|replicate|status]",
        desc = "Start an Auctionator auction house scan when the Auctionator plugin addon is enabled.",
        complete = function()
            return { "incremental", "replicate", "status" }
        end,
        run = function(rest)
            local arg = rest:lower()
            if arg == "status" then
                ns:Notify(ns.Scan:Status())
                return
            end
            local ok, message = ns.Scan:Start(arg == "" and "auto" or arg)
            ns:Notify(message, not ok)
        end,
    },
    {
        name = "want",
        usage = "want <item> <= <unit-price>",
        desc = "Add or update a price flag on the target board.",
        run = function(rest)
            if rest == "" then
                ns.UI:OpenBoard("targets")
                return
            end
            local spec, err = ns.Actions:ParseWant(rest)
            if not spec then
                ns.UI:SetMessage(err or "Invalid target.", true)
                return
            end
            ns.Actions:Start(spec, { kind = "want", source = "want", allowBoard = true })
        end,
    },
    {
        name = "wants",
        aliases = { "targets" },
        usage = "wants",
        desc = "Open the target board.",
        run = function()
            ns.UI:OpenBoard("targets")
        end,
    },
    {
        name = "unwant",
        usage = "unwant <item|itemID>",
        desc = "Remove an item from the target board.",
        run = function(rest)
            local target = ns.Targets:Find(rest)
            if not target then
                ns.UI:SetMessage("No target matches: " .. tostring(rest), true)
                return
            end
            ns.Targets:Remove(target.key or ns.Targets:KeyFor(target.itemID))
            ns.UI:SetMessage("Removed target " .. tostring(target.name) .. ".")
        end,
    },
    {
        name = "kits",
        usage = "kits",
        desc = "Open the kit list.",
        run = function()
            ns.UI:OpenBoard("kits")
        end,
    },
    {
        name = "kit",
        usage = "kit [add <name> <qty> <item> <= <price>|run <name>|stop [name]|budget <name> <money>|bags <name> on|off|remove <name> <item>|delete <name>|<name>]",
        desc = "Manage kits or open a kit board.",
        complete = function()
            local values = { "add", "run", "stop", "budget", "bags", "remove", "delete" }
            for _, kit in ipairs(ns.Kits and ns.Kits:List() or {}) do
                values[#values + 1] = kit.name
            end
            return values
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            if rest == "" or rest:lower() == "list" then
                ns.UI:OpenBoard("kits")
                return
            end
            local sub, tail = rest:match("^(%S+)%s*(.*)$")
            local lower = (sub or ""):lower()
            if lower == "add" then
                local parsed, err = ns.Actions:ParseKitAdd(tail)
                if not parsed then
                    ns.UI:SetMessage(err or "Invalid kit component.", true)
                    return
                end
                ns.Actions:ResolveKitAdd(parsed)
            elseif lower == "run" or lower == "resume" then
                if tail == "" then
                    ns.UI:SetMessage("Usage: :kit run <name>", true)
                    return
                end
                ns.Actions:RunKit(tail)
            elseif lower == "stop" then
                ns.Actions:StopKit(tail ~= "" and tail or nil)
            elseif lower == "budget" then
                local name, amountText = tail:match("^(%S+)%s+(%S+)$")
                local amount = amountText and ns.Money.Parse(amountText) or nil
                if not name or not amount or amount < 0 then
                    ns.UI:SetMessage("Usage: :kit budget <name> <money>", true)
                    return
                end
                if not ns.Kits:SetBudget(name, amount) then
                    ns.UI:SetMessage("No kit named " .. tostring(name) .. ".", true)
                    return
                end
                ns.UI:SetMessage(
                    string.format("Kit %s budget = %s.", name, amount > 0 and ns.Money.Format(amount) or "none")
                )
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "bags" then
                local name, mode = tail:match("^(%S+)%s+(%S+)$")
                mode = (mode or ""):lower()
                if not name or (mode ~= "on" and mode ~= "off") then
                    ns.UI:SetMessage("Usage: :kit bags <name> on|off", true)
                    return
                end
                if not ns.Kits:SetUseBags(name, mode == "on") then
                    ns.UI:SetMessage("No kit named " .. tostring(name) .. ".", true)
                    return
                end
                ns.UI:SetMessage("Kit " .. name .. " bag subtraction = " .. mode .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "remove" then
                local name, itemText = tail:match("^(%S+)%s+(.+)$")
                if not name or not ns.Kits:RemoveComponent(name, itemText) then
                    ns.UI:SetMessage("Kit component not found.", true)
                    return
                end
                ns.UI:SetMessage("Removed " .. itemText .. " from " .. name .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            elseif lower == "delete" then
                if not ns.Kits:Delete(tail) then
                    ns.UI:SetMessage("No kit named " .. tail .. ".", true)
                    return
                end
                ns.UI:SetMessage("Deleted kit " .. tail .. ".")
                if ns.UI.board and ns.UI.board:IsShown() then
                    ns.UI.board:Render()
                end
            else
                if not ns.Kits:Get(rest) then
                    ns.UI:SetMessage("No kit named " .. rest .. ".", true)
                    return
                end
                ns.UI:OpenBoard("kit", { kit = rest })
            end
        end,
    },
    {
        name = "rules",
        usage = "rules [forget <item|itemID>|clear]",
        desc = "List or forget remembered posting rules.",
        complete = function()
            return { "forget", "clear" }
        end,
        run = function(rest)
            rest = ns.Compat.Trim(rest)
            if rest == "" then
                local rules = ns.Actions:ListRules()
                if #rules == 0 then
                    ns.UI:SetMessage("No posting rules saved.")
                    return
                end
                for _, entry in ipairs(rules) do
                    ns:Print(
                        string.format(
                            "rule: %s (%d) · %s · %s",
                            tostring(entry.name),
                            entry.itemID,
                            ns.Actions:FormatPricing(entry.rule.pricing),
                            ns.Sell and ns.Sell.DurationLabel and ns.Sell:DurationLabel(entry.rule.duration)
                                or tostring(entry.rule.duration)
                        )
                    )
                end
                ns.UI:SetMessage(string.format("%d posting rule%s printed to chat.", #rules, #rules == 1 and "" or "s"))
                return
            end
            if rest:lower() == "clear" then
                local function clearAll()
                    local count = ns.Actions:ClearRules()
                    ns.UI:SetMessage(string.format("Cleared %d posting rule%s.", count, count == 1 and "" or "s"))
                end
                if ns.UI:ConfirmRequired() then
                    ns.UI:OpenConfirm("Clear all remembered posting rules?", clearAll, nil)
                else
                    clearAll()
                end
                return
            end
            local target = rest:match("^[Ff][Oo][Rr][Gg][Ee][Tt]%s+(.+)$")
            if not target then
                ns.UI:SetMessage("Usage: :rules [forget <item|itemID>|clear]", true)
                return
            end
            local itemID = tonumber(target)
            if not itemID then
                local needle = target:lower()
                for _, entry in ipairs(ns.Actions:ListRules()) do
                    if tostring(entry.name or ""):lower() == needle then
                        itemID = tonumber(entry.itemID)
                        break
                    end
                end
            end
            if not itemID and ns.History and ns.History.FindByName then
                local record = ns.History:FindByName(target)
                if record then
                    itemID = tonumber(record.itemID)
                end
            end
            if not itemID or not ns.Actions:ForgetRule(itemID) then
                ns.UI:SetMessage("No posting rule matches: " .. target, true)
                return
            end
            ns.UI:SetMessage("Posting rule forgotten for " .. target .. ".")
        end,
    },
    {
        name = "history",
        aliases = { "hist" },
        usage = "history [itemID|name|clear]",
        desc = "Show recorded price history for the selected item or a tracked item.",
        complete = function()
            return { "clear" }
        end,
        run = function(rest)
            local text = ns.Compat.Trim(rest)
            if text == "" then
                ns.UI:OpenHistory()
                return
            end
            local clearTarget = text:match("^[Cc][Ll][Ee][Aa][Rr]%s+(.+)$")
            if text:lower() == "clear" or clearTarget then
                local function clearAll()
                    local count = ns.History:ClearAll()
                    ns.UI:SetMessage(string.format("Cleared %d price history items.", count))
                    ns.UI:Refresh()
                end
                if text:lower() == "clear" then
                    if ns.UI:ConfirmRequired() then
                        ns.UI:OpenConfirm("Clear all recorded price history?", clearAll, function()
                            ns.UI:SetMessage("Price history clear cancelled.")
                        end)
                    else
                        clearAll()
                    end
                    return
                end
                local target = ns.Compat.Trim(clearTarget)
                local itemID = tonumber(target)
                local track
                if itemID then
                    local key, record = ns.History:FindRecord(itemID)
                    if key then
                        track = { key = key, name = record.name }
                    end
                else
                    track = ns.History:FindByName(target)
                end
                if not track then
                    ns.UI:SetMessage("No tracked item matches: " .. target, true)
                    return
                end
                ns.History:ClearKey(track.key)
                ns.UI:SetMessage("Cleared price history for " .. tostring(track.name or target) .. ".")
                ns.UI:Refresh()
                return
            end
            local itemID = tonumber(text)
            if itemID then
                local key = ns.History:FindRecord(itemID)
                if key then
                    ns.UI:OpenHistory({ key = key })
                else
                    ns.UI:OpenHistory(itemID)
                end
                return
            end
            local track = ns.History:FindByName(text)
            if not track then
                ns.UI:SetMessage("No tracked item matches: " .. text, true)
                return
            end
            ns.UI:OpenHistory({ key = track.key })
        end,
    },
    {
        name = "filters",
        usage = "filters [clear]",
        desc = "Edit live Buy level, Uncollected/Usable, and rarity filters.",
        complete = function()
            return { "clear" }
        end,
        run = function(rest)
            local text = ns.Compat.Trim(rest):lower()
            if text == "clear" then
                if ns.UI.state.demo then
                    ns.UI:SetMessage("Buy filters are only available on the live Buy tab.", true)
                    return
                end
                if ns.UI.state.tab ~= "buy" then
                    ns.UI:SetTab("buy")
                end
                local ok, err = ns.Auction:ClearFilters()
                if ok then
                    ns.UI:SetMessage("Buy filters cleared.")
                else
                    ns.UI:SetMessage(err or "Could not clear filters.", true)
                end
                return
            elseif text ~= "" then
                ns.UI:SetMessage("Usage: filters [clear]", true)
                return
            end
            if ns.UI.state.tab ~= "buy" then
                ns.UI:SetTab("buy")
            end
            ns.UI:OpenFilters()
        end,
    },
    {
        name = "favorites",
        aliases = { "fav" },
        usage = "favorites",
        desc = "Search your favorite auction items.",
        run = function()
            if ns.UI.state.demo then
                ns:Notify("Favorites are unavailable in demo mode.", true)
                return
            end
            if not ns.Auction:IsActive() then
                ns:Notify("Open the auction house first.", true)
                return
            end
            ns.UI:SetTab("buy")
            ns.Auction:SearchFavorites()
        end,
    },
    {
        name = "theme",
        usage = "theme [name]",
        desc = "Open the theme picker, or switch directly to a named theme.",
        complete = function()
            local results = { "create", "set", "delete", "slots" }
            for _, name in ipairs(ns.Theme and ns.Theme:GetNames() or {}) do
                results[#results + 1] = name
            end
            return results
        end,
        run = function(rest)
            local text = ns.Compat.Trim(rest)
            if text == "" then
                ns.UI:OpenThemePicker()
                return
            end
            if ns.Theme:IsValid(text) then
                local ok, err = ns.Theme:Set(text, true)
                if not ok then
                    ns.UI:SetMessage(err or "Unknown theme.", true)
                    return
                end
                ns.UI:SetMessage("theme = " .. ns.Theme:Name())
                return
            end

            local sub, tail = text:match("^(%S+)%s*(.*)$")
            sub = (sub or ""):lower()
            tail = tail or ""
            if sub == "slots" then
                ns.UI:SetMessage("slots: " .. table.concat(ns.Theme:GetEditableSlots(), ", "))
                return
            elseif sub == "create" then
                local name, base = tail:match("^(%S+)%s+from%s+(%S+)$")
                if not name then
                    name = tail:match("^(%S+)$")
                end
                if not name then
                    ns.UI:SetMessage("Usage: theme create <name> [from <base>]", true)
                    return
                end
                local ok, result = ns.Theme:CreateCustom(name, base)
                if not ok then
                    ns.UI:SetMessage(result or "Could not create theme.", true)
                    return
                end
                ns.Theme:Set(result, true)
                ns.UI:SetMessage("created custom theme = " .. result)
                return
            elseif sub == "delete" then
                local ok, err = ns.Theme:DeleteCustom(tail)
                if not ok then
                    ns.UI:SetMessage(err or "Could not delete theme.", true)
                    return
                end
                ns.UI:SetMessage("deleted custom theme = " .. tail)
                return
            elseif sub == "set" then
                local name, slot, value = tail:match("^(%S+)%s+(%S+)%s+(%S+)$")
                if not name then
                    ns.UI:SetMessage("Usage: theme set <name> <slot> <#rrggbb[aa]>", true)
                    return
                end
                local ok, result = ns.Theme:SetCustomColor(name, slot, value)
                if not ok then
                    ns.UI:SetMessage(result or "Could not set color.", true)
                    return
                end
                ns.UI:SetMessage(slot .. " = " .. tostring(result))
                return
            end

            local ok, err = ns.Theme:Set(text, true)
            if not ok then
                ns.UI:SetMessage(err or "Unknown theme.", true)
                return
            end
            ns.UI:SetMessage("theme = " .. ns.Theme:Name())
        end,
    },
}

local LOOKUP = {}
for _, command in ipairs(COMMANDS) do
    LOOKUP[command.name] = command
    for _, alias in ipairs(command.aliases or {}) do
        LOOKUP[alias] = command
    end
end

function Commands:IsCoreCommand(word)
    return LOOKUP[tostring(word or ""):lower()] ~= nil
end

function Commands:Complete(text)
    text = tostring(text or "")
    local leading = text:match("^%s*") or ""
    local body = text:sub(#leading + 1)
    local word, rest = body:match("^(%S*)%s*(.*)$")
    word = word or ""
    rest = rest or ""
    local prefix = leading
    local hasTrailingSpace = body:match("%s$") ~= nil

    if rest == "" and not hasTrailingSpace then
        local results = {}
        local seen = {}
        local lowerWord = word:lower()
        local function addName(name)
            if seen[name] then
                return
            end
            seen[name] = true
            if name:sub(1, #lowerWord) == lowerWord then
                results[#results + 1] = prefix .. name
            end
        end
        for _, command in ipairs(COMMANDS) do
            addName(command.name)
        end
        if ns.Plugins and type(ns.Plugins.CommandNames) == "function" then
            for _, name in ipairs(ns.Plugins:CommandNames()) do
                addName(name)
            end
        end
        return results
    end

    local command = LOOKUP[word:lower()]
    if not command and ns.Plugins and type(ns.Plugins.FindCommand) == "function" then
        local pluginCommand, pluginEntry = ns.Plugins:FindCommand(word)
        if pluginCommand and pluginEntry and ns.Plugins:IsEnabled(pluginEntry) then
            command = pluginCommand
        end
    end
    if not command or not command.complete then
        return {}
    end

    local results = {}
    local lowerRest = rest:lower()
    local okComplete, candidates = pcall(command.complete, rest)
    if not okComplete or type(candidates) ~= "table" then
        candidates = {}
    end
    for _, candidate in ipairs(candidates) do
        if candidate:sub(1, #lowerRest) == lowerRest then
            results[#results + 1] = prefix .. word .. " " .. candidate
        end
    end
    return results
end

function Commands:Run(text)
    text = ns.Compat.Trim(text)
    -- Allow both ":q" and "/q" command spelling when entered through the
    -- ActionHouse command prompt, without registering a global WoW slash key.
    text = text:gsub("^/", "")
    ns.UI:Init()
    if text == "" then
        ns.UI:SetMessage("Type :help for commands.")
        return
    end

    local word, rest = text:match("^(%S+)%s*(.*)$")
    word = (word or ""):lower()
    rest = rest or ""
    local command = LOOKUP[word]
    local pluginEntry
    if not command and ns.Plugins and type(ns.Plugins.FindCommand) == "function" then
        command, pluginEntry = ns.Plugins:FindCommand(word)
    end
    if ns.UI:IsScanLocked() then
        local allowed = word == "status"
            or word == "mem"
            or word == "update"
            or (word == "scan" and rest:lower() == "status")
            or (pluginEntry ~= nil and command.allowDuringScan == true)
        if not allowed then
            ns.UI:SetMessage("Scan lock active. Press Esc to unlock controls while the scan continues.", true)
            return
        end
    end
    if not command then
        ns.UI:SetMessage("Unknown command: " .. word .. " (try :help)", true)
        return
    end
    if pluginEntry and not ns.Plugins:IsEnabled(pluginEntry) then
        ns.UI:SetMessage("Plugin " .. tostring(pluginEntry.name) .. " is disabled.", true)
        return
    end

    local ok, err = pcall(command.run, rest)
    if not ok then
        if pluginEntry then
            ns.UI:SetMessage("Plugin " .. tostring(pluginEntry.name) .. " command failed: " .. tostring(err), true)
        else
            ns.UI:SetMessage("Command error: " .. tostring(err), true)
        end
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("command_ran", { command = word, rest = rest, ok = ok })
    end
end
