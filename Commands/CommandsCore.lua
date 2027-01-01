local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.core = {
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
}
