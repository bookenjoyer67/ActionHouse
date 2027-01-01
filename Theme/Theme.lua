local ADDON_NAME, ns = ...
local Theme = {}

ns.Theme = Theme

local textColorCache = setmetatable({}, { __mode = "k" })
local textureColorCache = setmetatable({}, { __mode = "k" })

function ns.SetTextColor(text, color)
    if not text or not color then
        return
    end
    local cache = textColorCache[text]
    if not cache then
        cache = {}
        textColorCache[text] = cache
    end
    local red, green, blue = color[1], color[2], color[3]
    if cache[1] ~= red or cache[2] ~= green or cache[3] ~= blue then
        cache[1], cache[2], cache[3] = red, green, blue
        text:SetTextColor(red, green, blue)
    end
end

function ns.SetTextureColor(texture, color, alphaOverride)
    if not texture or not color then
        return
    end
    local cache = textureColorCache[texture]
    if not cache then
        cache = {}
        textureColorCache[texture] = cache
    end
    local red, green, blue = color[1], color[2], color[3]
    local alpha = alphaOverride or color[4] or 1
    if cache[1] ~= red or cache[2] ~= green or cache[3] ~= blue or cache[4] ~= alpha then
        cache[1], cache[2], cache[3], cache[4] = red, green, blue, alpha
        texture:SetColorTexture(red, green, blue, alpha)
    end
end

local THEME_ORDER = {
    "midnight",
    "parchment",
    "highcontrast",
    "nord",
    "espresso",
    "catppuccin-mocha",
    "catppuccin-macchiato",
    "catppuccin-frappe",
    "catppuccin-latte",
    "dracula",
    "gruvbox-dark",
    "tokyo-night",
    "rose-pine",
    "stormwind",
    "orgrimmar",
    "moonglade",
    "icecrown",
    "fel",
    "molten-core",
    "flash-bang",
    "sap",
    "literally-me",
    "kenergy",
    "blade-runner-2049",
    "duskwood",
    "ironforge",
    "thunder-bluff",
    "zandalar",
    "elwynn",
    "dalaran",
    "blackrock-spire",
    "ungoro",
    "murloc",
    "hearthstone-inn",
    "kanagawa",
    "everforest",
    "solarized-light",
}
local DISPLAY_NAMES = {
    midnight = "Midnight Gold",
    parchment = "Parchment",
    highcontrast = "High Contrast",
    nord = "Nord",
    espresso = "Espresso",
    ["catppuccin-mocha"] = "Catppuccin Mocha",
    ["catppuccin-macchiato"] = "Catppuccin Macchiato",
    ["catppuccin-frappe"] = "Catppuccin Frappé",
    ["catppuccin-latte"] = "Catppuccin Latte",
    dracula = "Dracula",
    ["gruvbox-dark"] = "Gruvbox Dark",
    ["tokyo-night"] = "Tokyo Night",
    ["rose-pine"] = "Rosé Pine",
    stormwind = "Stormwind",
    orgrimmar = "Orgrimmar",
    moonglade = "Moonglade",
    icecrown = "Icecrown",
    fel = "Fel",
    ["molten-core"] = "Molten Core",
    ["flash-bang"] = "Flash Bang",
    sap = "Sap",
    ["literally-me"] = "Literally Me",
    kenergy = "Kenergy",
    ["blade-runner-2049"] = "Blade Runner 2049",
    duskwood = "Duskwood",
    ironforge = "Ironforge",
    ["thunder-bluff"] = "Thunder Bluff",
    zandalar = "Zandalar",
    elwynn = "Elwynn",
    dalaran = "Dalaran",
    ["blackrock-spire"] = "Blackrock Spire",
    ungoro = "Un'Goro Crater",
    murloc = "Murloc",
    ["hearthstone-inn"] = "Hearthstone Inn",
    kanagawa = "Kanagawa",
    everforest = "Everforest",
    ["solarized-light"] = "Solarized Light",
}
local ALIASES = {
    mocha = "catppuccin-mocha",
    macchiato = "catppuccin-macchiato",
    frappe = "catppuccin-frappe",
    latte = "catppuccin-latte",
    flashbang = "flash-bang",
    gosling = "literally-me",
    drive = "literally-me",
    ken = "kenergy",
    barbie = "kenergy",
    ["blade-runner"] = "blade-runner-2049",
    ["2049"] = "blade-runner-2049",
    br2049 = "blade-runner-2049",
    blackrock = "blackrock-spire",
    ["ungoro-crater"] = "ungoro",
    ["un'goro"] = "ungoro",
    ["un'goro-crater"] = "ungoro",
    crater = "ungoro",
    hearthstone = "hearthstone-inn",
    inn = "hearthstone-inn",
    hearth = "hearthstone-inn",
    solarized = "solarized-light",
    ["sol-light"] = "solarized-light",
}
local DEFAULT_THEME = "midnight"

local function parseHex(value, defaultAlpha)
    local text = tostring(value or ""):gsub("^#", ""):lower()
    if #text ~= 6 and #text ~= 8 then
        return nil, "expected #rrggbb or #rrggbbaa"
    end
    if not text:match("^[0-9a-f]+$") then
        return nil, "expected hex digits"
    end
    local color = {
        tonumber(text:sub(1, 2), 16) / 255,
        tonumber(text:sub(3, 4), 16) / 255,
        tonumber(text:sub(5, 6), 16) / 255,
        #text == 8 and tonumber(text:sub(7, 8), 16) / 255 or (defaultAlpha or 1),
    }
    return color
end

local PALETTES = ns.ThemePalettes

local EDITABLE_SLOTS = {
    "bg",
    "panelBg",
    "titleBg",
    "statusBg",
    "border",
    "text",
    "dim",
    "selectedText",
    "gold",
    "red",
    "green",
    "purple",
    "blue",
    "blockerBg",
    "tabActiveBg",
    "tabInactiveBg",
    "rowStripe1",
    "rowStripe2",
    "cursorFill",
    "cursorBar",
    "cursorOutline",
    "visualFill",
    "visualBar",
    "progressBg",
    "progressFill",
    "quality0",
    "quality1",
    "quality2",
    "quality3",
    "quality4",
    "quality5",
    "quality6",
    "quality7",
}
local SLOT_SET = {}
for _, slot in ipairs(EDITABLE_SLOTS) do
    SLOT_SET[slot] = true
end

local currentName = DEFAULT_THEME
local active = {}

local function copyColor(target, source)
    target[1] = source[1]
    target[2] = source[2]
    target[3] = source[3]
    target[4] = source[4]
end

local function copyPalette(source)
    local result = {}
    for key, value in pairs(source) do
        if key == "quality" then
            result.quality = {}
            for index, color in pairs(value) do
                result.quality[index] = { color[1], color[2], color[3], color[4] }
            end
        else
            result[key] = { value[1], value[2], value[3], value[4] }
        end
    end
    return result
end

local function toHex(color, includeAlpha)
    local function byte(value)
        local number = math.max(0, math.min(255, math.floor((tonumber(value) or 0) * 255 + 0.5)))
        return string.format("%02x", number)
    end
    local text = "#" .. byte(color[1]) .. byte(color[2]) .. byte(color[3])
    if includeAlpha then
        text = text .. byte(color[4] or 1)
    end
    return text
end

local function resolveName(name)
    name = ns.Compat.Trim(tostring(name or ""):lower())
    name = name:gsub("%s+", "-")
    return ALIASES[name] or name
end

local function customStore()
    if not ns.db then
        return {}
    end
    ns.db.customThemes = ns.db.customThemes or {}
    return ns.db.customThemes
end

local function getCustom(name)
    name = resolveName(name)
    local def = customStore()[name]
    if type(def) == "table" then
        return def
    end
    return nil
end

local function normalizeSlot(slot)
    slot = tostring(slot or "")
    if SLOT_SET[slot] then
        return slot
    end
    if slot:match("^quality[0-7]$") then
        return slot
    end
    return nil
end

local function colorForSlot(palette, slot)
    local quality = slot:match("^quality([0-7])$")
    if quality then
        return palette.quality and palette.quality[tonumber(quality)]
    end
    return palette[slot]
end

function Theme:ColorForSlot(palette, slot)
    return colorForSlot(palette or {}, slot or "")
end

local getPalette
local function buildCustomPalette(name, seen)
    seen = seen or {}
    if seen[name] then
        return copyPalette(PALETTES[DEFAULT_THEME])
    end
    seen[name] = true
    local def = getCustom(name)
    if not def then
        return copyPalette(PALETTES[DEFAULT_THEME])
    end
    local base = getPalette(def.base or DEFAULT_THEME, seen)
    local result = copyPalette(base)
    for slot, hexValue in pairs(def.colors or {}) do
        local normalized = normalizeSlot(slot)
        if normalized then
            local current = colorForSlot(result, normalized)
            local color = parseHex(hexValue, current and current[4] or 1)
            if color then
                local quality = normalized:match("^quality([0-7])$")
                if quality then
                    result.quality = result.quality or {}
                    result.quality[tonumber(quality)] = color
                else
                    result[normalized] = color
                end
            end
        end
    end
    return result
end

getPalette = function(name, seen)
    name = resolveName(name)
    if PALETTES[name] then
        return PALETTES[name]
    end
    if getCustom(name) then
        return buildCustomPalette(name, seen)
    end
    return PALETTES[DEFAULT_THEME]
end

local function loadPalette(name)
    local source = getPalette(name)
    if source.quality then
        active.quality = active.quality or {}
        for index, color in pairs(source.quality) do
            active.quality[index] = active.quality[index] or {}
            copyColor(active.quality[index], color)
        end
    else
        active.quality = {}
    end
    for key, value in pairs(source) do
        if key ~= "quality" then
            active[key] = active[key] or {}
            copyColor(active[key], value)
        end
    end
    return active
end

loadPalette(currentName)

function Theme:GetNames()
    local names = {}
    for _, name in ipairs(THEME_ORDER) do
        names[#names + 1] = name
    end
    local customNames = {}
    for name in pairs(customStore()) do
        if not PALETTES[name] then
            customNames[#customNames + 1] = name
        end
    end
    table.sort(customNames)
    for _, name in ipairs(customNames) do
        names[#names + 1] = name
    end
    return names
end

function Theme:GetDisplayName(name)
    name = resolveName(name)
    if DISPLAY_NAMES[name] then
        return DISPLAY_NAMES[name]
    end
    local def = getCustom(name)
    if def and type(def.name) == "string" and def.name ~= "" then
        return def.name
    end
    return tostring(name)
end

function Theme:GetPalette(name)
    return getPalette(name)
end

function Theme:IsValid(name)
    name = resolveName(name)
    return PALETTES[name] ~= nil or getCustom(name) ~= nil
end

function Theme:IsBuiltin(name)
    name = resolveName(name)
    return PALETTES[name] ~= nil
end

function Theme:GetEditableSlots()
    return EDITABLE_SLOTS
end

function Theme:GetSlotInfo(name, slot)
    slot = normalizeSlot(slot)
    if not slot then
        return nil
    end
    name = resolveName(name)
    local palette = getPalette(name)
    local color = colorForSlot(palette, slot)
    if not color then
        return nil
    end
    local def = getCustom(name)
    local overridden = def and def.colors and def.colors[slot] ~= nil
    return toHex(color, (color[4] or 1) < 0.999), overridden and true or false
end

function Theme:CreateCustom(name, baseName)
    local original = ns.Compat.Trim(name)
    name = original:lower()
    if name == "" or not name:match("^[%a][%w_-]*$") then
        return false, "Theme name must start with a letter and use letters, digits, _ or -."
    end
    if PALETTES[name] then
        return false, "Cannot overwrite built-in theme: " .. name
    end
    local store = customStore()
    if store[name] then
        return false, "Custom theme already exists: " .. name
    end
    baseName = resolveName(baseName or currentName)
    if not (PALETTES[baseName] or getCustom(baseName)) then
        return false, "Unknown base theme: " .. tostring(baseName)
    end
    store[name] = { name = original, base = baseName, colors = {} }
    return true, name
end

function Theme:SetCustomColor(name, slot, value)
    name = resolveName(name)
    local def = getCustom(name)
    if not def then
        return false, "Not a custom theme: " .. tostring(name)
    end
    slot = normalizeSlot(slot)
    if not slot then
        return false, "Unknown color slot: " .. tostring(slot)
    end
    local palette = getPalette(name)
    local current = colorForSlot(palette, slot)
    local color = parseHex(value, current and current[4] or 1)
    if not color then
        return false, "Invalid color '" .. tostring(value) .. "': expected #rrggbb or #rrggbbaa"
    end
    def.colors = def.colors or {}
    def.colors[slot] = toHex(color, true)
    if currentName == name then
        loadPalette(name)
        if ns.UI and type(ns.UI.ApplyTheme) == "function" then
            ns.UI:ApplyTheme()
        end
    end
    return true, def.colors[slot]
end

function Theme:ResetCustomColor(name, slot)
    name = resolveName(name)
    local def = getCustom(name)
    if not def then
        return false, "Not a custom theme: " .. tostring(name)
    end
    slot = normalizeSlot(slot)
    if not slot then
        return false, "Unknown color slot: " .. tostring(slot)
    end
    if def.colors then
        def.colors[slot] = nil
    end
    if currentName == name then
        loadPalette(name)
        if ns.UI and type(ns.UI.ApplyTheme) == "function" then
            ns.UI:ApplyTheme()
        end
    end
    return true
end

function Theme:DeleteCustom(name)
    name = resolveName(name)
    if PALETTES[name] then
        return false, "Cannot delete built-in theme: " .. name
    end
    local store = customStore()
    if not store[name] then
        return false, "Unknown custom theme: " .. name
    end
    store[name] = nil
    if currentName == name then
        self:Set(DEFAULT_THEME, true)
    elseif ns.UI and type(ns.UI.ApplyTheme) == "function" then
        ns.UI:ApplyTheme()
    end
    return true
end

function Theme:Name()
    return currentName
end

function Theme:Current()
    return active
end

function Theme:Init()
    local saved = ns.db and ns.db.theme
    if saved then
        local normalized = tostring(saved):lower()
        if normalized == "capuchin" then
            normalized = "espresso"
        end
        local resolved = resolveName(normalized)
        if PALETTES[resolved] or getCustom(resolved) then
            self:Set(resolved, false, true)
            if ns.db and ns.db.theme == saved and saved ~= resolved then
                ns.db.theme = resolved
            end
            return
        end
    end
    self:Set(DEFAULT_THEME, false, true)
end

function Theme:Set(name, persist, preview)
    name = resolveName(name)
    if not (PALETTES[name] or getCustom(name)) then
        return false, "Unknown theme: " .. tostring(name)
    end
    local previousName = currentName
    currentName = name
    loadPalette(name)
    if persist ~= false and ns.db then
        ns.db.theme = name
    end
    if ns.UI and type(ns.UI.ApplyTheme) == "function" then
        ns.UI:ApplyTheme()
    end
    if not preview and ns.UI and type(ns.UI.PlayThemeGag) == "function" then
        ns.UI:PlayThemeGag(name)
    end
    if previousName ~= name and ns.Plugins and type(ns.Plugins.Emit) == "function" then
        pcall(ns.Plugins.Emit, ns.Plugins, "theme_changed", { name = name, preview = preview == true })
    end
    return true
end
