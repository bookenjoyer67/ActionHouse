local ADDON_NAME, ns = ...
local Throttle = {}

ns.Throttle = Throttle

local THROTTLE_STUCK_AFTER = 10

local function getAPI()
    return rawget(_G, "C_AuctionHouse")
end

local function now()
    local getTime = rawget(_G, "GetTime")
    if type(getTime) == "function" then
        local ok, value = pcall(getTime)
        if ok and type(value) == "number" then
            return value
        end
    end
    local timeFn = rawget(_G, "time")
    if type(timeFn) == "function" then
        local ok, value = pcall(timeFn)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end

function Throttle:Init()
    if self.frame then
        return
    end

    self.ready = nil
    self.queueDepth = 0
    self.inFlight = false
    self.state = "unknown"
    self.listeners = {}
    self.downSince = nil
    self.downFor = 0
    self.stuck = false
    self.stuckToken = 0
    self.lastEvent = nil
    self.lastQueuedAt = nil
    self.lastSentAt = nil
    self.lastResponseAt = nil
    self.lastDroppedAt = nil
    self.lastReadyAt = nil
    self.eventLog = {}

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event)
        self:OnEvent(event)
    end)
    for _, event in ipairs({
        "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
    }) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self:RefreshReady()
end

function Throttle:Register(key, callback)
    self:Init()
    self.listeners[key] = callback
end

function Throttle:Notify(kind)
    for _, callback in pairs(self.listeners or {}) do
        pcall(callback, kind, self:GetState())
    end
end

function Throttle:Log(event, detail)
    self.lastEvent = detail or event
    local entry = string.format("%.1f %s", now(), tostring(detail or event))
    self.eventLog[#self.eventLog + 1] = entry
    if #self.eventLog > 30 then
        table.remove(self.eventLog, 1)
    end
end

function Throttle:ResetStuckTracking()
    self.downSince = nil
    self.downFor = 0
    self.stuck = false
    self.stuckToken = (self.stuckToken or 0) + 1
end

function Throttle:NoteDown()
    local current = now()
    if not self.downSince then
        self.downSince = current
        self.stuckToken = (self.stuckToken or 0) + 1
        local token = self.stuckToken
        C_Timer.After(THROTTLE_STUCK_AFTER + 0.5, function()
            if self.stuckToken ~= token then
                return
            end
            if self.ready == false and self.queueDepth == 0 and not self.inFlight and not self.stuck then
                self.stuck = true
                self:Log("stuck")
                self:Notify("stuck")
            end
        end)
    end
    self.downFor = math.max(0, current - self.downSince)
end

function Throttle:RefreshReady()
    local api = getAPI()
    if not api or type(api.IsThrottledMessageSystemReady) ~= "function" then
        self.ready = nil
        return nil
    end
    local ok, ready = pcall(api.IsThrottledMessageSystemReady)
    if not ok or type(ready) ~= "boolean" then
        self.ready = nil
        return nil
    end
    self.ready = ready
    if ready then
        if self.queueDepth == 0 and not self.inFlight then
            self.state = "ready"
        end
        self:ResetStuckTracking()
    elseif self.queueDepth == 0 and not self.inFlight and (self.state == "ready" or self.state == "waiting") then
        self.state = "waiting"
        self:NoteDown()
    end
    return ready
end

function Throttle:IsQueued()
    return (self.queueDepth or 0) > 0 or self.state == "queued"
end

function Throttle:GetState()
    return {
        ready = self.ready,
        state = self.state,
        queueDepth = self.queueDepth or 0,
        inFlight = self.inFlight and true or false,
        stuck = self.stuck and true or false,
        downFor = self.downFor or 0,
        lastEvent = self.lastEvent,
        lastQueuedAt = self.lastQueuedAt,
        lastSentAt = self.lastSentAt,
        lastResponseAt = self.lastResponseAt,
        lastDroppedAt = self.lastDroppedAt,
        lastReadyAt = self.lastReadyAt,
    }
end

function Throttle:GetLabel()
    if self.stuck then
        return "thr: STUCK"
    end
    if (self.queueDepth or 0) > 0 or self.state == "queued" then
        return string.format("thr: QUEUED %d", math.max(1, self.queueDepth or 0))
    end
    if self.state == "sending" then
        return "thr: SENT"
    end
    if self.ready == false then
        return "thr: WAIT"
    end
    if self.ready == true then
        return "thr: OK"
    end
    return "thr: ?"
end

function Throttle:GetStatusLines()
    local state = self:GetState()
    local lines = {
        "ready=" .. tostring(state.ready),
        "state=" .. tostring(state.state),
        "queueDepth=" .. tostring(state.queueDepth),
        "inFlight=" .. tostring(state.inFlight),
        "stuck=" .. tostring(state.stuck),
        "downFor=" .. string.format("%.0fs", state.downFor),
        "lastEvent=" .. tostring(state.lastEvent or "none"),
    }
    if #self.eventLog > 0 then
        lines[#lines + 1] = "events=" .. table.concat(self.eventLog, " | ")
    end
    return lines
end

function Throttle:OnEvent(event)
    local current = now()
    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED" then
        self.queueDepth = (self.queueDepth or 0) + 1
        self.state = "queued"
        self.lastQueuedAt = current
        self.ready = false
        self:ResetStuckTracking()
        self:Log(event, "queued")
        self:Notify("queued")
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT" then
        if (self.queueDepth or 0) > 0 then
            self.queueDepth = self.queueDepth - 1
        end
        self.inFlight = true
        self.state = "sending"
        self.lastSentAt = current
        self.ready = false
        self:ResetStuckTracking()
        self:Log(event, "sent")
        self:Notify("sent")
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED" then
        self.inFlight = false
        self.state = (self.queueDepth or 0) > 0 and "queued" or "waiting"
        self.lastResponseAt = current
        self:ResetStuckTracking()
        self:Log(event, "response")
        self:Notify("response")
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        if (self.queueDepth or 0) > 0 then
            self.queueDepth = self.queueDepth - 1
        elseif self.inFlight then
            self.inFlight = false
        end
        self.state = (self.queueDepth or 0) > 0 and "queued" or "waiting"
        self.lastDroppedAt = current
        self:ResetStuckTracking()
        self:Log(event, "dropped")
        self:Notify("dropped")
        return
    end

    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        self.ready = true
        self.queueDepth = 0
        self.inFlight = false
        self.state = "ready"
        self.lastReadyAt = current
        self:ResetStuckTracking()
        self:Log(event, "ready")
        self:Notify("ready")
    end
end
