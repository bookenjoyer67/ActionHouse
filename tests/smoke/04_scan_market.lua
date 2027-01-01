-- Scan lock and unlocked scan indicator.
ns.Compat.ahOpen = true
ns.UI:ShowReal({ favorites = false })
scanListener = nil
scanFrame = {
    doingFullScan = false,
    InitiateScan = function(self)
        self.doingFullScan = true
    end,
}
replicateFrame = {
    inProgress = false,
    CanInitiate = function()
        return true
    end,
    InitiateScan = function(self)
        self.inProgress = true
    end,
}
_G.Auctionator = {
    State = {
        IncrementalScanFrameRef = scanFrame,
        FullScanFrameRef = replicateFrame,
    },
    Config = {
        Options = { REPLICATE_SCAN = "replicate" },
        Get = function()
            return false
        end,
    },
    EventBus = {
        Register = function(_, listener)
            scanListener = listener
        end,
    },
}

ns.UI:OpenCommand()
check("scan test prompt opened", ns.UI:IsPromptOpen())
scanStartOk = ns.Scan:Start("incremental")
check("scan test started", scanStartOk == true)
ns.UI:SyncScanState()
check("scan lock closes open prompt", not ns.UI:IsPromptOpen())
check("scan lock shows overlay", ns.UI.scanOverlay:IsShown())
check("scan lock shows mouse shield", ns.UI.scanShield:IsShown())
check("scan lock blocks actions", ns.UI:IsScanLocked() == true)
check(
    "scan lock title badge",
    ns.UI.titleBar.badge:GetText():find("SCANNING", 1, true) ~= nil,
    ns.UI.titleBar.badge:GetText()
)

cursorBeforeScanKey = ns.UI.state.cursor
ns.Keymap:OnKey("j", "J")
check("scan lock blocks movement key", ns.UI.state.cursor == cursorBeforeScanKey)
ns.Keymap:OnKey("/", "/")
check("scan lock blocks search prompt", not ns.UI:IsPromptOpen())
ns.Commands:Run("more")
check(
    "scan lock blocks commands",
    tostring(ns.UI.messageText):find("Scan lock active", 1, true) ~= nil,
    ns.UI.messageText
)
queryBeforeScanAction = ns.Auction.queryText
ns.Auction:Search("copper ore")
check("scan lock blocks service search", ns.Auction.queryText == queryBeforeScanAction)

scanSessionBeforeDismiss = ns.Scan:GetSnapshot().session
ns.Keymap:OnKey("Esc", "ESCAPE")
check("scan Esc unlocks controls", ns.UI:IsScanLocked() == false)
check("scan Esc hides overlay", not ns.UI.scanOverlay:IsShown())
check("scan Esc hides mouse shield", not ns.UI.scanShield:IsShown())
check("scan Esc keeps scan running", ns.Scan:GetSnapshot().running == true)
check(
    "scan Esc keeps session",
    ns.Scan:GetSnapshot().session == scanSessionBeforeDismiss,
    ns.Scan:GetSnapshot().session
)
check(
    "scan unlocked message",
    tostring(ns.UI.messageText):find("continues in the background", 1, true) ~= nil,
    ns.UI.messageText
)

scanListener:ReceiveEvent("full_incremental_scan_progress", 0.5)
ns.UI:SyncScanState()
check("scan progress does not relock dismissed session", not ns.UI.scanOverlay:IsShown() and not ns.UI:IsScanLocked())
check(
    "scan unlocked indicator stays visible",
    ns.UI.titleBar.badge:GetText():find("SCANNING 50% (UNLOCKED)", 1, true) ~= nil,
    ns.UI.titleBar.badge:GetText()
)
cursorBeforeUnlockedKey = ns.UI.state.cursor
ns.Keymap:OnKey("j", "J")
check("scan unlocked movement works", ns.UI.state.cursor ~= cursorBeforeUnlockedKey)

scanFrame.doingFullScan = false
scanListener:ReceiveEvent("full_incremental_scan_complete")
ns.UI:SyncScanState()
check("scan completion clears lock", not ns.UI:IsScanLocked() and not ns.UI.scanOverlay:IsShown())
check(
    "scan completion removes badge",
    ns.UI.titleBar.badge:GetText() == "" and not ns.UI.titleBar.badge:IsShown(),
    ns.UI.titleBar.badge:GetText()
)

check("scan second start", ns.Scan:Start("incremental") == true)
ns.UI:SyncScanState()
check("scan new session locks again", ns.UI:IsScanLocked() and ns.UI.scanOverlay:IsShown())
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:SyncScanState()
check("scan external poll completion unlocks", not ns.UI:IsScanLocked())

scanFrame.doingFullScan = true
ns.UI:SyncScanState()
check("scan detects externally started scan", ns.UI:IsScanLocked() and ns.UI.scanOverlay:IsShown())
ns.Scan:OnAuctionHouseClosed()
ns.UI:SyncScanState()
scanFrame.doingFullScan = false
check("scan AH close cleans up lock", not ns.UI:IsScanLocked() and not ns.UI.scanOverlay:IsShown())

ns.UI:ShowDemo("buy")
scanFrame.doingFullScan = true
ns.UI:SyncScanState()
check("scan demo mode has no lock", not ns.UI.scanOverlay:IsShown() and not ns.UI:IsScanLocked())
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:ShowReal({ favorites = false })
ns.UI:SyncScanState()

-- Scan lock focus, Escape propagation, and gamepad Back routing.
do
    local ui = ns.UI
    local catcher = ui.catcher
    ns.Compat.ahOpen = true
    scanFrame.doingFullScan = false
    ns.Scan:Poll()
    ui:ShowReal({ favorites = false })
    flushTimers()
    check("scan focus test starts unlocked", not ui:IsScanLocked() and ui:IsShown())

    local otherFrame = CreateFrame("EditBox", nil, UIParent)
    local function startExternalScan()
        otherFrame:SetFocus()
        scanFrame.doingFullScan = true
        ui:SyncScanState()
        flushTimers()
    end
    local function stopExternalScan()
        scanFrame.doingFullScan = false
        ns.Scan:Poll()
        ui:SyncScanState()
        flushTimers()
    end

    startExternalScan()
    check(
        "scan lock external start focuses catcher",
        ui:IsScanLocked()
            and ui.scanOverlay:IsShown()
            and ui.scanShield:IsShown()
            and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    otherFrame:SetFocus()
    otherFrame:ClearFocus()
    check("scan focus loss precondition", GetCurrentKeyBoardFocus() == nil)
    ui:SyncScanState()
    flushTimers()
    check(
        "scan lock reasserts catcher focus after focus loss",
        ui:IsScanLocked() and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    otherFrame:SetFocus()
    InputSim.simulateClick(ui.scanShield, "LeftButton")
    flushTimers()
    check(
        "scan shield mouse down restores catcher focus",
        GetCurrentKeyBoardFocus() == catcher,
        tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    local calls = { close = 0, hide = 0, back = 0, goBack = 0 }
    local originalCloseAH = ui.CloseAH
    local originalHide = ui.Hide
    local originalBack = ui.Back
    local originalGoBack = ui.GoBack
    ui.CloseAH = function(self, ...)
        calls.close = calls.close + 1
        return originalCloseAH(self, ...)
    end
    ui.Hide = function(self, ...)
        calls.hide = calls.hide + 1
        return originalHide(self, ...)
    end
    ui.Back = function(self, ...)
        calls.back = calls.back + 1
        return originalBack(self, ...)
    end
    ui.GoBack = function(self, ...)
        calls.goBack = calls.goBack + 1
        return originalGoBack(self, ...)
    end

    local sessionBeforeEscape = ns.Scan:GetSnapshot().session
    InputSim.pressEscape()
    flushTimers()
    check(
        "scan Esc through catcher unlocks without closing AH",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and not ui.scanShield:IsShown()
            and ns.Scan:GetSnapshot().running == true
            and ns.Scan:GetSnapshot().session == sessionBeforeEscape
            and calls.close == 0
            and calls.hide == 0
            and calls.back == 0
            and calls.goBack == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.goBack)
    )
    check(
        "scan Esc through catcher keeps catcher focused and consumes input",
        GetCurrentKeyBoardFocus() == catcher and catcher.__propagateKeyboardInput == false,
        tostring(GetCurrentKeyBoardFocus() == catcher) .. "/" .. tostring(catcher.__propagateKeyboardInput)
    )

    stopExternalScan()
    startExternalScan()
    check(
        "scan gamepad Back test locked and focused",
        ui:IsScanLocked() and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )
    InputSim.simulateGamepadButton("PADBACK")
    flushTimers()
    check(
        "scan gamepad Back unlocks without going back or closing",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and calls.goBack == 0
            and calls.back == 0
            and calls.close == 0
            and calls.hide == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.goBack)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
    )

    stopExternalScan()
    startExternalScan()
    InputSim.simulateGamepadButton("PAD2")
    flushTimers()
    check(
        "scan gamepad B unlocks without going back or closing",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and calls.goBack == 0
            and calls.back == 0
            and calls.close == 0
            and calls.hide == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.goBack)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
    )

    stopExternalScan()
    ui.CloseAH = originalCloseAH
    ui.Hide = originalHide
    ui.Back = originalBack
    ui.GoBack = originalGoBack
    otherFrame:ClearFocus()
end

-- Browse response ownership, incremental append, and memory diagnostics.
ns.Auction:OnShow()
ns.UI:ShowReal({ favorites = false })
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("memory test initial browse rows", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
firstBrowseRow = ns.Auction:GetRows()[1]
ignoredBefore = ns.Auction.diagnostics.ignoredBrowseEvents or 0
table.insert(browseResults, {
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    minPrice = 999,
    totalQuantity = 99,
    containsOwnerItem = false,
})
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
check("unsolicited scan ADDED ignored", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
check(
    "unsolicited scan ADDED counted",
    (ns.Auction.diagnostics.ignoredBrowseEvents or 0) == ignoredBefore + 1,
    ns.Auction.diagnostics.ignoredBrowseEvents
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("unsolicited scan UPDATED ignored", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
check(
    "unsolicited scan UPDATED counted",
    (ns.Auction.diagnostics.ignoredBrowseEvents or 0) == ignoredBefore + 2,
    ns.Auction.diagnostics.ignoredBrowseEvents
)
oldHasFullBrowse = C_AuctionHouse.HasFullBrowseResults
C_AuctionHouse.HasFullBrowseResults = function()
    return false
end
ns.UI:RequestMore()
check("memory test requests more", ns.Auction.pending == "more", ns.Auction.pending)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
C_AuctionHouse.HasFullBrowseResults = oldHasFullBrowse
check("own load more appends rows", #ns.Auction:GetRows() == 3, #ns.Auction:GetRows())
check("own load more preserves existing row objects", ns.Auction:GetRows()[1] == firstBrowseRow)
table.remove(browseResults)

heapBeforeMark = ns.Memory:Snapshot()
ns.Memory:Mark()
memLines = ns.Memory:Format()
check("memory report has heap line", type(memLines[1]) == "string" and memLines[1]:find("Lua heap", 1, true) ~= nil)
check("memory report has browse line", type(memLines[3]) == "string" and memLines[3]:find("browse:", 1, true) ~= nil)
check("memory report has cache line", type(memLines[5]) == "string" and memLines[5]:find("caches:", 1, true) ~= nil)
check("memory snapshot has row counts", heapBeforeMark.auctionRows == 3 and heapBeforeMark.uiRows == 3)
ns.Commands:Run("mem")
ns.Memory:Mark()
;(function()
    local scheduled = 0
    local originalAfter = C_Timer.After
    C_Timer.After = function()
        scheduled = scheduled + 1
    end
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    C_Timer.After = originalAfter
    check("search GC timer is not reset by each search", scheduled == 1, scheduled)
end)()
;(function()
    local callbacks = {}
    local originalAfter = C_Timer.After
    C_Timer.After = function(_, callback)
        callbacks[#callbacks + 1] = callback
    end
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    callbacks[1]()
    local extra = 0
    C_Timer.After = function()
        extra = extra + 1
    end
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    C_Timer.After = originalAfter
    check("cancelled search GC cannot clear active pending timer", extra == 0, extra)
end)()

ns.Auction:PutCache("itemMeta", 999999, { name = "test" })
ns.Auction:ClearCache("itemMeta")
for index = 1, 2005 do
    ns.Auction:PutCache("itemMeta", index, true)
end
check(
    "session cache is bounded",
    ns.Auction.cacheSizes.itemMeta <= 500 and ns.Auction.cacheSizes.itemMeta > 0,
    ns.Auction.cacheSizes.itemMeta
)
ns.Auction:GetItemMeta(2770)
;(function()
    local originalInfo = C_Item.GetItemInfo
    local infoCalls = 0
    C_Item.GetItemInfo = function()
        infoCalls = infoCalls + 1
        return nil
    end
    ns.Auction:ClearCache("itemMeta")
    local firstMeta = ns.Auction:GetItemMeta(424243)
    local secondMeta = ns.Auction:GetItemMeta(424243)
    C_Item.GetItemInfo = originalInfo
    ns.Auction:ClearCache("itemMeta")
    check("negative item metadata is cached", firstMeta == nil and secondMeta == nil and infoCalls == 1, infoCalls)
end)()
ns.Auction:PutCache("keyInfo", "k", { itemName = "x" })
ns.Auction:PutCache("rowKeyCache", 2770, { itemID = 2770 })
ns.Auction:PutCache("favoriteCache", "f", true)
ns.Auction:OnClose()
check(
    "AH close clears session caches",
    ns.Auction.cacheSizes.itemMeta == 0
        and ns.Auction.cacheSizes.keyInfo == 0
        and ns.Auction.cacheSizes.rowKeyCache == 0
        and ns.Auction.cacheSizes.favoriteCache == 0
)
check("AH close clears browse request tokens", #ns.Auction.browseRequests == 0)

ns.UI:ShowReal({ favorites = false })
ns.Scan:OnAuctionHouseShow()
ns.Scan:Start("incremental")
ns.UI:SyncScanState()
snapshotsBeforeAnim = ns.Scan:GetDiagnostics().snapshotCalls
ns.UI:SyncScanState()
check(
    "unchanged running scan reuses snapshot",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:IsScanLocked()
ns.UI:IsScanLocked()
check(
    "scan lock check reuses running snapshot",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:UpdateScanOverlay(0.1)
ns.UI:UpdateScanOverlay(0.2)
ns.UI:UpdateScanOverlay(0.3)
check(
    "scan overlay animation does not allocate snapshots",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:DismissScanLock()
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:SyncScanState()
snapshotsWhileStopped = ns.Scan:GetDiagnostics().snapshotCalls
ns.UI:SyncScanState()
ns.UI:SyncScanState()
check(
    "idle UI sync does not allocate scan snapshots",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsWhileStopped,
    ns.Scan:GetDiagnostics().snapshotCalls
)

-- Addon-to-addon update notices.
check("update version compare older", ns.UpdateCheck.CompareVersions("0.8.13", "0.8.14") == -1)
check("update version compare equal", ns.UpdateCheck.CompareVersions("0.8.14", "0.8.14") == 0)
check("update version compare newer", ns.UpdateCheck.CompareVersions("0.9.0", "0.8.14") == 1)

oldChatInfo = _G.C_ChatInfo
oldIsInGuild = _G.IsInGuild
oldIsInGroup = _G.IsInGroup
oldIsInRaid = _G.IsInRaid
oldPrint = ns.Print
updateSends = {}
updatePrefix = nil
updateMessages = {}
_G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix)
        updatePrefix = prefix
        return true
    end,
    SendAddonMessage = function(prefix, message, channel)
        updateSends[#updateSends + 1] = { prefix = prefix, message = message, channel = channel }
        return true
    end,
}
_G.IsInGuild = function()
    return true
end
_G.IsInGroup = function()
    return false
end
_G.IsInRaid = function()
    return false
end
ns.Print = function(_, text)
    updateMessages[#updateMessages + 1] = tostring(text)
end
ns.db.updateNotices = true
ns.UpdateCheck.notified = {}
ns.UpdateCheck.lastSent = {}
ns.UpdateCheck.highestSeen = nil
check("update notices init", ns.UpdateCheck:Init() == true)
check("update prefix registered", updatePrefix == "AHVERSION", updatePrefix)
flushTimers()
check("update broadcast sent in guild", #updateSends == 1, #updateSends)
check(
    "update broadcast payload",
    updateSends[1] and updateSends[1].prefix == "AHVERSION" and updateSends[1].message == "AHV1|" .. ns.version,
    updateSends[1] and updateSends[1].message
)
check("update broadcast channel guild", updateSends[1] and updateSends[1].channel == "GUILD")
ns.UpdateCheck:Broadcast()
check("update broadcast rate limited", #updateSends == 1, #updateSends)

updatesBefore = #updateMessages
check(
    "update ignores same version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. ns.version, "GUILD", "Old") == false
)
check(
    "update ignores malformed version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|banana", "GUILD", "Bad") == false
)
check("update ignores wrong prefix", ns.UpdateCheck:ReceiveAddonMessage("OTHER", "AHV1|9.9.9", "GUILD", "Bad") == false)
major, minor, patch = ns.version:match("^(%d+)%.(%d+)%.(%d+)$")
newerVersion = string.format("%s.%s.%d", major, minor, tonumber(patch) + 1)
check(
    "update shows newer version notice",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. newerVersion, "GUILD", "Helper-Realm") == true
)
check(
    "update notice mentions CurseForge and sender",
    #updateMessages == updatesBefore + 1
        and updateMessages[#updateMessages]:find(newerVersion, 1, true) ~= nil
        and updateMessages[#updateMessages]:find("CurseForge", 1, true) ~= nil
        and updateMessages[#updateMessages]:find("Helper-Realm", 1, true) ~= nil,
    updateMessages[#updateMessages]
)
check(
    "update notice not repeated for same version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. newerVersion, "GUILD", "Helper") == false
)
check(
    "update status shows seen version",
    ns.UpdateCheck:Status():find(newerVersion, 1, true) ~= nil,
    ns.UpdateCheck:Status()
)

ns.Commands:Run("update off")
check("update off setting", ns.db.updateNotices == false and not ns.UpdateCheck:IsEnabled())
check(
    "update off ignores messages",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|1.0.0", "GUILD", "Helper") == false
)
ns.Commands:Run("update on")
check("update on setting", ns.db.updateNotices == true and ns.UpdateCheck:IsEnabled())
ns.Commands:Run("set update=off")
check("update set off", ns.db.updateNotices == false and not ns.UpdateCheck:IsEnabled())
ns.Commands:Run("update on")

_G.C_ChatInfo = oldChatInfo
_G.IsInGuild = oldIsInGuild
_G.IsInGroup = oldIsInGroup
_G.IsInRaid = oldIsInRaid
ns.Print = oldPrint

do
    local Tutorial = ns.Tutorial
    local panel = ns.UI.tutorialPanel
    local function clickButton(button)
        button.__scripts.OnClick(button)
    end
    local function press(token)
        ns.Keymap:OnKey(token, token)
        flushTimers()
    end
    check(
        "tutorial continue button is styled primary",
        panel.coachFrame.continueButton.primary == true
            and panel.coachFrame.backButton.primary ~= true
            and panel.coachFrame.skipButton.primary ~= true
    )

    ns.Compat.ahOpen = true
    ns.UI:ShowDemo("buy")
    flushTimers()
    Tutorial:Reset()
    panel:HideAll()
    ns.db.tutorial.promptSeen = false
    ns.UI:ShowReal({ favorites = false })
    flushTimers()
    ns.UI.state.mode = "NORMAL"
    check("tutorial first-run no coach before prompt", not panel:IsHubShown() and not panel.coachFrame:IsShown())
    local prompted = ns.UI:MaybeShowTutorialWelcome()
    check(
        "tutorial first run auto-starts coach",
        prompted == true and Tutorial:IsActive() and panel.coachFrame:IsShown(),
        tostring(prompted)
    )
    check("tutorial first run has no hub gate", not panel:IsHubShown())
    check("tutorial prompt marked seen immediately", ns.db.tutorial.promptSeen == true)
    check("tutorial first run starts first lesson", Tutorial:CurrentLesson().id == "core")
    check("tutorial prompt not shown again", ns.UI:MaybeShowTutorialWelcome() == false)
    check("tutorial runs in demo mode", ns.UI.state.demo == true and ns.UI.state.live == false)
    check(
        "tutorial coach first step",
        panel.coachView and panel.coachView.stepId == "move",
        panel.coachView and panel.coachView.stepId
    )
    check("tutorial reserves content space", ns.UI.tutorialInset == true)

    -- A shrunk list must recalculate visibility after layout so the cursor can reach and show the bottom row.
    Tutorial:SetPaused(true)
    local tutorialRowHeight = ns.UI.list.rowFrames[1] and ns.UI.list.rowFrames[1]:GetHeight() or ns.Fonts:Scale(18)
    local originalListHeight = ns.UI.list.frame.__height
    ns.UI.list.frame.__height = tutorialRowHeight * 8
    flushTimers()
    check("tutorial deferred refresh recalculates rows", ns.UI.state.rowsVisible == 8, ns.UI.state.rowsVisible)
    ns.UI.state:End()
    ns.UI:Refresh()
    local tutorialTotalRows = ns.UI.state:GetRowCount()
    check(
        "tutorial cursor can show bottom row",
        ns.UI.state.cursor == tutorialTotalRows and ns.UI.state.top == tutorialTotalRows - 8 + 1,
        tostring(ns.UI.state.top) .. "/" .. tostring(ns.UI.state.cursor)
    )
    ns.UI.list.frame.__height = originalListHeight
    ns.UI.state:SetCursor(1)
    ns.UI.state.top = 1
    ns.UI:Refresh()
    Tutorial:SetPaused(false)

    press("j")
    check("tutorial movement is not swallowed", ns.UI.state.cursor == 2, ns.UI.state.cursor)
    check("tutorial movement advances to mouse info", panel.coachView.stepId == "mouse", panel.coachView.stepId)
    check("tutorial mouse info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial mouse info continues to search", panel.coachView.stepId == "search", panel.coachView.stepId)
    press("k")
    check("tutorial wrong movement does not advance", panel.coachView.stepId == "search", panel.coachView.stepId)
    press("/")
    check("tutorial search prompt opens normally", ns.UI:IsPromptOpen())
    ns.UI.prompt.edit:SetText("copper")
    ns.UI.prompt:Submit()
    check("tutorial search filters demo rows", ns.UI.state.search == "copper" and ns.UI.state:GetRowCount() > 0)
    check("tutorial search advances to filter info", panel.coachView.stepId == "filters", panel.coachView.stepId)
    check("tutorial filter info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial filter info continues to buy", panel.coachView.stepId == "buy", panel.coachView.stepId)
    press("B")
    check("tutorial B opens demo confirmation", ns.UI.confirm:IsShown() and ns.UI.state.demo)
    press("y")
    check("tutorial buy advances to visual mode", panel.coachView.stepId == "visual_start", panel.coachView.stepId)
    press("v")
    check("tutorial visual selection starts", ns.UI.state.visualAnchor ~= nil)
    check("tutorial visual start advances", panel.coachView.stepId == "visual_buy", panel.coachView.stepId)
    press("j")
    press("b")
    check("tutorial visual buy opens confirmation", ns.UI.confirm:IsShown())
    press("y")
    check("tutorial visual buy advances to inspection info", panel.coachView.stepId == "inspect", panel.coachView.stepId)
    check("tutorial inspection info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial inspection info advances to sell", panel.coachView.stepId == "sell", panel.coachView.stepId)
    check("tutorial visual mode ends after demo buy", ns.UI.state.visualAnchor == nil)
    press("Tab")
    check("tutorial Tab reaches sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
    press("Enter")
    check("tutorial Enter opens sell confirmation", ns.UI.confirm:IsShown())
    press("y")
    check("tutorial sell advances", panel.coachView.stepId == "owned", panel.coachView.stepId)
    press("Tab")
    press("x")
    check("tutorial x opens owned confirmation", ns.UI.confirm:IsShown())
    press("n")
    check("tutorial declined cancel advances", panel.coachView.stepId == "bids", panel.coachView.stepId)
    press("Tab")
    check("tutorial bids tab advances", panel.coachView.stepId == "help", panel.coachView.stepId)
    press("?")
    check("tutorial help opens normally", ns.UI.help:IsShown() and ns.UI.state.mode == "HELP", ns.UI.state.mode)
    press("q")
    check("tutorial closing help advances", panel.coachView.stepId == "command", panel.coachView.stepId)
    press(":")
    ns.UI.prompt.edit:SetText("version")
    ns.UI.prompt:Submit()
    check("tutorial first lesson completes through command", ns.db.tutorial.completed.core == true)
    check("tutorial next lesson starts automatically", Tutorial:CurrentLesson().id == "themes")
    check("tutorial next lesson starts at first step", panel.coachView.stepId == "preview", panel.coachView.stepId)
    check("tutorial stays active between lessons", Tutorial:IsActive() and not panel:IsHubShown())
    check("tutorial skip button is larger", panel.coachFrame.skipButton:GetWidth() > ns.Fonts:Scale(54))
    check("tutorial has contents button", panel.coachFrame.contentsButton:IsShown())

    clickButton(panel.coachFrame.contentsButton)
    flushTimers()
    check("tutorial contents opens from coach", panel:IsHubShown() and panel.hubView.mode == "toc")
    check("tutorial contents keeps lesson active", Tutorial:IsActive())
    check("tutorial contents lists every lesson", #(panel.hubView.lessons or {}) == #Tutorial:Lessons())
    check(
        "tutorial contents has table label",
        panel.hubFrame.lessonsLabel:GetText():find("TABLE OF CONTENTS", 1, true) ~= nil
    )
    check(
        "tutorial contents no optional split",
        panel.hubView.lessons[1].id == "core" and panel.hubView.lessons[4].id == "power"
    )
    check(
        "tutorial contents starts at top",
        panel.tocScroll == 1 and panel.hubFrame.rows[1].label:GetText() == "Getting around"
    )
    panel.hubFrame.__scripts.OnMouseWheel(panel.hubFrame, -1)
    check("tutorial contents scrolls with mouse wheel", panel.tocScroll == 2)
    panel.hubFrame.__scripts.OnMouseWheel(panel.hubFrame, 1)
    check("tutorial contents wheel scrolls back", panel.tocScroll == 1)
    press("j")
    check("tutorial contents scrolls with j", panel.tocScroll == 2)
    check("tutorial contents scrolled first row", panel.hubFrame.rows[1].label:GetText() == "Themes and customization")
    press("G")
    check(
        "tutorial contents shows last lesson",
        panel.tocScroll == 2 and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics"
    )
    press("g")
    check("tutorial contents scrolls back to top", panel.tocScroll == 1)
    ns.Keymap:OnKey("k", "k")
    check("tutorial contents clamps at top", panel.tocScroll == 1)
    press("Esc")
    check("tutorial contents closes back to coach", not panel:IsHubShown() and panel.coachFrame:IsShown())
    check(
        "tutorial contents close keeps current step",
        Tutorial:CurrentLesson().id == "themes" and panel.coachView.stepId == "preview"
    )

    clickButton(panel.coachFrame.skipButton)
    check(
        "tutorial skip advances to next lesson",
        Tutorial:CurrentLesson().id == "history",
        Tutorial:CurrentLesson().id
    )
    check("tutorial skip lands on next page step", panel.coachView.stepId == "favorites", panel.coachView.stepId)
    local guard = 0
    while Tutorial:IsActive() and guard < 20 do
        clickButton(panel.coachFrame.skipButton)
        guard = guard + 1
    end
    check("tutorial autoplay reaches final lesson", Tutorial:AllCompleted() == true)
    check(
        "tutorial all lessons completed",
        ns.db.tutorial.completed.themes == true and ns.db.tutorial.completed.core == true
    )
    check(
        "tutorial history and power completed",
        ns.db.tutorial.completed.history == true and ns.db.tutorial.completed.power == true
    )
    check("tutorial completion is account only", ns.charDB.tutorial == nil)
    check(
        "tutorial completion opens final hub",
        panel:IsHubShown() and panel.hubView.mode == "complete" and panel.hubView.title == "Tutorial complete",
        panel.hubView and panel.hubView.title
    )
    check(
        "tutorial completion shows final lesson",
        panel.tocScroll == 2
            and panel.hubFrame.rows[1].label:GetText() == "Themes and customization"
            and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[3].label:GetText())
    )
    check("tutorial completion hides coach inset", ns.UI.tutorialInset == false)
    check("tutorial completion does not leave live actions", ns.UI.state.demo == true)
    check("tutorial completion close label", panel.hubView.closeLabel == "Return to live", panel.hubView.closeLabel)
    clickButton(panel.hubFrame.close)
    flushTimers()
    check("tutorial completion returns to live", not panel:IsHubShown() and not Tutorial:IsSessionOpen())
    check("tutorial restores live view", ns.UI:IsShown() and ns.UI.state.demo == false and ns.UI.state.mode == "NORMAL")

    -- Exiting returns to the exact demo view; progress resumes on the same step.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    ns.UI:SetSearch("Copper")
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    flushTimers()
    local demoStart = Tutorial:Start("core", { resume = false })
    check("tutorial demo start", demoStart == true and Tutorial:IsActive())
    press("j")
    clickButton(panel.coachFrame.continueButton)
    check("tutorial demo step advanced", panel.coachView.stepId == "search")
    check(
        "tutorial saved position",
        ns.db.tutorial.position.lesson == "core" and ns.db.tutorial.position.step == "search"
    )
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check("tutorial exit hides coach", not panel.coachFrame:IsShown() and not Tutorial:IsActive())
    check(
        "tutorial exit restores demo search",
        ns.UI.state.demo and ns.UI.state.search == "Copper" and ns.UI.state.cursor == 2,
        ns.UI.state.search .. "/" .. tostring(ns.UI.state.cursor)
    )
    check("tutorial exit keeps resume position", ns.db.tutorial.position.step == "search")
    check("tutorial exit restores content inset", ns.UI.tutorialInset == false)
    local resumeOK = Tutorial:Start("core", { resume = true })
    check(
        "tutorial resumes at saved step",
        resumeOK == true and panel.coachView.stepId == "search",
        panel.coachView and panel.coachView.stepId
    )

    -- Closing ActionHouse pauses the tour without reopening or restoring anything.
    ns.UI:Hide()
    check("tutorial UI hide pauses active lesson", not Tutorial:IsActive() and not panel.coachFrame:IsShown())
    check("tutorial UI hide saves current step", ns.db.tutorial.position.step == "search")
    check("tutorial UI hide closes UI", not ns.UI:IsShown())

    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    flushTimers()
    Tutorial:Start("core", { resume = false })
    ns.UI:OnCombat(true)
    check("tutorial combat pauses coach", panel.coachView and panel.coachView.paused == true)
    local combatCursor = ns.UI.state.cursor
    press("j")
    check("tutorial combat blocks movement", ns.UI.state.cursor == combatCursor)
    check("tutorial combat blocks progress", panel.coachView.stepId == "move")
    ns.UI:OnCombat(false)
    check("tutorial combat resume clears pause", panel.coachView.paused == false)
    press("j")
    clickButton(panel.coachFrame.continueButton)
    check("tutorial resumes after combat", panel.coachView.stepId == "search", panel.coachView.stepId)
    Tutorial:Exit()
    flushTimers()

    -- :tutorial can show a backdrop hub, and a tour started outside the AH keeps the demo open on completion.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:Hide()
    ns.Commands:Run("tutorial")
    flushTimers()
    check(
        "tutorial command opens hub",
        panel:IsHubShown() and panel.hubView.mode == "hub",
        panel.hubView and panel.hubView.mode
    )
    check("tutorial command shows demo backdrop", ns.UI:IsShown() and ns.UI.state.demo == true)
    check("tutorial hub captures mode", ns.UI.state.mode == "TUTORIAL", ns.UI.state.mode)
    press("Esc")
    check(
        "tutorial hub Esc closes hub without closing ActionHouse",
        not panel:IsHubShown() and ns.UI:IsShown() and ns.UI.state.mode == "NORMAL",
        tostring(panel:IsHubShown()) .. "/" .. tostring(ns.UI:IsShown())
    )
    ns.UI:Hide()
    flushTimers()

    ns.Commands:Run("tutorial start history")
    flushTimers()
    check("tutorial command starts lesson", Tutorial:IsActive() and Tutorial:CurrentLesson().id == "history")
    check(
        "tutorial history info step shows Continue",
        panel.coachView.info == true and panel.coachView.stepId == "favorites"
    )
    clickButton(panel.coachFrame.continueButton)
    check("tutorial Continue advances info step", panel.coachView.stepId == "history", panel.coachView.stepId)
    press(":")
    ns.UI.prompt.edit:SetText("history")
    ns.UI.prompt:Submit()
    check(
        "tutorial history panel opens",
        ns.UI.historyPanel:IsShown() and ns.UI.state.mode == "HISTORY",
        ns.UI.state.mode
    )
    press("Esc")
    check("tutorial history close completes lesson", ns.db.tutorial.completed.history == true)
    check("tutorial history auto-starts next lesson", Tutorial:CurrentLesson().id == "power")
    check(
        "tutorial history next step is status",
        panel.coachView and panel.coachView.stepId == "status",
        panel.coachView and panel.coachView.stepId
    )
    local powerGuard = 0
    while Tutorial:IsActive() and powerGuard < 10 do
        clickButton(panel.coachFrame.skipButton)
        powerGuard = powerGuard + 1
    end
    check(
        "tutorial outside-AH full completion hub",
        panel:IsHubShown() and panel.hubView.mode == "complete",
        panel.hubView and panel.hubView.mode
    )
    check(
        "tutorial outside-AH completion offers demo",
        panel.hubView.stayLabel == "Keep demo open",
        panel.hubView.stayLabel
    )
    clickButton(panel.hubFrame.stay)
    flushTimers()
    check("tutorial keep demo hides hub", not panel:IsHubShown() and not Tutorial:IsSessionOpen())
    check(
        "tutorial keep demo stays in demo",
        ns.UI:IsShown() and ns.UI.state.demo == true and ns.UI.state.mode == "NORMAL"
    )
    check(
        "tutorial keep demo message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Demo mode", 1, true) ~= nil,
        ns.UI.messageText
    )

    -- The theme lesson opens :theme's picker and keeps the theme the player applies.
    local originalTheme = ns.Theme:Name()
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    Tutorial:Start("themes", { resume = false })
    press(":")
    ns.UI.prompt.edit:SetText("theme")
    ns.UI.prompt:Submit()
    check("tutorial theme command opens picker", ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME")
    check("tutorial theme picker alone does not complete", not ns.db.tutorial.completed.themes)
    press("j")
    press("Enter")
    check("tutorial theme choice completes lesson", ns.db.tutorial.completed.themes == true)
    check("tutorial theme is applied and kept", ns.Theme:Name() ~= originalTheme, ns.Theme:Name())
    check("tutorial theme auto-starts history", Tutorial:CurrentLesson().id == "history" and panel.coachFrame:IsShown())
    Tutorial:Exit()
    flushTimers()
    ns.Theme:Set(originalTheme, true, true)

    ns.Commands:Run("tutorial reset")
    check(
        "tutorial reset command clears account progress",
        next(ns.db.tutorial.completed) == nil and ns.db.tutorial.promptSeen == false
    )
    check("tutorial reset command leaves UI usable", not panel:IsHubShown() and not panel.coachFrame:IsShown())

    -- The help screen's "Take the tour" button opens the hub and closing it returns to the same demo.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    ns.UI:ShowHelp()
    check("tutorial help still opens", ns.UI.help:IsShown())
    clickButton(ns.UI.help.tourButton)
    flushTimers()
    check("tutorial help button opens hub", panel:IsHubShown() and panel.hubView.mode == "hub")
    check("tutorial help button closes help", not ns.UI.help:IsShown())
    check("tutorial help button hub mode", ns.UI.state.mode == "TUTORIAL", ns.UI.state.mode)
    press("Esc")
    check(
        "tutorial help-button hub returns to demo",
        ns.UI:IsShown() and ns.UI.state.demo and ns.UI.state.mode == "NORMAL"
    )
    Tutorial:Reset()

    -- First login auto-starts the full tutorial even without opening the auction house.
    Tutorial:Reset()
    ns.UI:Hide()
    local loginStarted = ns.UI:AutoStartTutorialOnLogin()
    flushTimers()
    check("tutorial login auto-starts", loginStarted == true and Tutorial:IsActive() and panel.coachFrame:IsShown())
    check(
        "tutorial login starts full sequence",
        Tutorial:CurrentLesson().id == "core" and panel.coachView.stepId == "move"
    )
    check("tutorial login marks prompt seen", ns.db.tutorial.promptSeen == true)
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check("tutorial login tour closes when not opened from AH", not Tutorial:IsActive() and not ns.UI:IsShown())
    check("tutorial login auto-start only once", ns.UI:AutoStartTutorialOnLogin() == false)

    -- The auction-house open path auto-plays the full tutorial once per account.
    ns.db.tutorial.promptSeen = false
    ns.db.autoShow = true
    ns.UI:Hide()
    ns.Compat.ahOpen = true
    ns.UI:OnAuctionHouseShow()
    flushTimers()
    check(
        "tutorial AH open auto-starts tutorial",
        Tutorial:IsActive() and panel.coachFrame:IsShown() and not panel:IsHubShown()
    )
    check("tutorial AH open runs in demo", ns.UI.state.demo == true)
    check(
        "tutorial AH open starts first lesson",
        Tutorial:CurrentLesson().id == "core" and panel.coachView.stepId == "move"
    )
    check("tutorial AH open marks prompt seen", ns.db.tutorial.promptSeen == true)
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check(
        "tutorial AH tutorial exit returns to live",
        ns.UI:IsShown() and not ns.UI.state.demo and ns.UI.state.mode == "NORMAL"
    )
    ns.UI:Hide()
    ns.UI:OnAuctionHouseShow()
    flushTimers()
    check(
        "tutorial tutorial not auto-started again",
        not panel:IsHubShown() and not panel.coachFrame:IsShown() and not Tutorial:IsActive()
    )
    ns.db.autoShow = false
    Tutorial:Reset()
    if ns.UI:IsShown() then
        ns.UI:Hide()
    end
end

do
    local panel = ns.UI.tutorialPanel
    local Tutorial = ns.Tutorial
    local function near(a, b)
        return math.abs(a - b) < 0.01
    end
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height

    ns.UI:SetTextScale(100)
    local longText = ":set changes preferences such as auto, confirm, scrolloff, buyqty, gags, and theme. "
        .. ":upgrades opens Cheap Upgrades suggestions when that addon is installed. :scan controls Auctionator scans when available."
    panel:ShowCoach({
        lessonIndex = 4,
        lessonCount = 4,
        stepIndex = 2,
        stepCount = 2,
        title = "More commands",
        text = longText,
        action = "Press : and run status.",
        info = true,
        target = "status",
    })
    check(
        "tutorial coach grows for wrapped text",
        panel.coachFrame:GetHeight() > ns.Fonts:Scale(142),
        panel.coachFrame:GetHeight()
    )
    check(
        "tutorial inset follows coach height",
        near(panel:GetContentInset(), ns.Fonts:Scale(77) + panel.coachFrame:GetHeight() + ns.Fonts:Scale(6)),
        panel:GetContentInset()
    )

    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "tutorial complete hub grows for long body",
        panel.hubFrame:GetHeight() > ns.Fonts:Scale(338) and panel.hubFrame.body:GetHeight() > ns.Fonts:Scale(50),
        tostring(panel.hubFrame:GetHeight()) .. "/" .. tostring(panel.hubFrame.body:GetHeight())
    )
    local longView = Tutorial:HubView("hub")
    longView.primaryLabel = "Resume History and favorites: Inspect price history"
    panel:ShowHub(longView)
    check(
        "tutorial primary button widens for long labels",
        panel.hubFrame.primary:GetWidth() > ns.Fonts:Scale(240),
        panel.hubFrame.primary:GetWidth()
    )

    ns.UI:SetTextScale(130)
    UIParent.__width = 760
    UIParent.__height = 520
    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "tutorial hub clamps to small parent",
        panel.hubFrame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01,
        panel.hubFrame:GetHeight()
    )
    check(
        "tutorial hub reduces visible rows when clamped",
        (panel.tocVisibleRows or 3) >= 1 and (panel.tocVisibleRows or 3) <= 3 and panel.tocVisibleRows < 3,
        panel.tocVisibleRows
    )
    check(
        "clamped completion hub keeps final lesson visible",
        panel.tocScroll == 4 and panel.hubFrame.rows[1].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[1].label:GetText())
    )

    UIParent.__width = oldWidth
    UIParent.__height = 600
    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "compressed completion rows distribute available height",
        panel.tocVisibleRows == 3
            and panel.hubFrame.rows[1]:GetHeight() < ns.Fonts:Scale(32)
            and panel.hubFrame.rows[1]:GetHeight() > 0
            and near(panel.hubFrame.rows[1]:GetHeight(), panel.hubFrame.rows[3]:GetHeight()),
        tostring(panel.tocVisibleRows)
            .. "/"
            .. tostring(panel.hubFrame.rows[1]:GetHeight())
            .. "/"
            .. tostring(panel.hubFrame.rows[3]:GetHeight())
    )
    check(
        "compressed completion hub still shows final lesson",
        panel.tocScroll == 2 and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[3].label:GetText())
    )

    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
    panel:HideAll()
    Tutorial:Reset()
    ns.UI.state.mode = "NORMAL"
end

do
    local function rowFrameFor(predicate)
        for _, frame in ipairs(ns.UI.list.rowFrames) do
            if frame.dataIndex and frame:IsShown() then
                local data = ns.UI.state.rows[frame.dataIndex]
                if data and predicate(data) then
                    return frame, data
                end
            end
        end
    end

    ns.UI:ShowDemo("buy")
    flushTimers()
    check("buy price header is BID", ns.UI.listHeader.texts[5]:GetText() == "BID", ns.UI.listHeader.texts[5]:GetText())
    ;(function()
        local firstHeader = ns.UI.listHeader
        ns.UI:SetTab("sell")
        local sellHeader = ns.UI.listHeader
        ns.UI:SetTab("buy")
        check(
            "list headers are reused across tab switches",
            ns.UI.listHeader == firstHeader
                and sellHeader ~= firstHeader
                and ns.UI.listHeader.texts[5]:GetText() == "BID",
            tostring(ns.UI.listHeader == firstHeader) .. "/" .. tostring(sellHeader ~= firstHeader)
        )
    end)()
    local commodityFrame = rowFrameFor(function(data)
        return data.kind == "commodity" and data.name == "Copper Ore" and data.price == 1200
    end)
    check("buy commodity row visible", commodityFrame ~= nil)
    check(
        "buy commodity unit price is in buyout column",
        commodityFrame and commodityFrame.texts[5]:GetText() == "" and commodityFrame.texts[6]:GetText() == "12s",
        commodityFrame and (commodityFrame.texts[5]:GetText() .. "/" .. commodityFrame.texts[6]:GetText())
    )
    local itemFrame = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check("buy item row visible", itemFrame ~= nil)
    check(
        "buy item bid and buyout stay separate",
        itemFrame and itemFrame.texts[5]:GetText() == "12g" and itemFrame.texts[6]:GetText() == "350g",
        itemFrame and (itemFrame.texts[5]:GetText() .. "/" .. itemFrame.texts[6]:GetText())
    )

    ns.UI.state:SetRows({
        {
            view = "browse",
            kind = "item",
            name = "Mooncloth Bag",
            quality = 2,
            level = 60,
            qty = 13,
            price = 489900,
            time = "",
            status = "active",
        },
        {
            view = "owned",
            kind = "commodity",
            name = "Silk Cloth",
            quality = 1,
            qty = 20,
            price = 0,
            buyout = 22000,
            time = "7h",
            status = "active",
        },
    }, true)
    ns.UI:Refresh()
    local browseFrame = rowFrameFor(function(data)
        return data.name == "Mooncloth Bag"
    end)
    check(
        "browse item min price is in buyout column",
        browseFrame and browseFrame.texts[5]:GetText() == "" and browseFrame.texts[6]:GetText() == "48g 99s",
        browseFrame and (browseFrame.texts[5]:GetText() .. "/" .. browseFrame.texts[6]:GetText())
    )
    local ownedFallbackFrame = rowFrameFor(function(data)
        return data.name == "Silk Cloth"
    end)
    check(
        "owned commodity buyout fallback renders when unit price is zero",
        ownedFallbackFrame
            and ownedFallbackFrame.texts[5]:GetText() == ""
            and ownedFallbackFrame.texts[6]:GetText() == "2g 20s",
        ownedFallbackFrame and (ownedFallbackFrame.texts[5]:GetText() .. "/" .. ownedFallbackFrame.texts[6]:GetText())
    )

    ns.UI:ShowDemo("owned")
    flushTimers()
    local ownedCommodity = rowFrameFor(function(data)
        return data.kind == "commodity" and data.name == "Copper Ore"
    end)
    check(
        "owned commodity unit price is in buyout column",
        ownedCommodity and ownedCommodity.texts[4]:GetText() == "" and ownedCommodity.texts[5]:GetText() == "11s",
        ownedCommodity and (ownedCommodity.texts[4]:GetText() .. "/" .. ownedCommodity.texts[5]:GetText())
    )
    local ownedItem = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check(
        "owned item bid and buyout stay separate",
        ownedItem and ownedItem.texts[4]:GetText() == "9g 50s" and ownedItem.texts[5]:GetText() == "320g",
        ownedItem and (ownedItem.texts[4]:GetText() .. "/" .. ownedItem.texts[5]:GetText())
    )

    ns.UI:ShowDemo("bids")
    flushTimers()
    local bidItem = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check(
        "bids item bid and buyout stay separate",
        bidItem and bidItem.texts[4]:GetText() == "11g" and bidItem.texts[5]:GetText() == "350g",
        bidItem and (bidItem.texts[4]:GetText() .. "/" .. bidItem.texts[5]:GetText())
    )

    ns.Manage.optimisticCancelled = {}
    ns.Manage:BuildOwnedRows()
    local ownedRows = ns.Manage:GetOwnedRows()
    local ownedCommodityKind = false
    for _, row in ipairs(ownedRows) do
        if row.itemID == 2770 and row.kind ~= "commodity" then
            ownedCommodityKind = false
            break
        elseif row.itemID == 2770 and row.kind == "commodity" then
            ownedCommodityKind = true
        end
    end
    check("owned rows detect commodity kind", ownedCommodityKind)

    ns.Manage:BuildBidRows()
    local bidKinds = {}
    for _, row in ipairs(ns.Manage:GetBidRows()) do
        bidKinds[row.itemID] = row.kind
    end
    check("bid rows detect commodity kind", bidKinds[2770] == "commodity", bidKinds[2770])
    check("bid rows detect item kind", bidKinds[2771] == "item", bidKinds[2771])
    ns.UI:Hide()
end

do
    local function checkZeroResultFallback(tab, query)
        ns.UI.state.search = ""
        ns.UI.state.filter = ""
        ns.UI:ShowDemo(tab)
        flushTimers()
        check(
            "fallback setup " .. tab,
            ns.UI.state.tab == tab and ns.UI.state:GetRowCount() > 0,
            ns.UI.state.tab .. " / " .. ns.UI.state:GetRowCount()
        )
        local first = ns.UI.state.rows[1].name
        ns.UI:SetSearch(first)
        check("matching " .. tab .. " search stays on tab", ns.UI.state.tab == tab, ns.UI.state.tab)
        ns.UI:SetSearch("")
        check("empty " .. tab .. " search stays on tab", ns.UI.state.tab == tab, ns.UI.state.tab)
        ns.UI:SetSearch(query)
        check(
            "zero-result " .. tab .. " search switches to buy",
            ns.UI.state.tab == "buy"
                and ns.UI.state.search == query
                and ns.UI.messageText:find("No matches on", 1, true) ~= nil,
            ns.UI.state.tab .. " / " .. tostring(ns.UI.state.search) .. " / " .. tostring(ns.UI.messageText)
        )
    end

    checkZeroResultFallback("sell", "no-such-sell-item")
    checkZeroResultFallback("owned", "no-such-owned-item")
    checkZeroResultFallback("bids", "no-such-bid-item")

    _G.CheapUpgrades = {
        results = {
            {
                link = "|cffa335ee|Hitem:12345::::::::10:::::::|h[Upgrade Test]|h|r",
                name = "Upgrade Test",
                quality = 4,
                price = 1500,
                gain = 10,
                old = 100,
            },
        },
        Engine = {},
        Scoring = {},
        lastFullEval = 1,
    }
    ns.UI:ShowReal({ favorites = false })
    calls.browse = nil
    check(
        "cheap upgrades plugin is a separate addon",
        ns.Plugins:Get("actionhouse.cheap-upgrades") == nil
    )
    ns.Commands:Run("upgrades")
    check(
        "upgrades command reports disabled or missing plugin addon",
        ns.UI.messageText:find("disabled in the AddOns list", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    local pluginNamespace = {}
    local function loadCheapUpgradesFile(path)
        local chunk, err = loadfile(path)
        assert(chunk, path .. ": " .. tostring(err))
        chunk("ActionHouse_CheapUpgrades", pluginNamespace)
    end
    loadCheapUpgradesFile("ActionHouse_CheapUpgrades/UpgradeModel.lua")
    loadCheapUpgradesFile("ActionHouse_CheapUpgrades/UpgradePage.lua")
    loadCheapUpgradesFile("ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.lua")
    check(
        "standalone cheap upgrades plugin registers through ActionHouseAPI",
        ns.Plugins:Get("actionhouse.cheap-upgrades") ~= nil
    )
    ns.UI:OpenPlugins("actionhouse.cheap-upgrades")
    check(
        "cheap upgrades opens as a tools plugin",
        ns.UI.pluginsPanel:IsShown()
            and ns.UI.pluginsPanel.activeId == "actionhouse.cheap-upgrades"
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.state.tab == "buy",
        tostring(ns.UI.pluginsPanel.activeId)
            .. " / "
            .. tostring(ns.UI.state.mode)
            .. " / "
            .. tostring(ns.UI.state.tab)
    )
    local pluginData = ns.UI.pluginsPanel.pluginPages["actionhouse.cheap-upgrades"]
    check("cheap upgrades plugin page has rows", pluginData and pluginData.page and #pluginData.page.data == 1)
    check(
        "cheap upgrades page renders detail strip",
        pluginData.page.detail:GetText():find("ITEM: 12345", 1, true) ~= nil,
        pluginData.page.detail:GetText()
    )
    pluginData.page.filter = "no-such-upgrade"
    pluginData.page:ApplyFilter()
    check("cheap upgrades local filter hides non-matches", #pluginData.page.data == 0)
    pluginData.page.filter = ""
    pluginData.page:ApplyFilter()
    keyDown(catcher, "/")
    check(
        "cheap upgrades plugin opens ActionHouse filter prompt",
        ns.UI.prompt:IsShown() and pluginData.page.filter == "",
        tostring(ns.UI.prompt:IsShown())
    )
    ns.UI.prompt.edit:SetText("Upgrade Test")
    ns.UI.prompt:Submit()
    flushTimers()
    check("cheap upgrades prompt filter restores matches", #pluginData.page.data == 1)
    keyDown(catcher, "Enter")
    check(
        "plugin Enter searches Buy and closes tools",
        not ns.UI.pluginsPanel:IsShown()
            and ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Upgrade Test",
        ns.UI.state.tab .. " / " .. tostring(calls.browse and calls.browse.searchString)
    )
    _G.CheapUpgrades = nil
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:Hide()
end

do
    local panel = ns.UI.historyPanel
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    local now = ns.History:Now()
    local samples = {}
    for index = 1, 12 do
        samples[index] = {
            t = now - (12 - index) * 3600,
            min = 1000 + index * 10,
            market = 1100 + index * 10,
            qty = index * 5,
            count = 2,
            src = index % 2 == 0 and "scan" or "view",
        }
    end
    local summary = ns.History:SummarizeSamples(samples, { windowSeconds = 0, now = now })

    ns.UI:SetTextScale(100)
    UIParent.__width = 1000
    UIParent.__height = 700
    panel:SetData("Test - price history", samples, summary, now)
    panel:Show()
    check("history panel reopens for layout checks", panel:IsShown() and panel.visibleRows == 10, panel.visibleRows)

    local aligned = #panel.columnLayout == #panel.headerFields
    for index, column in ipairs(panel.columnLayout) do
        local headerPoint = panel.headerFields[index].__points and panel.headerFields[index].__points[1]
        local rowPoint = panel.rows[1][column.key].__points and panel.rows[1][column.key].__points[1]
        if
            not headerPoint
            or not rowPoint
            or headerPoint.relativeTo ~= panel.frame
            or rowPoint.relativeTo ~= panel.frame
            or headerPoint.relativePoint ~= "TOPLEFT"
            or rowPoint.relativePoint ~= "TOPLEFT"
            or math.abs((headerPoint.x or 0) - (rowPoint.x or 0)) > 0.01
            or math.abs(panel.headerFields[index]:GetWidth() - panel.rows[1][column.key]:GetWidth()) > 0.01
        then
            aligned = false
            break
        end
    end
    check("history headers align with row columns", aligned)

    local firstRowPoint = panel.rows[1].age.__points[1]
    check(
        "history row text anchors from panel top",
        firstRowPoint.relativeTo == panel.frame
            and firstRowPoint.relativePoint == "TOPLEFT"
            and firstRowPoint.point == "LEFT"
            and firstRowPoint.y < 0,
        tostring(firstRowPoint.relativePoint) .. " " .. tostring(firstRowPoint.y)
    )
    check(
        "history chart labels stay inside panel",
        panel.chartLabelLeft + panel.chartLabelWidth <= panel.frame:GetWidth() - ns.Fonts:Scale(12) + 0.01,
        tostring(panel.chartLabelLeft + panel.chartLabelWidth) .. "/" .. tostring(panel.frame:GetWidth())
    )

    ns.UI:SetTextScale(130)
    UIParent.__width = 760
    UIParent.__height = 520
    panel:Layout()
    panel:Render()
    check(
        "history panel clamps to small parent",
        panel.frame:GetWidth() <= 760 - ns.Fonts:Scale(20) + 0.01
            and panel.frame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01,
        tostring(panel.frame:GetWidth()) .. "x" .. tostring(panel.frame:GetHeight())
    )
    check(
        "history panel reduces visible rows when height-clamped",
        panel.visibleRows >= 1 and panel.visibleRows < 10,
        panel.visibleRows
    )
    check(
        "history visible rows fit above footer",
        ns.Fonts:Scale(228) + panel.visibleRows * ns.Fonts:Scale(18)
            <= panel.frame:GetHeight() - ns.Fonts:Scale(34) + 0.01,
        tostring(panel.visibleRows) .. "/" .. tostring(panel.frame:GetHeight())
    )
    check(
        "history hides rows beyond visible count",
        panel.rows[panel.visibleRows].age:IsShown() and not panel.rows[panel.visibleRows + 1].age:IsShown(),
        tostring(panel.visibleRows)
    )
    panel:Key("G")
    check("history scroll clamps to visible rows", panel.scroll == #samples - panel.visibleRows, tostring(panel.scroll))
    check(
        "history chart labels stay inside narrow panel",
        panel.chartLabelLeft + panel.chartLabelWidth <= panel.frame:GetWidth() - ns.Fonts:Scale(12) + 0.01,
        tostring(panel.chartLabelLeft + panel.chartLabelWidth) .. "/" .. tostring(panel.frame:GetWidth())
    )

    panel:Key("Esc")
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
end

-- Market actions, boards, kits, and the value lens --------------------------
do
    local oldBrowse = browseResults
    local oldCommodity = commodityResults
    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.Actions.last = nil
    ns.Actions:ClearRules()
    ns.Targets:ClearAll()
    ns.Kits:Delete("smokekit")
    ns.db.autoShow = true
    ns.db.valueLens = true
    ns.db.postRulesEnabled = true
    favoriteItemID = nil
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    check("market smoke live", ns.UI:IsShown() and not ns.UI.state.demo and ns.Auction:IsActive())

    browseResults = {
        {
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1200,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
    }
    commodityResults = {
        { auctionID = 501, quantity = 10, unitPrice = 1200, timeLeftSeconds = 3600, owners = { "Seller A" } },
        { auctionID = 502, quantity = 20, unitPrice = 1300, timeLeftSeconds = 7200, owners = { "Seller B" } },
    }

    -- Capped buy: a quote that moves above the ceiling is cancelled automatically.
    calls.startPurchase = nil
    calls.cancelPurchase = nil
    calls.confirmPurchase = nil
    ns.Commands:Run('buy 20 "Copper Ore" <= 13s')
    check("buy intent resolving", ns.Actions.job ~= nil)
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("buy intent resolved detail", ns.Auction.mode == "detail")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "buy intent requested quote",
        calls.startPurchase and calls.startPurchase.quantity == 20,
        calls.startPurchase and calls.startPurchase.quantity
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1400, 28000)
    check("over-cap quote cancelled", calls.cancelPurchase == true and not ns.UI.confirm:IsShown())
    check("over-cap quote not confirmed", calls.confirmPurchase == nil)
    check("over-cap quote clears active buy", ns.Actions.activeBuy == nil)
    check("over-cap quote not remembered", ns.Actions.last == nil)

    -- A quote within the ceiling uses the normal confirmation and is remembered.
    calls.startPurchase = nil
    calls.confirmPurchase = nil
    ns.Auction:ClearPending()
    ns.UI:SetTab("buy")
    ns.Commands:Run('buy 20 "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("buy intent quote within cap", calls.startPurchase and calls.startPurchase.quantity == 20)
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1200, 24000)
    check("within-cap quote opens confirm", ns.UI.confirm:IsShown())
    ns.Keymap:OnKey("y", "Y")
    check("buy confirm submits purchase", calls.confirmPurchase and calls.confirmPurchase.quantity == 20)
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "buy intent remembered",
        ns.Actions.last and ns.Actions.last.kind == "buy" and ns.Actions.last.maxPrice == 1500
    )
    flushTimers()
    ns.Auction:ClearPending()

    -- Targets: add through resolution, open the board, and refresh via a headless check.
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Commands:Run('want "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local targets = ns.Targets:List()
    check("want added target", #targets == 1 and targets[1].itemID == 2770 and targets[1].quantity == nil, #targets)
    ns.Commands:Run("wants")
    check("target board shown", ns.UI.board:IsShown() and ns.UI.state.mode == "BOARD")
    check("target board row built", ns.UI.board.items[1] ~= nil and ns.UI.board.items[1].type == "target")
    ns.Targets:Add(2771, "Test Item", 2000)
    ns.UI.board:Render()
    check(
        "target board relative gutter",
        ns.UI.board.rows[1].gutter:GetText() == "1"
            and ns.UI.board.rows[2].gutter:GetText() == "1"
            and not ns.UI.board.rows[3]:IsShown()
    )
    ns.Targets:Remove(ns.Targets:KeyFor(2771))
    ns.UI.board:Render()
    ns.UI.board:Key("r")
    check("target board checking", ns.UI.board.busy and ns.Actions.observe ~= nil)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("target board refresh finished", not ns.UI.board.busy and ns.Actions.observe == nil)
    local target = ns.Targets:List()[1]
    check(
        "target observation recorded",
        target.obs and target.obs.best == 1200 and target.obs.available == 30,
        target.obs and target.obs.available
    )
    check(
        "target board status ready",
        ns.UI.board.items[1] and ns.UI.board.items[1].status == "ready",
        ns.UI.board.items[1] and ns.UI.board.items[1].status
    )
    ns.UI.board:Key("e")
    check(
        "target board edit opens prompt above board",
        ns.UI:IsPromptOpen() and ns.UI.prompt.frame:GetFrameLevel() > ns.UI.board.frame:GetFrameLevel()
    )
    check("target edit prompt contains only price", ns.UI.prompt.edit:GetText() == "15s", ns.UI.prompt.edit:GetText())
    ns.UI.prompt.edit:SetText("12s")
    ns.UI.prompt:Submit()
    target = ns.Targets:List()[1]
    check(
        "target board edit saves cap",
        target and target.maxPrice == 1200 and target.quantity == nil,
        target and target.maxPrice
    )
    ns.UI.board:Key("Enter")
    check(
        "target Enter prompts for buy quantity",
        ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "30",
        ns.UI.prompt.edit:GetText()
    )
    ns.UI.prompt:Close()
    ns.UI.board:Key("Space")
    check(
        "target Space prompts for buy quantity",
        ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "30",
        ns.UI.prompt.edit:GetText()
    )
    ns.UI.prompt:Close()
    ns.UI.board:Key("d")
    check("target board delete asks to confirm", ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM")
    ns.Keymap:OnKey("y", "Y")
    check("target board delete removes target", #ns.Targets:List() == 0)
    check("target board returns after confirm", ns.UI.board:IsShown() and ns.UI.state.mode == "BOARD", ns.UI.state.mode)
    ns.UI.board:Key("Esc")
    check("target board closed", not ns.UI.board:IsShown() and ns.UI.state.mode == "NORMAL", ns.UI.state.mode)

    -- Kits: add a component, preflight, and walk a confirmed run.
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.Auction:ClearPending()
    ns.UI:SetTab("buy")
    ns.Commands:Run('kit add smokekit 5 "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local kit = ns.Kits:Get("smokekit")
    check("kit component added by command", kit and #kit.components == 1 and kit.components[1].itemID == 2770)
    ns.Kits:SetUseBags("smokekit", false)
    calls.startPurchase = nil
    calls.confirmPurchase = nil
    ns.Commands:Run("kit run smokekit")
    check("kit preflight started", ns.UI.board:IsShown() and ns.UI.board.busy and ns.Actions.observe ~= nil)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("kit run active after preflight", ns.Actions.kitRun ~= nil and ns.Actions.kitRun.index == 1)
    check(
        "kit first step querying lots",
        ns.Actions.job ~= nil and ns.Actions.job.kind == "kitbuy",
        ns.Actions.job and ns.Actions.job.kind
    )
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "kit first step requested quote",
        calls.startPurchase and calls.startPurchase.quantity == 5,
        calls.startPurchase and calls.startPurchase.quantity
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1200, 6000)
    check("kit quote waits for confirmation", ns.UI.confirm:IsShown())
    ns.Keymap:OnKey("y", "Y")
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "kit step spend recorded",
        ns.Actions.kitRun and ns.Actions.kitRun.spent == 6000,
        ns.Actions.kitRun and ns.Actions.kitRun.spent
    )
    flushTimers()
    check(
        "kit run completed",
        ns.Actions.kitRun == nil and ns.UI.board:IsShown() and ns.UI.board.kind == "kit",
        ns.UI.board.kind
    )
    for _, handler in ipairs((ns.UI.board.frame.__hooks and ns.UI.board.frame.__hooks.OnMouseDown) or {}) do
        handler(ns.UI.board.frame, "MiddleButton")
    end
    check(
        "middle click returns kit board to kits",
        ns.UI.board:IsShown() and ns.UI.board.kind == "kits" and ns.UI.state.mode == "BOARD",
        tostring(ns.UI.board.kind) .. "/" .. tostring(ns.UI.state.mode)
    )
    ns.UI.board:Key("Esc")
    ns.Auction:ClearPending()
    do
        ns.UI:OpenBoard("kit", { kit = "smokekit" })
        local planCalls = 0
        local originalPlan = ns.Kits.Plan
        ns.Kits.Plan = function(...)
            planCalls = planCalls + 1
            return originalPlan(...)
        end
        ns.UI.board:Move(1)
        ns.Kits.Plan = originalPlan
        check("kit board cursor move avoids replanning", planCalls == 0, planCalls)
        ns.UI.board:Key("Esc")
    end

    -- A quote that drifts above the remaining kit budget is cancelled and pauses the run.
    ns.Kits:SetBudget("smokekit", 6100)
    calls.startPurchase = nil
    calls.cancelPurchase = nil
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Commands:Run("kit run smokekit")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("budget test requested quote", calls.startPurchase and calls.startPurchase.quantity == 5)
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1300, 6500)
    check("kit budget breach cancels quote", calls.cancelPurchase == true and not ns.UI.confirm:IsShown())
    check(
        "kit budget breach pauses run",
        ns.Actions.kitRun ~= nil and ns.Actions.kitRun.paused == true and ns.Actions.kitRun.spent == 0
    )
    ns.Commands:Run("kit stop smokekit")
    check("paused kit can be stopped", ns.Actions.kitRun == nil)
    ns.Kits:SetBudget("smokekit", 0)
    ns.Auction:ClearPending()

    -- Value lens: like-for-like lowest price against history, sort, and toggle.
    local now = ns.History:Now()
    local itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local historyKey = ns.History:KeyFor(2770, itemKey)
    ns.History:ClearKey(historyKey)
    for index = 3, 0, -1 do
        ns.History:Record(2770, {
            min = 900,
            market = 1000,
            qty = 30,
            t = now - index * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    (function()
        local summaryRow = { itemID = 2770, itemKey = itemKey }
        local firstSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        local cachedSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        check("history row summary is cached", firstSummary ~= "" and cachedSummary == firstSummary, firstSummary)
        ns.History:Record(2770, {
            min = 900,
            market = 1000,
            qty = 30,
            t = now,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
        local updatedSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        check(
            "history row summary cache invalidates on record",
            updatedSummary ~= firstSummary and updatedSummary:find("(5)", 1, true) ~= nil,
            updatedSummary
        )
        local savedClock = ns.History.clock
        ns.History.clock = function()
            return now + 31 * 86400
        end
        local expiredSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        ns.History.clock = savedClock
        check("history row summary cache expires with rolling window", expiredSummary == "", expiredSummary)
    end)()
    ns.Value:ClearCache()
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    browseResults = {
        {
            itemKey = itemKey,
            minPrice = 720,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
        {
            itemKey = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 2000,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    local bronze
    for _, row in ipairs(ns.UI.state.rows) do
        if row.itemID == 2770 then
            bronze = row
            break
        end
    end
    check("value lens annotates browse row", bronze and bronze.valueText == "-20%", bronze and bronze.valueText)
    check("value lens leaves unknown row blank", ns.UI.state.rows[2] and ns.UI.state.rows[2].valueText == nil)
    local bronzeFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and ns.UI.state.rows[frame.dataIndex] == bronze then
            bronzeFrame = frame
            break
        end
    end
    check(
        "value lens shown in row name",
        bronzeFrame and bronzeFrame.texts[2]:GetText():find("-20%", 1, true) ~= nil,
        bronzeFrame and bronzeFrame.texts[2]:GetText()
    )
    ns.Commands:Run("sort value")
    check("value sort selected", ns.UI.state.sort.field == "value")
    check(
        "value sort puts discount first",
        ns.UI.state.rows[1] and ns.UI.state.rows[1].itemID == 2770,
        ns.UI.state.rows[1] and ns.UI.state.rows[1].itemID
    )
    ns.Commands:Run("set lens=off")
    check("value lens off removes annotation", ns.UI.state.rows[1] and ns.UI.state.rows[1].valueText == nil)
    ns.Commands:Run("set lens=on")

    -- Lists show Vim-style relative line numbers in the left gutter.
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI.state:SetCursor(3)
    ns.UI:Refresh()
    local numbered = {}
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            numbered[frame.dataIndex] = frame.texts[1]:GetText()
        end
    end
    check(
        "list relative line numbers",
        numbered[1] == "2" and numbered[2] == "1" and numbered[3] == "3" and numbered[4] == "1",
        tostring(numbered[1])
            .. "/"
            .. tostring(numbered[2])
            .. "/"
            .. tostring(numbered[3])
            .. "/"
            .. tostring(numbered[4])
    )

    browseResults = oldBrowse
    commodityResults = oldCommodity
    ns.Auction:ClearPending()
    ns.UI:Hide()
end

