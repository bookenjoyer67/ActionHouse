local ADDON_NAME, ns = ...

local Market = {}
ns.Market = Market

local provider
local providerId
Market.revision = 0

local function callProvider(name, ...)
    local active = Market:Provider()
    if not active then
        return nil
    end
    local fn = active[name]
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, active, ...)
    if not ok then
        return nil
    end
    return result
end

function Market:RegisterProvider(id, value)
    if type(id) ~= "string" or id == "" or type(value) ~= "table" then
        return false, "invalid market data provider"
    end
    if provider ~= nil and providerId ~= id then
        return false, "market data provider already registered by " .. tostring(providerId)
    end
    providerId = id
    provider = value
    self:Invalidate(false)
    return true
end

function Market:UnregisterProvider(id)
    if id ~= nil and id ~= providerId then
        return false
    end
    provider = nil
    providerId = nil
    self:Invalidate(false)
    return true
end

function Market:Provider()
    if not provider then
        return nil
    end
    if
        providerId
        and ns.Plugins
        and type(ns.Plugins.Get) == "function"
        and ns.Plugins:Get(providerId)
        and type(ns.Plugins.IsEnabled) == "function"
    then
        if not ns.Plugins:IsEnabled(providerId) then
            return nil
        end
    end
    return provider
end

function Market:Available()
    local active = self:Provider()
    if not active then
        return false
    end
    if type(active.Available) == "function" then
        local ok, value = pcall(active.Available, active)
        return ok and value == true
    end
    return true
end

function Market:Name()
    local active = self:Provider()
    if not active then
        return nil
    end
    if type(active.Name) == "function" then
        local ok, value = pcall(active.Name, active)
        if ok and type(value) == "string" and value ~= "" then
            return value
        end
    end
    return type(active.name) == "string" and active.name or nil
end

function Market:Init()
    return callProvider("Init")
end

function Market:ShouldUsePrices()
    local active = self:Provider()
    if not active then
        return false
    end
    if type(active.ShouldUsePrices) == "function" then
        local ok, value = pcall(active.ShouldUsePrices, active)
        return ok and value == true
    end
    return self:Available()
end

function Market:PriceKey(itemID, itemLink, itemKey)
    local value = callProvider("PriceKey", itemID, itemLink, itemKey)
    if type(value) == "string" then
        return value
    end
    if type(itemKey) == "table" then
        return tostring(itemID or 0) .. "|" .. tostring(itemLink or "") .. "|"
            .. tostring(itemKey.itemLevel or 0) .. ":" .. tostring(itemKey.itemSuffix or 0)
    end
    return tostring(itemID or 0) .. "|" .. tostring(itemLink or "")
end

function Market:Price(itemID, opts)
    if not self:Available() then
        return nil
    end
    return callProvider("Price", itemID, opts)
end

function Market:FormatAge(age)
    local value = callProvider("FormatAge", age)
    if type(value) == "string" and value ~= "" then
        return value
    end
    age = tonumber(age)
    if not age then
        return "age unknown"
    end
    return string.format("%dd ago", math.max(0, math.floor(age)))
end

function Market:Label(info)
    local value = callProvider("Label", info)
    if type(value) == "string" and value ~= "" then
        return value
    end
    local name = self:Name() or "fallback"
    if not info or not tonumber(info.price) then
        return "no " .. name .. " data"
    end
    return name .. " low " .. ns.Money.FormatShort(info.price)
end

function Market:History(itemID, opts)
    return callProvider("History", itemID, opts)
end

function Market:AllHistoryKeys(skipSort)
    local value = callProvider("AllHistoryKeys", skipSort)
    if type(value) == "table" then
        return value
    end
    return {}
end

function Market:ListNames()
    local value = callProvider("ListNames")
    if type(value) == "table" then
        return value
    end
    return {}
end

function Market:GetListItems(name)
    return callProvider("GetListItems", name)
end

function Market:ParseListEntry(text)
    return callProvider("ParseListEntry", text)
end

function Market:FormatListEntry(name, quantity, maxPrice)
    return callProvider("FormatListEntry", name, quantity, maxPrice)
end

function Market:CreateList(name, items)
    local active = self:Provider()
    if not active or type(active.CreateList) ~= "function" then
        return false, "Auctionator plugin addon is not enabled."
    end
    local ok, result, err = pcall(active.CreateList, active, name, items)
    if not ok then
        return false, tostring(result)
    end
    return result, err
end

function Market:MultiSearch(terms, exact)
    local active = self:Provider()
    if not active or not self:Available() then
        return false, "Auctionator plugin addon is not enabled."
    end
    if type(active.MultiSearch) ~= "function" then
        return false, "Auctionator multi-search is unavailable in this version."
    end
    local ok, result, err = pcall(active.MultiSearch, active, terms, exact)
    if not ok then
        return false, tostring(result)
    end
    return result, err
end

function Market:StatusLines()
    local value = callProvider("StatusLines")
    if type(value) == "table" then
        return value
    end
    return { "Auctionator plugin addon is not enabled." }
end

function Market:CacheCount()
    local active = self:Provider()
    return active and tonumber(active.cacheCount) or 0
end

function Market:Revision()
    return tonumber(self.revision) or 0
end

function Market:ScheduleItemIndexRefresh()
    if self.itemIndexRefreshPending then
        return
    end
    self.itemIndexRefreshPending = true
    local function run()
        self.itemIndexRefreshPending = false
        if ns.ItemIndex and type(ns.ItemIndex.RefreshFromProvider) == "function" then
            ns.ItemIndex:RefreshFromProvider()
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0.5, run)
        if ok then
            return
        end
    end
    run()
end

function Market:RefreshUI()
    local UI = ns.UI
    if not UI or not UI.state or type(UI.IsShown) ~= "function" or not UI:IsShown() then
        return
    end
    if UI.state.mode == "SELLFORM" and ns.Sell and type(ns.Sell.OnAuctionatorUpdate) == "function" then
        pcall(ns.Sell.OnAuctionatorUpdate, ns.Sell)
    end
    if UI.board and UI.board:IsShown() and UI.board.Render then
        pcall(UI.board.Render, UI.board)
    end
    if UI.state.tab == "buy" and UI.state.mode ~= "SELLFORM" and type(UI.IsLive) == "function" and UI:IsLive() then
        if type(UI.LoadRows) == "function" then
            pcall(UI.LoadRows, UI, false)
        end
        if type(UI.Refresh) == "function" then
            pcall(UI.Refresh, UI)
        end
    elseif type(UI.RefreshDetails) == "function" then
        if
            UI.state.tab == "owned"
            and ns.Manage
            and type(ns.Manage.ApplyOwnedMarketRows) == "function"
        then
            pcall(ns.Manage.ApplyOwnedMarketRows, ns.Manage)
            if type(UI.Refresh) == "function" then
                pcall(UI.Refresh, UI)
            end
        end
        pcall(UI.RefreshDetails, UI)
    end
end

function Market:Invalidate(refresh)
    self.revision = (tonumber(self.revision) or 0) + 1
    local active = provider
    if active and type(active.ResetCache) == "function" then
        pcall(active.ResetCache, active)
    end
    if ns.Value and type(ns.Value.ClearCache) == "function" then
        pcall(ns.Value.ClearCache, ns.Value)
    end
    if refresh then
        self:RefreshUI()
    end
end

function Market:OnDatabaseUpdate()
    self:Invalidate(false)
    if ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "external_data_changed", { revision = self:Revision() })
    end
    if ns.Manage and type(ns.Manage.InvalidateMarketResults) == "function" then
        pcall(ns.Manage.InvalidateMarketResults, ns.Manage)
    end
    self:ScheduleItemIndexRefresh()
    if self.refreshPending then
        return
    end
    self.refreshPending = true
    local function run()
        self.refreshPending = false
        self:RefreshUI()
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, run)
        if ok then
            return
        end
    end
    run()
end
