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

for _, def in ipairs(CLASS_DEFS) do
    def.id = enumClass(def.name, def.id)
    addAliases(classBySlug, def, def.aliases)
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

function Categories.Normalize(value)
    return normalize(value)
end

function Categories.IsQualifier(text)
    return stripInput(text):sub(1, 1) == "@"
end

function Categories.Resolve(input)
    local body = normalize(input)
    if body:sub(1, 1) == "@" then
        body = body:sub(2)
    end
    if body == "" then
        return nil, "Enter a category after @, for example @weapon."
    end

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

function Categories.ToFilter(category)
    if type(category) ~= "table" or type(category.classID) ~= "number" then
        return nil
    end
    local filter = { classID = category.classID }
    if type(category.subClassID) == "number" then
        filter.subClassID = category.subClassID
    end
    return filter
end

function Categories.Tree()
    local tree = {}
    for _, def in ipairs(CLASS_DEFS) do
        local subclasses = {}
        for _, sub in ipairs(def.subclasses) do
            subclasses[#subclasses + 1] = sub.slug
        end
        tree[#tree + 1] = {
            slug = def.slug,
            subclasses = subclasses,
        }
    end
    return tree
end

function Categories.GuideLines()
    return {
        "Syntax: @class or @class/subclass, then optional text (max 2 levels)",
        '@armor/mail boots    mail armor matching "boots"',
        "@armor/mail          all mail armor",
        "@armor/mail/boots    invalid: only one subclass level",
        "@clear boots         remove category, keep text",
    }
end

function Categories.Complete(text)
    local raw = stripInput(text)
    if raw:sub(1, 1) ~= "@" or raw:find("%s") then
        return {}
    end
    local lower = raw:lower()
    local results = {}
    local slash = lower:find("/", 1, true)
    if slash then
        local classPart = lower:sub(2, slash - 1)
        local classDef = classBySlug[normalize(classPart)]
        if not classDef then
            return results
        end
        local prefix = "@" .. classDef.slug .. "/"
        for _, sub in ipairs(classDef.subclasses) do
            local candidate = prefix .. sub.slug
            if candidate:sub(1, #lower) == lower then
                results[#results + 1] = candidate
            end
        end
        return results
    end

    for _, classDef in ipairs(CLASS_DEFS) do
        local candidate = "@" .. classDef.slug
        if candidate:sub(1, #lower) == lower then
            results[#results + 1] = candidate
        end
    end
    local clear = "@clear"
    if clear:sub(1, #lower) == lower then
        results[#results + 1] = clear
    end
    return results
end

return Categories
