local ADDON_NAME, ns = ...

local TutorialPanel = {}
TutorialPanel.__index = TutorialPanel

ns.UI = ns.UI or {}
ns.UI.TutorialPanel = TutorialPanel

local COLORS = ns.Theme:Current()
local COACH_HEIGHT = 142
local COACH_TOP = 77
local HUB_WIDTH = 560
local HUB_HEIGHT = 392
local TOC_VISIBLE = 3

local function S(value)
    return ns.Fonts:Scale(value)
end

local function textFontSize(region)
    if region then
        local getFont = region.GetFont
        if type(getFont) == "function" then
            local ok, _, size = pcall(getFont, region)
            if ok and tonumber(size) and tonumber(size) > 0 then
                return tonumber(size)
            end
        end
    end
    return 13
end

local function estimateTextWidth(region)
    local text = region and region.GetText and region:GetText() or ""
    if text == "" then
        return 0
    end
    local estimated = #text * textFontSize(region) * 0.55
    if region and type(region.GetStringWidth) == "function" then
        local ok, measured = pcall(region.GetStringWidth, region)
        if ok and type(measured) == "number" and measured > estimated then
            return measured
        end
    end
    return estimated
end

local function measureWrappedHeight(region, minHeight, availableWidth)
    local text = region and region.GetText and region:GetText() or ""
    if text == "" or availableWidth <= 0 then
        return minHeight
    end
    if region and type(region.GetStringHeight) == "function" then
        local ok, measured = pcall(region.GetStringHeight, region)
        if ok and type(measured) == "number" and measured > 0 then
            return math.max(minHeight, measured + S(2))
        end
    end
    local fontSize = textFontSize(region)
    local charWidth = math.max(1, fontSize * 0.55)
    local perLine = math.max(1, math.floor(availableWidth / charWidth))
    local lines = math.max(1, math.ceil(#text / perLine))
    local lineHeight = math.max(fontSize * 1.25, 1)
    return math.max(minHeight, lines * lineHeight + S(2))
end

local setColor = ns.SetTextColor

local function styleButton(button, primary)
    if primary then
        button.bg:SetColorTexture(COLORS.gold[1] * 0.34, COLORS.gold[2] * 0.34, COLORS.gold[3] * 0.34, 0.96)
        setColor(button.label, COLORS.text)
    else
        button.bg:SetColorTexture(COLORS.tabInactiveBg[1], COLORS.tabInactiveBg[2], COLORS.tabInactiveBg[3], 0.7)
        setColor(button.label, COLORS.text)
    end
end

local function makeButton(parent, label, onClick, primary)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(80, 24)
    button:EnableMouse(true)
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    button.bg:SetColorTexture(COLORS.tabInactiveBg[1], COLORS.tabInactiveBg[2], COLORS.tabInactiveBg[3], 0.75)
    button.label = ns.Fonts:Create(button, "ARTWORK", "GameFontNormalSmall")
    button.label:SetAllPoints()
    button.label:SetJustifyH("CENTER")
    button.label:SetJustifyV("MIDDLE")
    button.label:SetWordWrap(false)
    button.label:SetText(label or "")
    button.primary = primary == true
    button.disabled = false
    button:SetScript("OnClick", function()
        if button.disabled or not button.onClick then
            return
        end
        button.onClick()
    end)
    button:SetScript("OnEnter", function()
        if button.disabled then
            return
        end
        styleButton(button, button.primary)
        button.bg:SetColorTexture(
            COLORS.cursorFill[1],
            COLORS.cursorFill[2],
            COLORS.cursorFill[3],
            math.max(COLORS.cursorFill[4] or 0.3, 0.45)
        )
    end)
    button:SetScript("OnLeave", function()
        styleButton(button, button.primary)
    end)
    button.onClick = onClick
    styleButton(button, primary)
    return button
end

function TutorialPanel:New(parent)
    local self = setmetatable({}, TutorialPanel)
    self.parent = parent
    self:CreateCoach(parent)
    self:CreateHub(parent)
    self:CreateHighlight(parent)
    self:Layout()
    return self
end

function TutorialPanel:Layout()
    if not self.coachFrame then
        return
    end

    local coach = self.coachFrame
    local parent = self.parent
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    coach.border:SetHeight(S(2))

    local coachWidth = parentWidth > 0 and (parentWidth - S(12) * 2) or 0
    local coachInnerWidth = math.max(S(80), coachWidth - S(12) * 2)

    local buttonGap = S(4)
    local buttonHeight = S(26)
    local buttonMargin = S(10)
    local buttonBottom = S(8)
    local headerHeight = S(14)
    local progressWidth = math.max(S(170), estimateTextWidth(coach.progress) + S(12))
    progressWidth = math.min(progressWidth, math.max(S(80), coachInnerWidth - S(120)))
    coach.progress:ClearAllPoints()
    coach.progress:SetPoint("TOPLEFT", S(12), -S(7))
    coach.progress:SetWidth(progressWidth)
    coach.progress:SetHeight(headerHeight)
    coach.title:ClearAllPoints()
    coach.title:SetPoint("TOPLEFT", coach.progress, "TOPRIGHT", S(10), 0)
    coach.title:SetPoint("TOPRIGHT", -S(12), -S(7))
    coach.title:SetHeight(headerHeight)

    local bodyTop = S(25)
    coach.body:ClearAllPoints()
    coach.body:SetPoint("TOPLEFT", S(12), -bodyTop)
    coach.body:SetPoint("TOPRIGHT", -S(12), -bodyTop)
    local bodyHeight = measureWrappedHeight(coach.body, S(38), coachInnerWidth)
    coach.body:SetHeight(bodyHeight)

    local actionTop = bodyTop + bodyHeight + S(1)
    coach.action:ClearAllPoints()
    coach.action:SetPoint("TOPLEFT", S(12), -actionTop)
    coach.action:SetPoint("TOPRIGHT", -S(12), -actionTop)
    local actionHeight = measureWrappedHeight(coach.action, S(26), coachInnerWidth)
    coach.action:SetHeight(actionHeight)

    local feedbackTop = actionTop + actionHeight + S(2)
    coach.feedback:ClearAllPoints()
    coach.feedback:SetPoint("TOPLEFT", S(12), -feedbackTop)
    coach.feedback:SetPoint("TOPRIGHT", -S(12), -feedbackTop)
    local feedbackHeight = measureWrappedHeight(coach.feedback, S(14), coachInnerWidth)
    coach.feedback:SetHeight(feedbackHeight)

    local coachHeight = math.max(S(COACH_HEIGHT), feedbackTop + feedbackHeight + S(2) + buttonHeight + buttonBottom)
    local coachTop = S(COACH_TOP)
    if parentHeight > 0 then
        coachTop = math.min(coachTop, math.max(S(12), parentHeight - S(12) - coachHeight))
    end
    coach:ClearAllPoints()
    coach:SetPoint("TOPLEFT", parent, "TOPLEFT", S(12), -coachTop)
    coach:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -S(12), -coachTop)
    coach:SetHeight(coachHeight)
    self.coachHeight = coachHeight
    self.coachTop = coachTop

    local anchor = coach.exitButton
    coach.exitButton:SetSize(S(48), buttonHeight)
    coach.exitButton:ClearAllPoints()
    coach.exitButton:SetPoint("BOTTOMRIGHT", -buttonMargin, buttonBottom)

    local function placeButton(button, width, visible)
        button:SetSize(S(width), buttonHeight)
        button:ClearAllPoints()
        if visible then
            button:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -buttonGap, 0)
            anchor = button
        end
    end
    placeButton(coach.skipButton, 86, true)
    placeButton(coach.contentsButton, 108, true)
    placeButton(coach.backButton, 58, self.coachView and (self.coachView.stepIndex or 1) > 1)
    placeButton(coach.continueButton, 90, self.coachView and self.coachView.info == true)

    local hub = self.hubFrame
    if not hub then
        return
    end

    parent = hub:GetParent()
    parentWidth = parent and parent.GetWidth and parent:GetWidth() or 0
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 0
    local baseWidth = S(HUB_WIDTH)
    local width = baseWidth
    if parentWidth > 0 then
        width = math.min(width, math.max(1, parentWidth - S(20)))
    end
    local widthFactor = width / math.max(1, baseWidth)
    local function W(value)
        return S(value) * widthFactor
    end
    local hubInnerWidth = math.max(S(80), width - W(20) * 2)
    local showLessons = self.hubView == nil or self.hubView.showLessons ~= false

    hub.top:SetHeight(S(2))
    hub.bottom:SetHeight(S(2))

    local titleTop = S(16)
    hub.title:ClearAllPoints()
    hub.title:SetPoint("TOPLEFT", W(20), -titleTop)
    hub.title:SetPoint("TOPRIGHT", -W(20), -titleTop)
    local titleHeight = measureWrappedHeight(hub.title, S(24), hubInnerWidth)
    hub.title:SetHeight(titleHeight)

    local bodyTop = titleTop + titleHeight + S(10)
    hub.body:ClearAllPoints()
    hub.body:SetPoint("TOPLEFT", W(20), -bodyTop)
    hub.body:SetPoint("TOPRIGHT", -W(20), -bodyTop)
    local bodyHeight = measureWrappedHeight(hub.body, S(50), hubInnerWidth)
    hub.body:SetHeight(bodyHeight)

    local progressTop = bodyTop + bodyHeight + S(2)
    hub.progress:ClearAllPoints()
    hub.progress:SetPoint("TOPLEFT", W(20), -progressTop)
    hub.progress:SetPoint("TOPRIGHT", -W(20), -progressTop)
    hub.progress:SetHeight(S(16))

    local buttonHeight = S(28)
    local primaryTop = progressTop + S(16) + S(4)
    local stayShown = hub.stay and hub.stay:IsShown()
    local stayWidth = W(132)
    local buttonGap = W(8)
    local availableButtonWidth = width - W(20) * 2 - (stayShown and (stayWidth + buttonGap) or 0)
    local maxPrimaryWidth = math.max(W(100), availableButtonWidth)
    local neededPrimaryWidth = estimateTextWidth(hub.primary.label) + W(24)
    local primaryWidth = math.min(maxPrimaryWidth, math.max(W(240), math.min(W(360), neededPrimaryWidth)))
    hub.primary:SetSize(primaryWidth, buttonHeight)
    hub.primary:ClearAllPoints()
    hub.primary:SetPoint("TOPLEFT", W(20), -primaryTop)
    hub.stay:SetSize(stayWidth, buttonHeight)
    hub.stay:ClearAllPoints()
    hub.stay:SetPoint("TOPLEFT", hub.primary, "TOPRIGHT", buttonGap, 0)

    local buttonsBottom = primaryTop + buttonHeight
    local labelTop = buttonsBottom + S(12)
    hub.lessonsLabel:ClearAllPoints()
    hub.lessonsLabel:SetPoint("TOPLEFT", W(20), -labelTop)
    hub.lessonsLabel:SetPoint("TOPRIGHT", -W(20), -labelTop)
    hub.lessonsLabel:SetHeight(S(16))

    local rowsTop = labelTop + S(16) + S(6)
    local naturalRowHeight = S(32)
    local naturalRowSpacing = S(36)
    local closeHeight = S(26)
    local closeBottom = S(14)
    local closeGap = S(10)

    local contentBottom = buttonsBottom
    if showLessons then
        contentBottom = math.max(
            contentBottom,
            rowsTop + (TOC_VISIBLE - 1) * naturalRowSpacing + naturalRowHeight
        )
    end
    local desiredHeight = contentBottom + closeGap + closeHeight + closeBottom
    local maxHeight = desiredHeight
    if parentHeight > 0 then
        maxHeight = math.max(1, parentHeight - S(20))
    end
    local height = math.min(desiredHeight, maxHeight)
    hub:SetSize(width, height)

    local rowHeight = naturalRowHeight
    local rowSpacing = naturalRowSpacing
    local visibleRows = TOC_VISIBLE
    if showLessons then
        local availableRows = height - closeBottom - closeHeight - closeGap - rowsTop
        local rowFontSize = textFontSize(hub.rows[1] and hub.rows[1].label)
        local minRowHeight = math.max(rowFontSize * 1.45, S(18))
        local rowGap = S(4)
        local naturalTotal = (TOC_VISIBLE - 1) * naturalRowSpacing + naturalRowHeight
        if availableRows < naturalTotal then
            local maxRows = math.max(1, math.floor((availableRows + rowGap) / (minRowHeight + rowGap)))
            visibleRows = math.min(TOC_VISIBLE, maxRows)
            if visibleRows > 1 then
                local function fitRowHeight(count)
                    local usable = availableRows - rowGap * (count - 1)
                    return math.max(minRowHeight, math.min(naturalRowHeight, usable / count))
                end
                rowHeight = fitRowHeight(visibleRows)
                rowSpacing = rowHeight + rowGap
                local total = visibleRows * rowHeight + (visibleRows - 1) * rowGap
                while visibleRows > 1 and total > availableRows do
                    visibleRows = visibleRows - 1
                    rowHeight = fitRowHeight(visibleRows)
                    rowSpacing = rowHeight + rowGap
                    total = visibleRows * rowHeight + (visibleRows - 1) * rowGap
                end
            else
                rowHeight = math.max(1, math.min(naturalRowHeight, math.max(availableRows, 1)))
                rowSpacing = naturalRowSpacing
            end
        end
    else
        visibleRows = TOC_VISIBLE
    end
    self.tocVisibleRows = visibleRows

    for index, row in ipairs(hub.rows or {}) do
        local y = -(rowsTop + (index - 1) * rowSpacing)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", W(20), y)
        row:SetPoint("TOPRIGHT", -W(20), y)
        row:SetHeight(rowHeight)
        row.accent:SetWidth(S(2))
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", W(12), 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -(W(140) + W(18)), 0)
        row.status:ClearAllPoints()
        row.status:SetPoint("RIGHT", -W(10), 0)
        row.status:SetWidth(W(140))
    end

    hub.close:SetSize(math.min(W(150), math.max(W(80), width - W(40))), closeHeight)
    hub.close:ClearAllPoints()
    hub.close:SetPoint("BOTTOMRIGHT", -W(20), closeBottom)

    if self.highlight and self.highlight.edges then
        for index, edge in ipairs(self.highlight.edges) do
            if index <= 2 then
                edge:SetHeight(S(2))
            else
                edge:SetWidth(S(2))
            end
        end
    end

    if self.hubView and self.hubView.showLessons then
        self:RenderHubLessons()
    end
end

function TutorialPanel:GetContentInset()
    return (self.coachTop or S(COACH_TOP)) + (self.coachHeight or S(COACH_HEIGHT)) + S(6)
end

function TutorialPanel:CreateCoach(parent)
    local frame = CreateFrame("Frame", nil, parent)
    self.coachFrame = frame
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -COACH_TOP)
    frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -COACH_TOP)
    frame:SetHeight(COACH_HEIGHT)
    frame:SetFrameLevel(parent:GetFrameLevel() + 75)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", function()
        if ns.UI and ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end)
    frame:Hide()

    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    frame.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    frame.border = frame:CreateTexture(nil, "BORDER")
    frame.border:SetPoint("TOPLEFT")
    frame.border:SetPoint("TOPRIGHT")
    frame.border:SetHeight(2)
    frame.border:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.9)

    frame.progress = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalSmall")
    frame.progress:SetPoint("TOPLEFT", 12, -7)
    frame.progress:SetPoint("TOPRIGHT", -210, -7)
    frame.progress:SetHeight(14)
    frame.progress:SetJustifyH("LEFT")
    frame.progress:SetWordWrap(false)

    frame.title = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalSmall")
    frame.title:SetPoint("TOPLEFT", 200, -7)
    frame.title:SetPoint("TOPRIGHT", -12, -7)
    frame.title:SetHeight(14)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)

    frame.body = ns.Fonts:Create(frame, "ARTWORK", "ChatFontNormal")
    frame.body:SetPoint("TOPLEFT", 12, -25)
    frame.body:SetPoint("TOPRIGHT", -12, -25)
    frame.body:SetHeight(38)
    frame.body:SetJustifyH("LEFT")
    frame.body:SetJustifyV("TOP")
    frame.body:SetWordWrap(true)

    frame.action = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalSmall")
    frame.action:SetPoint("TOPLEFT", 12, -64)
    frame.action:SetPoint("TOPRIGHT", -12, -64)
    frame.action:SetHeight(26)
    frame.action:SetJustifyH("LEFT")
    frame.action:SetJustifyV("TOP")
    frame.action:SetWordWrap(true)

    frame.feedback = ns.Fonts:Create(frame, "ARTWORK", "GameFontHighlightSmall")
    frame.feedback:SetPoint("TOPLEFT", 12, -92)
    frame.feedback:SetPoint("TOPRIGHT", -12, -92)
    frame.feedback:SetHeight(14)
    frame.feedback:SetJustifyH("LEFT")
    frame.feedback:SetWordWrap(true)

    local function coachButton(label, onClick, primary)
        local button = makeButton(frame, label, onClick, primary == true)
        button:SetHeight(26)
        return button
    end
    frame.exitButton = coachButton("Exit", function()
        if ns.Tutorial then
            ns.Tutorial:Exit()
        end
    end)
    frame.exitButton:SetWidth(48)

    frame.skipButton = coachButton("Skip", function()
        if ns.Tutorial then
            ns.Tutorial:Skip()
        end
    end)
    frame.skipButton:SetWidth(86)

    frame.contentsButton = coachButton("Contents", function()
        if ns.Tutorial then
            ns.Tutorial:OpenContents()
        end
    end)
    frame.contentsButton:SetWidth(108)

    frame.backButton = coachButton("Back", function()
        if ns.Tutorial then
            ns.Tutorial:Back()
        end
    end)
    frame.backButton:SetWidth(58)

    frame.continueButton = coachButton("Continue", function()
        if ns.Tutorial then
            ns.Tutorial:Continue()
        end
    end, true)
    frame.continueButton:SetWidth(90)

    self.coachButtons = {
        frame.continueButton,
        frame.backButton,
        frame.contentsButton,
        frame.skipButton,
        frame.exitButton,
    }
    self:StyleCoach()
end

function TutorialPanel:CreateHighlight(parent)
    local highlight = CreateFrame("Frame", nil, parent)
    self.highlight = highlight
    highlight:SetFrameLevel(parent:GetFrameLevel() + 65)
    highlight:EnableMouse(false)
    highlight:Hide()
    highlight.edges = {}
    local anchors = {
        { "TOPLEFT", "TOPRIGHT" },
        { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" },
        { "TOPRIGHT", "BOTTOMRIGHT" },
    }
    for index, pair in ipairs(anchors) do
        local edge = highlight:CreateTexture(nil, "BORDER")
        edge:SetPoint(pair[1])
        edge:SetPoint(pair[2])
        if index <= 2 then
            edge:SetHeight(2)
        else
            edge:SetWidth(2)
        end
        edge:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.9)
        highlight.edges[index] = edge
    end
end

function TutorialPanel:CreateHub(parent)
    local frame = CreateFrame("Frame", nil, parent)
    self.hubFrame = frame
    frame:SetSize(HUB_WIDTH, HUB_HEIGHT)
    frame:SetPoint("CENTER", parent, "CENTER", 0, 20)
    frame:SetFrameLevel(parent:GetFrameLevel() + 85)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseDown", function()
        if ns.UI and ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleHubWheel(delta)
    end)
    frame:Hide()

    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    frame.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    frame.top = frame:CreateTexture(nil, "BORDER")
    frame.top:SetPoint("TOPLEFT")
    frame.top:SetPoint("TOPRIGHT")
    frame.top:SetHeight(2)
    frame.top:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.95)
    frame.bottom = frame:CreateTexture(nil, "BORDER")
    frame.bottom:SetPoint("BOTTOMLEFT")
    frame.bottom:SetPoint("BOTTOMRIGHT")
    frame.bottom:SetHeight(2)
    frame.bottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    frame.title = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 20, -16)
    frame.title:SetPoint("TOPRIGHT", -20, -16)
    frame.title:SetHeight(24)
    frame.title:SetJustifyH("LEFT")

    frame.body = ns.Fonts:Create(frame, "ARTWORK", "GameFontHighlight")
    frame.body:SetPoint("TOPLEFT", 20, -50)
    frame.body:SetPoint("TOPRIGHT", -20, -50)
    frame.body:SetHeight(50)
    frame.body:SetJustifyH("LEFT")
    frame.body:SetJustifyV("TOP")
    frame.body:SetWordWrap(true)

    frame.progress = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalSmall")
    frame.progress:SetPoint("TOPLEFT", 20, -102)
    frame.progress:SetPoint("TOPRIGHT", -20, -102)
    frame.progress:SetHeight(16)
    frame.progress:SetJustifyH("LEFT")
    frame.progress:SetWordWrap(false)

    frame.primary = makeButton(frame, "Start", function()
        if ns.Tutorial then
            ns.Tutorial:HubPrimary()
        end
    end, true)
    frame.primary:SetSize(240, 28)
    frame.primary:SetPoint("TOPLEFT", 20, -122)

    frame.stay = makeButton(frame, "Keep demo open", function()
        if ns.Tutorial then
            ns.Tutorial:KeepDemo()
        end
    end, false)
    frame.stay:SetSize(132, 28)
    frame.stay:SetPoint("TOPLEFT", frame.primary, "TOPRIGHT", 8, 0)
    frame.stay:Hide()

    frame.lessonsLabel = ns.Fonts:Create(frame, "ARTWORK", "GameFontNormalSmall")
    frame.lessonsLabel:SetPoint("TOPLEFT", 20, -162)
    frame.lessonsLabel:SetPoint("TOPRIGHT", -20, -162)
    frame.lessonsLabel:SetHeight(16)
    frame.lessonsLabel:SetText("TABLE OF CONTENTS   ·   j/k or wheel scroll, click to open")
    frame.lessonsLabel:SetJustifyH("LEFT")
    frame.lessonsLabel:SetWordWrap(false)
    setColor(frame.lessonsLabel, COLORS.gold)

    frame.rows = {}
    for index = 1, TOC_VISIBLE do
        local row = CreateFrame("Button", nil, frame)
        row:SetPoint("TOPLEFT", 20, -184 - ((index - 1) * 36))
        row:SetPoint("TOPRIGHT", -20, -184 - ((index - 1) * 36))
        row:SetHeight(32)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            if self.wheelTarget and self.wheelTarget ~= row then
                return
            end
            self:HandleHubWheel(delta)
        end)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(COLORS.tabInactiveBg[1], COLORS.tabInactiveBg[2], COLORS.tabInactiveBg[3], 0.65)
        row.accent = row:CreateTexture(nil, "BORDER")
        row.accent:SetPoint("TOPLEFT")
        row.accent:SetPoint("BOTTOMLEFT")
        row.accent:SetWidth(2)
        row.label = ns.Fonts:Create(row, "ARTWORK", "GameFontNormalSmall")
        row.label:SetPoint("LEFT", 12, 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -150, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row.status = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.status:SetPoint("RIGHT", -10, 0)
        row.status:SetWidth(140)
        row.status:SetJustifyH("RIGHT")
        row.data = false
        row.lessonId = false
        row:SetScript("OnClick", function()
            if type(row.lessonId) == "string" and ns.Tutorial then
                ns.Tutorial:Start(row.lessonId, { resume = false })
            end
        end)
        row:SetScript("OnEnter", function()
            self.wheelTarget = row
            if ns.UI then
                ns.UI.wheelHoverTarget = row
            end
            row.bg:SetColorTexture(COLORS.cursorFill[1], COLORS.cursorFill[2], COLORS.cursorFill[3], 0.32)
        end)
        row:SetScript("OnLeave", function()
            if self.wheelTarget == row then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row then
                    ns.UI.wheelHoverTarget = nil
                end
            end
            self:StyleHubRow(row)
        end)
        frame.rows[index] = row
    end

    frame.close = makeButton(frame, "Close", function()
        if ns.Tutorial then
            ns.Tutorial:CloseHub()
        end
    end, false)
    frame.close:SetSize(150, 26)
    frame.close:SetPoint("BOTTOMRIGHT", -20, 14)
end

function TutorialPanel:StyleCoach()
    local frame = self.coachFrame
    if not frame then
        return
    end
    frame.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    frame.border:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.9)
    setColor(frame.progress, COLORS.gold)
    setColor(frame.title, COLORS.gold)
    setColor(frame.body, COLORS.text)
    setColor(frame.action, COLORS.gold)
    setColor(frame.feedback, COLORS.dim)
    for _, button in ipairs(self.coachButtons or {}) do
        styleButton(button, button.primary)
    end
end

function TutorialPanel:StyleHubRow(row)
    if not row then
        return
    end
    if type(row.data) == "table" and row.data.current then
        row.bg:SetColorTexture(COLORS.cursorFill[1], COLORS.cursorFill[2], COLORS.cursorFill[3], 0.3)
        row.accent:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.95)
        setColor(row.status, COLORS.gold)
    elseif type(row.data) == "table" and row.data.completed then
        row.bg:SetColorTexture(COLORS.tabInactiveBg[1], COLORS.tabInactiveBg[2], COLORS.tabInactiveBg[3], 0.45)
        row.accent:SetColorTexture(COLORS.green[1], COLORS.green[2], COLORS.green[3], 0.85)
        setColor(row.status, COLORS.green)
    else
        row.bg:SetColorTexture(COLORS.tabInactiveBg[1], COLORS.tabInactiveBg[2], COLORS.tabInactiveBg[3], 0.65)
        row.accent:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
        setColor(row.status, COLORS.dim)
    end
    setColor(row.label, COLORS.text)
end

function TutorialPanel:StyleHub()
    local frame = self.hubFrame
    if not frame then
        return
    end
    frame.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    frame.top:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.95)
    frame.bottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    setColor(frame.title, COLORS.gold)
    setColor(frame.body, COLORS.text)
    setColor(frame.progress, COLORS.dim)
    setColor(frame.lessonsLabel, COLORS.gold)
    styleButton(frame.primary, true)
    styleButton(frame.stay, false)
    styleButton(frame.close, false)
    for _, row in ipairs(frame.rows or {}) do
        self:StyleHubRow(row)
    end
end

function TutorialPanel:ApplyTheme()
    if not self.coachFrame then
        return
    end
    self:StyleCoach()
    self:StyleHub()
    for _, edge in ipairs(self.highlight.edges or {}) do
        edge:SetColorTexture(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.9)
    end
end

function TutorialPanel:ResolveTarget(target)
    local ui = ns.UI
    if not target or not ui then
        return nil
    end
    if target == "list" then
        return ui.content
    elseif target == "search" then
        return ui.searchBar
    elseif target == "status" then
        return ui.statusBar
    elseif target == "tabs" then
        return ui.tabBar
    elseif target == "prompt" then
        return ui.prompt and ui.prompt.frame or nil
    elseif target == "sellform" then
        return ui.sellForm and ui.sellForm.frame or nil
    end
    local tab = target:match("^tabs:(.+)$")
    if tab then
        return ui.tabButtons and ui.tabButtons[tab] or ui.tabBar
    end
    return nil
end

function TutorialPanel:UpdateHighlight(target)
    local highlight = self.highlight
    if not highlight then
        return
    end
    local region = self:ResolveTarget(target)
    if not region or not self.coachFrame:IsShown() then
        highlight:Hide()
        return
    end
    highlight:ClearAllPoints()
    highlight:SetPoint("TOPLEFT", region, "TOPLEFT", -S(2), S(2))
    highlight:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", S(2), -S(2))
    highlight:Show()
end

function TutorialPanel:ShowCoach(view)
    local frame = self.coachFrame
    if not frame then
        return
    end
    if self.hubFrame and self.hubFrame:IsShown() then
        self:HideHub()
    end
    self.coachView = view
    frame.progress:SetText(
        string.format(
            "Lesson %d/%d  ·  Step %d/%d",
            view.lessonIndex or 1,
            view.lessonCount or 1,
            view.stepIndex,
            view.stepCount
        )
    )
    frame.title:SetText(view.title or "")
    frame.body:SetText(view.text or "")
    frame.action:SetText(view.action or "")
    if view.paused then
        frame.feedback:SetText("Paused in combat — the lesson resumes when combat ends.")
        setColor(frame.feedback, COLORS.gold)
    elseif view.feedback and view.feedback ~= "" then
        frame.feedback:SetText(view.feedback)
        setColor(frame.feedback, COLORS.red)
    else
        frame.feedback:SetText(view.info and "Click Continue or finish the reading at your own pace." or "")
        setColor(frame.feedback, COLORS.dim)
    end
    frame.continueButton:SetShown(view.info == true)
    frame.backButton:SetShown((view.stepIndex or 1) > 1)
    frame.skipButton:Show()
    frame.contentsButton:Show()
    frame.exitButton:Show()
    self:Layout()
    frame:Show()
    if ns.UI and ns.UI.SetTutorialInset then
        ns.UI:SetTutorialInset(true)
    end
    self:UpdateHighlight(view.target)
end

function TutorialPanel:HideCoach()
    if self.coachFrame then
        self.coachFrame:Hide()
    end
    if self.highlight then
        self.highlight:Hide()
    end
    if ns.UI and ns.UI.SetTutorialInset then
        ns.UI:SetTutorialInset(false)
    end
end

function TutorialPanel:RenderHubLessons()
    local frame = self.hubFrame
    local view = self.hubView
    if not frame or not view then
        return
    end
    local lessons = view.showLessons and view.lessons or {}
    local visible = math.max(1, math.min(TOC_VISIBLE, self.tocVisibleRows or TOC_VISIBLE))
    local maxScroll = math.max(1, #lessons - visible + 1)
    if type(self.tocScroll) ~= "number" then
        self.tocScroll = 1
    end
    self.tocScroll = math.max(1, math.min(self.tocScroll, maxScroll))

    for index = 1, TOC_VISIBLE do
        local row = frame.rows[index]
        local data = index <= visible and lessons[self.tocScroll + index - 1] or nil
        if row then
            if data then
                row.data = data
                row.lessonId = data.id
                row.label:SetText(data.title or data.id)
                if data.current then
                    row.status:SetText("CURRENT")
                elseif data.completed then
                    row.status:SetText("DONE · REPLAY")
                else
                    row.status:SetText("START")
                end
                row:Show()
                self:StyleHubRow(row)
            else
                row.data = false
                row.lessonId = false
                row:Hide()
            end
        end
    end

    local done = ns.Tutorial and ns.Tutorial:CompletionCount() or 0
    local total = ns.Tutorial and #ns.Tutorial:Lessons() or #lessons
    local suffix = ""
    if #lessons > visible then
        local first = self.tocScroll
        local last = math.min(#lessons, first + visible - 1)
        suffix = string.format("   ·   Lessons %d-%d of %d", first, last, #lessons)
    end
    frame.progress:SetText(string.format("Account progress: %d of %d lessons completed%s", done, total, suffix))
    setColor(frame.progress, COLORS.dim)
end

function TutorialPanel:HandleHubWheel(delta)
    if ns.UI and ns.UI.HandleZoomWheel and ns.UI:HandleZoomWheel(delta) then
        return
    end
    self:ScrollToc((delta or 0) > 0 and -1 or 1)
end

function TutorialPanel:ScrollToc(delta)
    local frame = self.hubFrame
    local view = self.hubView
    if not frame or not frame:IsShown() or not view or not view.showLessons then
        return
    end
    local count = #(view.lessons or {})
    local visible = math.max(1, math.min(TOC_VISIBLE, self.tocVisibleRows or TOC_VISIBLE))
    local maxScroll = math.max(1, count - visible + 1)
    local nextScroll = math.max(1, math.min(maxScroll, (self.tocScroll or 1) + (delta or 0)))
    if nextScroll ~= self.tocScroll then
        self.tocScroll = nextScroll
        self:RenderHubLessons()
    end
end

function TutorialPanel:ShowHub(view)
    local frame = self.hubFrame
    if not frame then
        return
    end
    self:StyleCoach()
    self.coachFrame:Hide()
    self.highlight:Hide()
    if ns.UI and ns.UI.SetTutorialInset then
        ns.UI:SetTutorialInset(false)
    end

    self.hubView = view
    frame.title:SetText(view.title or "ActionHouse tutorial")
    frame.body:SetText(view.body or "")
    frame.primary.label:SetText(view.primaryLabel or "Start")
    frame.close.label:SetText(view.closeLabel or "Close")

    self.tocScroll = 1
    if view.showLessons then
        frame.lessonsLabel:SetText("TABLE OF CONTENTS   ·   j/k or wheel scroll, click to open")
        frame.lessonsLabel:Show()
        if view.stayLabel then
            frame.stay.label:SetText(view.stayLabel)
            frame.stay:Show()
        else
            frame.stay:Hide()
        end
    else
        frame.progress:SetText("")
        frame.lessonsLabel:Hide()
        frame.stay:Hide()
        for _, row in ipairs(frame.rows) do
            row.data = false
            row.lessonId = false
            row:Hide()
        end
    end

    self:Layout()
    if view.showLessons then
        local visible = math.max(1, math.min(TOC_VISIBLE, self.tocVisibleRows or TOC_VISIBLE))
        if view.mode == "toc" then
            for index, lesson in ipairs(view.lessons or {}) do
                if lesson.current then
                    self.tocScroll = math.max(1, index - visible + 1)
                end
            end
        elseif view.mode == "complete" then
            local count = #(view.lessons or {})
            self.tocScroll = math.max(1, count - visible + 1)
        end
        self:RenderHubLessons()
    end
    frame:Show()
    local ui = ns.UI
    if ui and ui.state then
        if ui.state.mode ~= "TUTORIAL" then
            self.previousMode = ui.state.mode
        end
        ui.state.mode = "TUTORIAL"
        if ui.UpdateStatus then
            ui:UpdateStatus()
        end
        if ui.FocusKeys then
            ui:FocusKeys()
        end
    end
end

function TutorialPanel:HideHub()
    if self.hubFrame then
        self.hubFrame:Hide()
    end
    local ui = ns.UI
    if ui and ui.state and ui.state.mode == "TUTORIAL" then
        local returnMode = self.previousMode
        if type(returnMode) ~= "string" or returnMode == "TUTORIAL" then
            returnMode = "NORMAL"
        end
        ui.state.mode = returnMode
        if ui.UpdateStatus then
            ui:UpdateStatus()
        end
        if ui.FocusKeys then
            ui:FocusKeys()
        end
    end
    self.previousMode = nil
end

function TutorialPanel:HideAll()
    if self.coachFrame then
        self.coachFrame:Hide()
    end
    if self.hubFrame then
        self.hubFrame:Hide()
    end
    if self.highlight then
        self.highlight:Hide()
    end
    if ns.UI and ns.UI.SetTutorialInset then
        ns.UI:SetTutorialInset(false)
    end
    local ui = ns.UI
    if ui and ui.state and ui.state.mode == "TUTORIAL" then
        local returnMode = self.previousMode
        if type(returnMode) ~= "string" or returnMode == "TUTORIAL" then
            returnMode = "NORMAL"
        end
        ui.state.mode = returnMode
        if ui.UpdateStatus then
            ui:UpdateStatus()
        end
    end
    self.previousMode = nil
end

function TutorialPanel:IsHubShown()
    return self.hubFrame and self.hubFrame:IsShown()
end

function TutorialPanel:Key(token)
    if token == "Esc" then
        if ns.Tutorial then
            ns.Tutorial:CloseHub(true)
        end
        return true
    elseif token == "q" or token == "Q" then
        if ns.Tutorial then
            ns.Tutorial:CloseHub()
        end
        return true
    elseif token == "Enter" or token == "Space" then
        if ns.Tutorial then
            ns.Tutorial:HubPrimary()
        end
        return true
    end
    if self.hubView and self.hubView.showLessons then
        if token == "j" or token == "Down" then
            self:ScrollToc(1)
        elseif token == "k" or token == "Up" then
            self:ScrollToc(-1)
        elseif token == "C-d" or token == "PageDown" then
            self:ScrollToc((self.tocVisibleRows or TOC_VISIBLE) - 1)
        elseif token == "C-u" or token == "PageUp" then
            self:ScrollToc(-((self.tocVisibleRows or TOC_VISIBLE) - 1))
        elseif token == "g" or token == "Home" then
            self:ScrollToc(-999)
        elseif token == "G" or token == "End" then
            self:ScrollToc(999)
        end
    end
    return true
end
