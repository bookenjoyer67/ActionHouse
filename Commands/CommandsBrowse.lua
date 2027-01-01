local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.browse = {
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
}
