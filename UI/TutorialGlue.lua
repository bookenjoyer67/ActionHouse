local ADDON_NAME, ns = ...
local UI = ns.UI or {}

ns.UI = UI

local function S(value)
    return ns.Fonts:Scale(value)
end

function UI:SetTutorialInset(active)
    active = active == true
    if self.tutorialInset == active and not active then
        return
    end
    local changed = self.tutorialInset ~= active
    self.tutorialInset = active
    if self.content then
        local insetTop = S(225)
        if self.tutorialPanel and self.tutorialPanel.GetContentInset then
            insetTop = self.tutorialPanel:GetContentInset()
        end
        local frameHeight = self.frame and self.frame.GetHeight and self.frame:GetHeight() or 0
        if active and frameHeight > 0 then
            local maxInset = math.max(S(77), frameHeight - S(86) - S(30))
            insetTop = math.min(insetTop, maxInset)
        end
        local top = active and -insetTop or -S(77)
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", S(10), top)
        self.content:SetPoint("TOPRIGHT", -S(10), top)
        self.content:SetPoint("BOTTOMLEFT", S(10), S(86))
        self.content:SetPoint("BOTTOMRIGHT", -S(10), S(86))
    end
    if self.frame and self.frame:IsShown() and self.state and self.list then
        self:Refresh()
        if changed then
            self.tutorialLayoutSeq = (self.tutorialLayoutSeq or 0) + 1
            local seq = self.tutorialLayoutSeq
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if self.tutorialLayoutSeq ~= seq then
                        return
                    end
                    if self.frame and self.frame:IsShown() and self.state and self.list then
                        self:Refresh()
                    end
                end)
            end
        end
    end
end

function UI:SyncTutorialView()
    if not self.state then
        return
    end
    local current = {
        tab = self.state.tab,
        cursor = self.state.cursor,
        visual = self.state.visualAnchor ~= nil,
    }
    local previous = self.tutorialView
    self.tutorialView = current
    if not previous or not ns.Tutorial then
        return
    end
    if previous.tab ~= current.tab then
        ns.Tutorial:Notify("tab_changed", { tab = current.tab, previous = previous.tab })
    elseif previous.cursor ~= current.cursor then
        ns.Tutorial:Notify("cursor_moved", {
            cursor = current.cursor,
            previous = previous.cursor,
            delta = current.cursor - previous.cursor,
            tab = current.tab,
            visual = current.visual,
        })
    end
    if previous.visual ~= current.visual then
        ns.Tutorial:Notify(current.visual and "visual_started" or "visual_stopped", { tab = current.tab })
    end
end

function UI:ResetTutorialBaseline()
    self.tutorialView = nil
    if self.state then
        self.tutorialView = {
            tab = self.state.tab,
            cursor = self.state.cursor,
            visual = self.state.visualAnchor ~= nil,
        }
    end
end

function UI:ShowTutorialCoach(view)
    if self.tutorialPanel then
        self.tutorialPanel:ShowCoach(view)
    end
end

function UI:HideTutorialCoach()
    if self.tutorialPanel then
        self.tutorialPanel:HideCoach()
    end
end

function UI:ShowTutorialHub(view)
    if self.tutorialPanel then
        self.tutorialPanel:ShowHub(view)
    end
end

function UI:HideTutorialHub()
    if self.tutorialPanel then
        self.tutorialPanel:HideHub()
    end
end

function UI:HideTutorialAll()
    if self.tutorialPanel then
        self.tutorialPanel:HideAll()
    end
end

function UI:CaptureTutorialOrigin()
    local ahOpen = ns.Compat:IsAuctionHouseOpen() and true or false
    return {
        shown = self:IsShown(),
        demo = self.state.demo == true,
        live = self.state.live == true and self.state.demo ~= true,
        ahOpen = ahOpen,
        tab = self.state.tab,
        search = self.state.search or "",
        filter = self.state.filter or "",
        sort = { field = self.state.sort.field, asc = self.state.sort.asc },
        cursor = self.state.cursor,
        top = self.state.top,
    }
end

function UI:EnterTutorialDemo(tab)
    if not self:CanUse() then
        return false, "ActionHouse cannot open in combat."
    end
    if self.prompt and self.prompt:IsShown() then
        self.prompt:Close(false)
    end
    if self.confirm and self.confirm:IsShown() then
        self.confirm:Close()
    end
    if self.sellForm and self.sellForm:IsShown() then
        self.sellForm:Hide()
    end
    if self.themePicker and self.themePicker:IsShown() then
        self.themePicker:Hide()
    end
    if self.historyPanel and self.historyPanel:IsShown() then
        self.historyPanel:Hide()
    end
    if self.filtersPanel and self.filtersPanel:IsShown() then
        self.filtersPanel:Hide(true)
    end
    if self.help and self.help:IsShown() then
        self.help:Hide()
    end
    self.state.search = ""
    self.state.filter = ""
    self.state.sort.field = "price"
    self.state.sort.asc = true
    self.state.visualAnchor = nil
    self.state.count = ""
    self.state.pending = ""
    self:ShowDemo(tab or "buy")
    self.state.cursor = 1
    self.state.top = 1
    self:Refresh()
    self:ResetTutorialBaseline()
    return true
end

function UI:RestoreTutorialOrigin(origin)
    if not origin then
        return
    end
    if not origin.shown then
        self:Hide()
        return
    end
    if origin.live then
        if origin.ahOpen and ns.Compat:IsAuctionHouseOpen() then
            self:ShowReal()
            if origin.tab and origin.tab ~= "buy" and self:TabAvailable(origin.tab) then
                self:SetTab(origin.tab)
            end
        else
            self:Hide()
        end
    elseif origin.demo then
        self.state.search = origin.search or ""
        self.state.filter = origin.filter or ""
        self.state.sort.field = (origin.sort and origin.sort.field) or "price"
        self.state.sort.asc = origin.sort == nil and true or origin.sort.asc ~= false
        self:ShowDemo(origin.tab or "buy")
        if origin.cursor then
            self.state:SetCursor(origin.cursor)
        end
        if origin.top then
            self.state.top = origin.top
        end
        self:Refresh()
    else
        self:Hide()
    end
    self:ResetTutorialBaseline()
end

function UI:AutoStartTutorialOnLogin()
    if not ns.Tutorial or not ns.Tutorial:ShouldPrompt() then
        return false
    end
    self:Init()
    if not self:CanUse() then
        return false
    end
    return ns.Tutorial:PresentWelcome()
end

function UI:MaybeShowTutorialWelcome()
    if not ns.Tutorial or not self:IsShown() or self.state.demo or self.state.keytest then
        return false
    end
    if self.state.mode ~= "NORMAL" or self:IsPromptOpen() then
        return false
    end
    if
        (self.confirm and self.confirm:IsShown())
        or (self.sellForm and self.sellForm:IsShown())
        or (self.help and self.help:IsShown())
        or (self.themePicker and self.themePicker:IsShown())
        or (self.historyPanel and self.historyPanel:IsShown())
        or (self.board and self.board:IsShown())
        or (self.settingsPanel and self.settingsPanel:IsShown())
        or (self.pluginsPanel and self.pluginsPanel:IsShown())
    then
        return false
    end
    if ns.Tutorial:ShouldPrompt() then
        return ns.Tutorial:PresentWelcome()
    end
    return false
end
