local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local function combatBlocksSuppression(ui)
    if ui and ui.state and ui.state.paused then
        return true
    end
    local lockdown = rawget(_G, "InCombatLockdown")
    if type(lockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(lockdown)
    if not ok then
        return false
    end
    local compareOk, result = pcall(function()
        return value == true
    end)
    return compareOk and result == true
end

function UI:OwnsLiveAuctionHouseUI()
    -- state.live tracks live Buy search results, not whether ActionHouse owns
    -- the live auction house UI. Sell, Owned, Bids, and plugin tabs are also
    -- live and must keep Blizzard's auction house suppressed.
    return self.frame ~= nil
        and self.frame:IsShown()
        and self.state ~= nil
        and not self.state.demo
        and not self.state.keytest
end

local function widgetCall(widget, method, ...)
    local fn = widget and widget[method]
    if type(fn) ~= "function" then
        return false
    end
    local results = { pcall(fn, widget, ...) }
    if not results[1] then
        return false
    end
    return true, results[2]
end

local function widgetSetFlag(widget, method, enabled)
    local ok = widgetCall(widget, method, enabled)
    return ok and true or false
end

local function widgetChildren(widget)
    local getChildren = widget and widget.GetChildren
    if type(getChildren) ~= "function" then
        return nil
    end
    local results = { pcall(getChildren, widget) }
    if not results[1] then
        return nil
    end
    if #results == 2 then
        local value = results[2]
        if type(value) == "table" and value[1] == nil and next(value) == nil then
            return nil
        end
        return results, 2
    end
    return results, 2
end

local function isStaticPopupWidget(widget)
    local current = widget
    local seen = {}
    local staticPopup = rawget(_G, "StaticPopup")
    while current and not seen[current] do
        if current == staticPopup then
            return true
        end
        local getName = current.GetName
        if type(getName) == "function" then
            local ok, name = pcall(getName, current)
            if ok and type(name) == "string" and name:match("^StaticPopup") then
                return true
            end
        end
        local getParent = current.GetParent
        if type(getParent) ~= "function" then
            break
        end
        local ok, parent = pcall(getParent, current)
        if not ok or not parent or parent == current then
            break
        end
        seen[current] = true
        current = parent
    end
    return false
end

local function walkWidgetSubtree(root, visit)
    local stack = { root }
    local seen = {}
    while #stack > 0 do
        local widget = table.remove(stack)
        if widget and type(widget) == "table" and not seen[widget] then
            seen[widget] = true
            if not isStaticPopupWidget(widget) then
                visit(widget)
                local results, first = widgetChildren(widget)
                if results then
                    for index = first, #results do
                        local value = results[index]
                        if type(value) == "table" then
                            if value[1] ~= nil then
                                for childIndex = 1, #value do
                                    local child = value[childIndex]
                                    if child then
                                        stack[#stack + 1] = child
                                    end
                                end
                            elseif next(value) ~= nil then
                                stack[#stack + 1] = value
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Forever clients can return secret booleans from IsMouseEnabled /
-- IsMouseWheelEnabled on Blizzard frames; comparing them in addon-tainted code
-- throws. Best-effort suppression records widgets from EnableMouse(Wheel)
-- call success only (no getters) and restore re-enables the recorded flags.
-- The full-screen blocker and high ActionHouse root level provide the actual
-- click shield, so suppression never touches Blizzard widget strata/levels and
-- is never re-applied from click or focus handlers.
function UI:RestoreBlizzardAuctionHouseMouse()
    local records = self.blizzardMouseRecords
    if records then
        for index = #records, 1, -1 do
            local record = records[index]
            local widget = record.widget
            if widget then
                if record.mouse then
                    widgetSetFlag(widget, "EnableMouse", true)
                end
                if record.wheel then
                    widgetSetFlag(widget, "EnableMouseWheel", true)
                end
            end
            records[index] = nil
        end
        self.blizzardMouseRecords = nil
    end
    self.blizzardMouseRecordMap = nil
end

-- Never hide Blizzard's AuctionHouseFrame while ActionHouse is shown: its
-- OnHide handler calls C_AuctionHouse.CloseAuctionHouse(), which closes the
-- live auction house session. Make its widgets mouse-inert once on show as a
-- best-effort fallback and restore their mouse flags on hide; clicks are
-- shielded permanently by ActionHouse's root/blocker frame levels instead.
function UI:SuppressBlizzardAuctionHouse()
    if not self:OwnsLiveAuctionHouseUI() then
        return false
    end
    if combatBlocksSuppression(self) then
        return false
    end
    local frame = rawget(_G, "AuctionHouseFrame")
    if not frame then
        return false
    end
    local records = self.blizzardMouseRecords
    if not records then
        records = {}
        self.blizzardMouseRecords = records
    end
    local recordMap = self.blizzardMouseRecordMap
    if not recordMap then
        recordMap = {}
        self.blizzardMouseRecordMap = recordMap
    end
    walkWidgetSubtree(frame, function(widget)
        local record = recordMap[widget]
        if record then
            if record.mouse then
                widgetSetFlag(widget, "EnableMouse", false)
            end
            if record.wheel then
                widgetSetFlag(widget, "EnableMouseWheel", false)
            end
            return
        end
        local disabledMouse = widgetSetFlag(widget, "EnableMouse", false)
        local disabledWheel = widgetSetFlag(widget, "EnableMouseWheel", false)
        if disabledMouse or disabledWheel then
            records[#records + 1] = {
                widget = widget,
                mouse = disabledMouse or nil,
                wheel = disabledWheel or nil,
            }
            recordMap[widget] = records[#records]
        end
    end)
    return true
end
