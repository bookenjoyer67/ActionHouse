local _, ns = ...

local Journal = {}
ns.Journal = Journal

Journal.VERSION = 1
Journal.MIN_ENTRIES = 25
Journal.MAX_ENTRIES = 1000
Journal.DEFAULT_MAX_ENTRIES = 200

local function trim(value)
    if type(value) ~= "string" then
        return ""
    end
    return value:match("^%s*(.-)%s*$") or ""
end

local function usableString(value)
    if type(value) ~= "string" then
        return nil
    end
    value = trim(value)
    return value ~= "" and value or nil
end

local function usableNumber(value)
    value = tonumber(value)
    if not value then
        return nil
    end
    return value
end

local function clampInt(value, minimum, maximum, fallback)
    value = tonumber(value)
    if not value then
        return fallback
    end
    value = math.floor(value)
    if value < minimum then
        return minimum
    end
    if value > maximum then
        return maximum
    end
    return value
end

local function now()
    local getTime = rawget(_G, "time")
    if type(getTime) == "function" then
        local ok, value = pcall(getTime)
        value = ok and usableNumber(value) or nil
        if value then
            return value
        end
    end
    if type(os) == "table" and type(os.time) == "function" then
        local ok, value = pcall(os.time)
        value = ok and usableNumber(value) or nil
        if value then
            return value
        end
    end
    return 0
end

local function normalizeEntry(raw)
    if type(raw) ~= "table" then
        return nil
    end
    local name = usableString(raw.name)
    local link = usableString(raw.itemLink) or usableString(raw.link)
    if not name and link then
        name = link:match("%[(.-)%]")
    end
    if not name then
        return nil
    end
    local itemID = usableNumber(raw.itemID)
    if not itemID and link then
        itemID = tonumber(link:match("item:(%d+)"))
    end
    local entry = {
        timestamp = usableNumber(raw.timestamp) or 0,
        name = name,
        itemLink = link,
        itemID = itemID,
        quality = usableNumber(raw.quality) or 1,
        icon = usableString(raw.icon),
        unitPrice = math.max(0, usableNumber(raw.unitPrice) or usableNumber(raw.price) or 0),
        quantity = math.max(1, math.floor(usableNumber(raw.quantity) or usableNumber(raw.qty) or 1)),
    }
    local note = usableString(raw.note)
    if note then
        entry.note = note
    end
    return entry
end

function Journal:Init()
    local db = rawget(_G, "ActionHouseDealJournalDB")
    if type(db) ~= "table" then
        db = {}
        rawset(_G, "ActionHouseDealJournalDB", db)
    end
    self.db = db
    return self:Normalize()
end

function Journal:Normalize()
    local db = self.db
    if type(db) ~= "table" then
        return self:Init()
    end
    db.version = self.VERSION
    local entries = {}
    if type(db.entries) == "table" then
        for _, raw in ipairs(db.entries) do
            local entry = normalizeEntry(raw)
            if entry then
                entries[#entries + 1] = entry
            end
        end
    end
    db.entries = entries
    db.maxentries = clampInt(db.maxentries, self.MIN_ENTRIES, self.MAX_ENTRIES, self.DEFAULT_MAX_ENTRIES)
    if db.shownotes == nil then
        db.shownotes = true
    else
        db.shownotes = db.shownotes == true
    end
    self:Trim()
    return db
end

function Journal:DB()
    if type(self.db) ~= "table" then
        return self:Init()
    end
    return self.db
end

function Journal:Trim()
    local db = self:DB()
    if type(db.entries) ~= "table" then
        db.entries = {}
    end
    while #db.entries > db.maxentries do
        table.remove(db.entries)
    end
end

function Journal:Count()
    return #self:DB().entries
end

function Journal:Entries()
    return self:DB().entries
end

function Journal:Last()
    return self:DB().entries[1]
end

function Journal:Add(source, note)
    if type(source) ~= "table" then
        return nil
    end
    local raw = {
        timestamp = source.timestamp or now(),
        name = source.name,
        itemLink = source.itemLink or source.link,
        itemID = source.itemID,
        quality = source.quality,
        icon = source.icon,
        unitPrice = source.unitPrice or source.price,
        quantity = source.quantity or source.qty,
        note = note ~= nil and note or source.note,
    }
    local entry = normalizeEntry(raw)
    if not entry then
        return nil
    end
    entry.timestamp = usableNumber(entry.timestamp) or now()
    table.insert(self:DB().entries, 1, entry)
    self:Trim()
    return entry
end

function Journal:IndexOf(entry)
    if type(entry) ~= "table" then
        return nil
    end
    for index, candidate in ipairs(self:DB().entries) do
        if candidate == entry then
            return index
        end
    end
    return nil
end

function Journal:SetNote(entry, note)
    if self:IndexOf(entry) == nil then
        return false
    end
    note = usableString(note)
    entry.note = note
    return true
end

function Journal:Delete(entry)
    local index = self:IndexOf(entry)
    if not index then
        return false
    end
    table.remove(self:DB().entries, index)
    return true
end

function Journal:Clear()
    local count = self:Count()
    self:DB().entries = {}
    return count
end

function Journal:Filtered(filter)
    filter = trim(filter):lower()
    local result = {}
    for index, entry in ipairs(self:DB().entries) do
        if filter == "" then
            result[#result + 1] = { entry = entry, index = index }
        else
            local haystack = tostring(entry.name or "") .. " " .. tostring(entry.note or "")
            if haystack:lower():find(filter, 1, true) then
                result[#result + 1] = { entry = entry, index = index }
            end
        end
    end
    return result
end

function Journal:GetMaxEntries()
    return self:DB().maxentries
end

function Journal:SetMaxEntries(value)
    local number = tonumber(value)
    if not number or number ~= math.floor(number) or number < self.MIN_ENTRIES or number > self.MAX_ENTRIES then
        return false, "maxentries must be 25-1000"
    end
    self:DB().maxentries = number
    self:Trim()
    return true
end

function Journal:GetShowNotes()
    return self:DB().shownotes == true
end

function Journal:SetShowNotes(value)
    self:DB().shownotes = value == true
    return true
end
