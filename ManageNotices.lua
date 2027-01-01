local ADDON_NAME, ns = ...
local Manage = ns.Manage or {}

ns.Manage = Manage

local PENDING_NOTICE_TTL = 15

local trim = ns.Compat.Trim
local nowSeconds = ns.Compat.Now

local internal = Manage.internal or {}
Manage.internal = internal

local function stripColorCodes(text)
    if type(text) ~= "string" then
        return nil
    end
    if not text:find("|", 1, true) then
        return text
    end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function normalizeNoticeText(text)
    if type(text) ~= "string" then
        return nil
    end
    local plain = stripColorCodes(text)
    plain = plain:match("|h%[(.-)%]|h") or plain:match("%[(.-)%]") or plain
    plain = trim(plain)
    if plain == "" then
        return nil
    end
    return plain
end

local function escapePattern(text)
    return (text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local noticePatternCache = {}

local function noticePattern(format)
    if type(format) ~= "string" then
        return nil
    end
    local prefix, suffix = format:match("^(.-)%%s(.*)$")
    if not prefix then
        return nil
    end
    return "^" .. escapePattern(prefix) .. "(.+)" .. escapePattern(suffix) .. "$"
end

local function cachedNoticePattern(status, format)
    if type(format) ~= "string" then
        return nil
    end
    local cached = noticePatternCache[status]
    if cached and cached.format == format then
        return cached.pattern
    end
    local pattern = noticePattern(format)
    noticePatternCache[status] = { format = format, pattern = pattern }
    return pattern
end

local function pruneOwnedPendingByName(manage)
    local pending = manage.ownedPendingByName
    if not pending then
        return
    end
    local now = nowSeconds()
    for nameKey, entry in pairs(pending) do
        local at = type(entry) == "table" and tonumber(entry.at) or nil
        if at and now - at > PENDING_NOTICE_TTL then
            pending[nameKey] = nil
        end
    end
end

local function rememberOwnedTerminal(terminal, rowKey, status, name, auctionID, synthetic)
    if rowKey == nil or not status then
        return
    end
    if status ~= "sold" and status ~= "expired" then
        return
    end
    if terminal[rowKey] == nil then
        terminal[rowKey] = {
            status = status,
            name = name,
            auctionID = internal.idKey(auctionID),
            synthetic = synthetic and true or false,
        }
    end
end

local function keepPartiallySoldCommodityActive(status, apiStatus, kind, quantity)
    return status == "sold"
        and kind == "commodity"
        and (apiStatus == "active" or apiStatus == "bid")
        and (tonumber(quantity) or 0) > 0
end

internal.normalizeNoticeText = normalizeNoticeText
internal.pruneOwnedPendingByName = pruneOwnedPendingByName
internal.rememberOwnedTerminal = rememberOwnedTerminal
internal.keepPartiallySoldCommodityActive = keepPartiallySoldCommodityActive

function Manage:HookChat()
    if self.chatHooked then
        return
    end
    local hook = rawget(_G, "hooksecurefunc")
    if type(hook) ~= "function" then
        return
    end
    local count = tonumber(rawget(_G, "NUM_CHAT_WINDOWS")) or 10
    local hooked = false
    for index = 1, count do
        local frame = rawget(_G, "ChatFrame" .. tostring(index))
        if type(frame) == "table" and type(frame.AddMessage) == "function" then
            local ok = pcall(hook, frame, "AddMessage", function(_, message)
                self:OnChatLine(message)
            end)
            if ok then
                hooked = true
            end
        end
    end
    if hooked then
        self.chatHooked = true
    end
end

local function matchNotice(status, format, line)
    local pattern = cachedNoticePattern(status, format)
    if not pattern then
        return nil
    end
    local captured = line:match(pattern)
    if not captured then
        return nil
    end
    local name = normalizeNoticeText(captured)
    if name then
        return status, name
    end
    return nil
end

function Manage:MatchChatNotice(message)
    if type(message) ~= "string" then
        return nil
    end
    local line = stripColorCodes(message)
    local status, name = matchNotice("sold", rawget(_G, "ERR_AUCTION_SOLD_S"), line)
    if status then
        return status, name
    end
    return matchNotice("expired", rawget(_G, "ERR_AUCTION_EXPIRED_S"), line)
end

function Manage:OnChatLine(message)
    if not self.active then
        return
    end
    local status, name = self:MatchChatNotice(message)
    if not status or not name then
        return
    end
    if not (C_Timer and C_Timer.After) then
        return
    end
    C_Timer.After(0.1, function()
        if not self:ConsumeOwnedNotice(status, name, nil) then
            return
        end
        self:MarkOwnedStatus(nil, status, name)
        self:ScheduleOwnedStatusRefresh()
    end)
end

function Manage:OwnedStatusForNotification(notification)
    local sold = ns.Compat.EnumValue("AuctionHouseNotification", "AuctionSold") or 4
    local expired = ns.Compat.EnumValue("AuctionHouseNotification", "AuctionExpired") or 5
    if notification == sold then
        return "sold"
    elseif notification == expired then
        return "expired"
    end
    return nil
end

function Manage:ConsumeOwnedNotice(status, name, auctionID)
    local normalized = normalizeNoticeText(name)
    local nameKey = normalized and normalized:lower() or nil
    local key = internal.idKey(auctionID)
    self.ownedNotices = self.ownedNotices or {}
    local now = nowSeconds()
    local index = 1
    while index <= #self.ownedNotices do
        local entry = self.ownedNotices[index]
        if now - (entry.at or 0) > 2 then
            table.remove(self.ownedNotices, index)
        else
            index = index + 1
        end
    end
    for _, entry in ipairs(self.ownedNotices) do
        if entry.status == status then
            local sameID = key ~= nil and entry.auctionID ~= nil and entry.auctionID == key
            local sameName = nameKey ~= nil and entry.name ~= nil and entry.name == nameKey
            local idConflict = key ~= nil and entry.auctionID ~= nil and entry.auctionID ~= key
            local nameConflict = nameKey ~= nil and entry.name ~= nil and entry.name ~= nameKey
            local duplicate = not idConflict
                and not nameConflict
                and (
                    sameID
                    or sameName
                    or (((key == nil or entry.auctionID == nil) and (nameKey == nil or entry.name == nil)))
                )
            if duplicate then
                if entry.auctionID == nil and key ~= nil then
                    entry.auctionID = key
                end
                if entry.name == nil and nameKey ~= nil then
                    entry.name = nameKey
                end
                return false
            end
        end
    end
    self.ownedNotices[#self.ownedNotices + 1] = {
        status = status,
        name = nameKey,
        auctionID = key,
        at = now,
    }
    return true
end

function Manage:ResolveOwnedStatusKey(auctionID, text)
    local key = internal.idKey(auctionID)
    if internal.ownedAuctionIDUsable(key) then
        for _, row in ipairs(self.ownedRows or {}) do
            if
                row.view == "owned"
                and not internal.isTerminalOwnedStatus(row.status)
                and internal.idKey(row.auctionID) == key
            then
                return internal.ownedRowKey(row), false
            end
        end
        if self.ownedSnapshots then
            local matchKeys = {}
            for snapKey, snap in pairs(self.ownedSnapshots) do
                if not internal.isTerminalOwnedStatus(snap.status) and internal.idKey(snap.auctionID) == key then
                    matchKeys[#matchKeys + 1] = snapKey
                end
            end
            if #matchKeys == 1 then
                return matchKeys[1], false
            end
            if #matchKeys > 1 then
                return nil, true
            end
        end
        return internal.activeOwnedKey(key), false
    end
    local normalized = normalizeNoticeText(text)
    if not normalized then
        return nil, false
    end
    local wanted = normalized:lower()
    local seen = {}
    local matchKeys = {}
    for _, row in ipairs(self.ownedRows or {}) do
        if row.view == "owned" and not internal.isTerminalOwnedStatus(row.status) then
            local rowName = normalizeNoticeText(row.name)
            if rowName and rowName:lower() == wanted then
                local rowKey = internal.ownedRowKey(row)
                if rowKey ~= nil and not seen[rowKey] then
                    seen[rowKey] = true
                    matchKeys[#matchKeys + 1] = rowKey
                end
            end
        end
    end
    if #matchKeys == 1 then
        return matchKeys[1], false
    end
    if #matchKeys > 1 then
        return nil, true
    end
    if self.ownedSnapshots then
        for snapKey, snap in pairs(self.ownedSnapshots) do
            if not seen[snapKey] and not internal.isTerminalOwnedStatus(snap.status) then
                local rowName = normalizeNoticeText(snap.name)
                if rowName and rowName:lower() == wanted then
                    seen[snapKey] = true
                    matchKeys[#matchKeys + 1] = snapKey
                end
            end
        end
        table.sort(matchKeys, function(left, right)
            return tostring(left) < tostring(right)
        end)
    end
    if #matchKeys == 1 then
        return matchKeys[1], false
    end
    return nil, true
end

function Manage:MarkOwnedStatus(auctionID, status, text)
    if not status then
        return false
    end
    self.ownedTerminal = self.ownedTerminal or {}
    self.ownedSnapshots = self.ownedSnapshots or {}
    self.ownedPendingByName = self.ownedPendingByName or {}
    pruneOwnedPendingByName(self)
    local normalized = normalizeNoticeText(text)
    local key, pendingByName = self:ResolveOwnedStatusKey(auctionID, normalized)
    if key == nil then
        if pendingByName and normalized then
            self.ownedPendingByName[normalized:lower()] = {
                status = status,
                name = normalized,
                at = nowSeconds(),
            }
        end
        return false
    end
    local targetRow = nil
    for _, row in ipairs(self.ownedRows or {}) do
        if internal.ownedRowKey(row) == key then
            targetRow = row
            break
        end
    end
    local snapshot = self.ownedSnapshots[key]
    local targetAuctionID = (targetRow and targetRow.auctionID)
        or (snapshot and snapshot.auctionID)
        or auctionID
    self.ownedTerminal[key] = {
        status = status,
        name = normalized,
        auctionID = internal.idKey(targetAuctionID),
        synthetic = true,
    }
    local changed = false
    local keepRowActive = false
    if targetRow then
        if keepPartiallySoldCommodityActive(status, targetRow.status, targetRow.kind, targetRow.qty) then
            keepRowActive = true
        else
            if targetRow.status ~= status then
                targetRow.status = status
                self.marketRowIndex = nil
                changed = true
            end
        end
        self.ownedSnapshots[key] = internal.snapshotOwnedRow(targetRow)
    end
    snapshot = self.ownedSnapshots[key]
    if snapshot then
        if not keepRowActive then
            snapshot.status = status
        end
        if normalized and not snapshot.name then
            snapshot.name = normalized
        end
    end
    if changed then
        local tab = ns.UI and ns.UI.state and ns.UI.state.tab
        if self.active and tab == "owned" then
            self:ApplyOwnedRows(false, tab)
        else
            self:Touch()
        end
    end
    return changed
end

function Manage:ScheduleOwnedStatusRefresh()
    if not self.active then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if tab ~= "owned" and self.pendingKind ~= "owned" then
        return
    end
    self:RequestOwnedResync(0.5)
end

function Manage:ApplyOwnedRows(wasPending, tab)
    self.lastError = nil
    if wasPending then
        self:Notify(string.format("%d owned auctions.", #self.ownedRows))
    end
    if wasPending or tab == "owned" then
        local clearPin = false
        local pin = self.cancelPin
        if pin then
            local pinnedID = tonumber(pin.auctionID)
            local stillOwned = false
            if pinnedID then
                for _, ownedRow in ipairs(self.ownedRows) do
                    if tonumber(ownedRow.auctionID) == pinnedID then
                        stillOwned = true
                        break
                    end
                end
            end
            if not stillOwned then
                clearPin = true
            end
        end
        -- Owned updates happen autonomously (server pushes and cancel
        -- reconciliation); never jump the cursor back to the first row.
        self:Changed("owned", false)
        if clearPin then
            self.cancelPin = nil
        end
        if tab == "owned" then
            self:ScheduleMarketCheck(2)
        end
    end
    self:Touch()
end

function Manage:ScheduleOwnedRebuild()
    if not self.active then
        return
    end
    local tab = ns.UI and ns.UI.state and ns.UI.state.tab
    if self.pendingKind ~= "owned" and tab ~= "owned" then
        return
    end
    if self.ownedRebuildPending then
        return
    end
    self.ownedRebuildPending = true
    self.ownedRebuildToken = (self.ownedRebuildToken or 0) + 1
    local token = self.ownedRebuildToken
    C_Timer.After(0, function()
        if self.ownedRebuildToken ~= token then
            return
        end
        self.ownedRebuildPending = nil
        if not self.active then
            return
        end
        local currentTab = ns.UI and ns.UI.state and ns.UI.state.tab
        local wasPending = self.pendingKind == "owned"
        if wasPending then
            self:ClearPending()
        end
        if currentTab ~= "owned" then
            self:Touch()
            return
        end
        self:BuildOwnedRows()
        self:ApplyOwnedRows(wasPending, currentTab)
    end)
end
