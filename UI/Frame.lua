local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local snapshots = ns.UI.snapshots

local COLORS = ns.Theme:Current()

local internal = UI.internal or {}
UI.internal = internal

local styleToggleButton = internal.styleToggleButton

-- Keep the whole ActionHouse window and all of its relative-level children
-- permanently above Blizzard's auction house (including rebuilt widgets).
local ROOT_FRAME_LEVEL = 1000
local ROOT_FRAME_STRATA = "FULLSCREEN_DIALOG"

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local function S(value)
    return ns.Fonts:Scale(value)
end

local setColor = ns.SetTextColor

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

function UI:CreateFrame()
    local blocker = CreateFrame("Frame", nil, UIParent)
    self.blocker = blocker
    blocker:SetAllPoints(UIParent)
    blocker:SetFrameStrata(ROOT_FRAME_STRATA)
    blocker:SetFrameLevel(ROOT_FRAME_LEVEL - 1)
    blocker:EnableMouse(true)
    blocker.bg = blocker:CreateTexture(nil, "BACKGROUND")
    blocker.bg:SetAllPoints()
    blocker.bg:SetColorTexture(COLORS.blockerBg[1], COLORS.blockerBg[2], COLORS.blockerBg[3], COLORS.blockerBg[4])
    blocker:SetScript("OnMouseDown", function()
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:FocusKeys()
        return true
    end)
    blocker:SetScript("OnMouseUp", function()
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:FocusKeys()
        return true
    end)
    blocker:Hide()

    local frame = CreateFrame("Frame", "ActionHouseVimFrame", UIParent)
    self.frame = frame
    frame.ProtectedClick = function(_, kind)
        self:HandleProtectedClick(kind)
    end
    frame:SetFrameLevel(ROOT_FRAME_LEVEL)
    frame:SetFrameStrata(ROOT_FRAME_STRATA)
    frame:SetSize(
        math.max(760, math.floor(UIParent:GetWidth() * 0.86)),
        math.max(520, math.floor(UIParent:GetHeight() * 0.82))
    )
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseDown", function()
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:FocusKeys()
    end)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelHoverTarget and self.wheelHoverTarget:IsShown() then
            return
        end
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:HandleZoomWheel(delta)
    end)
    frame:Hide()

    self.updateEvents = CreateFrame("Frame")
    self.updateEvents:SetScript("OnEvent", function(_, event, key, down)
        if event == "MODIFIER_STATE_CHANGED" and (key == "LSHIFT" or key == "RSHIFT") then
            local shift = down == 1 or down == true
            if self.frame and self.frame:IsShown() and self.state and not self.state.demo then
                self:UpdateShiftComparison(shift)
            elseif not shift and self.shiftCompareState then
                self:ClearShiftComparison()
                self.shiftCompareState = false
            end
            self:RefreshUpdateDriver()
        end
    end)
    pcall(self.updateEvents.RegisterEvent, self.updateEvents, "MODIFIER_STATE_CHANGED")

    local dbUI = ns.db and ns.db.ui
    if dbUI and dbUI.point then
        frame:ClearAllPoints()
        frame:SetPoint(dbUI.point, UIParent, dbUI.relPoint or dbUI.point, dbUI.x or 0, dbUI.y or 0)
    end

    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    frame.bg:SetColorTexture(COLORS.bg[1], COLORS.bg[2], COLORS.bg[3], COLORS.bg[4])

    frame.edgeTextures = {}
    local function edge(anchorA, anchorB, width, height)
        local tex = frame:CreateTexture(nil, "BORDER")
        tex:SetPoint(anchorA)
        tex:SetPoint(anchorB)
        if width then
            tex:SetWidth(width)
        end
        if height then
            tex:SetHeight(height)
        end
        tex:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
        frame.edgeTextures[#frame.edgeTextures + 1] = tex
        return tex
    end
    edge("TOPLEFT", "TOPRIGHT", nil, 1)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)

    local titleBar = CreateFrame("Frame", nil, frame)
    self.titleBar = titleBar
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:SetHeight(28)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:SavePosition()
        self:FocusKeys()
    end)

    titleBar.bg = titleBar:CreateTexture(nil, "BACKGROUND")
    titleBar.bg:SetAllPoints()
    titleBar.bg:SetColorTexture(COLORS.titleBg[1], COLORS.titleBg[2], COLORS.titleBg[3], COLORS.titleBg[4])

    titleBar.title = fs(titleBar, "GameFontNormalLarge")
    titleBar.title:SetPoint("LEFT", 12, 0)
    titleBar.title:SetText("ActionHouse")
    setColor(titleBar.title, COLORS.gold)

    titleBar.badge = fs(titleBar, "GameFontNormalSmall")
    titleBar.badge:SetPoint("LEFT", titleBar.title, "RIGHT", 12, 0)
    setColor(titleBar.badge, COLORS.dim)

    local exitButton = CreateFrame("Button", nil, titleBar)
    exitButton:SetSize(46, 20)
    exitButton:SetPoint("RIGHT", -8, 0)
    exitButton.text = fs(exitButton, "GameFontNormalSmall")
    exitButton.text:SetAllPoints()
    exitButton.text:SetText("Exit")
    exitButton.text:SetJustifyH("CENTER")
    setColor(exitButton.text, COLORS.dim)
    exitButton:SetScript("OnClick", function()
        self:Exit()
    end)
    exitButton:SetScript("OnEnter", function()
        setColor(exitButton.text, COLORS.red)
    end)
    exitButton:SetScript("OnLeave", function()
        setColor(exitButton.text, COLORS.dim)
    end)
    self.exitButton = exitButton
    self.closeButton = exitButton

    local backButton = CreateFrame("Button", nil, titleBar)
    backButton:SetSize(46, 20)
    backButton:SetPoint("RIGHT", exitButton, "LEFT", -4, 0)
    backButton.text = fs(backButton, "GameFontNormalSmall")
    backButton.text:SetAllPoints()
    backButton.text:SetText("Back")
    backButton.text:SetJustifyH("CENTER")
    setColor(backButton.text, COLORS.dim)
    backButton:SetScript("OnClick", function()
        self:GoBack()
    end)
    backButton:SetScript("OnEnter", function()
        setColor(backButton.text, COLORS.gold)
    end)
    backButton:SetScript("OnLeave", function()
        setColor(backButton.text, COLORS.dim)
    end)
    self.backButton = backButton

    titleBar.hint = fs(titleBar, "GameFontHighlightSmall")
    titleBar.hint:SetPoint("RIGHT", backButton, "LEFT", -12, 0)
    titleBar.hint:SetText("? help    :q quit")
    setColor(titleBar.hint, COLORS.dim)

    local tabBar = CreateFrame("Frame", nil, frame)
    self.tabBar = tabBar
    tabBar:SetPoint("TOPLEFT", 1, -29)
    tabBar:SetPoint("TOPRIGHT", -1, -29)
    tabBar:SetHeight(24)

    self.tabButtons = {}
    self:RefreshMainTabButtons()

    local pluginsButton = CreateFrame("Button", nil, tabBar)
    self.pluginsButton = pluginsButton
    pluginsButton:SetSize(78, 22)
    pluginsButton:SetPoint("RIGHT", -8, 0)
    pluginsButton.bg = pluginsButton:CreateTexture(nil, "BACKGROUND")
    pluginsButton.bg:SetAllPoints()
    pluginsButton.text = fs(pluginsButton, "GameFontNormalSmall")
    pluginsButton.text:SetAllPoints()
    pluginsButton.text:SetJustifyH("CENTER")
    pluginsButton.text:SetText("Plugins")
    setColor(pluginsButton.text, COLORS.dim)
    pluginsButton:SetScript("OnClick", function()
        self:OpenPlugins()
        self:FocusKeys()
    end)

    local settingsButton = CreateFrame("Button", nil, tabBar)
    self.settingsButton = settingsButton
    settingsButton:SetSize(78, 22)
    settingsButton:SetPoint("RIGHT", pluginsButton, "LEFT", -4, 0)
    settingsButton.bg = settingsButton:CreateTexture(nil, "BACKGROUND")
    settingsButton.bg:SetAllPoints()
    settingsButton.text = fs(settingsButton, "GameFontNormalSmall")
    settingsButton.text:SetAllPoints()
    settingsButton.text:SetJustifyH("CENTER")
    settingsButton.text:SetText("Settings")
    setColor(settingsButton.text, COLORS.dim)
    settingsButton:SetScript("OnClick", function()
        self:OpenSettings()
        self:FocusKeys()
    end)

    local searchBar = CreateFrame("Frame", nil, frame)
    self.searchBar = searchBar
    searchBar:SetPoint("TOPLEFT", 1, -53)
    searchBar:SetPoint("TOPRIGHT", -1, -53)
    searchBar:SetHeight(22)

    local function createViewTab(label)
        local button = CreateFrame("Button", nil, searchBar)
        button:SetSize(56, 18)
        button:EnableMouse(true)
        button.bg = button:CreateTexture(nil, "BACKGROUND")
        button.bg:SetAllPoints()
        button.text = fs(button, "GameFontNormalSmall")
        button.text:SetAllPoints()
        button.text:SetJustifyH("CENTER")
        button.text:SetText(label)
        setColor(button.text, COLORS.dim)
        return button
    end

    searchBar.resultsTab = createViewTab("Results")
    searchBar.resultsTab:SetPoint("LEFT", 8, 0)
    searchBar.resultsTab:SetScript("OnClick", function()
        self:CloseFilters()
        self:FocusKeys()
    end)

    searchBar.filtersTab = createViewTab("Filters")
    searchBar.filtersTab:SetPoint("LEFT", searchBar.resultsTab, "RIGHT", 4, 0)
    searchBar.filtersTab:SetScript("OnClick", function()
        self:OpenFilters()
        self:FocusKeys()
    end)

    searchBar.label = fs(searchBar, "GameFontNormalSmall")
    searchBar.label:SetPoint("LEFT", searchBar.filtersTab, "RIGHT", 10, 0)
    searchBar.label:SetText("SEARCH")
    setColor(searchBar.label, COLORS.dim)

    searchBar.query = fs(searchBar, "GameFontHighlightSmall")
    searchBar.query:SetPoint("LEFT", searchBar.label, "RIGHT", 10, 0)
    searchBar.query:SetPoint("RIGHT", searchBar, "RIGHT", -220, 0)
    searchBar.query:SetJustifyH("LEFT")
    searchBar.query:SetWordWrap(false)

    searchBar.stats = fs(searchBar, "GameFontHighlightSmall")
    searchBar.stats:SetPoint("RIGHT", -12, 0)
    searchBar.stats:SetWidth(210)
    searchBar.stats:SetJustifyH("RIGHT")
    setColor(searchBar.stats, COLORS.dim)

    local content = CreateFrame("Frame", nil, frame)
    self.content = content
    content:SetPoint("TOPLEFT", 10, -77)
    content:SetPoint("TOPRIGHT", -10, -77)
    content:SetPoint("BOTTOMLEFT", 10, 86)
    content:SetPoint("BOTTOMRIGHT", -10, 86)

    self.listArea = CreateFrame("Frame", nil, content)
    self.listArea:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    self.listArea:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)

    self.list = ns.UI.List:New(self.listArea, self.state)

    self.detail = fs(frame, "GameFontHighlightSmall")
    self.detail:SetPoint("BOTTOMLEFT", 12, 66)
    self.detail:SetPoint("BOTTOMRIGHT", -12, 66)
    self.detail:SetHeight(18)
    self.detail:SetJustifyH("LEFT")
    self.detail:SetWordWrap(false)
    setColor(self.detail, COLORS.text)

    self.message = fs(frame, "GameFontHighlightSmall")
    self.message:SetPoint("BOTTOMLEFT", 12, 46)
    self.message:SetPoint("BOTTOMRIGHT", -12, 46)
    self.message:SetHeight(18)
    self.message:SetJustifyH("LEFT")
    self.message:SetWordWrap(false)

    local status = CreateFrame("Frame", nil, frame)
    self.statusBar = status
    status:SetPoint("BOTTOMLEFT", 1, 1)
    status:SetPoint("BOTTOMRIGHT", -1, 1)
    status:SetHeight(22)
    status.bg = status:CreateTexture(nil, "BACKGROUND")
    status.bg:SetAllPoints()
    status.bg:SetColorTexture(COLORS.statusBg[1], COLORS.statusBg[2], COLORS.statusBg[3], COLORS.statusBg[4])

    status.left = fs(status, "GameFontHighlightSmall")
    status.left:SetPoint("LEFT", 10, 0)
    status.left:SetPoint("RIGHT", status, "RIGHT", -300, 0)
    status.left:SetJustifyH("LEFT")
    status.left:SetWordWrap(false)

    status.right = fs(status, "GameFontHighlightSmall")
    status.right:SetPoint("RIGHT", -10, 0)
    status.right:SetWidth(290)
    status.right:SetJustifyH("RIGHT")
    setColor(status.right, COLORS.text)

    self.prompt = ns.UI.Prompt:New(frame)
    self.help = ns.UI.Help:New(frame)
    self.categorySheet = ns.UI.CategorySheet and ns.UI.CategorySheet:New(frame)
    self.confirm = ns.UI.Confirm:New(frame)
    self.sellForm = ns.UI.SellForm:New(frame)
    self.themePicker = ns.UI.ThemePicker:New(frame)
    self.historyPanel = ns.UI.HistoryPanel and ns.UI.HistoryPanel:New(frame)
    self.board = ns.UI.Board and ns.UI.Board:New(frame)
    self.filtersPanel = ns.UI.Filters and ns.UI.Filters:New(self.content)
    if ns.UI.Panel then
        self.settingsPanel = ns.UI.Panel:New(frame, {
            kind = "settings",
            mode = "SETTINGS",
            defaultHint = "h/l pages  j/k rows  Enter edit  / find setting  wheel scroll/toggle  Esc close",
        })
        self.pluginsPanel = ns.UI.Panel:New(frame, {
            kind = "plugins",
            mode = "PLUGINS",
            emptyText = "No plugin pages are installed.",
            defaultHint = "h/l pages  j/k rows  Enter open  Esc close",
        })
    end
    self.tutorialPanel = ns.UI.TutorialPanel and ns.UI.TutorialPanel:New(frame)
    self:CreateThemeEffects(frame)
    self:CreateScanUI(frame)
    self:LayoutTextScale()

    frame:SetScript("OnShow", function()
        if self.blocker then
            self.blocker:Show()
        end
        if ns.Scan and self.SyncScanState then
            self:SyncScanState()
        end
        self:StartPeriodicSync()
        self:RefreshUpdateDriver()
        self:SyncGamepadCapture()
        self:FocusKeys()
    end)
    frame:SetScript("OnHide", function()
        if self.list and self.list.CancelMouseDrag then
            self.list:CancelMouseDrag()
        end
        self:StopPeriodicSync()
        if self.blocker then
            self.blocker:Hide()
        end
        self:RestoreBlizzardAuctionHouseMouse()
        self:HideScanOverlay()
        if self.categorySheet then
            self.categorySheet:HideSearchHint()
        end
        self:SetUpdateDriver(false)
        self:ReleaseKeys()
    end)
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

function UI:CanUse()
    local inCombat = _G.InCombatLockdown and _G.InCombatLockdown() or false
    if inCombat then
        ns:Notify("ActionHouse cannot open in combat.")
        return false
    end
    return true
end

function UI:ShowDemo(tab)
    self:Init()
    if self:BlockScanAction() then
        return
    end
    if not self:CanUse() then
        return
    end
    if ns.Tutorial and not ns.Tutorial:IsSettingUp() then
        ns.Tutorial:OnExternalDemo()
    end
    if ns.Auction and not self.state.demo then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = true
    self.state.live = false
    self.state.keytest = false
    self.state.paused = false
    if not tab or not self:TabAvailable(tab) then
        tab = "buy"
    end
    if not self.state:SetTab(tab) then
        self.state:SetTab("buy")
    end
    self.state.mode = "NORMAL"
    self:LoadRows()
    self.frame:Show()
    self:SetMessage("Demo mode: fixtures only. y/n confirmations work; right click rows for buy/post/cancel; no AH actions are sent.")
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
    self:ResetTutorialBaseline()
end

function UI:ShowReal(options)
    self:Init()
    if not self:CanUse() then
        return
    end
    if ns.Tutorial then
        ns.Tutorial:OnExternalDemo()
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = false
    self.state.live = true
    self.state.keytest = false
    self.state.paused = false
    self.state.mode = "NORMAL"
    if ns.Auction and not ns.Auction:IsActive() then
        ns.Auction:OnShow()
    end
    if ns.Sell and not ns.Sell:IsActive() then
        ns.Sell:OnShow()
    end
    if ns.Manage and not ns.Manage:IsActive() then
        ns.Manage:OnShow()
    end
    self.state.search = ""
    self.state.filter = ""
    self.state.sort.field = "price"
    self.state.sort.asc = true
    self.state:SetTab("buy")
    self:LoadRows(true)
    self.frame:Show()
    self:SuppressBlizzardAuctionHouse()
    if not options or options.favorites ~= false then
        ns.Auction:SearchFavorites()
    elseif #ns.Auction:GetRows() == 0 then
        self:SetMessage("Live Buy. Press / to search; right click a row to open or buy. :blizzard for the normal AH.")
    else
        self:SetMessage("Live Buy. Press / to search; Enter drills in; b bid; B buyout; right click opens or buys.")
    end
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
    self:ResetTutorialBaseline()
end

function UI:Toggle()
    if self:BlockScanAction() then
        return
    end
    if self:IsShown() then
        self:Hide()
        return
    end
    if not self:CanUse() then
        return
    end
    if ns.Compat:IsAuctionHouseOpen() then
        self:ShowDefaultView()
        self:MaybeShowTutorialWelcome()
    else
        self:ShowDemo("buy")
    end
end

function UI:StartKeytest()
    self:Init()
    if not self:CanUse() then
        return
    end
    if ns.Auction and not self.state.demo then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    self:HidePanels()
    self.state.demo = true
    self.state.live = false
    self.state.keytest = true
    self.state:SetTab("buy")
    self:LoadRows()
    self.state.mode = "NORMAL"
    self.keytestLog = {}
    self.frame:Show()
    self:SetMessage("Key test: press keys. Esc exits. The log is saved to ActionHouseDB.")
    self:Refresh()
    self:RefreshTabs()
    self:FocusKeys()
end

function UI:KeytestKey(token, raw)
    if token == "Esc" then
        self.state.keytest = false
        self:SetMessage("Key test ended. Last token: " .. tostring(token))
        self:Refresh()
        return true
    end

    self.keytestLog = self.keytestLog or {}
    local entry = string.format("%s => %s", tostring(raw or "?"), tostring(token or "?"))
    self.keytestLog[#self.keytestLog + 1] = entry
    if #self.keytestLog > 60 then
        table.remove(self.keytestLog, 1)
    end
    if ns.db then
        local copy = {}
        for index, value in ipairs(self.keytestLog) do
            copy[index] = value
        end
        ns.db.keytest = {
            at = time(),
            log = copy,
        }
    end
    self:SetMessage("Key test  raw: " .. tostring(raw) .. "   token: " .. tostring(token))
    return true
end

function UI:GetKeyFocusName()
    local focus = _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() or nil
    if not focus then
        return "none"
    end
    if focus.GetName then
        local ok, name = pcall(focus.GetName, focus)
        if ok and name then
            return name
        end
    end
    return "unnamed"
end

function UI:DemoPrimaryAction()
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    local action = "buyout"
    if self.state.tab == "sell" then
        action = "post"
    elseif self.state.tab == "owned" then
        action = "cancel"
    elseif self.state.tab == "buy" and row.kind == "commodity" then
        action = "buy"
    elseif self.state.tab == "bids" or row.buyout == 0 then
        action = "bid"
    end
    self:DemoAction(action, 1)
end

function UI:DemoAction(action, count)
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end

    count = math.max(1, tonumber(count) or 1)
    local name = row.name or "?"
    local text
    local detail

    if action == "buyout" then
        local price = row.buyout or 0
        if price <= 0 then
            self:SetMessage("That lot has no buyout; use b to bid.", true)
            return
        end
        text = string.format("Demo buyout: %s for %s?", name, ns.Money.FormatShort(price))
        detail = "Demo buyout confirmed: " .. name
    elseif action == "bid" then
        local price = row.bid or row.price or 0
        text = string.format("Demo bid: %s on %s?", ns.Money.FormatShort(price), name)
        detail = "Demo bid confirmed: " .. name
    elseif action == "buy" then
        local unit = row.price or 0
        text = string.format("Demo buy: %dx %s for %s?", count, name, ns.Money.FormatShort(unit * count))
        detail = string.format("Demo purchase confirmed: %dx %s", count, name)
    elseif action == "post" then
        text = string.format("Demo post: %s (deposit shown in the real form)?", name)
        detail = "Demo post confirmed: " .. name
    elseif action == "cancel" then
        text = string.format("Demo cancel: %s (cancel fee shown in the real view)?", name)
        detail = "Demo cancel confirmed: " .. name
    else
        text = string.format("Demo action %s on %s?", tostring(action), name)
        detail = "Demo action confirmed: " .. name
    end

    self.lastAction = { action = action, count = count }
    self:OpenConfirm(text, function()
        self:SetMessage(detail)
        self:Refresh()
    end, function()
        self:SetMessage("Demo action cancelled.")
        self:Refresh()
    end, nil, { action = action, source = "demo" })
end

function UI:DemoVisualAction(action)
    local selection = self.state:GetSelection()
    if #selection == 0 then
        self:SetMessage("Nothing selected.", true)
        return
    end
    local selected = #selection
    local label = action == "cancel" and "cancel" or (action == "buy" and "buy" or "post")
    local noun = action == "buy" and "lots" or (selected == 1 and "auction" or "auctions")
    local text = string.format("Demo %s: %d selected %s?", label, selected, noun)
    self.state:StopVisual()
    self:OpenConfirm(text, function()
        self:SetMessage(string.format("Demo %s confirmed for %d selected rows.", label, selected))
        self:Refresh()
    end, function()
        self:SetMessage("Demo visual action cancelled.")
        self:Refresh()
    end, nil, { action = action, visual = true, lots = selected, source = "demo" })
end

function UI:OnAuctionDataChanged(reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo then
        return
    end
    if self.state.tab == "buy" then
        self.state.live = true
        self.state:SetRows(self:ApplyValueLens(ns.Auction:GetRows()), reset ~= false)
        self:Refresh()
        return
    end
    if self:GetPluginTab(self.state.tab) then
        self:LoadRows(reset ~= false)
        self:Refresh()
    end
end

function UI:OnSellDataChanged(reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo or self.state.tab ~= "sell" then
        return
    end
    self.state.live = false
    self.state:SetRows(ns.Sell:GetRows(), reset ~= false)
    self:Refresh()
end

function UI:OnManageDataChanged(tab, reset)
    if not self.frame or not self:IsShown() then
        return
    end
    if self.state.demo or self.state.tab ~= tab then
        return
    end
    local rows = tab == "owned" and ns.Manage:GetOwnedRows() or ns.Manage:GetBidRows()
    self.state.live = false
    self.state:SetRows(rows, reset ~= false)
    self:Refresh()
end

function UI:ShowSellForm(form)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    if self.sellForm then
        self.sellForm:Show(form)
    end
end

function UI:HideSellForm()
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
        self:LoadRows(false)
        self:Refresh()
    end
end

function UI:Back()
    if self.sellForm and self.sellForm:IsShown() then
        self:HideSellForm()
        return
    end
    if self:IsLive() then
        ns.Auction:Back()
        return
    end
    self:SetMessage("Nothing to go back to.")
end

function UI:GoBack()
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(true)
        return
    end
    if self:IsScanLocked() or (self.state and self.state.mode ~= "NORMAL") then
        ns.Keymap:OnKey("Esc", "ESCAPE", false)
        self:FocusKeys()
        return
    end
    self:Back()
    self:FocusKeys()
end

function UI:Exit()
    self:CloseAH()
end

function UI:RefreshAll()
    if self:BlockScanAction() then
        return
    end
    if self.state.demo then
        self:LoadRows(true)
        self:Refresh()
        return
    end
    if self.state.tab == "buy" then
        ns.Auction:Refresh()
    elseif self.state.tab == "sell" then
        ns.Sell:RefreshBags()
        self:SetMessage("Refreshing bags.")
    elseif self.state.tab == "owned" then
        if type(ns.Manage.RefreshOwnedMarket) == "function" then
            ns.Manage:RefreshOwnedMarket()
        end
        ns.Manage:RefreshOwned()
    elseif self.state.tab == "bids" then
        ns.Manage:RefreshBids()
    elseif self:GetPluginTab(self.state.tab) then
        self:LoadRows(false)
        self:Refresh()
        self:SetMessage("Refreshed " .. self:TabLabel(self.state.tab) .. ".")
    end
end

function UI:RequestMore()
    if self:BlockScanAction() then
        return
    end
    if self.state.tab == "buy" and not self.state.demo then
        ns.Auction:RequestMore()
        return
    end
    self:SetMessage("Load more is only available on live Buy results.")
end

function UI:BidSelected(amount)
    if self.state.tab == "bids" and not self.state.demo then
        self:ConfirmRaiseBid(self.state:GetSelected(), amount)
        return
    end
    if not self:IsLive() then
        self:SetMessage("Bids are only wired for live Buy results.", true)
        return
    end
    local row = self.state:GetSelected()
    if not row or row.view ~= "item" then
        self:SetMessage("Select an item auction to bid.", true)
        return
    end
    self:ConfirmBid(row, amount)
end

function UI:BuySelected(quantity)
    if not self:IsLive() then
        self:SetMessage("Buying is only wired for live Buy results.", true)
        return
    end
    if ns.Auction:IsItemBuyoutActive() then
        self:SetMessage("A bulk buyout is in progress.", true)
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    if row.view == "commodity" then
        if quantity and quantity > 0 then
            ns.Auction:StartCommodityPurchase(quantity)
        else
            self:PromptCommodityQuantity(row, quantity)
        end
    elseif row.view == "item" then
        if (row.buyout or 0) > 0 then
            self:PromptItemQuantity(row, nil, quantity)
        else
            self:ConfirmBid(row)
        end
    elseif row.view == "browse" then
        ns.Auction:OpenItem(row)
    end
end

function UI:RepeatLast(count)
    if not self.state.demo then
        if ns.Actions then
            ns.Actions:Repeat(count)
        end
        return
    end
    if not self.lastAction then
        self:SetMessage("No action to repeat.")
        return
    end
    self:DemoAction(self.lastAction.action, self.lastAction.count)
end

function UI:RequestClose()
    if self:BlockScanAction() then
        return
    end
    if self:ShownPanel() then
        self:HidePanels()
        return
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide()
        return
    end
    if self.confirm and self.confirm:IsShown() then
        self.confirm:Resolve(false)
        return
    end
    if self.help and self.help:IsShown() then
        self.help:Hide()
        return
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
        return
    end
    if self.tutorialPanel and self.tutorialPanel:IsHubShown() then
        if ns.Tutorial then
            ns.Tutorial:CloseHub()
        end
        return
    end
    self:CloseAH()
end

function UI:CloseAH()
    local wasReal = not self.state.demo
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    if wasReal then
        ns.Compat:CloseAuctionHouse()
    end
end

function UI:Hide()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:RestoreBlizzardAuctionHouseMouse()
    if ns.Auction and ns.Auction.ownCancel and ns.Auction.AbortOwnCancel then
        ns.Auction:AbortOwnCancel(nil)
    end
    if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
        ns.Manage:AbortCancelJob(nil, false)
    end
    if ns.ProtectedActions then
        ns.ProtectedActions:ClearCancel()
        if ns.ProtectedActions.ClearBuyout then
            ns.ProtectedActions:ClearBuyout()
        end
        if ns.ProtectedActions.ClearBid then
            ns.ProtectedActions:ClearBid()
        end
    end
    if self.list and self.list.CancelMouseDrag then
        self.list:CancelMouseDrag()
    end
    if ns.Tutorial then
        ns.Tutorial:OnUIHidden()
    end
    self:HideScanOverlay()
    self:ClearShiftComparison()
    self.hoverUpgrade = nil
    self.hoverUpgradeRow = nil
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if not self.state.demo and ns.Auction then
        ns.Auction:CancelCommodityPurchase(true)
        ns.Auction:CancelItemBuyout(true)
    end
    if ns.Actions and ns.Actions.OnUIHidden then
        ns.Actions:OnUIHidden()
    end
    if self.prompt then
        self.prompt:Close(false)
    end
    if self.confirm then
        self.confirm:Close()
    end
    if self.help then
        self.help:Hide()
    end
    if self.categorySheet then
        self.categorySheet:HideSearchHint()
    end
    if self.themePicker then
        self.themePicker:Hide()
    end
    self:HidePanels()
    if self.filtersPanel then
        self.filtersPanel:Hide(true)
    end
    if self.board and self.board:IsShown() then
        self.board.frame:Hide()
        self.board.busy = false
        self.board.previousMode = nil
    end
    self:ReleaseKeys()
    if self.frame then
        self.frame:Hide()
    end
    if self.state then
        self.state.mode = "NORMAL"
        self.state:ClearTransient()
        self.state:StopVisual()
    end
    if self.statusBar then
        self:UpdateStatus()
    end
end

function UI:ShowBlizzard()
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    ns:Print("Returned to the normal auction house UI. Use /ahv or :live to bring ActionHouse back.")
end

local function marketUnavailableMessage()
    if ns.Market and type(ns.Market.Provider) == "function" and not ns.Market:Provider() then
        return "ActionHouse: Auctionator plugin addon is not enabled."
    end
    return "Auctionator is not installed or not loaded."
end

function UI:ShowAuctionator()
    if not ns.Market or not ns.Market:Available() then
        self:SetMessage(marketUnavailableMessage(), true)
        return false
    end
    if self.state.demo then
        self:SetMessage("Auctionator is unavailable in demo mode.", true)
        return false
    end
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    ns:Print("Switched to Auctionator's auction house UI. Use /ahv or :live to return.")
    return true
end

function UI:ShowAuctionatorSearch(terms, exact)
    if not ns.Market or not ns.Market:Available() then
        self:SetMessage(marketUnavailableMessage(), true)
        return false
    end
    if self.state.demo then
        self:SetMessage("Auctionator is unavailable in demo mode.", true)
        return false
    end
    if not ns.Compat:IsAuctionHouseOpen() then
        self:SetMessage("Open the auction house first.", true)
        return false
    end
    if type(terms) == "string" then
        terms = { terms }
    end
    local cleaned = {}
    for _, term in ipairs(terms or {}) do
        term = ns.Compat.Trim(term)
        if term ~= "" then
            cleaned[#cleaned + 1] = term
        end
    end
    if #cleaned == 0 then
        self:SetMessage("No item selected to search in Auctionator.", true)
        return false
    end
    local label = table.concat(cleaned, ", ")
    self:Hide()
    self:RestoreBlizzardAuctionHouseMouse()
    ns.Compat:RevealBlizzard()
    local ok, err = ns.Market:MultiSearch(cleaned, exact)
    if ok then
        ns:Print("Opened in Auctionator: " .. label .. ". Use /ahv or :live to return.")
    else
        ns:Print("Auctionator search failed: " .. tostring(err or "unknown error") .. ". Use /ahv or :live to return.")
    end
    return ok
end

function UI:OnCombat(disabled)
    if not self.frame then
        return
    end
    self.state.paused = disabled
    if ns.Tutorial then
        ns.Tutorial:OnCombat(disabled)
    end
    if disabled then
        self:ReleaseKeys()
        self:SetMessage("Combat detected: keyboard capture paused.", true)
    else
        self:SetMessage("Combat ended: keyboard capture resumed.")
        if self.frame:IsShown() then
            self:FocusKeys()
        end
    end
    self:UpdateStatus()
end

function UI:OnAuctionHouseShow()
    self:Init()
    if ns.Compat then
        ns.Compat.ahOpen = true
    end
    if ns.Memory and type(ns.Memory.CancelScheduledGC) == "function" then
        ns.Memory:CancelScheduledGC()
    end
    if ns.Market then
        ns.Market:Init()
    end
    if ns.Scan and type(ns.Scan.OnAuctionHouseShow) == "function" then
        ns.Scan:OnAuctionHouseShow()
    end
    if ns.Auction then
        ns.Auction:OnShow()
    end
    if ns.Sell then
        ns.Sell:OnShow()
    end
    if ns.Manage then
        ns.Manage:OnShow()
    end
    if ns.db and ns.db.autoShow then
        self:ShowReal()
        self:MaybeShowTutorialWelcome()
    end
    if ns.Scan and type(ns.Scan.ScheduleAutoStart) == "function" then
        ns.Scan:ScheduleAutoStart()
    end
    if ns.Scan and type(ns.Scan.CheckPeriodic) == "function" then
        ns.Scan:CheckPeriodic()
    end
    if ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "auction_house_show", { open = true })
    end
end

function UI:OnAuctionHouseClosed()
    if ns.Compat then
        ns.Compat.ahOpen = false
    end
    self:RestoreBlizzardAuctionHouseMouse()
    if not self.frame then
        return
    end
    if ns.Scan and type(ns.Scan.OnAuctionHouseClosed) == "function" then
        ns.Scan:OnAuctionHouseClosed()
        self:SyncScanState()
    end
    if ns.Auction then
        ns.Auction:OnClose()
    end
    if ns.Sell then
        ns.Sell:OnClose()
    end
    if ns.Manage then
        ns.Manage:OnClose()
    end
    if ns.Market and type(ns.Market.Invalidate) == "function" then
        ns.Market:Invalidate(false)
    end
    if ns.ItemIndex and type(ns.ItemIndex.ClearSessionCache) == "function" then
        ns.ItemIndex:ClearSessionCache()
    end
    if ns.Value and type(ns.Value.ClearCache) == "function" then
        ns.Value:ClearCache()
    end
    snapshots.resetCaches()
    self.itemInfoRefreshToken = (self.itemInfoRefreshToken or 0) + 1
    if self.log then
        self.log = {}
    end
    if self.state and not self.state.demo then
        self.state:SetRows({}, true)
    end
    if self.frame:IsShown() and not self.state.demo then
        self:Hide()
    end
    if ns.Memory and type(ns.Memory.OnAuctionHouseClosed) == "function" then
        ns.Memory:OnAuctionHouseClosed()
    end
    if ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "auction_house_closed", { open = false })
    end
end

function UI:OnMoney()
    if self.frame and self.frame:IsShown() then
        self:UpdateStatus()
    end
end
