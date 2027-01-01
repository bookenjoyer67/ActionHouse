local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local COLORS = ns.Theme:Current()

-- Keep the whole ActionHouse window and all of its relative-level children
-- permanently above Blizzard's auction house (including rebuilt widgets).
local ROOT_FRAME_LEVEL = 1000
local ROOT_FRAME_STRATA = "FULLSCREEN_DIALOG"

local THEME_GAGS = {
    ["flash-bang"] = "flash",
    sap = "sap",
    murloc = "murloc",
}

local SCAN_SPINNER = { "|", "/", "-", "\\" }
local SCAN_BAR_WIDTH = 420
local buttonStyleCache = setmetatable({}, { __mode = "k" })

local DETAIL_FIELDS = {
    "name",
    "level",
    "qty",
    "kind",
    "price",
    "buyout",
    "seller",
    "status",
    "marketDetail",
    "view",
    "bag",
    "slot",
    "available",
    "cancelCost",
    "bidder",
    "minBid",
    "specFullText",
    "upgradeText",
    "reqLevel",
    "cost",
    "sell",
    "valueDetail",
    "itemID",
    "itemLink",
    "itemKey",
}

local dealUniverseBaseCache = nil
local dealUniverseSnapshotCache = nil
local buyRowsSnapshotCache = nil
local itemMetaSnapshotCache = nil

local MODE_COLORS = {
    NORMAL = COLORS.text,
    VISUAL = COLORS.purple,
    INSERT = COLORS.green,
    SELLFORM = COLORS.green,
    CONFIRM = COLORS.gold,
    HELP = COLORS.green,
    THEME = COLORS.gold,
    HISTORY = COLORS.gold,
    BOARD = COLORS.gold,
    FILTERS = COLORS.gold,
    SETTINGS = COLORS.gold,
    PLUGINS = COLORS.gold,
    TUTORIAL = COLORS.gold,
}

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local function S(value)
    return ns.Fonts:Scale(value)
end

local setColor = ns.SetTextColor

local function styleToggleButton(button, active)
    if not button or not button.bg or not button.text then
        return
    end
    local bg = active and COLORS.tabActiveBg or COLORS.tabInactiveBg
    local textColor = active and COLORS.gold or COLORS.dim
    local cache = buttonStyleCache[button]
    if not cache then
        cache = {}
        buttonStyleCache[button] = cache
    end
    if
        cache.active ~= active
        or cache[1] ~= bg[1]
        or cache[2] ~= bg[2]
        or cache[3] ~= bg[3]
        or cache[4] ~= bg[4]
        or cache.tr ~= textColor[1]
        or cache.tg ~= textColor[2]
        or cache.tb ~= textColor[3]
    then
        button.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4])
        setColor(button.text, textColor)
        cache.active = active
        cache[1], cache[2], cache[3], cache[4] = bg[1], bg[2], bg[3], bg[4]
        cache.tr, cache.tg, cache.tb = textColor[1], textColor[2], textColor[3]
    end
end

local scanNow = ns.Compat.Now

local function formatElapsed(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local minutes = math.floor(seconds / 60)
    local remainder = seconds % 60
    if minutes >= 60 then
        return string.format("%d:%02d:%02d", math.floor(minutes / 60), minutes % 60, remainder)
    end
    return string.format("%d:%02d", minutes, remainder)
end

local function safeMoney()
    local ok, money = pcall(GetMoney)
    if ok and type(money) == "number" then
        return money
    end
    return 0
end

local function combatBlocksSuppression(ui)
    if ui and ui.state and ui.state.paused then
        return true
    end
    local lockdown = rawget(_G, "InCombatLockdown")
    if type(lockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(lockdown)
    if not ok then
        return false
    end
    local compareOk, result = pcall(function()
        return value == true
    end)
    return compareOk and result == true
end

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

function UI:CreateScanUI(frame)
    local shield = CreateFrame("Frame", "ActionHouseScanShield", UIParent)
    shield:SetAllPoints(UIParent)
    shield:SetFrameStrata(ROOT_FRAME_STRATA)
    shield:SetFrameLevel(frame:GetFrameLevel() + 130)
    shield:EnableMouse(true)
    shield:SetScript("OnMouseDown", function()
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self:FocusKeys()
    end)
    shield:Hide()
    self.scanShield = shield

    local overlay = CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel(frame:GetFrameLevel() + 120)
    overlay:EnableMouse(true)
    overlay:Hide()
    self.scanOverlay = overlay

    overlay.dim = overlay:CreateTexture(nil, "BACKGROUND")
    overlay.dim:SetAllPoints()
    overlay.dim:SetColorTexture(COLORS.blockerBg[1], COLORS.blockerBg[2], COLORS.blockerBg[3], 0.9)

    local panel = CreateFrame("Frame", nil, overlay)
    panel:SetSize(560, 244)
    panel:SetPoint("CENTER", overlay, "CENTER", 0, 0)
    panel:SetFrameLevel(overlay:GetFrameLevel() + 1)
    panel:EnableMouse(true)
    overlay.panel = panel

    panel.bg = panel:CreateTexture(nil, "BACKGROUND")
    panel.bg:SetAllPoints()
    panel.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    panel.borderTop = panel:CreateTexture(nil, "BORDER")
    panel.borderTop:SetPoint("TOPLEFT")
    panel.borderTop:SetPoint("TOPRIGHT")
    panel.borderTop:SetHeight(1)
    panel.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    panel.borderBottom = panel:CreateTexture(nil, "BORDER")
    panel.borderBottom:SetPoint("BOTTOMLEFT")
    panel.borderBottom:SetPoint("BOTTOMRIGHT")
    panel.borderBottom:SetHeight(1)
    panel.borderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    overlay.spinner = fs(panel, "GameFontNormalLarge")
    overlay.spinner:SetPoint("TOPLEFT", 24, -22)
    overlay.spinner:SetWidth(22)
    setColor(overlay.spinner, COLORS.gold)

    overlay.title = fs(panel, "GameFontNormalLarge")
    overlay.title:SetPoint("LEFT", overlay.spinner, "RIGHT", 6, 0)
    overlay.title:SetText("Scanning auction house")
    setColor(overlay.title, COLORS.gold)

    overlay.kind = fs(panel, "GameFontHighlightSmall")
    overlay.kind:SetPoint("TOPLEFT", 24, -58)
    setColor(overlay.kind, COLORS.dim)

    overlay.percent = fs(panel, "GameFontNormal")
    overlay.percent:SetPoint("TOPRIGHT", -24, -54)
    overlay.percent:SetJustifyH("RIGHT")
    setColor(overlay.percent, COLORS.text)

    overlay.barBg = panel:CreateTexture(nil, "ARTWORK")
    overlay.barBg:SetPoint("TOPLEFT", 24, -90)
    overlay.barBg:SetSize(SCAN_BAR_WIDTH, 14)
    overlay.barBg:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], 0.55)

    overlay.barFill = panel:CreateTexture(nil, "OVERLAY")
    overlay.barFill:SetHeight(14)
    overlay.barFill:SetWidth(2)
    overlay.barFill:SetPoint("LEFT", overlay.barBg, "LEFT", 0, 0)
    overlay.barFill:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 1)

    overlay.elapsed = fs(panel, "GameFontHighlightSmall")
    overlay.elapsed:SetPoint("TOPLEFT", 24, -116)
    setColor(overlay.elapsed, COLORS.dim)

    overlay.lockNote = fs(panel, "GameFontHighlightSmall")
    overlay.lockNote:SetPoint("BOTTOMLEFT", 24, 50)
    overlay.lockNote:SetText("Auction actions are blocked so they cannot interfere with the scan.")
    setColor(overlay.lockNote, COLORS.text)

    overlay.hint = fs(panel, "GameFontNormalSmall")
    overlay.hint:SetPoint("BOTTOMLEFT", 24, 24)
    overlay.hint:SetText("Esc: unlock controls (the scan keeps running)")
    setColor(overlay.hint, COLORS.gold)
end

function UI:LayoutTextScale()
    if not self.frame then
        return
    end

    if self.titleBar then
        self.titleBar:SetHeight(S(28))
        if self.titleBar.title then
            self.titleBar.title:ClearAllPoints()
            self.titleBar.title:SetPoint("LEFT", S(12), 0)
        end
        if self.titleBar.badge then
            self.titleBar.badge:ClearAllPoints()
            self.titleBar.badge:SetPoint("LEFT", self.titleBar.title, "RIGHT", S(12), 0)
        end
        if self.exitButton then
            self.exitButton:SetSize(S(46), S(20))
            self.exitButton:ClearAllPoints()
            self.exitButton:SetPoint("RIGHT", -S(8), 0)
        end
        if self.backButton then
            self.backButton:SetSize(S(46), S(20))
            self.backButton:ClearAllPoints()
            self.backButton:SetPoint("RIGHT", self.exitButton, "LEFT", -S(4), 0)
        end
        if self.titleBar.hint then
            self.titleBar.hint:ClearAllPoints()
            self.titleBar.hint:SetPoint("RIGHT", self.backButton or self.titleBar, "LEFT", -S(12), 0)
        end
    end

    if self.tabBar then
        local tabTop = -(1 + S(28))
        self.tabBar:ClearAllPoints()
        self.tabBar:SetPoint("TOPLEFT", 1, tabTop)
        self.tabBar:SetPoint("TOPRIGHT", -1, tabTop)
        self.tabBar:SetHeight(S(24))
        self:RefreshMainTabButtons()
    end

    if self.searchBar then
        local searchTop = -(1 + S(28) + S(24))
        self.searchBar:ClearAllPoints()
        self.searchBar:SetPoint("TOPLEFT", 1, searchTop)
        self.searchBar:SetPoint("TOPRIGHT", -1, searchTop)
        self.searchBar:SetHeight(S(22))
        if self.searchBar.resultsTab then
            self.searchBar.resultsTab:ClearAllPoints()
            self.searchBar.resultsTab:SetPoint("LEFT", S(8), 0)
            self.searchBar.resultsTab:SetSize(S(56), S(18))
            self.searchBar.filtersTab:ClearAllPoints()
            self.searchBar.filtersTab:SetPoint("LEFT", self.searchBar.resultsTab, "RIGHT", S(4), 0)
            self.searchBar.filtersTab:SetSize(S(56), S(18))
        end
        self.searchBar.label:ClearAllPoints()
        if self.searchBar.filtersTab then
            self.searchBar.label:SetPoint("LEFT", self.searchBar.filtersTab, "RIGHT", S(10), 0)
        else
            self.searchBar.label:SetPoint("LEFT", S(12), 0)
        end
        self.searchBar.query:ClearAllPoints()
        self.searchBar.query:SetPoint("LEFT", self.searchBar.label, "RIGHT", S(10), 0)
        self.searchBar.query:SetPoint("RIGHT", self.searchBar, "RIGHT", -S(220), 0)
        self.searchBar.stats:ClearAllPoints()
        self.searchBar.stats:SetPoint("RIGHT", -S(12), 0)
        self.searchBar.stats:SetWidth(S(210))
    end

    if self.tutorialPanel and self.tutorialPanel.Layout then
        self.tutorialPanel:Layout()
    end
    if self.content then
        local insetTop = S(225)
        if self.tutorialPanel and self.tutorialPanel.GetContentInset then
            insetTop = self.tutorialPanel:GetContentInset()
        end
        local frameHeight = self.frame and self.frame.GetHeight and self.frame:GetHeight() or 0
        if self.tutorialInset and frameHeight > 0 then
            local maxInset = math.max(S(77), frameHeight - S(86) - S(30))
            insetTop = math.min(insetTop, maxInset)
        end
        local contentTop = self.tutorialInset and -insetTop or -S(77)
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", S(10), contentTop)
        self.content:SetPoint("TOPRIGHT", -S(10), contentTop)
        self.content:SetPoint("BOTTOMLEFT", S(10), S(86))
        self.content:SetPoint("BOTTOMRIGHT", -S(10), S(86))
    end

    if self.detail then
        self.detail:ClearAllPoints()
        self.detail:SetPoint("BOTTOMLEFT", S(12), S(66))
        self.detail:SetPoint("BOTTOMRIGHT", -S(12), S(66))
        self.detail:SetHeight(S(18))
    end
    if self.message then
        self.message:ClearAllPoints()
        self.message:SetPoint("BOTTOMLEFT", S(12), S(46))
        self.message:SetPoint("BOTTOMRIGHT", -S(12), S(46))
        self.message:SetHeight(S(18))
    end
    if self.statusBar then
        self.statusBar:ClearAllPoints()
        self.statusBar:SetPoint("BOTTOMLEFT", 1, 1)
        self.statusBar:SetPoint("BOTTOMRIGHT", -1, 1)
        self.statusBar:SetHeight(S(22))
        self.statusBar.left:ClearAllPoints()
        self.statusBar.left:SetPoint("LEFT", S(10), 0)
        self.statusBar.left:SetPoint("RIGHT", self.statusBar, "RIGHT", -S(300), 0)
        self.statusBar.right:ClearAllPoints()
        self.statusBar.right:SetPoint("RIGHT", -S(10), 0)
        self.statusBar.right:SetWidth(S(290))
    end

    if self.listHeader and self.listArea then
        self.listHeader:Layout()
        self.listArea:ClearAllPoints()
        self.listArea:SetPoint("TOPLEFT", self.listHeader, "BOTTOMLEFT", 0, -S(2))
        self.listArea:SetPoint("BOTTOMRIGHT", self.content, "BOTTOMRIGHT", 0, 0)
    end
    if self.list and self.list.LayoutForTextScale then
        self.list:LayoutForTextScale()
    end

    if self.prompt and self.prompt.frame then
        self.prompt.frame:ClearAllPoints()
        self.prompt.frame:SetPoint("BOTTOMLEFT", S(10), S(46))
        self.prompt.frame:SetPoint("BOTTOMRIGHT", -S(10), S(46))
        self.prompt:Layout()
    end
    if self.help and self.help.Layout then
        self.help:Layout()
    end
    if self.confirm and self.confirm.Layout then
        self.confirm:Layout()
    end
    if self.sellForm and self.sellForm.Layout then
        self.sellForm:Layout()
    end
    if self.themePicker and self.themePicker.Layout then
        self.themePicker:Layout()
    end
    if self.historyPanel and self.historyPanel.Layout then
        self.historyPanel:Layout()
    end
    if self.filtersPanel and self.filtersPanel.Layout then
        self.filtersPanel:Layout()
        if self.filtersPanel:IsShown() then
            self.filtersPanel:Render()
        end
    end
    if self.board and self.board:IsShown() then
        self.board:Render()
    end
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel and panel:IsShown() then
            panel:Layout()
            panel:Render()
        end
    end

    local overlay = self.scanOverlay
    if overlay and overlay.panel then
        local frameWidth = self.frame.GetWidth and self.frame:GetWidth() or 0
        local panelWidth = S(560)
        if frameWidth and frameWidth > 0 then
            panelWidth = math.min(panelWidth, math.max(S(300), frameWidth - S(20)))
        end
        overlay.panel:SetSize(panelWidth, S(244))
        overlay.spinner:ClearAllPoints()
        overlay.spinner:SetPoint("TOPLEFT", S(24), -S(22))
        overlay.spinner:SetWidth(S(22))
        overlay.title:ClearAllPoints()
        overlay.title:SetPoint("LEFT", overlay.spinner, "RIGHT", S(6), 0)
        overlay.kind:ClearAllPoints()
        overlay.kind:SetPoint("TOPLEFT", S(24), -S(58))
        overlay.percent:ClearAllPoints()
        overlay.percent:SetPoint("TOPRIGHT", -S(24), -S(54))
        overlay.barBg:ClearAllPoints()
        overlay.barBg:SetPoint("TOPLEFT", S(24), -S(90))
        local barWidth = math.max(S(80), math.min(S(SCAN_BAR_WIDTH), panelWidth - S(48)))
        self.scanBarWidth = barWidth
        self.scanBarIndicatorWidth = math.min(barWidth, S(96))
        overlay.barBg:SetSize(barWidth, S(14))
        overlay.barFill:SetHeight(S(14))
        overlay.elapsed:ClearAllPoints()
        overlay.elapsed:SetPoint("TOPLEFT", S(24), -S(116))
        overlay.lockNote:ClearAllPoints()
        overlay.lockNote:SetPoint("BOTTOMLEFT", S(24), S(50))
        overlay.hint:ClearAllPoints()
        overlay.hint:SetPoint("BOTTOMLEFT", S(24), S(24))
    end
end

function UI:PrepareScanLock()
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(false)
    end
    if self.confirm and self.confirm:IsShown() then
        self.confirm:Close()
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
    end
    if self.historyPanel and self.historyPanel:IsShown() then
        self.historyPanel:Hide()
    end
    if self.board and self.board:IsShown() then
        self.board.frame:Hide()
        self.board.busy = false
        self.board.previousMode = nil
    end
    if self.filtersPanel then
        self.filtersPanel:Hide(true)
    end
    if ns.Actions and ns.Actions.CancelBackground then
        ns.Actions:CancelBackground()
    end
    if self.help and self.help:IsShown() then
        self.help:Hide()
    end
    if self.categorySheet then
        self.categorySheet:HideSearchHint()
    end
    self.state.mode = "NORMAL"
    self.state:ClearTransient()
    self.state:StopVisual()
    self.scanAnimTime = 0
end

function UI:EnsureScanLockFocus()
    if not self.frame or not self.frame:IsShown() or not self.state or self.state.paused then
        return
    end
    if not self.catcher then
        return
    end
    self:SyncGamepadCapture()
    local focus = _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() or nil
    if focus == self.catcher then
        return
    end
    local function apply()
        if not self.frame or not self.frame:IsShown() or not self.state or self.state.paused then
            return
        end
        if not self.catcher or not self:IsScanLocked() then
            return
        end
        self.catcher:SetFocus()
        if self.catcher.SetPropagateKeyboardInput then
            self.catcher:SetPropagateKeyboardInput(false)
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, apply)
    else
        apply()
    end
end

function UI:IsScanLocked()
    if not self.frame or not self.frame:IsShown() or not self.state or self.state.demo then
        return false
    end
    if not ns.Scan or type(ns.Scan.Poll) ~= "function" then
        return false
    end
    ns.Scan:Poll()
    if not ns.Scan:IsRunning() then
        return false
    end
    local revision = ns.Scan:GetRevision()
    local snapshot
    if self.scanSnapshot and self.scanRevision == revision then
        snapshot = self.scanSnapshot
    else
        snapshot = ns.Scan:GetSnapshot()
        self.scanRevision = revision
        self.scanSnapshot = snapshot
    end
    return snapshot.running and snapshot.session ~= self.scanDismissedSession
end

function UI:BlockScanAction()
    if not self:IsScanLocked() then
        return false
    end
    if not self.scanOverlay or not self.scanOverlay:IsShown() then
        self:SyncScanState()
    end
    return true
end

function UI:HideScanOverlay()
    if self.scanOverlay then
        self.scanOverlay:Hide()
    end
    if self.scanShield then
        self.scanShield:Hide()
    end
    self:RefreshUpdateDriver()
end

function UI:DismissScanLock()
    local snapshot = ns.Scan and ns.Scan:GetSnapshot()
    if not snapshot or not snapshot.running then
        self:HideScanOverlay()
        return false
    end
    self.scanDismissedSession = snapshot.session
    self:HideScanOverlay()
    self.state.mode = "NORMAL"
    self:SetMessage("Controls unlocked. Auctionator scan continues in the background.")
    self:UpdateStatus()
    self:FocusKeys()
    return true
end

function UI:UpdateScanOverlay(elapsed)
    local overlay = self.scanOverlay
    if not overlay or not overlay:IsShown() or not ns.Scan then
        return
    end
    local snapshot = self.scanSnapshot
    if not snapshot or not snapshot.running then
        return
    end
    local cache = self.scanOverlayCache
    if not cache then
        cache = {}
        self.scanOverlayCache = cache
    end
    self.scanAnimTime = (self.scanAnimTime or 0) + (elapsed or 0)
    local frameIndex = math.floor(self.scanAnimTime * 8) % #SCAN_SPINNER + 1
    local spinnerText = SCAN_SPINNER[frameIndex]
    if cache.spinner ~= spinnerText then
        cache.spinner = spinnerText
        overlay.spinner:SetText(spinnerText)
    end
    local kindText = snapshot.kindLabel or "Scan"
    if cache.kind ~= kindText then
        cache.kind = kindText
        overlay.kind:SetText(kindText)
    end

    local totalWidth = self.scanBarWidth or S(SCAN_BAR_WIDTH)
    local fillMode
    local fillWidth
    local fillX
    local percentText
    if snapshot.hasProgress then
        local fraction = math.max(0, math.min(1, tonumber(snapshot.progress) or 0))
        fillMode = "progress"
        fillX = 0
        fillWidth = math.max(2, math.floor(totalWidth * fraction + 0.5))
        percentText = string.format("%d%%", math.floor(fraction * 100 + 0.5))
    else
        local indicatorWidth = self.scanBarIndicatorWidth or S(96)
        local travel = math.max(1, totalWidth - indicatorWidth)
        fillMode = "indicator"
        fillX = math.floor(((self.scanAnimTime * 0.42) % 1) * travel)
        fillWidth = indicatorWidth
        percentText = "Waiting for scan data..."
    end
    if cache.fillMode ~= fillMode or cache.fillX ~= fillX then
        cache.fillMode = fillMode
        cache.fillX = fillX
        overlay.barFill:ClearAllPoints()
        overlay.barFill:SetPoint("LEFT", overlay.barBg, "LEFT", fillX, 0)
    end
    if cache.fillWidth ~= fillWidth then
        cache.fillWidth = fillWidth
        overlay.barFill:SetWidth(fillWidth)
    end
    if cache.percent ~= percentText then
        cache.percent = percentText
        overlay.percent:SetText(percentText)
    end

    local now = scanNow()
    local elapsedSeconds = now - (snapshot.startedAt or now)
    local elapsedText = formatElapsed(elapsedSeconds) .. " elapsed"
    if cache.elapsed ~= elapsedText then
        cache.elapsed = elapsedText
        overlay.elapsed:SetText(elapsedText)
    end
end

function UI:SyncScanState()
    if not self.frame or not self.scanOverlay then
        return
    end
    if self.scanSyncing then
        return
    end
    self.scanSyncing = true

    local wasRunning = self.scanSnapshot and self.scanSnapshot.running and true or false
    local snapshot
    if ns.Scan and type(ns.Scan.Poll) == "function" then
        ns.Scan:Poll()
        if ns.Scan:IsRunning() then
            local revision = ns.Scan:GetRevision()
            if self.scanSnapshot and self.scanRevision == revision then
                snapshot = self.scanSnapshot
            else
                snapshot = ns.Scan:GetSnapshot()
                self.scanRevision = revision
            end
        else
            self.scanRevision = nil
        end
    end
    local running = snapshot and snapshot.running and not self.state.demo
    local locked = running and snapshot.session ~= self.scanDismissedSession
    if locked then
        if self.scanLockSession ~= snapshot.session then
            self.scanLockSession = snapshot.session
            self:PrepareScanLock()
            self:SetMessage("Scan running. Actions are locked; press Esc to unlock while the scan continues.")
        end
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
        self.scanSnapshot = snapshot
        self.scanOverlay:Show()
        self.scanShield:Show()
        self:EnsureScanLockFocus()
        self:UpdateScanOverlay(0)
    else
        self:HideScanOverlay()
        if not running then
            self.scanLockSession = nil
        end
        self.scanSnapshot = snapshot
    end
    self:RefreshUpdateDriver()
    self.scanSyncing = false
    if running or wasRunning then
        self:UpdateStatus()
    end
end

function UI:CreateKeyCatcher()
    local catcher = CreateFrame("EditBox", "ActionHouseKeyCatcher", UIParent)
    self.catcher = catcher
    catcher:SetSize(1, 1)
    catcher:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    catcher:SetAutoFocus(false)
    catcher:SetAlpha(0)
    catcher:SetText("")
    catcher:EnableMouse(false)
    catcher:SetMaxLetters(1)
    catcher:Show()
    if catcher.EnableKeyboard then
        catcher:EnableKeyboard(true)
    end
    if ns.Gamepad then
        ns.Gamepad:Init()
        ns.Gamepad:Attach(catcher)
    end

    catcher.__heldKeys = {}
    catcher:SetScript("OnKeyDown", function(self, key)
        if ns.Gamepad then
            ns.Gamepad:SetActive(false)
        end
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
        local repeated = self.__heldKeys[key] == true
        self.__heldKeys[key] = true
        if key ~= "TAB" and key ~= "ENTER" and key ~= "ESCAPE" and key ~= "NUMPADENTER" then
            local token = ns.Keys.FromEvent(key)
            local consumed = ns.Keymap:OnKey(token, key, repeated)
            if not consumed and self.SetPropagateKeyboardInput then
                self:SetPropagateKeyboardInput(true)
            end
        end
        self:SetText("")
    end)
    catcher:SetScript("OnKeyUp", function(self, key)
        if self.__heldKeys then
            self.__heldKeys[key] = nil
        end
    end)
    catcher:SetScript("OnChar", function(self)
        self:SetText("")
    end)
    catcher:SetScript("OnEditFocusGained", function(self)
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
    end)
    catcher:SetScript("OnTabPressed", function(self)
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
        local shift = _G.IsShiftKeyDown and _G.IsShiftKeyDown() or false
        local token = shift and "S-Tab" or "Tab"
        ns.Keymap:OnKey(token, "TAB")
    end)
    catcher:SetScript("OnEnterPressed", function(self)
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
        ns.Keymap:OnKey("Enter", "ENTER")
        if ns.UI then
            ns.UI:FocusKeys()
        end
    end)
    catcher:SetScript("OnEscapePressed", function(self)
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
        if ns.Keymap then
            ns.Keymap:OnKey("Esc", "ESCAPE")
        end
        if ns.UI then
            ns.UI:FocusKeys()
        end
        if self.SetPropagateKeyboardInput then
            self:SetPropagateKeyboardInput(false)
        end
    end)
end

function UI:SavePosition()
    if not ns.db or not self.frame then
        return
    end
    local point, _, relPoint, x, y = self.frame:GetPoint(1)
    ns.db.ui = {
        point = point,
        relPoint = relPoint,
        x = x,
        y = y,
    }
end

function UI:SetTextScale(percent)
    local applied = ns.Fonts:SetPercent(percent, true)
    if not applied then
        return nil
    end
    self:LayoutTextScale()
    if self.list and self.state then
        self.list:Refresh()
    end
    if self.prompt and self.prompt:IsShown() and self.prompt.RefreshSuggestion then
        self.prompt:RefreshSuggestion()
    end
    if self.help and self.help:IsShown() and self.help.Render then
        self.help:Render()
    end
    if self.categorySheet and self.categorySheet.RefreshSearchHint then
        self.categorySheet:RefreshSearchHint()
    end
    if self.themePicker and self.themePicker:IsShown() and self.themePicker.Render then
        self.themePicker:Render()
    end
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel and panel:IsShown() then
            panel:Layout()
            panel:Render()
        end
    end
    if self.historyPanel and self.historyPanel:IsShown() and self.historyPanel.Render then
        self.historyPanel:Render()
    end
    if self.sellForm and self.sellForm:IsShown() and self.sellForm.form and self.sellForm.Render then
        self.sellForm:Render()
    end
    self:SetMessage(string.format("Text size: %d%%", applied))
    return applied
end

function UI:AdjustTextScale(delta)
    local target = ns.Fonts:GetPercent() + (delta or 0) * ns.Fonts.STEP
    target = math.max(ns.Fonts.MIN, math.min(ns.Fonts.MAX, target))
    return self:SetTextScale(target)
end

function UI:HandleZoomWheel(delta)
    local isControl = rawget(_G, "IsControlKeyDown")
    local down = false
    if type(isControl) == "function" then
        local ok, value = pcall(isControl)
        if ok then
            local testOk, isDown = pcall(function()
                return value == true
            end)
            if testOk and isDown then
                down = true
            end
        end
    end
    if not down then
        return false
    end
    local wheel = tonumber(delta) or 0
    if wheel ~= 0 then
        self:AdjustTextScale(wheel > 0 and 1 or -1)
    end
    return true
end

function UI:IsShown()
    return self.frame and self.frame:IsShown()
end

function UI:RefreshInputHints()
    if self.confirm and self.confirm.RefreshInputHint then
        self.confirm:RefreshInputHint()
    end
end

function UI:IsLive()
    return ns.Auction ~= nil and not self.state.demo and self.state.tab == "buy"
end

function UI:ConfirmRequired()
    local mode = ns.db and ns.db.confirm or "always"
    return mode ~= "off"
end

function UI:IsPromptOpen()
    return self.prompt and self.prompt:IsShown()
end

function UI:HasFocus()
    local focus = _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() or nil
    return focus == self.catcher or (self.prompt and self.prompt:HasFocus())
end

function UI:RestoreInputFocus()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    if self.prompt and self.prompt:IsShown() then
        if self.prompt.FocusInput then
            self.prompt:FocusInput()
        end
        return
    end
    if self.catcher and not self.state.paused then
        self.catcher:SetFocus()
        if self.catcher.SetPropagateKeyboardInput then
            self.catcher:SetPropagateKeyboardInput(false)
        end
    end
    self:FocusKeys()
end

function UI:BindKeyFocus(frame)
    if not frame or rawget(frame, "__ahKeyFocusBound") then
        return frame
    end
    frame.__ahKeyFocusBound = true
    local function restore()
        if ns.UI and ns.UI.RestoreInputFocus then
            ns.UI:RestoreInputFocus()
        end
    end
    local function stopRepeat()
        if ns.Gamepad then
            ns.Gamepad:StopRepeat()
        end
    end
    local function clearMiddleClick()
        if ns.UI then
            ns.UI.middleClickConsumed = nil
            ns.UI.middleClickToken = nil
        end
    end
    if frame.HookScript then
        frame:HookScript("OnMouseDown", function(_, button)
            stopRepeat()
            restore()
            if
                ns.Keys
                and ns.Keys.IsMiddleClick
                and ns.Keys.IsMiddleClick(button)
                and frame ~= ns.UI.blocker
                and ns.Keymap
                and ns.Keymap.OnKey
                and not ns.UI.middleClickConsumed
            then
                -- Mouse events can reach a child frame and its ancestors for
                -- one physical click. Consume middle-click once per click
                -- lifecycle, without relying on GetMouseFocus or timestamps.
                ns.UI.middleClickConsumed = true
                local token = {}
                ns.UI.middleClickToken = token
                if ns.UI.list and ns.UI.list.CancelMouseDrag then
                    ns.UI.list:CancelMouseDrag()
                end
                ns.Keymap:OnKey("Backspace", "MIDDLE")
                local function release()
                    if ns.UI.middleClickToken == token then
                        clearMiddleClick()
                    end
                end
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, release)
                else
                    release()
                end
            end
        end)
        frame:HookScript("OnMouseUp", function()
            restore()
            clearMiddleClick()
        end)
        frame:HookScript("OnMouseWheel", stopRepeat)
        frame:HookScript("OnEnter", stopRepeat)
        frame:HookScript("OnLeave", stopRepeat)
        local objectType = frame.GetObjectType and frame:GetObjectType() or nil
        if objectType == "Button" then
            frame:HookScript("OnClick", restore)
        end
    end
    return frame
end

function UI:BindKeyFocusTree(frame)
    if not frame then
        return
    end
    self:BindKeyFocus(frame)
    if frame.GetChildren then
        local ok, children = pcall(frame.GetChildren, frame)
        if ok and type(children) == "table" then
            for _, child in ipairs(children) do
                self:BindKeyFocusTree(child)
            end
        end
    end
end

function UI:SyncGamepadCapture()
    if not ns.Gamepad or not self.frame or not self.frame:IsShown() then
        return
    end
    if self.state and self.state.paused then
        return
    end
    if self.catcher then
        ns.Gamepad:SetFrameEnabled(self.catcher, true)
    end
    if self.prompt and self.prompt:IsShown() and self.prompt.edit then
        ns.Gamepad:SetFrameEnabled(self.prompt.edit, true)
    end
    if
        self.filtersPanel
        and self.filtersPanel.IsEditingText
        and self.filtersPanel:IsEditingText()
        and self.filtersPanel.editorBox
    then
        ns.Gamepad:SetFrameEnabled(self.filtersPanel.editorBox, true)
    end
    if self.settingsPanel and self.settingsPanel.EditingPage then
        local page = self.settingsPanel:EditingPage()
        if page and page.IsEditingText and page:IsEditingText() and page.editorBox then
            ns.Gamepad:SetFrameEnabled(page.editorBox, true)
        end
    end
end

function UI:FocusKeys()
    if not self.frame or not self.frame:IsShown() or self.state.paused then
        return
    end
    self:SyncGamepadCapture()
    if self.prompt and self.prompt:IsShown() then
        return
    end
    if self.filtersPanel and self.filtersPanel.IsEditingText and self.filtersPanel:IsEditingText() then
        return
    end
    if self.settingsPanel and self.settingsPanel.EditingPage and self.settingsPanel:EditingPage() then
        return
    end
    if not self.catcher then
        return
    end
    local function focus()
        if self.frame and self.frame:IsShown() and not self.state.paused and self.catcher then
            if not (self.prompt and self.prompt:IsShown()) then
                self.catcher:SetFocus()
                if self.catcher.SetPropagateKeyboardInput then
                    self.catcher:SetPropagateKeyboardInput(false)
                end
            end
        end
    end
    C_Timer.After(0, focus)
    C_Timer.After(0.25, focus)
    C_Timer.After(0.6, focus)
end

function UI:ReleaseKeys()
    if ns.Gamepad then
        if ns.Gamepad.ReleaseAll then
            ns.Gamepad:ReleaseAll()
        else
            ns.Gamepad:StopRepeat()
            ns.Gamepad:SetActive(false)
        end
    end
    if self.catcher then
        self.catcher:ClearFocus()
        if self.catcher.SetPropagateKeyboardInput then
            self.catcher:SetPropagateKeyboardInput(true)
        end
    end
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

local function copySimpleTable(source)
    if type(source) ~= "table" then
        return nil
    end
    local copy = {}
    for key, value in pairs(source) do
        if type(value) ~= "table" and type(value) ~= "function" then
            copy[key] = value
        end
    end
    return copy
end

local function currentHistoryRevision()
    local History = ns.History
    return History and type(History.Revision) == "function" and History:Revision() or 0
end

local function currentHistoryBucket()
    local History = ns.History
    return History and type(History.Now) == "function" and math.floor((tonumber(History:Now()) or 0) / 60) or 0
end

local function currentMarketRevision()
    local Market = ns.Market
    return Market and type(Market.Revision) == "function" and Market:Revision() or 0
end

local function currentItemMetaRevision()
    local Auction = ns.Auction
    return Auction and type(Auction.ItemMetaRevision) == "function" and Auction:ItemMetaRevision() or 0
end

local function currentBuyRowsRevision()
    local Auction = ns.Auction
    return Auction and type(Auction.RowsRevision) == "function" and Auction:RowsRevision() or 0
end

function UI:SnapshotRevisions()
    local Market = ns.Market
    local provider = Market and type(Market.Provider) == "function" and Market:Provider() or nil
    return {
        history = currentHistoryRevision(),
        market = currentMarketRevision(),
        marketProvider = provider and tostring(provider) or "none",
        buyRows = currentBuyRowsRevision(),
        itemMeta = currentItemMetaRevision(),
        nowBucket = currentHistoryBucket(),
    }
end

function UI:NoteItemInfoReceived(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return
    end
    local base = dealUniverseBaseCache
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

local function cachedItemMeta(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return nil
    end
    local Auction = ns.Auction
    if not Auction or type(Auction.GetItemMeta) ~= "function" then
        return nil
    end
    local revision = currentItemMetaRevision()
    local cache = itemMetaSnapshotCache
    if not cache or cache.key ~= revision then
        cache = { key = revision, byID = {} }
        itemMetaSnapshotCache = cache
    end
    local value = cache.byID[itemID]
    if value ~= nil then
        return value == false and nil or value
    end
    local meta = Auction:GetItemMeta(itemID)
    cache.byID[itemID] = meta or false
    cache.key = currentItemMetaRevision()
    return meta
end

local BROWSE_SNAPSHOT_FIELDS = {
    "name",
    "itemID",
    "itemLink",
    "quality",
    "icon",
    "level",
    "qty",
    "quantity",
    "price",
    "buyout",
    "bid",
    "minBid",
    "time",
    "timeValue",
    "kind",
    "view",
    "status",
    "seller",
}

local function buyRowsSnapshotKey(source)
    return table.concat({
        tostring(source),
        tostring(currentBuyRowsRevision()),
        tostring(currentHistoryRevision()),
        tostring(currentMarketRevision()),
        tostring(currentItemMetaRevision()),
        tostring(currentHistoryBucket()),
    }, "|")
end

local function buildBuyRowsTemplate(source)
    local result = {}
    for _, row in ipairs(source) do
        if type(row) == "table" then
            local copy = {}
            for _, field in ipairs(BROWSE_SNAPSHOT_FIELDS) do
                copy[field] = row[field]
            end
            if type(row.itemKey) == "table" then
                copy.itemKey = copySimpleTable(row.itemKey)
            end
            copy.unitPrice = ns.Value and type(ns.Value.PriceForRow) == "function"
                    and ns.Value:PriceForRow(row)
                or tonumber(row.price)
                or tonumber(row.buyout)
                or 0
            if row.view == "item" and tonumber(row.buyout) and tonumber(row.buyout) > 0 then
                copy.unitPrice = tonumber(row.buyout)
            end
            local meta = cachedItemMeta(row.itemID)
            copy.vendorPrice = tonumber(meta and meta.vendorPrice) or 0
            local compare = ns.Value and type(ns.Value.Compare) == "function" and ns.Value:Compare(row) or nil
            if compare then
                copy.value = {
                    key = compare.key,
                    typical = compare.typical,
                    pct = compare.pct,
                    rounded = compare.rounded,
                    count = compare.count,
                    span = compare.span,
                    auctionatorCount = compare.auctionatorCount,
                }
                copy.valuePct = compare.pct
                copy.valueText = compare.label
            end
            result[#result + 1] = copy
        end
    end
    return result
end

local function getBuyRowsTemplate()
    local source = ns.Auction and type(ns.Auction.GetRows) == "function" and ns.Auction:GetRows() or {}
    local key = buyRowsSnapshotKey(source)
    local cached = buyRowsSnapshotCache
    if cached and cached.source == source and cached.key == key then
        return cached.rows, cached.key
    end
    local rows = buildBuyRowsTemplate(source)
    local finalKey = buyRowsSnapshotKey(source)
    buyRowsSnapshotCache = { source = source, key = finalKey, rows = rows }
    return rows, finalKey
end

local function copyBuyRowsSnapshotRow(source)
    local copy = {}
    for key, value in pairs(source) do
        if key == "itemKey" or key == "value" then
            copy[key] = copySimpleTable(value)
        else
            copy[key] = value
        end
    end
    return copy
end

function UI:GetBuyRowsSnapshot()
    local template = getBuyRowsTemplate()
    local result = {}
    for index, row in ipairs(template) do
        result[index] = copyBuyRowsSnapshotRow(row)
    end
    return result
end

local function summarySnapshot(summary)
    if not summary then
        return nil
    end
    local points = summary.points or {}
    local first = points[1]
    local last = points[#points]
    return {
        current = summary.current,
        median = summary.median,
        min = summary.min,
        max = summary.max,
        average = summary.average,
        count = summary.count,
        trend = summary.trend,
        slopePct = summary.slopePct,
        changePct = summary.changePct,
        volatility = summary.volatility,
        firstTime = first and first.t or nil,
        lastTime = last and last.t or nil,
        lastQty = last and last.qty or nil,
        firstPrice = first and first.min or nil,
        lastPrice = last and last.min or nil,
    }
end

local function summarizeSamples(samples, windowSeconds, now)
    if type(samples) ~= "table" or #samples == 0 then
        return nil
    end
    local summary = ns.History:SummarizeSamples(samples, {
        windowSeconds = windowSeconds,
        field = "min",
        now = now,
    })
    return summarySnapshot(summary)
end

local function auctionatorSamples(entries, now)
    local samples = {}
    for _, entry in ipairs(entries or {}) do
        local dayStart = tonumber(entry.dayStart)
        local price = tonumber(entry.min or entry.minSeen)
        if dayStart and price and price > 0 then
            local stamp = dayStart + 43200
            if stamp > now then
                stamp = now
            end
            samples[#samples + 1] = {
                t = stamp,
                min = price,
                market = price,
                qty = tonumber(entry.qty) or 0,
                count = 1,
                src = "auctionator",
            }
        end
    end
    table.sort(samples, function(left, right)
        return left.t < right.t
    end)
    return samples
end

local function auctionatorQuote(itemID, itemKey, dbKey)
    if not ns.Market or type(ns.Market.Price) ~= "function" or not ns.Market:Available() then
        return nil
    end
    local info = ns.Market:Price(itemID, {
        itemKey = itemKey,
        dbKey = dbKey,
    })
    if type(info) ~= "table" or not tonumber(info.price) then
        return nil
    end
    local ageDays = tonumber(info.age)
    return {
        price = tonumber(info.price),
        age = ageDays and ageDays * 86400 or 0,
        source = "auctionator",
        timestamp = nil,
    }
end

local function historyEntryFor(key, record, now)
    if not record then
        return nil
    end
    local itemID = tonumber(record.itemID)
    if not itemID then
        return nil
    end
    local recentSummary = ns.History:SummarizeKey(key, 7 * 86400, "min")
    local thirtySummary = ns.History:SummarizeKey(key, 30 * 86400, "min")
    local recent = summarySnapshot(recentSummary)
    local thirty = summarySnapshot(thirtySummary)
    if not recent and not thirty then
        return nil
    end
    local series = ns.History:SeriesForKey(key, 0, "min")
    local last = series[#series]
    local quote = auctionatorQuote(itemID, record.itemKey or nil, nil)
    if not quote and last then
        quote = {
            price = tonumber(last.min) or tonumber(last.market),
            qty = tonumber(last.qty) or 0,
            age = math.max(0, now - (tonumber(last.t) or now)),
            source = "history",
            timestamp = tonumber(last.t) or now,
        }
    end
    return {
        name = record.name or ("Item " .. tostring(itemID)),
        itemID = itemID,
        itemKey = copySimpleTable(record.itemKey),
        itemLink = nil,
        quality = nil,
        icon = nil,
        level = 0,
        kind = "item",
        status = "active",
        seller = "",
        vendorPrice = 0,
        quote = quote,
        history = {
            recent = recent,
            thirty = thirty,
            thirtyTypical = thirty and thirty.median or nil,
        },
    }
end

local function resetDealEntryMeta(entry, baseName)
    entry.name = baseName or entry.name
    entry.itemLink = nil
    entry.quality = nil
    entry.icon = nil
    entry.level = 0
    entry.itemType = nil
    entry.itemSubType = nil
    entry.equipLoc = nil
    entry.classID = nil
    entry.subclassID = nil
    entry.vendorPrice = 0
end

local function applyDealEntryMeta(entry, meta, baseName)
    if not meta then
        resetDealEntryMeta(entry, baseName)
        return
    end
    entry.name = meta.name or baseName or entry.name
    entry.itemLink = meta.link
    entry.quality = meta.quality or 1
    entry.icon = meta.icon
    entry.level = tonumber(meta.itemLevel) or 0
    entry.itemType = meta.itemType
    entry.itemSubType = meta.itemSubType
    entry.equipLoc = meta.equipLoc
    entry.classID = meta.classID
    entry.subclassID = meta.subclassID
    entry.vendorPrice = tonumber(meta.vendorPrice) or 0
end

local function syncDealUniverseBaseMeta(base)
    local revision = currentItemMetaRevision()
    if base.metaRevision == revision then
        return
    end
    local missingMeta = {}
    for index, entry in ipairs(base.list) do
        local itemID = tonumber(entry.itemID)
        local meta = cachedItemMeta(itemID)
        applyDealEntryMeta(entry, meta, base.names[index])
        if itemID and not meta then
            missingMeta[itemID] = true
        end
    end
    base.missingMeta = missingMeta
    base.metaRevision = currentItemMetaRevision()
end

local function getDealUniverseBase()
    local History = ns.History
    local Market = ns.Market
    if not History then
        return {
            key = "no-history",
            list = {},
            keys = {},
            names = {},
            missingMeta = {},
            metaRevision = currentItemMetaRevision(),
        }
    end
    local store = History:EnsureDB()
    local provider = Market and type(Market.Provider) == "function" and Market:Provider() or nil
    local marketRevision = Market and type(Market.Revision) == "function" and Market:Revision() or 0
    local cacheKey = string.format(
        "%s|%s|%s|%s",
        tostring(store),
        tostring(History:Revision()),
        tostring(provider),
        tostring(marketRevision)
    )
    local cached = dealUniverseBaseCache
    if cached and cached.key == cacheKey then
        syncDealUniverseBaseMeta(cached)
        return cached
    end
    local now = History:Now()
    local map = {}
    if store and type(store.items) == "table" then
        for key in pairs(store.items) do
            local record = History:GetRecordByKey(key)
            local entry = historyEntryFor(key, record, now)
            if entry then
                map[key] = entry
            end
        end
    end
    if Market and type(Market.AllHistoryKeys) == "function" and Market:Available() then
        for _, info in ipairs(Market:AllHistoryKeys(true) or {}) do
            local itemID = tonumber(info and info.itemID)
            if itemID then
                local dbKey = type(info.dbKey) == "string" and info.dbKey or nil
                local itemKey
                local levelID, level = tostring(dbKey or ""):match("^g:(%d+):(%d+)")
                if levelID then
                    itemKey = {
                        itemID = tonumber(levelID) or itemID,
                        itemLevel = tonumber(level) or 0,
                        itemSuffix = 0,
                        battlePetSpeciesID = 0,
                    }
                end
                local key = History:KeyFor(itemID, itemKey) or tostring(itemID)
                if not map[key] then
                    local entries = Market:History(itemID, { dbKey = dbKey, itemKey = itemKey })
                    local samples = auctionatorSamples(entries, now)
                    local recent = summarizeSamples(samples, 7 * 86400, now)
                    local thirty = summarizeSamples(samples, 30 * 86400, now)
                    if recent or thirty then
                        local last = samples[#samples]
                        local quote = auctionatorQuote(itemID, itemKey, dbKey)
                        if not quote and last then
                            quote = {
                                price = tonumber(last.min) or tonumber(last.market),
                                qty = tonumber(last.qty) or 0,
                                age = math.max(0, now - (tonumber(last.t) or now)),
                                source = "history",
                                timestamp = tonumber(last.t) or now,
                            }
                        end
                        map[key] = {
                            name = "Item " .. tostring(itemID),
                            itemID = itemID,
                            itemKey = itemKey,
                            itemLink = nil,
                            quality = nil,
                            icon = nil,
                            level = 0,
                            kind = "item",
                            status = "active",
                            seller = "",
                            vendorPrice = 0,
                            quote = quote,
                            history = {
                                recent = recent,
                                thirty = thirty,
                                thirtyTypical = thirty and thirty.median or nil,
                            },
                        }
                    end
                end
            end
        end
    end
    local list = {}
    local keys = {}
    local names = {}
    local index = 0
    for key, entry in pairs(map) do
        index = index + 1
        list[index] = entry
        keys[index] = key
        names[index] = entry.name
    end
    cached = {
        key = cacheKey,
        list = list,
        keys = keys,
        names = names,
        missingMeta = {},
        metaRevision = nil,
    }
    dealUniverseBaseCache = cached
    syncDealUniverseBaseMeta(cached)
    return cached
end

local function copyDealUniverseEntry(source)
    local entry = {}
    for key, value in pairs(source) do
        if key == "itemKey" then
            entry.itemKey = copySimpleTable(value)
        elseif key ~= "quote" and key ~= "history" then
            entry[key] = value
        end
    end
    entry.quote = copySimpleTable(source.quote)
    if source.history then
        entry.history = {
            recent = copySimpleTable(source.history.recent),
            thirty = copySimpleTable(source.history.thirty),
            thirtyTypical = source.history.thirtyTypical,
        }
    end
    return entry
end

local function shallowCopyDealEntry(source)
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

local function setDealEntryBuyQuote(entry, row, now)
    entry.quote = {
        price = tonumber(row.unitPrice) or 0,
        qty = tonumber(row.qty or row.quantity) or 0,
        source = "buy",
        age = 0,
        timestamp = now,
    }
end

local function createLiveDealEntry(row, rowMeta, now)
    local entry = {
        name = (rowMeta and rowMeta.name) or row.name,
        itemID = row.itemID,
        itemKey = copySimpleTable(row.itemKey),
        itemLink = row.itemLink,
        quality = row.quality,
        icon = row.icon,
        level = rowMeta and tonumber(rowMeta.itemLevel) and tonumber(rowMeta.itemLevel) > 0
                and tonumber(rowMeta.itemLevel)
            or row.level,
        itemType = rowMeta and rowMeta.itemType or nil,
        itemSubType = rowMeta and rowMeta.itemSubType or nil,
        equipLoc = rowMeta and rowMeta.equipLoc or nil,
        classID = rowMeta and rowMeta.classID or nil,
        subclassID = rowMeta and rowMeta.subclassID or nil,
        kind = row.kind,
        status = row.status,
        seller = row.seller,
        vendorPrice = tonumber(row.vendorPrice) or 0,
        history = nil,
    }
    setDealEntryBuyQuote(entry, row, now)
    return entry
end

local function updateLiveDealEntry(entry, row, rowMeta, now)
    entry.name = (rowMeta and rowMeta.name) or row.name or entry.name
    entry.itemKey = copySimpleTable(row.itemKey) or entry.itemKey
    entry.itemLink = row.itemLink or entry.itemLink
    entry.quality = row.quality or entry.quality
    entry.icon = row.icon or entry.icon
    if rowMeta and tonumber(rowMeta.itemLevel) and tonumber(rowMeta.itemLevel) > 0 then
        entry.level = tonumber(rowMeta.itemLevel)
    else
        entry.level = row.level or entry.level
    end
    entry.kind = row.kind or entry.kind
    entry.status = row.status or entry.status
    entry.seller = row.seller or entry.seller
    if tonumber(row.vendorPrice) and tonumber(row.vendorPrice) > 0 then
        entry.vendorPrice = tonumber(row.vendorPrice)
    end
    setDealEntryBuyQuote(entry, row, now)
    return entry
end

local function buildDealUniverseSnapshotTemplate()
    local History = ns.History
    local now = History and type(History.Now) == "function" and History:Now() or 0
    local base = getDealUniverseBase()
    local live, liveKey = getBuyRowsTemplate()
    local cacheKey = tostring(base.key) .. "|" .. tostring(base.metaRevision) .. "|" .. tostring(liveKey)
    local cached = dealUniverseSnapshotCache
    if cached and cached.key == cacheKey then
        return cached.list
    end
    local liveByKey = {}
    local liveOrder = {}
    if History then
        for _, row in ipairs(live) do
            if row.itemID then
                local key = type(History.KeyFor) == "function" and History:KeyFor(row.itemID, row.itemKey)
                    or tostring(row.itemID)
                local group = liveByKey[key]
                if not group then
                    group = {}
                    liveByKey[key] = group
                    liveOrder[#liveOrder + 1] = key
                end
                group[#group + 1] = row
            end
        end
    end
    local result = {}
    local matched = {}
    for index, entry in ipairs(base.list) do
        local key = base.keys[index]
        local group = liveByKey[key]
        if group then
            local derived = shallowCopyDealEntry(entry)
            for _, row in ipairs(group) do
                updateLiveDealEntry(derived, row, cachedItemMeta(tonumber(row.itemID)), now)
            end
            result[index] = derived
            matched[key] = true
        else
            result[index] = entry
        end
    end
    for _, key in ipairs(liveOrder) do
        if not matched[key] then
            local group = liveByKey[key]
            local first = group[1]
            local entry = createLiveDealEntry(first, cachedItemMeta(tonumber(first.itemID)), now)
            for groupIndex = 2, #group do
                local row = group[groupIndex]
                updateLiveDealEntry(entry, row, cachedItemMeta(tonumber(row.itemID)), now)
            end
            result[#result + 1] = entry
        end
    end
    dealUniverseSnapshotCache = { key = cacheKey, list = result }
    return result
end

function UI:GetDealUniverseView()
    return buildDealUniverseSnapshotTemplate()
end

function UI:GetDealUniverseSnapshot()
    local template = buildDealUniverseSnapshotTemplate()
    local result = {}
    for index, entry in ipairs(template) do
        result[index] = copyDealUniverseEntry(entry)
    end
    return result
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

function UI:SetTutorialInset(active)
    active = active == true
    if self.tutorialInset == active and not active then
        return
    end
    local changed = self.tutorialInset ~= active
    self.tutorialInset = active
    if self.content then
        local insetTop = S(225)
        if self.tutorialPanel and self.tutorialPanel.GetContentInset then
            insetTop = self.tutorialPanel:GetContentInset()
        end
        local frameHeight = self.frame and self.frame.GetHeight and self.frame:GetHeight() or 0
        if active and frameHeight > 0 then
            local maxInset = math.max(S(77), frameHeight - S(86) - S(30))
            insetTop = math.min(insetTop, maxInset)
        end
        local top = active and -insetTop or -S(77)
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", S(10), top)
        self.content:SetPoint("TOPRIGHT", -S(10), top)
        self.content:SetPoint("BOTTOMLEFT", S(10), S(86))
        self.content:SetPoint("BOTTOMRIGHT", -S(10), S(86))
    end
    if self.frame and self.frame:IsShown() and self.state and self.list then
        self:Refresh()
        if changed then
            self.tutorialLayoutSeq = (self.tutorialLayoutSeq or 0) + 1
            local seq = self.tutorialLayoutSeq
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if self.tutorialLayoutSeq ~= seq then
                        return
                    end
                    if self.frame and self.frame:IsShown() and self.state and self.list then
                        self:Refresh()
                    end
                end)
            end
        end
    end
end

function UI:SyncTutorialView()
    if not self.state then
        return
    end
    local current = {
        tab = self.state.tab,
        cursor = self.state.cursor,
        visual = self.state.visualAnchor ~= nil,
    }
    local previous = self.tutorialView
    self.tutorialView = current
    if not previous or not ns.Tutorial then
        return
    end
    if previous.tab ~= current.tab then
        ns.Tutorial:Notify("tab_changed", { tab = current.tab, previous = previous.tab })
    elseif previous.cursor ~= current.cursor then
        ns.Tutorial:Notify("cursor_moved", {
            cursor = current.cursor,
            previous = previous.cursor,
            delta = current.cursor - previous.cursor,
            tab = current.tab,
            visual = current.visual,
        })
    end
    if previous.visual ~= current.visual then
        ns.Tutorial:Notify(current.visual and "visual_started" or "visual_stopped", { tab = current.tab })
    end
end

function UI:ResetTutorialBaseline()
    self.tutorialView = nil
    if self.state then
        self.tutorialView = {
            tab = self.state.tab,
            cursor = self.state.cursor,
            visual = self.state.visualAnchor ~= nil,
        }
    end
end

function UI:ShowTutorialCoach(view)
    if self.tutorialPanel then
        self.tutorialPanel:ShowCoach(view)
    end
end

function UI:HideTutorialCoach()
    if self.tutorialPanel then
        self.tutorialPanel:HideCoach()
    end
end

function UI:ShowTutorialHub(view)
    if self.tutorialPanel then
        self.tutorialPanel:ShowHub(view)
    end
end

function UI:HideTutorialHub()
    if self.tutorialPanel then
        self.tutorialPanel:HideHub()
    end
end

function UI:HideTutorialAll()
    if self.tutorialPanel then
        self.tutorialPanel:HideAll()
    end
end

function UI:CaptureTutorialOrigin()
    local ahOpen = ns.Compat:IsAuctionHouseOpen() and true or false
    return {
        shown = self:IsShown(),
        demo = self.state.demo == true,
        live = self.state.live == true and self.state.demo ~= true,
        ahOpen = ahOpen,
        tab = self.state.tab,
        search = self.state.search or "",
        filter = self.state.filter or "",
        sort = { field = self.state.sort.field, asc = self.state.sort.asc },
        cursor = self.state.cursor,
        top = self.state.top,
    }
end

function UI:EnterTutorialDemo(tab)
    if not self:CanUse() then
        return false, "ActionHouse cannot open in combat."
    end
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(false)
    end
    if self.confirm and self.confirm:IsShown() then
        self.confirm:Close()
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
    end
    if self.historyPanel and self.historyPanel:IsShown() then
        self.historyPanel:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    if self.help and self.help:IsShown() then
        self.help:Hide()
    end
    self.state.search = ""
    self.state.filter = ""
    self.state.sort.field = "price"
    self.state.sort.asc = true
    self.state.visualAnchor = nil
    self.state.count = ""
    self.state.pending = ""
    self:ShowDemo(tab or "buy")
    self.state.cursor = 1
    self.state.top = 1
    self:Refresh()
    self:ResetTutorialBaseline()
    return true
end

function UI:RestoreTutorialOrigin(origin)
    if not origin then
        return
    end
    if not origin.shown then
        self:Hide()
        return
    end
    if origin.live then
        if origin.ahOpen and ns.Compat:IsAuctionHouseOpen() then
            self:ShowReal()
            if origin.tab and origin.tab ~= "buy" and self:TabAvailable(origin.tab) then
                self:SetTab(origin.tab)
            end
        else
            self:Hide()
        end
    elseif origin.demo then
        self.state.search = origin.search or ""
        self.state.filter = origin.filter or ""
        self.state.sort.field = (origin.sort and origin.sort.field) or "price"
        self.state.sort.asc = origin.sort == nil and true or origin.sort.asc ~= false
        self:ShowDemo(origin.tab or "buy")
        if origin.cursor then
            self.state:SetCursor(origin.cursor)
        end
        if origin.top then
            self.state.top = origin.top
        end
        self:Refresh()
    else
        self:Hide()
    end
    self:ResetTutorialBaseline()
end

function UI:AutoStartTutorialOnLogin()
    if not ns.Tutorial or not ns.Tutorial:ShouldPrompt() then
        return false
    end
    self:Init()
    if not self:CanUse() then
        return false
    end
    return ns.Tutorial:PresentWelcome()
end

function UI:MaybeShowTutorialWelcome()
    if not ns.Tutorial or not self:IsShown() or self.state.demo or self.state.keytest then
        return false
    end
    if self.state.mode ~= "NORMAL" or self:IsPromptOpen() then
        return false
    end
    if
        (self.confirm and self.confirm:IsShown())
        or (self.sellForm and self.sellForm:IsShown())
        or (self.help and self.help:IsShown())
        or (self.themePicker and self.themePicker:IsShown())
        or (self.historyPanel and self.historyPanel:IsShown())
        or (self.board and self.board:IsShown())
        or (self.settingsPanel and self.settingsPanel:IsShown())
        or (self.pluginsPanel and self.pluginsPanel:IsShown())
    then
        return false
    end
    if ns.Tutorial:ShouldPrompt() then
        return ns.Tutorial:PresentWelcome()
    end
    return false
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

function UI:RefreshDetails()
    if self.shiftCompareState then
        self:UpdateShiftComparison()
    end
    if not self.detail then
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self.detailMemo = nil
        local pluginTab = self:GetPluginTab(self.state.tab)
        local noRows = pluginTab and pluginTab.emptyText ~= "" and pluginTab.emptyText or "No rows."
        if self.detailText ~= noRows then
            self.detailText = noRows
            self.detail:SetText(noRows)
        end
        setColor(self.detail, COLORS.dim)
        return
    end
    if row.view == "owned" and ns.Manage and ns.Manage.EnsureCancelInfo then
        ns.Manage:EnsureCancelInfo(row)
    end
    local demo = self.state.demo and true or false
    local historyRevision = ns.History and type(ns.History.Revision) == "function" and ns.History:Revision() or 0
    local historyBucket = ns.History and type(ns.History.Now) == "function"
            and math.floor(ns.History:Now() / 60)
        or 0
    local auctionatorRevision = ns.Market and type(ns.Market.Revision) == "function" and ns.Market:Revision() or 0
    local memo = self.detailMemo
    local sameDetail = memo
        and memo.row == row
        and memo.demo == demo
        and memo.historyRevision == historyRevision
        and memo.historyBucket == historyBucket
        and memo.auctionatorRevision == auctionatorRevision
    if sameDetail then
        local values = memo.values
        for index, field in ipairs(DETAIL_FIELDS) do
            if values[index] ~= row[field] then
                sameDetail = false
                break
            end
        end
    end
    if sameDetail then
        setColor(self.detail, COLORS.text)
        return
    end

    local bits = {}
    bits[#bits + 1] = row.name or "?"
    if row.level and row.level > 0 then
        bits[#bits + 1] = "lvl " .. row.level
    end
    if row.qty and row.qty > 0 then
        bits[#bits + 1] = "qty " .. row.qty
    end
    if row.kind then
        bits[#bits + 1] = row.kind
    end
    if row.price and row.price > 0 then
        bits[#bits + 1] = "price " .. ns.Money.Format(row.price)
    end
    if row.buyout and row.buyout > 0 then
        bits[#bits + 1] = "buyout " .. ns.Money.Format(row.buyout)
    end
    if row.seller and row.seller ~= "" then
        bits[#bits + 1] = row.seller
    end
    if row.status and row.status ~= "active" then
        bits[#bits + 1] = row.status
    end
    if row.marketDetail and row.marketDetail ~= "" then
        bits[#bits + 1] = row.marketDetail
    end
    if row.view == "sell" then
        bits[#bits + 1] = string.format("bag %s slot %s", tostring(row.bag), tostring(row.slot))
        if row.available then
            bits[#bits + 1] = "available " .. tostring(row.available)
        end
    elseif row.view == "owned" then
        if row.cancelCost then
            bits[#bits + 1] = "cancel fee " .. ns.Money.Format(row.cancelCost)
        end
        if row.bidder and row.bidder ~= "" then
            bits[#bits + 1] = "bidder " .. tostring(row.bidder)
        end
    elseif row.view == "bids" then
        if row.minBid and row.minBid > 0 then
            bits[#bits + 1] = "next bid " .. ns.Money.Format(row.minBid)
        end
    elseif row.view == "upgrade" then
        if row.specFullText and row.specFullText ~= "" then
            bits[#bits + 1] = "spec " .. row.specFullText
        end
        if row.slot and row.slot ~= "" then
            bits[#bits + 1] = row.slot
        end
        if row.upgradeText and row.upgradeText ~= "" then
            bits[#bits + 1] = row.upgradeText
        end
        if row.reqLevel and row.reqLevel > 0 then
            bits[#bits + 1] = "req " .. tostring(row.reqLevel)
        end
        if row.cost and row.price and row.cost ~= row.price then
            bits[#bits + 1] = "cost " .. ns.Money.Format(row.cost)
        end
        if row.sell and row.sell > 0 then
            bits[#bits + 1] = "vendor " .. ns.Money.Format(row.sell)
        end
    end
    if row.valueDetail and row.valueDetail ~= "" then
        bits[#bits + 1] = row.valueDetail
    end
    if ns.UI.HistoryPanel and type(ns.UI.HistoryPanel.SummaryForRow) == "function" then
        local historyText = ns.UI.HistoryPanel.SummaryForRow(row, historyRevision, historyBucket)
        if historyText ~= "" then
            bits[#bits + 1] = historyText
        end
    end
    if
        not self.state.demo
        and row.itemID
        and ns.Market
        and type(ns.Market.Price) == "function"
    then
        local revision = ns.Market:Revision()
        if
            row.__detailAuctionatorRevision ~= revision
            or row.__detailAuctionatorID ~= row.itemID
            or row.__detailAuctionatorLink ~= row.itemLink
            or row.__detailAuctionatorKey ~= row.itemKey
        then
            local info = ns.Market:Price(row.itemID, {
                itemKey = row.itemKey,
                itemLink = row.itemLink,
                name = row.name,
            })
            row.__detailAuctionatorLabel = info and ns.Market:Label(info) or false
            row.__detailAuctionatorRevision = revision
            row.__detailAuctionatorID = row.itemID
            row.__detailAuctionatorLink = row.itemLink
            row.__detailAuctionatorKey = row.itemKey
        end
        local label = row.__detailAuctionatorLabel
        if label then
            bits[#bits + 1] = label
        end
    end
    local detailText = table.concat(bits, "  ·  ")
    if self.detailText ~= detailText then
        self.detailText = detailText
        self.detail:SetText(detailText)
    end
    local values = memo and memo.values or {}
    for index, field in ipairs(DETAIL_FIELDS) do
        values[index] = row[field]
    end
    if memo then
        memo.row = row
        memo.demo = demo
        memo.historyRevision = historyRevision
        memo.historyBucket = historyBucket
        memo.auctionatorRevision = auctionatorRevision
    else
        self.detailMemo = {
            row = row,
            values = values,
            demo = demo,
            historyRevision = historyRevision,
            historyBucket = historyBucket,
            auctionatorRevision = auctionatorRevision,
        }
    end
    setColor(self.detail, COLORS.text)
end

local function throttleLabel()
    return ns.Throttle:GetLabel()
end

function UI:UpdateStatus()
    if not self.statusBar then
        return
    end

    if self.titleBar and self.titleBar.hint then
        local tab = self.state.tab
        local mouseHint
        if tab == "buy" then
            mouseHint = "right click opens/buys"
        elseif tab == "sell" then
            mouseHint = "right click posts"
        elseif tab == "owned" then
            mouseHint = "right click cancels"
        elseif self:GetPluginTab(tab) then
            mouseHint = "right click opens in Buy"
        end
        local hint = mouseHint and (mouseHint .. "    ? help    :q quit") or "? help    :q quit"
        if self.titleHintText ~= hint then
            self.titleHintText = hint
            self.titleBar.hint:SetText(hint)
        end
    end

    local mode = self.state.mode
    if self.prompt and self.prompt:IsShown() then
        mode = "INSERT"
    end
    local modeColor = MODE_COLORS[mode] or COLORS.text
    local cursor = self.state.cursor
    local rowCount = self.state:GetRowCount()
    if mode == "FILTERS" and self.filtersPanel then
        cursor = self.filtersPanel.cursor
        rowCount = #(self.filtersPanel.items or {})
    end
    local visualFrom, visualTo
    if self.state.visualAnchor then
        visualFrom, visualTo = self.state:GetVisualRange()
    end
    local scanProgress = ns.Manage
            and not self.state.demo
            and type(ns.Manage.GetMarketScanProgress) == "function"
            and ns.Manage:GetMarketScanProgress()
        or nil
    local scanPaused = scanProgress and scanProgress.paused and true or false
    local scanComplete = scanProgress and scanProgress.complete and true or false
    local scanCompleted = scanProgress and tonumber(scanProgress.completed) or 0
    local scanTotal = scanProgress and tonumber(scanProgress.total) or 0
    local leftKey = self.statusLeftKey
    if not leftKey then
        leftKey = {}
        self.statusLeftKey = leftKey
    end
    if
        leftKey.mode ~= mode
        or leftKey.count ~= self.state.count
        or leftKey.pending ~= self.state.pending
        or leftKey.paused ~= self.state.paused
        or leftKey.cursor ~= cursor
        or leftKey.rowCount ~= rowCount
        or leftKey.visualFrom ~= visualFrom
        or leftKey.visualTo ~= visualTo
        or leftKey.scan ~= (scanProgress ~= nil)
        or leftKey.scanCompleted ~= scanCompleted
        or leftKey.scanTotal ~= scanTotal
        or leftKey.scanPaused ~= scanPaused
        or leftKey.scanComplete ~= scanComplete
    then
        local left = string.format("-- %s --", mode)
        if self.state.count ~= "" then
            left = left .. "  count:" .. self.state.count
        end
        if self.state.pending ~= "" then
            left = left .. "  pending:" .. self.state.pending
        end
        if self.state.paused then
            left = left .. "  [combat paused]"
        end
        left = left .. string.format("  %d/%d", cursor, rowCount)
        if self.state.visualAnchor then
            left = left .. string.format("  sel:%d-%d", visualFrom, visualTo)
        end
        if scanProgress then
            local total = math.max(1, scanTotal)
            local completed = math.max(0, math.min(total, scanCompleted))
            local width = 12
            local filled = math.floor(width * completed / total + 0.5)
            local bar = string.rep("#", filled) .. string.rep("-", width - filled)
            local state = "checking"
            if scanComplete then
                state = "complete"
            elseif scanPaused then
                state = "paused"
            end
            left = left .. string.format("  market scan %d/%d [%s] %s", completed, total, bar, state)
        end
        leftKey.mode = mode
        leftKey.count = self.state.count
        leftKey.pending = self.state.pending
        leftKey.paused = self.state.paused
        leftKey.cursor = cursor
        leftKey.rowCount = rowCount
        leftKey.visualFrom = visualFrom
        leftKey.visualTo = visualTo
        leftKey.scan = scanProgress ~= nil
        leftKey.scanCompleted = scanCompleted
        leftKey.scanTotal = scanTotal
        leftKey.scanPaused = scanPaused
        leftKey.scanComplete = scanComplete
        self.statusLeftText = left
        self.statusBar.left:SetText(left)
    end
    local leftColor = modeColor
    if scanProgress then
        leftColor = scanPaused and COLORS.gold or COLORS.text
    end
    setColor(self.statusBar.left, leftColor)

    local live = self:IsLive()
    local tab = self.state.tab
    ns.Throttle:RefreshReady()
    if ns.Auction then
        ns.Auction.throttleDownFor = ns.Throttle.downFor or 0
        ns.Auction.throttleStuck = ns.Throttle:IsStuck()
    end
    local throttle
    if self.settingsPanel and self.settingsPanel:IsShown() then
        throttle = "settings"
    elseif self.pluginsPanel and self.pluginsPanel:IsShown() then
        throttle = "plugins"
    elseif not self.state.demo and tab == "buy" then
        throttle = ns.Auction:GetThrottleLabel()
    elseif not self.state.demo and (tab == "owned" or tab == "bids") then
        throttle = ns.Manage:GetThrottleLabel()
    elseif not self.state.demo and tab == "sell" then
        throttle = throttleLabel()
        if ns.Sell:IsPriceQueryPending() and throttle == "thr: OK" then
            throttle = "thr: price"
        end
    else
        throttle = throttleLabel()
    end
    if not self.state.demo and (ns.Throttle:IsStuck() or (ns.Auction and ns.Auction.throttleStuck)) then
        throttle = "thr: STUCK"
    end
    local money = safeMoney()
    if self.statusMoneyRaw ~= money then
        self.statusMoneyRaw = money
        self.statusMoneyText = ns.Money.FormatShort(money)
    end
    local rightKey = self.statusRightKey
    if not rightKey then
        rightKey = {}
        self.statusRightKey = rightKey
    end
    if
        rightKey.throttle ~= throttle
        or rightKey.money ~= money
        or rightKey.demo ~= self.state.demo
    then
        local right = string.format("%s   %s", throttle, self.statusMoneyText or "")
        if self.state.demo then
            right = "demo   " .. right
        end
        rightKey.throttle = throttle
        rightKey.money = money
        rightKey.demo = self.state.demo
        self.statusRightText = right
        self.statusBar.right:SetText(right)
    end
    setColor(self.statusBar.right, throttle == "thr: STUCK" and COLORS.red or COLORS.text)

    local badge = ""
    local badgeColor = COLORS.dim
    local scanRunning = ns.Scan and type(ns.Scan.IsRunning) == "function" and ns.Scan:IsRunning() or false
    local scanSnapshot = scanRunning and self.scanSnapshot or nil
    if scanRunning and not scanSnapshot then
        scanSnapshot = ns.Scan:GetSnapshot()
    end
    local badgeKey = self.statusBadgeKey
    if not badgeKey then
        badgeKey = {}
        self.statusBadgeKey = badgeKey
    end
    local snapshotRunning = scanSnapshot and scanSnapshot.running == true or false
    local snapshotProgress = scanSnapshot and tonumber(scanSnapshot.progress) or 0
    local snapshotHasProgress = scanSnapshot and scanSnapshot.hasProgress and true or false
    local snapshotSession = scanSnapshot and scanSnapshot.session or 0
    if
        badgeKey.keytest ~= self.state.keytest
        or badgeKey.demo ~= self.state.demo
        or badgeKey.running ~= snapshotRunning
        or badgeKey.progress ~= snapshotProgress
        or badgeKey.hasProgress ~= snapshotHasProgress
        or badgeKey.session ~= snapshotSession
        or badgeKey.dismissed ~= self.scanDismissedSession
    then
        if self.state.keytest then
            badge = "KEY TEST"
            badgeColor = COLORS.green
        elseif self.state.demo then
            badge = "DEMO"
            badgeColor = COLORS.gold
        end
        if scanSnapshot and scanSnapshot.running and not self.state.demo then
            local percent = scanSnapshot.hasProgress
                    and string.format(" %d%%", math.floor(scanSnapshot.progress * 100 + 0.5))
                or ""
            badge = "SCANNING" .. percent
            if scanSnapshot.session == self.scanDismissedSession then
                badge = badge .. " (UNLOCKED)"
            end
            badgeColor = COLORS.gold
        end
        badgeKey.keytest = self.state.keytest
        badgeKey.demo = self.state.demo
        badgeKey.running = snapshotRunning
        badgeKey.progress = snapshotProgress
        badgeKey.hasProgress = snapshotHasProgress
        badgeKey.session = snapshotSession
        badgeKey.dismissed = self.scanDismissedSession
        badgeKey.text = badge
        badgeKey.color = badgeColor
        self.statusBadgeText = badge
        self.titleBar.badge:SetText(badge)
    else
        badge = badgeKey.text or ""
        badgeColor = badgeKey.color or COLORS.dim
    end
    local badgeShown = badge ~= ""
    if self.statusBadgeShown ~= badgeShown then
        self.statusBadgeShown = badgeShown
        self.titleBar.badge:SetShown(badgeShown)
    end
    setColor(self.titleBar.badge, badgeColor)

    if self.message then
        local messageText = self.messageText or ""
        if self.statusMessageText ~= messageText then
            self.statusMessageText = messageText
            self.message:SetText(messageText)
        end
        setColor(self.message, self.messageIsError and COLORS.red or COLORS.dim)
    end

    if self.searchBar then
        local statsKey = self.statusStatsKey
        if not statsKey then
            statsKey = {}
            self.statusStatsKey = statsKey
        end
        local query, stats
        local changed = false
        if live then
            local queryLabel = ns.Auction:GetQueryLabel()
            local resultLabel = ns.Auction:GetResultLabel()
            local sortLabel = ns.Auction:GetSortLabel()
            local filterSummary = ns.Auction.GetFilterSummary and ns.Auction:GetFilterSummary() or nil
            if
                statsKey.live ~= true
                or statsKey.queryLabel ~= queryLabel
                or statsKey.resultLabel ~= resultLabel
                or statsKey.sortLabel ~= sortLabel
                or statsKey.filterSummary ~= filterSummary
            then
                query = queryLabel
                stats = resultLabel .. "   sort: " .. sortLabel
                if filterSummary then
                    stats = stats .. "   filters: " .. filterSummary
                end
                statsKey.live = true
                statsKey.queryLabel = queryLabel
                statsKey.resultLabel = resultLabel
                statsKey.sortLabel = sortLabel
                statsKey.filterSummary = filterSummary
                changed = true
            end
        else
            local search = self.state.search or ""
            local filter = self.state.filter or ""
            local sortField = self.state.sort.field
            local sortAsc = self.state.sort.asc and true or false
            local visibleRows = self.state:GetRowCount()
            if
                statsKey.live ~= false
                or statsKey.search ~= search
                or statsKey.filter ~= filter
                or statsKey.sortField ~= sortField
                or statsKey.sortAsc ~= sortAsc
                or statsKey.visibleRows ~= visibleRows
                or statsKey.tab ~= tab
            then
                query = "—"
                if search ~= "" then
                    query = "/" .. search
                elseif filter ~= "" then
                    query = ":filter " .. filter
                end
                local label = tab == "sell" and "bags" or tab
                stats = string.format(
                    "%s: %d   sort: %s %s",
                    label,
                    visibleRows,
                    sortField,
                    sortAsc and "asc" or "desc"
                )
                statsKey.live = false
                statsKey.search = search
                statsKey.filter = filter
                statsKey.sortField = sortField
                statsKey.sortAsc = sortAsc
                statsKey.visibleRows = visibleRows
                statsKey.tab = tab
                changed = true
            end
        end
        if changed then
            self.statusQueryText = query
            self.statusStatsText = stats
            self.searchBar.query:SetText(query)
            self.searchBar.stats:SetText(stats)
        end
        setColor(self.searchBar.query, COLORS.text)
    end
end

function UI:ApplyTheme()
    if not self.frame then
        return
    end
    if self.blocker and self.blocker.bg then
        self.blocker.bg:SetColorTexture(
            COLORS.blockerBg[1],
            COLORS.blockerBg[2],
            COLORS.blockerBg[3],
            COLORS.blockerBg[4]
        )
    end
    self.frame.bg:SetColorTexture(COLORS.bg[1], COLORS.bg[2], COLORS.bg[3], COLORS.bg[4])
    for _, tex in ipairs(self.frame.edgeTextures or {}) do
        tex:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    end
    if self.titleBar then
        self.titleBar.bg:SetColorTexture(COLORS.titleBg[1], COLORS.titleBg[2], COLORS.titleBg[3], COLORS.titleBg[4])
        setColor(self.titleBar.title, COLORS.gold)
        setColor(self.titleBar.badge, COLORS.dim)
        setColor(self.titleBar.hint, COLORS.dim)
    end
    if self.closeButton and self.closeButton.text then
        setColor(self.closeButton.text, COLORS.dim)
    end
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:ApplyTheme()
        end
    end
    if self.settingsButton and self.pluginsButton then
        styleToggleButton(self.settingsButton, self.settingsPanel and self.settingsPanel:IsShown())
        styleToggleButton(self.pluginsButton, self.pluginsPanel and self.pluginsPanel:IsShown())
    end
    if self.searchBar then
        setColor(self.searchBar.label, COLORS.dim)
        setColor(self.searchBar.stats, COLORS.dim)
    end
    if self.detail then
        setColor(self.detail, COLORS.text)
    end
    if self.message then
        setColor(self.message, COLORS.dim)
    end
    if self.statusBar then
        self.statusBar.bg:SetColorTexture(
            COLORS.statusBg[1],
            COLORS.statusBg[2],
            COLORS.statusBg[3],
            COLORS.statusBg[4]
        )
        setColor(self.statusBar.left, COLORS.text)
        setColor(self.statusBar.right, COLORS.text)
    end
    if self.list and self.list.ApplyTheme then
        self.list:ApplyTheme()
    end
    if self.prompt and self.prompt.ApplyTheme then
        self.prompt:ApplyTheme()
    end
    if self.help and self.help.ApplyTheme then
        self.help:ApplyTheme()
    end
    if self.categorySheet and self.categorySheet.ApplyTheme then
        self.categorySheet:ApplyTheme()
    end
    if self.confirm and self.confirm.ApplyTheme then
        self.confirm:ApplyTheme()
    end
    if self.sellForm and self.sellForm.ApplyTheme then
        self.sellForm:ApplyTheme()
    end
    if self.themePicker and self.themePicker.ApplyTheme then
        self.themePicker:ApplyTheme()
    end
    if self.historyPanel and self.historyPanel.ApplyTheme then
        self.historyPanel:ApplyTheme()
    end
    if self.filtersPanel and self.filtersPanel.ApplyTheme then
        self.filtersPanel:ApplyTheme()
    end
    if self.board and self.board:IsShown() then
        self.board:Render()
    end
    if self.tutorialPanel and self.tutorialPanel.ApplyTheme then
        self.tutorialPanel:ApplyTheme()
    end
    self:Refresh()
    self:UpdateStatus()
end

function UI:CreateThemeEffects(parent)
    local effect = CreateFrame("Frame", nil, parent)
    effect:SetAllPoints(parent)
    effect:SetFrameLevel(parent:GetFrameLevel() + 90)
    effect:EnableMouse(false)
    effect.flash = effect:CreateTexture(nil, "ARTWORK")
    effect.flash:SetAllPoints()
    effect.flash:SetColorTexture(1, 0.98, 0.86, 0)
    effect.flash:Hide()
    effect.zzz = {}
    for index = 1, 3 do
        local glyph = fs(effect, "GameFontNormalLarge")
        glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", -76 - (index * 22), -18)
        glyph:SetText(index == 1 and "z" or "Z")
        glyph:SetJustifyH("CENTER")
        glyph:Hide()
        effect.zzz[index] = glyph
    end
    effect.bubbles = {}
    for index = 1, 5 do
        local glyph = fs(effect, index % 2 == 0 and "GameFontNormalLarge" or "GameFontNormal")
        glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", -84 - (index * 26), -40)
        glyph:SetText(index % 2 == 0 and "O" or "o")
        glyph:SetJustifyH("CENTER")
        glyph:Hide()
        effect.bubbles[index] = glyph
    end
    self.themeEffects = effect
    self.themeGag = nil
    self.themeGagSerial = 0
end

function UI:ClearThemeGag()
    local effect = self.themeEffects
    if not effect then
        return
    end
    effect.flash:Hide()
    for _, glyph in ipairs(effect.zzz) do
        glyph:Hide()
    end
    for _, glyph in ipairs(effect.bubbles) do
        glyph:Hide()
    end
    self.themeGag = nil
    self:RefreshUpdateDriver()
end

function UI:PlayThemeGag(name)
    if not self.themeEffects then
        return
    end
    self:ClearThemeGag()
    if ns.db and ns.db.themeGags == false then
        return
    end
    local kind = THEME_GAGS[name]
    if not kind then
        return
    end
    self.themeGagSerial = (self.themeGagSerial or 0) + 1
    if kind == "flash" then
        local peak = 0.38
        self.themeEffects.flash:SetColorTexture(1, 0.98, 0.86, peak)
        self.themeEffects.flash:Show()
        self.themeGag = {
            kind = "flash",
            elapsed = 0,
            duration = 0.28,
            peak = peak,
            serial = self.themeGagSerial,
        }
    elseif kind == "murloc" then
        self.themeGag = {
            kind = "murloc",
            elapsed = 0,
            duration = 1.3,
            serial = self.themeGagSerial,
        }
    else
        self.themeGag = {
            kind = "sap",
            elapsed = 0,
            duration = 1.45,
            serial = self.themeGagSerial,
        }
    end
    self:RefreshUpdateDriver()
end

function UI:UpdateThemeGag(elapsed)
    local gag = self.themeGag
    local effect = self.themeEffects
    if not gag or not effect then
        return
    end
    gag.elapsed = gag.elapsed + (elapsed or 0)
    if gag.kind == "flash" then
        local progress = gag.elapsed / gag.duration
        if progress >= 1 then
            self:ClearThemeGag()
            return
        end
        effect.flash:SetColorTexture(1, 0.98, 0.86, gag.peak * (1 - progress))
        return
    end
    if gag.kind == "murloc" then
        local finished = true
        local height = effect:GetHeight() or 600
        for index, glyph in ipairs(effect.bubbles) do
            local localTime = gag.elapsed - ((index - 1) * 0.1)
            local life = 0.9
            if localTime < 0 then
                finished = false
                glyph:Hide()
            elseif localTime < life then
                finished = false
                local progress = localTime / life
                local alpha
                if progress < 0.2 then
                    alpha = progress / 0.2
                else
                    alpha = 1 - ((progress - 0.2) / 0.8)
                end
                local x = -84 - (index * 26) + (math.sin((progress * 6.28) + index) * 9)
                local y = -height + 70 - ((index % 2) * 18) + (progress * height * 0.78)
                glyph:ClearAllPoints()
                glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", x, y)
                glyph:SetAlpha(math.max(0, math.min(1, alpha)))
                setColor(glyph, COLORS.blue)
                glyph:Show()
            else
                glyph:Hide()
            end
        end
        if finished or gag.elapsed >= gag.duration then
            self:ClearThemeGag()
        end
        return
    end

    local finished = true
    for index, glyph in ipairs(effect.zzz) do
        local localTime = gag.elapsed - ((index - 1) * 0.14)
        local life = 0.95
        if localTime < 0 then
            finished = false
            glyph:Hide()
        elseif localTime < life then
            finished = false
            local progress = localTime / life
            local alpha
            if progress < 0.2 then
                alpha = progress / 0.2
            else
                alpha = 1 - ((progress - 0.2) / 0.8)
            end
            local x = -76 - (index * 22) - (progress * 10)
            local y = -18 - ((index - 1) * 5) + (progress * 48)
            glyph:ClearAllPoints()
            glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", x, y)
            glyph:SetAlpha(math.max(0, math.min(1, alpha)))
            setColor(glyph, COLORS.gold)
            glyph:Show()
        else
            glyph:Hide()
        end
    end
    if finished or gag.elapsed >= gag.duration then
        self:ClearThemeGag()
    end
end

local shiftDown = ns.Compat.IsShiftDown

function UI:SetUpdateDriver(active)
    if not self.frame then
        return
    end
    active = active == true
    if self.updateDriverActive == active then
        return
    end
    self.updateDriverActive = active
    if active then
        self.frame:SetScript("OnUpdate", function(_, elapsed)
            self:OnUpdate(elapsed)
        end)
    else
        self.frame:SetScript("OnUpdate", nil)
    end
end

function UI:IsUpdateDriverNeeded(shiftKnown)
    if not self.frame or not self.frame:IsShown() then
        return false
    end
    if self.themeGag then
        return true
    end
    if self.scanOverlay and self.scanOverlay:IsShown() then
        return true
    end
    if not self.state or self.state.demo then
        return false
    end
    local shift = type(shiftKnown) == "boolean" and shiftKnown or shiftDown()
    return self.shiftCompareState == true or shift
end

function UI:RefreshUpdateDriver(shiftKnown)
    self:SetUpdateDriver(self:IsUpdateDriverNeeded(shiftKnown))
end

function UI:StopPeriodicSync()
    self.periodicSyncSerial = nil
end

function UI:StartPeriodicSync()
    if self.periodicSyncSerial or not C_Timer or not C_Timer.After then
        return
    end
    local serial = {}
    self.periodicSyncSerial = serial
    local function tick()
        if self.periodicSyncSerial ~= serial then
            return
        end
        if not self.frame or not self.frame:IsShown() then
            self:StopPeriodicSync()
            return
        end
        self.periodicSyncTicks = (self.periodicSyncTicks or 0) + 1
        self:SyncScanState()
        local shift = shiftDown()
        if shift or shift ~= self.shiftCompareState then
            self:UpdateShiftComparison(shift)
        end
        self:RefreshUpdateDriver(shift)
        if self.periodicSyncTicks % 50 == 0 and ns.Scan and ns.Scan.CheckPeriodic then
            ns.Scan:CheckPeriodic()
        end
        C_Timer.After(0.1, tick)
    end
    C_Timer.After(0.1, tick)
end

function UI:OnUpdate(elapsed)
    if self.themeGag then
        self:UpdateThemeGag(elapsed)
    end
    if self.scanOverlay and self.scanOverlay:IsShown() then
        self:UpdateScanOverlay(elapsed)
    end
    local shown = self.frame and self.frame:IsShown() and self.state and not self.state.demo
    local shift
    if shown then
        shift = shiftDown()
        if shift or shift ~= self.shiftCompareState then
            self:UpdateShiftComparison(shift)
        end
    elseif self.shiftCompareState then
        self:ClearShiftComparison()
        self.shiftCompareState = false
    end
    self:RefreshUpdateDriver(shift)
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

function UI:OpenCommand()
    if self:BlockScanAction() then
        return
    end
    self:Init()
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    self.prompt:Open(":", "", "cmd", function(text)
        ns.Commands:Run(text)
    end, function(text)
        return self:CommandPromptMatches(text)
    end, nil, true)
end

local SEARCH_HISTORY_LIMIT = 20

function UI:CommandHistoryMatches(text)
    local prompt = ns.UI.Prompt
    local history = prompt and prompt.GetHistory and prompt.GetHistory("cmd") or {}
    local current = ns.Compat.Trim(text):gsub("^:", "")
    local needle = current:lower()
    local results = {}
    local seen = {}
    for index = #history, 1, -1 do
        local entry = ns.Compat.Trim(history[index]):gsub("^:", "")
        local key = entry:lower()
        if entry ~= "" and entry ~= current and not seen[key] then
            if needle == "" or key:sub(1, #needle) == needle then
                seen[key] = true
                results[#results + 1] = entry
                if #results >= SEARCH_HISTORY_LIMIT then
                    break
                end
            end
        end
    end
    return results
end

function UI:CommandPromptMatches(text)
    local results = {}
    local seen = {}
    local function add(candidate)
        candidate = tostring(candidate or "")
        local key = candidate:lower()
        if candidate ~= "" and not seen[key] and key ~= tostring(text or ""):lower() then
            seen[key] = true
            results[#results + 1] = candidate
        end
    end
    for _, entry in ipairs(self:CommandHistoryMatches(text)) do
        add(entry)
    end
    if ns.Commands and ns.Commands.Complete then
        for _, entry in ipairs(ns.Commands:Complete(text) or {}) do
            add(entry)
        end
    end
    return results
end

function UI:RememberSearch(text)
    local prompt = ns.UI.Prompt
    if prompt and prompt.AppendHistory then
        prompt.AppendHistory("search", text)
    end
end

function UI:SearchHistoryMatches(text)
    local prompt = ns.UI.Prompt
    local history = prompt and prompt.GetHistory and prompt.GetHistory("search") or {}
    local current = tostring(text or "")
    local needle = ns.Compat.Trim(current):lower()
    local results = {}
    local seen = {}
    local function add(candidate)
        if type(candidate) ~= "string" or candidate == "" then
            return false
        end
        local key = candidate:lower()
        if candidate == current or seen[key] or #results >= SEARCH_HISTORY_LIMIT then
            return false
        end
        seen[key] = true
        results[#results + 1] = candidate
        return true
    end
    if ns.Categories then
        for _, candidate in ipairs(ns.Categories.Complete(text) or {}) do
            add(candidate)
        end
    end
    if ns.ItemIndex and needle ~= "" and needle:sub(1, 1) ~= "@" then
        for _, candidate in ipairs(ns.ItemIndex:Complete(text, SEARCH_HISTORY_LIMIT) or {}) do
            add(candidate)
        end
    end
    for index = #history, 1, -1 do
        local entry = tostring(history[index] or "")
        local key = entry:lower()
        if entry ~= "" and entry ~= current and not seen[key] then
            if needle == "" or key:sub(1, #needle) == needle then
                if add(entry) and #results >= SEARCH_HISTORY_LIMIT then
                    break
                end
            end
        end
    end
    return results
end

function UI:OpenFilters()
    if self:BlockScanAction() then
        return false
    end
    self:Init()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    local pluginTab = self:GetPluginTab(self.state.tab)
    if pluginTab and pluginTab.filters then
        if not self.filtersPanel then
            self:SetMessage("Deal Finder filters are unavailable.", true)
            return false
        end
        if self.prompt and self.prompt:IsShown() then
            self.prompt:Close(false)
        end
        local shown = self.filtersPanel:ShowDeal(pluginTab)
        if shown then
            self:SetMessage(
                (pluginTab.name or "Deal Finder")
                    .. " filters: mouse/wheel adjust values, right-click/Enter toggles, j/k move, A apply, C clear, Esc close."
            )
        end
        return shown
    end
    if not self:IsLive() then
        self:SetMessage("Buy filters are available on the live Buy tab.", true)
        return false
    end
    if not ns.Auction or not ns.Auction:IsActive() then
        self:SetMessage("Open the auction house first.", true)
        return false
    end
    if not self.filtersPanel then
        self:SetMessage("Buy filters are unavailable.", true)
        return false
    end
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(false)
    end
    local shown = self.filtersPanel:Show()
    if shown then
        self:SetMessage("Buy filters: mouse/wheel adjust levels, right-click toggles, j/k move, Enter edit/toggle, a apply, c clear, Esc close.")
    end
    return shown
end

function UI:CloseFilters()
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide()
        return true
    end
    return false
end

function UI:OpenSearch()
    if self:BlockScanAction() then
        return
    end
    self:Init()
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    if self:IsLive() then
        local initialText = ns.Auction:GetQueryText()
        local categorySheet = self.categorySheet
        if categorySheet then
            categorySheet:ShowSearchHint(initialText)
        end
        self.prompt:Open("/", initialText, "search", function(text)
            self:SubmitSearch(text)
        end, function(text)
            return self:SearchHistoryMatches(text)
        end, true, true, function(text)
            if categorySheet then
                categorySheet:UpdateSearchHint(text)
            end
        end, function()
            if categorySheet then
                categorySheet:HideSearchHint()
            end
        end)
        return
    end
    if self.categorySheet then
        self.categorySheet:HideSearchHint()
    end
    self.prompt:Open("/", self.state.search, "search", function(text)
        self:SubmitSearch(text)
    end, function(text)
        return self:SearchHistoryMatches(text)
    end, true, true)
end

function UI:SubmitSearch(text)
    if self:BlockScanAction() then
        return
    end
    if not self:IsLive() and ns.Categories and ns.Categories.IsQualifier(text) then
        self:SetMessage("Category search (@...) is only available on the live Buy tab.", true)
        return
    end
    self:RememberSearch(text)
    if ns.Tutorial then
        ns.Tutorial:Notify("search_submitted", { text = text, tab = self.state.tab })
    end
    if self:IsLive() then
        ns.Auction:Search(text)
        return
    end
    local sourceTab = self.state.tab
    self.state:SetSearch(text)
    self.state.cursor = 1
    local hasText = tostring(text or ""):match("%S") ~= nil
    if sourceTab ~= "buy" and hasText and self.state:GetRowCount() == 0 then
        self:SetTab("buy")
        if self.state.demo then
            self.state:SetSearch(text)
            self.state.cursor = 1
            self:Refresh()
        else
            ns.Auction:Search(text)
            self:Refresh()
        end
        local sourceLabel = ns.State.TAB_LABELS[sourceTab] or sourceTab
        self:SetMessage("No matches on " .. sourceLabel .. ". Searching Buy for " .. tostring(text))
        return
    end
    self:SetMessage(text == "" and "Search cleared." or ("Search: " .. text))
    self:Refresh()
end

function UI:SetSearch(text)
    self:SubmitSearch(text)
end

function UI:SetFilter(text)
    if self:BlockScanAction() then
        return
    end
    if self:IsLive() then
        self:SetMessage("Local row filters are unavailable on live Buy; press F or use :filters for server filters.", true)
        return
    end
    local pluginTab = self:GetPluginTab(self.state.tab)
    if pluginTab and type(pluginTab.setFilter) == "function" then
        local ok, err = pcall(pluginTab.setFilter, tostring(text or ""), ns.Plugins:MakeMainTabContext(pluginTab))
        if not ok then
            self:SetMessage("Plugin filter failed: " .. tostring(err), true)
            return
        end
        self:LoadRows(false)
        self:Refresh()
        self:SetMessage(text ~= "" and ("Filter: " .. tostring(text)) or "Filter cleared.")
        return
    end
    self.state:SetFilter(text)
    self:Refresh()
end

function UI:SetSort(field, asc)
    if self:BlockScanAction() then
        return
    end
    self.state.sort.field = field
    self.state.sort.asc = asc ~= false
    if self:IsLive() then
        if field == "value" then
            self:LoadRows(false)
            self:Refresh()
            return
        end
        ns.Auction:SetSort(field, asc)
        self:Refresh()
        return
    end
    self.state:SetSort(field, asc)
    self:Refresh()
end

function UI:OwnsLiveAuctionHouseUI()
    -- state.live tracks live Buy search results, not whether ActionHouse owns
    -- the live auction house UI. Sell, Owned, Bids, and plugin tabs are also
    -- live and must keep Blizzard's auction house suppressed.
    return self.frame ~= nil
        and self.frame:IsShown()
        and self.state ~= nil
        and not self.state.demo
        and not self.state.keytest
end

local function widgetCall(widget, method, ...)
    local fn = widget and widget[method]
    if type(fn) ~= "function" then
        return false
    end
    local results = { pcall(fn, widget, ...) }
    if not results[1] then
        return false
    end
    return true, results[2]
end

local function widgetSetFlag(widget, method, enabled)
    local ok = widgetCall(widget, method, enabled)
    return ok and true or false
end

local function widgetChildren(widget)
    local getChildren = widget and widget.GetChildren
    if type(getChildren) ~= "function" then
        return nil
    end
    local results = { pcall(getChildren, widget) }
    if not results[1] then
        return nil
    end
    if #results == 2 then
        local value = results[2]
        if type(value) == "table" and value[1] == nil and next(value) == nil then
            return nil
        end
        return results, 2
    end
    return results, 2
end

local function isStaticPopupWidget(widget)
    local current = widget
    local seen = {}
    local staticPopup = rawget(_G, "StaticPopup")
    while current and not seen[current] do
        if current == staticPopup then
            return true
        end
        local getName = current.GetName
        if type(getName) == "function" then
            local ok, name = pcall(getName, current)
            if ok and type(name) == "string" and name:match("^StaticPopup") then
                return true
            end
        end
        local getParent = current.GetParent
        if type(getParent) ~= "function" then
            break
        end
        local ok, parent = pcall(getParent, current)
        if not ok or not parent or parent == current then
            break
        end
        seen[current] = true
        current = parent
    end
    return false
end

local function walkWidgetSubtree(root, visit)
    local stack = { root }
    local seen = {}
    while #stack > 0 do
        local widget = table.remove(stack)
        if widget and type(widget) == "table" and not seen[widget] then
            seen[widget] = true
            if not isStaticPopupWidget(widget) then
                visit(widget)
                local results, first = widgetChildren(widget)
                if results then
                    for index = first, #results do
                        local value = results[index]
                        if type(value) == "table" then
                            if value[1] ~= nil then
                                for childIndex = 1, #value do
                                    local child = value[childIndex]
                                    if child then
                                        stack[#stack + 1] = child
                                    end
                                end
                            elseif next(value) ~= nil then
                                stack[#stack + 1] = value
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Forever clients can return secret booleans from IsMouseEnabled /
-- IsMouseWheelEnabled on Blizzard frames; comparing them in addon-tainted code
-- throws. Best-effort suppression records widgets from EnableMouse(Wheel)
-- call success only (no getters) and restore re-enables the recorded flags.
-- The full-screen blocker and high ActionHouse root level provide the actual
-- click shield, so suppression never touches Blizzard widget strata/levels and
-- is never re-applied from click or focus handlers.
function UI:RestoreBlizzardAuctionHouseMouse()
    local records = self.blizzardMouseRecords
    if records then
        for index = #records, 1, -1 do
            local record = records[index]
            local widget = record.widget
            if widget then
                if record.mouse then
                    widgetSetFlag(widget, "EnableMouse", true)
                end
                if record.wheel then
                    widgetSetFlag(widget, "EnableMouseWheel", true)
                end
            end
            records[index] = nil
        end
        self.blizzardMouseRecords = nil
    end
    self.blizzardMouseRecordMap = nil
end

-- Never hide Blizzard's AuctionHouseFrame while ActionHouse is shown: its
-- OnHide handler calls C_AuctionHouse.CloseAuctionHouse(), which closes the
-- live auction house session. Make its widgets mouse-inert once on show as a
-- best-effort fallback and restore their mouse flags on hide; clicks are
-- shielded permanently by ActionHouse's root/blocker frame levels instead.
function UI:SuppressBlizzardAuctionHouse()
    if not self:OwnsLiveAuctionHouseUI() then
        return false
    end
    if combatBlocksSuppression(self) then
        return false
    end
    local frame = rawget(_G, "AuctionHouseFrame")
    if not frame then
        return false
    end
    local records = self.blizzardMouseRecords
    if not records then
        records = {}
        self.blizzardMouseRecords = records
    end
    local recordMap = self.blizzardMouseRecordMap
    if not recordMap then
        recordMap = {}
        self.blizzardMouseRecordMap = recordMap
    end
    walkWidgetSubtree(frame, function(widget)
        local record = recordMap[widget]
        if record then
            if record.mouse then
                widgetSetFlag(widget, "EnableMouse", false)
            end
            if record.wheel then
                widgetSetFlag(widget, "EnableMouseWheel", false)
            end
            return
        end
        local disabledMouse = widgetSetFlag(widget, "EnableMouse", false)
        local disabledWheel = widgetSetFlag(widget, "EnableMouseWheel", false)
        if disabledMouse or disabledWheel then
            records[#records + 1] = {
                widget = widget,
                mouse = disabledMouse or nil,
                wheel = disabledWheel or nil,
            }
            recordMap[widget] = records[#records]
        end
    end)
    return true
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

function UI:ShowHelp()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self:IsShown() then
        if not self:CanUse() then
            return
        end
        self:ShowDefaultView()
    end
    self.help:Show()
end

function UI:OpenBoard(kind, opts)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self.board then
        self:SetMessage("Board is unavailable.", true)
        return false
    end
    if not self:IsShown() then
        if not self:CanUse() then
            return false
        end
        if ns.Compat:IsAuctionHouseOpen() then
            self:ShowDefaultView()
        else
            self:ShowDemo("buy")
        end
    end
    self.board:Show(kind, opts)
    return true
end

function UI:OpenHistory(entry)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self.historyPanel then
        self:SetMessage("Price history is unavailable.", true)
        return
    end
    if type(entry) == "table" then
        if entry.view then
            self.historyPanel:ShowForRow(entry)
        elseif entry.key then
            self.historyPanel:ShowForKey(entry.key)
        elseif entry.itemID then
            self.historyPanel:ShowForItemID(entry.itemID, entry.name)
        end
    elseif entry ~= nil then
        self.historyPanel:ShowForItemID(entry)
    else
        self.historyPanel:ShowForRow(self.state:GetSelected())
    end
end

function UI:OpenThemePicker()
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if not self:IsShown() then
        if not self:CanUse() then
            return
        end
        self:ShowDefaultView()
    end
    if self.themePicker then
        self.themePicker:Show()
    end
end

function UI:ShownPanel()
    if self.settingsPanel and self.settingsPanel:IsShown() then
        return self.settingsPanel
    end
    if self.pluginsPanel and self.pluginsPanel:IsShown() then
        return self.pluginsPanel
    end
    return nil
end

function UI:HidePanels()
    if self.settingsPanel and self.settingsPanel:IsShown() then
        self.settingsPanel:Hide()
    end
    if self.pluginsPanel and self.pluginsPanel:IsShown() then
        self.pluginsPanel:Hide()
    end
end

function UI:OpenPanel(panel, id)
    if ns.Gamepad then
        ns.Gamepad:StopRepeat()
    end
    self:Init()
    if self:BlockScanAction() then
        return
    end
    if not self:CanUse() then
        return
    end
    if not self:IsShown() then
        self:ShowDefaultView()
    end
    if not panel then
        return
    end
    if self.state.mode == "CONFIRM" or self.state.mode == "SELLFORM" then
        self:SetMessage("Close the open form before opening this panel.", true)
        return
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    local other = panel == self.settingsPanel and self.pluginsPanel or self.settingsPanel
    if other and other:IsShown() then
        other:Hide()
    end
    panel:Show(id)
    self:RefreshTabs()
end

function UI:OpenSettings(id)
    self:OpenPanel(self.settingsPanel, id or "actionhouse")
end

function UI:OpenPlugins(id)
    self:OpenPanel(self.pluginsPanel, id)
end

function UI:RefreshPluginPanels()
    self:RefreshPluginMainTabs()
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:RefreshTabs()
            if panel:IsShown() then
                panel:ShowActive()
            end
        end
    end
end

function UI:RemovePluginPanels(id)
    self:RefreshPluginMainTabs()
    for _, panel in ipairs({ self.settingsPanel, self.pluginsPanel }) do
        if panel then
            panel:RemovePlugin(id)
        end
    end
end

function UI:PluginMessage(text, isError)
    local panel = self:ShownPanel()
    if panel then
        panel:SetPageMessage(text, isError)
    else
        self:SetMessage(text, isError)
    end
end

function UI:PluginSearchBuy(query)
    query = tostring(query or "")
    if query == "" then
        self:PluginMessage("No item selected.", true)
        return false
    end
    if self.state.demo then
        self:PluginMessage("Search Buy is unavailable in demo mode.", true)
        return false
    end
    if self:BlockScanAction() then
        return false
    end
    if not ns.Compat:IsAuctionHouseOpen() then
        self:PluginMessage("Open the auction house first.", true)
        return false
    end
    self:HidePanels()
    self:RememberSearch(query)
    self:SetTab("buy")
    ns.Auction:Search(query, true)
    self:SetMessage("Searching Buy for " .. query)
    return true
end

function UI:PluginToggleFavorite(item)
    if self.state.demo then
        self:PluginMessage("Favorites are unavailable in demo mode.", true)
        return false
    end
    if type(item) ~= "table" then
        self:PluginMessage("No item selected.", true)
        return false
    end
    local row = {
        name = tostring(item.name or ""),
        itemID = tonumber(item.itemID),
        itemLink = type(item.itemLink) == "string" and item.itemLink or nil,
        level = tonumber(item.level) or 0,
        kind = type(item.kind) == "string" and item.kind or "item",
        itemKey = type(item.itemKey) == "table" and item.itemKey or nil,
    }
    local ok = ns.Auction and ns.Auction:ToggleFavorite(row) or false
    if ok then
        local panel = self:ShownPanel()
        if panel then
            panel:SetPageMessage(row.name ~= "" and ("Toggled favorite: " .. row.name) or "Toggled favorite.")
        end
    else
        self:PluginMessage("Could not toggle favorite.", true)
    end
    return ok ~= false
end

function UI:OpenConfirm(text, onYes, onNo, returnMode, meta)
    self:Init()
    self.confirm:Open(text, onYes, onNo, returnMode, meta)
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

function UI:ConfirmCancelOwned(row)
    if not row or row.view ~= "owned" then
        self:SetMessage("Select an owned auction first.", true)
        return
    end
    if row.status == "sold" then
        self:SetMessage("That auction is sold; collect it at the mailbox.", true)
        return
    end
    if row.status == "expired" then
        self:SetMessage("That auction expired; collect it at the mailbox.", true)
        return
    end
    if ns.Manage and ns.Manage.EnsureCancelInfo then
        ns.Manage:EnsureCancelInfo(row)
    end
    if not row.canCancel then
        self:SetMessage("That auction cannot be cancelled right now.", true)
        return
    end
    ns.Manage:CancelOwned(row)
end

function UI:ConfirmCancelOwnedSelection(rows)
    if not rows or #rows == 0 then
        self:SetMessage("Select owned auctions first.", true)
        return
    end
    if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
        self:SetMessage("A bulk cancel is already in progress.", true)
        return
    end
    local eligible = {}
    local skipped = 0
    for _, row in ipairs(rows) do
        if not row or row.view ~= "owned" or not row.auctionID or row.status == "sold" or row.status == "expired" then
            skipped = skipped + 1
        else
            if ns.Manage and ns.Manage.EnsureCancelInfo then
                ns.Manage:EnsureCancelInfo(row)
            end
            if row.canCancel then
                eligible[#eligible + 1] = row
            else
                skipped = skipped + 1
            end
        end
    end
    if #eligible == 0 then
        self:SetMessage("No selected auctions can be cancelled right now.", true)
        return
    end
    if #eligible == 1 then
        self:ConfirmCancelOwned(eligible[1])
        return
    end
    local suffix = skipped > 0 and string.format(" (%d skipped).", skipped) or "."
    self:SetMessage(
        string.format("Confirm cancelling %d auctions in Blizzard's dialog%s y confirms.", #eligible, suffix)
    )
    ns.Manage:StartCancelJob(eligible)
end

local function itemBuyoutPromptText(job, row, waiting)
    local text = string.format(
        "Buy item %d of %d: %s for %s?",
        tonumber(job.index) or 1,
        tonumber(job.total) or 1,
        tostring(row.name or "item"),
        ns.Money.Format(row.buyout or 0)
    )
    if waiting then
        text = text .. "  [waiting]"
    end
    return text
end

function UI:ShowNextItemBuyoutPrompt(job, row, token, waiting)
    if not self.frame or not self:IsShown() or self.state.demo or not row or not job then
        return false
    end
    if not ns.Auction or ns.Auction.mode ~= "detail" then
        return false
    end
    if ns.Auction and ns.Auction.RefreshNextItemBuyoutPromptIfWaiting then
        return ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(job) and true or false
    end
    return false
end

function UI:RefreshNextItemBuyoutPrompt(job, row, token, waiting)
    if not ns.Auction or not ns.Auction.RefreshNextItemBuyoutPromptIfWaiting then
        return false
    end
    return ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(job) and true or false
end

function UI:ConfirmRaiseBid(row, amount)
    if not row or row.view ~= "bids" then
        self:SetMessage("Select a bid first.", true)
        return
    end
    amount = math.floor(tonumber(amount) or tonumber(row.minBid) or tonumber(row.price) or 0)
    if amount < 1 then
        self:SetMessage("That bid has no valid amount.", true)
        return
    end
    ns.Manage:RaiseBid(row, amount)
end

function UI:PromptCommodityQuantity(row, defaultQuantity)
    if not row or row.view ~= "commodity" then
        self:SetMessage("Select a commodity lot first.", true)
        return
    end
    local maxQuantity = ns.Auction:GetCommodityMaxQuantity()
    local explicit = tonumber(defaultQuantity)
    if explicit then
        defaultQuantity = math.max(1, math.floor(explicit))
    elseif ns.db and ns.db.buyQuantityAtPrice == false then
        defaultQuantity = 1
    else
        defaultQuantity = ns.Auction:GetCommodityPriceQuantity(row) or 1
    end
    if maxQuantity and defaultQuantity > maxQuantity then
        defaultQuantity = maxQuantity
    end
    defaultQuantity = math.max(1, math.floor(defaultQuantity))
    self.prompt:Open("qty", tostring(defaultQuantity), "qty", function(text)
        local quantity, err
        if text:match("^%s*$") then
            quantity = defaultQuantity
        else
            quantity, err = ns.Money.ParseQuantity(text, maxQuantity)
        end
        if not quantity then
            self:SetMessage(err or "Invalid quantity.", true)
            return
        end
        ns.Auction:StartCommodityPurchase(quantity)
    end, nil, true)
end

function UI:PromptItemQuantity(row, visualRows, defaultQuantity)
    if not row or row.view ~= "item" then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    local pool, maxQuantityOrErr = ns.Auction:GetItemBuyoutPool(row, visualRows)
    if not pool then
        self:SetMessage(maxQuantityOrErr or "No buyout auctions are available.", true)
        return
    end
    local maxQuantity = maxQuantityOrErr
    local requested = math.floor(tonumber(defaultQuantity) or 1)
    if requested < 1 then
        requested = 1
    end
    if requested > maxQuantity then
        requested = maxQuantity
    end
    self.prompt:Open("qty", tostring(requested), "qty", function(text)
        local quantity, err
        if text:match("^%s*$") then
            quantity = requested
        else
            quantity, err = ns.Money.ParseQuantity(text, maxQuantity)
        end
        if not quantity then
            self:SetMessage(err or "Invalid quantity.", true)
            return
        end
        self:ConfirmItemQuantityPurchase(row, quantity, visualRows)
    end, nil, true)
end

function UI:ConfirmItemQuantityPurchase(row, quantity, visualRows)
    local plan, err = ns.Auction:PlanItemQuantityPurchase(row, quantity, visualRows)
    if not plan then
        ns.Auction:Notify(err, true)
        return
    end
    local name = plan.name or "item"
    local text
    if plan.quantity == 1 then
        text = string.format(
            "Buy 1 %s for %s in Blizzard's dialog (y confirms).",
            name,
            ns.Money.Format(plan.totalCost)
        )
    elseif plan.restrictPrice or plan.singlePrice then
        text = string.format(
            "Buy %d %s at %s each for %s in Blizzard's dialog (y confirms each auction).",
            plan.quantity,
            name,
            ns.Money.Format(plan.price),
            ns.Money.Format(plan.totalCost)
        )
    else
        text = string.format(
            "Buy %d %s from selected prices for %s in Blizzard's dialog (y confirms each auction).",
            plan.quantity,
            name,
            ns.Money.Format(plan.totalCost)
        )
    end
    self:SetMessage(text)
    ns.Auction:StartItemBuyoutPlan(plan)
end

function UI:ConfirmBid(row, amount)
    if not row or row.view ~= "item" or not row.auctionID then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    amount = math.floor(tonumber(amount) or tonumber(row.bidAmount) or 0)
    if amount < 1 then
        self:SetMessage("That auction has no valid bid price.", true)
        return
    end
    ns.Auction:PromptBid(row.auctionID, amount)
end

function UI:ConfirmBuyout(row)
    if not row or row.view ~= "item" or not row.auctionID then
        self:SetMessage("Select an item auction first.", true)
        return
    end
    local amount = math.floor(tonumber(row.buyout) or 0)
    if amount < 1 then
        self:SetMessage("That auction has no valid buyout.", true)
        return
    end
    ns.Auction:PromptBuyout(row.auctionID, amount)
end

function UI:ShowCommodityQuote(quote)
    if not quote or not self:IsShown() then
        return
    end
    if not self:IsLive() or self.state.tab ~= "buy" then
        ns.Auction:CancelCommodityPurchase(true)
        return
    end
    if not quote.requireConfirm and not self:ConfirmRequired() then
        ns.Auction:ConfirmCommodityPurchase()
        return
    end
    local text
    if quote.source == "selection" then
        text = string.format(
            "Buy %dx %s across %d price lots for %s total (up to %s each)?",
            quote.quantity,
            tostring(quote.name or "commodity"),
            tonumber(quote.lotCount) or 1,
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(quote.maxPrice or quote.unitPrice)
        )
        if quote.estimatedTotal and quote.estimatedTotal ~= quote.totalPrice then
            text = text .. string.format(" Selected estimate: %s.", ns.Money.Format(quote.estimatedTotal))
        end
    else
        text = string.format(
            "Buy %dx %s for %s (%s each)?",
            quote.quantity,
            tostring(quote.name or "commodity"),
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(quote.unitPrice)
        )
    end
    local meta
    if quote.pluginBuyQueue then
        meta = {
            action = "buyout",
            visual = true,
            lots = tonumber(quote.quantity) or 1,
            source = "plugin-buy-queue",
            pluginBuyQueue = quote.pluginBuyQueue,
        }
    end
    self:OpenConfirm(text, function()
        ns.Auction:ConfirmCommodityPurchase()
    end, function()
        ns.Auction:CancelCommodityPurchase()
    end, nil, meta)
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

local function setItemComparison(tooltip, compare)
    if compare then
        local show = rawget(_G, "GameTooltip_ShowCompareItem")
        if type(show) == "function" then
            pcall(show, tooltip)
        end
    else
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
    end
end

function UI:ShowUpgradeTooltip(row, owner, compare)
    local tooltip = rawget(_G, "GameTooltip")
    if not tooltip or not row or not row.itemLink then
        return
    end
    if compare == nil then
        compare = shiftDown()
    end
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local linked = pcall(tooltip.SetHyperlink, tooltip, row.itemLink)
    if not linked then
        tooltip:AddLine(tostring(row.name or "?"))
    end
    tooltip:Show()
    setItemComparison(tooltip, compare == true)
end

function UI:IsShiftComparisonActive()
    return self.shiftCompareState == true
end

function UI:ClearShiftComparison()
    self.shiftTooltipRow = nil
    self.shiftTooltipOwner = nil
    local tooltip = rawget(_G, "GameTooltip")
    if tooltip then
        local hide = rawget(_G, "GameTooltip_HideShoppingTooltips")
        if type(hide) == "function" then
            pcall(hide, tooltip)
        end
        tooltip:Hide()
    end
end

function UI:UpdateShiftComparison(shiftOverride)
    local shift
    if type(shiftOverride) == "boolean" then
        shift = shiftOverride
    else
        shift = shiftDown()
    end
    local wasComparing = self.shiftCompareState == true
    self.shiftCompareState = shift

    if not self.frame or not self.frame:IsShown() or not self.state or self.state.demo then
        self:ClearShiftComparison()
        return
    end

    local panel = self:ShownPanel()
    if panel then
        self.shiftTooltipRow = nil
        self.shiftTooltipOwner = nil
        if panel.UpdateShiftComparison then
            panel:UpdateShiftComparison(shift)
        else
            self:ClearShiftComparison()
        end
        return
    end

    local blocked = (self.prompt and self.prompt:IsShown())
        or (self.confirm and self.confirm:IsShown())
        or (self.help and self.help:IsShown())
        or (self.sellForm and self.sellForm:IsShown())

    if not shift then
        if wasComparing or self.shiftTooltipRow or self.shiftTooltipOwner then
            self:ClearShiftComparison()
        end
        local hover = self.hoverUpgrade
        if
            wasComparing
            and not blocked
            and hover
            and hover.view == "upgrade"
            and hover.itemLink
            and self.hoverUpgradeRow
        then
            self:ShowUpgradeTooltip(hover, self.hoverUpgradeRow, false)
        end
        return
    end

    if blocked then
        self:ClearShiftComparison()
        return
    end

    local row = self.state:GetSelected()
    if not row or not row.itemLink then
        self:ClearShiftComparison()
        return
    end
    local rowFrame
    if self.list and self.list.rowFrames and self.list.state then
        local index = self.state.cursor - self.state.top + 1
        rowFrame = self.list.rowFrames[index]
    end
    local owner = rowFrame or self.frame
    if self.shiftTooltipRow == row and self.shiftTooltipOwner == owner then
        return
    end
    self:ClearShiftComparison()
    self.shiftTooltipRow = row
    self.shiftTooltipOwner = owner
    self:ShowUpgradeTooltip(row, owner, true)
end

function UI:ConfirmCommoditySelectionPurchase(rows)
    local plan, err = ns.Auction:PlanCommoditySelection(rows)
    if not plan then
        ns.Auction:Notify(err, true)
        return
    end
    if #plan.ownRows == 0 then
        ns.Auction:StartCommoditySelectionPurchase(rows)
        return
    end
    if plan.otherQuantity > 0 then
        self:SetMessage(
            string.format(
                "Confirm cancelling %d of your own lots in Blizzard's dialog (y confirms).",
                #plan.ownRows
            )
        )
    else
        self:SetMessage(
            string.format(
                "Confirm cancelling your %d own %s in Blizzard's dialog (y confirms).",
                #plan.ownRows,
                #plan.ownRows == 1 and "lot" or "lots"
            )
        )
    end
    ns.Auction:CancelOwnLotsAndPurchaseSelection(plan)
end

function UI:ConfirmItemSelectionPurchase(rows)
    if not rows or #rows == 0 then
        self:SetMessage("No auctions selected.", true)
        return
    end
    local pool, maxQuantityOrErr = ns.Auction:GetItemBuyoutPool(rows[1], rows)
    if not pool then
        self:SetMessage(maxQuantityOrErr or "No buyout auctions are available.", true)
        return
    end
    self:ConfirmItemQuantityPurchase(rows[1], maxQuantityOrErr, rows)
end

function UI:PrimaryAction(action, count)
    if self:BlockScanAction() then
        return
    end
    if self.state.demo then
        if action then
            self:DemoAction(action, count)
        else
            self:DemoPrimaryAction()
        end
        return
    end

    local tab = self.state.tab
    local row = self.state:GetSelected()

    if self:GetPluginTab(tab) then
        if self.state.visualAnchor and (action == nil or action == "buy" or action == "buyout") then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Actions and type(ns.Actions.RequestPluginBuy) == "function" then
                ns.Actions:RequestPluginBuy(selection)
            end
            return
        end
        if action ~= nil then
            self:SetMessage("Press Enter to open the selected item in Buy.", true)
            return
        end
        if not row or not row.name then
            self:SetMessage("No item selected.", true)
            return
        end
        self:PluginSearchBuy(row.name)
        return
    end

    if tab == "buy" then
        if not self:IsLive() then
            self:SetMessage("Live Buy is unavailable.", true)
            return
        end
        if ns.Auction:IsItemBuyoutActive() then
            self:SetMessage("A bulk buyout is in progress.", true)
            return
        end
        if not row then
            self:SetMessage("No row selected.", true)
            return
        end
        if self.state.visualAnchor and (action == nil or action == "buy" or action == "buyout") then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Auction.detail and ns.Auction.detail.isCommodity then
                self:ConfirmCommoditySelectionPurchase(selection)
            else
                self:ConfirmItemSelectionPurchase(selection)
            end
            return
        end
        if self.state.visualAnchor and action == "bid" then
            self:SetMessage("Buying is single-target only for bids. Esc leaves visual mode.", true)
            return
        end
        local explicitCount = tonumber(count)
        if explicitCount then
            explicitCount = math.max(1, math.floor(explicitCount))
        end
        if action == nil then
            if row.view == "browse" then
                ns.Auction:OpenItem(row)
            elseif row.view == "commodity" then
                self:PromptCommodityQuantity(row, explicitCount)
            elseif row.view == "item" then
                if (row.buyout or 0) > 0 then
                    self:PromptItemQuantity(row, nil, explicitCount)
                else
                    self:ConfirmBid(row)
                end
            end
            return
        end
        if action == "buy" or action == "buyout" then
            if row.view == "commodity" then
                self:PromptCommodityQuantity(row, explicitCount)
            elseif row.view == "item" then
                if action == "buy" and (row.buyout or 0) <= 0 then
                    self:ConfirmBid(row)
                elseif (row.buyout or 0) > 0 then
                    self:PromptItemQuantity(row, nil, explicitCount)
                else
                    self:ConfirmBuyout(row)
                end
            elseif row.view == "browse" then
                ns.Auction:OpenItem(row)
            end
            return
        end
        if action == "bid" then
            if row.view == "item" then
                self:ConfirmBid(row)
            else
                self:SetMessage("Select an item auction to bid; Enter opens a search row.", true)
            end
            return
        end
        self:SetMessage("Action not available in the Buy tab.", true)
        return
    end

    if tab == "sell" then
        if action ~= nil and action ~= "post" then
            self:SetMessage("Sell: p or right click opens the posting form.", true)
            return
        end
        local selection
        if self.state.visualAnchor then
            selection = self.state:GetSelection()
        elseif row then
            selection = { row }
        else
            selection = {}
        end
        if #selection == 0 then
            self:SetMessage("No bag item selected.", true)
            return
        end
        if self.state.visualAnchor then
            self.state:StopVisual()
            self:Refresh()
        end
        if #selection > 1 then
            ns.Sell:OpenBatchForm(selection)
        else
            ns.Sell:OpenForm(selection[1])
        end
        return
    end

    if tab == "owned" then
        if action == "cancel" or action == nil then
            if ns.Manage and ns.Manage.IsCancelJobActive and ns.Manage:IsCancelJobActive() then
                self:SetMessage("A bulk cancel is already in progress.", true)
                return
            end
            if self.state.visualAnchor then
                local selection = self.state:GetSelection()
                self.state:StopVisual()
                self:Refresh()
                self:ConfirmCancelOwnedSelection(selection)
                return
            end
            local explicitCount = tonumber(count)
            if explicitCount and explicitCount > 1 then
                local selection = {}
                local startIndex = self.state.cursor or 1
                local lastIndex = math.min(#self.state.rows, startIndex + explicitCount - 1)
                for index = startIndex, lastIndex do
                    if self.state.rows[index] then
                        selection[#selection + 1] = self.state.rows[index]
                    end
                end
                self:ConfirmCancelOwnedSelection(selection)
                return
            end
            self:ConfirmCancelOwned(row)
        else
            self:SetMessage("Owned: x/Enter/Space or right click cancels, r refreshes.", true)
        end
        return
    end

    if tab == "bids" then
        if action == nil or action == "bid" then
            self:ConfirmRaiseBid(row)
        elseif action == "buy" or action == "buyout" then
            if row and (row.buyout or 0) > 0 then
                self:ConfirmRaiseBid(row, row.buyout)
            else
                self:SetMessage("That bid has no buyout.", true)
            end
        else
            self:SetMessage("Bids: Enter/b raise, B buyout, r refresh.", true)
        end
        return
    end
end

function UI:HandleProtectedClick(kind)
    if not self.frame or not self.frame:IsShown() then
        return false
    end
    if kind == "confirm" then
        if self.confirm and self.confirm:IsShown() then
            self.confirm:Accept(true)
            return true
        end
    elseif kind == "post" then
        if
            self.sellForm
            and self.sellForm:IsShown()
            and self.sellForm.postButton
            and not self.sellForm.postButton.disabled
            and self.sellForm.Post
        then
            self.sellForm:Post()
            return true
        end
    end
    return false
end

function UI:MouseContextAction()
    if self:BlockScanAction() then
        return
    end
    local tab = self.state.tab
    if self:GetPluginTab(tab) then
        if self.state.visualAnchor then
            local selection = self.state:GetSelection()
            self.state:StopVisual()
            self:Refresh()
            if ns.Actions and type(ns.Actions.RequestPluginBuy) == "function" then
                ns.Actions:RequestPluginBuy(selection)
            end
            return
        end
        local row = self.state:GetSelected()
        if row and row.name then
            self:PluginSearchBuy(row.name)
        else
            self:SetMessage("No item selected.", true)
        end
        return
    end
    if tab ~= "buy" and tab ~= "sell" and tab ~= "owned" then
        return
    end
    if tab == "buy" and not self.state.demo and not self:IsLive() then
        self:SetMessage("Live Buy is unavailable.", true)
        return
    end

    local visual = self.state.visualAnchor ~= nil
    if self.state.demo then
        if visual then
            if tab == "buy" then
                self:DemoVisualAction("buy")
            elseif tab == "sell" then
                self:DemoVisualAction("post")
            elseif tab == "owned" then
                self:DemoVisualAction("cancel")
            end
            return
        end
        local row = self.state:GetSelected()
        if not row then
            self:SetMessage("No row selected.", true)
            return
        end
        if tab == "buy" then
            self:DemoAction(row.kind == "commodity" and "buy" or "buyout", 1)
        else
            self:DemoAction(tab == "sell" and "post" or "cancel", 1)
        end
        return
    end

    if tab == "buy" then
        self:PrimaryAction("buyout")
    elseif tab == "sell" then
        self:PrimaryAction("post")
    elseif tab == "owned" then
        self:PrimaryAction("cancel")
    end
end

function UI:SearchSelected()
    if self:BlockScanAction() then
        return
    end
    local row = self.state:GetSelected()
    if not row then
        self:SetMessage("No row selected.", true)
        return
    end
    self:RememberSearch(row.name or "")
    if self:IsLive() then
        ns.Auction:Search(row.name or "", true)
        return
    end
    self.state:SetSearch(row.name or "")
    self:SetMessage("Search: " .. (row.name or ""))
    self:Refresh()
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
    dealUniverseBaseCache = nil
    dealUniverseSnapshotCache = nil
    buyRowsSnapshotCache = nil
    itemMetaSnapshotCache = nil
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
