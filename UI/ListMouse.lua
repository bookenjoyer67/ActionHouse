local ADDON_NAME, ns = ...

local List = ns.UI.List

local function canUseRowMouse(self)
    local state = self.state
    local ui = ns.UI
    if not state or state.paused or state.keytest then
        return false
    end
    if not ui or not ui.IsShown or not ui:IsShown() then
        return false
    end
    if ui.IsPromptOpen and ui:IsPromptOpen() then
        return false
    end
    return state.mode == "NORMAL" or state.mode == "VISUAL"
end

local function mouseLeftDown()
    local fn = rawget(_G, "IsMouseButtonDown")
    if type(fn) == "function" then
        return fn("LeftButton") and true or false
    end
    return true
end

function List:RefreshMouseSelection()
    self:Refresh()
    if ns.UI and ns.UI.RefreshDetails then
        ns.UI:RefreshDetails()
    end
end

function List:SelectRow(index, focus)
    local state = self.state
    state:StopVisual()
    state:SetCursor(index)
    self:Refresh()
    if ns.UI then
        if ns.UI.RefreshDetails then
            ns.UI:RefreshDetails()
        end
        if focus and ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
    end
end

function List:StartMouseDrag(index)
    if self.mouseDrag then
        self.mouseDrag.origin = index
        self.mouseDrag.visual = false
    else
        self.mouseDrag = { origin = index, visual = false }
    end
    if self.frame and self.frame.SetScript then
        self.frame:SetScript("OnUpdate", function()
            self:UpdateMouseDrag()
        end)
    end
end

function List:EndMouseDrag()
    if not self.mouseDrag then
        return
    end
    self.mouseDrag = nil
    if self.frame and self.frame.SetScript then
        self.frame:SetScript("OnUpdate", nil)
    end
end

function List:UpdateMouseDrag()
    if not self.mouseDrag then
        return
    end
    if not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
    end
end

function List:ExtendMouseDrag(index)
    local drag = self.mouseDrag
    local state = self.state
    if not drag then
        return
    end
    if not index or not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
        return
    end
    if not drag.visual then
        if index == drag.origin then
            return
        end
        drag.visual = true
        state:StartVisualAt(drag.origin, index)
    else
        state:SetCursor(index)
    end
    self:RefreshMouseSelection()
end

function List:HandleRowMouseDown(row, button)
    -- Any new press supersedes a drag whose mouse-up was lost (row refreshed,
    -- cursor moved off the row, or focus changed between down and up).
    self:EndMouseDrag()
    local index = row and row.dataIndex
    if not index or not canUseRowMouse(self) then
        return
    end
    if ns.Keys.IsLeftClick(button) then
        self:SelectRow(index, true)
        self:StartMouseDrag(index)
    elseif ns.Keys.IsRightClick(button) then
        self:HandleRowRightClick(index)
    end
end

function List:HandleRowMouseUp(_, button)
    if ns.Keys.IsLeftClick(button) and self.mouseDrag then
        self:EndMouseDrag()
    end
end

function List:HandleRowDragEnter(row)
    if not self.mouseDrag then
        return
    end
    if not canUseRowMouse(self) or not mouseLeftDown() then
        self:EndMouseDrag()
        return
    end
    if row and row.dataIndex then
        self:ExtendMouseDrag(row.dataIndex)
    end
end

function List:HandleRowRightClick(index)
    local state = self.state
    local tab = state.tab
    local pluginTab = ns.UI and type(ns.UI.GetPluginTab) == "function" and ns.UI:GetPluginTab(tab) or nil
    if tab ~= "buy" and tab ~= "sell" and tab ~= "owned" and not pluginTab then
        return
    end
    if state.mode == "VISUAL" then
        local from, to = state:GetVisualRange()
        if index < from or index > to then
            state:StopVisual()
            state:SetCursor(index)
        end
    else
        state:SetCursor(index)
    end
    self:Refresh()
    if ns.UI then
        if ns.UI.RefreshDetails then
            ns.UI:RefreshDetails()
        end
        if ns.UI.FocusKeys then
            ns.UI:FocusKeys()
        end
        if ns.UI.MouseContextAction then
            ns.UI:MouseContextAction()
        end
    end
end

function List:CancelMouseDrag()
    self:EndMouseDrag()
end

ns.UI.ListMouse = {
    canUseRowMouse = canUseRowMouse,
    mouseLeftDown = mouseLeftDown,
}
