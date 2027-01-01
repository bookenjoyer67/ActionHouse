local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local snapshots = ns.UI.snapshots

local internal = UI.internal or {}
UI.internal = internal

local function S(value)
    return ns.Fonts:Scale(value)
end

local styleToggleButton = internal.styleToggleButton

function UI:Init()
    if self.frame then
        return
    end

    if ns.Theme then
        ns.Theme:Init()
    end
    self.state = ns.State.New()
    self.state.scrolloff = (ns.db and ns.db.scrolloff) or 10
    if ns.Tutorial then
        ns.Tutorial.ui = self
    end
    self.log = {}
    self.columnTab = nil

    if ns.Auction then
        ns.Auction:Init()
    end
    if ns.Sell then
        ns.Sell:Init()
    end
    if ns.Manage then
        ns.Manage:Init()
    end
    self:CreateFrame()
    if ns.ProtectedActions then
        ns.ProtectedActions:Init()
    end
    self:CreateKeyCatcher()
    if self.blocker then
        self:BindKeyFocus(self.blocker)
    end
    if self.scanShield then
        self:BindKeyFocus(self.scanShield)
    end
    self:BindKeyFocusTree(self.frame)
    self:RefreshTabs()
    self:UpdateStatus()
end

function UI:SetMessage(text, isError)
    if not self._inPanelMessage then
        for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
            if panel and panel:IsShown() then
                panel:SetPageMessage(text, isError)
                return
            end
        end
    end
    text = tostring(text or "")
    self.messageText = text
    self.messageIsError = not not isError
    if text ~= "" then
        self.log[#self.log + 1] = text
        if #self.log > 100 then
            table.remove(self.log, 1)
        end
    end
    self:UpdateStatus()
end

function UI:GetLog()
    return self.log
end

function UI:ApplyValueLens(rows)
    rows = rows or {}
    if not ns.Value then
        return rows
    end
    ns.Value:DecorateRows(rows)
    if self.state.sort.field ~= "value" then
        return rows
    end
    local wrapped = {}
    for index, row in ipairs(rows) do
        wrapped[index] = { row = row, order = index, pct = tonumber(row.valuePct) }
    end
    local asc = self.state.sort.asc ~= false
    table.sort(wrapped, function(left, right)
        local a, b = left.pct, right.pct
        if a == nil and b == nil then
            return left.order < right.order
        elseif a == nil then
            return false
        elseif b == nil then
            return true
        elseif a == b then
            return left.order < right.order
        elseif asc then
            return a < b
        end
        return a > b
    end)
    local result = {}
    for index, entry in ipairs(wrapped) do
        result[index] = entry.row
    end
    return result
end

function UI:SnapshotRevisions()
    local Market = ns.Market
    local provider = Market and type(Market.Provider) == "function" and Market:Provider() or nil
    return {
        history = snapshots.currentHistoryRevision(),
        market = snapshots.currentMarketRevision(),
        marketProvider = provider and tostring(provider) or "none",
        buyRows = snapshots.currentBuyRowsRevision(),
        itemMeta = snapshots.currentItemMetaRevision(),
        nowBucket = snapshots.currentHistoryBucket(),
    }
end

function UI:NoteItemInfoReceived(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return
    end
    local base = snapshots.getDealUniverseBaseCache()
    if not base or not base.missingMeta or not base.missingMeta[itemID] then
        return
    end
    if not self.frame or not self:IsShown() or self.state.demo then
        return
    end
    if not self:GetPluginTab(self.state.tab) then
        return
    end
    self.itemInfoRefreshToken = (self.itemInfoRefreshToken or 0) + 1
    local token = self.itemInfoRefreshToken
    local function refresh()
        if self.itemInfoRefreshToken ~= token then
            return
        end
        if not self.frame or not self:IsShown() or self.state.demo then
            return
        end
        if self.state.mode ~= "NORMAL" then
            return
        end
        if not self:GetPluginTab(self.state.tab) then
            return
        end
        self:LoadRows(false)
        self:Refresh()
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(0.25, refresh)
    else
        refresh()
    end
end

function UI:LoadRows(reset)
    reset = reset ~= false
    if self:GetPluginTab(self.state.tab) then
        self.state.live = false
        if self.state.demo then
            self.state:SetRows({}, reset)
        else
            local rows, err = ns.Plugins:MainTabRows(self.state.tab)
            self.state:SetRows(rows, reset)
            if err then
                self:SetMessage("Plugin tab failed: " .. tostring(err), true)
            end
        end
    elseif self.state.demo then
        self.state.live = false
        self.state:SetRows(ns.Demo.GetRows(self.state.tab), reset)
    elseif self.state.tab == "buy" then
        self.state.live = true
        self.state:SetRows(self:ApplyValueLens(ns.Auction:GetRows()), reset)
    elseif self.state.tab == "sell" then
        self.state.live = false
        self.state:SetRows(ns.Sell:GetRows(), reset)
    elseif self.state.tab == "owned" then
        self.state.live = false
        self.state:SetRows(ns.Manage:GetOwnedRows(), reset)
    elseif self.state.tab == "bids" then
        self.state.live = false
        self.state:SetRows(ns.Manage:GetBidRows(), reset)
    end
    if ns.ItemIndex and self.state.rows and not self.state.demo and self.state.tab ~= "buy" then
        ns.ItemIndex:ObserveRows(self.state.rows)
    end
end

function UI:Refresh()
    if not self.frame then
        return
    end

    for tab, button in pairs(self.tabButtons) do
        styleToggleButton(button, tab == self.state.tab)
    end
    if self.settingsButton and self.pluginsButton then
        styleToggleButton(self.settingsButton, self.settingsPanel and self.settingsPanel:IsShown())
        styleToggleButton(self.pluginsButton, self.pluginsPanel and self.pluginsPanel:IsShown())
    end

    local spec = self:ColumnsForTab()
    if self.columnTab ~= self.state.tab then
        self.columnTab = self.state.tab
        self.listHeaders = self.listHeaders or {}
        if self.listHeader then
            self.listHeader:Hide()
        end
        local header = self.listHeaders[self.state.tab]
        if not header then
            header = ns.UI.List.CreateHeader(self.content, spec)
            header:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, 0)
            header:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, 0)
            self.listHeaders[self.state.tab] = header
        end
        self.listHeader = header
        self.listHeader:Show()
        self.listHeader:SetHeight(S(18))
        self.listHeader:Layout()

        self.listArea:ClearAllPoints()
        self.listArea:SetPoint("TOPLEFT", self.listHeader, "BOTTOMLEFT", 0, -S(2))
        self.listArea:SetPoint("BOTTOMRIGHT", self.content, "BOTTOMRIGHT", 0, 0)
        self.list:SetColumns(spec)
    end

    self.list:Refresh()
    if self.searchBar and self.searchBar.resultsTab then
        local showBuyViews = self.state.tab == "buy" and not self.state.demo
        self.searchBar.resultsTab:SetShown(showBuyViews)
        self.searchBar.filtersTab:SetShown(showBuyViews)
        if showBuyViews then
            local filtersShown = self.filtersPanel and self.filtersPanel:IsShown()
            styleToggleButton(self.searchBar.resultsTab, not filtersShown)
            styleToggleButton(self.searchBar.filtersTab, filtersShown)
        end
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Render()
    end
    self:RefreshDetails()
    self:UpdateStatus()
    if
        self.state.tab == "sell"
        and not self.state.demo
        and ns.Sell
        and type(ns.Sell.OnSelectionChanged) == "function"
    then
        ns.Sell:OnSelectionChanged(self.state:GetSelected())
    end
    self:SyncTutorialView()
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel and panel:IsShown() then
            panel:Render()
        end
    end
end

function UI:GetRowsVisible()
    if self.list then
        return self.list:GetRowsVisible()
    end
    return 20
end

function UI:ShowDefaultView()
    if ns.Compat:IsAuctionHouseOpen() then
        self:ShowReal()
    else
        self:ShowDemo(self.state.tab)
    end
end
