local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local shiftDown = ns.Compat.IsShiftDown

function UI:SetUpdateDriver(active)
    if not self.frame then
        return
    end
    active = active == true
    if self.updateDriverActive == active then
        return
    end
    self.updateDriverActive = active
    if active then
        self.frame:SetScript("OnUpdate", function(_, elapsed)
            self:OnUpdate(elapsed)
        end)
    else
        self.frame:SetScript("OnUpdate", nil)
    end
end

function UI:IsUpdateDriverNeeded(shiftKnown)
    if not self.frame or not self.frame:IsShown() then
        return false
    end
    if self.themeGag then
        return true
    end
    if self.scanOverlay and self.scanOverlay:IsShown() then
        return true
    end
    if not self.state or self.state.demo then
        return false
    end
    local shift = type(shiftKnown) == "boolean" and shiftKnown or shiftDown()
    return self.shiftCompareState == true or shift
end

function UI:RefreshUpdateDriver(shiftKnown)
    self:SetUpdateDriver(self:IsUpdateDriverNeeded(shiftKnown))
end

function UI:StopPeriodicSync()
    self.periodicSyncSerial = nil
end

function UI:StartPeriodicSync()
    if self.periodicSyncSerial or not C_Timer or not C_Timer.After then
        return
    end
    local serial = {}
    self.periodicSyncSerial = serial
    local function tick()
        if self.periodicSyncSerial ~= serial then
            return
        end
        if not self.frame or not self.frame:IsShown() then
            self:StopPeriodicSync()
            return
        end
        self.periodicSyncTicks = (self.periodicSyncTicks or 0) + 1
        self:SyncScanState()
        local shift = shiftDown()
        if shift or shift ~= self.shiftCompareState then
            self:UpdateShiftComparison(shift)
        end
        self:RefreshUpdateDriver(shift)
        if self.periodicSyncTicks % 50 == 0 and ns.Scan and ns.Scan.CheckPeriodic then
            ns.Scan:CheckPeriodic()
        end
        C_Timer.After(0.1, tick)
    end
    C_Timer.After(0.1, tick)
end

function UI:OnUpdate(elapsed)
    if self.themeGag then
        self:UpdateThemeGag(elapsed)
    end
    if self.scanOverlay and self.scanOverlay:IsShown() then
        self:UpdateScanOverlay(elapsed)
    end
    local shown = self.frame and self.frame:IsShown() and self.state and not self.state.demo
    local shift
    if shown then
        shift = shiftDown()
        if shift or shift ~= self.shiftCompareState then
            self:UpdateShiftComparison(shift)
        end
    elseif self.shiftCompareState then
        self:ClearShiftComparison()
        self.shiftCompareState = false
    end
    self:RefreshUpdateDriver(shift)
end
