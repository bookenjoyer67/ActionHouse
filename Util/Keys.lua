local ADDON_NAME, ns = ...
local Keys = {}

ns.Keys = Keys

local SPECIAL = {
    ESCAPE = "Esc",
    ESC = "Esc",
    ENTER = "Enter",
    RETURN = "Enter",
    TAB = "Tab",
    SPACE = "Space",
    BACKSPACE = "Backspace",
    DELETE = "Delete",
    INSERT = "Insert",
    PAGEUP = "PageUp",
    PAGEDOWN = "PageDown",
    HOME = "Home",
    END = "End",
    UP = "Up",
    DOWN = "Down",
    LEFT = "Left",
    RIGHT = "Right",
}

local NAMED_PUNCTUATION = {
    SEMICOLON = ";",
    SLASH = "/",
    PERIOD = ".",
    COMMA = ",",
    MINUS = "-",
    EQUALS = "=",
    LBRACKET = "[",
    RBRACKET = "]",
    BACKSLASH = "\\",
    APOSTROPHE = "'",
    GRAVE = "`",
    TILDE = "`",
}

local SHIFTED_DIGITS = {
    ["1"] = "!",
    ["2"] = "@",
    ["3"] = "#",
    ["4"] = "$",
    ["5"] = "%",
    ["6"] = "^",
    ["7"] = "&",
    ["8"] = "*",
    ["9"] = "(",
    ["0"] = ")",
}

local SHIFTED_PUNCTUATION = {
    [";"] = ":",
    ["/"] = "?",
    ["."] = ">",
    [","] = "<",
    ["-"] = "_",
    ["="] = "+",
    ["["] = "{",
    ["]"] = "}",
    ["\\"] = "|",
    ["'"] = '"',
    ["`"] = "~",
}

local function addModifiers(base, shift, ctrl, alt, shiftIsCase)
    if ctrl then
        base = "C-" .. base
    end
    if alt then
        base = "A-" .. base
    end
    if shift and not shiftIsCase then
        base = "S-" .. base
    end
    return base
end

---Normalize a WoW key name plus modifier state into a stable token.
---@param key string
---@param shift boolean|nil
---@param ctrl boolean|nil
---@param alt boolean|nil
---@return string
function Keys.Normalize(key, shift, ctrl, alt)
    shift, ctrl, alt = not not shift, not not ctrl, not not alt
    if type(key) ~= "string" or key == "" then
        return ""
    end

    local upper = key:upper()

    if SPECIAL[upper] then
        return addModifiers(SPECIAL[upper], shift, ctrl, alt, false)
    end

    if NAMED_PUNCTUATION[upper] then
        local char = NAMED_PUNCTUATION[upper]
        if shift and SHIFTED_PUNCTUATION[char] then
            char = SHIFTED_PUNCTUATION[char]
            shift = false
        end
        return addModifiers(char, shift, ctrl, alt, true)
    end

    if #key == 1 then
        if key:match("%a") then
            local letter = shift and key:upper() or key:lower()
            return addModifiers(letter, false, ctrl, alt, true)
        end

        if key:match("%d") then
            local digit = key
            if shift and SHIFTED_DIGITS[digit] then
                digit = SHIFTED_DIGITS[digit]
                shift = false
            end
            return addModifiers(digit, false, ctrl, alt, true)
        end

        local char = key
        if shift and SHIFTED_PUNCTUATION[char] then
            char = SHIFTED_PUNCTUATION[char]
            shift = false
        end
        return addModifiers(char, shift, ctrl, alt, true)
    end

    return addModifiers(upper, shift, ctrl, alt, false)
end

---Build a token from a WoW OnKeyDown event using the current modifier state.
---@param key string
---@return string
function Keys.FromEvent(key)
    local shift = ns.Compat.IsShiftDown()
    local ctrl = _G.IsControlKeyDown and _G.IsControlKeyDown() or false
    local alt = _G.IsAltKeyDown and _G.IsAltKeyDown() or false
    return Keys.Normalize(key, shift, ctrl, alt)
end

local NAVIGATION = {
    j = "Down",
    Down = "Down",
    s = "Down",
    k = "Up",
    Up = "Up",
    w = "Up",
    l = "Tab",
    Tab = "Tab",
    d = "Tab",
    h = "S-Tab",
    ["S-Tab"] = "S-Tab",
    a = "S-Tab",
}

---Map a movement/tab key alias to its canonical token.
---Panels must use this instead of listing j/k/w/s/a/d/h/l separately.
---@param token string
---@return string|nil
function Keys.Navigation(token)
    return NAVIGATION[token]
end

---@param button any
---@return boolean
function Keys.IsLeftClick(button)
    return button == "LeftButton" or button == 1
end

---@param button any
---@return boolean
function Keys.IsRightClick(button)
    return button == "RightButton" or button == 2
end

---@param button any
---@return boolean
function Keys.IsMiddleClick(button)
    return button == "MiddleButton" or button == 3
end

---Focus a numeric editor after the initiating key event has finished.
---WoW echoes the opening key into an EditBox focused during the same event, so
---focus must be deferred until the next frame. owner.editorToken invalidates a
---pending focus when the editor closes or reopens first.
---@param owner table
---@param token integer
---@param editorBox table
---@param selectAll boolean
---@param initialText string
function Keys.DeferEditorFocus(owner, token, editorBox, selectAll, initialText)
    local function focus()
        if owner.editorToken ~= token or not owner:IsEditingText() then
            return
        end
        editorBox:SetFocus()
        if selectAll and editorBox.HighlightText then
            editorBox:HighlightText()
        elseif not selectAll and editorBox.SetCursorPosition then
            editorBox:SetCursorPosition(#initialText)
        end
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        local ok = pcall(timer.After, 0, focus)
        if ok then
            return
        end
    end
    focus()
end
