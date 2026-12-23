local ADDON_NAME, ns = ...
local CategorySheet = {}
CategorySheet.__index = CategorySheet

ns.UI = ns.UI or {}
ns.UI.CategorySheet = CategorySheet

local COLORS = ns.Theme:Current()

local function S(value)
    return ns.Fonts:Scale(value)
end

local function setColor(fontString, color)
    fontString:SetTextColor(color[1], color[2], color[3])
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

function CategorySheet:New(parent)
    local self = setmetatable({}, CategorySheet)
    self.parent = parent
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
    return self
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

function CategorySheet:ApplyTheme()
    if not self.searchFrame then
        return
    end
    self:RefreshSearchHint()
end

return CategorySheet
