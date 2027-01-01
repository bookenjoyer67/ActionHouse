local ADDON_NAME, ns = ...
local Categories = {}

ns.Categories = Categories

local CategoryData = ns.CategoryData
local CLASS_DEFS = CategoryData.CLASS_DEFS
local CLEAR_TOKENS = CategoryData.CLEAR_TOKENS
local SLOT_ALIASES = CategoryData.SLOT_ALIASES

local function enumClass(name, fallback)
    local value = ns.Compat.EnumValue("ItemClass", name)
    if type(value) == "number" then
        return value
    end
    return fallback
end

local trim = ns.Compat.Trim

local function normalize(value)
    local text = tostring(value or ""):lower()
    text = text:gsub("[%s_]+", "-")
    text = text:gsub("%-+", "-")
    text = text:gsub("^%-+", ""):gsub("%-+$", "")
    return text
end

local function addAliases(map, def, aliases)
    map[def.slug] = def
    for _, alias in ipairs(aliases or {}) do
        local key = normalize(alias)
        if map[key] == nil then
            map[key] = def
        end
    end
end

local classBySlug = {}
local subclassesByClass = {}
local legacyClassById = {}

for _, def in ipairs(CLASS_DEFS) do
    def.id = enumClass(def.name, def.id)
    addAliases(classBySlug, def, def.aliases)
    legacyClassById[def.id] = def
    local subMap = {}
    for _, sub in ipairs(def.subclasses) do
        addAliases(subMap, sub, sub.aliases)
    end
    subclassesByClass[def] = subMap
end


local function stripInput(text)
    local raw = trim(text)
    if raw:sub(1, 1) == "/" then
        raw = raw:sub(2)
    end
    return raw
end

local function slugify(value)
    local text = tostring(value or ""):lower():gsub("&", " and ")
    return normalize(text)
end

local function splitPath(body)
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

local function copyFilters(filters)
    local result = {}
    if type(filters) ~= "table" then
        return result
    end
    for _, filter in ipairs(filters) do
        if type(filter) == "table" and type(filter.classID) == "number" then
            local copy = { classID = filter.classID }
            if type(filter.subClassID) == "number" then
                copy.subClassID = filter.subClassID
            end
            if type(filter.inventoryType) == "number" then
                copy.inventoryType = filter.inventoryType
            end
            result[#result + 1] = copy
        end
    end
    return result
end

local function nodeAliases(layerAliases, depth, filters, slug)
    local aliases = {}
    local seen = {}
    local function add(value)
        local key = normalize(value)
        if key ~= "" and key ~= slug and not seen[key] then
            seen[key] = true
            aliases[#aliases + 1] = key
        end
    end
    if depth == 0 and filters[1] then
        local def = legacyClassById[filters[1].classID]
        if def then
            add(def.slug)
            for _, alias in ipairs(def.aliases or {}) do
                add(alias)
            end
        end
    end
    for _, alias in ipairs(layerAliases or {}) do
        add(alias)
    end
    return aliases
end

local function buildBlizzardNode(source, parentPath, depth)
    if type(source) ~= "table" then
        return nil
    end
    local name = tostring(source.name or "")
    if name == "" then
        return nil
    end
    local slug = slugify(name)
    if slug == "" then
        return nil
    end
    local path = parentPath and (parentPath .. "/" .. slug) or slug
    local filters = copyFilters(source.filters)
    local aliases = nodeAliases(SLOT_ALIASES[slug], depth, filters, slug)
    local node = {
        name = name,
        slug = slug,
        path = path,
        label = "@" .. path,
        filters = filters,
        aliases = aliases,
        children = {},
        searchable = #filters > 0,
    }
    if type(source.subCategories) == "table" then
        for _, childSource in ipairs(source.subCategories) do
            local child = buildBlizzardNode(childSource, path, depth + 1)
            if child then
                node.children[#node.children + 1] = child
            end
        end
    end
    return node
end

local function tokenHidden(source)
    if type(source) ~= "table" or type(source.flags) ~= "table" or not source.flags.WOW_TOKEN_FLAG then
        return false
    end
    local tokenUI = rawget(_G, "C_WowTokenUI")
    local shouldDisplay = tokenUI and tokenUI.ShouldDisplayInAuctionHouse
    if type(shouldDisplay) ~= "function" then
        return false
    end
    local ok, shown = pcall(shouldDisplay)
    return ok and not shown
end

local function buildBlizzardTree()
    local source = rawget(_G, "AuctionCategories")
    if type(source) ~= "table" or #source == 0 then
        return nil
    end
    local tree = {}
    for _, sourceNode in ipairs(source) do
        if not tokenHidden(sourceNode) then
            local node = buildBlizzardNode(sourceNode, nil, 0)
            if node then
                tree[#tree + 1] = node
            end
        end
    end
    if #tree == 0 then
        return nil
    end
    return tree
end

local function buildApiTree()
    local auction = ns.Compat.GetAuctionHouseAPI()
    local getSubClasses = auction and auction.GetAuctionItemSubClasses
    if type(getSubClasses) ~= "function" then
        return nil
    end
    local item = rawget(_G, "C_Item")
    local getClassInfo = (item and item.GetItemClassInfo) or rawget(_G, "GetItemClassInfo")
    local getSubClassInfo = (item and item.GetItemSubClassInfo) or rawget(_G, "GetItemSubClassInfo")
    if type(getClassInfo) ~= "function" or type(getSubClassInfo) ~= "function" then
        return nil
    end
    local tree = {}
    for classID = 0, 24 do
        local classOk, className = pcall(getClassInfo, classID)
        if classOk and type(className) == "string" and className ~= "" and not className:find("OBSOLETE", 1, true) then
            local slug = slugify(className)
            local filters = { { classID = classID } }
            local node = {
                name = className,
                slug = slug,
                path = slug,
                label = "@" .. slug,
                filters = filters,
                aliases = nodeAliases(nil, 0, filters, slug),
                children = {},
                searchable = true,
            }
            local subOk, subs = pcall(getSubClasses, classID)
            if subOk and type(subs) == "table" then
                for _, subID in ipairs(subs) do
                    local subOk2, subName = pcall(getSubClassInfo, classID, subID)
                    if subOk2 and type(subName) == "string" and subName ~= "" then
                        local subSlug = slugify(subName)
                        local subPath = slug .. "/" .. subSlug
                        node.children[#node.children + 1] = {
                            name = subName,
                            slug = subSlug,
                            path = subPath,
                            label = "@" .. subPath,
                            filters = { { classID = classID, subClassID = subID } },
                            aliases = nodeAliases(SLOT_ALIASES[subSlug], 1, nil, subSlug),
                            children = {},
                            searchable = true,
                        }
                    end
                end
            end
            if #node.children > 0 then
                node.searchable = true
            end
            tree[#tree + 1] = node
        end
    end
    if #tree == 0 then
        return nil
    end
    return tree
end

local function buildLegacyTree()
    local tree = {}
    for _, def in ipairs(CLASS_DEFS) do
        local filters = { { classID = def.id } }
        local node = {
            name = def.slug,
            slug = def.slug,
            path = def.slug,
            label = "@" .. def.slug,
            filters = filters,
            aliases = nodeAliases(def.aliases, 0, filters, def.slug),
            children = {},
            searchable = true,
        }
        for _, sub in ipairs(def.subclasses) do
            local path = def.slug .. "/" .. sub.slug
            local subFilters = { { classID = def.id, subClassID = sub.id } }
            node.children[#node.children + 1] = {
                name = sub.slug,
                slug = sub.slug,
                path = path,
                label = "@" .. path,
                filters = subFilters,
                aliases = nodeAliases(sub.aliases, 1, subFilters, sub.slug),
                children = {},
                searchable = true,
            }
        end
        tree[#tree + 1] = node
    end
    return tree
end

function Categories.Normalize(value)
    return normalize(value)
end

function Categories.IsQualifier(text)
    return stripInput(text):sub(1, 1) == "@"
end

local function resolveLegacy(body)
    local slash = body:find("/", 1, true)
    local classPart, subPart
    if slash then
        classPart = body:sub(1, slash - 1)
        subPart = body:sub(slash + 1)
        if classPart == "" or subPart == "" then
            return nil, "Use @class or @class/subclass."
        end
        if subPart:find("/", 1, true) then
            return nil, "Use one subclass: @class/subclass."
        end
    else
        classPart = body
    end

    local classDef = classBySlug[classPart]
    if not classDef then
        return nil,
            "Unknown category '@" .. classPart .. "'. Try @weapon, @armor, @consumable, @trade-goods, or @clear."
    end

    if subPart then
        local subDef = subclassesByClass[classDef][subPart]
        if not subDef then
            if #classDef.subclasses == 0 then
                return nil, "Category @" .. classDef.slug .. " has no subclasses."
            end
            return nil,
                "Unknown "
                    .. classDef.slug
                    .. " subclass '"
                    .. subPart
                    .. "'. Type @"
                    .. classDef.slug
                    .. "/ to complete subclasses."
        end
        return {
            classID = classDef.id,
            subClassID = subDef.id,
            classSlug = classDef.slug,
            subSlug = subDef.slug,
            label = "@" .. classDef.slug .. "/" .. subDef.slug,
        }
    end

    return {
        classID = classDef.id,
        classSlug = classDef.slug,
        label = "@" .. classDef.slug,
    }
end

local function findNode(nodes, segment)
    for _, node in ipairs(nodes or {}) do
        if node.slug == segment then
            return node
        end
        for _, alias in ipairs(node.aliases or {}) do
            if alias == segment then
                return node
            end
        end
    end
end

local function resolveTreeNode(parts)
    local nodes = Categories.Tree()
    local node
    for _, part in ipairs(parts) do
        node = findNode(nodes, part)
        if not node then
            return nil
        end
        nodes = node.children
    end
    if not node or not node.searchable then
        return nil
    end
    local filters = copyFilters(node.filters)
    if #filters == 0 then
        return nil
    end
    local first = filters[1]
    return {
        classID = first.classID,
        subClassID = first.subClassID,
        inventoryType = first.inventoryType,
        filters = filters,
        classSlug = parts[1],
        subSlug = parts[#parts],
        path = node.path,
        name = node.name,
        label = node.label,
    }
end

function Categories.Resolve(input)
    local body = normalize(input)
    if body:sub(1, 1) == "@" then
        body = body:sub(2)
    end
    if body == "" then
        return nil, "Enter a category after @, for example @weapon."
    end
    local parts = splitPath(body)
    for _, part in ipairs(parts) do
        if part == "" then
            return nil, "Use @class or @class/subclass."
        end
    end

    local legacyCategory, legacyErr = resolveLegacy(body)
    if legacyCategory then
        return legacyCategory
    end
    local treeCategory = resolveTreeNode(parts)
    if treeCategory then
        return treeCategory
    end
    if #parts > 2 then
        return nil, "Unknown category path '@" .. body .. "'. Type @ to complete the category tree."
    end
    return nil, legacyErr
end

--- Parse a leading @category qualifier. Returns nil when the input has no qualifier.
function Categories.ParseInput(text)
    local raw = stripInput(text)
    if raw:sub(1, 1) ~= "@" then
        return nil
    end
    local token, remainder = raw:match("^(@%S+)%s*(.*)$")
    local body = normalize(token and token:sub(2) or "")
    if body == "" then
        return nil, "Enter a category after @, for example @weapon."
    end
    if CLEAR_TOKENS[body] then
        return {
            action = "clear",
            remainder = trim(remainder),
        }
    end
    local category, err = Categories.Resolve(body)
    if not category then
        return nil, err
    end
    return {
        action = "category",
        category = category,
        remainder = trim(remainder),
    }
end

function Categories.ToFilters(category)
    if type(category) ~= "table" then
        return {}
    end
    if type(category.filters) == "table" and #category.filters > 0 then
        local result = copyFilters(category.filters)
        if #result > 0 then
            return result
        end
    end
    if type(category.classID) ~= "number" then
        return {}
    end
    local filter = { classID = category.classID }
    if type(category.subClassID) == "number" then
        filter.subClassID = category.subClassID
    end
    if type(category.inventoryType) == "number" then
        filter.inventoryType = category.inventoryType
    end
    return { filter }
end

function Categories.ToFilter(category)
    local filters = Categories.ToFilters(category)
    return filters[1]
end

function Categories.Tree()
    return buildBlizzardTree() or buildApiTree() or buildLegacyTree()
end

function Categories.FindPath(category)
    if type(category) ~= "table" then
        return nil
    end
    if type(category.path) == "string" and category.path ~= "" then
        return category.path
    end
    local classID = category.classID
    local subClassID = category.subClassID
    local inventoryType = category.inventoryType
    if type(classID) ~= "number" then
        return nil
    end
    local bestPath
    local bestDepth
    local function visit(nodes, depth)
        for _, node in ipairs(nodes or {}) do
            local match = false
            if subClassID == nil then
                if depth == 0 then
                    for _, filter in ipairs(node.filters or {}) do
                        if filter.classID == classID then
                            match = true
                            break
                        end
                    end
                end
            else
                for _, filter in ipairs(node.filters or {}) do
                    if filter.classID == classID and filter.subClassID == subClassID then
                        if inventoryType == nil then
                            if filter.inventoryType == nil then
                                match = true
                                break
                            end
                        elseif filter.inventoryType == inventoryType then
                            match = true
                            break
                        end
                    end
                end
            end
            if match and (bestDepth == nil or depth > bestDepth) then
                bestPath = node.path
                bestDepth = depth
            end
            visit(node.children, depth + 1)
        end
    end
    visit(Categories.Tree(), 0)
    return bestPath
end


local function appendUnique(results, seen, candidate)
    local key = candidate:lower()
    if not seen[key] then
        seen[key] = true
        results[#results + 1] = candidate
    end
end

local function completeTree(lower)
    local body = lower:sub(2)
    local parts = splitPath(body)
    local partial = parts[#parts] or ""
    local prefixParts = {}
    for index = 1, #parts - 1 do
        prefixParts[#prefixParts + 1] = parts[index]
    end
    local nodes = Categories.Tree()
    for _, part in ipairs(prefixParts) do
        local node = findNode(nodes, part)
        if not node then
            return {}
        end
        nodes = node.children
    end
    local typedPrefix = "@"
    if #prefixParts > 0 then
        typedPrefix = "@" .. table.concat(prefixParts, "/") .. "/"
    end
    local results = {}
    local seen = {}
    for _, node in ipairs(nodes or {}) do
        local forms = {}
        if type(node.slug) == "string" and node.slug ~= "" then
            forms[#forms + 1] = node.slug
        end
        for _, alias in ipairs(node.aliases or {}) do
            forms[#forms + 1] = alias
        end
        for _, form in ipairs(forms) do
            if form:sub(1, #partial) == partial then
                appendUnique(results, seen, typedPrefix .. form)
            end
        end
    end
    table.sort(results, function(left, right)
        if #left == #right then
            return left < right
        end
        return #left < #right
    end)
    return results
end

function Categories.Complete(text)
    local raw = stripInput(text)
    if raw:sub(1, 1) ~= "@" or raw:find("%s") then
        return {}
    end
    local lower = raw:lower()
    local results = {}
    local seen = {}
    for _, candidate in ipairs(completeTree(lower)) do
        appendUnique(results, seen, candidate)
    end
    local slash = lower:find("/", 1, true)
    if slash then
        local classPart = lower:sub(2, slash - 1)
        local classDef = classBySlug[normalize(classPart)]
        if classDef then
            local prefix = "@" .. classDef.slug .. "/"
            for _, sub in ipairs(classDef.subclasses) do
                local candidate = prefix .. sub.slug
                if candidate:sub(1, #lower) == lower then
                    appendUnique(results, seen, candidate)
                end
            end
        end
        return results
    end

    for _, classDef in ipairs(CLASS_DEFS) do
        local candidate = "@" .. classDef.slug
        if candidate:sub(1, #lower) == lower then
            appendUnique(results, seen, candidate)
        end
    end
    local clear = "@clear"
    if clear:sub(1, #lower) == lower then
        appendUnique(results, seen, clear)
    end
    return results
end

return Categories
