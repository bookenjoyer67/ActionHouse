-- Blizzard auction house stays open; ActionHouse blocks input with the blocker
(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldMarketAvailable = ns.Market.Available
    local oldMarketMultiSearch = ns.Market.MultiSearch
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldCloseAuctionHouse = calls.closeAuctionHouse
    local oldCloseAuctionHouseCount = calls.closeAuctionHouseCount
    local ahWidgets = ahFrame.__testWidgets
    local staticPopup = rawget(_G, "StaticPopup")
    local staticPopupButton = staticPopup and staticPopup.__testButton
    local function blizzardMouseFlags()
        return table.concat({
            tostring(ahFrame:IsMouseEnabled()),
            tostring(ahFrame:IsMouseWheelEnabled()),
            tostring(ahWidgets.button:IsMouseEnabled()),
            tostring(ahWidgets.button:IsMouseWheelEnabled()),
            tostring(ahWidgets.row:IsMouseEnabled()),
            tostring(ahWidgets.row:IsMouseWheelEnabled()),
            tostring(ahWidgets.scroll:IsMouseEnabled()),
            tostring(ahWidgets.scroll:IsMouseWheelEnabled()),
            tostring(ahWidgets.scrollChild:IsMouseEnabled()),
            tostring(ahWidgets.scrollChild:IsMouseWheelEnabled()),
            tostring(staticPopupButton:IsMouseEnabled()),
            tostring(staticPopupButton:IsMouseWheelEnabled()),
        }, "/")
    end
    local function checkBlizzardMouseDisabled(label)
        check(
            label,
            not ahFrame:IsMouseEnabled()
                and not ahFrame:IsMouseWheelEnabled()
                and not ahWidgets.button:IsMouseEnabled()
                and not ahWidgets.button:IsMouseWheelEnabled()
                and not ahWidgets.row:IsMouseEnabled()
                and not ahWidgets.row:IsMouseWheelEnabled()
                and not ahWidgets.scroll:IsMouseEnabled()
                and not ahWidgets.scroll:IsMouseWheelEnabled()
                and not ahWidgets.scrollChild:IsMouseEnabled()
                and not ahWidgets.scrollChild:IsMouseWheelEnabled()
                and staticPopupButton:IsMouseEnabled()
                and staticPopupButton:IsMouseWheelEnabled(),
            blizzardMouseFlags()
        )
    end
    local function checkBlizzardMouseRestored(label)
        -- Restore re-enables every recorded widget because prior mouse/wheel
        -- flags cannot be read safely from secret booleans on Forever.
        check(
            label,
            ahFrame:IsMouseEnabled()
                and ahFrame:IsMouseWheelEnabled()
                and ahWidgets.button:IsMouseEnabled()
                and ahWidgets.button:IsMouseWheelEnabled()
                and ahWidgets.row:IsMouseEnabled()
                and ahWidgets.row:IsMouseWheelEnabled()
                and ahWidgets.scroll:IsMouseEnabled()
                and ahWidgets.scroll:IsMouseWheelEnabled()
                and ahWidgets.scrollChild:IsMouseEnabled()
                and ahWidgets.scrollChild:IsMouseWheelEnabled()
                and staticPopupButton:IsMouseEnabled()
                and staticPopupButton:IsMouseWheelEnabled(),
            blizzardMouseFlags()
        )
    end
    local function checkBlockerLayering(label)
        check(
            label,
            ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
                and ui.blocker:GetFrameLevel() == 999
                and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
                and ui.frame:GetFrameLevel() == 1000
                and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel(),
            tostring(ui.blocker:GetFrameStrata())
                .. "/"
                .. tostring(ui.blocker:GetFrameLevel())
                .. "/"
                .. tostring(ui.frame:GetFrameStrata())
                .. "/"
                .. tostring(ui.frame:GetFrameLevel())
        )
    end
    local blockerWheelTrueCalls = 0
    local originalBlockerEnableMouseWheel = ui.blocker.EnableMouseWheel
    ui.blocker.EnableMouseWheel = function(blockerSelf, enabled)
        if enabled == true then
            blockerWheelTrueCalls = blockerWheelTrueCalls + 1
        end
        return originalBlockerEnableMouseWheel(blockerSelf, enabled)
    end
    local function actionHouseWheelFlags()
        local row = ui.list.rowFrames[1]
        return table.concat({
            tostring(ui.frame:IsMouseWheelEnabled()),
            tostring(ui.list.frame:IsMouseWheelEnabled()),
            tostring(ui.blocker:IsMouseWheelEnabled()),
            tostring(blockerWheelTrueCalls),
            tostring(ui.frame:GetScript("OnMouseWheel") ~= nil),
            tostring(ui.list.frame:GetScript("OnMouseWheel") ~= nil),
            tostring(ui.blocker:GetScript("OnMouseWheel") ~= nil),
            tostring(row and row:IsMouseEnabled() or nil),
        }, "/")
    end
    local function checkActionHouseWheelIntact(label)
        local row = ui.list.rowFrames[1]
        check(
            label,
            ui.frame:IsMouseWheelEnabled()
                and ui.list.frame:IsMouseWheelEnabled()
                and not ui.blocker:IsMouseWheelEnabled()
                and blockerWheelTrueCalls == 0
                and ui.frame:GetScript("OnMouseWheel") ~= nil
                and ui.list.frame:GetScript("OnMouseWheel") ~= nil
                and ui.blocker:GetScript("OnMouseWheel") == nil
                and (row == nil or row:IsMouseEnabled()),
            actionHouseWheelFlags()
        )
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ui:Hide()
    ahFrame.__shown = true
    local hidesBeforeShowReal = ahFrame.__hideCount
    local closesBeforeShowReal = calls.closeAuctionHouseCount or 0
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowReal live keeps Blizzard AuctionHouseFrame shown",
        ahFrame:IsShown(),
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled(
        "AH stay open: ShowReal live makes Blizzard AH frame and descendants mouse-inert"
    )
    checkActionHouseWheelIntact(
        "AH stay open: ShowReal live keeps ActionHouse and list wheel enabled without blocker wheel capture"
    )
    local suppressRecordCount = ui.blizzardMouseRecords and #ui.blizzardMouseRecords or 0
    ui:SuppressBlizzardAuctionHouse()
    check(
        "AH stay open: repeated suppression does not duplicate records or disable ActionHouse wheel",
        suppressRecordCount > 0
            and ui.blizzardMouseRecords ~= nil
            and #ui.blizzardMouseRecords == suppressRecordCount
            and ui.frame:IsMouseWheelEnabled()
            and ui.list.frame:IsMouseWheelEnabled()
            and not ui.blocker:IsMouseWheelEnabled()
            and blockerWheelTrueCalls == 0,
        tostring(suppressRecordCount)
            .. "/"
            .. tostring(ui.blizzardMouseRecords and #ui.blizzardMouseRecords or -1)
            .. "/"
            .. actionHouseWheelFlags()
    )
    checkBlockerLayering("AH stay open: blocker and ActionHouse frame keep their original strata/levels")
    check(
        "AH stay open: ShowReal live never calls AuctionHouseFrame:Hide",
        ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    check(
        "AH stay open: ShowReal live produces no AUCTION_HOUSE_CLOSED close",
        ns.Compat.ahOpen == true
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat:IsAuctionHouseOpen() == true,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring((calls.closeAuctionHouseCount or 0) - closesBeforeShowReal)
            .. "/"
            .. tostring(ns.Compat:IsAuctionHouseOpen())
    )
    ahFrame:Show()
    ahFrame:SetShown(true)
    check(
        "AH stay open: external Show/SetShown(true) stay shown without re-hide hooks",
        ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    check(
        "AH stay open: no hide/re-hide hooks installed on Blizzard AH Show or mouse scripts",
        ahFrame.__hooks.OnShow == nil
            and ahFrame.__hooks.OnHide == nil
            and ahFrame.__hooks.OnMouseDown == nil
            and ahFrame.__hooks.OnMouseUp == nil
            and ahFrame.__hooks.OnMouseWheel == nil
            and rawget(ahFrame, "__secureMethodHooks") == nil,
        tostring(ahFrame.__hooks.OnShow)
    )

    ui:Hide()
    check(
        "AH stay open: hiding ActionHouse keeps Blizzard AH shown and session open",
        not ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true
            and ns.Compat:IsAuctionHouseOpen() == true,
        tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: hiding ActionHouse restores Blizzard AH mouse flags")
    checkActionHouseWheelIntact("AH stay open: hiding ActionHouse keeps ActionHouse wheel handling intact")
    ui:Hide()
    checkBlizzardMouseRestored("AH stay open: repeated hide keeps Blizzard AH mouse flags restored")
    ui:ShowReal({ favorites = false })
    checkBlizzardMouseDisabled("AH stay open: second live show disables Blizzard AH widgets again")
    ui:Hide()
    checkBlizzardMouseRestored("AH stay open: second hide restores Blizzard AH mouse flags")

    local function secretBooleanError()
        error("attempt to compare local 'shown' (a secret boolean value, while execution tainted by 'ActionHouse')", 0)
    end
    local secretWidgets = {
        ahFrame,
        ahWidgets.button,
        ahWidgets.row,
        ahWidgets.scroll,
        ahWidgets.scrollChild,
    }
    local function installThrowingBoolGetters()
        for _, widget in ipairs(secretWidgets) do
            rawset(widget, "IsShown", secretBooleanError)
            rawset(widget, "IsMouseEnabled", secretBooleanError)
            rawset(widget, "IsMouseWheelEnabled", secretBooleanError)
        end
    end
    local function restoreBoolGetters()
        for _, widget in ipairs(secretWidgets) do
            rawset(widget, "IsShown", nil)
            rawset(widget, "IsMouseEnabled", nil)
            rawset(widget, "IsMouseWheelEnabled", nil)
        end
    end
    local function blizzardSubtreeRawFlags(expectedMouse, expectedWheel)
        for _, widget in ipairs(secretWidgets) do
            if rawget(widget, "__mouseEnabled") ~= expectedMouse or rawget(widget, "__mouseWheel") ~= expectedWheel then
                return false
            end
        end
        return true
    end
    local syncScanCalls = 0
    local originalSyncScanState = ui.SyncScanState
    ui.SyncScanState = function(uiSelf, ...)
        syncScanCalls = syncScanCalls + 1
        return originalSyncScanState(uiSelf, ...)
    end
    installThrowingBoolGetters()
    local secretShowOk, secretShowErr = pcall(function()
        ui:ShowReal({ favorites = false })
    end)
    local disabledWithSecret = blizzardSubtreeRawFlags(false, false)
    local secretSuppressOk = pcall(ui.SuppressBlizzardAuctionHouse, ui)
    local stillDisabledWithSecret = blizzardSubtreeRawFlags(false, false)
    local secretOnShowOk = pcall(InputSim.fire, ui.frame, "OnShow")
    local syncScanAfterOnShow = syncScanCalls
    local secretHideOk = pcall(function()
        ui:Hide()
    end)
    local restoredWithSecret = blizzardSubtreeRawFlags(true, true)
    restoreBoolGetters()
    ui.SyncScanState = originalSyncScanState
    check(
        "AH stay open: secret boolean getters never crash suppression/restore or abort OnShow",
        secretShowOk
            and secretSuppressOk
            and secretOnShowOk
            and secretHideOk
            and disabledWithSecret
            and stillDisabledWithSecret
            and restoredWithSecret
            and syncScanAfterOnShow > 0
            and not ui:IsShown(),
        tostring(secretShowOk)
            .. "/"
            .. tostring(secretShowErr)
            .. "/"
            .. tostring(secretSuppressOk)
            .. "/"
            .. tostring(secretOnShowOk)
            .. "/"
            .. tostring(secretHideOk)
            .. "/"
            .. tostring(disabledWithSecret)
            .. "/"
            .. tostring(restoredWithSecret)
            .. "/"
            .. tostring(syncScanAfterOnShow)
    )
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: show/hide/show cycle never hides or closes Blizzard AH",
        ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
            .. "/"
            .. tostring((calls.closeAuctionHouseCount or 0) - closesBeforeShowReal)
    )
    checkBlizzardMouseDisabled("AH stay open: show/hide/show cycle leaves Blizzard AH mouse-inert while displayed")

    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(600)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: high realistic Blizzard AH level stays untouched below the ActionHouse blocker",
        ui.blocker:IsShown()
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:IsShown()
            and ahFrame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ahFrame:GetFrameLevel() == 600
            and ahFrame:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameStrata())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
    )
    checkBlizzardMouseDisabled("AH stay open: high-level Blizzard AH remains mouse-inert")
    check(
        "AH stay open: outside-window hit testing at high Blizzard level lands on the blocker",
        InputSim.hitTest({ ahFrame, ui.blocker }) == ui.blocker,
        tostring(InputSim.hitTest({ ahFrame, ui.blocker }) and InputSim.hitTest({ ahFrame, ui.blocker }).__name)
    )

    ahFrame:SetFrameStrata("TOOLTIP")
    ahFrame:SetFrameLevel(40)
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: Blizzard stratum changes are never mutated and leave ActionHouse layering intact",
        ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:GetFrameStrata() == "TOOLTIP"
            and ahFrame:GetFrameLevel() == 40,
        tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameStrata())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
    )
    checkBlockerLayering("AH stay open: higher Blizzard strata keeps blocker and frame layering")

    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ui:ShowReal({ favorites = false })
    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local rowCountBefore = ui.state:GetRowCount()
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "AH stay open: gamepad D-pad row navigation works while Blizzard AH is mouse-inert",
        rowCountBefore > 1 and ui.state.cursor == 2,
        tostring(rowCountBefore) .. "/" .. tostring(ui.state.cursor)
    )
    check(
        "AH stay open: blocker sits above default Blizzard AH and below ActionHouse frame",
        ui.blocker:GetFrameLevel() == 999
            and ui.blocker:GetFrameLevel() > ahFrame:GetFrameLevel()
            and ui.frame:GetFrameLevel() == 1000,
        tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
    )
    local row = ui.list.rowFrames[1]
    local targetIndex = row and row.dataIndex
    ui.state:SetCursor(math.min(ui.state:GetRowCount(), 3))
    ui:Refresh()
    local hit = InputSim.hitTest({ ahFrame, ui.blocker, ui.frame })
    check(
        "AH stay open: ActionHouse row is topmost at its points under gamepad cursor hit testing",
        row ~= nil and row:IsShown() and row:IsMouseEnabled() and hit == row,
        tostring(hit and (hit.__name or hit.index)) .. "/" .. tostring(row and row.index)
    )
    local cursorBeforeClick = ui.state.cursor
    InputSim.simulatePointer(hit or row)
    InputSim.simulateClick(hit or row, "LeftButton")
    check(
        "AH stay open: gamepad cursor click on ActionHouse row selects it",
        hit == row
            and targetIndex ~= nil
            and cursorBeforeClick ~= targetIndex
            and ui.state.cursor == targetIndex
            and ui:IsShown(),
        tostring(hit == row)
            .. "/"
            .. tostring(cursorBeforeClick)
            .. "/"
            .. tostring(targetIndex)
            .. "/"
            .. tostring(ui.state.cursor)
    )

    ns.Gamepad.repeatButton = "PADDDOWN"
    ns.Gamepad.repeatElapsed = 0.4
    ns.Gamepad.repeatWait = 0.12
    ns.Gamepad.held = { PADDDOWN = true }
    local clickHandled = InputSim.simulateClick(ui.blocker, "LeftButton")
    check(
        "AH stay open: blocker swallows clicks and stops gamepad repeat",
        clickHandled == true
            and ns.Gamepad.repeatButton == nil
            and next(ns.Gamepad.held) == nil
            and ui.blocker:IsShown()
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(clickHandled)
            .. "/"
            .. tostring(ns.Gamepad.repeatButton)
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
    )
    check(
        "AH stay open: blocker mousedown suppression leaves blocker wheel-free",
        not ui.blocker:IsMouseWheelEnabled()
            and blockerWheelTrueCalls == 0
            and ui.blocker:GetScript("OnMouseWheel") == nil,
        actionHouseWheelFlags() .. "/" .. tostring(ui.blocker:GetScript("OnMouseWheel"))
    )
    ns.Gamepad.repeatButton = "PADDRIGHT"
    ns.Gamepad.repeatElapsed = 0.4
    ns.Gamepad.repeatWait = 0.12
    ns.Gamepad.held = { PADDRIGHT = true }
    local wheelOnBlocker = InputSim.simulateWheel(ui.blocker, 1)
    check(
        "AH stay open: blocker does not swallow wheel while wheel still stops gamepad repeat",
        wheelOnBlocker == false
            and ns.Gamepad.repeatButton == nil
            and next(ns.Gamepad.held) == nil
            and ui.blocker:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(wheelOnBlocker)
            .. "/"
            .. tostring(ns.Gamepad.repeatButton)
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )

    ui:OnCombat(true)
    ui:OnCombat(false)
    checkActionHouseWheelIntact(
        "AH stay open: combat end suppression leaves blocker wheel-free and ActionHouse wheel intact"
    )

    local totalRows = ui.state:GetRowCount()
    ui.state:SetCursor(1)
    ui:Refresh()
    local wheelRow = ui.list.rowFrames[1]
    local rowWheelHandledDown = InputSim.simulateWheel(wheelRow, -1)
    local cursorAfterRowDown = ui.state.cursor
    local rowWheelHandledUp = InputSim.simulateWheel(wheelRow, 1)
    check(
        "AH stay open: wheel over a list row scrolls the main list down/up by 3",
        wheelRow ~= nil
            and totalRows > 1
            and rowWheelHandledDown ~= true
            and rowWheelHandledUp ~= true
            and cursorAfterRowDown == math.min(totalRows, 4)
            and ui.state.cursor == math.max(1, math.min(totalRows, 4) - 3),
        tostring(wheelRow ~= nil)
            .. "/"
            .. tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterRowDown)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local listRefreshCalls = 0
    local originalListRefresh = ui.list.Refresh
    ui.list.Refresh = function(listSelf, ...)
        listRefreshCalls = listRefreshCalls + 1
        return originalListRefresh(listSelf, ...)
    end
    InputSim.simulateWheel(wheelRow, -1)
    local cursorAfterDownWheel = ui.state.cursor
    InputSim.simulateWheel(wheelRow, 1)
    local cursorAfterUpWheel = ui.state.cursor
    ui.list.Refresh = originalListRefresh
    check(
        "AH stay open: simulated wheel moves by 3 per notch and calls List:Refresh",
        totalRows > 1
            and cursorAfterDownWheel == math.min(totalRows, 4)
            and cursorAfterUpWheel == math.max(1, math.min(totalRows, 4) - 3)
            and listRefreshCalls >= 2,
        tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterDownWheel)
            .. "/"
            .. tostring(cursorAfterUpWheel)
            .. "/"
            .. tostring(listRefreshCalls)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local savedScale = ns.Fonts:GetPercent()
    ui:SetTextScale(100)
    ctrlDown = true
    local zoomCursorBefore = ui.state.cursor
    InputSim.simulateWheel(ui.frame, 1)
    local zoomedInScale = ns.Fonts:GetPercent()
    InputSim.simulateWheel(ui.frame, -1)
    local zoomedOutScale = ns.Fonts:GetPercent()
    ctrlDown = false
    ui:SetTextScale(savedScale)
    ui:Refresh()
    check(
        "AH stay open: ctrl+wheel over ActionHouse still adjusts text scale without scrolling",
        zoomedInScale == 100 + ns.Fonts.STEP
            and zoomedOutScale == 100
            and ui.state.cursor == zoomCursorBefore,
        tostring(zoomedInScale)
            .. "/"
            .. tostring(zoomedOutScale)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(zoomCursorBefore)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local wheelChild = wheelRow and wheelRow.nameBox
    local childWheelHandledDown = InputSim.simulateWheel(wheelChild, -1)
    local cursorAfterChildDown = ui.state.cursor
    local childWheelHandledUp = InputSim.simulateWheel(wheelChild, 1)
    check(
        "AH stay open: wheel over a row child forwards to list scroll once",
        wheelChild ~= nil
            and totalRows > 1
            and childWheelHandledDown ~= true
            and childWheelHandledUp ~= true
            and cursorAfterChildDown == math.min(totalRows, 4)
            and ui.state.cursor == math.max(1, math.min(totalRows, 4) - 3),
        tostring(wheelChild ~= nil)
            .. "/"
            .. tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterChildDown)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    ui:SetTextScale(100)
    ctrlDown = true
    local rowZoomCursorBefore = ui.state.cursor
    InputSim.simulateWheel(wheelRow, 1)
    local rowZoomedIn = ns.Fonts:GetPercent()
    InputSim.simulateWheel(wheelRow, -1)
    local rowZoomedOut = ns.Fonts:GetPercent()
    ctrlDown = false
    ui:SetTextScale(savedScale)
    ui:Refresh()
    check(
        "AH stay open: ctrl+wheel over a list row zooms text without scrolling",
        rowZoomedIn == 100 + ns.Fonts.STEP
            and rowZoomedOut == 100
            and ui.state.cursor == rowZoomCursorBefore,
        tostring(rowZoomedIn)
            .. "/"
            .. tostring(rowZoomedOut)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(rowZoomCursorBefore)
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    InputSim.pressEscape()
    check(
        "AH stay open: Esc closes qty prompt with catcher focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.prompt.edit:SetFocus()
    InputSim.fire(ui.prompt.edit, "OnEscapePressed")
    check(
        "AH stay open: Esc closes qty prompt with EditBox focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.prompt.edit:SetFocus()
    InputSim.simulateClick(ui.prompt.edit, "MiddleButton")
    check(
        "AH stay open: middle click on qty prompt EditBox closes prompt without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    InputSim.simulateClick(ui.prompt.frame, "MiddleButton")
    check(
        "AH stay open: middle click on qty prompt closes prompt with catcher focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    ui:ShowBlizzard()
    check(
        "AH stay open: :blizzard restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: :blizzard restores Blizzard AH mouse flags")
    ui:ShowBlizzard()
    checkBlizzardMouseRestored("AH stay open: repeated :blizzard leaves Blizzard AH mouse flags restored")

    ns.Market.Available = function()
        return true
    end
    ns.Market.MultiSearch = function()
        return true
    end
    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowAuctionator precondition keeps Blizzard AH open",
        ahFrame:IsShown() and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled("AH stay open: ShowAuctionator precondition disables Blizzard AH mouse")
    check("AH stay open: ShowAuctionator switches", ui:ShowAuctionator() == true)
    check(
        "AH stay open: ShowAuctionator restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: ShowAuctionator restores Blizzard AH mouse flags")

    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowAuctionatorSearch precondition keeps Blizzard AH open",
        ahFrame:IsShown() and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled("AH stay open: ShowAuctionatorSearch precondition disables Blizzard AH mouse")
    check("AH stay open: ShowAuctionatorSearch switches", ui:ShowAuctionatorSearch("copper", true) == true)
    check(
        "AH stay open: ShowAuctionatorSearch restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: ShowAuctionatorSearch restores Blizzard AH mouse flags")
    ns.Market.Available = oldMarketAvailable
    ns.Market.MultiSearch = oldMarketMultiSearch

    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    checkBlizzardMouseDisabled("AH stay open: CloseAH precondition disables Blizzard AH mouse")
    local hidesBeforeClose = ahFrame.__hideCount
    calls.closeAuctionHouse = nil
    ui:CloseAH()
    check(
        "AH stay open: CloseAH closes the session explicitly without our code hiding Blizzard AH",
        ahFrame:IsShown()
            and not ui:IsShown()
            and calls.closeAuctionHouse == true
            and ahFrame.__hideCount == hidesBeforeClose,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.closeAuctionHouse)
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeClose)
    )
    checkBlizzardMouseRestored("AH stay open: CloseAH restores Blizzard AH mouse flags")

    ui:Hide()
    ahFrame.__shown = true
    ns.Compat.ahOpen = false
    local hidesBeforeEvents = ahFrame.__hideCount
    local closesBeforeEvents = calls.closeAuctionHouseCount or 0
    ns.db.autoShow = true
    check(
        "AH stay open: AUCTION_HOUSE_SHOW event dispatched",
        InputSim.dispatchEvent("AUCTION_HOUSE_SHOW") > 0
    )
    check(
        "AH stay open: AUCTION_HOUSE_SHOW tracks open and auto-shows ActionHouse without hiding Blizzard AH",
        ns.Compat.ahOpen == true
            and ns.Compat:IsAuctionHouseOpen() == true
            and ui:IsShown()
            and not ui.state.demo
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeEvents
            and (calls.closeAuctionHouseCount or 0) == closesBeforeEvents,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeEvents)
    )
    checkBlizzardMouseDisabled("AH stay open: AUCTION_HOUSE_SHOW re-applies Blizzard AH mouse suppression")
    ns.db.autoShow = false
    check(
        "AH stay open: AUCTION_HOUSE_CLOSED event dispatched",
        InputSim.dispatchEvent("AUCTION_HOUSE_CLOSED") > 0
    )
    check(
        "AH stay open: AUCTION_HOUSE_CLOSED tracks closed and hides ActionHouse without touching Blizzard AH",
        ns.Compat.ahOpen == false
            and ns.Compat:IsAuctionHouseOpen() == false
            and not ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeEvents
            and (calls.closeAuctionHouseCount or 0) == closesBeforeEvents,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring(ns.Compat:IsAuctionHouseOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseRestored("AH stay open: AUCTION_HOUSE_CLOSED restores Blizzard AH mouse flags")
    checkBlizzardMouseRestored("AH stay open: AUCTION_HOUSE_CLOSED leaves Blizzard AH mouse flags restored")
    flushTimers()

    ui.blocker.EnableMouseWheel = originalBlockerEnableMouseWheel
    ns.Gamepad:StopRepeat()
    ui:Hide()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    calls.closeAuctionHouse = oldCloseAuctionHouse
    calls.closeAuctionHouseCount = oldCloseAuctionHouseCount
    flushTimers()
end)()

-- ActionHouse stays permanently above Blizzard's auction house by frame level;
-- suppression is a minimal show-time fallback and never runs on click/refresh.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local ahWidgets = ahFrame.__testWidgets
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()

    local function findRow(dataIndex)
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex == dataIndex then
                return frame
            end
        end
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    ui:Hide()
    flushTimers()

    local suppressCalls = 0
    local originalSuppress = ui.SuppressBlizzardAuctionHouse
    ui.SuppressBlizzardAuctionHouse = function(self, ...)
        suppressCalls = suppressCalls + 1
        return originalSuppress(self, ...)
    end

    local lateChild = CreateFrame("Button", "AuctionHouseLateChild", ahFrame)
    lateChild:EnableMouse(true)
    lateChild:EnableMouseWheel(true)
    lateChild:SetFrameLevel(900)
    ahWidgets.button:SetFrameLevel(600)
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)

    ui:ShowReal({ favorites = false })
    ui:StartPeriodicSync()
    flushTimers()
    check(
        "frame shield: ShowReal runs one minimal best-effort suppression pass",
        suppressCalls == 1 and ahFrame:IsShown(),
        tostring(suppressCalls) .. "/" .. tostring(ahFrame:IsShown())
    )

    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local shieldRow = findRow(1)
    check(
        "frame shield: root is high FULLSCREEN_DIALOG and blocker is root level - 1",
        ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.blocker:GetFrameLevel() == ui.frame:GetFrameLevel() - 1,
        tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    check(
        "frame shield: rows and row children sit above the blocker and realistic Blizzard AH levels",
        shieldRow ~= nil
            and shieldRow:GetFrameLevel() > ui.frame:GetFrameLevel()
            and shieldRow:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and shieldRow:GetFrameLevel() > 900
            and shieldRow.nameBox ~= nil
            and shieldRow.nameBox:GetFrameLevel() > ui.frame:GetFrameLevel()
            and ahFrame:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and ahWidgets.button:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and lateChild:GetFrameLevel() < ui.blocker:GetFrameLevel(),
        tostring(shieldRow and shieldRow:GetFrameLevel())
            .. "/"
            .. tostring(shieldRow and shieldRow.nameBox and shieldRow.nameBox:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ahWidgets.button:GetFrameLevel())
            .. "/"
            .. tostring(lateChild:GetFrameLevel())
    )
    local hitRow = InputSim.hitTest({ ahFrame, ui.blocker, ui.frame })
    check(
        "frame shield: ActionHouse row is topmost over a high realistic Blizzard AH child",
        hitRow == shieldRow and hitRow ~= ui.blocker and hitRow ~= ahFrame,
        tostring(hitRow == shieldRow) .. "/" .. tostring(hitRow and hitRow.__name)
    )
    local hitOutside = InputSim.hitTest({ ahFrame, ui.blocker })
    check(
        "frame shield: blocker swallows outside clicks above Blizzard AH",
        hitOutside == ui.blocker,
        tostring(hitOutside and hitOutside.__name)
    )

    -- Re-enable Blizzard widgets; refresh and mouse paths must not walk or
    -- mutate Blizzard's widget tree. The frame-level shield still wins.
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)
    ahWidgets.button:SetFrameLevel(600)
    lateChild:EnableMouse(true)
    lateChild:EnableMouseWheel(true)
    lateChild:SetFrameLevel(900)
    local blizzardSetterCalls = 0
    local originalButtonEnableMouse = ahWidgets.button.EnableMouse
    local originalButtonEnableWheel = ahWidgets.button.EnableMouseWheel
    local originalButtonSetLevel = ahWidgets.button.SetFrameLevel
    local function countSetter(original)
        return function(widget, ...)
            blizzardSetterCalls = blizzardSetterCalls + 1
            return original(widget, ...)
        end
    end
    ahWidgets.button.EnableMouse = countSetter(originalButtonEnableMouse)
    ahWidgets.button.EnableMouseWheel = countSetter(originalButtonEnableWheel)
    ahWidgets.button.SetFrameLevel = countSetter(originalButtonSetLevel)
    suppressCalls = 0

    ui:Refresh()
    check(
        "no click-path suppression: Refresh never walks or mutates Blizzard AH widgets",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:GetFrameLevel() == 600,
        tostring(suppressCalls) .. "/" .. tostring(blizzardSetterCalls) .. "/" .. tostring(ahWidgets.button:GetFrameLevel())
    )

    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local clickRow = findRow(2)
    local clickIndex = clickRow and clickRow.dataIndex
    InputSim.simulateClick(clickRow, "LeftButton")
    check(
        "no click-path suppression: row OnMouseDown selects and never walks Blizzard AH",
        clickRow ~= nil
            and clickIndex ~= nil
            and ui.state.cursor == clickIndex
            and suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:GetFrameLevel() == 600,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(clickIndex)
    )

    InputSim.simulateClick(ui.blocker, "LeftButton")
    InputSim.fire(ui.catcher, "OnEditFocusGained")
    check(
        "no click-path suppression: blocker and focus handlers never walk Blizzard AH",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and lateChild:IsMouseEnabled()
            and lateChild:GetFrameLevel() == 900,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(lateChild:IsMouseEnabled())
    )

    advanceTime(0.5)
    for _ = 1, 6 do
        flushTimers()
    end
    InputSim.dispatchEvent("AUCTION_ITEM_LIST_UPDATE")
    check(
        "no periodic suppression: ticks and AH events never walk or mutate Blizzard AH widgets",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and lateChild:IsMouseEnabled()
            and lateChild:GetFrameLevel() == 900,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(lateChild:IsMouseEnabled())
    )

    ahWidgets.button.EnableMouse = originalButtonEnableMouse
    ahWidgets.button.EnableMouseWheel = originalButtonEnableWheel
    ahWidgets.button.SetFrameLevel = originalButtonSetLevel

    -- StaticPopup/confirm interactions remain above the blocker and reachable.
    if ui.confirm:IsShown() then
        ui.confirm:Close()
    end
    local confirmCancelled = 0
    ui:OpenConfirm("Reachability test", function() end, function()
        confirmCancelled = confirmCancelled + 1
    end)
    flushTimers()
    local hitConfirm = InputSim.hitTest({ ui.blocker, ui.frame })
    check(
        "frame shield: ActionHouse Confirm frame and buttons sit above blocker and hit test reaches them",
        ui.confirm:IsShown()
            and ui.confirm.frame:GetFrameLevel() > ui.frame:GetFrameLevel()
            and ui.confirm.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and (hitConfirm == ui.confirm.confirmButton or hitConfirm == ui.confirm.cancelButton)
            and hitConfirm ~= ui.blocker,
        tostring(ui.confirm.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(hitConfirm and (hitConfirm == ui.confirm.confirmButton and "confirm" or "cancel"))
    )
    InputSim.simulateClick(ui.confirm.cancelButton, "LeftButton")
    check(
        "frame shield: clicking Confirm cancel remains reachable above blocker",
        not ui.confirm:IsShown() and confirmCancelled == 1,
        tostring(ui.confirm:IsShown()) .. "/" .. tostring(confirmCancelled)
    )

    if ns.ProtectedActions.HasBuyoutPrompt and ns.ProtectedActions:HasBuyoutPrompt() then
        ns.ProtectedActions:ClearBuyout()
    end
    local buyoutShown = ns.ProtectedActions:ShowBuyoutPrompt(999001, 4321, {}, "NORMAL")
    local buyoutPopup = __securePopups.BUYOUT_AUCTION
    check(
        "frame shield: Blizzard StaticPopup buyout dialog stays above ActionHouse and its blocker",
        buyoutShown
            and buyoutPopup ~= nil
            and buyoutPopup.__strata == "FULLSCREEN_DIALOG"
            and buyoutPopup.__level > ui.frame:GetFrameLevel()
            and buyoutPopup.__level > ui.blocker:GetFrameLevel(),
        tostring(buyoutShown)
            .. "/"
            .. tostring(buyoutPopup and buyoutPopup.__strata)
            .. "/"
            .. tostring(buyoutPopup and buyoutPopup.__level)
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    ns.Keymap:OnKey("n", "N")
    flushTimers()
    check(
        "frame shield: StaticPopup buyout dialog cancels cleanly from key handling",
        not ns.ProtectedActions:HasBuyoutPrompt() and __securePopups.BUYOUT_AUCTION == nil,
        tostring(ns.ProtectedActions:HasBuyoutPrompt())
    )

    for index = #ahFrame.__children, 1, -1 do
        if ahFrame.__children[index] == lateChild then
            table.remove(ahFrame.__children, index)
        end
    end
    ui.SuppressBlizzardAuctionHouse = originalSuppress
    ui:Hide()
    flushTimers()
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()

-- Live Sell tab row clicks select the row and open the posting form.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local ahWidgets = ahFrame.__testWidgets
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    if ui:IsShown() then
        ui:Hide()
    end
    flushTimers()
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui:ShowReal({ favorites = false })
    ui:StartPeriodicSync()
    flushTimers()
    ui:SetTab("sell")
    flushTimers()
    check(
        "sell click: live sell tab has bag rows",
        ui.state.tab == "sell" and not ui.state.demo and ui.state:GetRowCount() >= 2,
        tostring(ui.state.tab) .. "/" .. tostring(ui.state:GetRowCount())
    )
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local firstRow, secondRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            if frame.dataIndex == 1 then
                firstRow = frame
            elseif frame.dataIndex == 2 then
                secondRow = frame
            end
        end
    end
    check(
        "sell click: sell rows are rendered and mouse-enabled",
        firstRow ~= nil
            and secondRow ~= nil
            and firstRow:IsMouseEnabled()
            and secondRow:IsMouseEnabled(),
        tostring(firstRow ~= nil) .. "/" .. tostring(secondRow ~= nil)
    )
    local secondData = ui.state.rows[2]
    InputSim.simulatePointer(firstRow)
    InputSim.simulateClick(secondRow, "LeftButton")
    check(
        "sell click: left-click selects the clicked sell row",
        ui.state.cursor == 2
            and secondRow.dataIndex == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == secondData
            and type(ui.detailText) == "string",
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode)
    )
    local nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    check("sell click: commodity name overlay is rendered", nameBoxRow ~= nil)
    if nameBoxRow then
        ui.state:SetCursor(1)
        ui:Refresh()
        InputSim.simulateClick(nameBoxRow.nameBox, "LeftButton")
        check(
            "sell click: left-click on commodity name overlay selects its row",
            ui.state.cursor == nameBoxRow.dataIndex and ui.state.mode == "NORMAL",
            tostring(ui.state.cursor) .. "/" .. tostring(nameBoxRow.dataIndex)
        )
    end
    local firstData = ui.state.rows[1]
    InputSim.simulatePointer(secondRow)
    InputSim.simulateClick(firstRow, "RightButton")
    local form = ns.Sell:GetForm()
    check(
        "sell click: right-click opens the sell form for the clicked row",
        ui.sellForm:IsShown()
            and ui.state.mode == "SELLFORM"
            and ui.state.cursor == 1
            and form ~= nil
            and form.row == firstData,
        tostring(ui.sellForm:IsShown())
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(form ~= nil)
    )
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui.state.mode = "NORMAL"
    ui:SetTab("sell")
    flushTimers()
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)
    advanceTime(0.5)
    for _ = 1, 3 do
        flushTimers()
    end
    check(
        "sell click: periodic sync no longer walks Blizzard AH widgets and frame shielding stays above",
        ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:IsMouseWheelEnabled()
            and ui.frame:GetFrameLevel() == 1000
            and ui.blocker:GetFrameLevel() == ui.frame:GetFrameLevel() - 1
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ahWidgets.button:GetFrameLevel() < ui.blocker:GetFrameLevel(),
        tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(ahWidgets.button:IsMouseWheelEnabled())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    ui:Hide()
    flushTimers()
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
end)()

