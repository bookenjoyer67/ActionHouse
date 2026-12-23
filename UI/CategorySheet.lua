local ADDON_NAME, ns = ...
local CategorySheet = {}
CategorySheet.__index = CategorySheet

ns.UI = ns.UI or {}
ns.UI.CategorySheet = CategorySheet

local COLORS = ns.Theme:Current()
local BINDING_COMMAND = "ACTIONHOUSE_CATEGORY_SHEET"
local DEFAULT_BINDING = "F6"
local GUIDE_LINE_COUNT = 5
local MIN_TREE_FONT = 8

local function S(value)
    return ns.Fonts:Scale(value)
end

local function setColor(fontString, color)
    fontString:SetTextColor(color[1], color[2], color[3])
end

local function modifierDown(modifier)
    local globalName
    if modifier == "SHIFT" then
        globalName = "IsShiftKeyDown"
    elseif modifier == "CTRL" then
        globalName = "IsControlKeyDown"
    elseif modifier == "ALT" then
        globalName = "IsAltKeyDown"
    elseif modifier == "META" then
        globalName = "IsMetaKeyDown"
    end
    if not globalName then
        return false
    end
    local isDown = rawget(_G, globalName)
    if type(isDown) ~= "function" then
        return false
    end
    local ok, down = pcall(isDown)
    return ok and down == true
end

local function parseBinding(binding)
    local remaining = tostring(binding or ""):upper()
    if remaining == "" then
        return nil
    end
    local modifiers = {}
    while true do
        local matched = false
        local prefixes = {
            { "CONTROL-", "CTRL" },
            { "CTRL-", "CTRL" },
            { "SHIFT-", "SHIFT" },
            { "ALT-", "ALT" },
            { "META-", "META" },
        }
        for _, entry in ipairs(prefixes) do
            local prefix = entry[1]
            if #remaining > #prefix and remaining:sub(1, #prefix) == prefix then
                modifiers[entry[2]] = true
                remaining = remaining:sub(#prefix + 1)
                matched = true
                break
            end
        end
        if not matched then
            break
        end
    end
    if remaining == "SHIFT" or remaining == "CTRL" or remaining == "ALT" or remaining == "META" then
        modifiers[remaining] = true
        remaining = ""
    end
    return {
        base = remaining ~= "" and remaining or nil,
        modifiers = modifiers,
    }
end

local function bindingHeld(binding)
    local parsed = parseBinding(binding)
    if not parsed then
        return false
    end
    for modifier in pairs(parsed.modifiers) do
        if not modifierDown(modifier) then
            return false
        end
    end
    if not parsed.base then
        return next(parsed.modifiers) ~= nil
    end
    local isKeyDown = rawget(_G, "IsKeyDown")
    if type(isKeyDown) ~= "function" then
        return false
    end
    local ok, down = pcall(isKeyDown, parsed.base, true)
    return ok and down == true
end

local function boundKeys()
    local getBindingKey = rawget(_G, "GetBindingKey")
    if type(getBindingKey) ~= "function" then
        return { DEFAULT_BINDING }
    end
    local packed = { pcall(getBindingKey, BINDING_COMMAND) }
    if not packed[1] then
        return { DEFAULT_BINDING }
    end
    local keys = {}
    for index = 2, #packed do
        local key = packed[index]
        if type(key) == "string" and key ~= "" then
            keys[#keys + 1] = key
        end
    end
    if #keys == 0 then
        keys[1] = DEFAULT_BINDING
    end
    return keys
end

local function bindingToken(binding)
    local parsed = parseBinding(binding)
    if not parsed or not parsed.base then
        return nil
    end
    if ns.Keys and ns.Keys.Normalize then
        return ns.Keys.Normalize(
            parsed.base,
            parsed.modifiers.SHIFT == true,
            parsed.modifiers.CTRL == true,
            parsed.modifiers.ALT == true
        )
    end
    return parsed.base
end

local function wrapTokens(tokens, maxChars)
    local lines = {}
    local current = ""
    for _, token in ipairs(tokens) do
        if current == "" then
            current = token
        elseif #current + 1 + #token <= maxChars then
            current = current .. " " .. token
        else
            lines[#lines + 1] = current
            current = token
        end
    end
    if current ~= "" then
        lines[#lines + 1] = current
    end
    return lines
end

local function buildColumns(tree, columns, maxChars)
    local blocks = {}
    for _, class in ipairs(tree) do
        local lines = { { text = "@" .. class.slug, kind = "class" } }
        if #class.subclasses == 0 then
            lines[#lines + 1] = { text = "  (no subclasses)", kind = "dim" }
        else
            local wrapped = wrapTokens(class.subclasses, math.max(8, maxChars - 2))
            for _, chunk in ipairs(wrapped) do
                lines[#lines + 1] = { text = "  " .. chunk, kind = "sub" }
            end
        end
        blocks[#blocks + 1] = lines
    end

    local totalLines = 0
    for _, block in ipairs(blocks) do
        totalLines = totalLines + #block
    end
    local target = math.ceil(totalLines / columns)
    local cols = {}
    local current = {}
    local currentLines = 0
    for _, block in ipairs(blocks) do
        if currentLines > 0 and currentLines + #block > target and #cols < columns - 1 then
            cols[#cols + 1] = current
            current = {}
            currentLines = 0
        end
        for _, entry in ipairs(block) do
            current[#current + 1] = entry
            currentLines = currentLines + 1
        end
    end
    if #current > 0 then
        cols[#cols + 1] = current
    end
    local maxHeight = 0
    for _, col in ipairs(cols) do
        if #col > maxHeight then
            maxHeight = #col
        end
    end
    return cols, maxHeight
end

function CategorySheet:New(parent)
    local self = setmetatable({}, CategorySheet)
    self.parent = parent
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 0)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 100)
    self.frame:EnableMouse(false)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.borderBottom = self.frame:CreateTexture(nil, "BORDER")
    self.borderBottom:SetPoint("BOTTOMLEFT")
    self.borderBottom:SetPoint("BOTTOMRIGHT")
    self.borderBottom:SetHeight(1)
    self.borderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetText("Category search cheat sheet")
    self.title:SetJustifyH("LEFT")
    self.title:SetWordWrap(false)
    setColor(self.title, COLORS.gold)

    self.guideLines = {}
    for index = 1, GUIDE_LINE_COUNT do
        local line = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
        line:SetText("")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        line:Hide()
        self.guideLines[index] = line
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetText("Hold the keybind to peek; release to hide. Category search is live Buy only.")
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)
    setColor(self.footer, COLORS.dim)

    self.pool = {}
    self.layoutEntries = {}
    self.tree = ns.Categories and ns.Categories.Tree and ns.Categories.Tree() or {}
    return self
end

function CategorySheet:EnsureLine(index)
    local line = self.pool[index]
    if not line then
        line = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        line:Hide()
        self.pool[index] = line
    end
    return line
end

function CategorySheet:IsShown()
    return self.frame and self.frame:IsShown()
end

function CategorySheet:IsTriggerHeld()
    for _, binding in ipairs(boundKeys()) do
        if bindingHeld(binding) then
            return true
        end
    end
    return false
end

function CategorySheet:MatchesToken(token)
    if type(token) ~= "string" or token == "" then
        return false
    end
    for _, binding in ipairs(boundKeys()) do
        if bindingToken(binding) == token then
            return true
        end
    end
    return false
end

function CategorySheet:HandleKeyDown(token)
    if not self.frame or not self:MatchesToken(token) then
        return false
    end
    if not ns.UI or not ns.UI.frame or not ns.UI.frame:IsShown() then
        return false
    end
    self.directToken = token
    self:ShowHeld()
    return true
end

function CategorySheet:HasDirectKey()
    return self.directToken ~= nil
end

function CategorySheet:HandleKeyUp(token)
    if not self:IsShown() then
        return false
    end
    if self.directToken ~= nil and (self.directToken == token or not self:IsTriggerHeld()) then
        self.directToken = nil
        self:Hide()
        return true
    end
    return false
end

function CategorySheet:ShowHeld()
    if not self.frame then
        return false
    end
    if not self:IsShown() then
        self:Layout()
        self.frame:Show()
        if ns.UI and ns.UI.RefreshUpdateDriver then
            ns.UI:RefreshUpdateDriver()
        end
    end
    return true
end

function CategorySheet:Hide()
    if not self.frame then
        return
    end
    self.directToken = nil
    local wasShown = self.frame:IsShown()
    self.frame:Hide()
    if wasShown and ns.UI and ns.UI.RefreshUpdateDriver then
        ns.UI:RefreshUpdateDriver()
    end
end

function CategorySheet:ApplyTheme()
    if not self.frame then
        return
    end
    self:Layout()
end

function CategorySheet:Layout()
    if not self.frame then
        return
    end
    local parent = self.parent or self.frame:GetParent()
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 760
    local parentHeight = parent and parent.GetHeight and parent:GetHeight() or 520
    local width = math.max(S(300), parentWidth - S(24))
    local height = math.max(S(220), parentHeight - S(24))
    self.frame:SetSize(width, height)

    local pad = S(14)
    local title = self.title
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -S(10))
    local _, titleSize = title:GetFont()
    titleSize = tonumber(titleSize) or S(16)

    local footer = self.footer
    footer:ClearAllPoints()
    footer:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", pad, S(8))
    footer:SetWidth(width - pad * 2)

    local guides = ns.Categories and ns.Categories.GuideLines and ns.Categories.GuideLines() or {}
    local tree = ns.Categories and ns.Categories.Tree and ns.Categories.Tree() or {}
    self.tree = tree
    local guideTop = S(10) + titleSize + S(4)
    local availableWidth = math.max(S(100), width - pad * 2)
    local footerReserve = S(10) + S(16) + S(8)
    local sample = self:EnsureLine(1)
    local fontPath, currentSize, fontFlags = sample:GetFont()
    local nominal = math.max(MIN_TREE_FONT, math.floor(ns.Fonts:Scale(10) + 0.5))
    if fontPath == nil then
        fontPath = "Fonts\\FRIZQT__.TTF"
    end

    local chosen
    local fallback
    for fontSize = nominal, MIN_TREE_FONT, -1 do
        local lineHeight = math.max(10, fontSize + 3)
        local guideHeight = lineHeight
        local treeTop = guideTop + #guides * guideHeight + S(4)
        local contentHeight = math.max(1, height - footerReserve - treeTop)
        local maxRows = math.max(1, math.floor(contentHeight / lineHeight))
        local charWidth = math.max(1, fontSize * 0.58)
        local bestForSize
        for columns = 2, 4 do
            local gap = math.max(S(10), fontSize * 1.2)
            local colWidth = (availableWidth - gap * (columns - 1)) / columns
            local maxChars = math.floor(colWidth / charWidth)
            if maxChars >= 18 then
                local cols, maxHeight = buildColumns(tree, columns, maxChars)
                local entries = {}
                for columnIndex, col in ipairs(cols) do
                    local x = pad + (columnIndex - 1) * (colWidth + gap)
                    for rowIndex, entry in ipairs(col) do
                        entries[#entries + 1] = {
                            text = entry.text,
                            kind = entry.kind,
                            x = x,
                            y = -(treeTop + (rowIndex - 1) * lineHeight),
                            width = colWidth,
                        }
                    end
                end
                local candidate = {
                    entries = entries,
                    maxHeight = maxHeight,
                    maxRows = maxRows,
                    fontSize = fontSize,
                    lineHeight = lineHeight,
                    guideHeight = guideHeight,
                    guideTop = guideTop,
                }
                local overflow = maxHeight - maxRows
                if not bestForSize or overflow < (bestForSize.maxHeight - bestForSize.maxRows) then
                    bestForSize = candidate
                end
                if maxHeight <= maxRows then
                    chosen = candidate
                    break
                end
            end
        end
        if chosen then
            break
        end
        if bestForSize then
            local overflow = bestForSize.maxHeight - bestForSize.maxRows
            if not fallback or overflow < (fallback.maxHeight - fallback.maxRows) then
                fallback = bestForSize
            end
        end
    end
    chosen = chosen or fallback
    if not chosen then
        chosen = {
            entries = {},
            maxHeight = 0,
            maxRows = 1,
            fontSize = nominal,
            lineHeight = nominal + 3,
            guideHeight = nominal + 3,
            guideTop = guideTop,
        }
    end

    local function applyFont(fontString)
        if fontPath and chosen.fontSize then
            fontString:SetFont(fontPath, chosen.fontSize, fontFlags or "")
        end
    end

    for index = 1, GUIDE_LINE_COUNT do
        local line = self.guideLines[index]
        applyFont(line)
        local text = guides[index]
        if text then
            line:SetText(text)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -(chosen.guideTop + (index - 1) * chosen.guideHeight))
            line:SetWidth(availableWidth)
            line:SetHeight(chosen.guideHeight)
            if index == 1 then
                setColor(line, COLORS.gold)
            elseif index == 4 then
                setColor(line, COLORS.red)
            else
                setColor(line, COLORS.text)
            end
            line:Show()
        else
            line:SetText("")
            line:Hide()
        end
    end
    applyFont(footer)

    self.layoutEntries = chosen.entries
    for index, entry in ipairs(self.layoutEntries) do
        local line = self:EnsureLine(index)
        applyFont(line)
        line:SetText(entry.text)
        line:SetWidth(entry.width)
        line:SetHeight(chosen.lineHeight)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", entry.x, entry.y)
        if entry.kind == "class" then
            setColor(line, COLORS.gold)
        elseif entry.kind == "dim" then
            setColor(line, COLORS.dim)
        else
            setColor(line, COLORS.text)
        end
        line:Show()
    end
    for index = #self.layoutEntries + 1, #self.pool do
        self.pool[index]:Hide()
    end
    setColor(self.title, COLORS.gold)
    setColor(footer, COLORS.dim)
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.borderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.layoutFontSize = chosen.fontSize
end

function CategorySheet:Render()
    self:Layout()
end

return CategorySheet
