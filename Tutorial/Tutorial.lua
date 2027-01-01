local ADDON_NAME, ns = ...

local Tutorial = ns.Tutorial or {}
ns.Tutorial = Tutorial

local SCHEMA_VERSION = 1
local TOUR_REVISION = 2

local TutorialLessons = ns.TutorialLessons
local CORE_ID = TutorialLessons.CORE_ID
local LESSONS = TutorialLessons.LESSONS
local LESSON_BY_ID = TutorialLessons.LESSONS_BY_ID

local function copyEvent(event)
    local copy = {}
    for key, value in pairs(event or {}) do
        copy[key] = value
    end
    return copy
end

function Tutorial:Lessons()
    return LESSONS
end

function Tutorial:GetLesson(id)
    return LESSON_BY_ID[id or CORE_ID]
end

function Tutorial:GetDB()
    local account = ns.db
    if type(account) ~= "table" then
        return nil
    end
    if type(account.tutorial) ~= "table" then
        account.tutorial = {}
    end
    local db = account.tutorial
    if type(db.completed) ~= "table" then
        db.completed = {}
    end
    if db.promptSeen == nil then
        db.promptSeen = false
    end
    if type(db.version) ~= "number" then
        db.version = SCHEMA_VERSION
    end
    return db
end

function Tutorial:IsActive()
    return self.active == true
end

function Tutorial:IsSettingUp()
    return self.settingUp == true
end

function Tutorial:IsSessionOpen()
    return self.session == true
end

function Tutorial:CurrentLesson()
    return self.active and self.lessonId and self:GetLesson(self.lessonId) or nil
end

function Tutorial:CurrentStep()
    local lesson = self:CurrentLesson()
    if not lesson then
        return nil
    end
    return lesson.steps[self.stepIndex]
end

function Tutorial:GetStepIndex(lesson, stepId)
    for index, step in ipairs(lesson.steps or {}) do
        if step.id == stepId then
            return index
        end
    end
    return nil
end

function Tutorial:Position()
    local db = self:GetDB()
    local position = db and db.position
    if type(position) ~= "table" then
        return nil
    end
    local lesson = self:GetLesson(position.lesson)
    if not lesson or not self:GetStepIndex(lesson, position.step) then
        return nil
    end
    return { lesson = lesson.id, step = position.step }
end

function Tutorial:ShouldPrompt()
    local db = self:GetDB()
    return db ~= nil and db.promptSeen ~= true and not self.active and not self.session
end

function Tutorial:ShowUpdateNotice()
    local db = self:GetDB()
    if not db or db.promptSeen ~= true or self.active or self.session then
        return false
    end
    local revision = tonumber(db.revision) or 1
    if revision >= TOUR_REVISION then
        return false
    end
    db.revision = TOUR_REVISION
    ns:Print(
        "the tutorial has been updated with current controls, buying, filters, and cancellation. Run |cffffff00:tutorial|r to take another look."
    )
    return true
end

function Tutorial:SavePosition()
    local db = self:GetDB()
    local lesson = self:CurrentLesson()
    local step = self:CurrentStep()
    if not db then
        return
    end
    if lesson and step then
        db.position = { lesson = lesson.id, step = step.id }
    end
    db.version = SCHEMA_VERSION
end

function Tutorial:CurrentTheme()
    local db = self:GetDB()
    if ns.Theme and type(ns.Theme.Name) == "function" then
        local ok, name = pcall(ns.Theme.Name, ns.Theme)
        if ok and type(name) == "string" then
            return name
        end
    end
    return db and db.theme or nil
end

function Tutorial:RestoreTheme()
    local name = self.themeBefore
    self.themeBefore = nil
    if not name or not ns.Theme or type(ns.Theme.Set) ~= "function" then
        return
    end
    pcall(ns.Theme.Set, ns.Theme, name, true, true)
end

function Tutorial:SuspendActive()
    if not self.active then
        return
    end
    self:SavePosition()
    self:RestoreTheme()
    self.active = false
    self.attempts = 0
    self.paused = false
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
end

function Tutorial:FirstIncompleteLesson()
    local db = self:GetDB()
    if not db then
        return LESSONS[1]
    end
    for _, lesson in ipairs(LESSONS) do
        if not db.completed[lesson.id] then
            return lesson
        end
    end
    return nil
end

function Tutorial:AllCompleted()
    return self:FirstIncompleteLesson() == nil
end

function Tutorial:CompleteLesson()
    local lesson = self:CurrentLesson()
    if not lesson then
        self.active = false
        return
    end
    local db = self:GetDB()
    if db then
        db.completed[lesson.id] = true
        if db.position and db.position.lesson == lesson.id then
            db.position = nil
        end
        db.version = SCHEMA_VERSION
    end
    self:RestoreTheme()
    local nextLesson = LESSONS[lesson.index + 1]
    if nextLesson then
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        local ok = self:Start(nextLesson.id, { resume = false })
        if ok then
            return
        end
    end
    self:ShowCompletion(lesson)
end

function Tutorial:EnterLesson(lessonId, opts)
    opts = opts or {}
    local lesson = self:GetLesson(lessonId)
    if not lesson then
        return false, "Unknown tutorial lesson: " .. tostring(lessonId)
    end
    local ui = self.ui or ns.UI
    if not ui then
        return false, "Tutorial UI is unavailable."
    end
    if ui.CanUse and not ui:CanUse() then
        return false
    end

    local hadSession = self.session == true
    if self.active then
        self:SuspendActive()
    end
    if not self.session then
        if self.pendingOrigin then
            self.origin = self.pendingOrigin
        elseif ui.CaptureTutorialOrigin then
            self.origin = ui:CaptureTutorialOrigin()
        end
        self.pendingOrigin = nil
        self.session = true
    end

    local index = 1
    if opts.resume ~= false then
        local position = self:Position()
        if position and position.lesson == lesson.id then
            index = self:GetStepIndex(lesson, position.step) or 1
        end
    end

    self.themeBefore = nil
    self.active = true
    self.lessonId = lesson.id
    self.stepIndex = index
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if lesson.restoreTheme then
        self.themeBefore = self:CurrentTheme()
    end

    if ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    self.settingUp = true
    local ok, err = true, nil
    if ui.EnterTutorialDemo then
        ok, err = ui:EnterTutorialDemo(lesson.tab or "buy")
    elseif ui.ShowDemo then
        ui:ShowDemo(lesson.tab or "buy")
    end
    self.settingUp = false
    if ok == false then
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        self.paused = false
        self:RestoreTheme()
        if not hadSession then
            self.pendingOrigin = self.origin
            self.origin = nil
            self.session = false
        end
        if ui.ShowTutorialHub then
            self:ShowHub(self:HubView("hub"))
        end
        return false, err or "Could not start the tutorial."
    end

    local db = self:GetDB()
    if db then
        db.revision = TOUR_REVISION
    end
    self:SavePosition()
    self.feedbackText = nil
    self:RenderCoach()
    return true
end

function Tutorial:Start(lessonId, opts)
    opts = opts or {}
    local id = lessonId or CORE_ID
    local ok, err = self:EnterLesson(id, opts)
    if not ok then
        if ns.Print then
            ns:Print(err or "Could not start the tutorial.")
        end
        return false, err
    end
    return true
end

function Tutorial:CloseHub(keepWindow)
    local ui = self.ui
    if self.hubMode == "toc" and self.active then
        if ui and ui.HideTutorialHub then
            ui:HideTutorialHub()
        end
        self:RenderCoach()
        return
    end
    local hadSession = self.session
    local backdropOnly = not self.session and self.pendingOrigin ~= nil and self.pendingOrigin.shown == false
    local origin = self.origin
    if ui and ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    if keepWindow and hadSession and origin and not origin.shown then
        -- Esc closes the tutorial hub without closing ActionHouse. Leave the
        -- current demo view open instead of restoring a hidden origin.
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        self.attempts = 0
        self.paused = false
        self.feedbackText = nil
        self.session = false
        self.origin = nil
        self.pendingOrigin = nil
        self:RestoreTheme()
        if ui and ui.SetTutorialInset then
            ui:SetTutorialInset(false)
        end
        if ui and ui.SetMessage then
            ui:SetMessage("Tutorial closed. ActionHouse stays open; press q or :q to quit.")
        end
        if ui and ui.FocusKeys then
            ui:FocusKeys()
        end
        return
    end
    if hadSession then
        self:RestoreOrigin()
    elseif backdropOnly then
        self.pendingOrigin = nil
        if ui and ui.SetTutorialInset then
            ui:SetTutorialInset(false)
        end
        if not keepWindow and ui and ui.Hide then
            ui:Hide()
        elseif keepWindow and ui and ui.FocusKeys then
            ui:FocusKeys()
        end
    else
        self.pendingOrigin = nil
    end
end

function Tutorial:KeepDemo()
    local ui = self.ui
    if ui and ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    self.active = false
    if ui and ui.SetTutorialInset then
        ui:SetTutorialInset(false)
    end
    if ui and ui.SetMessage then
        ui:SetMessage("Tutorial complete. Demo mode is open for practice; use :tutorial or :live when you are ready.")
    end
    if ui and ui.FocusKeys then
        ui:FocusKeys()
    end
end

function Tutorial:RestoreOrigin()
    local origin = self.origin
    self.origin = nil
    self.pendingOrigin = nil
    self.session = false
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    if not origin then
        return
    end
    if self.ui and self.ui.RestoreTutorialOrigin then
        self.ui:RestoreTutorialOrigin(origin)
    end
end

function Tutorial:Exit()
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    local origin = self.origin
    self:RestoreOrigin()
    local ui = self.ui
    if ui and ui.SetMessage then
        if self:Position() then
            ui:SetMessage("Tutorial paused. Run :tutorial to resume where you left off.")
        elseif origin and origin.shown then
            ui:SetMessage("Tutorial closed. Run :tutorial to take a lesson.")
        end
    end
end

function Tutorial:Stop(_, opts)
    opts = opts or {}
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    if opts.restore then
        self:RestoreOrigin()
    end
    if opts.message and self.ui and self.ui.SetMessage then
        self.ui:SetMessage(opts.message)
    end
end

function Tutorial:OnUIHidden()
    local hadActive = self.active
    if hadActive then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
end

function Tutorial:OnExternalDemo()
    if not self.active and not self.session then
        return
    end
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
end

function Tutorial:OnCombat(disabled)
    self:SetPaused(disabled)
end

function Tutorial:Advance()
    local lesson = self:CurrentLesson()
    if not lesson then
        return
    end
    local nextIndex = self.stepIndex + 1
    if nextIndex > #(lesson.steps or {}) then
        self:CompleteLesson()
        return
    end
    self.stepIndex = nextIndex
    self.attempts = 0
    self.feedbackText = nil
    self:SavePosition()
    self:RenderCoach()
end

function Tutorial:Continue()
    local step = self:CurrentStep()
    if not step or not step.info then
        return false
    end
    self:Advance()
    return true
end

function Tutorial:Skip()
    if not self:IsActive() then
        return false
    end
    self:Advance()
    return true
end

function Tutorial:Back()
    if not self:IsActive() or self.stepIndex <= 1 then
        return false
    end
    self.stepIndex = self.stepIndex - 1
    self.attempts = 0
    self.feedbackText = nil
    self:SavePosition()
    self:RenderCoach()
    return true
end

function Tutorial:Notify(name, data)
    if not self.active or self.settingUp or self.paused then
        return false
    end
    local step = self:CurrentStep()
    if not step or step.info or type(step.rule) ~= "function" then
        return false
    end
    local event = copyEvent(data)
    event.name = name
    local ok, matched = pcall(step.rule, event)
    if not ok then
        matched = false
    end
    if matched then
        self:Advance()
        return true
    end
    self.attempts = self.attempts + 1
    if self.attempts >= 2 then
        self.feedbackText = step.hint or "Try the action described above."
        self:RenderCoach()
    end
    return false
end

function Tutorial:Reset()
    local db = self:GetDB()
    if not db then
        return false
    end
    if self.active then
        self:RestoreTheme()
    end
    self.themeBefore = nil
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    db.promptSeen = false
    db.completed = {}
    db.position = nil
    db.revision = TOUR_REVISION
    db.version = SCHEMA_VERSION
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
    return true
end

function Tutorial:StatusLines()
    local db = self:GetDB() or { completed = {}, promptSeen = false }
    local lines = {}
    local position = self:Position()
    local current
    if self.active then
        local lesson = self:CurrentLesson()
        current = string.format("%s (%d/%d)", lesson.title, self.stepIndex, #(lesson.steps or {}))
    elseif position then
        current = string.format("%s: %s", self:GetLesson(position.lesson).title, position.step)
    end
    lines[#lines + 1] = string.format(
        "account promptSeen=%s revision=%s active=%s current=%s",
        tostring(db.promptSeen == true),
        tostring(db.revision or "unset"),
        tostring(self.active == true),
        tostring(current or "none")
    )
    local completed = {}
    for _, lesson in ipairs(LESSONS) do
        if db.completed[lesson.id] then
            completed[#completed + 1] = lesson.id
        end
    end
    lines[#lines + 1] = "completed=" .. (#completed > 0 and table.concat(completed, ",") or "none")
    return lines
end

function Tutorial:CompletionCount()
    local db = self:GetDB()
    local count = 0
    if db then
        for _, lesson in ipairs(LESSONS) do
            if db.completed[lesson.id] then
                count = count + 1
            end
        end
    end
    return count
end
