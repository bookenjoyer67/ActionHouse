local ADDON_NAME, ns = ...

local Fonts = {}
ns.Fonts = Fonts

Fonts.STEP = 5
Fonts.MIN = 50
Fonts.MAX = 200
Fonts.DEFAULT = 100
-- The UI was originally designed at 100%, then the whole scale was rebased so
-- the old 130% appearance is now 100%. Keep the original base metrics as-is
-- and apply this factor on top so every size stays in one coordinate system.
Fonts.BASE_FACTOR = 1.3

local tracked = setmetatable({}, { __mode = "k" })

local function clampPercent(value)
    local percent = tonumber(value) or Fonts.DEFAULT
    percent = math.floor(percent + 0.5)
    if percent < Fonts.MIN then
        return Fonts.MIN
    elseif percent > Fonts.MAX then
        return Fonts.MAX
    end
    return percent
end

local function scaledFontSize(baseSize, percent)
    return math.max(1, math.floor(baseSize * percent / 100 + 0.5))
end

local function readFont(region)
    local getFont = region.GetFont
    if type(getFont) == "function" then
        local ok, path, size, flags = pcall(getFont, region)
        if ok and path and size and size > 0 then
            return path, size, flags
        end
    end

    -- EditBoxes configured with SetFontObject can report their font through
    -- the FontObject rather than GetFont on some clients.
    local getFontObject = region.GetFontObject
    if type(getFontObject) == "function" then
        local ok, fontObject = pcall(getFontObject, region)
        if ok and fontObject and type(fontObject.GetFont) == "function" then
            local fontOk, path, size, flags = pcall(fontObject.GetFont, fontObject)
            if fontOk and path and size and size > 0 then
                return path, size, flags
            end
        end
    end
    return nil
end

function Fonts:GetPercent()
    return clampPercent(ns.db and ns.db.textScale)
end

function Fonts:GetScale()
    return self.BASE_FACTOR * self:GetPercent() / 100
end

---Scale a layout metric designed at the original 100% baseline.
function Fonts:Scale(value)
    return (tonumber(value) or 0) * self:GetScale()
end

function Fonts:Attach(region)
    if not region or tracked[region] then
        return region
    end
    local path, size, flags = readFont(region)
    if not path or not size then
        return region
    end
    tracked[region] = {
        path = path,
        size = size * self.BASE_FACTOR,
        flags = flags or "",
    }
    region:SetFont(path, scaledFontSize(tracked[region].size, self:GetPercent()), tracked[region].flags)
    return region
end

function Fonts:Create(parent, layer, template)
    return self:Attach(parent:CreateFontString(nil, layer, template))
end

function Fonts:Apply(percent)
    percent = clampPercent(percent)
    for region, base in pairs(tracked) do
        region:SetFont(base.path, scaledFontSize(base.size, percent), base.flags)
    end
end

function Fonts:SetPercent(percent, persist)
    local value = tonumber(percent)
    if not value or value < self.MIN or value > self.MAX then
        return nil
    end
    value = clampPercent(value)
    if persist and ns.db then
        ns.db.textScale = value
    end
    self:Apply(value)
    return value
end
