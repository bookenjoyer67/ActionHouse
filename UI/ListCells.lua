local ADDON_NAME, ns = ...

ns.UI = ns.UI or {}
local List = ns.UI.List or {}
List.__index = List
ns.UI.List = List

local ROW_HEIGHT = 18
local GAP = 4
local ICON_SIZE = 16

local COLORS = ns.Theme:Current()

local internal = List.internal or {}
List.internal = internal
internal.COLORS = COLORS
internal.GAP = GAP
internal.ICON_SIZE = ICON_SIZE

local QUALITY_FALLBACK = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 1.0, 1.0, 1.0 },
    [2] = { 0.12, 1.0, 0.0 },
    [3] = { 0.0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.0, 0.5, 0.0 },
    [6] = { 0.9, 0.8, 0.5 },
    [7] = { 0.9, 0.8, 0.5 },
}

local function S(value)
    return ns.Fonts:Scale(value)
end

local function rowHeight()
    return S(ROW_HEIGHT)
end

local function nameIndent()
    return S(ICON_SIZE) + S(GAP)
end

local function qualityColor(quality)
    local override = COLORS.quality and COLORS.quality[quality]
    if override and override[1] then
        return override[1], override[2], override[3]
    end
    local entry = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    if entry and entry.color then
        return entry.color.r, entry.color.g, entry.color.b
    end
    local fallback = QUALITY_FALLBACK[quality] or QUALITY_FALLBACK[1]
    return fallback[1], fallback[2], fallback[3]
end

local function shortText(text, maxBytes)
    text = tostring(text or "")
    if #text <= maxBytes then
        return text
    end
    return text:sub(1, math.max(1, maxBytes - 3)) .. "..."
end

local function kindText(kind)
    if kind == "commodity" then
        return "commodity"
    elseif kind == "item" then
        return "item"
    end
    return tostring(kind or "")
end

local function moneyText(value)
    local number = tonumber(value)
    if not number or number <= 0 then
        return ""
    end
    return ns.Money.FormatShort(number)
end

local function isCommodityRow(row)
    return row ~= nil and (row.kind == "commodity" or row.view == "commodity")
end

local function usesBuyoutColumn(row)
    return isCommodityRow(row) or (row ~= nil and row.view == "browse")
end

local function commodityPrice(row)
    if not row then
        return nil
    end
    local number = tonumber(row.price)
    if number and number > 0 then
        return number
    end
    number = tonumber(row.unitPrice)
    if number and number > 0 then
        return number
    end
    number = tonumber(row.buyout)
    if number and number > 0 then
        return number
    end
    return nil
end

local function blendColor(red, green, blue, overlay)
    local alpha = overlay[4] or 1
    local inverse = 1 - alpha
    return red * inverse + overlay[1] * alpha, green * inverse + overlay[2] * alpha, blue * inverse + overlay[3] * alpha
end

local function setTextureColor(texture, cache, color, alphaOverride)
    local red, green, blue = color[1], color[2], color[3]
    local alpha = alphaOverride or color[4] or 1
    if cache[1] ~= red or cache[2] ~= green or cache[3] ~= blue or cache[4] ~= alpha then
        texture:SetColorTexture(red, green, blue, alpha)
        cache[1], cache[2], cache[3], cache[4] = red, green, blue, alpha
    end
end

local function cellText(key, row, slot, cursor)
    if key == "index" then
        if slot == cursor then
            return tostring(slot)
        end
        return tostring(math.abs(slot - (cursor or slot)))
    elseif key == "name" then
        local favorite = false
        if
            ns.Auction
            and ns.Auction.IsRowFavorite
            and (row.view == "browse" or row.view == "commodity" or row.view == "item" or row.view == "upgrade")
        then
            favorite = ns.Auction:IsRowFavorite(row) and true or false
        end
        local text = shortText(row.name, favorite and 50 or 54)
        if favorite then
            text = "* " .. text
        end
        if row.valueText and row.valueText ~= "" then
            text = text .. " " .. tostring(row.valueText)
        end
        return text
    elseif key == "value" then
        return tostring(row.valueText or "")
    elseif key == "level" then
        return row.level and row.level > 0 and tostring(row.level) or ""
    elseif key == "qty" then
        return tostring(row.qty or row.quantity or "")
    elseif key == "price" then
        if usesBuyoutColumn(row) then
            return ""
        end
        return moneyText(row.bid or row.price)
    elseif key == "buyout" then
        if usesBuyoutColumn(row) then
            return moneyText(commodityPrice(row))
        end
        return moneyText(row.buyout)
    elseif key == "time" then
        return tostring(row.time or "")
    elseif key == "kind" then
        return kindText(row.kind)
    elseif key == "status" then
        return tostring(row.status or "")
    elseif key == "market" then
        return tostring(row.marketLabel or "")
    elseif key == "slot" then
        return tostring(row.slot or "")
    elseif key == "pct" then
        local pct = tonumber(row.pct)
        return pct and string.format("%+.0f%%", pct) or ""
    elseif key == "spec" then
        return shortText(row.specText, 28)
    elseif key == "replaces" then
        return shortText(row.replacesText, 36)
    elseif key == "upgrade" then
        return shortText(row.upgradeText, 14)
    elseif key == "buy" or key == "vendor" or key == "profit" or key == "typical" or key == "net" then
        return moneyText(row[key])
    elseif key == "source" then
        return tostring(row.source or "")
    end
    return tostring(row[key] or "")
end

local function cellColor(key, row, highlighted)
    local selectedText = COLORS.selectedText or COLORS.text
    if key == "index" then
        if highlighted then
            return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "name" then
        return qualityColor(row.quality or 1)
    elseif key == "price" or key == "buyout" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "value" then
        local pct = tonumber(row.valuePct)
        if pct and pct < 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        elseif pct and pct > 0 then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "pct" then
        return COLORS.green[1], COLORS.green[2], COLORS.green[3]
    elseif key == "slot" or key == "replaces" then
        if highlighted then
            return selectedText[1], selectedText[2], selectedText[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "spec" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "upgrade" then
        if (tonumber(row.gain) or 0) > 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.red[1], COLORS.red[2], COLORS.red[3]
    elseif key == "buy" or key == "vendor" or key == "typical" then
        return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
    elseif key == "profit" or key == "net" then
        if (tonumber(row[key]) or 0) > 0 then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.red[1], COLORS.red[2], COLORS.red[3]
    elseif key == "source" then
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "status" then
        local status = row.status
        if status == "sold" or status == "winning" or status == "ready" then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        elseif status == "outbid" or status == "expired" or status == "bound" then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        end
        if highlighted then
            return selectedText[1], selectedText[2], selectedText[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    elseif key == "market" then
        local code = tostring(row.marketCode or "")
        if code == "undercut" then
            return COLORS.red[1], COLORS.red[2], COLORS.red[3]
        elseif code == "competitive" then
            return COLORS.gold[1], COLORS.gold[2], COLORS.gold[3]
        elseif code == "best" then
            return COLORS.green[1], COLORS.green[2], COLORS.green[3]
        end
        return COLORS.dim[1], COLORS.dim[2], COLORS.dim[3]
    end
    return COLORS.text[1], COLORS.text[2], COLORS.text[3]
end

local function columnPad(column)
    if column.key == "index" then
        return S(-2)
    end
    return S(6)
end

ns.UI.ListCells = {
    S = S,
    rowHeight = rowHeight,
    nameIndent = nameIndent,
    qualityColor = qualityColor,
    shortText = shortText,
    kindText = kindText,
    moneyText = moneyText,
    isCommodityRow = isCommodityRow,
    usesBuyoutColumn = usesBuyoutColumn,
    commodityPrice = commodityPrice,
    blendColor = blendColor,
    setTextureColor = setTextureColor,
    cellText = cellText,
    cellColor = cellColor,
    columnPad = columnPad,
}
