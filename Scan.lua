local ADDON_NAME, ns = ...

local Scan = {}

ns.Scan = Scan

local state = {
    active = false,
    kind = nil,
    progress = 0,
    starting = false,
}

local listener = {}
local registeredBus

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

local function notify(text, isError)
    if type(ns.Notify) == "function" then
        pcall(ns.Notify, ns, text, isError)
    end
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
        state.active = true
        state.kind = kind
        state.progress = 0
        if not state.starting then
            notify("Auctionator " .. labelFor(kind) .. " started.")
        end
    elseif suffix == "progress" then
        local progress = tonumber((...))
        if progress then
            state.progress = math.max(0, math.min(1, progress))
        end
    elseif suffix == "complete" then
        state.active = false
        state.kind = kind
        state.progress = 1
        notify("Auctionator " .. labelFor(kind) .. " complete.")
        if ns.History and type(ns.History.RecordScan) == "function" then
            local ok, count = pcall(ns.History.RecordScan, ns.History)
            if ok and type(count) == "number" and count > 0 then
                notify(string.format("Price history: %d samples updated.", count))
            end
        end
    elseif suffix == "failed" then
        state.active = false
        state.kind = kind
        state.progress = 0
        notify("Auctionator " .. labelFor(kind) .. " failed.", true)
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

function Scan:IsScanning()
    local incremental = getIncrementalFrame()
    local incrementalBusy = frameFlag(incremental, "doingFullScan")
    if incrementalBusy then
        return true, "incremental"
    end
    local full = getFullScanFrame()
    local replicateBusy = frameFlag(full, "inProgress")
    if replicateBusy then
        return true, "replicate"
    end
    if incrementalBusy == nil and replicateBusy == nil and state.active then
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

function Scan:Start(mode)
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
    state.starting = true
    local ok, err = pcall(frame.InitiateScan, frame)
    state.starting = false
    if not ok then
        return false, "Auctionator scan failed to start: " .. tostring(err)
    end

    state.active = true
    state.kind = kind
    state.progress = 0
    return true, "Auctionator " .. labelFor(kind) .. " started."
end
