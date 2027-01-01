local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local internal = UI.internal or {}
UI.internal = internal

local COLORS = ns.Theme:Current()

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local function S(value)
    return ns.Fonts:Scale(value)
end

local setColor = ns.SetTextColor

local styleToggleButton = internal.styleToggleButton

function UI:GetPluginTab(id)
    if ns.Plugins and type(ns.Plugins.MainTab) == "function" then
        return ns.Plugins:MainTab(id)
    end
    return nil
end

function UI:TabLabel(tab)
    if ns.State.TAB_LABELS[tab] then
        return ns.State.TAB_LABELS[tab]
    end
    local pluginTab = self:GetPluginTab(tab)
    return pluginTab and pluginTab.name or tostring(tab)
end

function UI:ColumnsForTab()
    local pluginTab = self:GetPluginTab(self.state.tab)
    if pluginTab then
        return pluginTab.columns
    end
    local columns = ns.UI.List.COLUMNS
    return columns[self.state.tab] or columns.buy
end

function UI:TabAvailable(tab)
    if ns.State.TAB_LABELS[tab] then
        return true
    end
    return self:GetPluginTab(tab) ~= nil
end

function UI:GetTabs()
    local tabs = {}
    for _, tab in ipairs(ns.State.TABS) do
        tabs[#tabs + 1] = tab
    end
    local pluginTabs = ns.Plugins and type(ns.Plugins.MainTabs) == "function" and ns.Plugins:MainTabs() or {}
    for _, pluginTab in ipairs(pluginTabs) do
        tabs[#tabs + 1] = pluginTab.id
    end
    return tabs
end

function UI:RefreshTabs()
    if self.tabButtons and self.settingsButton and self.pluginsButton then
        styleToggleButton(self.settingsButton, self.settingsPanel and self.settingsPanel:IsShown())
        styleToggleButton(self.pluginsButton, self.pluginsPanel and self.pluginsPanel:IsShown())
    end
end

function UI:RefreshMainTabButtons()
    if not self.tabBar then
        return
    end
    local tabs = self:GetTabs()
    local known = {}
    for _, tab in ipairs(tabs) do
        known[tab] = true
    end
    for tab, button in pairs(self.tabButtons or {}) do
        if not known[tab] then
            button:Hide()
        end
    end
    self.tabButtons = self.tabButtons or {}
    local gap = S(4)
    local leftMargin = S(10)
    local rightReserve = 168
    local barWidth = tonumber(self.tabBar:GetWidth()) or 0
    local available = barWidth > 0 and (barWidth - leftMargin - rightReserve - S(8)) or 0
    local buttonWidth = S(56)
    local buttonHeight = S(18)
    if available > 0 and #tabs > 0 then
        local fitWidth = math.floor((available - gap * (#tabs - 1)) / #tabs)
        buttonWidth = math.max(1, math.min(buttonWidth, fitWidth))
    end
    local previous
    for _, tab in ipairs(tabs) do
        local button = self.tabButtons[tab]
        if not button then
            button = CreateFrame("Button", nil, self.tabBar)
            button.bg = button:CreateTexture(nil, "BACKGROUND")
            button.bg:SetAllPoints()
            button.text = fs(button, "GameFontNormalSmall")
            button.text:SetAllPoints()
            button.text:SetJustifyH("CENTER")
            setColor(button.text, COLORS.dim)
            local tabId = tab
            button:SetScript("OnClick", function()
                self:SetTab(tabId)
                self:FocusKeys()
            end)
            self.tabButtons[tab] = button
        end
        button:SetSize(buttonWidth, buttonHeight)
        button:ClearAllPoints()
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", gap, 0)
        else
            button:SetPoint("LEFT", leftMargin, 0)
        end
        button.text:SetText(self:TabLabel(tab))
        button:Show()
        previous = button
    end
    self.tabOrder = tabs
end

function UI:RefreshPluginMainTabs()
    self:RefreshMainTabButtons()
    if self.state and not self:TabAvailable(self.state.tab) then
        if self.list and self.frame then
            self:SetTab("buy")
        else
            self.state:SetTab("buy")
        end
    end
    if self.list and self.frame and self.frame:IsShown() then
        self:Refresh()
    end
end

function UI:RefreshPluginMainTabData()
    if not self.list or not self.state then
        return
    end
    if self:GetPluginTab(self.state.tab) then
        self:LoadRows(false)
    end
end

local function defaultSortFor(tab)
    local pluginTab = ns.UI and ns.UI.GetPluginTab and ns.UI:GetPluginTab(tab)
    if pluginTab and pluginTab.defaultSort then
        return pluginTab.defaultSort.field, pluginTab.defaultSort.asc ~= false
    end
    if tab == "sell" then
        return "name", true
    elseif tab == "owned" or tab == "bids" then
        return "time", true
    end
    return "price", true
end

function UI:SetTab(tab)
    local previousTab = self.state and self.state.tab or nil
    if self:BlockScanAction() then
        return
    end
    if previousTab and previousTab ~= tab and ns.Actions and ns.Actions.buyQueue then
        ns.Actions:AbortPluginBuyQueue("Bulk buy stopped because you changed tabs.", true)
    end
    if self.list and self.list.CancelMouseDrag then
        self.list:CancelMouseDrag()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:ClearShiftComparison()
    if ns.Manage and self.state.tab == "owned" and tab ~= "owned" then
        ns.Manage.cancelPin = nil
    end
    if not self:TabAvailable(tab) then
        self:SetMessage("Unknown tab: " .. tostring(tab), true)
        return
    end
    if self.state.tab == "buy" and tab ~= "buy" and ns.Auction and ns.Auction.AbortOwnCancel then
        ns.Auction:AbortOwnCancel("Bulk purchase stopped because you left Buy.")
    end
    if self.state.tab == "buy" and tab ~= "buy" and ns.Auction and ns.Auction.AbortItemBuyout then
        ns.Auction:AbortItemBuyout("you left Buy", true)
    end
    if not self.state:SetTab(tab) then
        self:SetMessage("Unknown tab: " .. tostring(tab), true)
        return
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
    end

    self.state:ClearTransient()
    self.state:StopVisual()
    self.state.search = ""
    self.state.filter = ""
    local field, asc = defaultSortFor(tab)
    self.state.sort.field = field
    self.state.sort.asc = asc

    self:LoadRows(true)
    local hints = {
        buy = "Buy: / search, Enter drill, b bid, B buyout, f favorite; right click opens or buys; visual B buys lots.",
        sell = "Sell: select a bag item, p or right click posts.",
        owned = "Owned: v select, x/Enter/Space or right click cancels (visual/Nx), r refresh.",
        bids = "Bids: Enter/b raise, B buyout, r refresh.",
    }
    local pluginTab = self:GetPluginTab(tab)
    local hint = hints[tab] or (pluginTab and pluginTab.hint) or ("Tab: " .. self:TabLabel(self.state.tab))
    self:SetMessage(hint)
    self:Refresh()

    if not self.state.demo then
        if tab == "sell" and ns.Sell then
            ns.Sell:RefreshBags()
        elseif tab == "owned" and ns.Manage then
            ns.Manage:RefreshOwned()
        elseif tab == "bids" and ns.Manage then
            ns.Manage:RefreshBids()
        end
    end
    self:RefreshTabs()
    if previousTab ~= tab and ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "tab_changed", { tab = tab, previous = previousTab })
    end
end

function UI:NextTab(delta)
    local tabs = self:GetTabs()
    local index = self.state:TabIndex() + (delta or 1)
    while index > #tabs do
        index = index - #tabs
    end
    while index < 1 do
        index = index + #tabs
    end
    self:SetTab(tabs[index])
end
