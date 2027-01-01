-- Mouse buttons stay consistent across main-list rows and their children:
-- left selects immediately, right drills/opens context, and middle goes back
-- once even when GetMouseFocus is unavailable, without any click-path Blizzard
-- tree walk or suppression.
(function()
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
    local function findFirstRow()
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex then
                return frame
            end
        end
    end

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
    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui:Refresh()

    -- Buy tab: left click selects immediately without leaving drag state.
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local buyRow2 = findRow(2)
    local buyRow2Data = buyRow2 and ui.state.rows[buyRow2.dataIndex]
    InputSim.simulateClick(buyRow2, "LeftButton")
    check(
        "mouse consistency: left-click selects a live buy row immediately with no drag left",
        buyRow2 ~= nil
            and buyRow2Data ~= nil
            and ui.state.cursor == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == buyRow2Data
            and ui.list.mouseDrag == nil
            and ui.list.frame:GetScript("OnUpdate") == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )

    -- Buy tab: right click drills into the detail view for the clicked row.
    local buyRow1 = findRow(1)
    local buyRow1Data = buyRow1 and ui.state.rows[buyRow1.dataIndex]
    InputSim.simulateClick(buyRow1, "RightButton")
    check(
        "mouse consistency: right-click on a live buy row drills into item detail",
        buyRow1 ~= nil
            and buyRow1Data ~= nil
            and ns.Auction.mode == "detail"
            and ns.Auction.detail ~= nil
            and ns.Auction.detail.itemID == buyRow1Data.itemKey.itemID,
        tostring(ns.Auction.mode) .. "/" .. tostring(ns.Auction.detail and ns.Auction.detail.itemID)
    )

    -- Use commodity detail rows so the row nameBox overlay is rendered.
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    flushTimers()
    ui:Refresh()

    -- Middle click over a detail row and over its nameBox child each triggers
    -- Backspace/back exactly once (no hover gating, no hook double-fire).
    local originalOnKey = ns.Keymap.OnKey
    local originalGetMouseFocus = rawget(_G, "GetMouseFocus")
    rawset(_G, "GetMouseFocus", function()
        return nil
    end)
    local middleBackCount = 0
    ns.Keymap.OnKey = function(keymap, token, raw, isRepeat)
        if token == "Backspace" and raw == "MIDDLE" then
            middleBackCount = middleBackCount + 1
        end
        return originalOnKey(keymap, token, raw, isRepeat)
    end
    local detailRow, nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            detailRow = detailRow or frame
            if frame.nameBox and frame.nameBox:IsShown() then
                nameBoxRow = frame
            end
        end
    end
    check(
        "mouse consistency: detail row child nameBox is click-transparent",
        nameBoxRow ~= nil and not nameBoxRow.nameBox:IsMouseEnabled() and detailRow ~= nil,
        tostring(nameBoxRow ~= nil) .. "/" .. tostring(nameBoxRow and nameBoxRow.nameBox:IsMouseEnabled())
    )
    middleBackCount = 0
    InputSim.simulateClick(detailRow, "MiddleButton")
    check(
        "mouse consistency: middle-click over a row goes back exactly once with GetMouseFocus nil",
        middleBackCount == 1 and ns.Auction.mode == "browse",
        tostring(middleBackCount) .. "/" .. tostring(ns.Auction.mode)
    )

    -- Re-enter detail and middle-click on the row child nameBox.
    local rowAgain = findRow(1)
    InputSim.simulateClick(rowAgain, "RightButton")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    flushTimers()
    ui:Refresh()
    nameBoxRow = nil
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    middleBackCount = 0
    InputSim.simulateClick(nameBoxRow and nameBoxRow.nameBox, 3)
    check(
        "mouse consistency: middle-click over a row child nameBox goes back exactly once with GetMouseFocus nil",
        nameBoxRow ~= nil
            and nameBoxRow.nameBox ~= nil
            and middleBackCount == 1
            and ns.Auction.mode == "browse",
        tostring(nameBoxRow ~= nil)
            .. "/"
            .. tostring(middleBackCount)
            .. "/"
            .. tostring(ns.Auction.mode)
    )

    -- Both a BindKeyFocus hook and Prompt's direct OnMouseUp middle handler
    -- exist; closing must happen exactly once.
    local originalPromptClose = ui.prompt.Close
    local promptCloseCount = 0
    ui.prompt.Close = function(promptSelf, ...)
        promptCloseCount = promptCloseCount + 1
        return originalPromptClose(promptSelf, ...)
    end
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    middleBackCount = 0
    promptCloseCount = 0
    InputSim.simulateClick(ui.prompt.frame, "MiddleButton")
    check(
        "mouse consistency: middle-click prompt frame closes once despite hook and direct handler",
        not ui:IsPromptOpen()
            and promptCloseCount == 1
            and middleBackCount == 1
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptCloseCount)
            .. "/"
            .. tostring(middleBackCount)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt.Close = originalPromptClose
    ns.Keymap.OnKey = originalOnKey
    rawset(_G, "GetMouseFocus", originalGetMouseFocus)

    -- Sell tab: left click selects, right click opens the posting form.
    ui:SetTab("sell")
    flushTimers()
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local sellRow1 = findRow(1)
    local sellRow2 = findRow(2)
    local sellRow2Data = sellRow2 and ui.state.rows[sellRow2.dataIndex]
    InputSim.simulateClick(sellRow2, "LeftButton")
    check(
        "mouse consistency: left-click selects a live sell row immediately with no drag left",
        sellRow2 ~= nil
            and sellRow2Data ~= nil
            and ui.state.cursor == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == sellRow2Data
            and ui.list.mouseDrag == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )
    local sellRow1Data = sellRow1 and ui.state.rows[sellRow1.dataIndex]
    InputSim.simulateClick(sellRow1, "RightButton")
    local sellFormData = ns.Sell:GetForm()
    check(
        "mouse consistency: right-click on a live sell row opens its posting form",
        ui.sellForm:IsShown()
            and ui.state.mode == "SELLFORM"
            and ui.state.cursor == 1
            and sellRow1Data ~= nil
            and sellFormData ~= nil
            and sellFormData.row == sellRow1Data,
        tostring(ui.sellForm:IsShown())
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(sellFormData ~= nil)
    )
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui.state.mode = "NORMAL"
    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui:Refresh()

    check(
        "mouse consistency: click-time cached suppression helper is gone (no click-path suppression)",
        ui.SuppressBlizzardAuctionHouseNow == nil and ui.RequestBlizzardSuppression == nil,
        tostring(ui.SuppressBlizzardAuctionHouseNow) .. "/" .. tostring(ui.RequestBlizzardSuppression)
    )

    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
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

-- Esc never closes ActionHouse; only q/Q and the :q (or /q) command quit.
-- Every state backs out at most the topmost prompt/panel and keeps focus.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local catcher = ui.catcher
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    if ns.Tutorial then
        ns.Tutorial:Reset()
        ns.db.tutorial.promptSeen = true
    end
    ui:Hide()
    flushTimers()
    ui:ShowReal({ favorites = false })
    flushTimers()

    local counts = { closeAH = 0, hide = 0, requestClose = 0, directEscClose = 0 }
    local originalCloseAH = ui.CloseAH
    local originalHide = ui.Hide
    local originalRequestClose = ui.RequestClose
    local counting = true
    ui.CloseAH = function(self, ...)
        if counting then
            counts.closeAH = counts.closeAH + 1
        end
        return originalCloseAH(self, ...)
    end
    ui.Hide = function(self, ...)
        if counting then
            counts.hide = counts.hide + 1
        end
        return originalHide(self, ...)
    end
    ui.RequestClose = function(self, ...)
        if counting then
            counts.requestClose = counts.requestClose + 1
        end
        return originalRequestClose(self, ...)
    end
    local baseAhHide = ahFrame.__hideCount
    local baseAhClose = calls.closeAuctionHouseCount or 0

    local function openNoClose(label, extra)
        flushTimers()
        check(
            label,
            ui:IsShown()
                and ahFrame:IsShown()
                and ns.Compat:IsAuctionHouseOpen() == true
                and ahFrame.__hideCount == baseAhHide
                and (calls.closeAuctionHouseCount or 0) == baseAhClose
                and counts.closeAH == 0
                and counts.hide == 0
                and counts.requestClose == 0
                and keyboardFocus == catcher
                and catcher.__propagateKeyboardInput == false
                and (extra == nil or extra),
            tostring(ui:IsShown())
                .. "/"
                .. tostring(ahFrame:IsShown())
                .. "/"
                .. tostring(counts.closeAH)
                .. "/"
                .. tostring(counts.hide)
                .. "/"
                .. tostring(counts.requestClose)
                .. "/"
                .. tostring(keyboardFocus == catcher)
                .. "/"
                .. tostring(catcher.__propagateKeyboardInput)
        )
    end

    -- Normal browsing: Esc does nothing when there is nothing to back out of.
    ui:SetMessage("Esc normal no-op probe")
    local normalCursor = ui.state.cursor
    InputSim.pressEscape()
    check(
        "Esc normal browsing is a no-op and keeps ActionHouse open",
        ui:IsShown()
            and ui.messageText == "Esc normal no-op probe"
            and ui.state.cursor == normalCursor
            and catcher.__propagateKeyboardInput == false,
        tostring(ui.messageText) .. "/" .. tostring(ui.state.cursor)
    )
    openNoClose("Esc normal browsing never closes or hides ActionHouse")

    -- Pending keys/visual are backed out without closing the window.
    InputSim.pressKey("g")
    InputSim.pressEscape()
    check("Esc clears pending key sequence", ui.state.pending == "")
    openNoClose("Esc backing out pending keys keeps ActionHouse open")
    InputSim.pressKey("v")
    InputSim.pressEscape()
    check("Esc leaves visual mode", ui.state.mode == "NORMAL" and ui.state.visualAnchor == nil)
    openNoClose("Esc backing out visual mode keeps ActionHouse open")

    -- Quantity prompt via focused EditBox (real in-game path).
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    local promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    local qtyEditConsumed = promptEdit.__propagateKeyboardInputCalls[1] == false
        and promptEdit.__propagateKeyboardInput == false
    check(
        "Esc in qty prompt EditBox closes prompt, consumes key, focuses catcher, keeps AH open",
        not ui:IsPromptOpen()
            and qtyEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false
            and ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == baseAhHide
            and (calls.closeAuctionHouseCount or 0) == baseAhClose,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(qtyEditConsumed)
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc in qty prompt EditBox never closes AH")
    check(
        "qty prompt EditBox restores propagation after the Esc event, catcher stays consuming",
        promptEdit.__propagateKeyboardInput == true
            and catcher.__propagateKeyboardInput == false
            and keyboardFocus == catcher,
        tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(catcher.__propagateKeyboardInput)
    )

    -- Quantity prompt via catcher key path (Keymap IsPromptOpen branch).
    ui.prompt:Open("qty", "2", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    catcher:SetPropagateKeyboardInput(false)
    InputSim.pressEscape()
    check("Esc closes qty prompt with catcher focus", not ui:IsPromptOpen())
    openNoClose("Esc qty prompt through key catcher keeps AH open")

    -- Search and command prompts.
    ui:OpenSearch()
    flushTimers()
    promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    check(
        "Esc in search prompt consumes and closes only the prompt",
        not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInputCalls[1] == false
            and promptEdit.__propagateKeyboardInput == false
            and keyboardFocus == catcher
    )
    openNoClose("Esc search prompt keeps AH open")
    ui:OpenCommand()
    flushTimers()
    promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    check(
        "Esc in command prompt consumes and closes only the prompt",
        not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInputCalls[1] == false
            and promptEdit.__propagateKeyboardInput == false
            and keyboardFocus == catcher
    )
    openNoClose("Esc command prompt keeps AH open")

    -- Buy quantity prompt: double Backspace within the window closes only the
    -- prompt; a single or slow Backspace keeps it open for normal editing.
    local qtyEdit = ui.prompt.edit
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt single Backspace in EditBox keeps prompt open and focused",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit and ui:IsShown() and ahFrame:IsShown(),
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    advanceTime(0.2)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt double Backspace in EditBox closes prompt and restores catcher focus",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("double Backspace in qty prompt EditBox keeps AH open")

    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(1)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt slow second Backspace in EditBox keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    advanceTime(0.1)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt Backspace after timeout starts a fresh double-tap window",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("qty prompt slow Backspace reset keeps AH open")

    ui.prompt:Open("qty", "7", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    catcher:SetPropagateKeyboardInput(false)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt single Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    advanceTime(0.2)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt double Backspace through catcher closes prompt",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("double Backspace through catcher keeps AH open")

    ui.prompt:Open("qty", "7", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    InputSim.pressKey("BACKSPACE")
    advanceTime(1)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt slow second Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui.prompt:Open("qty", "9", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    catcher:SetFocus()
    advanceTime(0.1)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt double Backspace is shared across EditBox and catcher focus",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("mixed-focus double Backspace keeps AH open")

    -- Real client fallback: EditBox OnKeyDown is not delivered for Backspace,
    -- but each deletion still fires OnTextChanged(userInput=true).
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt single OnTextChanged deletion keeps prompt open and shows hint",
        ui:IsPromptOpen()
            and keyboardFocus == qtyEdit
            and ui.messageText == "Press Backspace again to cancel quantity.",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit) .. "/" .. tostring(ui.messageText)
    )
    advanceTime(0.2)
    qtyEdit:SetText("")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt double OnTextChanged deletion closes prompt and clears hint",
        not ui:IsPromptOpen()
            and keyboardFocus == catcher
            and ui.messageText == "",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher) .. "/" .. tostring(ui.messageText)
    )
    openNoClose("double OnTextChanged deletion keeps AH open")

    -- One physical keypress delivering both OnKeyDown and OnTextChanged must
    -- count once, not as an instant double press.
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt keydown plus text change for one press counts once",
        ui:IsPromptOpen()
            and keyboardFocus == qtyEdit
            and qtyEdit:GetText() == "1"
            and ui.messageText == "Press Backspace again to cancel quantity.",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit) .. "/" .. tostring(ui.messageText)
    )
    advanceTime(0.2)
    qtyEdit:SetText("")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt second press after keydown dedupe still closes prompt",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("keydown plus text change single press keeps AH open")

    -- Single Backspace still edits the quantity text normally.
    local qtySubmitted = nil
    ui.prompt:Open("qty", "12", "qty", function(text)
        qtySubmitted = text
    end)
    flushTimers()
    qtyEdit:SetFocus()
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt single deletion edits text and keeps prompt open",
        ui:IsPromptOpen() and qtyEdit:GetText() == "1" and qtySubmitted == nil,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(qtyEdit:GetText())
    )
    advanceTime(1)
    InputSim.fire(qtyEdit, "OnEnterPressed")
    flushTimers()
    check(
        "qty prompt submitting clears the double-Backspace hint",
        not ui:IsPromptOpen() and qtySubmitted == "1" and ui.messageText == "",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(qtySubmitted) .. "/" .. tostring(ui.messageText)
    )

    ui.prompt:Open("qty", "3", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    ui.prompt:Close(true)
    flushTimers()
    ui.prompt:Open("qty", "4", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt Backspace double-tap state resets when prompt reopens",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui:OpenSearch()
    flushTimers()
    local searchEdit = ui.prompt.edit
    searchEdit:SetText("copper")
    searchEdit:SetFocus()
    InputSim.fire(searchEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(0.1)
    InputSim.fire(searchEdit, "OnKeyDown", "BACKSPACE")
    check(
        "search prompt double Backspace in EditBox keeps prompt open and unaffected",
        ui:IsPromptOpen()
            and keyboardFocus == searchEdit
            and searchEdit:GetText() == "copper"
            and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(keyboardFocus == searchEdit)
            .. "/"
            .. tostring(ui.prompt.qtyBackspaceAt)
    )
    catcher:SetFocus()
    InputSim.pressKey("BACKSPACE")
    advanceTime(0.1)
    InputSim.pressKey("BACKSPACE")
    check(
        "search prompt double Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(ui.prompt.qtyBackspaceAt)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui:OpenCommand()
    flushTimers()
    local commandEdit = ui.prompt.edit
    commandEdit:SetFocus()
    InputSim.fire(commandEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(0.1)
    InputSim.fire(commandEdit, "OnKeyDown", "BACKSPACE")
    check(
        "command prompt double Backspace keeps prompt open and unaffected",
        ui:IsPromptOpen() and keyboardFocus == commandEdit and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(keyboardFocus == commandEdit)
            .. "/"
            .. tostring(ui.prompt.qtyBackspaceAt)
    )
    ui.prompt:Close(true)
    flushTimers()

    -- Filters panel and filter numeric editor.
    ui:SetTab("buy")
    ui:OpenFilters()
    flushTimers()
    check("Esc test: filters panel open", ui.filtersPanel:IsShown() and ui.state.mode == "FILTERS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Filters panel without closing AH",
        not ui.filtersPanel:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:OpenFilters()
    flushTimers()
    local filtersPanel = ui.filtersPanel
    filtersPanel.cursor = 1
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("Esc test: filter editor open", filtersPanel:IsEditingText())
    local filtersEdit = filtersPanel.editorBox
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEscapePressed")
    local filtersEditConsumed = filtersEdit.__propagateKeyboardInputCalls[1] == false
        and filtersEdit.__propagateKeyboardInput == false
    check(
        "Esc in filter editor cancels only the edit, consumes key, focuses catcher, keeps Filters open",
        not filtersPanel:IsEditingText()
            and filtersPanel:IsShown()
            and filtersEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false,
        tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersPanel:IsShown())
            .. "/"
            .. tostring(filtersEditConsumed)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc filter editor never closes AH")
    InputSim.pressEscape()
    openNoClose(
        "Esc after filter editor back-out closes only the Filters panel",
        not filtersPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Settings panel and settings numeric editor.
    ui:OpenSettings("actionhouse")
    flushTimers()
    local settingsPanel = ui.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    check("Esc test: settings panel open", settingsPanel:IsShown() and ui.state.mode == "SETTINGS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Settings panel without closing AH",
        not settingsPanel:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:OpenSettings("actionhouse")
    flushTimers()
    local scrolloffIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            scrolloffIndex = index
            break
        end
    end
    corePage.cursor = scrolloffIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("Esc test: settings editor open", corePage:IsEditingText())
    local settingsEdit = corePage.editorBox
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEscapePressed")
    local settingsEditConsumed = settingsEdit.__propagateKeyboardInputCalls[1] == false
        and settingsEdit.__propagateKeyboardInput == false
    check(
        "Esc in settings editor cancels only the edit, consumes key, focuses catcher, keeps Settings open",
        not corePage:IsEditingText()
            and settingsPanel:IsShown()
            and settingsEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false,
        tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(settingsPanel:IsShown())
            .. "/"
            .. tostring(settingsEditConsumed)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc settings editor never closes AH")
    InputSim.pressEscape()
    openNoClose(
        "Esc after settings editor back-out closes only the Settings panel",
        not settingsPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Plugins panel.
    ui:OpenPlugins()
    flushTimers()
    check("Esc test: plugins panel open", ui.pluginsPanel:IsShown() and ui.state.mode == "PLUGINS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Plugins panel without closing AH",
        not ui.pluginsPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Sell form.
    ui:SetTab("sell")
    ui.state:SetCursor(1)
    ui:Refresh()
    ui:PrimaryAction("post")
    flushTimers()
    check(
        "Esc test: sell form open",
        ui.sellForm:IsShown() and ui.state.mode == "SELLFORM",
        tostring(ui.sellForm:IsShown()) .. "/" .. tostring(ui.state.mode)
    )
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the Sell form and keeps AH open",
        not ui.sellForm:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:SetTab("buy")

    -- Help.
    ui:ShowHelp()
    flushTimers()
    check("Esc test: help open", ui.help:IsShown() and ui.state.mode == "HELP")
    InputSim.pressEscape()
    openNoClose("Esc closes only Help and keeps AH open", not ui.help:IsShown() and ui.state.mode == "NORMAL")

    -- Confirmation dialog.
    local confirmCancelled = 0
    ui:OpenConfirm("Esc confirm test", function() end, function()
        confirmCancelled = confirmCancelled + 1
    end)
    flushTimers()
    InputSim.pressEscape()
    openNoClose(
        "Esc cancels confirmation without closing AH",
        not ui.confirm:IsShown() and confirmCancelled == 1 and ui.state.mode == "NORMAL"
    )

    -- Theme picker.
    local savedTheme = ns.Theme:Name()
    local savedDbTheme = ns.db.theme
    ui:OpenThemePicker()
    flushTimers()
    check("Esc test: theme picker open", ui.themePicker:IsShown() and ui.state.mode == "THEME")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the theme picker and keeps AH open",
        not ui.themePicker:IsShown() and ui.state.mode == "NORMAL"
    )
    ns.Theme:Set(savedTheme, false, false)
    ns.db.theme = savedDbTheme

    -- History panel.
    ui:OpenHistory(2770)
    flushTimers()
    check(
        "Esc test: history panel open",
        ui.historyPanel:IsShown() and ui.state.mode == "HISTORY",
        tostring(ui.historyPanel:IsShown()) .. "/" .. tostring(ui.state.mode)
    )
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only History and keeps AH open",
        not ui.historyPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Board (targets/kits).
    ui:OpenBoard("targets", { refresh = false })
    flushTimers()
    check("Esc test: board open", ui.board:IsShown() and ui.state.mode == "BOARD")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the Board and keeps AH open",
        not ui.board:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Tutorial hub opened over live ActionHouse.
    if ns.Tutorial then
        ns.Tutorial:Reset()
        ns.db.tutorial.promptSeen = true
        ns.Tutorial:OpenHub()
        flushTimers()
        check(
            "Esc test: tutorial hub open",
            ui.tutorialPanel:IsHubShown() and ui.state.mode == "TUTORIAL"
        )
        InputSim.pressEscape()
        openNoClose(
            "Esc closes only the tutorial hub and keeps AH open",
            not ui.tutorialPanel:IsHubShown() and ui.state.mode == "NORMAL"
        )
    end

    -- Protected Blizzard popup flow.
    ns.ProtectedActions:ShowCancelPrompt(424242, {})
    flushTimers()
    check("Esc test: protected popup open", ns.ProtectedActions:HasCancelPrompt())
    InputSim.pressEscape()
    flushTimers()
    openNoClose(
        "Esc cancels protected popup without closing AH",
        not ns.ProtectedActions:HasCancelPrompt() and ui.state.mode == "NORMAL"
    )

    -- q, Q, :q and /q still close the auction house explicitly.
    counting = false
    ui.CloseAH = originalCloseAH
    ui.Hide = originalHide
    ui.RequestClose = originalRequestClose

    local function reopenLive()
        ns.Compat.ahOpen = true
        ahFrame.__shown = true
        ui:ShowReal({ favorites = false })
        flushTimers()
    end

    local closeBeforeQ = calls.closeAuctionHouseCount or 0
    InputSim.pressKey("q")
    flushTimers()
    check(
        "q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeQ)
    )

    reopenLive()
    local closeBeforeUpperQ = calls.closeAuctionHouseCount or 0
    InputSim.pressKey("Q")
    flushTimers()
    check(
        "Q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeUpperQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeUpperQ)
    )

    reopenLive()
    local closeBeforeCommandQ = calls.closeAuctionHouseCount or 0
    ui:OpenCommand()
    flushTimers()
    ui.prompt.edit:SetText("q")
    ui.prompt:Submit()
    flushTimers()
    check(
        ":q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeCommandQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeCommandQ)
    )

    reopenLive()
    local closeBeforeSlashQ = calls.closeAuctionHouseCount or 0
    ns.Commands:Run("/q")
    flushTimers()
    check(
        "/q command spelling closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeSlashQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeSlashQ)
    )

    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()
-- Rapid row clicks remain reliable: the scan lock never gates plain row
-- selection, stale drag state self-heals, row overlays stay click-through, and
-- every interactive ActionHouse widget stays above the blocker level.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldAuctionator = rawget(_G, "Auctionator")
    local scanProbeFrame = { doingFullScan = false }
    _G.Auctionator = {
        State = {
            IncrementalScanFrameRef = scanProbeFrame,
        },
    }

    local function findRow(dataIndex)
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex == dataIndex then
                return frame
            end
        end
    end
    local function modalCleanup()
        if ui.confirm and ui.confirm:IsShown() then
            ui.confirm:Resolve(false)
        end
        if ui.sellForm and ui.sellForm:IsShown() then
            ui.sellForm:Hide()
        end
        if ns.Sell and ns.Sell.form then
            ns.Sell:CloseForm()
        end
        if ui:IsPromptOpen() then
            ui.prompt:Close()
        end
    end
    local function mouseEnabledDescendant(frame)
        local children = frame.GetChildren and frame:GetChildren() or {}
        for _, child in ipairs(children) do
            if child.IsMouseEnabled and child:IsMouseEnabled() then
                return child
            end
            local nested = mouseEnabledDescendant(child)
            if nested then
                return nested
            end
        end
    end
    local function badInteractiveLevel(frame, blockerLevel)
        if frame ~= ui.blocker and frame.IsMouseEnabled and frame:IsMouseEnabled() and frame.GetFrameLevel then
            if frame:GetFrameLevel() <= blockerLevel then
                return frame
            end
        end
        local children = frame.GetChildren and frame:GetChildren() or {}
        for _, child in ipairs(children) do
            local bad = badInteractiveLevel(child, blockerLevel)
            if bad then
                return bad
            end
        end
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    if ui:IsShown() then
        ui:Hide()
    end
    flushTimers()
    modalCleanup()
    ui:ShowReal({ favorites = false })
    flushTimers()
    scanProbeFrame.doingFullScan = false
    ns.Scan:Poll()
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()
    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    local sourceRows = ns.Demo.GetRows("buy")
    local rows = {}
    for index = 1, 14 do
        local source = sourceRows[((index - 1) % #sourceRows) + 1]
        local copy = {}
        for key, value in pairs(source) do
            copy[key] = value
        end
        copy.id = index
        copy.name = (source.name or "Item") .. " " .. index
        rows[index] = copy
    end
    ui.state:SetRows(rows, true)
    ui.state:SetCursor(1)
    ui:Refresh()
    flushTimers()

    local overlayBad
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            if frame.nameBox and frame.nameBox:IsMouseEnabled() then
                overlayBad = frame.nameBox
            end
            local childBad = mouseEnabledDescendant(frame)
            if childBad then
                overlayBad = childBad
            end
        end
    end
    check(
        "rapid clicks: row children and commodity name overlay stay click-transparent",
        overlayBad == nil,
        tostring(overlayBad)
    )

    local nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    ui.state:SetCursor(5)
    ui:Refresh()
    local nameBoxClickRow = nameBoxRow and findRow(nameBoxRow.dataIndex)
    if nameBoxClickRow then
        InputSim.simulateClick(nameBoxClickRow.nameBox, "LeftButton")
    end
    check(
        "rapid clicks: left click over a commodity name overlay selects its row",
        nameBoxClickRow ~= nil
            and ui.state.cursor == nameBoxClickRow.dataIndex
            and ui.state.mode == "NORMAL"
            and ui.list.mouseDrag == nil,
        tostring(nameBoxClickRow and nameBoxClickRow.dataIndex)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.list.mouseDrag)
    )

    local rapidTargets = { 2, 4, 6, 3, 5, 7, 9, 1, 8, 10 }
    local rapidOk = true
    local rapidDetail = ""
    for _, target in ipairs(rapidTargets) do
        local row = findRow(target)
        if not row then
            rapidOk = false
            rapidDetail = "missing:" .. tostring(target)
            break
        end
        InputSim.simulateClick(row, "LeftButton")
        if
            ui.state.cursor ~= target
            or ui.state.mode ~= "NORMAL"
            or ui.list.mouseDrag ~= nil
            or ui.list.frame:GetScript("OnUpdate") ~= nil
        then
            rapidOk = false
            rapidDetail = tostring(target)
                .. "/"
                .. tostring(ui.state.cursor)
                .. "/"
                .. tostring(ui.state.mode)
                .. "/"
                .. tostring(ui.list.mouseDrag)
            break
        end
    end
    check(
        "rapid clicks: ten consecutive left clicks select each clicked row immediately",
        rapidOk,
        rapidDetail
    )

    local originalContext = ui.MouseContextAction
    local contextCount = 0
    ui.MouseContextAction = function()
        contextCount = contextCount + 1
    end
    local originalOnKey = ns.Keymap.OnKey
    local middleCount = 0
    ns.Keymap.OnKey = function(keymap, token, raw, isRepeat)
        if token == "Backspace" and raw == "MIDDLE" then
            middleCount = middleCount + 1
            return true
        end
        return originalOnKey(keymap, token, raw, isRepeat)
    end
    local interleaveTargets = { 3, 6, 9, 2, 7 }
    local interleaveOk = true
    local interleaveDetail = ""
    for index, target in ipairs(interleaveTargets) do
        local row = findRow(target)
        InputSim.simulateClick(row, "RightButton")
        local midTarget = (target % 14) + 1
        local midRow = findRow(midTarget)
        InputSim.simulateClick(midRow, "MiddleButton")
        if
            not row
            or not midRow
            or ui.state.cursor ~= target
            or ui.state.mode ~= "NORMAL"
            or contextCount ~= index
            or middleCount ~= index
            or ui.list.mouseDrag ~= nil
        then
            interleaveOk = false
            interleaveDetail = tostring(target)
                .. "/"
                .. tostring(ui.state.cursor)
                .. "/"
                .. tostring(contextCount)
                .. "/"
                .. tostring(middleCount)
                .. "/"
                .. tostring(ui.list.mouseDrag)
            break
        end
    end
    ui.MouseContextAction = originalContext
    ns.Keymap.OnKey = originalOnKey
    check(
        "rapid clicks: interspersed right and middle clicks all register once",
        interleaveOk,
        interleaveDetail
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local dragRow1 = findRow(1)
    local dragRow2 = findRow(2)
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    local preLostUp = ui.list.mouseDrag ~= nil
    mouseLeftDown = false
    InputSim.simulatePointer(dragRow2)
    check(
        "rapid clicks: drag state self-heals after a lost mouse-up on row enter",
        preLostUp
            and ui.list.mouseDrag == nil
            and ui.state.mode == "NORMAL"
            and ui.state.visualAnchor == nil
            and ui.state.cursor == 1,
        tostring(preLostUp)
            .. "/"
            .. tostring(ui.list.mouseDrag)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    InputSim.simulateClick(dragRow2, "LeftButton")
    check(
        "rapid clicks: next left click selects normally after lost mouse-up",
        ui.state.cursor == 2 and ui.state.mode == "NORMAL" and ui.list.mouseDrag == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    mouseLeftDown = false
    ui:Refresh()
    check(
        "rapid clicks: refresh clears a stale drag when the left button is released",
        ui.list.mouseDrag == nil and ui.list.frame:GetScript("OnUpdate") == nil,
        tostring(ui.list.mouseDrag)
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    dragRow1 = findRow(1)
    ui:Refresh()
    dragRow1 = findRow(1)
    InputSim.simulatePointer(dragRow1)
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    mouseLeftDown = false
    local staleBeforePress = ui.list.mouseDrag ~= nil
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    local freshDrag = ui.list.mouseDrag
    InputSim.simulateMouseUp(dragRow1, "LeftButton")
    check(
        "rapid clicks: new mousedown replaces a stale drag and plain click ends clean",
        staleBeforePress
            and freshDrag ~= nil
            and ui.list.mouseDrag == nil
            and ui.state.mode == "NORMAL"
            and ui.state.cursor == 1,
        tostring(staleBeforePress)
            .. "/"
            .. tostring(freshDrag ~= nil)
            .. "/"
            .. tostring(ui.list.mouseDrag)
            .. "/"
            .. tostring(ui.state.mode)
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    scanProbeFrame.doingFullScan = true
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()
    local lockedForClick = ui:IsScanLocked()
    local scanRow = findRow(4)
    InputSim.simulateClick(scanRow, "LeftButton")
    check(
        "rapid clicks: row selection still works while scan lock state is active",
        lockedForClick
            and scanRow ~= nil
            and ui.state.cursor == 4
            and ui.state.mode == "NORMAL"
            and ui.list.mouseDrag == nil,
        tostring(lockedForClick)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.list.mouseDrag)
    )
    scanProbeFrame.doingFullScan = false
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()

    local blockerLevel = ui.blocker:GetFrameLevel()
    local badWidget = badInteractiveLevel(ui.frame, blockerLevel)
    local shieldBad = ui.scanShield
        and ui.scanShield:IsMouseEnabled()
        and ui.scanShield:GetFrameLevel() <= blockerLevel
        and ui.scanShield
    local levelRow = findRow(1)
    check(
        "rapid clicks: every interactive ActionHouse widget sits above the blocker",
        badWidget == nil
            and not shieldBad
            and blockerLevel == 999
            and ui.frame:GetFrameLevel() == 1000
            and levelRow ~= nil
            and levelRow:GetFrameLevel() > blockerLevel
            and levelRow.nameBox:GetFrameLevel() > blockerLevel,
        tostring(badWidget)
            .. "/"
            .. tostring(shieldBad)
            .. "/"
            .. tostring(blockerLevel)
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(levelRow and levelRow:GetFrameLevel())
            .. "/"
            .. tostring(levelRow and levelRow.nameBox and levelRow.nameBox:GetFrameLevel())
    )

    mouseLeftDown = false
    modalCleanup()
    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    rawset(_G, "Auctionator", oldAuctionator)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()

InputSim.runContractTests()
InputSim.runGamepadContractTests()
