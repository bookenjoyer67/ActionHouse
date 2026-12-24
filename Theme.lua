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

local function hex(value, alpha)
    local color = parseHex(value, alpha)
    if color then
        return color
    end
    return { 0, 0, 0, alpha or 1 }
end

local PALETTES = {
    midnight = {
        bg = { 0.025, 0.025, 0.03, 0.97 },
        panelBg = { 0.03, 0.03, 0.035, 0.985 },
        titleBg = { 0.05, 0.05, 0.06, 0.95 },
        statusBg = { 0.05, 0.05, 0.06, 0.95 },
        border = { 0.55, 0.42, 0.12, 1 },
        text = { 0.88, 0.88, 0.88 },
        dim = { 0.62, 0.62, 0.62 },
        selectedText = { 1.0, 0.98, 0.9 },
        gold = { 1.0, 0.82, 0.2 },
        red = { 1.0, 0.35, 0.35 },
        green = { 0.4, 1.0, 0.4 },
        purple = { 0.75, 0.55, 1.0 },
        blue = { 0.4, 0.65, 1.0 },
        blockerBg = { 0, 0, 0, 0.48 },
        tabActiveBg = { 0.2, 0.15, 0.05, 0.95 },
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = { 0.06, 0.06, 0.07, 0.9 },
        rowStripe2 = { 0.10, 0.10, 0.12, 0.9 },
        cursorFill = { 0.8, 0.62, 0.18, 0.36 },
        cursorBar = { 1.0, 0.86, 0.3, 1 },
        cursorOutline = { 1.0, 0.86, 0.3, 0.95 },
        visualFill = { 0.2, 0.36, 0.65, 0.46 },
        visualBar = { 0.35, 0.65, 1.0, 1 },
        progressBg = { 0.12, 0.12, 0.14, 1 },
        progressFill = { 0.95, 0.82, 0.35, 1 },
    },
    parchment = {
        bg = { 0.92, 0.87, 0.75, 0.97 },
        panelBg = { 0.95, 0.9, 0.8, 0.985 },
        titleBg = { 0.82, 0.74, 0.58, 0.98 },
        statusBg = { 0.82, 0.74, 0.58, 0.98 },
        border = { 0.45, 0.3, 0.12, 1 },
        text = { 0.18, 0.13, 0.08 },
        dim = { 0.32, 0.26, 0.18 },
        selectedText = { 0.12, 0.08, 0.04 },
        gold = { 0.55, 0.32, 0.02 },
        red = { 0.65, 0.06, 0.05 },
        green = { 0.08, 0.4, 0.1 },
        purple = { 0.42, 0.16, 0.55 },
        blue = { 0.1, 0.3, 0.6 },
        blockerBg = { 0, 0, 0, 0.35 },
        tabActiveBg = { 0.72, 0.56, 0.28, 0.9 },
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = { 0.88, 0.82, 0.68, 0.9 },
        rowStripe2 = { 0.92, 0.87, 0.75, 0.9 },
        cursorFill = { 0.95, 0.68, 0.12, 0.65 },
        cursorBar = { 0.45, 0.23, 0.0, 1 },
        cursorOutline = { 0.35, 0.18, 0.0, 1 },
        visualFill = { 0.18, 0.4, 0.75, 0.42 },
        visualBar = { 0.1, 0.3, 0.7, 1 },
        progressBg = { 0.75, 0.68, 0.55, 1 },
        progressFill = { 0.55, 0.32, 0.02, 1 },
        quality = {
            { 0.35, 0.35, 0.35 },
            { 0.2, 0.2, 0.2 },
            { 0.05, 0.4, 0.05 },
            { 0.05, 0.25, 0.65 },
            { 0.4, 0.1, 0.55 },
            { 0.7, 0.35, 0.0 },
            { 0.55, 0.45, 0.1 },
            { 0.55, 0.45, 0.1 },
        },
    },
    highcontrast = {
        bg = { 0.0, 0.0, 0.0, 0.98 },
        panelBg = { 0.02, 0.02, 0.02, 0.99 },
        titleBg = { 0.06, 0.06, 0.06, 1 },
        statusBg = { 0.06, 0.06, 0.06, 1 },
        border = { 1.0, 1.0, 1.0, 1 },
        text = { 1.0, 1.0, 1.0 },
        dim = { 0.75, 0.75, 0.75 },
        selectedText = { 1.0, 1.0, 1.0 },
        gold = { 1.0, 1.0, 0.0 },
        red = { 1.0, 0.25, 0.25 },
        green = { 0.2, 1.0, 0.2 },
        purple = { 1.0, 0.4, 1.0 },
        blue = { 0.2, 0.9, 1.0 },
        blockerBg = { 0, 0, 0, 0.62 },
        tabActiveBg = { 1.0, 1.0, 0.0, 0.35 },
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = { 0.02, 0.02, 0.02, 0.95 },
        rowStripe2 = { 0.1, 0.1, 0.1, 0.95 },
        cursorFill = { 1.0, 1.0, 0.0, 0.42 },
        cursorBar = { 1.0, 1.0, 0.0, 1 },
        cursorOutline = { 1.0, 1.0, 1.0, 1 },
        visualFill = { 0.2, 0.9, 1.0, 0.42 },
        visualBar = { 0.2, 0.9, 1.0, 1 },
        progressBg = { 0.25, 0.25, 0.25, 1 },
        progressFill = { 1.0, 1.0, 0.0, 1 },
    },
    nord = {
        bg = { 0.11, 0.13, 0.16, 0.97 },
        panelBg = { 0.13, 0.16, 0.2, 0.985 },
        titleBg = { 0.16, 0.19, 0.24, 0.98 },
        statusBg = { 0.16, 0.19, 0.24, 0.98 },
        border = { 0.53, 0.64, 0.74, 1 },
        text = { 0.86, 0.87, 0.84 },
        dim = { 0.65, 0.7, 0.78 },
        selectedText = { 0.98, 0.98, 0.96 },
        gold = { 0.92, 0.8, 0.55 },
        red = { 0.75, 0.35, 0.38 },
        green = { 0.64, 0.75, 0.55 },
        purple = { 0.71, 0.61, 0.82 },
        blue = { 0.53, 0.75, 0.82 },
        blockerBg = { 0, 0, 0, 0.45 },
        tabActiveBg = { 0.3, 0.38, 0.47, 0.9 },
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = { 0.13, 0.16, 0.2, 0.9 },
        rowStripe2 = { 0.16, 0.19, 0.24, 0.9 },
        cursorFill = { 0.53, 0.75, 0.82, 0.32 },
        cursorBar = { 0.92, 0.8, 0.55, 1 },
        cursorOutline = { 0.92, 0.8, 0.55, 0.95 },
        visualFill = { 0.68, 0.28, 0.82, 0.5 },
        visualBar = { 0.82, 0.45, 1.0, 1 },
        progressBg = { 0.19, 0.22, 0.27, 1 },
        progressFill = { 0.53, 0.75, 0.82, 1 },
    },
    espresso = {
        bg = { 0.12, 0.09, 0.07, 0.97 },
        panelBg = { 0.15, 0.11, 0.08, 0.985 },
        titleBg = { 0.2, 0.14, 0.1, 0.98 },
        statusBg = { 0.2, 0.14, 0.1, 0.98 },
        border = { 0.66, 0.48, 0.28, 1 },
        text = { 0.94, 0.88, 0.78 },
        dim = { 0.72, 0.63, 0.53 },
        selectedText = { 1.0, 0.97, 0.9 },
        gold = { 1.0, 0.72, 0.32 },
        red = { 1.0, 0.38, 0.32 },
        green = { 0.55, 0.85, 0.48 },
        purple = { 0.82, 0.62, 0.9 },
        blue = { 0.42, 0.7, 0.78 },
        blockerBg = { 0.05, 0.03, 0.02, 0.55 },
        tabActiveBg = { 0.42, 0.28, 0.15, 0.95 },
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = { 0.14, 0.1, 0.08, 0.9 },
        rowStripe2 = { 0.18, 0.13, 0.1, 0.9 },
        cursorFill = { 0.85, 0.52, 0.18, 0.4 },
        cursorBar = { 1.0, 0.72, 0.32, 1 },
        cursorOutline = { 1.0, 0.85, 0.55, 0.95 },
        visualFill = { 0.22, 0.48, 0.56, 0.46 },
        visualBar = { 0.35, 0.78, 0.88, 1 },
        progressBg = { 0.24, 0.18, 0.13, 1 },
        progressFill = { 1.0, 0.72, 0.32, 1 },
    },
    ["catppuccin-mocha"] = {
        bg = hex("#11111b", 0.97),
        panelBg = hex("#1e1e2e", 0.985),
        titleBg = hex("#181825", 0.98),
        statusBg = hex("#181825", 0.98),
        border = hex("#45475a"),
        text = hex("#cdd6f4"),
        dim = hex("#a0a6c0"),
        selectedText = hex("#ffffff"),
        gold = hex("#f9e2af"),
        red = hex("#f38ba8"),
        green = hex("#a6e3a1"),
        purple = hex("#cba6f7"),
        blue = hex("#89b4fa"),
        blockerBg = hex("#11111b", 0.55),
        tabActiveBg = hex("#313244", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1e1e2e", 0.9),
        rowStripe2 = hex("#24243a", 0.9),
        cursorFill = hex("#fab387", 0.32),
        cursorBar = hex("#fab387"),
        cursorOutline = hex("#fab387", 0.95),
        visualFill = hex("#89b4fa", 0.42),
        visualBar = hex("#89b4fa"),
        progressBg = hex("#313244"),
        progressFill = hex("#94e2d5"),
        quality = {
            hex("#6c7086"),
            hex("#a6adc8"),
            hex("#a6e3a1"),
            hex("#89b4fa"),
            hex("#cba6f7"),
            hex("#f9e2af"),
            hex("#fab387"),
            hex("#fab387"),
        },
    },
    ["catppuccin-macchiato"] = {
        bg = hex("#181926", 0.97),
        panelBg = hex("#24273a", 0.985),
        titleBg = hex("#1e2030", 0.98),
        statusBg = hex("#1e2030", 0.98),
        border = hex("#494d64"),
        text = hex("#cad3f5"),
        dim = hex("#9da5c7"),
        selectedText = hex("#ffffff"),
        gold = hex("#eed49f"),
        red = hex("#ed8796"),
        green = hex("#a6da95"),
        purple = hex("#c6a0f6"),
        blue = hex("#8aadf4"),
        blockerBg = hex("#181926", 0.55),
        tabActiveBg = hex("#363a4f", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#24273a", 0.9),
        rowStripe2 = hex("#2b2e43", 0.9),
        cursorFill = hex("#f5a97f", 0.32),
        cursorBar = hex("#f5a97f"),
        cursorOutline = hex("#f5a97f", 0.95),
        visualFill = hex("#8aadf4", 0.42),
        visualBar = hex("#8aadf4"),
        progressBg = hex("#363a4f"),
        progressFill = hex("#8bd5ca"),
        quality = {
            hex("#6e738d"),
            hex("#a5adcb"),
            hex("#a6da95"),
            hex("#8aadf4"),
            hex("#c6a0f6"),
            hex("#eed49f"),
            hex("#f5a97f"),
            hex("#f5a97f"),
        },
    },
    ["catppuccin-frappe"] = {
        bg = hex("#232634", 0.97),
        panelBg = hex("#303446", 0.985),
        titleBg = hex("#292c3c", 0.98),
        statusBg = hex("#292c3c", 0.98),
        border = hex("#51576d"),
        text = hex("#c6d0f5"),
        dim = hex("#a5adce"),
        selectedText = hex("#ffffff"),
        gold = hex("#e5c890"),
        red = hex("#e78284"),
        green = hex("#a6d189"),
        purple = hex("#ca9ee6"),
        blue = hex("#8caaee"),
        blockerBg = hex("#232634", 0.55),
        tabActiveBg = hex("#414559", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#303446", 0.9),
        rowStripe2 = hex("#363a4f", 0.9),
        cursorFill = hex("#ef9f76", 0.32),
        cursorBar = hex("#ef9f76"),
        cursorOutline = hex("#ef9f76", 0.95),
        visualFill = hex("#8caaee", 0.42),
        visualBar = hex("#8caaee"),
        progressBg = hex("#414559"),
        progressFill = hex("#81c8be"),
        quality = {
            hex("#737994"),
            hex("#a5adce"),
            hex("#a6d189"),
            hex("#8caaee"),
            hex("#ca9ee6"),
            hex("#e5c890"),
            hex("#ef9f76"),
            hex("#ef9f76"),
        },
    },
    ["catppuccin-latte"] = {
        bg = hex("#dce0e8", 0.97),
        panelBg = hex("#eff1f5", 0.985),
        titleBg = hex("#e6e9ef", 0.98),
        statusBg = hex("#e6e9ef", 0.98),
        border = hex("#bcc0cc"),
        text = hex("#4c4f69"),
        dim = hex("#5c5f77"),
        selectedText = { 0.16, 0.15, 0.22 },
        gold = hex("#df8e1d"),
        red = hex("#d20f39"),
        green = hex("#40a02b"),
        purple = hex("#8839ef"),
        blue = hex("#1e66f5"),
        blockerBg = hex("#4c4f69", 0.35),
        tabActiveBg = hex("#ccd0da", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#eff1f5", 0.95),
        rowStripe2 = hex("#e6e9ef", 0.95),
        cursorFill = hex("#fe640b", 0.32),
        cursorBar = hex("#fe640b"),
        cursorOutline = hex("#fe640b", 0.95),
        visualFill = hex("#1e66f5", 0.36),
        visualBar = hex("#1e66f5"),
        progressBg = hex("#ccd0da"),
        progressFill = hex("#179299"),
        quality = {
            hex("#7c7f93"),
            hex("#5c5f77"),
            hex("#40a02b"),
            hex("#1e66f5"),
            hex("#8839ef"),
            hex("#df8e1d"),
            hex("#fe640b"),
            hex("#fe640b"),
        },
    },
    dracula = {
        bg = hex("#282a36", 0.97),
        panelBg = hex("#282a36", 0.985),
        titleBg = hex("#21222c", 0.98),
        statusBg = hex("#21222c", 0.98),
        border = hex("#6272a4"),
        text = hex("#f8f8f2"),
        dim = hex("#b8bcd4"),
        selectedText = hex("#ffffff"),
        gold = hex("#f1fa8c"),
        red = hex("#ff5555"),
        green = hex("#50fa7b"),
        purple = hex("#bd93f9"),
        blue = hex("#8be9fd"),
        blockerBg = hex("#191a21", 0.55),
        tabActiveBg = hex("#44475a", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#282a36", 0.9),
        rowStripe2 = hex("#303342", 0.9),
        cursorFill = hex("#ffb86c", 0.32),
        cursorBar = hex("#ffb86c"),
        cursorOutline = hex("#ffb86c", 0.95),
        visualFill = hex("#8be9fd", 0.4),
        visualBar = hex("#8be9fd"),
        progressBg = hex("#44475a"),
        progressFill = hex("#50fa7b"),
        quality = {
            hex("#6272a4"),
            hex("#f8f8f2"),
            hex("#50fa7b"),
            hex("#8be9fd"),
            hex("#bd93f9"),
            hex("#ffb86c"),
            hex("#ff79c6"),
            hex("#ff79c6"),
        },
    },
    ["gruvbox-dark"] = {
        bg = hex("#1d2021", 0.97),
        panelBg = hex("#282828", 0.985),
        titleBg = hex("#32302f", 0.98),
        statusBg = hex("#32302f", 0.98),
        border = hex("#665c54"),
        text = hex("#ebdbb2"),
        dim = hex("#bdae93"),
        selectedText = hex("#fbf1c7"),
        gold = hex("#fabd2f"),
        red = hex("#fb4934"),
        green = hex("#b8bb26"),
        purple = hex("#d3869b"),
        blue = hex("#83a598"),
        blockerBg = hex("#1d2021", 0.55),
        tabActiveBg = hex("#504945", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#282828", 0.9),
        rowStripe2 = hex("#32302f", 0.9),
        cursorFill = hex("#fe8019", 0.32),
        cursorBar = hex("#fe8019"),
        cursorOutline = hex("#fabd2f", 0.95),
        visualFill = hex("#83a598", 0.42),
        visualBar = hex("#83a598"),
        progressBg = hex("#504945"),
        progressFill = hex("#b8bb26"),
        quality = {
            hex("#928374"),
            hex("#ebdbb2"),
            hex("#b8bb26"),
            hex("#83a598"),
            hex("#d3869b"),
            hex("#fabd2f"),
            hex("#fe8019"),
            hex("#fe8019"),
        },
    },
    ["tokyo-night"] = {
        bg = hex("#1a1b26", 0.97),
        panelBg = hex("#1f2335", 0.985),
        titleBg = hex("#16161e", 0.98),
        statusBg = hex("#16161e", 0.98),
        border = hex("#3b4261"),
        text = hex("#c0caf5"),
        dim = hex("#a9b1d6"),
        selectedText = hex("#ffffff"),
        gold = hex("#e0af68"),
        red = hex("#f7768e"),
        green = hex("#9ece6a"),
        purple = hex("#bb9af7"),
        blue = hex("#7aa2f7"),
        blockerBg = hex("#16161e", 0.55),
        tabActiveBg = hex("#292e42", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1f2335", 0.9),
        rowStripe2 = hex("#24283b", 0.9),
        cursorFill = hex("#ff9e64", 0.32),
        cursorBar = hex("#ff9e64"),
        cursorOutline = hex("#ff9e64", 0.95),
        visualFill = hex("#7aa2f7", 0.42),
        visualBar = hex("#7aa2f7"),
        progressBg = hex("#292e42"),
        progressFill = hex("#7dcfff"),
        quality = {
            hex("#565f89"),
            hex("#c0caf5"),
            hex("#9ece6a"),
            hex("#7aa2f7"),
            hex("#bb9af7"),
            hex("#e0af68"),
            hex("#ff9e64"),
            hex("#ff9e64"),
        },
    },
    ["rose-pine"] = {
        bg = hex("#191724", 0.97),
        panelBg = hex("#1f1d2e", 0.985),
        titleBg = hex("#26233a", 0.98),
        statusBg = hex("#26233a", 0.98),
        border = hex("#403d52"),
        text = hex("#e0def4"),
        dim = hex("#b0abc9"),
        selectedText = hex("#ffffff"),
        gold = hex("#f6c177"),
        red = hex("#eb6f92"),
        green = hex("#9ccfd8"),
        purple = hex("#c4a7e7"),
        blue = hex("#9ccfd8"),
        blockerBg = hex("#191724", 0.55),
        tabActiveBg = hex("#403d52", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1f1d2e", 0.9),
        rowStripe2 = hex("#26233a", 0.9),
        cursorFill = hex("#f6c177", 0.28),
        cursorBar = hex("#f6c177"),
        cursorOutline = hex("#f6c177", 0.95),
        visualFill = hex("#9ccfd8", 0.4),
        visualBar = hex("#9ccfd8"),
        progressBg = hex("#403d52"),
        progressFill = hex("#9ccfd8"),
        quality = {
            hex("#6e6a86"),
            hex("#e0def4"),
            hex("#88d4a0"),
            hex("#7aa2f7"),
            hex("#c4a7e7"),
            hex("#f6c177"),
            hex("#ebbcba"),
            hex("#ebbcba"),
        },
    },
    stormwind = {
        bg = hex("#0b1626", 0.97),
        panelBg = hex("#112238", 0.985),
        titleBg = hex("#0a1626", 0.98),
        statusBg = hex("#0a1626", 0.98),
        border = hex("#d8b24a"),
        text = hex("#ede5d1"),
        dim = hex("#b7b6ad"),
        selectedText = hex("#fff8e6"),
        gold = hex("#e9c45c"),
        red = hex("#ff7a70"),
        green = hex("#7bd88f"),
        purple = hex("#c39be8"),
        blue = hex("#6fb6ff"),
        blockerBg = hex("#050b14", 0.58),
        tabActiveBg = hex("#234a78", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#112238", 0.9),
        rowStripe2 = hex("#172b45", 0.9),
        cursorFill = hex("#e9c45c", 0.32),
        cursorBar = hex("#f2d477"),
        cursorOutline = hex("#ffe8a3", 0.95),
        visualFill = hex("#3c8bd9", 0.42),
        visualBar = hex("#63a9ef"),
        progressBg = hex("#1b314e"),
        progressFill = hex("#e9c45c"),
    },
    orgrimmar = {
        bg = hex("#130d0a", 0.97),
        panelBg = hex("#1f1410", 0.985),
        titleBg = hex("#26160f", 0.98),
        statusBg = hex("#26160f", 0.98),
        border = hex("#8a5a35"),
        text = hex("#eedcc0"),
        dim = hex("#bca68c"),
        selectedText = hex("#fff3dd"),
        gold = hex("#f08a2e"),
        red = hex("#ff6652"),
        green = hex("#9fbf63"),
        purple = hex("#c092c9"),
        blue = hex("#7ca6bf"),
        blockerBg = hex("#080504", 0.58),
        tabActiveBg = hex("#5b2417", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1f1410", 0.9),
        rowStripe2 = hex("#291811", 0.9),
        cursorFill = hex("#f08a2e", 0.34),
        cursorBar = hex("#ff9f43"),
        cursorOutline = hex("#ffd08a", 0.95),
        visualFill = hex("#b03a2e", 0.5),
        visualBar = hex("#ff6b57"),
        progressBg = hex("#352017"),
        progressFill = hex("#f08a2e"),
    },
    moonglade = {
        bg = hex("#100f20", 0.97),
        panelBg = hex("#19172c", 0.985),
        titleBg = hex("#151326", 0.98),
        statusBg = hex("#151326", 0.98),
        border = hex("#7f88b8"),
        text = hex("#e6e4f2"),
        dim = hex("#b0b0ca"),
        selectedText = hex("#ffffff"),
        gold = hex("#b9c9ff"),
        red = hex("#ee7d99"),
        green = hex("#7ed6a5"),
        purple = hex("#c7a2f2"),
        blue = hex("#72c7e8"),
        blockerBg = hex("#080714", 0.58),
        tabActiveBg = hex("#353063", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#19172c", 0.9),
        rowStripe2 = hex("#211e38", 0.9),
        cursorFill = hex("#b9c9ff", 0.28),
        cursorBar = hex("#d7e1ff"),
        cursorOutline = hex("#f0f4ff", 0.95),
        visualFill = hex("#4cbfa0", 0.42),
        visualBar = hex("#6fdcc0"),
        progressBg = hex("#2a2747"),
        progressFill = hex("#8fe0c0"),
    },
    icecrown = {
        bg = hex("#091721", 0.97),
        panelBg = hex("#102432", 0.985),
        titleBg = hex("#0e202c", 0.98),
        statusBg = hex("#0e202c", 0.98),
        border = hex("#5c8fa8"),
        text = hex("#e2f0f5"),
        dim = hex("#a6c2cf"),
        selectedText = hex("#ffffff"),
        gold = hex("#7fe3ff"),
        red = hex("#ff7b82"),
        green = hex("#7edba4"),
        purple = hex("#b99bea"),
        blue = hex("#7db9ff"),
        blockerBg = hex("#040b10", 0.58),
        tabActiveBg = hex("#1b4359", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#102432", 0.9),
        rowStripe2 = hex("#152e40", 0.9),
        cursorFill = hex("#7fe3ff", 0.3),
        cursorBar = hex("#a9efff"),
        cursorOutline = hex("#e0fbff", 0.95),
        visualFill = hex("#7a63d9", 0.5),
        visualBar = hex("#b49aff"),
        progressBg = hex("#1a3648"),
        progressFill = hex("#7fe3ff"),
    },
    fel = {
        bg = hex("#080b06", 0.97),
        panelBg = hex("#10160b", 0.985),
        titleBg = hex("#0c1208", 0.98),
        statusBg = hex("#0c1208", 0.98),
        border = hex("#4e7a2c"),
        text = hex("#d7e6bf"),
        dim = hex("#9bb27f"),
        selectedText = hex("#f4ffe3"),
        gold = hex("#8cff3f"),
        red = hex("#ff6d5c"),
        green = hex("#85f05a"),
        purple = hex("#b27cff"),
        blue = hex("#64b5cf"),
        blockerBg = hex("#030502", 0.62),
        tabActiveBg = hex("#243b16", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#10160b", 0.9),
        rowStripe2 = hex("#151e10", 0.9),
        cursorFill = hex("#8cff3f", 0.3),
        cursorBar = hex("#a8ff66"),
        cursorOutline = hex("#d6ffad", 0.95),
        visualFill = hex("#8f52e8", 0.5),
        visualBar = hex("#bf8bff"),
        progressBg = hex("#1a2513"),
        progressFill = hex("#8cff3f"),
    },
    ["molten-core"] = {
        bg = hex("#120c0a", 0.97),
        panelBg = hex("#1d1310", 0.985),
        titleBg = hex("#241512", 0.98),
        statusBg = hex("#241512", 0.98),
        border = hex("#7a4030"),
        text = hex("#f0dfd0"),
        dim = hex("#bda294"),
        selectedText = hex("#fff4e8"),
        gold = hex("#ff9b3d"),
        red = hex("#ff5a3c"),
        green = hex("#95b86a"),
        purple = hex("#c18ec4"),
        blue = hex("#7fa6be"),
        blockerBg = hex("#060302", 0.6),
        tabActiveBg = hex("#4b1d14", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1d1310", 0.9),
        rowStripe2 = hex("#281813", 0.9),
        cursorFill = hex("#ff7a2f", 0.36),
        cursorBar = hex("#ff9b4a"),
        cursorOutline = hex("#ffc58a", 0.95),
        visualFill = hex("#c92f1e", 0.5),
        visualBar = hex("#ff5e45"),
        progressBg = hex("#301c16"),
        progressFill = hex("#ff8a3d"),
    },
    ["flash-bang"] = {
        bg = hex("#ffffff", 0.99),
        panelBg = hex("#ffffff", 0.995),
        titleBg = hex("#fffbd6", 0.985),
        statusBg = hex("#fffbd6", 0.985),
        border = hex("#f2c800"),
        text = hex("#0b0b08"),
        dim = hex("#4a4636"),
        selectedText = hex("#0a0906"),
        gold = hex("#7a5a00"),
        red = hex("#b31919"),
        green = hex("#176b22"),
        purple = hex("#6b2a9e"),
        blue = hex("#0b4fa3"),
        blockerBg = hex("#000000", 0.28),
        tabActiveBg = hex("#fff176", 0.99),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#ffffff", 0.98),
        rowStripe2 = hex("#fffde7", 0.98),
        cursorFill = hex("#ffe600", 0.68),
        cursorBar = hex("#a47c00"),
        cursorOutline = hex("#7a5d00", 0.95),
        visualFill = hex("#35c8ff", 0.48),
        visualBar = hex("#0085cf"),
        progressBg = hex("#f2ecc9"),
        progressFill = hex("#b38600"),
        quality = {
            hex("#5c5c5c"),
            hex("#1d1d1d"),
            hex("#0b7a20"),
            hex("#0b4fa3"),
            hex("#7a1fa8"),
            hex("#a85a00"),
            hex("#8a6700"),
            hex("#8a6700"),
        },
    },
    sap = {
        bg = hex("#050704", 0.98),
        panelBg = hex("#0a0f07", 0.99),
        titleBg = hex("#0c1208", 0.985),
        statusBg = hex("#0c1208", 0.985),
        border = hex("#44521f"),
        text = hex("#cbd1ab"),
        dim = hex("#8f986d"),
        selectedText = hex("#eef0d8"),
        gold = hex("#cfc044"),
        red = hex("#da7060"),
        green = hex("#93be52"),
        purple = hex("#aa8ac9"),
        blue = hex("#6d9ca7"),
        blockerBg = hex("#020301", 0.72),
        tabActiveBg = hex("#252f12", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#0a0f07", 0.95),
        rowStripe2 = hex("#0f150a", 0.95),
        cursorFill = hex("#cfc044", 0.28),
        cursorBar = hex("#d9cb50"),
        cursorOutline = hex("#e9df86", 0.95),
        visualFill = hex("#5f8a32", 0.42),
        visualBar = hex("#83b34f"),
        progressBg = hex("#171e0d"),
        progressFill = hex("#bfb141"),
        quality = {
            hex("#6e7564"),
            hex("#b6bc9f"),
            hex("#7dad55"),
            hex("#6293b0"),
            hex("#9873b5"),
            hex("#b69243"),
            hex("#a59c5e"),
            hex("#a59c5e"),
        },
    },
    ["literally-me"] = {
        bg = hex("#090a0e", 0.97),
        panelBg = hex("#12141b", 0.985),
        titleBg = hex("#0e1016", 0.98),
        statusBg = hex("#0e1016", 0.98),
        border = hex("#3a4d58"),
        text = hex("#f3eee5"),
        dim = hex("#abb1bc"),
        selectedText = hex("#ffffff"),
        gold = hex("#ff4f87"),
        red = hex("#ff5d63"),
        green = hex("#67d391"),
        purple = hex("#bd97ff"),
        blue = hex("#57cde6"),
        blockerBg = hex("#040508", 0.6),
        tabActiveBg = hex("#35202e", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#12141b", 0.9),
        rowStripe2 = hex("#181b24", 0.9),
        cursorFill = hex("#ff4f87", 0.34),
        cursorBar = hex("#ff6f9e"),
        cursorOutline = hex("#ffa6c3", 0.95),
        visualFill = hex("#37c6e0", 0.38),
        visualBar = hex("#5cdcf2"),
        progressBg = hex("#232733"),
        progressFill = hex("#f4b35c"),
    },
    kenergy = {
        bg = hex("#fff2f8", 0.97),
        panelBg = hex("#ffe9f4", 0.985),
        titleBg = hex("#ffc2de", 0.98),
        statusBg = hex("#ffc2de", 0.98),
        border = hex("#e85fa4"),
        text = hex("#35172f"),
        dim = hex("#6e4865"),
        selectedText = hex("#2b0d20"),
        gold = hex("#a8185e"),
        red = hex("#b3193d"),
        green = hex("#1c7a45"),
        purple = hex("#7b2aa8"),
        blue = hex("#006c9e"),
        blockerBg = hex("#4a1736", 0.35),
        tabActiveBg = hex("#ff8fc7", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#ffe9f4", 0.95),
        rowStripe2 = hex("#ffdced", 0.95),
        cursorFill = hex("#ff4fa3", 0.45),
        cursorBar = hex("#d91678"),
        cursorOutline = hex("#8f0b4d", 0.95),
        visualFill = hex("#25c9dc", 0.42),
        visualBar = hex("#009fb3"),
        progressBg = hex("#ffc2de"),
        progressFill = hex("#c21b75"),
        quality = {
            hex("#5d5d66"),
            hex("#241c24"),
            hex("#147a3a"),
            hex("#0065a8"),
            hex("#7b2aa8"),
            hex("#a84f00"),
            hex("#8f6a00"),
            hex("#8f6a00"),
        },
    },
    ["blade-runner-2049"] = {
        bg = hex("#17120c", 0.97),
        panelBg = hex("#221a12", 0.985),
        titleBg = hex("#1c150f", 0.98),
        statusBg = hex("#1c150f", 0.98),
        border = hex("#7d6849"),
        text = hex("#eadfc8"),
        dim = hex("#b5a78d"),
        selectedText = hex("#fff6e5"),
        gold = hex("#f0a43a"),
        red = hex("#e56a4c"),
        green = hex("#8eaa72"),
        purple = hex("#c58bb0"),
        blue = hex("#5f9ba8"),
        blockerBg = hex("#080604", 0.6),
        tabActiveBg = hex("#4c3320", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#221a12", 0.9),
        rowStripe2 = hex("#2b2016", 0.9),
        cursorFill = hex("#f0a43a", 0.34),
        cursorBar = hex("#ffb95a"),
        cursorOutline = hex("#ffd59b", 0.95),
        visualFill = hex("#3b8f96", 0.46),
        visualBar = hex("#64bcc3"),
        progressBg = hex("#33271b"),
        progressFill = hex("#e38f3f"),
    },
    duskwood = {
        bg = hex("#0b1018", 0.97),
        panelBg = hex("#121a24", 0.985),
        titleBg = hex("#0e1620", 0.98),
        statusBg = hex("#0e1620", 0.98),
        border = hex("#5c4d3c"),
        text = hex("#d7dfdf"),
        dim = hex("#9cabae"),
        selectedText = hex("#f5f4e8"),
        gold = hex("#e0a64a"),
        red = hex("#e46b6b"),
        green = hex("#78c79a"),
        purple = hex("#a993cf"),
        blue = hex("#6fa9c9"),
        blockerBg = hex("#04070c", 0.64),
        tabActiveBg = hex("#2d2a22", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#121a24", 0.9),
        rowStripe2 = hex("#182230", 0.9),
        cursorFill = hex("#e0a64a", 0.3),
        cursorBar = hex("#f0ba66"),
        cursorOutline = hex("#ffe0a8", 0.95),
        visualFill = hex("#4aa889", 0.44),
        visualBar = hex("#72d0b2"),
        progressBg = hex("#1e2a36"),
        progressFill = hex("#e0a64a"),
    },
    ironforge = {
        bg = hex("#101316", 0.97),
        panelBg = hex("#191d21", 0.985),
        titleBg = hex("#15181c", 0.98),
        statusBg = hex("#15181c", 0.98),
        border = hex("#a8834f"),
        text = hex("#e7e2d7"),
        dim = hex("#b0afa8"),
        selectedText = hex("#fffaf0"),
        gold = hex("#e2b566"),
        red = hex("#e66b5a"),
        green = hex("#8cc47d"),
        purple = hex("#b797d6"),
        blue = hex("#67c5e2"),
        blockerBg = hex("#050708", 0.64),
        tabActiveBg = hex("#3a2b1c", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#191d21", 0.9),
        rowStripe2 = hex("#20262c", 0.9),
        cursorFill = hex("#ff8a3a", 0.34),
        cursorBar = hex("#ff9f5a"),
        cursorOutline = hex("#ffd0a6", 0.95),
        visualFill = hex("#3f9fc2", 0.44),
        visualBar = hex("#69cbe8"),
        progressBg = hex("#262c32"),
        progressFill = hex("#e2b566"),
    },
    ["thunder-bluff"] = {
        bg = hex("#f6ead7", 0.97),
        panelBg = hex("#fbf3e5", 0.985),
        titleBg = hex("#e9caa4", 0.98),
        statusBg = hex("#e9caa4", 0.98),
        border = hex("#b87845"),
        text = hex("#3b261a"),
        dim = hex("#6b5140"),
        selectedText = hex("#26140c"),
        gold = hex("#85370f"),
        red = hex("#a32c20"),
        green = hex("#336b35"),
        purple = hex("#6d3d81"),
        blue = hex("#0d627b"),
        blockerBg = hex("#5a3722", 0.35),
        tabActiveBg = hex("#e7b886", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#fbf3e5", 0.95),
        rowStripe2 = hex("#f4e5cf", 0.95),
        cursorFill = hex("#e08a3c", 0.48),
        cursorBar = hex("#a64d1b"),
        cursorOutline = hex("#7d3710", 0.95),
        visualFill = hex("#22b6c4", 0.4),
        visualBar = hex("#007f8f"),
        progressBg = hex("#e9caa4"),
        progressFill = hex("#b05a24"),
        quality = {
            hex("#665d55"),
            hex("#2a1c14"),
            hex("#256b34"),
            hex("#125b8a"),
            hex("#6e2f91"),
            hex("#9c4a00"),
            hex("#7d5a00"),
            hex("#7d5a00"),
        },
    },
    zandalar = {
        bg = hex("#061512", 0.97),
        panelBg = hex("#0b211c", 0.985),
        titleBg = hex("#081b17", 0.98),
        statusBg = hex("#081b17", 0.98),
        border = hex("#8b7330"),
        text = hex("#e3ead2"),
        dim = hex("#a7b796"),
        selectedText = hex("#f7f5df"),
        gold = hex("#d9b24c"),
        red = hex("#e76d5e"),
        green = hex("#72d39a"),
        purple = hex("#b78bdc"),
        blue = hex("#58c9ce"),
        blockerBg = hex("#020908", 0.66),
        tabActiveBg = hex("#1b3b30", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#0b211c", 0.9),
        rowStripe2 = hex("#102a23", 0.9),
        cursorFill = hex("#d9b24c", 0.3),
        cursorBar = hex("#edc964"),
        cursorOutline = hex("#ffe6a1", 0.95),
        visualFill = hex("#2ca9ad", 0.46),
        visualBar = hex("#5ad9dd"),
        progressBg = hex("#15332b"),
        progressFill = hex("#d9b24c"),
    },
    elwynn = {
        bg = hex("#edf2dc", 0.97),
        panelBg = hex("#f7f8ec", 0.985),
        titleBg = hex("#cfdfa8", 0.98),
        statusBg = hex("#cfdfa8", 0.98),
        border = hex("#6f8b4e"),
        text = hex("#1f2d18"),
        dim = hex("#4b5b3d"),
        selectedText = hex("#15210f"),
        gold = hex("#6b540e"),
        red = hex("#9d2e26"),
        green = hex("#226b36"),
        purple = hex("#6f3d8f"),
        blue = hex("#1b5686"),
        blockerBg = hex("#2e3d24", 0.35),
        tabActiveBg = hex("#b9cf8a", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#f7f8ec", 0.95),
        rowStripe2 = hex("#edf3dc", 0.95),
        cursorFill = hex("#d9c94e", 0.52),
        cursorBar = hex("#8c740e"),
        cursorOutline = hex("#5e4c08", 0.95),
        visualFill = hex("#39abc9", 0.4),
        visualBar = hex("#1e7592"),
        progressBg = hex("#cfdfa8"),
        progressFill = hex("#8a6f12"),
        quality = {
            hex("#5d6458"),
            hex("#20261c"),
            hex("#1e6b35"),
            hex("#1a5686"),
            hex("#6e2f8e"),
            hex("#964700"),
            hex("#7d5a00"),
            hex("#7d5a00"),
        },
    },
    dalaran = {
        bg = hex("#120c22", 0.97),
        panelBg = hex("#1b1333", 0.985),
        titleBg = hex("#160f2a", 0.98),
        statusBg = hex("#160f2a", 0.98),
        border = hex("#a4894d"),
        text = hex("#ece5fa"),
        dim = hex("#b5add0"),
        selectedText = hex("#ffffff"),
        gold = hex("#f0c56a"),
        red = hex("#eb7387"),
        green = hex("#7ed6a2"),
        purple = hex("#cf95ff"),
        blue = hex("#67d8ff"),
        blockerBg = hex("#070412", 0.64),
        tabActiveBg = hex("#352159", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1b1333", 0.9),
        rowStripe2 = hex("#231843", 0.9),
        cursorFill = hex("#f0c56a", 0.3),
        cursorBar = hex("#ffd77f"),
        cursorOutline = hex("#ffe9b5", 0.95),
        visualFill = hex("#4c9fe8", 0.45),
        visualBar = hex("#75d8ff"),
        progressBg = hex("#2a1e4c"),
        progressFill = hex("#f0c56a"),
    },
    ["blackrock-spire"] = {
        bg = hex("#0b0b0d", 0.97),
        panelBg = hex("#15151a", 0.985),
        titleBg = hex("#101015", 0.98),
        statusBg = hex("#101015", 0.98),
        border = hex("#6f5b4b"),
        text = hex("#ded9d0"),
        dim = hex("#a9a39b"),
        selectedText = hex("#fff6ee"),
        gold = hex("#d8b56a"),
        red = hex("#e85a4f"),
        green = hex("#83b77a"),
        purple = hex("#ae8ecb"),
        blue = hex("#6c9fc7"),
        blockerBg = hex("#030304", 0.68),
        tabActiveBg = hex("#3a1717", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#15151a", 0.9),
        rowStripe2 = hex("#1d1c23", 0.9),
        cursorFill = hex("#d9463e", 0.34),
        cursorBar = hex("#e85a4f"),
        cursorOutline = hex("#ff9d8e", 0.95),
        visualFill = hex("#4b7fa8", 0.46),
        visualBar = hex("#79b0dc"),
        progressBg = hex("#24232c"),
        progressFill = hex("#d8b56a"),
    },
    ungoro = {
        bg = hex("#08140d", 0.97),
        panelBg = hex("#0f2015", 0.985),
        titleBg = hex("#0b1a11", 0.98),
        statusBg = hex("#0b1a11", 0.98),
        border = hex("#6f7b32"),
        text = hex("#e4e8c9"),
        dim = hex("#acb58d"),
        selectedText = hex("#fbfbe8"),
        gold = hex("#e4b34d"),
        red = hex("#e86b58"),
        green = hex("#7ed16c"),
        purple = hex("#b28bd8"),
        blue = hex("#58cdd1"),
        blockerBg = hex("#030905", 0.66),
        tabActiveBg = hex("#223a1e", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#0f2015", 0.9),
        rowStripe2 = hex("#15291b", 0.9),
        cursorFill = hex("#e4b34d", 0.32),
        cursorBar = hex("#f5c865"),
        cursorOutline = hex("#ffe7a3", 0.95),
        visualFill = hex("#2eafb4", 0.44),
        visualBar = hex("#63dadd"),
        progressBg = hex("#1b3122"),
        progressFill = hex("#e4b34d"),
    },
    murloc = {
        bg = hex("#042127", 0.97),
        panelBg = hex("#082f36", 0.985),
        titleBg = hex("#06282e", 0.98),
        statusBg = hex("#06282e", 0.98),
        border = hex("#2e8b86"),
        text = hex("#d7f0e5"),
        dim = hex("#91bdb2"),
        selectedText = hex("#f2fff9"),
        gold = hex("#ffb45c"),
        red = hex("#ff6f61"),
        green = hex("#7fdf91"),
        purple = hex("#c493e8"),
        blue = hex("#5cd4f2"),
        blockerBg = hex("#010d10", 0.66),
        tabActiveBg = hex("#12444b", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#082f36", 0.9),
        rowStripe2 = hex("#0c3a42", 0.9),
        cursorFill = hex("#ffb45c", 0.34),
        cursorBar = hex("#ffc57a"),
        cursorOutline = hex("#ffe2b5", 0.95),
        visualFill = hex("#2bb6d9", 0.42),
        visualBar = hex("#63dcf5"),
        progressBg = hex("#103e46"),
        progressFill = hex("#ffb45c"),
    },
    ["hearthstone-inn"] = {
        bg = hex("#f3e7d0", 0.97),
        panelBg = hex("#fbf4e2", 0.985),
        titleBg = hex("#d7b07a", 0.98),
        statusBg = hex("#d7b07a", 0.98),
        border = hex("#8f5c2a"),
        text = hex("#2f2115"),
        dim = hex("#614b38"),
        selectedText = hex("#2a1608"),
        gold = hex("#643105"),
        red = hex("#a33126"),
        green = hex("#2e6b34"),
        purple = hex("#6b3d94"),
        blue = hex("#166a99"),
        blockerBg = hex("#3d2414", 0.38),
        tabActiveBg = hex("#e3bd82", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#fbf4e2", 0.95),
        rowStripe2 = hex("#f3e5cc", 0.95),
        cursorFill = hex("#e68a2e", 0.5),
        cursorBar = hex("#8c4a12"),
        cursorOutline = hex("#6e3709", 0.95),
        visualFill = hex("#2b9cc9", 0.42),
        visualBar = hex("#156f96"),
        progressBg = hex("#d7b07a"),
        progressFill = hex("#9a5514"),
        quality = {
            hex("#655d55"),
            hex("#2a2119"),
            hex("#286b36"),
            hex("#155d91"),
            hex("#6d3496"),
            hex("#9a4a00"),
            hex("#7c5900"),
            hex("#7c5900"),
        },
    },
    kanagawa = {
        bg = hex("#16161d", 0.97),
        panelBg = hex("#1f1f28", 0.985),
        titleBg = hex("#242430", 0.98),
        statusBg = hex("#242430", 0.98),
        border = hex("#54546d"),
        text = hex("#dcd7ba"),
        dim = hex("#c8c093"),
        selectedText = hex("#fffef5"),
        gold = hex("#e6c37a"),
        red = hex("#e4686a"),
        green = hex("#98bb6c"),
        purple = hex("#957fb8"),
        blue = hex("#7e9cd8"),
        blockerBg = hex("#0b0b10", 0.62),
        tabActiveBg = hex("#2d4f67", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#1f1f28", 0.9),
        rowStripe2 = hex("#262633", 0.9),
        cursorFill = hex("#ff9e3b", 0.32),
        cursorBar = hex("#ff9e3b"),
        cursorOutline = hex("#ffc07a", 0.95),
        visualFill = hex("#7e9cd8", 0.42),
        visualBar = hex("#7fb4ca"),
        progressBg = hex("#2a2a37"),
        progressFill = hex("#7e9cd8"),
    },
    everforest = {
        bg = hex("#232a2e", 0.97),
        panelBg = hex("#2d353b", 0.985),
        titleBg = hex("#272e33", 0.98),
        statusBg = hex("#272e33", 0.98),
        border = hex("#475258"),
        text = hex("#d3c6aa"),
        dim = hex("#9da9a0"),
        selectedText = hex("#fdf6e3"),
        gold = hex("#dbbc7f"),
        red = hex("#e67e80"),
        green = hex("#a7c080"),
        purple = hex("#d699b6"),
        blue = hex("#7fbbb3"),
        blockerBg = hex("#161b1e", 0.6),
        tabActiveBg = hex("#3d484d", 0.95),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#2d353b", 0.9),
        rowStripe2 = hex("#343f44", 0.9),
        cursorFill = hex("#e69875", 0.32),
        cursorBar = hex("#e69875"),
        cursorOutline = hex("#f4be9c", 0.95),
        visualFill = hex("#7fbbb3", 0.42),
        visualBar = hex("#83c092"),
        progressBg = hex("#343f44"),
        progressFill = hex("#a7c080"),
    },
    ["solarized-light"] = {
        bg = hex("#fdf6e3", 0.97),
        panelBg = hex("#fbf4e0", 0.985),
        titleBg = hex("#eee8d5", 0.98),
        statusBg = hex("#eee8d5", 0.98),
        border = hex("#93a1a1"),
        text = hex("#4a6068"),
        dim = hex("#586e75"),
        selectedText = hex("#002b36"),
        gold = hex("#7f5f00"),
        red = hex("#b3261e"),
        green = hex("#5f7300"),
        purple = hex("#6c53b5"),
        blue = hex("#1f6fb2"),
        blockerBg = hex("#073642", 0.35),
        tabActiveBg = hex("#ded7c2", 0.98),
        tabInactiveBg = { 0, 0, 0, 0 },
        rowStripe1 = hex("#fdf6e3", 0.95),
        rowStripe2 = hex("#f5eed9", 0.95),
        cursorFill = hex("#cb4b16", 0.45),
        cursorBar = hex("#a43a0f"),
        cursorOutline = hex("#7c2c0b", 0.95),
        visualFill = hex("#2aa198", 0.35),
        visualBar = hex("#1b7a74"),
        progressBg = hex("#eee8d5"),
        progressFill = hex("#b58900"),
        quality = {
            hex("#6b6b66"),
            hex("#073642"),
            hex("#5b7300"),
            hex("#1f6fb2"),
            hex("#6c53b5"),
            hex("#b55400"),
            hex("#8a6500"),
            hex("#8a6500"),
        },
    },
}

-- Built-in quality arrays list quality 0..7 in order; normalize them to the
-- quality enum keys used by items and custom-theme quality0..quality7 slots.
for _, palette in pairs(PALETTES) do
    if palette.quality then
        local normalized = {}
        for index, color in pairs(palette.quality) do
            normalized[index - 1] = color
        end
        palette.quality = normalized
    end
end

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
