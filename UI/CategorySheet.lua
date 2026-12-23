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

local function splitHintPath(body)
    local parts = {}
    local start = 1
    while true do
        local slash = body:find("/", start, true)
        if not slash then
            parts[#parts + 1] = body:sub(start)
            break
        end
        parts[#parts + 1] = body:sub(start, slash - 1)
        start = slash + 1
    end
    return parts
end

local function nodeMatchesSegment(node, segment)
    if node.slug == segment then
        return true
    end
    for _, alias in ipairs(node.aliases or {}) do
        if alias == segment then
            return true
        end
    end
    return false
end

local function nodeStartsWithSegment(node, prefix)
    if type(node.slug) == "string" and node.slug:sub(1, #prefix) == prefix then
        return true
    end
    for _, alias in ipairs(node.aliases or {}) do
        if alias:sub(1, #prefix) == prefix then
            return true
        end
    end
    return false
end

local function wrapHintTokens(tokens, maxChars)
    local lines = {}
    local current = ""
    for _, token in ipairs(tokens) do
        if current == "" then
            current = token
        elseif #current + 2 + #token <= maxChars then
            current = current .. "  " .. token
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

local function buildTreeLines(tree, expanded, selectedPath)
    local lines = {}
    local function visit(nodes, depth, parentPath, breadcrumb)
        for _, node in ipairs(nodes or {}) do
            local hasChildren = type(node.children) == "table" and #node.children > 0
            local isExpanded = hasChildren and expanded[node.path] == true
            local marker = hasChildren and (isExpanded and "- " or "+ ") or "  "
            local name = tostring(node.name or node.slug or "?")
            local text = string.rep("  ", depth) .. marker .. name
            if hasChildren and not isExpanded then
                text = text .. " (" .. #node.children .. ")"
            end
            local crumb = breadcrumb and (breadcrumb .. " > " .. name) or name
            lines[#lines + 1] = {
                text = text,
                depth = depth,
                kind = depth == 0 and "class" or "sub",
                name = node.name,
                label = node.label,
                node = node,
                path = node.path,
                parentPath = parentPath,
                breadcrumb = crumb,
                expandable = hasChildren,
                expanded = isExpanded,
                selected = node.path == selectedPath,
            }
            if isExpanded then
                visit(node.children, depth + 1, node.path, crumb)
            end
        end
    end
    visit(tree, 0, nil, nil)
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

    self.preview = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.preview:SetText("")
    self.preview:SetJustifyH("LEFT")
    self.preview:SetWordWrap(false)
    setColor(self.preview, COLORS.gold)

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetText("")
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)
    setColor(self.footer, COLORS.dim)

    self.searchFrame = CreateFrame("Frame", nil, parent)
    self.searchFrame:SetFrameLevel(parent:GetFrameLevel() + 58)
    self.searchFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -S(14), S(84))
    self.searchFrame:EnableMouse(false)
    self.searchFrame:Hide()

    self.searchBg = self.searchFrame:CreateTexture(nil, "BACKGROUND")
    self.searchBg:SetAllPoints()
    self.searchBg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])

    self.searchBorderTop = self.searchFrame:CreateTexture(nil, "BORDER")
    self.searchBorderTop:SetPoint("TOPLEFT")
    self.searchBorderTop:SetPoint("TOPRIGHT")
    self.searchBorderTop:SetHeight(1)
    self.searchBorderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.searchBorderBottom = self.searchFrame:CreateTexture(nil, "BORDER")
    self.searchBorderBottom:SetPoint("BOTTOMLEFT")
    self.searchBorderBottom:SetPoint("BOTTOMRIGHT")
    self.searchBorderBottom:SetHeight(1)
    self.searchBorderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])

    self.searchPool = {}
    self.searchHintText = ""

    self.pool = {}
    self.tree = {}
    self.treeLines = {}
    self.layoutEntries = self.treeLines
    self.expanded = {}
    self.selectedPath = nil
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

function CategorySheet:FindSelectedIndex()
    for index, entry in ipairs(self.treeLines) do
        if entry.path == self.selectedPath then
            return index, entry
        end
    end
    return nil, nil
end

function CategorySheet:EnsureSelectionVisible()
    local index = self:FindSelectedIndex()
    if not index then
        if #self.treeLines > 0 then
            self.selectedPath = self.treeLines[1].path
            index = 1
        else
            self.selectedPath = nil
            self.scroll = 0
            return
        end
    end
    local visibleRows = self.visibleRows or 1
    if index <= (self.scroll or 0) then
        self.scroll = index - 1
    elseif index > (self.scroll or 0) + visibleRows then
        self.scroll = index - visibleRows
    end
    local maxScroll = math.max(0, #self.treeLines - visibleRows)
    self.scroll = math.max(0, math.min(self.scroll or 0, maxScroll))
end

function CategorySheet:BuildVisibleTree()
    self.treeLines = buildTreeLines(self.tree or {}, self.expanded or {}, self.selectedPath)
    self.layoutEntries = self.treeLines
    self:EnsureSelectionVisible()
end

function CategorySheet:OpenCurrentCategory()
    self.expanded = {}
    self.selectedPath = nil
    local tree = self.tree or {}
    local category = ns.Auction and ns.Auction.category
    local path = category and ns.Categories and ns.Categories.FindPath and ns.Categories.FindPath(category)
    if type(path) == "string" and path ~= "" then
        local nodes = tree
        for part in path:gmatch("[^/]+") do
            local found
            for _, node in ipairs(nodes or {}) do
                if node.slug == part then
                    found = node
                    break
                end
            end
            if not found then
                break
            end
            self.selectedPath = found.path
            if type(found.children) == "table" and #found.children > 0 then
                self.expanded[found.path] = true
            end
            nodes = found.children
        end
    end
    if not self.selectedPath and #tree > 0 then
        self.selectedPath = tree[1].path
    end
end

function CategorySheet:MoveSelection(delta)
    if #self.treeLines == 0 then
        return true
    end
    local index = self:FindSelectedIndex()
    if not index then
        index = 1
    else
        index = index + (tonumber(delta) or 0)
    end
    index = math.max(1, math.min(#self.treeLines, index))
    self.selectedPath = self.treeLines[index].path
    self:EnsureSelectionVisible()
    self:Render()
    return true
end

function CategorySheet:SelectEdge(index)
    if #self.treeLines == 0 then
        return true
    end
    index = index or 1
    if index < 0 then
        index = #self.treeLines
    end
    self.selectedPath = self.treeLines[index].path
    self:EnsureSelectionVisible()
    self:Render()
    return true
end

function CategorySheet:ToggleSelected()
    local _, entry = self:FindSelectedIndex()
    if not entry or not entry.expandable then
        return true
    end
    if entry.expanded then
        self.expanded[entry.path] = nil
    else
        self.expanded[entry.path] = true
    end
    self:BuildVisibleTree()
    self:Render()
    return true
end

function CategorySheet:ExpandSelected()
    local _, entry = self:FindSelectedIndex()
    if not entry then
        return true
    end
    if entry.expandable then
        if not entry.expanded then
            self.expanded[entry.path] = true
            self:BuildVisibleTree()
        else
            local firstChild = entry.node and entry.node.children and entry.node.children[1]
            if firstChild then
                self.selectedPath = firstChild.path
                self:EnsureSelectionVisible()
            end
        end
        self:Render()
    end
    return true
end

function CategorySheet:CollapseSelected()
    local _, entry = self:FindSelectedIndex()
    if not entry then
        return true
    end
    if entry.expanded then
        self.expanded[entry.path] = nil
        self:BuildVisibleTree()
    elseif entry.parentPath then
        self.selectedPath = entry.parentPath
        self:EnsureSelectionVisible()
    end
    self:Render()
    return true
end

function CategorySheet:HandleScrollToken(token)
    if not self:IsShown() then
        return false
    end
    local page = math.max(1, (self.visibleRows or 1) - 1)
    if token == "Up" then
        return self:MoveSelection(-1)
    elseif token == "Down" then
        return self:MoveSelection(1)
    elseif token == "PageUp" or token == "C-u" then
        return self:MoveSelection(-page)
    elseif token == "PageDown" or token == "C-d" then
        return self:MoveSelection(page)
    elseif token == "Home" then
        return self:SelectEdge(1)
    elseif token == "End" then
        return self:SelectEdge(-1)
    elseif token == "Right" then
        return self:ExpandSelected()
    elseif token == "Left" then
        return self:CollapseSelected()
    elseif token == "Enter" then
        return self:ToggleSelected()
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

function CategorySheet:EnsureSearchLine(index)
    local line = self.searchPool[index]
    if not line then
        line = ns.Fonts:Create(self.searchFrame, "ARTWORK", "GameFontHighlightSmall")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        line:Hide()
        self.searchPool[index] = line
    end
    return line
end

function CategorySheet:BuildSearchHint(text)
    local raw = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if raw:sub(1, 1) == "/" then
        raw = raw:sub(2):gsub("^%s+", "")
    end
    local tree = ns.Categories and ns.Categories.Tree and ns.Categories.Tree() or {}
    local qualifier = raw:sub(1, 1) == "@"
    local body = ""
    local remainder = ""
    if qualifier then
        local token, tail = raw:match("^(@%S*)%s*(.*)$")
        body = token and token:sub(2) or ""
        remainder = tail or ""
    else
        remainder = raw
    end
    if not qualifier then
        if raw ~= "" then
            local matches = ns.ItemIndex and ns.ItemIndex:Complete(raw, 8) or {}
            return {
                mode = "items",
                breadcrumb = "Items",
                syntax = "",
                itemMatches = matches,
                error = #matches == 0 and "No matching items" or nil,
            }
        end
        local category = ns.Auction and ns.Auction.category
        local path = category and ns.Categories and ns.Categories.FindPath and ns.Categories.FindPath(category)
        if type(path) == "string" and path ~= "" then
            local nodes = tree
            local found
            local crumbs = {}
            for part in path:gmatch("[^/]+") do
                local nextNode
                for _, node in ipairs(nodes or {}) do
                    if node.slug == part then
                        nextNode = node
                        break
                    end
                end
                if not nextNode then
                    found = nil
                    crumbs = {}
                    break
                end
                found = nextNode
                crumbs[#crumbs + 1] = tostring(nextNode.name or nextNode.slug)
                nodes = nextNode.children
            end
            if found then
                return {
                    breadcrumb = table.concat(crumbs, " > "),
                    syntax = "@" .. found.path,
                    children = found.children or {},
                    error = nil,
                    leaf = #(found.children or {}) == 0,
                    remainder = remainder ~= "" and remainder or nil,
                }
            end
        end
        return {
            breadcrumb = "Categories",
            syntax = "@",
            children = tree,
            error = nil,
            leaf = false,
            remainder = remainder ~= "" and remainder or nil,
        }
    end

    local lowerBody = ns.Categories and ns.Categories.Normalize and ns.Categories.Normalize(body)
        or tostring(body):lower()
    if lowerBody == "" then
        return {
            breadcrumb = "Categories",
            syntax = "@",
            children = tree,
            error = nil,
            leaf = false,
            remainder = remainder ~= "" and remainder or nil,
        }
    end

    local parts = splitHintPath(lowerBody)
    local nodes = tree
    local currentNode
    local crumbs = {}
    local partial = ""
    local err
    for index, part in ipairs(parts) do
        local isLast = index == #parts
        if part == "" then
            break
        end
        local exact
        for _, node in ipairs(nodes or {}) do
            if nodeMatchesSegment(node, part) then
                exact = node
                break
            end
        end
        if exact then
            currentNode = exact
            crumbs[#crumbs + 1] = tostring(exact.name or exact.slug)
            nodes = exact.children or {}
        elseif isLast then
            partial = part
            local matches = {}
            for _, node in ipairs(nodes or {}) do
                if nodeStartsWithSegment(node, part) then
                    matches[#matches + 1] = node
                end
            end
            if #matches > 0 then
                nodes = matches
            else
                err = "No match for '" .. part .. "'"
            end
            break
        else
            err = "Unknown category '" .. part .. "'"
            break
        end
    end

    local breadcrumb = #crumbs > 0 and table.concat(crumbs, " > ") or "Categories"
    local endsSlash = lowerBody:sub(-1) == "/"
    local syntax = "@" .. lowerBody
    if currentNode and partial == "" and not endsSlash then
        syntax = currentNode.label or ("@" .. currentNode.path)
    end
    return {
        breadcrumb = breadcrumb,
        syntax = syntax,
        children = nodes or {},
        error = err,
        leaf = currentNode ~= nil and partial == "" and not endsSlash and #(currentNode.children or {}) == 0,
        remainder = remainder ~= "" and remainder or nil,
    }
end

function CategorySheet:RenderSearchHint(hint)
    local parent = self.parent
    local parentWidth = parent and parent.GetWidth and parent:GetWidth() or 760
    local width = math.max(S(180), math.min(S(250), parentWidth * 0.42))
    local pad = S(8)
    local innerWidth = math.max(S(80), width - pad * 2)
    local lineHeight = math.max(10, math.floor(S(10) + 0.5) + 3)
    local charWidth = math.max(1, S(10) * 0.58)
    local maxChars = math.max(10, math.floor(innerWidth / charWidth))

    local display = {}
    if hint.mode == "items" then
        local matches = hint.itemMatches or {}
        local label = string.format("Items (%d match%s)", #matches, #matches == 1 and "" or "es")
        display[#display + 1] = { text = label, kind = "title" }
        if hint.error then
            display[#display + 1] = { text = hint.error, kind = "error" }
        else
            for _, text in ipairs(wrapHintTokens(matches, maxChars)) do
                display[#display + 1] = { text = text, kind = "body" }
            end
            display[#display + 1] = { text = "Tab to complete", kind = "dim" }
        end
    else
        display[#display + 1] = { text = hint.breadcrumb or "Categories", kind = "title" }
        display[#display + 1] = { text = hint.syntax or "@", kind = "syntax" }
        if hint.error then
            display[#display + 1] = { text = hint.error, kind = "error" }
        end
        local children = hint.children or {}
        if #children > 0 then
            local names = {}
            for _, node in ipairs(children) do
                names[#names + 1] = tostring(node.name or node.slug or "?")
            end
            for _, text in ipairs(wrapHintTokens(names, maxChars)) do
                display[#display + 1] = { text = text, kind = "body" }
            end
        elseif hint.leaf then
            display[#display + 1] = { text = "(leaf category)", kind = "dim" }
        elseif not hint.error then
            display[#display + 1] = { text = "(no subcategories)", kind = "dim" }
        end
        if hint.remainder and hint.remainder ~= "" then
            display[#display + 1] = { text = 'text: "' .. hint.remainder .. '"', kind = "dim" }
        end
    end

    local height = pad * 2 + #display * lineHeight
    self.searchFrame:ClearAllPoints()
    self.searchFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -S(14), S(84))
    self.searchFrame:SetSize(width, height)

    for index, item in ipairs(display) do
        local line = self:EnsureSearchLine(index)
        line:SetText(item.text)
        line:SetWidth(innerWidth)
        line:SetHeight(lineHeight)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", self.searchFrame, "TOPLEFT", pad, -(pad + (index - 1) * lineHeight))
        if item.kind == "title" then
            setColor(line, COLORS.gold)
        elseif item.kind == "syntax" then
            setColor(line, COLORS.text)
        elseif item.kind == "error" then
            setColor(line, COLORS.red)
        elseif item.kind == "dim" then
            setColor(line, COLORS.dim)
        else
            setColor(line, COLORS.text)
        end
        line:Show()
    end
    for index = #display + 1, #self.searchPool do
        self.searchPool[index]:Hide()
    end
    self.searchBg:SetColorTexture(COLORS.panelBg[1], COLORS.panelBg[2], COLORS.panelBg[3], COLORS.panelBg[4])
    self.searchBorderTop:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
    self.searchBorderBottom:SetColorTexture(COLORS.border[1], COLORS.border[2], COLORS.border[3], COLORS.border[4])
end

function CategorySheet:IsSearchHintShown()
    return self.searchFrame and self.searchFrame:IsShown()
end

function CategorySheet:UpdateSearchHint(text)
    if not self.searchFrame then
        return false
    end
    self.searchHintText = tostring(text or "")
    local hint = self:BuildSearchHint(self.searchHintText)
    self:RenderSearchHint(hint)
    self.searchFrame:Show()
    return true
end

function CategorySheet:ShowSearchHint(text)
    if not self.searchFrame then
        return false
    end
    if not ns.UI or not ns.UI.frame or not ns.UI.frame:IsShown() then
        return false
    end
    self.searchFrame:Show()
    return self:UpdateSearchHint(text)
end

function CategorySheet:HideSearchHint()
    if self.searchFrame then
        self.searchFrame:Hide()
    end
end

function CategorySheet:RefreshSearchHint()
    if self.searchFrame and self.searchFrame:IsShown() then
        return self:UpdateSearchHint(self.searchHintText or "")
    end
    return false
end

function CategorySheet:ShowHeld()
    if not self.frame then
        return false
    end
    if not self:IsShown() then
        self.tree = ns.Categories and ns.Categories.Tree and ns.Categories.Tree() or {}
        self.scroll = 0
        self:OpenCurrentCategory()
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
    self:RefreshSearchHint()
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

    local preview = self.preview
    preview:ClearAllPoints()
    preview:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", pad, S(8) + S(16) + S(2))
    preview:SetWidth(width - pad * 2)

    if not self.tree or #self.tree == 0 then
        self.tree = ns.Categories and ns.Categories.Tree and ns.Categories.Tree() or {}
    end
    if self.expanded == nil then
        self.expanded = {}
    end
    if self.selectedPath == nil then
        self:OpenCurrentCategory()
    end
    local guides = ns.Categories and ns.Categories.GuideLines and ns.Categories.GuideLines() or {}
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
    local footerReserve = S(8) + S(16) + S(2) + S(16) + S(4)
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
    self:BuildVisibleTree()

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
    self:ApplyLineFont(preview)
    self:ApplyLineFont(footer)

    setColor(self.title, COLORS.gold)
    setColor(preview, COLORS.gold)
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
    local visibleRows = self.visibleRows or 1
    local total = #self.treeLines
    local maxScroll = math.max(0, total - visibleRows)
    self.scroll = math.max(0, math.min(self.scroll or 0, maxScroll))
    for slot = 1, visibleRows do
        local line = self:EnsureLine(slot)
        local entry = self.treeLines[self.scroll + slot]
        if entry then
            self:ApplyLineFont(line)
            line:SetText((entry.selected and "> " or "  ") .. entry.text)
            line:SetWidth(self.availableWidth)
            line:SetHeight(self.lineHeight)
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", self.frame, "TOPLEFT", self.pad, -(self.treeTop + (slot - 1) * self.lineHeight))
            if entry.selected then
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

    local _, selected = self:FindSelectedIndex()
    if selected and selected.node then
        local label = selected.node.searchable ~= false and selected.node.label or ""
        local text = selected.breadcrumb or selected.name or ""
        if type(label) == "string" and label ~= "" then
            text = text .. "   " .. label
        end
        self.preview:SetText(text)
    else
        self.preview:SetText("")
    end

    local first = total == 0 and 0 or (self.scroll + 1)
    local last = math.min(total, self.scroll + visibleRows)
    self.footer:SetText(
        string.format(
            "%d-%d/%d  Up/Down  Left/Right fold  Enter toggle  wheel/Pg scroll  release hides",
            first,
            last,
            total
        )
    )
end

return CategorySheet
