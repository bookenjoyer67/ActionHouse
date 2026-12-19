local ADDON_NAME, ns = ...

local UpdateCheck = {}

ns.UpdateCheck = UpdateCheck

local PREFIX = "AHVERSION"
local PROTOCOL = "AHV1"
local BROADCAST_INTERVAL = 120
local BROADCAST_DEBOUNCE = 5
local INITIAL_BROADCAST_DELAY = 3
local EVENTS = {
    "CHAT_MSG_ADDON",
    "GROUP_ROSTER_UPDATE",
    "GUILD_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD",
}

local function now()
    local getTime = rawget(_G, "GetTime")
    if type(getTime) == "function" then
        local ok, value = pcall(getTime)
        if ok and tonumber(value) then
            return value
        end
    end
    return 0
end

local function globalFlag(name)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then
        return false
    end
    local ok, value = pcall(fn)
    return ok and value and true or false
end

local function sendAddonMessage(message, channel)
    local chat = rawget(_G, "C_ChatInfo")
    local send = chat and chat.SendAddonMessage or rawget(_G, "SendAddonMessage")
    if type(send) ~= "function" then
        return false
    end
    local ok, result = pcall(send, PREFIX, message, channel)
    return ok and result ~= false
end

local function registerPrefix()
    local chat = rawget(_G, "C_ChatInfo")
    local register = chat and chat.RegisterAddonMessagePrefix or rawget(_G, "RegisterAddonMessagePrefix")
    if type(register) == "function" then
        pcall(register, PREFIX)
    end
end

local function broadcastChannels()
    local channels = {}
    if globalFlag("IsInGuild") then
        channels[#channels + 1] = "GUILD"
    end
    if globalFlag("IsInRaid") then
        channels[#channels + 1] = "RAID"
    elseif globalFlag("IsInGroup") then
        channels[#channels + 1] = "PARTY"
    end
    return channels
end

local function parseVersion(value)
    local major, minor, patch = tostring(value or ""):match("^(%d+)%.(%d+)%.(%d+)$")
    if not major then
        return nil
    end
    return tonumber(major), tonumber(minor), tonumber(patch)
end

function UpdateCheck.CompareVersions(left, right)
    local lmaj, lmin, lpatch = parseVersion(left)
    local rmaj, rmin, rpatch = parseVersion(right)
    if not lmaj or not rmaj then
        return 0
    end
    if lmaj ~= rmaj then
        return lmaj < rmaj and -1 or 1
    end
    if lmin ~= rmin then
        return lmin < rmin and -1 or 1
    end
    if lpatch ~= rpatch then
        return lpatch < rpatch and -1 or 1
    end
    return 0
end

local function safeSender(sender)
    local text = tostring(sender or ""):match("^[%w_%-]+") or ""
    if text == "" then
        return "another player"
    end
    return text
end

function UpdateCheck:IsEnabled()
    return self.enabled == true and not (ns.db and ns.db.updateNotices == false)
end

function UpdateCheck:RegisterEvents()
    if not self.frame or self.eventsRegistered then
        return
    end
    for _, event in ipairs(EVENTS) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
    self.eventsRegistered = true
end

function UpdateCheck:UnregisterEvents()
    if not self.frame or not self.eventsRegistered then
        return
    end
    for _, event in ipairs(EVENTS) do
        pcall(self.frame.UnregisterEvent, self.frame, event)
    end
    self.eventsRegistered = false
end

function UpdateCheck:Init()
    self.notified = self.notified or {}
    self.lastSent = self.lastSent or {}
    if ns.db and ns.db.updateNotices == false then
        self:Disable()
        return false
    end
    self.enabled = true
    if not self.frame then
        self.frame = CreateFrame("Frame")
        self.frame:SetScript("OnEvent", function(_, event, ...)
            self:OnEvent(event, ...)
        end)
    end
    registerPrefix()
    self:RegisterEvents()
    self:ScheduleBroadcast(INITIAL_BROADCAST_DELAY)
    return true
end

function UpdateCheck:Disable()
    self.enabled = false
    self.broadcastQueued = false
    self.broadcastToken = (self.broadcastToken or 0) + 1
    if self.frame and self.frame.UnregisterAllEvents then
        pcall(self.frame.UnregisterAllEvents, self.frame)
        self.eventsRegistered = false
    else
        self:UnregisterEvents()
    end
end

function UpdateCheck:ApplySetting()
    if ns.db and ns.db.updateNotices == false then
        self:Disable()
        return false
    end
    if self.frame then
        self.enabled = true
        registerPrefix()
        self:RegisterEvents()
        self:ScheduleBroadcast(INITIAL_BROADCAST_DELAY)
        return true
    end
    return self:Init()
end

function UpdateCheck:ScheduleBroadcast(delay)
    if not self:IsEnabled() then
        return
    end
    if self.broadcastQueued then
        return
    end
    self.broadcastQueued = true
    self.broadcastToken = (self.broadcastToken or 0) + 1
    local token = self.broadcastToken
    C_Timer.After(delay or BROADCAST_DEBOUNCE, function()
        if not self:IsEnabled() or self.broadcastToken ~= token then
            return
        end
        self.broadcastQueued = false
        self:Broadcast()
    end)
end

function UpdateCheck:Broadcast()
    if not self:IsEnabled() then
        return false
    end
    local message = PROTOCOL .. "|" .. tostring(ns.version or "0.0.0")
    local stamp = now()
    local sentAny = false
    for _, channel in ipairs(broadcastChannels()) do
        local last = self.lastSent[channel]
        if not last or stamp < last or stamp - last >= BROADCAST_INTERVAL then
            if sendAddonMessage(message, channel) then
                self.lastSent[channel] = stamp
                sentAny = true
            end
        end
    end
    return sentAny
end

function UpdateCheck:NotifyNewer(remoteVersion, sender)
    if not self:IsEnabled() or UpdateCheck.CompareVersions(remoteVersion, ns.version) <= 0 then
        return false
    end
    if self.notified[remoteVersion] then
        return false
    end
    self.notified[remoteVersion] = true
    if not self.highestSeen or UpdateCheck.CompareVersions(remoteVersion, self.highestSeen) > 0 then
        self.highestSeen = remoteVersion
    end
    local text = string.format(
        "ActionHouse %s is available from %s (you have %s). Update on CurseForge: https://www.curseforge.com/wow/addons/actionhouse",
        tostring(remoteVersion),
        safeSender(sender),
        tostring(ns.version or "?")
    )
    if type(ns.Print) == "function" then
        pcall(ns.Print, ns, text)
    end
    return true
end

function UpdateCheck:ReceiveAddonMessage(prefix, message, _channel, sender)
    if not self:IsEnabled() or prefix ~= PREFIX or type(message) ~= "string" then
        return false
    end
    local protocol, version = message:match("^(AHV%d+)|([%d%.]+)$")
    if protocol ~= PROTOCOL or not parseVersion(version) then
        return false
    end
    return self:NotifyNewer(version, sender)
end

function UpdateCheck:OnEvent(event, ...)
    if not self:IsEnabled() then
        return
    end
    if event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        self:ReceiveAddonMessage(prefix, message, channel, sender)
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GUILD_ROSTER_UPDATE" then
        self:ScheduleBroadcast(BROADCAST_DEBOUNCE)
    elseif event == "PLAYER_ENTERING_WORLD" then
        self:ScheduleBroadcast(BROADCAST_DEBOUNCE)
    end
end

function UpdateCheck:Status()
    local enabled = self:IsEnabled()
    local parts = {
        "version " .. tostring(ns.version or "?"),
        "update notices " .. (enabled and "on" or "off"),
        "newer version seen " .. tostring(self.highestSeen or "none"),
    }
    return table.concat(parts, " | ")
end
