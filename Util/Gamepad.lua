local ADDON_NAME, ns = ...

local Gamepad = {}
ns.Gamepad = Gamepad

Gamepad.active = false
Gamepad.frames = {}
Gamepad.held = {}
Gamepad.repeatButton = nil
Gamepad.repeatElapsed = 0
Gamepad.repeatWait = 0
Gamepad.repeatHoldElapsed = 0
Gamepad.REPEAT_DELAY = 0.4
Gamepad.REPEAT_INTERVAL = 0.12
Gamepad.MAX_REPEAT_HOLD = 5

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

local function queryButtonHeld(button)
    local cg = rawget(_G, "C_GamePad")
    if cg then
        local toIndex = cg.ButtonBindingToIndex
        local getState = cg.GetDeviceMappedState
        if type(toIndex) ~= "function" or type(getState) ~= "function" then
            return false, false, false
        end
        local okIndex, index = pcall(toIndex, button)
        if not okIndex or type(index) ~= "number" then
            return false, false, false
        end
        local state
        local getDevice = cg.GetActiveDeviceID
        if type(getDevice) == "function" then
            local okDevice, deviceID = pcall(getDevice)
            if okDevice and deviceID ~= nil then
                local okState, result = pcall(getState, deviceID)
                if okState and type(result) == "table" then
                    state = result
                end
            end
        end
        if type(state) ~= "table" then
            local okState, result = pcall(getState)
            if okState and type(result) == "table" then
                state = result
            end
        end
        if type(state) == "table" and type(state.buttons) == "table" then
            local buttons = state.buttons
            local down = buttons[index + 1]
            if down == nil and index >= 1 then
                down = buttons[index]
            end
            if type(down) == "boolean" then
                return down, true, false
            end
        end
        return false, false, false
    end
    local isKeyDown = rawget(_G, "IsKeyDown")
    if type(isKeyDown) == "function" then
        local ok, down = pcall(isKeyDown, button)
        if ok and type(down) == "boolean" then
            return down, true, false
        end
    end
    return false, false, true
end

function Gamepad:IsActive()
    return self.active == true
end

function Gamepad:SetActive(active)
    active = active == true
    if not active then
        self:StopRepeat()
    end
    if self.active == active then
        return
    end
    self.active = active
    if ns.UI and ns.UI.RefreshInputHints then
        ns.UI:RefreshInputHints()
    end
end

local function restoreKeyboardPropagation(frame)
    if type(frame) ~= "table" or type(frame.SetPropagateKeyboardInput) ~= "function" then
        return
    end
    if type(frame.HasFocus) == "function" then
        local ok, focused = pcall(frame.HasFocus, frame)
        if ok and focused then
            return
        end
    end
    pcall(frame.SetPropagateKeyboardInput, frame, true)
end

function Gamepad:SetFrameEnabled(frame, enabled)
    if type(frame) ~= "table" or not rawget(frame, "__ahGamepadAttached") then
        return
    end
    enabled = enabled == true
    local wasEnabled = rawget(frame, "__ahGamepadCapture") == true
    rawset(frame, "__ahGamepadCapture", enabled)
    if frame.EnableGamePadButton then
        frame:EnableGamePadButton(enabled)
    end
    if enabled then
        -- Captured frames own the keyboard while ActionHouse is shown. Never
        -- re-enable propagation on focus/enable: doing so lets the default UI
        -- handle Escape and close Blizzard's auction house behind our prompt.
        if frame.SetPropagateKeyboardInput then
            pcall(frame.SetPropagateKeyboardInput, frame, false)
        end
        if not wasEnabled then
            self:StopRepeat()
        end
    else
        self:StopRepeat()
        if frame.ClearFocus then
            frame:ClearFocus()
        end
        -- Restore propagation only after the current key event finishes, so
        -- Escape that closed a prompt/editor cannot leak through to the
        -- client's default Escape handling and close the auction house.
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            local ok = pcall(timer.After, 0, function()
                restoreKeyboardPropagation(frame)
            end)
            if ok then
                return
            end
        end
        restoreKeyboardPropagation(frame)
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
        self:OnButtonUp(button)
        if not self:IsFrameCaptured(f) then
            return false
        end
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
    if not REPEATABLE[button] then
        return
    end
    if self.repeatButton == button then
        return
    end
    self.repeatButton = button
    self.repeatElapsed = 0
    self.repeatWait = self.REPEAT_DELAY
    self.repeatHoldElapsed = 0
end

function Gamepad:StopRepeat()
    self.repeatButton = nil
    self.repeatElapsed = 0
    self.repeatWait = 0
    self.repeatHoldElapsed = 0
    self.held = {}
end

function Gamepad:OnButtonUp(button)
    if type(button) ~= "string" then
        return
    end
    if self.held then
        self.held[button] = nil
    end
    if self.repeatButton == button then
        self:StopRepeat()
    end
end

function Gamepad:OnUpdate(elapsed)
    if not self.repeatButton then
        return
    end
    if not self:CanRepeat() then
        self:StopRepeat()
        return
    end
    local dt = tonumber(elapsed) or 0
    local held, reliable, boundedFallback = queryButtonHeld(self.repeatButton)
    if reliable and not held then
        self:StopRepeat()
        return
    end
    if not reliable and boundedFallback then
        self.repeatHoldElapsed = (self.repeatHoldElapsed or 0) + dt
        if self.repeatHoldElapsed >= self.MAX_REPEAT_HOLD then
            self:StopRepeat()
            return
        end
    end
    self.repeatElapsed = self.repeatElapsed + dt
    if self.repeatElapsed < self.repeatWait then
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
    if not isRepeat and self.held and self.held[button] then
        self:SetActive(true)
        return true
    end
    self:SetActive(true)
    if not isRepeat then
        self:StopRepeat()
        self.held[button] = true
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
