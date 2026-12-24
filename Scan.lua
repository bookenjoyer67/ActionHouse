local ADDON_NAME, ns = ...

local Scan = {}

ns.Scan = Scan

local state = {
    active = false,
    kind = nil,
    progress = 0,
    starting = false,
    hasProgress = false,
    session = 0,
    startedAt = 0,
    progressAt = 0,
    closed = false,
    snapshotCalls = 0,
    revision = 0,
}

local listener = {}
local registeredBus

local function now()
    local getTime = rawget(_G, "GetTime")
    if type(getTime) == "function" then
        local ok, value = pcall(getTime)
        if ok and tonumber(value) then
            return value
        end
    end
    local wall = rawget(_G, "time")
    if type(wall) == "function" then
        local ok, value = pcall(wall)
        if ok and tonumber(value) then
            return value
        end
    end
    return 0
end

local function getAuctionator()
    return rawget(_G, "Auctionator")
end

local function getIncrementalFrame()
    local auctionator = getAuctionator()
    local frameState = type(auctionator) == "table" and auctionator.State
    local ref = type(frameState) == "table" and frameState.IncrementalScanFrameRef
    if ref then
        return ref
    end
    return rawget(_G, "AuctionatorIncrementalScanFrame")
end

local function getFullScanFrame()
    local auctionator = getAuctionator()
    local frameState = type(auctionator) == "table" and auctionator.State
    local ref = type(frameState) == "table" and frameState.FullScanFrameRef
    if ref then
        return ref
    end
    return rawget(_G, "AuctionatorFullScanFrame")
end

local function frameFlag(frame, key)
    if type(frame) ~= "table" and type(frame) ~= "userdata" then
        return nil
    end
    local value = frame[key]
    if value == nil then
        return nil
    end
    return value and true or false
end

local function eventKind(eventName)
    if type(eventName) ~= "string" then
        return nil
    end
    if eventName:find("incremental", 1, true) then
        return "incremental"
    end
    if eventName:find("replicate", 1, true) then
        return "replicate"
    end
    return nil
end

local function labelFor(kind)
    return kind == "replicate" and "replicate scan" or "scan"
end

local function kindLabel(kind)
    return kind == "replicate" and "Replicate scan" or "Incremental scan"
end

local function notify(text, isError)
    if type(ns.Notify) == "function" then
        pcall(ns.Notify, ns, text, isError)
    end
end

local function beginSession(kind, subtle)
    if state.active then
        if not state.kind and kind then
            state.kind = kind
        end
        return false
    end
    local stamp = now()
    state.session = (state.session or 0) + 1
    state.revision = (state.revision or 0) + 1
    state.active = true
    state.kind = kind or "incremental"
    state.subtle = subtle and true or false
    state.progress = 0
    state.hasProgress = false
    state.startedAt = stamp
    state.progressAt = stamp
    return true
end

local function sessionNotify(text, isError)
    if state.subtle then
        return
    end
    notify(text, isError)
end

local function finishSession(kind, outcome)
    if not state.active then
        return false
    end
    state.active = false
    state.revision = (state.revision or 0) + 1
    state.kind = kind or state.kind
    if outcome == "complete" then
        state.progress = 1
    elseif outcome == "failed" then
        state.progress = 0
        state.hasProgress = false
    end
    if outcome == "complete" then
        sessionNotify("Auctionator " .. labelFor(state.kind) .. " complete.")
        if ns.History and type(ns.History.RecordScan) == "function" then
            local ok, count = pcall(ns.History.RecordScan, ns.History)
            if ok and type(count) == "number" and count > 0 then
                sessionNotify(string.format("Price history: %d samples updated.", count))
            end
        end
        if ns.Auctionator and type(ns.Auctionator.OnDatabaseUpdate) == "function" then
            pcall(ns.Auctionator.OnDatabaseUpdate, ns.Auctionator)
        end
    elseif outcome == "failed" then
        sessionNotify("Auctionator " .. labelFor(state.kind) .. " failed.", true)
    end
    state.subtle = false
    if ns.Manage and type(ns.Manage.ScheduleMarketCheck) == "function" then
        pcall(ns.Manage.ScheduleMarketCheck, ns.Manage, 1)
    end
    if ns.Sell and type(ns.Sell.ResumePriceAfterMarket) == "function" then
        pcall(ns.Sell.ResumePriceAfterMarket, ns.Sell)
    end
    return true
end

local function eventNames()
    local auctionator = getAuctionator()
    local incremental = type(auctionator) == "table" and auctionator.IncrementalScan
    local full = type(auctionator) == "table" and auctionator.FullScan
    local incrementalEvents = type(incremental) == "table" and incremental.Events
    local fullEvents = type(full) == "table" and full.Events
    local result = {}
    local seen = {}
    local function add(name)
        if type(name) == "string" and not seen[name] then
            seen[name] = true
            result[#result + 1] = name
        end
    end

    if type(incrementalEvents) == "table" then
        add(incrementalEvents.ScanStart)
        add(incrementalEvents.ScanProgress)
        add(incrementalEvents.ScanComplete)
        add(incrementalEvents.ScanFailed)
    end
    if type(fullEvents) == "table" then
        add(fullEvents.ScanStart)
        add(fullEvents.ScanProgress)
        add(fullEvents.ScanComplete)
        add(fullEvents.ScanFailed)
    end
    add("full_incremental_scan_start")
    add("full_incremental_scan_progress")
    add("full_incremental_scan_complete")
    add("full_incremental_scan_failed")
    add("replicate_scan_start")
    add("replicate_scan_progress")
    add("replicate_scan_complete")
    add("replicate_scan_failed")
    return result
end

function listener:ReceiveEvent(eventName, ...)
    local kind = eventKind(eventName) or state.kind
    local suffix = type(eventName) == "string" and eventName:match("_(%a+)$") or nil
    if suffix == "start" then
        local created = beginSession(kind)
        if created and not state.starting then
            sessionNotify("Auctionator " .. labelFor(kind) .. " started.")
        end
    elseif suffix == "progress" then
        local created = beginSession(kind)
        if created and not state.starting then
            sessionNotify("Auctionator " .. labelFor(kind) .. " started.")
        end
        local progress = tonumber((...))
        if progress then
            state.progress = math.max(0, math.min(1, progress))
            state.hasProgress = true
            state.progressAt = now()
            state.revision = (state.revision or 0) + 1
        end
    elseif suffix == "complete" then
        finishSession(kind, "complete")
    elseif suffix == "failed" then
        finishSession(kind, "failed")
    end
end

local function ensureListener()
    local auctionator = getAuctionator()
    local bus = type(auctionator) == "table" and auctionator.EventBus
    if not bus or type(bus.Register) ~= "function" then
        return false
    end
    if registeredBus == bus then
        return true
    end
    local ok = pcall(bus.Register, bus, listener, eventNames())
    if ok then
        registeredBus = bus
        return true
    end
    return false
end

local function configUsesReplicate()
    local auctionator = getAuctionator()
    local config = type(auctionator) == "table" and auctionator.Config
    local options = type(config) == "table" and config.Options
    local get = type(config) == "table" and config.Get
    if type(get) ~= "function" or type(options) ~= "table" then
        return false
    end
    local ok, value = pcall(get, options.REPLICATE_SCAN)
    return ok and value and true or false
end

function Scan:Available()
    if type(getAuctionator()) == "table" then
        return true
    end
    return getIncrementalFrame() ~= nil or getFullScanFrame() ~= nil
end

--- Reconcile Auctionator's frame flags with event state. This catches scans that
--- were started from Auctionator's own UI or before our event listener existed.
function Scan:Poll()
    ensureListener()
    local incrementalBusy = frameFlag(getIncrementalFrame(), "doingFullScan")
    local replicateBusy = frameFlag(getFullScanFrame(), "inProgress")
    local busy = incrementalBusy == true or replicateBusy == true
    if state.closed then
        if not busy then
            state.closed = false
        end
        return
    end
    if busy then
        local kind = incrementalBusy and "incremental" or "replicate"
        if incrementalBusy and replicateBusy then
            kind = state.kind or "replicate"
        end
        if not state.active then
            beginSession(kind)
            if not state.starting then
                notify("Auctionator " .. labelFor(kind) .. " started.")
            end
        elseif not state.kind then
            state.kind = kind
        end
    elseif state.active and (incrementalBusy ~= nil or replicateBusy ~= nil) then
        finishSession(state.kind, "complete")
    end
end

function Scan:ScheduleAutoStart()
    local db = ns.db
    if type(db) ~= "table" or not db.auctionatorAutoScan then
        return false
    end
    if state.autoPending then
        return true
    end
    if not self:Available() then
        return false
    end
    state.autoPending = true
    local function run()
        state.autoPending = false
        if type(ns.db) ~= "table" or not ns.db.auctionatorAutoScan then
            return
        end
        if not ns.Compat or not ns.Compat:IsAuctionHouseOpen() then
            return
        end
        local UI = ns.UI
        if UI and UI.state and UI.state.demo then
            return
        end
        if UI and type(UI.IsPromptOpen) == "function" and UI:IsPromptOpen() then
            return
        end
        if UI and UI.confirm and UI.confirm:IsShown() then
            return
        end
        if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
            return
        end
        if ns.Sell and (ns.Sell.form or ns.Sell.prefetch) then
            return
        end
        local scanning = self:IsScanning()
        if scanning then
            return
        end
        local ok, message = self:Start("auto")
        if ok then
            notify(message)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 1, run)
        if ok then
            return true
        end
    end
    run()
    return true
end

function Scan:ScheduleOwnedStart()
    local db = ns.db
    if type(db) ~= "table" or db.auctionatorOwnedScan == false then
        return false
    end
    if state.ownedAutoPending then
        return true
    end
    if state.ownedAutoAt and now() - state.ownedAutoAt < 120 then
        return false
    end
    if not self:Available() then
        return false
    end
    if ns.Auctionator and type(ns.Auctionator.ShouldUsePrices) == "function" and not ns.Auctionator:ShouldUsePrices() then
        return false
    end
    state.ownedAutoPending = true
    local function run()
        state.ownedAutoPending = false
        if type(ns.db) ~= "table" or ns.db.auctionatorOwnedScan == false then
            return
        end
        if not ns.Compat or not ns.Compat:IsAuctionHouseOpen() then
            return
        end
        local UI = ns.UI
        if not UI or not UI.state or UI.state.demo or UI.state.tab ~= "owned" then
            return
        end
        if type(UI.IsPromptOpen) == "function" and UI:IsPromptOpen() then
            return
        end
        if UI.confirm and UI.confirm:IsShown() then
            return
        end
        if ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy) then
            return
        end
        if ns.Manage and ns.Manage.pendingKind then
            return
        end
        if ns.Auction and type(ns.Auction.IsQueryPending) == "function" and ns.Auction:IsQueryPending() then
            return
        end
        if ns.Sell and type(ns.Sell.IsPriceQueryPending) == "function" and ns.Sell:IsPriceQueryPending() then
            return
        end
        if self:IsScanning() then
            return
        end
        local ok = self:Start("incremental", { subtle = true })
        if ok then
            state.ownedAutoAt = now()
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 1, run)
        if ok then
            return true
        end
    end
    run()
    return true
end

function Scan:OnAuctionHouseClosed()
    state.closed = true
    state.autoPending = false
    state.ownedAutoPending = false
    state.ownedAutoAt = nil
    if state.active then
        local kind = state.kind
        if finishSession(kind, "failed") then
            notify("Auctionator " .. labelFor(kind) .. " stopped: auction house closed.", true)
        end
    end
end

function Scan:OnAuctionHouseShow()
    state.closed = false
    self:Poll()
end

function Scan:IsRunning()
    return state.active and true or false
end

function Scan:GetRevision()
    return state.revision or 0
end

function Scan:GetSnapshot()
    state.snapshotCalls = (state.snapshotCalls or 0) + 1
    return {
        running = state.active,
        session = state.session or 0,
        kind = state.kind,
        kindLabel = kindLabel(state.kind),
        subtle = state.subtle and true or false,
        progress = state.progress or 0,
        hasProgress = state.hasProgress and true or false,
        startedAt = state.startedAt or 0,
        progressAt = state.progressAt or 0,
    }
end

function Scan:GetDiagnostics()
    return {
        snapshotCalls = state.snapshotCalls or 0,
    }
end

function Scan:IsScanning()
    self:Poll()
    if state.active then
        return true, state.kind
    end
    return false
end

function Scan:Status()
    local available = self:Available()
    local scanning, kind = self:IsScanning()
    if not available then
        return "Auctionator not installed or not loaded."
    end
    if scanning then
        return string.format(
            "Auctionator ready | %s running (%d%%)",
            labelFor(kind),
            math.floor((state.progress or 0) * 100 + 0.5)
        )
    end
    return "Auctionator ready | no scan running"
end

function Scan:Start(mode, opts)
    opts = type(opts) == "table" and opts or {}
    mode = tostring(mode or "auto"):lower()
    if mode == "" then
        mode = "auto"
    end
    if mode ~= "auto" and mode ~= "incremental" and mode ~= "replicate" then
        return false, "Usage: :scan [incremental|replicate|status]"
    end
    if not self:Available() then
        return false, "Auctionator is not installed or not loaded."
    end
    if not ns.Compat or not ns.Compat:IsAuctionHouseOpen() then
        return false, "Open the auction house first."
    end
    if ns.Manage and type(ns.Manage.IsMarketQueryPending) == "function" and ns.Manage:IsMarketQueryPending() then
        return false, "Market check in progress; try again."
    end

    local scanning, runningKind = self:IsScanning()
    if scanning then
        return false, "Auctionator " .. labelFor(runningKind) .. " is already running."
    end

    local kind = mode
    if kind == "auto" then
        kind = configUsesReplicate() and "replicate" or "incremental"
    end

    local frame
    if kind == "replicate" then
        frame = getFullScanFrame()
    else
        frame = getIncrementalFrame()
    end
    if not frame or type(frame.InitiateScan) ~= "function" then
        return false, "Auctionator " .. labelFor(kind) .. " is not available."
    end

    if kind == "replicate" and type(frame.CanInitiate) == "function" then
        local ok, canInitiate = pcall(frame.CanInitiate, frame)
        if ok and canInitiate == false then
            local message
            if type(frame.NextScanMessage) == "function" then
                local messageOk, text = pcall(frame.NextScanMessage, frame)
                if messageOk and type(text) == "string" and text ~= "" then
                    message = text
                end
            end
            return false, message or "Auctionator replicate scan is on cooldown."
        end
    end

    ensureListener()
    state.closed = false
    local previousSession = state.session
    local wasActive = state.active
    state.starting = true
    local ok, err = pcall(frame.InitiateScan, frame)
    state.starting = false
    if not ok then
        if not wasActive and state.active and state.session ~= previousSession then
            state.active = false
            state.progress = 0
            state.hasProgress = false
        end
        return false, "Auctionator scan failed to start: " .. tostring(err)
    end

    if not state.active then
        beginSession(kind, opts.subtle)
    else
        state.subtle = opts.subtle and true or false
    end
    state.progress = state.progress or 0
    return true, "Auctionator " .. labelFor(kind) .. " started."
end
