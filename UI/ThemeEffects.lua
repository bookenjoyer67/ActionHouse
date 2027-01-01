local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local COLORS = ns.Theme:Current()

local THEME_GAGS = {
    ["flash-bang"] = "flash",
    sap = "sap",
    murloc = "murloc",
}

local function fs(parent, template, layer)
    return ns.Fonts:Create(parent, layer or "ARTWORK", template or "GameFontHighlight")
end

local setColor = ns.SetTextColor

function UI:CreateThemeEffects(parent)
    local effect = CreateFrame("Frame", nil, parent)
    effect:SetAllPoints(parent)
    effect:SetFrameLevel(parent:GetFrameLevel() + 90)
    effect:EnableMouse(false)
    effect.flash = effect:CreateTexture(nil, "ARTWORK")
    effect.flash:SetAllPoints()
    effect.flash:SetColorTexture(1, 0.98, 0.86, 0)
    effect.flash:Hide()
    effect.zzz = {}
    for index = 1, 3 do
        local glyph = fs(effect, "GameFontNormalLarge")
        glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", -76 - (index * 22), -18)
        glyph:SetText(index == 1 and "z" or "Z")
        glyph:SetJustifyH("CENTER")
        glyph:Hide()
        effect.zzz[index] = glyph
    end
    effect.bubbles = {}
    for index = 1, 5 do
        local glyph = fs(effect, index % 2 == 0 and "GameFontNormalLarge" or "GameFontNormal")
        glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", -84 - (index * 26), -40)
        glyph:SetText(index % 2 == 0 and "O" or "o")
        glyph:SetJustifyH("CENTER")
        glyph:Hide()
        effect.bubbles[index] = glyph
    end
    self.themeEffects = effect
    self.themeGag = nil
    self.themeGagSerial = 0
end

function UI:ClearThemeGag()
    local effect = self.themeEffects
    if not effect then
        return
    end
    effect.flash:Hide()
    for _, glyph in ipairs(effect.zzz) do
        glyph:Hide()
    end
    for _, glyph in ipairs(effect.bubbles) do
        glyph:Hide()
    end
    self.themeGag = nil
    self:RefreshUpdateDriver()
end

function UI:PlayThemeGag(name)
    if not self.themeEffects then
        return
    end
    self:ClearThemeGag()
    if ns.db and ns.db.themeGags == false then
        return
    end
    local kind = THEME_GAGS[name]
    if not kind then
        return
    end
    self.themeGagSerial = (self.themeGagSerial or 0) + 1
    if kind == "flash" then
        local peak = 0.38
        self.themeEffects.flash:SetColorTexture(1, 0.98, 0.86, peak)
        self.themeEffects.flash:Show()
        self.themeGag = {
            kind = "flash",
            elapsed = 0,
            duration = 0.28,
            peak = peak,
            serial = self.themeGagSerial,
        }
    elseif kind == "murloc" then
        self.themeGag = {
            kind = "murloc",
            elapsed = 0,
            duration = 1.3,
            serial = self.themeGagSerial,
        }
    else
        self.themeGag = {
            kind = "sap",
            elapsed = 0,
            duration = 1.45,
            serial = self.themeGagSerial,
        }
    end
    self:RefreshUpdateDriver()
end

function UI:UpdateThemeGag(elapsed)
    local gag = self.themeGag
    local effect = self.themeEffects
    if not gag or not effect then
        return
    end
    gag.elapsed = gag.elapsed + (elapsed or 0)
    if gag.kind == "flash" then
        local progress = gag.elapsed / gag.duration
        if progress >= 1 then
            self:ClearThemeGag()
            return
        end
        effect.flash:SetColorTexture(1, 0.98, 0.86, gag.peak * (1 - progress))
        return
    end
    if gag.kind == "murloc" then
        local finished = true
        local height = effect:GetHeight() or 600
        for index, glyph in ipairs(effect.bubbles) do
            local localTime = gag.elapsed - ((index - 1) * 0.1)
            local life = 0.9
            if localTime < 0 then
                finished = false
                glyph:Hide()
            elseif localTime < life then
                finished = false
                local progress = localTime / life
                local alpha
                if progress < 0.2 then
                    alpha = progress / 0.2
                else
                    alpha = 1 - ((progress - 0.2) / 0.8)
                end
                local x = -84 - (index * 26) + (math.sin((progress * 6.28) + index) * 9)
                local y = -height + 70 - ((index % 2) * 18) + (progress * height * 0.78)
                glyph:ClearAllPoints()
                glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", x, y)
                glyph:SetAlpha(math.max(0, math.min(1, alpha)))
                setColor(glyph, COLORS.blue)
                glyph:Show()
            else
                glyph:Hide()
            end
        end
        if finished or gag.elapsed >= gag.duration then
            self:ClearThemeGag()
        end
        return
    end

    local finished = true
    for index, glyph in ipairs(effect.zzz) do
        local localTime = gag.elapsed - ((index - 1) * 0.14)
        local life = 0.95
        if localTime < 0 then
            finished = false
            glyph:Hide()
        elseif localTime < life then
            finished = false
            local progress = localTime / life
            local alpha
            if progress < 0.2 then
                alpha = progress / 0.2
            else
                alpha = 1 - ((progress - 0.2) / 0.8)
            end
            local x = -76 - (index * 22) - (progress * 10)
            local y = -18 - ((index - 1) * 5) + (progress * 48)
            glyph:ClearAllPoints()
            glyph:SetPoint("TOPRIGHT", effect, "TOPRIGHT", x, y)
            glyph:SetAlpha(math.max(0, math.min(1, alpha)))
            setColor(glyph, COLORS.gold)
            glyph:Show()
        else
            glyph:Hide()
        end
    end
    if finished or gag.elapsed >= gag.duration then
        self:ClearThemeGag()
    end
end
