local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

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
