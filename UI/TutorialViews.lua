local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local TutorialPanel = ns.UI.TutorialPanel or {}
TutorialPanel.__index = TutorialPanel
ns.UI.TutorialPanel = TutorialPanel

local internal = TutorialPanel.internal or {}
TutorialPanel.internal = internal

local COLORS = internal.COLORS
local TOC_VISIBLE = internal.TOC_VISIBLE
local S = internal.S
local setColor = internal.setColor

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
