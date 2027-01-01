local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local COLORS = ns.Theme:Current()

-- Keep the whole ActionHouse window and all of its relative-level children
-- permanently above Blizzard's auction house (including rebuilt widgets).
local ROOT_FRAME_LEVEL = 1000
local ROOT_FRAME_STRATA = "FULLSCREEN_DIALOG"

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local setColor = ns.SetTextColor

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
