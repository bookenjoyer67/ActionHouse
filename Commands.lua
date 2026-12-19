local ADDON_NAME, ns = ...
local Commands = {}

ns.Commands = Commands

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
            tail = tostring(tail or ""):gsub("^%s+", ""):gsub("%s+$", "")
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
            if tab == "upgrades" or not ns.State.TAB_LABELS[tab] then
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
        usage = "tab <buy|sell|owned|bids|upgrades>",
        desc = "Switch tabs.",
        complete = function()
            if ns.UI and ns.UI.GetTabs then
                return ns.UI:GetTabs()
            end
            return { "buy", "sell", "owned", "bids" }
        end,
        run = function(rest)
            local tab = rest:lower()
            if not ns.State.TAB_LABELS[tab] or not ns.UI:TabAvailable(tab) then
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
        desc = "Cheap Upgrades suggestions, when CheapUpgrades is installed.",
        run = function()
            if not ns.Upgrades or not ns.Upgrades:Available() then
                ns.UI:SetMessage("CheapUpgrades is not installed.", true)
                return
            end
            ns.UI:SetTab("upgrades")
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
        usage = "sort <price|buyout|name|level|qty|time|status|spec|replaces> [asc|desc]",
        desc = "Sort the current list.",
        complete = function()
            return {
                "price",
                "buyout",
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
            if ns.UI:IsLive() and field ~= "name" and field ~= "price" then
                ns.UI:SetMessage("Live Buy sorting supports name or price.", true)
                return
            end
            ns.UI:SetSort(field, direction ~= "desc")
            ns.UI:SetMessage("Sort: " .. field .. " " .. (direction == "desc" and "desc" or "asc"))
        end,
    },
    {
        name = "set",
        usage = "set <key>=<value>",
        desc = "Change settings: auto, confirm, scrolloff, buyqty, gags, update, theme, text.",
        complete = function()
            return { "auto=", "confirm=", "scrolloff=", "buyqty=", "gags=", "update=", "theme=", "text=" }
        end,
        run = function(rest)
            local key, value = rest:match("^([%w_]+)%s*=%s*(.*)$")
            if not key then
                ns.UI:SetMessage("Usage: :set <key>=<value>", true)
                return
            end
            key = key:lower()
            value = value:lower():gsub("%s+$", "")

            if key == "auto" then
                ns.db.autoShow = value == "on" or value == "true" or value == "1"
                ns.UI:SetMessage("autoShow = " .. tostring(ns.db.autoShow))
            elseif key == "confirm" then
                if value ~= "always" and value ~= "off" and value ~= "threshold" then
                    ns.UI:SetMessage("confirm must be always, threshold, or off.", true)
                    return
                end
                ns.db.confirm = value
                ns.UI:SetMessage("confirm = " .. value)
            elseif key == "scrolloff" then
                local number = tonumber(value)
                if not number or number < 0 or number > 20 then
                    ns.UI:SetMessage("scrolloff must be 0-20.", true)
                    return
                end
                ns.db.scrolloff = math.floor(number)
                ns.UI.state.scrolloff = ns.db.scrolloff
                ns.UI:SetMessage("scrolloff = " .. ns.db.scrolloff)
                ns.UI:Refresh()
            elseif key == "buyqty" then
                if
                    value ~= "on"
                    and value ~= "off"
                    and value ~= "true"
                    and value ~= "false"
                    and value ~= "1"
                    and value ~= "0"
                then
                    ns.UI:SetMessage("buyqty must be on or off.", true)
                    return
                end
                ns.db.buyQuantityAtPrice = value == "on" or value == "true" or value == "1"
                ns.UI:SetMessage("buyqty = " .. (ns.db.buyQuantityAtPrice and "on" or "off"))
            elseif key == "gags" then
                if
                    value ~= "on"
                    and value ~= "off"
                    and value ~= "true"
                    and value ~= "false"
                    and value ~= "1"
                    and value ~= "0"
                then
                    ns.UI:SetMessage("gags must be on or off.", true)
                    return
                end
                ns.db.themeGags = value == "on" or value == "true" or value == "1"
                ns.UI:SetMessage("gags = " .. (ns.db.themeGags and "on" or "off"))
            elseif key == "update" or key == "updates" then
                if
                    value ~= "on"
                    and value ~= "off"
                    and value ~= "true"
                    and value ~= "false"
                    and value ~= "1"
                    and value ~= "0"
                then
                    ns.UI:SetMessage("update notices must be on or off.", true)
                    return
                end
                ns.db.updateNotices = value == "on" or value == "true" or value == "1"
                if ns.UpdateCheck then
                    ns.UpdateCheck:ApplySetting()
                end
                ns.UI:SetMessage("update notices = " .. (ns.db.updateNotices and "on" or "off"))
            elseif key == "theme" then
                if not ns.Theme or not ns.Theme:IsValid(value) then
                    ns.UI:SetMessage(
                        "theme must be one of: " .. (ns.Theme and table.concat(ns.Theme:GetNames(), ", ") or "midnight"),
                        true
                    )
                    return
                end
                ns.Theme:Set(value, true)
                ns.UI:SetMessage("theme = " .. ns.Theme:Name())
            elseif key == "text" or key == "textscale" then
                local percent = tonumber(value)
                if not percent or percent < ns.Fonts.MIN or percent > ns.Fonts.MAX then
                    ns.UI:SetMessage("text must be 80-130.", true)
                    return
                end
                ns.UI:SetTextScale(percent)
            else
                ns.UI:SetMessage("Unknown setting: " .. key, true)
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
        desc = "Show or change in-game notices when another ActionHouse user has a newer version.",
        complete = function()
            return { "on", "off" }
        end,
        run = function(rest)
            local mode = tostring(rest or ""):lower():gsub("%s+", "")
            if mode == "on" or mode == "off" then
                ns.db.updateNotices = mode == "on"
                if ns.UpdateCheck then
                    ns.UpdateCheck:ApplySetting()
                end
                ns.UI:SetMessage("update notices = " .. mode)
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
        usage = "buy [qty]",
        desc = "Buy the selected commodity quantity.",
        run = function(rest)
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
            if ns.UI.state.demo then
                ns.UI:PrimaryAction("bid", 1)
            elseif ns.UI:IsLive() or ns.UI.state.tab == "bids" then
                ns.UI:BidSelected(amount)
            else
                ns.UI:PrimaryAction("bid", 1)
            end
        end,
    },
    {
        name = "post",
        usage = "post",
        desc = "Open the posting form or submit it.",
        run = function()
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
        name = "scan",
        usage = "scan [incremental|replicate|status]",
        desc = "Start an Auctionator auction house scan.",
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
        name = "history",
        aliases = { "hist" },
        usage = "history [itemID|name|clear]",
        desc = "Show recorded price history for the selected item or a tracked item.",
        complete = function()
            return { "clear" }
        end,
        run = function(rest)
            local text = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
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
                local target = (clearTarget or ""):gsub("^%s+", ""):gsub("%s+$", "")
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
            local text = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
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
        local lowerWord = word:lower()
        for _, command in ipairs(COMMANDS) do
            if command.name:sub(1, #lowerWord) == lowerWord then
                results[#results + 1] = prefix .. command.name
            end
        end
        return results
    end

    local command = LOOKUP[word:lower()]
    if not command or not command.complete then
        return {}
    end

    local results = {}
    local lowerRest = rest:lower()
    for _, candidate in ipairs(command.complete()) do
        if candidate:sub(1, #lowerRest) == lowerRest then
            results[#results + 1] = prefix .. word .. " " .. candidate
        end
    end
    return results
end

function Commands:Run(text)
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    ns.UI:Init()
    if text == "" then
        ns.UI:SetMessage("Type :help for commands.")
        return
    end

    local word, rest = text:match("^(%S+)%s*(.*)$")
    word = (word or ""):lower()
    rest = rest or ""
    if ns.UI:IsScanLocked() then
        local allowed = word == "status"
            or word == "mem"
            or word == "update"
            or (word == "scan" and rest:lower() == "status")
        if not allowed then
            ns.UI:SetMessage("Scan lock active. Press Esc to unlock controls while the scan continues.", true)
            return
        end
    end
    local command = LOOKUP[word]
    if not command then
        ns.UI:SetMessage("Unknown command: " .. word .. " (try :help)", true)
        return
    end

    local ok, err = pcall(command.run, rest)
    if not ok then
        ns.UI:SetMessage("Command error: " .. tostring(err), true)
    end
    if ns.Tutorial then
        ns.Tutorial:Notify("command_ran", { command = word, rest = rest, ok = ok })
    end
end
