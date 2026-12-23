local ADDON_NAME, ns = ...
local Categories = {}

ns.Categories = Categories

local function enumClass(name, fallback)
    local enum = rawget(_G, "Enum")
    local classes = enum and enum.ItemClass
    if classes and type(classes[name]) == "number" then
        return classes[name]
    end
    return fallback
end

local CLASS_DEFS = {
    {
        name = "Consumable",
        id = 0,
        slug = "consumable",
        aliases = { "consumables" },
        subclasses = {
            { id = 0, slug = "generic", aliases = { "explosives", "devices", "explosives-and-devices" } },
            { id = 1, slug = "potion", aliases = { "potions" } },
            { id = 2, slug = "elixir", aliases = { "elixirs" } },
            { id = 3, slug = "flask", aliases = { "flasks", "phial", "phials", "flasks-and-phials" } },
            { id = 4, slug = "scroll", aliases = { "scrolls" } },
            { id = 5, slug = "food", aliases = { "foods", "food-and-drink", "food-drink", "fooddrink" } },
            { id = 6, slug = "item-enhancement", aliases = { "item-enhancements", "enhancement" } },
            { id = 7, slug = "bandage", aliases = { "bandages" } },
            { id = 8, slug = "other" },
            { id = 9, slug = "vantus-rune", aliases = { "vantus-runes" } },
            { id = 10, slug = "utility-curio", aliases = { "utility-curios" } },
            { id = 11, slug = "combat-curio", aliases = { "combat-curios" } },
            { id = 12, slug = "relic", aliases = { "relics" } },
            { id = 13, slug = "draught", aliases = { "draughts" } },
            { id = 14, slug = "device", aliases = { "devices" } },
            { id = 15, slug = "temporary-item-enhancement", aliases = { "temporary-enhancement" } },
        },
    },
    {
        name = "Container",
        id = 1,
        slug = "container",
        aliases = { "containers" },
        subclasses = {
            { id = 0, slug = "bag", aliases = { "bags" } },
            { id = 1, slug = "soul-bag", aliases = { "soul", "soul-bags" } },
            { id = 2, slug = "herb-bag", aliases = { "herb", "herb-bags" } },
            { id = 3, slug = "enchanting-bag", aliases = { "enchanting", "enchanting-bags" } },
            { id = 4, slug = "engineering-bag", aliases = { "engineering", "engineering-bags" } },
            { id = 5, slug = "gem-bag", aliases = { "gem", "gem-bags" } },
            { id = 6, slug = "mining-bag", aliases = { "mining", "mining-bags" } },
            { id = 7, slug = "leatherworking-bag", aliases = { "leatherworking", "leatherworking-bags" } },
            { id = 8, slug = "inscription-bag", aliases = { "inscription", "inscription-bags" } },
            { id = 9, slug = "tackle-box", aliases = { "tacklebox", "tackle-boxes" } },
            { id = 10, slug = "cooking-bag", aliases = { "cooking", "cooking-bags" } },
            { id = 11, slug = "reagent-bag", aliases = { "reagent", "reagent-bags" } },
        },
    },
    {
        name = "Weapon",
        id = 2,
        slug = "weapon",
        aliases = { "weapons" },
        subclasses = {
            { id = 0, slug = "axe-1h", aliases = { "1h-axe", "one-handed-axe", "one-handed-axes" } },
            { id = 1, slug = "axe-2h", aliases = { "2h-axe", "two-handed-axe", "two-handed-axes" } },
            { id = 2, slug = "bow", aliases = { "bows" } },
            { id = 3, slug = "gun", aliases = { "guns" } },
            { id = 4, slug = "mace-1h", aliases = { "1h-mace", "one-handed-mace", "one-handed-maces" } },
            { id = 5, slug = "mace-2h", aliases = { "2h-mace", "two-handed-mace", "two-handed-maces" } },
            { id = 6, slug = "polearm", aliases = { "polearms" } },
            {
                id = 7,
                slug = "sword",
                aliases = { "swords", "sword-1h", "1h-sword", "one-handed-sword", "one-handed-swords" },
            },
            { id = 8, slug = "sword-2h", aliases = { "2h-sword", "two-handed-sword", "two-handed-swords" } },
            { id = 9, slug = "warglaive", aliases = { "warglaives" } },
            { id = 10, slug = "staff", aliases = { "staves" } },
            { id = 11, slug = "bear-claw", aliases = { "bear-claws", "bearclaw" } },
            { id = 12, slug = "cat-claw", aliases = { "cat-claws", "catclaw" } },
            { id = 13, slug = "fist", aliases = { "fist-weapon", "fist-weapons", "unarmed" } },
            { id = 14, slug = "misc", aliases = { "miscellaneous", "generic" } },
            { id = 15, slug = "dagger", aliases = { "daggers" } },
            { id = 16, slug = "thrown" },
            { id = 17, slug = "spear", aliases = { "spears" } },
            { id = 18, slug = "crossbow", aliases = { "crossbows" } },
            { id = 19, slug = "wand", aliases = { "wands" } },
            { id = 20, slug = "fishing-pole", aliases = { "fishing-poles", "fishingpole", "fishing" } },
        },
    },
    {
        name = "Gem",
        id = 3,
        slug = "gem",
        aliases = { "gems" },
        subclasses = {
            { id = 0, slug = "intellect", aliases = { "red" } },
            { id = 1, slug = "agility", aliases = { "blue" } },
            { id = 2, slug = "strength", aliases = { "yellow" } },
            { id = 3, slug = "stamina", aliases = { "purple" } },
            { id = 4, slug = "spirit", aliases = { "green" } },
            { id = 5, slug = "critical-strike", aliases = { "crit", "orange" } },
            { id = 6, slug = "mastery", aliases = { "meta" } },
            { id = 7, slug = "haste", aliases = { "simple" } },
            { id = 8, slug = "versatility", aliases = { "prismatic" } },
            { id = 9, slug = "other" },
            { id = 10, slug = "multi-stats", aliases = { "multi-stat", "multiple-stats" } },
            { id = 11, slug = "artifact-relic", aliases = { "artifact-relics" } },
        },
    },
    {
        name = "Armor",
        id = 4,
        slug = "armor",
        aliases = { "armors", "armour" },
        subclasses = {
            { id = 0, slug = "misc", aliases = { "miscellaneous", "generic" } },
            { id = 1, slug = "cloth" },
            { id = 2, slug = "leather" },
            { id = 3, slug = "mail" },
            { id = 4, slug = "plate" },
            { id = 5, slug = "cosmetic" },
            { id = 6, slug = "shield", aliases = { "shields" } },
            { id = 7, slug = "libram", aliases = { "librams" } },
            { id = 8, slug = "idol", aliases = { "idols" } },
            { id = 9, slug = "totem", aliases = { "totems" } },
            { id = 10, slug = "sigil", aliases = { "sigils" } },
            { id = 11, slug = "relic", aliases = { "relics" } },
        },
    },
    {
        name = "Reagent",
        id = 5,
        slug = "reagent",
        aliases = { "reagents" },
        subclasses = {
            { id = 0, slug = "reagent", aliases = { "reagents" } },
            { id = 1, slug = "keystone", aliases = { "keystones" } },
            { id = 2, slug = "context-token", aliases = { "context-tokens" } },
        },
    },
    {
        name = "Projectile",
        id = 6,
        slug = "projectile",
        aliases = { "projectiles" },
        subclasses = {},
    },
    {
        name = "Tradegoods",
        id = 7,
        slug = "trade-goods",
        aliases = { "tradegoods", "tradeskill", "trade-skill", "trade-skills" },
        subclasses = {
            { id = 0, slug = "generic", aliases = { "trade-goods", "tradegoods" } },
            { id = 1, slug = "parts", aliases = { "part" } },
            { id = 2, slug = "explosives", aliases = { "explosive" } },
            { id = 3, slug = "devices", aliases = { "device" } },
            { id = 4, slug = "jewelcrafting", aliases = { "jc" } },
            { id = 5, slug = "cloth" },
            { id = 6, slug = "leather" },
            { id = 7, slug = "metal-stone", aliases = { "metal-and-stone", "metal-stones", "ore", "ores" } },
            { id = 8, slug = "cooking", aliases = { "meat" } },
            { id = 9, slug = "herb", aliases = { "herbs" } },
            { id = 10, slug = "elemental", aliases = { "elementals" } },
            { id = 11, slug = "other" },
            { id = 12, slug = "enchanting" },
            { id = 13, slug = "materials", aliases = { "material" } },
            { id = 14, slug = "item-enhancement", aliases = { "item-enchantment" } },
        },
    },
    {
        name = "ItemEnhancement",
        id = 8,
        slug = "item-enhancement",
        aliases = { "item-enhancements", "enhancement", "enhancements" },
        subclasses = {},
    },
    {
        name = "Recipe",
        id = 9,
        slug = "recipe",
        aliases = { "recipes" },
        subclasses = {
            { id = 0, slug = "book", aliases = { "books" } },
            { id = 1, slug = "leatherworking" },
            { id = 2, slug = "tailoring" },
            { id = 3, slug = "engineering" },
            { id = 4, slug = "blacksmithing" },
            { id = 5, slug = "cooking" },
            { id = 6, slug = "alchemy" },
            { id = 7, slug = "first-aid", aliases = { "firstaid" } },
            { id = 8, slug = "enchanting" },
            { id = 9, slug = "fishing" },
            { id = 10, slug = "jewelcrafting" },
            { id = 11, slug = "inscription" },
        },
    },
    {
        name = "Questitem",
        id = 12,
        slug = "quest",
        aliases = { "quests", "quest-item", "quest-items", "questitem", "questitems" },
        subclasses = {},
    },
    {
        name = "Key",
        id = 13,
        slug = "key",
        aliases = { "keys" },
        subclasses = {},
    },
    {
        name = "Miscellaneous",
        id = 15,
        slug = "miscellaneous",
        aliases = { "misc" },
        subclasses = {
            { id = 0, slug = "junk" },
            { id = 1, slug = "reagent", aliases = { "reagents" } },
            { id = 2, slug = "companion-pet", aliases = { "companion-pets", "pet" } },
            { id = 3, slug = "holiday", aliases = { "holidays" } },
            { id = 4, slug = "other" },
            { id = 5, slug = "mount", aliases = { "mounts" } },
            { id = 6, slug = "mount-equipment", aliases = { "mount-equip" } },
        },
    },
    {
        name = "Glyph",
        id = 16,
        slug = "glyph",
        aliases = { "glyphs" },
        subclasses = {},
    },
    {
        name = "Battlepet",
        id = 17,
        slug = "battle-pet",
        aliases = { "battle-pets", "battlepet", "battlepets", "pet", "pets" },
        subclasses = {},
    },
    {
        name = "Profession",
        id = 19,
        slug = "profession",
        aliases = { "professions" },
        subclasses = {
            { id = 0, slug = "blacksmithing" },
            { id = 1, slug = "leatherworking" },
            { id = 2, slug = "alchemy" },
            { id = 3, slug = "herbalism" },
            { id = 4, slug = "cooking" },
            { id = 5, slug = "mining" },
            { id = 6, slug = "tailoring" },
            { id = 7, slug = "engineering" },
            { id = 8, slug = "enchanting" },
            { id = 9, slug = "fishing" },
            { id = 10, slug = "skinning" },
            { id = 11, slug = "jewelcrafting" },
            { id = 12, slug = "inscription" },
            { id = 13, slug = "archaeology" },
        },
    },
    {
        name = "Housing",
        id = 20,
        slug = "housing",
        subclasses = {},
    },
}

local CLEAR_TOKENS = {
    clear = true,
    all = true,
    any = true,
    none = true,
}

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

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
local legacySubByKey = {}

for _, def in ipairs(CLASS_DEFS) do
    def.id = enumClass(def.name, def.id)
    addAliases(classBySlug, def, def.aliases)
    legacyClassById[def.id] = def
    local subMap = {}
    for _, sub in ipairs(def.subclasses) do
        addAliases(subMap, sub, sub.aliases)
        legacySubByKey[def.id .. ":" .. tostring(sub.id)] = sub
    end
    subclassesByClass[def] = subMap
end

local SLOT_ALIASES = {
    feet = { "boots" },
    hands = { "gloves" },
    wrist = { "bracers" },
    legs = { "pants" },
    waist = { "belt" },
    head = { "helm" },
}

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
    local auction = rawget(_G, "C_AuctionHouse")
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

function Categories.GuideLines()
    return {
        "Syntax: @path from the Blizzard category tree, then optional text",
        '@armor/mail/feet boots    mail boots matching "boots"',
        "@armor/mail/feet         all mail boots (Feet slot)",
        "@armor/mail/boots        boots alias for the Feet slot",
        "@clear boots             remove category, keep text",
    }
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
