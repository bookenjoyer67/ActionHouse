local ADDON_NAME, ns = ...

local Scan = {}
ns.Scan = Scan

local provider
local providerId
local revision = 0

local function activeProvider()
    if not provider then
        return nil
    end
    if providerId and ns.Plugins and type(ns.Plugins.Get) == "function" and ns.Plugins:Get(providerId) then
        if not ns.Plugins:IsEnabled(providerId) then
            return nil
        end
    end
    return provider
end

local function call(name, ...)
    local active = activeProvider()
    if not active or type(active[name]) ~= "function" then
        return nil
    end
    local args = { ... }
    local ok, first, second = pcall(active[name], active, unpack(args))
    if not ok then
        return nil
    end
    if second ~= nil then
        return first, second
    end
    return first
end

function Scan:RegisterProvider(id, value)
    if type(id) ~= "string" or id == "" or type(value) ~= "table" then
        return false, "invalid scan provider"
    end
    if provider ~= nil and providerId ~= id then
        return false, "scan provider already registered by " .. tostring(providerId)
    end
    provider = value
    providerId = id
    revision = revision + 1
    return true
end

function Scan:UnregisterProvider(id)
    if id ~= nil and id ~= providerId then
        return false
    end
    provider = nil
    providerId = nil
    revision = revision + 1
    return true
end

function Scan:Provider()
    return activeProvider()
end

function Scan:ActiveProviderId()
    local active = activeProvider()
    return active and providerId or nil
end

function Scan:Available()
    local active = activeProvider()
    if not active then
        return false
    end
    if type(active.Available) == "function" then
        local ok, value = pcall(active.Available, active)
        return ok and value == true
    end
    return true
end

function Scan:Poll()
    return call("Poll")
end

function Scan:ScheduleAutoScan(reason, delay)
    return call("ScheduleAutoScan", reason, delay) == true
end

function Scan:ScheduleAutoStart()
    return call("ScheduleAutoStart") == true
end

function Scan:NotifyAuctionAction()
    return call("NotifyAuctionAction") == true
end

function Scan:CheckPeriodic()
    return call("CheckPeriodic") == true
end

function Scan:OnAuctionHouseClosed()
    call("OnAuctionHouseClosed")
end

function Scan:OnAuctionHouseShow()
    call("OnAuctionHouseShow")
end

function Scan:IsRunning()
    return call("IsRunning") == true
end

function Scan:GetRevision()
    local value = call("GetRevision")
    if type(value) == "number" then
        return value
    end
    return revision
end

function Scan:GetSnapshot()
    local value = call("GetSnapshot")
    if type(value) == "table" then
        return value
    end
    return {
        running = false,
        session = 0,
        kind = nil,
        kindLabel = "",
        progress = 0,
        hasProgress = false,
        startedAt = 0,
        progressAt = 0,
    }
end

function Scan:GetDiagnostics()
    local value = call("GetDiagnostics")
    if type(value) == "table" then
        return value
    end
    return { snapshotCalls = 0 }
end

function Scan:IsScanning()
    local running, kind = call("IsScanning")
    if running == true then
        return true, kind
    end
    return false
end

function Scan:Status()
    local value = call("Status")
    if type(value) == "string" and value ~= "" then
        return value
    end
    return "Auctionator plugin addon is not enabled."
end

function Scan:Start(mode, opts)
    local active = activeProvider()
    if not active then
        return false, "Auctionator plugin addon is not enabled."
    end
    local ok, success, message = pcall(active.Start, active, mode, opts)
    if not ok then
        return false, tostring(success)
    end
    return success == true, message
end
