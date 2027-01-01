
function InputSim.runGamepadContractTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    ui:ShowDemo()
    ui:SetTab("buy")
    flushTimers()

    gamepad:SetActive(false)
    local accepted = 0
    local cancelled = 0
    ui.confirm:Open("Pad confirm", function()
        accepted = accepted + 1
    end, function()
        cancelled = cancelled + 1
    end, "NORMAL")
    check(
        "gamepad: keyboard hint remains the default",
        ui.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil
            and ui.confirm.hint:GetText():find("Cross", 1, true) == nil,
        ui.confirm.hint:GetText()
    )
    InputSim.simulateGamepadButton("PAD2")
    check(
        "gamepad: B cancels a normal confirmation and activates controller hints",
        cancelled == 1 and not ui.confirm:IsShown() and gamepad:IsActive(),
        tostring(cancelled) .. "/" .. tostring(ui.confirm:IsShown()) .. "/" .. tostring(gamepad:IsActive())
    )
    ui.confirm:Open("Pad confirm", function()
        accepted = accepted + 1
    end, function()
        cancelled = cancelled + 1
    end, "NORMAL")
    check(
        "gamepad: confirmation advertises controller buttons",
        ui.confirm.hint:GetText():find("A / Cross", 1, true) ~= nil
            and ui.confirm.hint:GetText():find("B / Circle", 1, true) ~= nil,
        ui.confirm.hint:GetText()
    )
    InputSim.pressKey("k")
    check(
        "gamepad: keyboard activity switches an open confirmation hint back",
        not gamepad:IsActive()
            and ui.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil
            and ui.confirm:IsShown(),
        ui.confirm.hint:GetText()
    )
    InputSim.simulateGamepadButton("PAD1")
    check(
        "gamepad: A accepts a normal confirmation",
        accepted == 1 and not ui.confirm:IsShown() and gamepad:IsActive(),
        tostring(accepted) .. "/" .. tostring(ui.confirm:IsShown())
    )

    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButton("PADDDOWN")
    check("gamepad: D-pad down moves one row", ui.state.cursor == 2, tostring(ui.state.cursor))
    InputSim.simulateGamepadButton("PADDUP")
    check("gamepad: D-pad up moves one row", ui.state.cursor == 1, tostring(ui.state.cursor))
    local rows = ui.state:GetRowCount()
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButton("PADDDOWN", catcher, { 0.4, 0.12 })
    local expected = math.min(rows, 4)
    check(
        "gamepad: held D-pad repeats and release stops it",
        ui.state.cursor == expected,
        tostring(ui.state.cursor) .. "/" .. tostring(expected)
    )
    InputSim.fire(ns.Gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad: released D-pad does not keep moving",
        ui.state.cursor == expected,
        tostring(ui.state.cursor) .. "/" .. tostring(expected)
    )

    InputSim.simulateGamepadButton("PADDRIGHT")
    check("gamepad: D-pad right advances tabs", ui.state.tab ~= "buy", tostring(ui.state.tab))
    InputSim.simulateGamepadButton("PADDLEFT")
    check("gamepad: D-pad left returns to the previous tab", ui.state.tab == "buy", tostring(ui.state.tab))
    InputSim.simulateGamepadButton("PAD3")
    check("gamepad: X toggles visual mode", ui.state.mode == "VISUAL", tostring(ui.state.mode))
    InputSim.simulateGamepadButton("PAD2")
    check(
        "gamepad: B goes back from visual mode without exiting",
        ui.state.mode == "NORMAL" and ui:IsShown(),
        tostring(ui.state.mode) .. "/" .. tostring(ui:IsShown())
    )
    InputSim.simulateGamepadButton("PAD3")
    check("gamepad: X enters visual mode again", ui.state.mode == "VISUAL", tostring(ui.state.mode))
    InputSim.simulateGamepadButton("PADBACK")
    check(
        "gamepad: View/Back also leaves visual mode without exiting",
        ui.state.mode == "NORMAL" and ui:IsShown(),
        tostring(ui.state.mode) .. "/" .. tostring(ui:IsShown())
    )

    local quantity = nil
    ui.prompt:Open("qty", "1", "qty", function(text)
        quantity = text
    end)
    flushTimers()
    local promptEdit = ui.prompt.edit
    InputSim.simulateGamepadButton("PADDRIGHT", promptEdit)
    InputSim.simulateGamepadButton("PADDRIGHT", promptEdit)
    check(
        "gamepad: quantity prompt increments without typing",
        promptEdit:GetText() == "3",
        tostring(promptEdit:GetText())
    )
    InputSim.simulateGamepadButton("PADDLEFT", promptEdit)
    check(
        "gamepad: quantity prompt decrements without typing",
        promptEdit:GetText() == "2",
        tostring(promptEdit:GetText())
    )
    InputSim.simulateGamepadButton("PAD1", promptEdit)
    flushTimers()
    check(
        "gamepad: A submits the quantity prompt",
        quantity == "2" and not ui.prompt:IsShown(),
        tostring(quantity) .. "/" .. tostring(ui.prompt:IsShown())
    )

    local submitted = false
    ui.prompt:Open("qty", "4", "qty", function()
        submitted = true
    end)
    flushTimers()
    InputSim.simulateGamepadButton("PAD2", ui.prompt.edit)
    flushTimers()
    check(
        "gamepad: B closes a prompt without submitting",
        not submitted and not ui.prompt:IsShown(),
        tostring(submitted) .. "/" .. tostring(ui.prompt:IsShown())
    )

    local cancelCalls = #(calls.cancelAuctions or {})
    local protectedAccepted = false
    local promptShown = ns.ProtectedActions:ShowCancelPrompt(777, {
        onAccepted = function()
            protectedAccepted = true
        end,
    }, "NORMAL")
    flushTimers()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad: A confirms a protected cancellation once",
        promptShown and protectedAccepted
            and not ns.ProtectedActions:HasCancelPrompt()
            and #(calls.cancelAuctions or {}) == cancelCalls + 1,
        tostring(promptShown) .. "/" .. tostring(protectedAccepted) .. "/" .. tostring(ns.ProtectedActions:HasCancelPrompt()) .. "/" .. tostring(#(calls.cancelAuctions or {}))
    )

    local protectedCancelled = false
    promptShown = ns.ProtectedActions:ShowCancelPrompt(778, {
        onCancelled = function()
            protectedCancelled = true
        end,
    }, "NORMAL")
    flushTimers()
    InputSim.simulateGamepadButton("PAD2")
    flushTimers()
    check(
        "gamepad: B cancels a protected cancellation prompt",
        promptShown and protectedCancelled and not ns.ProtectedActions:HasCancelPrompt(),
        tostring(promptShown) .. "/" .. tostring(protectedCancelled) .. "/" .. tostring(ns.ProtectedActions:HasCancelPrompt())
    )

    ui:ShowHelp()
    flushTimers()
    InputSim.simulateGamepadButton("PADBACK")
    check(
        "gamepad: View/Back closes the active panel without exiting",
        not ui.help:IsShown() and ui:IsShown(),
        tostring(ui.help:IsShown()) .. "/" .. tostring(ui:IsShown())
    )

    ui:ShowHelp()
    flushTimers()
    InputSim.simulateClick(ui.backButton, "LeftButton")
    check(
        "UI: Back button closes the active panel without exiting",
        not ui.help:IsShown() and ui:IsShown(),
        tostring(ui.help:IsShown()) .. "/" .. tostring(ui:IsShown())
    )

    InputSim.simulateClick(ui.exitButton, "LeftButton")
    check("UI: Exit button closes ActionHouse", not ui:IsShown(), tostring(ui:IsShown()))

    ui:ShowDemo()
    flushTimers()
    InputSim.simulateGamepadButton("PADFORWARD")
    check("gamepad: Start/Menu exits ActionHouse", not ui:IsShown(), tostring(ui:IsShown()))

    gamepad:SetActive(false)
    ui.state:StopVisual()
    ui:SetTab("buy")
    ui:Hide()
    flushTimers()
end
InputSim.runGamepadContractTests()

function InputSim.runGamepadReleaseTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    local promptEdit = ui.prompt.edit
    local filtersEdit = ui.filtersPanel.editorBox
    local corePage = ui.settingsPanel and ui.settingsPanel.settingsPages and ui.settingsPanel.settingsPages.actionhouse
    local settingsEdit = corePage and corePage.editorBox

    check(
        "gamepad release: catcher and editor frames are attached",
        catcher.__ahGamepadAttached
            and promptEdit.__ahGamepadAttached
            and filtersEdit.__ahGamepadAttached
            and settingsEdit
            and settingsEdit.__ahGamepadAttached,
        tostring(catcher.__ahGamepadAttached)
            .. "/"
            .. tostring(promptEdit.__ahGamepadAttached)
            .. "/"
            .. tostring(filtersEdit.__ahGamepadAttached)
            .. "/"
            .. tostring(settingsEdit and settingsEdit.__ahGamepadAttached)
    )

    ui:ShowDemo("buy")
    flushTimers()
    check(
        "gamepad release: catcher capture enabled while UI shown and consumes keyboard input",
        catcher.__gamepadButtonEnabled == true and catcher.__propagateKeyboardInput == false,
        tostring(catcher.__gamepadButtonEnabled) .. "/" .. tostring(catcher.__propagateKeyboardInput)
    )

    local cursorBefore = ui.state.cursor
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: controller input works while shown",
        ui.state.cursor ~= cursorBefore and gamepad:IsActive(),
        tostring(cursorBefore) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad:IsActive())
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    check(
        "gamepad release: prompt editor capture enabled while open",
        promptEdit.__gamepadButtonEnabled == true and keyboardFocus == promptEdit,
        tostring(promptEdit.__gamepadButtonEnabled) .. "/" .. tostring(keyboardFocus == promptEdit)
    )
    promptEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", promptEdit)
    flushTimers()
    check(
        "gamepad release: prompt close releases capture and restores propagation",
        not ui.prompt:IsShown()
            and promptEdit.__gamepadButtonEnabled == false
            and promptEdit.__propagateKeyboardInput == true
            and not promptEdit:HasFocus()
            and catcher.__gamepadButtonEnabled == true
            and keyboardFocus == catcher,
        tostring(promptEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )

    ui.filtersPanel:Show()
    flushTimers()
    ui.filtersPanel.cursor = 1
    ui.filtersPanel:Render()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad release: filter editor capture enabled while open",
        ui.filtersPanel:IsEditingText() and filtersEdit.__gamepadButtonEnabled == true,
        tostring(ui.filtersPanel:IsEditingText()) .. "/" .. tostring(filtersEdit.__gamepadButtonEnabled)
    )
    filtersEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", filtersEdit)
    flushTimers()
    check(
        "gamepad release: filter editor close releases capture and restores propagation",
        not ui.filtersPanel:IsEditingText()
            and filtersEdit.__gamepadButtonEnabled == false
            and filtersEdit.__propagateKeyboardInput == true
            and not filtersEdit:HasFocus()
            and keyboardFocus == catcher,
        tostring(filtersEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    ui.filtersPanel:Hide()
    flushTimers()

    ui:OpenSettings("actionhouse")
    flushTimers()
    local editIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            editIndex = index
            break
        end
    end
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad release: settings editor capture enabled while open",
        corePage:IsEditingText() and settingsEdit.__gamepadButtonEnabled == true,
        tostring(corePage:IsEditingText()) .. "/" .. tostring(settingsEdit.__gamepadButtonEnabled)
    )
    settingsEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", settingsEdit)
    flushTimers()
    check(
        "gamepad release: settings editor close releases capture and restores propagation",
        not corePage:IsEditingText()
            and settingsEdit.__gamepadButtonEnabled == false
            and settingsEdit.__propagateKeyboardInput == true
            and not settingsEdit:HasFocus()
            and keyboardFocus == catcher,
        tostring(settingsEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    ui.settingsPanel:Hide()
    flushTimers()

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    catcher:SetPropagateKeyboardInput(false)
    promptEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PADDDOWN", promptEdit)
    check(
        "gamepad release: controller active before hide",
        gamepad:IsActive(),
        tostring(gamepad:IsActive())
    )

    local cursorHidden = ui.state.cursor
    local tabHidden = ui.state.tab
    local modeHidden = ui.state.mode
    ui:CloseAH()
    flushTimers()
    local allDisabled = true
    local allPropagating = true
    local anyFocused = false
    for _, frame in ipairs(gamepad.frames) do
        if frame.__gamepadButtonEnabled ~= false then
            allDisabled = false
        end
        if frame.__propagateKeyboardInput ~= true then
            allPropagating = false
        end
        if frame.HasFocus and frame:HasFocus() then
            anyFocused = true
        end
    end
    check(
        "gamepad release: CloseAH disables capture and restores propagation on all frames",
        not ui:IsShown()
            and allDisabled
            and allPropagating
            and not anyFocused
            and keyboardFocus == nil
            and catcher.__gamepadButtonEnabled == false
            and promptEdit.__gamepadButtonEnabled == false
            and filtersEdit.__gamepadButtonEnabled == false
            and settingsEdit.__gamepadButtonEnabled == false,
        tostring(allDisabled)
            .. "/"
            .. tostring(allPropagating)
            .. "/"
            .. tostring(anyFocused)
            .. "/"
            .. tostring(keyboardFocus)
    )
    check(
        "gamepad release: CloseAH resets gamepad active state and repeat",
        not gamepad:IsActive() and gamepad.repeatButton == nil,
        tostring(gamepad:IsActive()) .. "/" .. tostring(gamepad.repeatButton)
    )

    local hiddenHandled = InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: hidden catcher ignores gamepad button events",
        hiddenHandled == false
            and ui.state.cursor == cursorHidden
            and ui.state.tab == tabHidden
            and ui.state.mode == modeHidden
            and not gamepad:IsActive()
            and catcher.__gamepadButtonEnabled == false,
        tostring(hiddenHandled)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.state.tab)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(gamepad:IsActive())
    )

    ui.frame:Show()
    InputSim.fire(ui.frame, "OnShow")
    flushTimers()
    check(
        "gamepad release: OnShow re-enables catcher capture and consumes keyboard input",
        catcher.__gamepadButtonEnabled == true
            and catcher.__propagateKeyboardInput == false
            and keyboardFocus == catcher,
        tostring(catcher.__gamepadButtonEnabled)
            .. "/"
            .. tostring(catcher.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    local cursorShown = ui.state.cursor
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: controller input resumes after OnShow",
        ui.state.cursor ~= cursorShown and gamepad:IsActive(),
        tostring(cursorShown) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad:IsActive())
    )

    InputSim.fire(gamepad.driver, "OnEvent", "GAME_PAD_DISCONNECTED")
    check(
        "gamepad release: disconnect stops input state cleanly",
        not gamepad:IsActive() and gamepad.repeatButton == nil,
        tostring(gamepad:IsActive()) .. "/" .. tostring(gamepad.repeatButton)
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui:Hide()
    ui:Hide()
    flushTimers()
    check(
        "gamepad release: repeated Hide stays released",
        not ui:IsShown()
            and catcher.__gamepadButtonEnabled == false
            and promptEdit.__gamepadButtonEnabled == false
            and keyboardFocus == nil
            and not gamepad:IsActive(),
        tostring(ui:IsShown())
            .. "/"
            .. tostring(catcher.__gamepadButtonEnabled)
            .. "/"
            .. tostring(promptEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(gamepad:IsActive())
    )
end
InputSim.runGamepadReleaseTests()

function InputSim.runGamepadRepeatLifecycleTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    local savedGamePad = rawget(_G, "C_GamePad")
    local savedIsKeyDown = rawget(_G, "IsKeyDown")
    local buttonIndex = {
        PADDDOWN = 2,
        PADDUP = 3,
        PADLTRIGGER = 4,
        PADRTRIGGER = 5,
    }
    local mappedState = { buttons = { false, false, false, false, false, false, false, false } }
    local mappedStateMode = "ok"
    local function setHeld(button, down)
        local index = buttonIndex[button]
        mappedState.buttons[index + 1] = down == true
    end
    _G.C_GamePad = {
        ButtonBindingToIndex = function(button)
            if mappedStateMode == "badIndex" then
                return nil
            end
            return buttonIndex[button]
        end,
        GetActiveDeviceID = function()
            if mappedStateMode == "unknownDevice" then
                return nil
            end
            return 1
        end,
        GetDeviceMappedState = function()
            if mappedStateMode == "error" then
                error("controller state unavailable")
            elseif mappedStateMode == "nilState" or mappedStateMode == "unknownDevice" then
                return nil
            elseif mappedStateMode == "noButtons" then
                return {}
            elseif mappedStateMode == "missingSlot" then
                return { buttons = {} }
            end
            return mappedState
        end,
    }

    ui:ShowDemo("buy")
    flushTimers()
    ui:SetTab("buy")
    ui.state:StopVisual()
    gamepad:SetActive(false)
    gamepad:StopRepeat()
    local rows = ui.state:GetRowCount()

    -- Down without Up, but the mapped physical state says the button is released.
    setHeld("PADDDOWN", false)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: Down starts repeat",
        gamepad.repeatButton == "PADDDOWN" and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
    check(
        "gamepad repeat: released mapped state stops within one tick",
        gamepad.repeatButton == nil and ui.state.cursor == 2 and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: stopped repeat does not scroll endlessly",
        ui.state.cursor == 2,
        tostring(ui.state.cursor)
    )

    -- Unreadable mapped state must not be treated as a released button.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    local unavailableModes = { "nilState", "error", "noButtons", "missingSlot", "unknownDevice", "badIndex" }
    for _, mode in ipairs(unavailableModes) do
        mappedStateMode = mode
        InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
        check(
            "gamepad repeat: unavailable state keeps repeat (" .. mode .. ")",
            gamepad.repeatButton == "PADDDOWN"
                and gamepad.held["PADDDOWN"] == true
                and ui.state.cursor == 2,
            tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"]) .. "/" .. tostring(ui.state.cursor)
        )
    end
    mappedStateMode = "nilState"
    InputSim.fire(gamepad.driver, "OnUpdate", (gamepad.MAX_REPEAT_HOLD or 5) + 1)
    check(
        "gamepad repeat: unavailable state does not hit the no-API hold cap",
        gamepad.repeatButton == "PADDDOWN" and gamepad.held["PADDDOWN"] == true,
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    mappedStateMode = "ok"
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check(
        "gamepad repeat: unavailable state still stops on Up",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )

    -- Up delivered to a different attached ActionHouse gamepad frame.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    check(
        "gamepad repeat: mapped held state repeats once after delay",
        gamepad.repeatButton == "PADDDOWN" and ui.state.cursor == 3,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    local promptEdit = ui.prompt.edit
    InputSim.simulateGamepadButtonUp("PADDDOWN", promptEdit)
    check(
        "gamepad repeat: Up on another attached frame stops repeat",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: no scroll after cross-frame Up",
        ui.state.cursor == 3,
        tostring(ui.state.cursor)
    )

    -- Capture disable and disconnect stop repeat.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    gamepad:SetFrameEnabled(catcher, false)
    check(
        "gamepad repeat: disabling capture stops repeat and clears held",
        gamepad.repeatButton == nil
            and not gamepad.held["PADDDOWN"]
            and catcher.__gamepadButtonEnabled == false,
        tostring(gamepad.repeatButton) .. "/" .. tostring(catcher.__gamepadButtonEnabled)
    )
    gamepad:SetFrameEnabled(catcher, true)
    ui:FocusKeys()
    flushTimers()
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: re-enabled capture can start repeat",
        gamepad.repeatButton == "PADDDOWN",
        tostring(gamepad.repeatButton)
    )
    InputSim.fire(gamepad.driver, "OnEvent", "GAME_PAD_DISCONNECTED")
    check(
        "gamepad repeat: disconnect stops repeat and clears held",
        gamepad.repeatButton == nil and not gamepad:IsActive() and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad:IsActive())
    )
    gamepad:SetFrameEnabled(catcher, true)

    -- Keyboard input and prompt opening stop repeat.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.pressKey("j")
    check(
        "gamepad repeat: keyboard input stops repeat",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    local promptStarted = gamepad.repeatButton == "PADDDOWN"
    ui.prompt:Open(":", "", "cmd", function() end)
    check(
        "gamepad repeat: opening prompt stops repeat",
        promptStarted and gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(promptStarted) .. "/" .. tostring(gamepad.repeatButton)
    )
    ui.prompt:Close(false)
    ui:FocusKeys()
    flushTimers()

    -- Repeated Down for the same held button is idempotent.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.3)
    local repeatElapsed = gamepad.repeatElapsed
    local cursorHeld = ui.state.cursor
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: repeated Down does not double-scroll or reset delay",
        ui.state.cursor == cursorHeld
            and gamepad.repeatButton == "PADDDOWN"
            and math.abs(gamepad.repeatElapsed - repeatElapsed) < 0.000001,
        tostring(ui.state.cursor)
            .. "/"
            .. tostring(gamepad.repeatButton)
            .. "/"
            .. tostring(gamepad.repeatElapsed)
            .. "/"
            .. tostring(repeatElapsed)
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 0.1)
    local expectedNext = math.min(rows, cursorHeld + 1)
    check(
        "gamepad repeat: original delay completes once",
        ui.state.cursor == expectedNext,
        tostring(ui.state.cursor) .. "/" .. tostring(expectedNext)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check(
        "gamepad repeat: release stops repeated Down",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton)
    )

    -- A different repeatable Down switches target and direction cleanly.
    setHeld("PADDUP", true)
    ui.state:SetCursor(2)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.simulateGamepadButtonDown("PADDUP")
    check(
        "gamepad repeat: different repeatable Down switches target",
        gamepad.repeatButton == "PADDUP" and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDUP")
    check(
        "gamepad repeat: switching target release stops repeat",
        gamepad.repeatButton == nil,
        tostring(gamepad.repeatButton)
    )

    -- Normal hold repeats at delay/interval and release stops it.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check("gamepad repeat: hold starts with one move", ui.state.cursor == 2, tostring(ui.state.cursor))
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    check("gamepad repeat: hold repeats after delay", ui.state.cursor == 3, tostring(ui.state.cursor))
    InputSim.fire(gamepad.driver, "OnUpdate", 0.12)
    check(
        "gamepad repeat: hold repeats at interval",
        ui.state.cursor == math.min(rows, 4),
        tostring(ui.state.cursor)
    )
    local cursorHolding = ui.state.cursor
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check("gamepad repeat: release clears repeat", gamepad.repeatButton == nil, tostring(gamepad.repeatButton))
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: release stops hold scrolling",
        ui.state.cursor == cursorHolding,
        tostring(ui.state.cursor) .. "/" .. tostring(cursorHolding)
    )

    -- Without C_GamePad or IsKeyDown, bound the fallback hold duration.
    _G.C_GamePad = nil
    _G.IsKeyDown = nil
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    local boundedCursor = ui.state.cursor
    check("gamepad repeat: fallback hold still repeats", boundedCursor == 3, tostring(boundedCursor))
    InputSim.fire(gamepad.driver, "OnUpdate", (gamepad.MAX_REPEAT_HOLD or 5) + 0.1)
    check(
        "gamepad repeat: fallback hold auto-stops at a bounded duration",
        gamepad.repeatButton == nil and ui.state.cursor == boundedCursor,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")

    -- IsKeyDown fallback catches a released button when C_GamePad is absent.
    _G.IsKeyDown = function()
        return false
    end
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
    check(
        "gamepad repeat: IsKeyDown fallback stops released button",
        gamepad.repeatButton == nil and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")

    gamepad:StopRepeat()
    gamepad:SetActive(false)
    _G.C_GamePad = savedGamePad
    _G.IsKeyDown = savedIsKeyDown
    ui.prompt:Close(false)
    ui.state:StopVisual()
    ui:SetTab("buy")
    ui:Hide()
    flushTimers()
end
InputSim.runGamepadRepeatLifecycleTests()

function InputSim.runContractTests()
    local function send(token)
        if token == "Tab" then
            shiftDown = false
            tabPressed(catcher)
        elseif token == "S-Tab" then
            shiftDown = true
            tabPressed(catcher)
            shiftDown = false
        else
            InputSim.pressKey(token)
        end
        flushTimers()
    end

    InputSim.simulatePointer(nil)
    local constantHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-movement",
        name = "Contract Movement",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            title = "Contract Movement",
            items = {
                {
                    id = "flag",
                    label = "Flag",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("contract fixture plugin registers", constantHandle ~= nil)
    local constantHandle2 = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-movement-2",
        name = "Contract Movement 2",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            title = "Contract Movement 2",
            items = {
                {
                    id = "flag",
                    label = "Flag",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("contract fixture second plugin registers", constantHandle2 ~= nil)

    -- Static guardrails: keep the shared input helpers as the only route.
    local tocFiles = {}
    for line in io.lines("ActionHouse.toc") do
        local path = line:match("^([%w_/%.%-]+%.lua)%s*$")
        if path then
            tocFiles[#tocFiles + 1] = path
        end
    end
    local navigationFiles = {
        ["Core/Keymap.lua"] = true,
        ["UI/SettingsEdit.lua"] = true,
        ["UI/Filters.lua"] = true,
        ["UI/PanelNavigation.lua"] = true,
        ["UI/PluginManager.lua"] = true,
        ["UI/BoardNavigation.lua"] = true,
        ["UI/History.lua"] = true,
        ["UI/ThemePicker.lua"] = true,
        ["UI/SellFormInput.lua"] = true,
    }
    for _, path in ipairs(tocFiles) do
        local handle = assert(io.open(path, "rb"))
        local source = handle:read("*a")
        handle:close()
        if path ~= "Util/Keys.lua" then
            check(
                "input guard: no raw mouse button checks in " .. path,
                not source:find("button%s*[~=]=%s*[123]")
                    and not source:find('button%s*==%s*"RightButton"')
                    and not source:find('button%s*==%s*"LeftButton"')
                    and not source:find('button%s*==%s*"MiddleButton"'),
                path
            )
        end
        check(
            "input guard: no timestamp debounce in " .. path,
            not source:find("ConsumeValueWheel", 1, true)
                and not source:find("_valueWheelAt", 1, true)
                and not source:find("_rightClickAt", 1, true)
                and not source:find("_rightClickRow", 1, true),
            path
        )
        if navigationFiles[path] then
            check("input guard: navigation helper used in " .. path, source:find("Keys.Navigation", 1, true) ~= nil)
        end
        if path == "UI/SettingsEdit.lua" or path == "UI/FiltersEdit.lua" then
            check("input guard: shared editor focus in " .. path, source:find("DeferEditorFocus", 1, true) ~= nil)
            check("input guard: no direct editor focus in " .. path, source:find("editorBox:SetFocus", 1, true) == nil)
        end
    end
    local inputHandle = assert(io.open("INPUT.md", "rb"))
    local inputDoc = inputHandle:read("*a")
    inputHandle:close()
    check(
        "input guard: contract document covers aliases and ownership",
        inputDoc:find("Canonical navigation keys", 1, true) ~= nil
            and inputDoc:find("ns.Keys.Navigation", 1, true) ~= nil
            and inputDoc:find("DeferEditorFocus", 1, true) ~= nil
    )

    -- Main list movement and tab contract.
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:SetTab("buy")
    for _, token in ipairs({ "j", "s", "Down" }) do
        ns.UI.state:SetCursor(3)
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list down alias " .. token,
            ns.UI.state.cursor == 4,
            tostring(ns.UI.state.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        ns.UI.state:SetCursor(3)
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list up alias " .. token,
            ns.UI.state.cursor == 2,
            tostring(ns.UI.state.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "l", "d", "Tab" }) do
        ns.UI:SetTab("buy")
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list next tab alias " .. token,
            ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        ns.UI:SetTab("buy")
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list previous tab alias " .. token,
            ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    ns.UI:SetTab("buy")
    ns.UI:Refresh()

    -- Settings row movement and sidebar aliases.
    ns.UI:OpenSettings()
    flushTimers()
    local settingsPanel = ns.UI.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    local definitionIndices = {}
    for index, item in ipairs(corePage.items) do
        if item.definition then
            definitionIndices[#definitionIndices + 1] = index
            if #definitionIndices == 2 then
                break
            end
        end
    end
    local firstDefinition, secondDefinition = definitionIndices[1], definitionIndices[2]
    for _, token in ipairs({ "j", "s", "Down" }) do
        corePage.cursor = firstDefinition
        corePage:Render()
        send(token)
        check(
            "contract: settings down alias " .. token,
            corePage.cursor == secondDefinition,
            tostring(corePage.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        corePage.cursor = secondDefinition
        corePage:Render()
        send(token)
        check(
            "contract: settings up alias " .. token,
            corePage.cursor == firstDefinition,
            tostring(corePage.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "l", "d", "Tab" }) do
        settingsPanel:SwitchTab("actionhouse")
        send(token)
        check(
            "contract: settings sidebar next alias " .. token,
            settingsPanel.activeId ~= "actionhouse",
            tostring(settingsPanel.activeId) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        settingsPanel:SwitchTab("actionhouse")
        send(token)
        check(
            "contract: settings sidebar previous alias " .. token,
            settingsPanel.activeId ~= "actionhouse",
            tostring(settingsPanel.activeId) .. " for " .. token
        )
    end

    -- Plugin manager row movement aliases.
    check("contract: plugin manager tab exists", settingsPanel:FindTab("plugin-manager") ~= nil)
    settingsPanel:SwitchTab("plugin-manager")
    flushTimers()
    local manager = settingsPanel:GetManagerPage()
    manager:Render()
    check("contract: plugin manager has multiple entries", #manager.entries >= 2, tostring(#manager.entries))
    for _, token in ipairs({ "j", "s", "Down" }) do
        manager.cursor = 1
        manager:Render()
        send(token)
        check(
            "contract: plugin manager down alias " .. token,
            manager.cursor == 1 + 1,
            tostring(manager.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        manager.cursor = 2
        manager:Render()
        send(token)
        check(
            "contract: plugin manager up alias " .. token,
            manager.cursor == 1,
            tostring(manager.cursor) .. " for " .. token
        )
    end
    settingsPanel:SwitchTab("actionhouse")
    settingsPanel:Hide()
    flushTimers()

    -- Filters row movement, mouse button forms, and value-box wheel ownership.
    ns.UI:ShowDemo("buy")
    flushTimers()
    local filtersPanel = ns.UI.filtersPanel
    check("contract: filters panel opens", filtersPanel:Show() == true and filtersPanel:IsShown())
    flushTimers()
    for _, token in ipairs({ "j", "s", "Down" }) do
        filtersPanel.cursor = 1
        filtersPanel:Render()
        send(token)
        check(
            "contract: filters down alias " .. token,
            filtersPanel.cursor == 2,
            tostring(filtersPanel.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        filtersPanel.cursor = 3
        filtersPanel:Render()
        send(token)
        check(
            "contract: filters up alias " .. token,
            filtersPanel.cursor == 2,
            tostring(filtersPanel.cursor) .. " for " .. token
        )
    end
    filtersPanel.cursor = 1
    filtersPanel.draft.minLevel = 5
    filtersPanel.itemsDirty = true
    filtersPanel:Render()
    local filterScaleBefore = ns.db.textScale
    local filterMinBefore = filtersPanel.draft.minLevel or 0
    InputSim.simulateWheel(filtersPanel.rows[1].valueHit, 1)
    check(
        "contract: filter value wheel changes one level and not zoom",
        filtersPanel.draft.minLevel == filterMinBefore + 1
            and ns.db.textScale == filterScaleBefore
            and filtersPanel.cursor == 1,
        tostring(filtersPanel.draft.minLevel) .. " / " .. tostring(filtersPanel.cursor)
    )
    InputSim.simulateWheel(filtersPanel.rows[1].valueHit, -1)
    check(
        "contract: filter value wheel reverses level once",
        (filtersPanel.draft.minLevel or 0) == filterMinBefore,
        tostring(filtersPanel.draft.minLevel) .. " / expected " .. tostring(filterMinBefore)
    )
    filtersPanel.cursor = 3
    filtersPanel:Render()
    local filterUncollected = filtersPanel.draft.uncollected
    InputSim.simulateClick(filtersPanel.rows[3], "RightButton")
    check(
        "contract: filter right click toggles once with name button",
        filtersPanel.draft.uncollected == not filterUncollected and filtersPanel.cursor == 3,
        tostring(filtersPanel.draft.uncollected)
    )
    InputSim.simulateClick(filtersPanel.rows[3], 2)
    check(
        "contract: filter right click toggles once with numeric button",
        filtersPanel.draft.uncollected == filterUncollected and filtersPanel.cursor == 3,
        tostring(filtersPanel.draft.uncollected)
    )
    for _, token in ipairs({ "l", "d", "Tab" }) do
        filtersPanel:Hide(true)
        ns.UI:SetTab("buy")
        filtersPanel:Show()
        flushTimers()
        send(token)
        check(
            "contract: filter next tab alias " .. token,
            not filtersPanel:IsShown() and ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        filtersPanel:Hide(true)
        ns.UI:SetTab("buy")
        filtersPanel:Show()
        flushTimers()
        send(token)
        check(
            "contract: filter previous tab alias " .. token,
            not filtersPanel:IsShown() and ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    filtersPanel:Hide()
    ns.UI:SetTab("buy")
    InputSim.simulatePointer(nil)
    flushTimers()

    -- Plugin page movement: Panel translates w/s to canonical Up/Down.
    local pageState = { cursor = 2, tokens = {} }
    local pageHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-page",
        name = "Contract Page",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {
                ApplyTheme = function() end,
                Layout = function() end,
                Render = function() end,
                Show = function() end,
                Hide = function() end,
                Key = function(_, token, isRepeat)
                    if isRepeat then
                        return
                    end
                    pageState.tokens[#pageState.tokens + 1] = token
                    if token == "Down" or token == "j" then
                        pageState.cursor = pageState.cursor + 1
                    elseif token == "Up" or token == "k" then
                        pageState.cursor = pageState.cursor - 1
                    end
                end,
            }
        end,
    })
    check("contract fixture page plugin registers", pageHandle ~= nil)
    ns.UI:OpenPlugins("test.contract-page")
    flushTimers()
    local pluginPanel = ns.UI.pluginsPanel
    check(
        "contract: contract plugin page opens",
        pluginPanel:IsShown() and pluginPanel.activeId == "test.contract-page"
    )
    for _, token in ipairs({ "j", "s", "Down" }) do
        pageState.cursor = 2
        pageState.tokens = {}
        send(token)
        check(
            "contract: plugin page down alias " .. token,
            pageState.cursor == 3,
            tostring(pageState.cursor) .. " for " .. token
        )
        if token == "s" then
            check(
                "contract: plugin page receives canonical Down for s",
                pageState.tokens[1] == "Down",
                tostring(pageState.tokens[1])
            )
        end
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        pageState.cursor = 2
        pageState.tokens = {}
        send(token)
        check(
            "contract: plugin page up alias " .. token,
            pageState.cursor == 1,
            tostring(pageState.cursor) .. " for " .. token
        )
        if token == "w" then
            check(
                "contract: plugin page receives canonical Up for w",
                pageState.tokens[1] == "Up",
                tostring(pageState.tokens[1])
            )
        end
    end
    pluginPanel:Hide()
    pageHandle.Unregister()
    flushTimers()

    -- Board movement aliases.
    local savedTargets = {}
    for _, target in ipairs(ns.Targets:List()) do
        savedTargets[#savedTargets + 1] = { itemID = target.itemID, name = target.name, maxPrice = target.maxPrice }
    end
    ns.Targets:ClearAll()
    ns.Targets:Add(2770, "Contract A", 1000)
    ns.Targets:Add(2771, "Contract B", 2000)
    ns.Targets:Add(2772, "Contract C", 3000)
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:OpenBoard("targets", { refresh = false })
    flushTimers()
    local board = ns.UI.board
    check("contract: board has rows", board and board:IsShown() and #board.items >= 3)
    for _, token in ipairs({ "j", "s", "Down" }) do
        board.cursor = 1
        board:Render(true)
        send(token)
        check(
            "contract: board down alias " .. token,
            board.cursor == 2,
            tostring(board.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        board.cursor = 2
        board:Render(true)
        send(token)
        check(
            "contract: board up alias " .. token,
            board.cursor == 1,
            tostring(board.cursor) .. " for " .. token
        )
    end
    board:Hide()
    ns.Targets:ClearAll()
    for _, target in ipairs(savedTargets) do
        ns.Targets:Add(target.itemID, target.name, target.maxPrice)
    end
    flushTimers()

    -- History movement aliases.
    local historyPanel = ns.UI.historyPanel
    local savedSamples = historyPanel.samples
    local savedScroll = historyPanel.scroll
    local savedVisibleRows = historyPanel.visibleRows
    local savedMode = ns.UI.state.mode
    historyPanel.samples = ns.Demo.GetHistory({ itemID = 2770 })
    historyPanel.visibleRows = 3
    historyPanel.scroll = 2
    historyPanel.frame:Show()
    ns.UI.state.mode = "HISTORY"
    historyPanel:Render()
    for _, token in ipairs({ "j", "s", "Down" }) do
        historyPanel.scroll = 2
        historyPanel:Render()
        send(token)
        check(
            "contract: history down alias " .. token,
            historyPanel.scroll == 3,
            tostring(historyPanel.scroll) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        historyPanel.scroll = 2
        historyPanel:Render()
        send(token)
        check(
            "contract: history up alias " .. token,
            historyPanel.scroll == 1,
            tostring(historyPanel.scroll) .. " for " .. token
        )
    end
    historyPanel.frame:Hide()
    historyPanel.samples = savedSamples
    historyPanel.scroll = savedScroll
    historyPanel.visibleRows = savedVisibleRows
    ns.UI.state.mode = savedMode

    -- Theme picker movement aliases.
    local savedTheme = ns.Theme:Name()
    local savedDbTheme = ns.db.theme
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:OpenThemePicker()
    flushTimers()
    local themePicker = ns.UI.themePicker
    for _, token in ipairs({ "j", "s", "Down" }) do
        themePicker.selected = 1
        send(token)
        check(
            "contract: theme down alias " .. token,
            themePicker.selected == 2,
            tostring(themePicker.selected) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        themePicker.selected = 3
        send(token)
        check(
            "contract: theme up alias " .. token,
            themePicker.selected == 2,
            tostring(themePicker.selected) .. " for " .. token
        )
    end
    themePicker:Hide()
    ns.Theme:Set(savedTheme, false, false)
    ns.db.theme = savedDbTheme
    flushTimers()

    -- Sell form movement aliases (render stubbed to isolate key routing).
    local sellForm = ns.UI.sellForm
    local savedSellRender = sellForm.Render
    local savedSellForm = sellForm.form
    local savedSellMode = ns.UI.state.mode
    sellForm.Render = function() end
    sellForm.form = {
        fields = {
            { kind = "quantity", value = 1 },
            { kind = "duration", value = 1 },
            { kind = "money", value = 0 },
        },
        selected = 2,
    }
    ns.UI.state.mode = "SELLFORM"
    for _, token in ipairs({ "j", "s", "Down" }) do
        sellForm.form.selected = 2
        send(token)
        check(
            "contract: sell form down alias " .. token,
            sellForm.form.selected == 3,
            tostring(sellForm.form.selected) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        sellForm.form.selected = 2
        send(token)
        check(
            "contract: sell form up alias " .. token,
            sellForm.form.selected == 1,
            tostring(sellForm.form.selected) .. " for " .. token
        )
    end
    sellForm.Render = savedSellRender
    sellForm.form = savedSellForm
    ns.UI.state.mode = savedSellMode

    constantHandle.Unregister()
    constantHandle2.Unregister()
    ns.UI:SetTab("buy")
    ns.UI:Hide()
    flushTimers()
end
