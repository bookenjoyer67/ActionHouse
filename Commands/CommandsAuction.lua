local ADDON_NAME, ns = ...

ns.CommandTables = ns.CommandTables or {}

ns.CommandTables.auction = {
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
}
