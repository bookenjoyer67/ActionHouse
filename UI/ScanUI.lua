local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local COLORS = ns.Theme:Current()

local ROOT_FRAME_STRATA = "FULLSCREEN_DIALOG"
local SCAN_SPINNER = { "|", "/", "-", "\\" }
local SCAN_BAR_WIDTH = 420

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local function S(value)
    return ns.Fonts:Scale(value)
end

local setColor = ns.SetTextColor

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
