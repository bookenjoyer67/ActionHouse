local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

local CACHE_LIMIT = 500

local call = ns.Compat.CallAuction

local function sameValue(left, right)
    if type(left) ~= type(right) then
        return false
    end
    if type(left) ~= "table" then
        return left == right
    end
    for key, value in pairs(left) do
        if not sameValue(value, right[key]) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

local function itemKeyString(itemKey)
    if type(itemKey) ~= "table" then
        return ""
    end
    return tostring(itemKey.itemID or 0)
        .. ":"
        .. tostring(itemKey.itemLevel or 0)
        .. ":"
        .. tostring(itemKey.itemSuffix or 0)
        .. ":"
        .. tostring(itemKey.battlePetSpeciesID or 0)
end

local internal = Auction.internal or {}
Auction.internal = internal
internal.sameValue = sameValue
internal.itemKeyString = itemKeyString

function Auction:PutCache(name, key, value)
    local cache = self[name]
    if type(cache) ~= "table" then
        cache = {}
        self[name] = cache
    end
    self.cacheSizes = self.cacheSizes or {}
    local size = self.cacheSizes[name] or 0
    if cache[key] == nil then
        if size >= CACHE_LIMIT then
            cache = {}
            self[name] = cache
            size = 0
        end
        size = size + 1
        self.cacheSizes[name] = size
    end
    cache[key] = value
    if name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
    end
end

function Auction:RemoveCache(name, key)
    local cache = self[name]
    if type(cache) ~= "table" or cache[key] == nil then
        return
    end
    cache[key] = nil
    self.cacheSizes = self.cacheSizes or {}
    self.cacheSizes[name] = math.max(0, (self.cacheSizes[name] or 1) - 1)
    if name == "favoriteCache" then
        self.favoriteRevision = (self.favoriteRevision or 0) + 1
    elseif name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
    end
end

function Auction:ClearCache(name)
    self[name] = {}
    self.cacheSizes = self.cacheSizes or {}
    self.cacheSizes[name] = 0
    if name == "favoriteCache" then
        self.favoriteRevision = (self.favoriteRevision or 0) + 1
    elseif name == "itemMeta" then
        self.itemMetaRevision = (tonumber(self.itemMetaRevision) or 0) + 1
        self.failedItemMeta = {}
        self.pendingItemMetaLoads = {}
    end
end

function Auction:ResetBrowseRequests()
    self.browseRequests = {}
    self.pendingBrowseToken = nil
    self.lastBrowseQuery = nil
    self.lastBrowseQueryAt = nil
end

function Auction:NoteIgnoredBrowseEvent()
    self.diagnostics = self.diagnostics or {}
    self.diagnostics.ignoredBrowseEvents = (self.diagnostics.ignoredBrowseEvents or 0) + 1
end

function Auction:ScheduleItemMetaLoadRetry()
    if self.itemMetaLoadRetryScheduled then
        return
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) ~= "table" or type(timer.After) ~= "function" then
        return
    end
    self.itemMetaLoadRetryScheduled = true
    timer.After(0.5, function()
        self:FlushItemMetaLoadRetries()
    end)
end

function Auction:RequestItemMetaLoad(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        return
    end
    if self.failedItemMeta and self.failedItemMeta[itemID] then
        return
    end
    local cItem = rawget(_G, "C_Item")
    if not cItem or type(cItem.RequestLoadItemDataByID) ~= "function" then
        return
    end
    local pending = self.pendingItemMetaLoads
    if not pending then
        pending = {}
        self.pendingItemMetaLoads = pending
    end
    if pending[itemID] == nil then
        pending[itemID] = 0
    end
    local ok = pcall(cItem.RequestLoadItemDataByID, itemID)
    if ok then
        pending[itemID] = (tonumber(pending[itemID]) or 0) + 1
        self:ScheduleItemMetaLoadRetry()
    else
        pending[itemID] = nil
    end
end

function Auction:FlushItemMetaLoadRetries()
    self.itemMetaLoadRetryScheduled = false
    local pending = self.pendingItemMetaLoads
    if not pending or next(pending) == nil then
        self.pendingItemMetaLoads = {}
        return
    end
    local UI = ns.UI
    if
        not self.active
        or not UI
        or type(UI.IsShown) ~= "function"
        or not UI:IsShown()
        or (UI.state and UI.state.demo)
    then
        self.pendingItemMetaLoads = {}
        return
    end
    local cItem = rawget(_G, "C_Item")
    if not cItem or type(cItem.RequestLoadItemDataByID) ~= "function" then
        self.pendingItemMetaLoads = {}
        return
    end
    local MAX_ATTEMPTS = 15
    local failed = {}
    for itemID, attempts in pairs(pending) do
        attempts = tonumber(attempts) or 0
        if attempts >= MAX_ATTEMPTS then
            failed[#failed + 1] = itemID
            self.failedItemMeta = self.failedItemMeta or {}
            self.failedItemMeta[itemID] = true
        else
            pcall(cItem.RequestLoadItemDataByID, itemID)
            pending[itemID] = attempts + 1
        end
    end
    for _, itemID in ipairs(failed) do
        pending[itemID] = nil
    end
    if next(pending) ~= nil then
        self:ScheduleItemMetaLoadRetry()
    end
end

function Auction:GetItemMeta(itemID)
    if type(itemID) ~= "number" then
        return nil
    end
    local cached = self.itemMeta[itemID]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached
    end

    local cItem = rawget(_G, "C_Item")
    local getInfo = cItem and cItem.GetItemInfo or rawget(_G, "GetItemInfo")
    if type(getInfo) ~= "function" then
        return nil
    end

    local ok, name, link, quality, itemLevel, _minLevel, itemType, itemSubType, _maxStack, equipLoc, icon,
        sellPrice, classID, subclassID = pcall(getInfo, itemID)
    if not ok or not name then
        self:RequestItemMetaLoad(itemID)
        self:PutCache("itemMeta", itemID, false)
        return nil
    end

    local meta = {
        name = name,
        link = link,
        quality = quality or 1,
        itemLevel = itemLevel or 0,
        itemType = itemType,
        itemSubType = itemSubType,
        equipLoc = equipLoc,
        classID = tonumber(classID),
        subclassID = tonumber(subclassID),
        icon = icon,
        vendorPrice = tonumber(sellPrice) or 0,
    }
    self:PutCache("itemMeta", itemID, meta)
    return meta
end

function Auction:ItemDetails(itemID, itemLink)
    local meta = self:GetItemMeta(itemID)
    if meta then
        return meta.name, meta.quality, meta.link or itemLink, meta.icon
    end
    local getInfo = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
    if type(getInfo) == "function" then
        local ok, name, link, quality, _itemLevel, _minLevel, _itemType, _itemSubType, _maxStack, _equipLoc,
            icon = pcall(getInfo, itemLink or itemID)
        if ok and name then
            return name, quality or 1, link or itemLink, icon
        end
    end
    local name = type(itemLink) == "string" and itemLink:match("%[(.-)%]") or nil
    return name or ("Item " .. tostring(itemID or "?")), 1, itemLink, nil
end

function Auction:ResolveKeyInfo(key, info)
    local waiter = self.keyWaiters[key]
    if not waiter then
        return
    end
    self.keyWaiters[key] = nil
    if info then
        self:PutCache("keyInfo", key, info)
    end
    for _, callback in ipairs(waiter.callbacks) do
        pcall(callback, info)
    end
end

function Auction:TryKeyInfo(key)
    local waiter = self.keyWaiters[key]
    if not waiter then
        return
    end
    local ok, info = call("GetItemKeyInfo", waiter.itemKey)
    if ok and info then
        self:ResolveKeyInfo(key, info)
    end
end

function Auction:GetKeyInfo(itemKey, callback)
    if type(itemKey) ~= "table" then
        callback(nil)
        return
    end
    local key = itemKeyString(itemKey)
    local cached = self.keyInfo[key]
    if cached then
        callback(cached)
        return
    end
    if self.keyWaiters[key] then
        self.keyWaiters[key].callbacks[#self.keyWaiters[key].callbacks + 1] = callback
        return
    end
    self.keyWaiters[key] = {
        itemKey = itemKey,
        callbacks = { callback },
    }
    self:TryKeyInfo(key)
    if self.keyWaiters[key] then
        C_Timer.After(3, function()
            if self.keyWaiters[key] then
                self:ResolveKeyInfo(key, nil)
            end
        end)
    end
end
