local ADDON_NAME, ns = ...

local Gamepad = {}
ns.Gamepad = Gamepad

Gamepad.active = false
Gamepad.frames = {}
Gamepad.repeatButton = nil
Gamepad.repeatElapsed = 0
Gamepad.repeatWait = 0
Gamepad.REPEAT_DELAY = 0.4
Gamepad.REPEAT_INTERVAL = 0.12

local BUTTON_TOKENS = {
    PADDUP = "Up",
    PADDDOWN = "Down",
    PADDLEFT = "S-Tab",
    PADDRIGHT = "Tab",
    PAD1 = "Enter",
    PAD3 = "v",
    PAD4 = "b",
    PADLSHOULDER = "S-Tab",
    PADRSHOULDER = "Tab",
    PADLTRIGGER = "PageUp",
    PADRTRIGGER = "PageDown",
}

local EDITOR_TOKENS = {
    PAD1 = "Enter",
    PAD2 = "Esc",
    PADBACK = "Esc",
    PADDLEFT = "-",
    PADDRIGHT = "+",
    PAD3 = "Backspace",
}

local REPEATABLE = {
    PADDUP = true,
    PADDDOWN = true,
    PADLTRIGGER = true,
    PADRTRIGGER = true,
}

local function protectedPrompt()
    local actions = ns.ProtectedActions
    if not actions then
        return false
    end
    return (actions.HasCancelPrompt and actions:HasCancelPrompt())
        or (actions.HasBuyoutPrompt and actions:HasBuyoutPrompt())
        or (actions.HasBidPrompt and actions:HasBidPrompt())
end

local function editingNumber(ui)
    if ui.filtersPanel and ui.filtersPanel.IsEditingText and ui.filtersPanel:IsEditingText() then
        return true
    end
    if ui.settingsPanel and ui.settingsPanel.EditingPage then
        local page = ui.settingsPanel:EditingPage()
        if page and page.IsEditingText and page:IsEditingText() then
            return true
        end
    end
    return false
end

function Gamepad:IsActive()
    return self.active == true
end

function Gamepad:SetActive(active)
    active = active == true
    if self.active == active then
        return
    end
    self.active = active
    if not active and self.driver then
        self:StopRepeat()
    end
    if ns.UI and ns.UI.RefreshInputHints then
        ns.UI:RefreshInputHints()
    end
end

function Gamepad:SetFrameEnabled(frame, enabled)
    if type(frame) ~= "table" or not rawget(frame, "__ahGamepadAttached") then
        return
    end
    enabled = enabled == true
    rawset(frame, "__ahGamepadCapture", enabled)
    if frame.EnableGamePadButton then
        frame:EnableGamePadButton(enabled)
    end
    if frame.SetPropagateKeyboardInput then
        frame:SetPropagateKeyboardInput(true)
    end
    if not enabled and frame.ClearFocus then
        frame:ClearFocus()
    end
end

function Gamepad:IsUIActive()
    local ui = ns.UI
    if not ui or not ui.frame or not ui:IsShown() then
        return false
    end
    if ui.state and ui.state.paused then
        return false
    end
    return true
end

function Gamepad:IsFrameCaptured(frame)
    return rawget(frame, "__ahGamepadCapture") == true and self:IsUIActive()
end

function Gamepad:Attach(frame)
    if type(frame) ~= "table" or rawget(frame, "__ahGamepadAttached") then
        return
    end
    rawset(frame, "__ahGamepadAttached", true)
    rawset(frame, "__ahGamepadCapture", false)
    self.frames[#self.frames + 1] = frame
    frame:SetScript("OnGamePadButtonDown", function(f, button)
        if not self:IsFrameCaptured(f) then
            if f.SetPropagateKeyboardInput then
                f:SetPropagateKeyboardInput(true)
            end
            return false
        end
        return self:OnButton(button, false)
    end)
    frame:SetScript("OnGamePadButtonUp", function(f, button)
        if not self:IsFrameCaptured(f) then
            return false
        end
        self:OnButtonUp(button)
        return true
    end)
    self:SetFrameEnabled(frame, false)
end

function Gamepad:ReleaseAll()
    self:StopRepeat()
    for _, frame in ipairs(self.frames) do
        self:SetFrameEnabled(frame, false)
    end
    self:SetActive(false)
end

function Gamepad:Init()
    if self.driver then
        return
    end
    local driver = CreateFrame("Frame")
    self.driver = driver
    driver:SetScript("OnUpdate", function(_, elapsed)
        self:OnUpdate(elapsed)
    end)
    driver:SetScript("OnEvent", function(_, event)
        if event == "GAME_PAD_CONNECTED" or event == "GAME_PAD_DISCONNECTED" then
            self:StopRepeat()
            if event == "GAME_PAD_DISCONNECTED" then
                self:SetActive(false)
            end
        end
    end)
    if driver.RegisterEvent then
        pcall(driver.RegisterEvent, driver, "GAME_PAD_CONNECTED")
        pcall(driver.RegisterEvent, driver, "GAME_PAD_DISCONNECTED")
    end
end

function Gamepad:HasInputFocus()
    local focus = rawget(_G, "GetCurrentKeyBoardFocus")
    focus = type(focus) == "function" and focus() or nil
    if not focus then
        return false
    end
    local ui = ns.UI
    if focus == ui.catcher then
        return true
    end
    if ui.prompt and focus == ui.prompt.edit then
        return true
    end
    if ui.filtersPanel and focus == ui.filtersPanel.editorBox then
        return true
    end
    if ui.settingsPanel then
        local page = ui.settingsPanel.EditingPage and ui.settingsPanel:EditingPage()
        if page and focus == page.editorBox then
            return true
        end
    end
    return false
end

function Gamepad:CanRepeat()
    local ui = ns.UI
    if not ui or not ui:IsShown() or not ui.state then
        return false
    end
    if ui:IsScanLocked() or ui:IsPromptOpen() or protectedPrompt() then
        return false
    end
    if ui.state.mode == "CONFIRM" or editingNumber(ui) then
        return false
    end
    return self:HasInputFocus()
end

function Gamepad:StartRepeat(button)
    self.repeatButton = button
    self.repeatElapsed = 0
    self.repeatWait = self.REPEAT_DELAY
end

function Gamepad:StopRepeat()
    self.repeatButton = nil
    self.repeatElapsed = 0
    self.repeatWait = 0
end

function Gamepad:OnButtonUp(button)
    if self.repeatButton == button then
        self:StopRepeat()
    end
end

function Gamepad:OnUpdate(elapsed)
    if not self.repeatButton then
        return
    end
    self.repeatElapsed = self.repeatElapsed + (tonumber(elapsed) or 0)
    if self.repeatElapsed < self.repeatWait then
        return
    end
    if not self:CanRepeat() then
        self:StopRepeat()
        return
    end
    local button = self.repeatButton
    self.repeatElapsed = 0
    self.repeatWait = self.REPEAT_INTERVAL
    self:OnButton(button, true)
end

function Gamepad:OnButton(button, isRepeat)
    if type(button) ~= "string" then
        return false
    end
    if not self:IsUIActive() then
        self:StopRepeat()
        return false
    end
    self:SetActive(true)
    if not isRepeat then
        self:StopRepeat()
    end
    local ui = ns.UI
    if not ui or not ui.frame or not ui:IsShown() then
        self:StopRepeat()
        return false
    end

    if ui:IsScanLocked() then
        if not isRepeat and (button == "PAD2" or button == "PADBACK") then
            ns.Keymap:OnKey("Esc", "ESCAPE", false)
        else
            ui:SyncScanState()
        end
        return true
    end

    if protectedPrompt() then
        if not isRepeat and button == "PAD1" then
            ns.Keymap:OnKey("y", "y", false)
        elseif not isRepeat and (button == "PAD2" or button == "PADBACK") then
            ns.Keymap:OnKey("Esc", "ESCAPE", false)
        end
        return true
    end

    if ui:IsPromptOpen() then
        if ui.prompt and ui.prompt.GamepadButton then
            ui.prompt:GamepadButton(button, isRepeat)
        end
        return true
    end

    if editingNumber(ui) then
        local token = EDITOR_TOKENS[button]
        if token then
            ns.Keymap:OnKey(token, token, isRepeat)
        end
        return true
    end

    if not isRepeat and (button == "PAD2" or button == "PADBACK") then
        ui:GoBack()
        return true
    end
    if not isRepeat and button == "PADFORWARD" then
        ui:Exit()
        return true
    end

    local token = BUTTON_TOKENS[button]
    if not token then
        return false
    end
    ns.Keymap:OnKey(token, button, isRepeat)
    if not isRepeat and REPEATABLE[button] and self:CanRepeat() then
        self:StartRepeat(button)
    end
    return true
end
