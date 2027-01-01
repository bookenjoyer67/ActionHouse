local ADDON_NAME, ns = ...
local Manage = ns.Manage or {}

ns.Manage = Manage

local call = ns.Compat.CallAuction
local formatSeconds = ns.Compat.FormatSeconds
local formatTime = ns.Compat.FormatAuctionTime
local nowSeconds = ns.Compat.Now

local internal = Manage.internal or {}
Manage.internal = internal

local normalizeNoticeText = internal.normalizeNoticeText
local pruneOwnedPendingByName = internal.pruneOwnedPendingByName
local rememberOwnedTerminal = internal.rememberOwnedTerminal
local keepPartiallySoldCommodityActive = internal.keepPartiallySoldCommodityActive
local ownedMarketPrice = internal.ownedMarketPrice
local ownedMarketKey = internal.ownedMarketKey

local kindCache = {}
local kindCacheCount = 0
local KIND_CACHE_LIMIT = 2000

local function clearKindCache()
    for key in pairs(kindCache) do
        kindCache[key] = nil
    end
    kindCacheCount = 0
end

local function itemKind(itemKey)
    if type(itemKey) ~= "table" then
        return "item"
    end
    local key = table.concat({
        tostring(itemKey.itemID or 0),
        tostring(itemKey.itemLevel or 0),
        tostring(itemKey.itemSuffix or 0),
        tostring(itemKey.battlePetSpeciesID or 0),
    }, ":")
    local cached = kindCache[key]
    if cached then
        return cached
    end
    local ok, info = call("GetItemKeyInfo", itemKey)
    if ok and type(info) == "table" then
        local kind = info.isCommodity and "commodity" or "item"
        if kindCacheCount >= KIND_CACHE_LIMIT then
            clearKindCache()
        end
        if kindCache[key] == nil then
            kindCacheCount = kindCacheCount + 1
        end
        kindCache[key] = kind
        return kind
    end
    return "item"
end

local function timeText(info)
    if info.timeLeftSeconds then
        return formatSeconds(info.timeLeftSeconds)
    end
    if info.timeLeft ~= nil then
        return formatTime(info.timeLeft)
    end
    return ""
end

local function playerGUID()
    local fn = rawget(_G, "UnitGUID")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, guid = pcall(fn, "player")
    return ok and guid or nil
end

local function playerName()
    local fn = rawget(_G, "UnitName")
    if type(fn) ~= "function" then
        return nil
    end
    local ok, name = pcall(fn, "player")
    return ok and name or nil
end

local function idKey(value)
    local number = tonumber(value)
    if number ~= nil then
        return number
    end
    return value
end

local function snapshotOwnedRow(row)
    local copy = {}
    for key, value in pairs(row or {}) do
        if key ~= "cancelInfoLoaded" and key ~= "cancelCost" and key ~= "canCancel" then
            copy[key] = value
        end
    end
    return copy
end

local function isTerminalOwnedStatus(status)
    return status == "sold" or status == "expired"
end

local function ownedAuctionIDUsable(auctionKey)
    return auctionKey ~= nil and not (type(auctionKey) == "number" and auctionKey <= 0)
end

local function activeOwnedKey(auctionKey, itemID, timeValue)
    if ownedAuctionIDUsable(auctionKey) then
        return "a:" .. tostring(auctionKey)
    end
    return table.concat({ "a", tostring(itemID or 0), tostring(timeValue or 0) }, ":")
end

local function terminalOwnedKey(auctionKey, status, itemID, qty, buyout, timeValue)
    local prefix = status == "expired" and "e" or "s"
    if ownedAuctionIDUsable(auctionKey) then
        return table.concat({
            prefix,
            tostring(auctionKey),
            tostring(itemID or 0),
            tostring(qty or 0),
            tostring(buyout or 0),
        }, ":")
    end
    return table.concat({
        prefix,
        "x",
        tostring(itemID or 0),
        tostring(qty or 0),
        tostring(buyout or 0),
        tostring(timeValue or 0),
    }, ":")
end

local function ownedRowKey(row)
    if row and type(row.ownedKey) == "string" then
        return row.ownedKey
    end
    local auctionKey = idKey(row and row.auctionID)
    if isTerminalOwnedStatus(row and row.status) then
        return terminalOwnedKey(auctionKey, row.status, row.itemID, row.qty, row.buyout, row.timeValue)
    end
    return activeOwnedKey(auctionKey, row and row.itemID, row and row.timeValue)
end

internal.idKey = idKey
internal.snapshotOwnedRow = snapshotOwnedRow
internal.isTerminalOwnedStatus = isTerminalOwnedStatus
internal.ownedAuctionIDUsable = ownedAuctionIDUsable
internal.activeOwnedKey = activeOwnedKey
internal.terminalOwnedKey = terminalOwnedKey
internal.ownedRowKey = ownedRowKey
internal.clearKindCache = clearKindCache

function Manage:BuildOwnedRows()
    self.ownedDataAt = nowSeconds()
    local rows = {}
    local seenKeys = {}
    local seenActiveIDs = {}
    local seenTerminalByID = {}
    local rowByKey = {}
    local apiTerminalByName = {}
    local optimistic = self.optimisticCancelled
    local terminal = self.ownedTerminal or {}
    local snapshots = self.ownedSnapshots or {}
    local pendingByName = self.ownedPendingByName or {}
    self.ownedSnapshots = snapshots
    self.ownedPendingByName = pendingByName
    pruneOwnedPendingByName(self)
    local ok, count = call("GetNumOwnedAuctions")
    count = ok and tonumber(count) or 0
    for index = 1, count do
        local infoOk, info = call("GetOwnedAuctionInfo", index)
        if infoOk and type(info) == "table" and info.itemKey then
            local auctionKey = idKey(info.auctionID)
            local name, quality, link, icon = ns.Auction:ItemDetails(info.itemKey.itemID, info.itemLink)
            local normalizedName = normalizeNoticeText(name)
            local nameKey = normalizedName and normalizedName:lower() or nil
            local apiStatus
            if info.status == 1 then
                apiStatus = "sold"
            elseif
                info.timeLeftSeconds ~= nil
                and (tonumber(info.timeLeftSeconds) or 0) <= 0
                and not info.bidder
            then
                apiStatus = "expired"
            elseif info.bidder and info.bidder ~= "" then
                apiStatus = "bid"
            else
                apiStatus = "active"
            end
            local kind = itemKind(info.itemKey)
            local qty = tonumber(info.quantity) or 1
            local bidAmount = tonumber(info.bidAmount) or 0
            local buyout = tonumber(info.buyoutAmount) or 0
            local timeValue = tonumber(info.timeLeftSeconds) or tonumber(info.timeLeft) or 0
            local rowKey
            if isTerminalOwnedStatus(apiStatus) then
                rowKey = terminalOwnedKey(auctionKey, apiStatus, info.itemKey.itemID, qty, buyout, timeValue)
            else
                rowKey = activeOwnedKey(auctionKey, info.itemKey.itemID, timeValue)
            end
            seenKeys[rowKey] = true
            if (apiStatus == "active" or apiStatus == "bid") and auctionKey ~= nil then
                seenActiveIDs[auctionKey] = true
            end
            if isTerminalOwnedStatus(apiStatus) and auctionKey ~= nil then
                local byStatus = seenTerminalByID[auctionKey] or {}
                local keys = byStatus[apiStatus] or {}
                keys[rowKey] = true
                byStatus[apiStatus] = keys
                seenTerminalByID[auctionKey] = byStatus
            end
            local suppressed = (apiStatus == "active" or apiStatus == "bid")
                and auctionKey ~= nil
                and optimistic
                and optimistic[auctionKey] == true
            if not suppressed then
                local status = apiStatus
                local terminalEntry = terminal[rowKey]
                if
                    terminalEntry
                    and not keepPartiallySoldCommodityActive(terminalEntry.status, apiStatus, kind, qty)
                then
                    status = terminalEntry.status
                end
                if isTerminalOwnedStatus(apiStatus) then
                    rememberOwnedTerminal(terminal, rowKey, apiStatus, normalizedName, auctionKey, false)
                    if nameKey then
                        apiTerminalByName[nameKey] = apiTerminalByName[nameKey] or {}
                        apiTerminalByName[nameKey][apiStatus] = true
                    end
                end
                local row = {
                    view = "owned",
                    ownedKey = rowKey,
                    auctionID = info.auctionID,
                    itemKey = info.itemKey,
                    itemID = info.itemKey.itemID,
                    itemLink = link or info.itemLink,
                    name = name,
                    quality = quality or 1,
                    icon = icon,
                    qty = qty,
                    kind = kind,
                    price = bidAmount,
                    bidAmount = bidAmount,
                    buyout = buyout,
                    time = timeText(info),
                    timeValue = timeValue,
                    status = status,
                    bidder = info.bidder,
                }
                rows[#rows + 1] = row
                rowByKey[rowKey] = row
                snapshots[rowKey] = snapshotOwnedRow(row)
            end
        end
    end

    local priorRows = self.ownedRows or {}
    local function rowNameKey(row)
        local text = row and normalizeNoticeText(row.name)
        return text and text:lower() or nil
    end
    for nameKey, pending in pairs(pendingByName) do
        local missing = {}
        local present = {}
        local checked = {}
        local function consider(rowKey, row, isPresent)
            if rowKey == nil or checked[rowKey] then
                return
            end
            checked[rowKey] = true
            if rowNameKey(row) ~= nameKey then
                return
            end
            if terminal[rowKey] or (row and isTerminalOwnedStatus(row.status)) then
                return
            end
            local auctionKey = idKey(row and row.auctionID)
            if
                not isPresent
                and optimistic
                and auctionKey ~= nil
                and optimistic[auctionKey] == true
            then
                return
            end
            if isPresent then
                present[#present + 1] = rowKey
            else
                missing[#missing + 1] = rowKey
            end
        end
        for rowKey, row in pairs(rowByKey) do
            consider(rowKey, row, true)
        end
        for _, priorRow in ipairs(priorRows) do
            local rowKey = ownedRowKey(priorRow)
            if rowKey ~= nil and not seenKeys[rowKey] then
                consider(rowKey, snapshots[rowKey] or priorRow, false)
            end
        end
        for rowKey, snapshot in pairs(snapshots) do
            if not seenKeys[rowKey] then
                consider(rowKey, snapshot, false)
            end
        end
        local target = nil
        if #missing == 1 then
            target = missing[1]
        elseif #missing == 0 and #present == 1 then
            target = present[1]
        end
        if target then
            local snapshot = snapshots[target]
            if snapshot == nil then
                for _, priorRow in ipairs(priorRows) do
                    if ownedRowKey(priorRow) == target then
                        snapshot = snapshotOwnedRow(priorRow)
                        break
                    end
                end
            end
            local row = rowByKey[target]
            local targetAuctionID = row and row.auctionID or (snapshot and snapshot.auctionID)
            rememberOwnedTerminal(terminal, target, pending.status, pending.name, targetAuctionID, true)
            if row then
                if not keepPartiallySoldCommodityActive(pending.status, row.status, row.kind, row.qty) then
                    row.status = pending.status
                end
                row.ownedKey = target
                snapshots[target] = snapshotOwnedRow(row)
            elseif snapshot then
                snapshot.status = pending.status
                snapshot.ownedKey = target
                snapshots[target] = snapshotOwnedRow(snapshot)
            end
            pendingByName[nameKey] = nil
        elseif apiTerminalByName[nameKey] and apiTerminalByName[nameKey][pending.status] then
            pendingByName[nameKey] = nil
        end
    end

    for rowKey, entry in pairs(terminal) do
        if type(entry) == "table" and entry.synthetic then
            local auctionKey = idKey(entry.auctionID)
            local status = entry.status
            local seen = auctionKey ~= nil and seenTerminalByID[auctionKey] and seenTerminalByID[auctionKey][status]
            if seen then
                terminal[rowKey] = nil
                if not seenKeys[rowKey] then
                    snapshots[rowKey] = nil
                end
            end
        end
    end

    local appended = {}
    for _, priorRow in ipairs(priorRows) do
        local rowKey = ownedRowKey(priorRow)
        if
            rowKey ~= nil
            and not seenKeys[rowKey]
            and not appended[rowKey]
            and terminal[rowKey]
        then
            local snapshot = snapshots[rowKey] or snapshotOwnedRow(priorRow)
            local row = snapshotOwnedRow(snapshot)
            row.ownedKey = rowKey
            row.status = terminal[rowKey].status
            rows[#rows + 1] = row
            snapshots[rowKey] = snapshotOwnedRow(row)
            appended[rowKey] = true
        end
    end
    for rowKey, entry in pairs(terminal) do
        if not seenKeys[rowKey] and not appended[rowKey] then
            local snapshot = snapshots[rowKey]
            if snapshot then
                local row = snapshotOwnedRow(snapshot)
                row.ownedKey = rowKey
                row.status = entry.status
                rows[#rows + 1] = row
                snapshots[rowKey] = snapshotOwnedRow(row)
                appended[rowKey] = true
            end
        end
    end
    if optimistic then
        for auctionKey in pairs(optimistic) do
            if not seenActiveIDs[auctionKey] then
                optimistic[auctionKey] = nil
            end
        end
    end
    local activeMarketKeys = {}
    for _, row in ipairs(rows) do
        if not isTerminalOwnedStatus(row.status) and ownedMarketPrice(row) then
            activeMarketKeys[ownedMarketKey(row)] = true
        end
    end
    for key in pairs(self.marketResults or {}) do
        if not activeMarketKeys[key] then
            self.marketResults[key] = nil
        end
    end
    self:ApplyOwnedMarket(rows)
    self.ownedRows = rows
    if ns.Sell and type(ns.Sell.OnOwnedDataUpdated) == "function" then
        pcall(ns.Sell.OnOwnedDataUpdated, ns.Sell)
    end
end

function Manage:EnsureCancelInfo(row)
    if not row or row.view ~= "owned" or not row.auctionID then
        return false
    end
    if row.cancelInfoLoaded then
        return row.canCancel == true
    end
    row.cancelInfoLoaded = true
    local canCancel = false
    if row.status ~= "sold" and row.status ~= "expired" then
        local cancelOk, cancel = call("CanCancelAuction", row.auctionID)
        canCancel = cancelOk and cancel and true or false
        if canCancel then
            local costOk, cost = call("GetCancelCost", row.auctionID)
            row.cancelCost = costOk and tonumber(cost) or nil
        end
    end
    row.canCancel = canCancel
    return canCancel
end

local function quantityForAuction(auctionID)
    local ok, info = call("GetAuctionInfoByID", auctionID)
    if ok and type(info) == "table" then
        return tonumber(info.quantity)
    end
    return nil
end

function Manage:GetAllBids()
    local ok, bids = call("GetBids")
    if ok and type(bids) == "table" then
        return bids
    end
    local result = {}
    local countOk, count = call("GetNumBids")
    count = countOk and tonumber(count) or 0
    for index = 1, count do
        local infoOk, info = call("GetBidInfo", index)
        if infoOk and type(info) == "table" then
            result[#result + 1] = info
        end
    end
    return result
end

function Manage:GetBidAuctionIDs()
    local ids = {}
    for _, info in ipairs(self:GetAllBids()) do
        local auctionID = type(info) == "table" and tonumber(info.auctionID) or nil
        if auctionID then
            ids[#ids + 1] = auctionID
            if #ids >= 100 then
                break
            end
        end
    end
    return ids
end

function Manage:BuildBidRows()
    local rows = {}
    local guid = playerGUID()
    local currentPlayerName = playerName()
    for _, info in ipairs(self:GetAllBids()) do
        if type(info) == "table" and info.itemKey then
            local name, quality, link, icon = ns.Auction:ItemDetails(info.itemKey.itemID, info.itemLink)
            local qty = quantityForAuction(info.auctionID)
            local bidder = info.bidder
            local winning = bidder ~= nil
                and ((guid ~= nil and bidder == guid) or (currentPlayerName ~= nil and bidder == currentPlayerName))
            local status
            if winning then
                status = "winning"
            elseif bidder and bidder ~= "" then
                status = "outbid"
            else
                status = "bid"
            end
            rows[#rows + 1] = {
                view = "bids",
                auctionID = info.auctionID,
                itemKey = info.itemKey,
                itemID = info.itemKey.itemID,
                itemLink = link or info.itemLink,
                name = name,
                quality = quality or 1,
                icon = icon,
                qty = qty,
                kind = itemKind(info.itemKey),
                price = tonumber(info.bidAmount) or tonumber(info.minBid) or 0,
                bidAmount = tonumber(info.bidAmount) or 0,
                minBid = tonumber(info.minBid) or tonumber(info.bidAmount) or 0,
                buyout = tonumber(info.buyoutAmount) or 0,
                time = timeText(info),
                timeValue = tonumber(info.timeLeft) or 0,
                status = status,
                bidder = bidder,
                winning = winning,
            }
        end
    end
    self.bidRows = rows
end
