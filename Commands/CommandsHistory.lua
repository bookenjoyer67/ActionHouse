local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.history = {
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
}
