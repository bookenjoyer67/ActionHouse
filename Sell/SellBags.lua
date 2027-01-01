local ADDON_NAME, ns = ...
local Sell = ns.Sell or {}

ns.Sell = Sell

local BAG_IDS = { 0, 1, 2, 3, 4, 5 }

local call = ns.Compat.CallAuction

local internal = Sell.internal or {}
Sell.internal = internal

local commodityStatus = internal.commodityStatus

function Sell:GetBagLocation(bag, slot)
    local itemLocation = rawget(_G, "ItemLocation")
    if not itemLocation or type(itemLocation.CreateFromBagAndSlot) ~= "function" then
        return nil
    end
    local location = itemLocation:CreateFromBagAndSlot(bag, slot)
    if not location or (location.IsValid and not location:IsValid()) then
        return nil
    end
    return location
end

function Sell:RefreshBags(reset)
    local shouldReset = reset == true
    if not self.active then
        return
    end

    local container = rawget(_G, "C_Container")
    if not container then
        self.rows = {}
        self:Changed(shouldReset)
        return
    end

    local rows = {}
    for _, bag in ipairs(BAG_IDS) do
        local slots = 0
        local ok, count = pcall(container.GetContainerNumSlots, bag)
        if ok then
            slots = tonumber(count) or 0
        end
        for slot = 1, slots do
            local infoOk, info = pcall(container.GetContainerItemInfo, bag, slot)
            if infoOk and type(info) == "table" and info.hyperlink and info.itemID then
                local location = self:GetBagLocation(bag, slot)
                if
                    location
                    and C_Item
                    and type(C_Item.DoesItemExist) == "function"
                    and C_Item.DoesItemExist(location)
                then
                    local validOk, valid = call("IsSellItemValid", location, false)
                    local kind = commodityStatus(location)
                    if validOk and valid and kind then
                        local postOk, available = call("GetAvailablePostCount", location)
                        available = postOk and tonumber(available) or 0
                        local stackCount = tonumber(info.stackCount) or 0
                        if available > 0 and stackCount > 0 then
                            local name, quality, link = ns.Auction:ItemDetails(info.itemID, info.hyperlink)
                            rows[#rows + 1] = {
                                view = "sell",
                                bag = bag,
                                slot = slot,
                                itemID = info.itemID,
                                itemLink = link or info.hyperlink,
                                name = name or info.hyperlink,
                                quality = info.quality or quality or 1,
                                qty = stackCount,
                                available = math.min(available, stackCount),
                                kind = kind,
                                status = "ready",
                                icon = info.iconFileID,
                            }
                        end
                    end
                end
            end
        end
    end

    table.sort(rows, function(left, right)
        if left.bag ~= right.bag then
            return left.bag < right.bag
        end
        return left.slot < right.slot
    end)

    self.rows = rows
    if ns.ItemIndex then
        ns.ItemIndex:ObserveRows(rows)
    end
    self:Changed(shouldReset)
end

local function sellTabVisible()
    local UI = ns.UI
    if not UI or type(UI.IsShown) ~= "function" or not UI:IsShown() then
        return false
    end
    local state = UI.state
    return state ~= nil and state.tab == "sell" and not state.demo
end

function Sell:ScheduleBagRefresh()
    if not self.active or self.posting or not sellTabVisible() then
        return
    end
    self.bagRefreshToken = (self.bagRefreshToken or 0) + 1
    local token = self.bagRefreshToken
    C_Timer.After(0.15, function()
        if self.bagRefreshToken == token and self.active and not self.posting and sellTabVisible() then
            self:RefreshBags(false)
        end
    end)
end

internal.sellTabVisible = sellTabVisible
