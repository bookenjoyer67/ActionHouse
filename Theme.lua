local ADDON_NAME, ns = ...
local Theme = {}

ns.Theme = Theme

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
}
local ALIASES = {
    mocha = "catppuccin-mocha",
    macchiato = "catppuccin-macchiato",
    frappe = "catppuccin-frappe",
    latte = "catppuccin-latte",
}
local DEFAULT_THEME = "midnight"

local function hex(value, alpha)
    value = tostring(value):gsub("#", "")
    return {
        tonumber(value:sub(1, 2), 16) / 255,
        tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255,
        alpha or 1,
    }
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

Theme.names = THEME_ORDER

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
    name = tostring(name or ""):lower()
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
    local original = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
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
            self:Set(resolved, false)
            if ns.db and ns.db.theme == saved and saved ~= resolved then
                ns.db.theme = resolved
            end
            return
        end
    end
    self:Set(DEFAULT_THEME, false)
end

function Theme:Set(name, persist)
    name = resolveName(name)
    if not (PALETTES[name] or getCustom(name)) then
        return false, "Unknown theme: " .. tostring(name)
    end
    currentName = name
    loadPalette(name)
    if persist ~= false and ns.db then
        ns.db.theme = name
    end
    if ns.UI and type(ns.UI.ApplyTheme) == "function" then
        ns.UI:ApplyTheme()
    end
    return true
end
