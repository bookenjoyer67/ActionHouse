local ADDON_NAME, ns = ...

local Tutorial = ns.Tutorial or {}
ns.Tutorial = Tutorial

local TutorialLessons = ns.TutorialLessons
local CORE_ID = TutorialLessons.CORE_ID
local LESSONS = TutorialLessons.LESSONS

function Tutorial:ShowHub(view)
    self.hubMode = view.mode or "hub"
    if self.ui and self.ui.ShowTutorialHub then
        self.ui:ShowTutorialHub(view)
    end
end

function Tutorial:HubView(mode, lessonId)
    local db = self:GetDB() or { completed = {}, promptSeen = false }
    local position = self:Position()
    local primaryLesson
    local positionLesson = position and self:GetLesson(position.lesson) or nil
    local positionStep = positionLesson and positionLesson.steps[self:GetStepIndex(positionLesson, position.step)]
        or nil
    local firstIncomplete = self:FirstIncompleteLesson()
    if mode == "toc" and self.active then
        primaryLesson = "Back to current step"
    elseif positionStep then
        primaryLesson =
            string.format("Resume %s: %s", positionLesson.shortTitle or positionLesson.title, positionStep.title)
    elseif not firstIncomplete then
        primaryLesson = "Replay tutorial"
    elseif firstIncomplete.id == CORE_ID then
        primaryLesson = "Start tutorial"
    else
        primaryLesson = "Continue tutorial: " .. firstIncomplete.title
    end

    local lessons = {}
    for _, lesson in ipairs(LESSONS) do
        lessons[#lessons + 1] = {
            id = lesson.id,
            title = lesson.title,
            summary = lesson.summary,
            completed = db.completed[lesson.id] == true,
            current = self.active and self.lessonId == lesson.id,
        }
    end

    local origin = self.origin or self.pendingOrigin
    local closeLabel = "Close"
    local stayLabel
    if mode == "toc" and self.active then
        closeLabel = "Back to lesson"
    elseif self.session and origin and origin.shown then
        if origin.live then
            closeLabel = (ns.Compat:IsAuctionHouseOpen()) and "Return to live" or "Close"
        elseif origin.demo then
            closeLabel = "Return to demo"
        end
    end
    if mode == "complete" and self.session and origin and not origin.shown then
        stayLabel = "Keep demo open"
    end

    if mode == "complete" then
        local lesson = self:GetLesson(lessonId or LESSONS[#LESSONS].id) or LESSONS[#LESSONS]
        return {
            mode = "complete",
            lessonId = lesson.id,
            title = "Tutorial complete",
            body = "You finished every lesson in the tour. "
                .. (lesson.completeText or "")
                .. " Progress is saved for this account across all characters.",
            primaryLabel = "Replay tutorial",
            closeLabel = closeLabel,
            stayLabel = stayLabel,
            showLessons = true,
            lessons = lessons,
            completed = true,
        }
    end

    local body
    if mode == "toc" then
        body =
            "Jump to any lesson from the table of contents. Lessons play in order from there, and your current step is saved."
    else
        body =
            "Every lesson plays in order, from navigation through settings. Use the table of contents to jump to any lesson. Progress is saved for this account."
    end
    return {
        mode = mode == "toc" and "toc" or "hub",
        title = mode == "toc" and "Tutorial contents" or "ActionHouse tutorial",
        body = body,
        primaryLabel = primaryLesson,
        closeLabel = closeLabel,
        stayLabel = stayLabel,
        showLessons = true,
        lessons = lessons,
        completed = self:AllCompleted(),
    }
end

function Tutorial:PresentWelcome()
    if not self:ShouldPrompt() then
        return false
    end
    local db = self:GetDB()
    if not db then
        return false
    end
    db.promptSeen = true
    if self.ui and self.ui.CaptureTutorialOrigin then
        self.pendingOrigin = self.ui:CaptureTutorialOrigin()
    end
    self.session = false
    self.origin = nil
    return self:Start(CORE_ID, { resume = false }) == true
end

function Tutorial:OpenHub()
    local ui = self.ui
    if not ui then
        return
    end
    if self.active then
        self:SuspendActive()
    end

    if not self:IsSessionOpen() then
        if ui.IsShown and not ui:IsShown() then
            if ui.CaptureTutorialOrigin then
                self.pendingOrigin = ui:CaptureTutorialOrigin()
            else
                self.pendingOrigin = { shown = false }
            end
            ui:ShowDemo("buy")
        elseif ui.CaptureTutorialOrigin then
            self.pendingOrigin = ui:CaptureTutorialOrigin()
        end
    end
    self:ShowHub(self:HubView("hub"))
end

function Tutorial:OpenContents()
    if not self.active then
        self:OpenHub()
        return
    end
    self:SavePosition()
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    self:ShowHub(self:HubView("toc"))
end

function Tutorial:ShowCompletion(lesson)
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    self:ShowHub(self:HubView("complete", lesson.id))
end

function Tutorial:RenderCoach()
    local lesson = self:CurrentLesson()
    local step = self:CurrentStep()
    if not lesson or not step or not self.ui or not self.ui.ShowTutorialCoach then
        return
    end
    self.ui:ShowTutorialCoach({
        lessonId = lesson.id,
        lessonTitle = lesson.title,
        lessonIndex = lesson.index,
        lessonCount = #LESSONS,
        stepId = step.id,
        stepIndex = self.stepIndex,
        stepCount = #(lesson.steps or {}),
        title = step.title,
        text = step.text,
        action = step.action,
        hint = step.hint,
        info = step.info == true,
        target = step.target,
        paused = self.paused == true,
        feedback = self.feedbackText,
    })
end

function Tutorial:HubPrimary()
    if self.hubMode == "toc" and self.active then
        self:CloseHub()
        return true
    elseif self.hubMode == "complete" then
        return self:Start(CORE_ID, { resume = false })
    end
    local position = self:Position()
    if position then
        return self:Start(position.lesson, { resume = true })
    end
    local nextLesson = self:FirstIncompleteLesson()
    if nextLesson then
        return self:Start(nextLesson.id, { resume = false })
    end
    return self:Start(CORE_ID, { resume = false })
end

function Tutorial:SetPaused(paused)
    if not self.active then
        return
    end
    self.paused = paused and true or false
    self:RenderCoach()
end
