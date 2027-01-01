local ADDON_NAME, ns = ...

local Board = ns.UI.Board
local internal = Board.internal

local colors = internal.colors
local setColor = internal.setColor
local shortMoney = internal.shortMoney
local ageText = internal.ageText
local rowColor = internal.rowColor
local ROW_COUNT = internal.ROW_COUNT

function Board:BuildItems()
    local result = {}
    if self.kind == "targets" then
        for _, target in ipairs(ns.Targets:List()) do
            local estimate
            if not target.obs and ns.Targets.AuctionatorEstimate then
                estimate = ns.Targets:AuctionatorEstimate(target)
            end
            local status, label = ns.Targets:Status(target, estimate or false)
            local observation = target.obs
            local seen = "not checked"
            if observation then
                if tonumber(observation.best) then
                    seen = string.format(
                        "best %s · %d at cap · %s",
                        shortMoney(observation.best),
                        tonumber(observation.available) or 0,
                        ageText(observation.observedAt)
                    )
                else
                    seen = "no lots · " .. ageText(observation.observedAt)
                end
            else
                if estimate and tonumber(estimate.price) then
                    local age = tonumber(estimate.age)
                    seen = string.format(
                        "Auctionator %s%s",
                        shortMoney(estimate.price),
                        age and (" · " .. (ns.Market and ns.Market:FormatAge(age) or age .. "d ago")) or ""
                    )
                end
            end
            result[#result + 1] = {
                type = "target",
                target = target,
                status = status,
                text = string.format(
                    "%s  ·  ceiling %s  ·  %s  ·  %s",
                    tostring(target.name or ("Item " .. tostring(target.itemID))),
                    shortMoney(target.maxPrice),
                    label,
                    seen
                ),
            }
        end
    elseif self.kind == "kits" then
        for _, kit in ipairs(ns.Kits:List()) do
            local total = 0
            for _, component in ipairs(kit.components or {}) do
                total = total + (tonumber(component.quantity) or 0) * (tonumber(component.maxPrice) or 0)
            end
            local budget = tonumber(kit.budget) or 0
            result[#result + 1] = {
                type = "kit",
                kit = kit,
                status = #(kit.components or {}) > 0 and "unknown" or "unavailable",
                text = string.format(
                    "%s  ·  %d components  ·  max %s  ·  budget %s  ·  bags %s",
                    tostring(kit.name),
                    #(kit.components or {}),
                    shortMoney(total),
                    budget > 0 and shortMoney(budget) or "none",
                    kit.useBags and "on" or "off"
                ),
            }
        end
    elseif self.kind == "kit" then
        local kit = ns.Kits:Get(self.kitName)
        if not kit then
            self.kitPlan = nil
            return result
        end
        local live
        if ns.Kits.lastObservationsKit == kit.id then
            live = ns.Kits.lastObservations
        end
        local plan = ns.Kits:Plan(kit, { liveObservations = live })
        for _, entry in ipairs(plan.rows) do
            local observation = entry.observation
            local seen = "not checked"
            if observation and tonumber(observation.best) then
                seen = string.format(
                    "best %s%s",
                    shortMoney(observation.best),
                    observation.observedAt and (" · " .. ageText(observation.observedAt)) or ""
                )
            elseif entry.auctionator and tonumber(entry.auctionator.price) then
                local age = tonumber(entry.auctionator.age)
                seen = string.format(
                    "Auctionator %s%s",
                    shortMoney(entry.auctionator.price),
                    age and (" · " .. (ns.Market and ns.Market:FormatAge(age) or age .. "d ago")) or ""
                )
            end
            local text = string.format(
                "%s  ·  need %d · bags %d · buy %d · cap %s  ·  %s%s",
                tostring(entry.name or ("Item " .. tostring(entry.itemID))),
                entry.need,
                entry.have,
                entry.buyQty,
                shortMoney(entry.maxPrice),
                entry.label,
                entry.buyQty > 0 and ("  ·  " .. seen) or ""
            )
            result[#result + 1] = {
                type = "component",
                row = entry,
                kit = kit,
                plan = plan,
                status = entry.status,
                text = text,
            }
        end
        self.kitPlan = plan
    end
    return result
end

function Board:Render(keepItems)
    if not self.frame then
        return
    end
    local theme = colors()
    ns.SetTextureColor(self.bg, theme.panelBg)
    ns.SetTextureColor(self.borderTop, theme.border)
    local nowBucket = math.floor(ns.Targets:Now() / 60)
    if
        not keepItems
        or self.itemsDirty
        or self.itemsKind ~= self.kind
        or self.itemsKitName ~= self.kitName
        or self.itemsBucket ~= nowBucket
        or not self.items
    then
        self.kitPlan = nil
        self.items = self:BuildItems()
        self.itemsKind = self.kind
        self.itemsKitName = self.kitName
        self.itemsBucket = nowBucket
        self.itemsDirty = false
    end
    local title = "Targets"
    local header = ""
    local footer = ""
    local kit = nil
    if self.kind == "targets" then
        title = "Target board · " .. tostring(ns.Targets:RealmName())
        header = "Item · ceiling · status · last check"
        footer =
            "j/k/w/s move · Enter/Space buy · A Auctionator · r check · R check all · e edit · d remove · Esc close"
    elseif self.kind == "kits" then
        title = "Kits"
        header = "Kit · components · maximum cost · budget · bag subtraction"
        footer = "j/k/w/s move · Enter/Space open · A Auctionator · d delete · Esc close"
    elseif self.kind == "kit" then
        kit = ns.Kits:Get(self.kitName)
        title = "Kit · " .. tostring(kit and kit.name or self.kitName or "?")
        header = "Component · need · bags · buy · ceiling · status · last check"
        footer =
            "j/k/w/s move · Enter/Space buy row · A Auctionator · r run kit · e edit · d remove · b bags · Backspace kits · Esc close"
    end
    local noteLine
    local noteColor
    if self.kind == "kit" then
        local plan = self.kitPlan
        if kit and plan then
            local spent = ns.Actions
                    and ns.Actions.kitRun
                    and ns.Actions.kitRun.id == kit.id
                    and ns.Actions.kitRun.spent
                or 0
            local estimateSource = ""
            for _, planRow in ipairs(plan.rows or {}) do
                if planRow.estimateSource == "Auctionator" then
                    estimateSource = " (some Auctionator)"
                    break
                end
            end
            noteLine = string.format(
                "Estimated %s%s · maximum %s · budget %s · spent %s",
                plan.estimate and shortMoney(plan.estimate) or "unknown",
                estimateSource,
                shortMoney(plan.totalCap),
                (tonumber(kit.budget) or 0) > 0 and shortMoney(kit.budget) or "none",
                shortMoney(spent)
            )
            noteColor = theme.dim
        end
        if self.noteText ~= "" then
            if noteLine then
                noteLine = noteLine .. " · " .. self.noteText
            else
                noteLine = self.noteText
            end
            if self.noteError then
                noteColor = theme.red
            elseif not noteColor then
                noteColor = theme.gold
            end
        end
    elseif self.noteText ~= "" then
        noteLine = self.noteText
        noteColor = self.noteError and theme.red or theme.gold
    else
        noteLine = ""
        noteColor = theme.dim
    end
    if self.noteRenderedText ~= noteLine then
        self.noteRenderedText = noteLine
        self.note:SetText(noteLine or "")
    end
    if noteColor then
        setColor(self.note, noteColor)
    end
    local titleText = title .. (self.busy and "  [checking...]" or "")
    if self.titleRenderedText ~= titleText then
        self.titleRenderedText = titleText
        self.title:SetText(titleText)
    end
    setColor(self.title, theme.gold)
    if self.headerRenderedText ~= header then
        self.headerRenderedText = header
        self.header:SetText(header)
    end
    setColor(self.header, theme.dim)
    setColor(self.close, theme.dim)
    if self.footerRenderedText ~= footer then
        self.footerRenderedText = footer
        self.footer:SetText(footer)
    end
    setColor(self.footer, theme.dim)

    self:Clamp()
    for index = 1, ROW_COUNT do
        local frame = self.rows[index]
        local itemIndex = self.top + index - 1
        local item = self.items[itemIndex]
        local render = rawget(frame, "render")
        if not render then
            render = {}
            frame.render = render
        end
        if item then
            local highlighted = itemIndex == self.cursor
            if render.shown ~= true then
                frame:Show()
                render.shown = true
            end
            if highlighted then
                ns.SetTextureColor(frame.bg, theme.tabActiveBg, 0.9)
                ns.SetTextureColor(frame.bar, theme.cursorBar, 1)
                if render.barShown ~= true then
                    frame.bar:Show()
                    render.barShown = true
                end
            else
                ns.SetTextureColor(frame.bg, theme.panelBg, 0.35)
                if render.barShown ~= false then
                    frame.bar:Hide()
                    render.barShown = false
                end
            end
            local gutterNumber = highlighted and tostring(itemIndex) or tostring(math.abs(itemIndex - self.cursor))
            if render.gutter ~= gutterNumber then
                render.gutter = gutterNumber
                frame.gutter:SetText(gutterNumber)
            end
            setColor(frame.gutter, highlighted and theme.gold or theme.dim)
            local text = tostring(item.text or "")
            if render.text ~= text then
                render.text = text
                frame.text:SetText(text)
            end
            setColor(frame.text, rowColor(item.status, highlighted))
        elseif render.shown ~= false then
            frame:Hide()
            render.shown = false
        end
    end
    if #self.items == 0 then
        local empty = self.rows[1]
        if empty.render.shown ~= true then
            empty:Show()
            empty.render.shown = true
        end
        ns.SetTextureColor(empty.bg, theme.panelBg, 0)
        if empty.render.barShown ~= false then
            empty.bar:Hide()
            empty.render.barShown = false
        end
        local text = "No wants yet. Add one with :want <item> <= <price>."
        if self.kind == "kits" then
            text = "No kits yet. Add a component with :kit add <name> <qty> <item> <= <price>."
        elseif self.kind == "kit" then
            text = "This kit has no components."
        end
        if empty.render.gutter ~= "" then
            empty.render.gutter = ""
            empty.gutter:SetText("")
        end
        if empty.render.text ~= text then
            empty.render.text = text
            empty.text:SetText(text)
        end
        setColor(empty.text, theme.dim)
    end
end

function Board:MaybeAutoRefresh()
    if self.kind ~= "targets" or self.busy or self.autoRefreshScheduled then
        return
    end
    local stale = {}
    local now = ns.Targets:Now()
    for index = self.top, math.min(#self.items, self.top + ROW_COUNT - 1) do
        local item = self.items[index]
        local target = item and item.target
        if target then
            local observedAt = target.obs and tonumber(target.obs.observedAt)
            if not observedAt or (now - observedAt) >= 300 then
                stale[#stale + 1] = target
            end
        end
    end
    if #stale == 0 then
        return
    end
    self.autoRefreshScheduled = true
    C_Timer.After(0.3, function()
        self.autoRefreshScheduled = false
        if not self:IsShown() or self.kind ~= "targets" or self.busy then
            return
        end
        local UI = ns.UI
        if
            not UI
            or UI.state.demo
            or UI.state.mode ~= "BOARD"
            or (UI.IsPromptOpen and UI:IsPromptOpen())
            or (UI.confirm and UI.confirm:IsShown())
            or (ns.Actions and (ns.Actions.job or ns.Actions.observe or ns.Actions.activeBuy))
            or not ns.Auction
            or not ns.Auction:IsActive()
            or ns.Auction:IsQueryPending()
            or (UI.IsScanLocked and UI:IsScanLocked())
        then
            return
        end
        self:RefreshTargets(stale)
    end)
end

function Board:ApplyTheme()
    if self:IsShown() then
        self:Render()
    end
end
