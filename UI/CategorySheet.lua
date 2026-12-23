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

local function buildTreeLines(tree)
    local lines = {}
    local function visit(nodes, depth)
        for _, node in ipairs(nodes or {}) do
            local text = string.rep("  ", depth) .. tostring(node.name or node.slug or "?")
            if node.searchable ~= false and type(node.label) == "string" and node.label ~= "" then
                text = text .. "  " .. node.label
            end
            lines[#lines + 1] = {
                text = text,
                depth = depth,
                kind = depth == 0 and "class" or "sub",
                name = node.name,
                label = node.label,
            }
            visit(node.children, depth + 1)
        end
    end
    visit(tree, 0)
    return lines
end

function CategorySheet:New(parent)
    local self = setmetatable({}, CategorySheet)
    self.parent = parent
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 0)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 100)
    self.frame:EnableMouse(true)
    self.frame:EnableMouseWheel(true)
    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if ns.UI and ns.UI.categorySheet then
            ns.UI.categorySheet:Scroll(-(tonumber(delta) or 0) * 3)
        end
    end)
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
    self.title:SetText("Category search tree (Blizzard interface)")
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
    self.footer:SetText("")
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)
    setColor(self.footer, COLORS.dim)

    self.pool = {}
    self.treeLines = {}
    self.layoutEntries = self.treeLines
    self.scroll = 0
    self.visibleRows = 1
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

function CategorySheet:ApplyLineFont(fontString)
    if self.fontPath and self.fontSize then
        fontString:SetFont(self.fontPath, self.fontSize, self.fontFlags or "")
    end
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

function CategorySheet:HandleScrollToken(token)
    if not self:IsShown() then
        return false
    end
    local page = math.max(1, (self.visibleRows or 1) - 1)
    if token == "Up" then
        return self:Scroll(-1)
    elseif token == "Down" then
        return self:Scroll(1)
    elseif token == "PageUp" or token == "C-u" then
        return self:Scroll(-page)
    elseif token == "PageDown" or token == "C-d" then
        return self:Scroll(page)
    elseif token == "Home" then
        self.scroll = 0
        self:Render()
        return true
    elseif token == "End" then
        self.scroll = math.max(0, #self.treeLines - (self.visibleRows or 0))
        self:Render()
        return true
    end
    return false
end

function CategorySheet:Scroll(delta)
    if not self:IsShown() then
        return false
    end
    self.scroll = (self.scroll or 0) + (tonumber(delta) or 0)
    self:Render()
    return true
end

function CategorySheet:ShowHeld()
    if not self.frame then
        return false
    end
    if not self:IsShown() then
        self.scroll = 0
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
    local sample = self:EnsureLine(1)
    local fontPath, _, fontFlags = sample:GetFont()
    if fontPath == nil then
        fontPath = "Fonts\\FRIZQT__.TTF"
    end
    local fontSize = math.max(MIN_TREE_FONT, math.floor(ns.Fonts:Scale(10) + 0.5))
    local lineHeight = math.max(10, fontSize + 3)
    local guideTop = S(10) + titleSize + S(4)
    local guideHeight = lineHeight
    local treeTop = guideTop + #guides * guideHeight + S(4)
    local footerReserve = S(10) + S(16) + S(8)
    local visibleRows = math.max(1, math.floor((height - footerReserve - treeTop) / lineHeight))

    self.fontPath = fontPath
    self.fontSize = fontSize
    self.fontFlags = fontFlags
    self.width = width
    self.height = height
    self.pad = pad
    self.availableWidth = math.max(S(100), width - pad * 2)
    self.treeTop = treeTop
    self.lineHeight = lineHeight
    self.visibleRows = visibleRows
    self.treeLines = buildTreeLines(tree)
    self.layoutEntries = self.treeLines

    for index = 1, GUIDE_LINE_COUNT do
        local line = self.guideLines[index]
        self:ApplyLineFont(line)
        local text = guides[index]
        if text then
            line:SetText(text)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", pad, -(guideTop + (index - 1) * guideHeight))
            line:SetWidth(self.availableWidth)
            line:SetHeight(guideHeight)
            if index == 1 then
                setColor(line, COLORS.gold)
            elseif index == #guides then
                setColor(line, COLORS.dim)
            else
                setColor(line, COLORS.text)
            end
            line:Show()
        else
            line:SetText("")
            line:Hide()
        end
    end
    self:ApplyLineFont(footer)

    setColor(self.title, COLORS.gold)
    setColor(footer, COLORS.dim)
    self.bg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.borderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.borderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self:Render()
end

function CategorySheet:Render()
    if not self.frame then
        return
    end
    local total = #self.treeLines
    local visibleRows = self.visibleRows or 1
    local maxScroll = math.max(0, total - visibleRows)
    self.scroll = math.max(0, math.min(self.scroll or 0, maxScroll))
    for slot = 1, visibleRows do
        local line = self:EnsureLine(slot)
        local entry = self.treeLines[self.scroll + slot]
        if entry then
            self:ApplyLineFont(line)
            line:SetText(entry.text)
            line:SetWidth(self.availableWidth)
            line:SetHeight(self.lineHeight)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", self.pad, -(self.treeTop + (slot - 1) * self.lineHeight))
            if entry.kind == "class" then
                setColor(line, COLORS.gold)
            else
                setColor(line, COLORS.text)
            end
            line:Show()
        else
            line:SetText("")
            line:Hide()
        end
    end
    for index = visibleRows + 1, #self.pool do
        self.pool[index]:Hide()
    end
    local first = total == 0 and 0 or (self.scroll + 1)
    local last = math.min(total, self.scroll + visibleRows)
    self.footer:SetText(
        string.format("%d-%d/%d  wheel or PgUp/PgDn/Up/Down scroll  release hides  live Buy only", first, last, total)
    )
end

return CategorySheet
