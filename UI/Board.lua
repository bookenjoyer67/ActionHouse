local ADDON_NAME, ns = ...
local Board = {}
Board.__index = Board

ns.UI = ns.UI or {}
ns.UI.Board = Board

local PANEL_WIDTH = 760
local PANEL_HEIGHT = 460
local ROW_COUNT = 11

local function S(value)
    return ns.Fonts:Scale(value)
end

local colors = ns.Theme.Current

local setColor = ns.SetTextColor

local function shortMoney(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "0c"
    end
    return ns.Money.FormatShort(value)
end

local function ageText(observedAt)
    if not observedAt then
        return "never"
    end
    if ns.History and ns.History.FormatAge then
        return ns.History:FormatAge(observedAt)
    end
    return "?"
end

local function rowColor(status, highlighted)
    local theme = colors()
    if highlighted then
        return theme.selectedText or theme.text
    end
    if status == "ready" or status == "have" then
        return theme.green
    elseif status == "cached-ready" or status == "cached-above" then
        return theme.gold
    elseif status == "above" or status == "unavailable" then
        return theme.red
    elseif status == "short" or status == "blocked" then
        return theme.gold
    end
    return theme.text
end

function Board:New(parent)
    local self = setmetatable({}, Board)
    self.frame = CreateFrame("Frame", nil, parent)
    self.frame:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
    self.frame:SetPoint("CENTER", parent, "CENTER", 0, 8)
    self.frame:SetFrameLevel(parent:GetFrameLevel() + 55)
    self.frame:EnableMouse(true)
    self.frame:Hide()

    self.bg = self.frame:CreateTexture(nil, "BACKGROUND")
    self.bg:SetAllPoints()

    self.borderTop = self.frame:CreateTexture(nil, "BORDER")
    self.borderTop:SetPoint("TOPLEFT")
    self.borderTop:SetPoint("TOPRIGHT")
    self.borderTop:SetHeight(1)

    self.title = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalLarge")
    self.title:SetPoint("TOPLEFT", S(16), -S(12))
    self.title:SetText("Targets")

    self.close = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.close:SetPoint("TOPRIGHT", -S(16), -S(16))
    self.close:SetText("q closes")

    self.header = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontNormalSmall")
    self.header:SetPoint("TOPLEFT", S(36), -S(38))
    self.header:SetPoint("TOPRIGHT", -S(16), -S(38))
    self.header:SetJustifyH("LEFT")
    self.header:SetWordWrap(false)

    self.note = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.note:SetPoint("TOPLEFT", S(16), -S(58))
    self.note:SetPoint("TOPRIGHT", -S(16), -S(58))
    self.note:SetJustifyH("LEFT")
    self.note:SetWordWrap(true)
    self.note:SetHeight(S(32))

    self.rows = {}
    local firstTop = S(92)
    local rowHeight = S(23)
    for index = 1, ROW_COUNT do
        local row = CreateFrame("Frame", nil, self.frame)
        row:SetPoint("TOPLEFT", S(12), -(firstTop + (index - 1) * rowHeight))
        row:SetPoint("TOPRIGHT", -S(12), -(firstTop + (index - 1) * rowHeight))
        row:SetHeight(rowHeight)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta)
            if self.wheelTarget and self.wheelTarget ~= row then
                return
            end
            self:HandleWheel(delta)
        end)
        row:SetScript("OnEnter", function()
            self.wheelTarget = row
            if ns.UI then
                ns.UI.wheelHoverTarget = row
            end
        end)
        row:SetScript("OnLeave", function()
            if self.wheelTarget == row then
                self.wheelTarget = nil
                if ns.UI and ns.UI.wheelHoverTarget == row then
                    ns.UI.wheelHoverTarget = nil
                end
            end
        end)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bar = row:CreateTexture(nil, "BORDER")
        row.bar:SetPoint("TOPLEFT")
        row.bar:SetPoint("BOTTOMLEFT")
        row.bar:SetWidth(3)
        row.gutter = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.gutter:SetPoint("LEFT", S(8), 0)
        row.gutter:SetWidth(S(22))
        row.gutter:SetJustifyH("RIGHT")
        row.gutter:SetJustifyV("MIDDLE")
        row.gutter:SetWordWrap(false)
        row.text = ns.Fonts:Create(row, "ARTWORK", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", S(36), 0)
        row.text:SetPoint("RIGHT", -S(4), 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetJustifyV("MIDDLE")
        row.text:SetWordWrap(false)
        row:SetScript("OnMouseDown", function()
            self.cursor = index
            self.top = math.max(1, math.min(self.top, math.max(1, #self.items - ROW_COUNT + 1)))
            self:Render(true)
        end)
        row:Hide()
        self.rows[index] = row
    end

    self.footer = ns.Fonts:Create(self.frame, "ARTWORK", "GameFontHighlightSmall")
    self.footer:SetPoint("BOTTOMLEFT", S(16), S(14))
    self.footer:SetPoint("BOTTOMRIGHT", -S(16), S(14))
    self.footer:SetJustifyH("LEFT")
    self.footer:SetWordWrap(false)

    self.frame:SetScript("OnMouseWheel", function(_, delta)
        if self.wheelTarget and self.wheelTarget:IsShown() then
            return
        end
        self:HandleWheel(delta)
    end)
    self.frame:EnableMouseWheel(true)

    self.kind = "targets"
    self.kitName = nil
    self.cursor = 1
    self.top = 1
    self.items = {}
    self.busy = false
    self.noteText = ""
    self.noteError = false
    self.previousMode = nil
    self.pendingG = false
    return self
end

function Board:IsShown()
    return self.frame and self.frame:IsShown()
end

function Board:HandleWheel(delta)
    if ns.UI and ns.UI.HandleZoomWheel and ns.UI:HandleZoomWheel(delta) then
        return
    end
    if self:IsShown() and not self.busy then
        self:Move(delta > 0 and -3 or 3)
    end
end

function Board:SetBusy(busy)
    self.busy = busy and true or false
end

function Board:SetNote(text, isError)
    self.noteText = tostring(text or "")
    self.noteError = isError and true or false
end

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

function Board:Clamp()
    local total = #self.items
    if total == 0 then
        self.cursor = 1
        self.top = 1
        return
    end
    if self.cursor < 1 then
        self.cursor = 1
    elseif self.cursor > total then
        self.cursor = total
    end
    local maxTop = math.max(1, total - ROW_COUNT + 1)
    local scrolloff = ns.db and ns.db.scrolloff or 10
    local margin = math.min(math.max(0, tonumber(scrolloff) or 0), math.floor((ROW_COUNT - 1) / 2))
    if self.cursor < self.top + margin then
        self.top = self.cursor - margin
    elseif self.cursor >= self.top + ROW_COUNT - margin then
        self.top = self.cursor - ROW_COUNT + margin + 1
    end
    if self.top < 1 then
        self.top = 1
    elseif self.top > maxTop then
        self.top = maxTop
    end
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

function Board:Show(kind, opts)
    opts = opts or {}
    if not self:IsShown() then
        self.previousMode = ns.UI and ns.UI.state and ns.UI.state.mode or nil
        if self.previousMode == "BOARD" then
            self.previousMode = nil
        end
    end
    self.kind = kind or self.kind or "targets"
    self.kitName = opts.kit or (self.kind == "kit" and self.kitName) or nil
    self.busy = opts.busy and true or false
    if opts.note then
        self:SetNote(opts.note, opts.noteError)
    elseif not opts.keepNote then
        self.noteText = ""
        self.noteError = false
    end
    if opts.focus then
        self.cursor = math.max(1, tonumber(opts.focus) or 1)
    elseif opts.resetCursor ~= false then
        self.cursor = 1
        self.top = 1
    end
    self.pendingG = false
    self.frame:Show()
    if ns.UI then
        ns.UI.state.mode = "BOARD"
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
    self:Render()
    if self.kind == "targets" and opts.refresh ~= false then
        self:MaybeAutoRefresh()
    end
end

function Board:Hide()
    if not self.frame or not self:IsShown() then
        return
    end
    if ns.Actions and ns.Actions.CancelBackground and self.busy then
        ns.Actions:CancelBackground()
    end
    self.busy = false
    self.frame:Hide()
    if ns.UI then
        if ns.UI.state.mode == "BOARD" then
            local returnMode = self.previousMode
            if not returnMode or returnMode == "BOARD" then
                returnMode = "NORMAL"
            end
            ns.UI.state.mode = returnMode
        end
        self.previousMode = nil
        ns.UI:UpdateStatus()
        ns.UI:FocusKeys()
    end
end

function Board:Selected()
    return self.items[self.cursor]
end

function Board:Move(delta)
    self.cursor = self.cursor + (delta or 1)
    self.pendingG = false
    self:Render(true)
end

function Board:SelectAllRefresh()
    local targets = ns.Targets:List()
    if #targets == 0 then
        return
    end
    self:RefreshTargets(targets)
end

function Board:RefreshTargets(targets)
    if self.busy or not targets or #targets == 0 then
        return
    end
    local requests = {}
    for _, target in ipairs(targets) do
        requests[#requests + 1] = {
            itemID = target.itemID,
            name = target.name,
            maxPrice = target.maxPrice,
            targetKey = target.key or ns.Targets:KeyFor(target.itemID),
        }
    end
    self.busy = true
    self:SetNote(string.format("Checking %d target%s...", #requests, #requests == 1 and "" or "s"))
    self:Render()
    ns.Actions:ObserveMany(requests, function(_, cancelled)
        self.busy = false
        if cancelled then
            self:SetNote("Check cancelled; completed rows were updated.")
        else
            self:SetNote("Checked " .. tostring(#requests) .. " target" .. (#requests == 1 and "" or "s") .. ".")
        end
        if self:IsShown() then
            self:Render()
        end
    end)
end

function Board:EditSelected()
    local item = self:Selected()
    if not item then
        return
    end
    local initial
    local onSubmit
    if item.type == "target" then
        local target = item.target
        initial = shortMoney(target.maxPrice)
        onSubmit = function(text)
            local maxPrice, err = ns.Actions:ParsePrice(text)
            if not maxPrice then
                ns.UI:SetMessage(err or "Enter a price.", true)
                return
            end
            local updated
            updated, err = ns.Targets:Add(target.itemID, target.name, maxPrice)
            if not updated then
                ns.UI:SetMessage(err or "Could not update target.", true)
                return
            end
            ns.UI:SetMessage(string.format("Want: %s at or below %s.", target.name, shortMoney(maxPrice)))
            self:Render()
        end
    elseif item.type == "component" then
        local entry = item.row
        initial = string.format("%d %s", entry.need, shortMoney(entry.maxPrice))
        onSubmit = function(text)
            local quantity, maxPrice = ns.Actions:ParseQuantityAndPrice(text)
            if not quantity then
                ns.UI:SetMessage(maxPrice or "Enter: <qty> <price>", true)
                return
            end
            if not ns.Kits:UpdateComponent(item.kit.name, entry.itemID, quantity, maxPrice) then
                ns.UI:SetMessage("Could not update component.", true)
                return
            end
            self:SetNote("")
            self:Render()
        end
    end
    if not onSubmit then
        return
    end
    ns.UI.prompt:Open("edit ", initial, "edit", function(text)
        onSubmit(text)
        ns.UI:FocusKeys()
    end, nil, true, false)
end

function Board:DeleteSelected()
    local item = self:Selected()
    if not item then
        return
    end
    if item.type == "target" then
        local target = item.target
        ns.UI:OpenConfirm("Remove target " .. tostring(target.name) .. "?", function()
            ns.Targets:Remove(target.key or ns.Targets:KeyFor(target.itemID))
            ns.UI:SetMessage("Target removed.")
            self:Render()
        end, nil, "BOARD")
    elseif item.type == "kit" then
        local kit = item.kit
        ns.UI:OpenConfirm("Delete kit " .. tostring(kit.name) .. "?", function()
            ns.Kits:Delete(kit.name)
            ns.UI:SetMessage("Kit deleted.")
            self.cursor = 1
            self:Render()
        end, nil, "BOARD")
    elseif item.type == "component" then
        local entry = item.row
        ns.UI:OpenConfirm("Remove " .. tostring(entry.name) .. " from " .. tostring(item.kit.name) .. "?", function()
            ns.Kits:RemoveComponent(item.kit.name, tostring(entry.itemID))
            self:SetNote("")
            self:Render()
        end, nil, "BOARD")
    end
end

function Board:OpenKit(name)
    self.kind = "kit"
    self.kitName = name
    self.cursor = 1
    self.top = 1
    self.noteText = ""
    self.noteError = false
    self:Render()
end

function Board:RunSelectedTarget()
    local item = self:Selected()
    if not item or item.type ~= "target" then
        return
    end
    local target = item.target
    local defaultQuantity = math.max(1, tonumber(target.obs and target.obs.available) or 1)
    ns.UI.prompt:Open("qty ", tostring(defaultQuantity), "edit", function(text)
        local quantity, err = ns.Money.ParseQuantity(text, 999999)
        if not quantity then
            ns.UI:SetMessage(err or "Invalid quantity.", true)
            return
        end
        self:Hide()
        ns.Actions:Start({
            kind = "buy",
            itemID = target.itemID,
            itemName = target.name,
            quantity = quantity,
            maxPrice = target.maxPrice,
        }, { allowBoard = true, source = "target" })
        ns.UI:FocusKeys()
    end, nil, true, false)
end

function Board:RunSelectedComponent()
    local item = self:Selected()
    if not item or item.type ~= "component" then
        return
    end
    local entry = item.row
    if entry.buyQty <= 0 then
        ns.UI:SetMessage(tostring(entry.name) .. " is already covered by your bags.")
        return
    end
    self:Hide()
    ns.Actions:Start({
        kind = "buy",
        itemID = entry.itemID,
        itemName = entry.name,
        quantity = entry.buyQty,
        maxPrice = entry.maxPrice,
    }, { allowBoard = true, source = "kit-row" })
end

function Board:SearchInAuctionator()
    local item = self:Selected()
    if not item then
        return
    end
    local terms = {}
    if item.type == "target" and item.target and item.target.name then
        terms[1] = item.target.name
    elseif item.type == "kit" and item.kit then
        for _, component in ipairs(item.kit.components or {}) do
            if component.name then
                terms[#terms + 1] = component.name
            end
        end
    elseif item.type == "component" and item.row and item.row.name then
        terms[1] = item.row.name
    end
    if #terms == 0 then
        self:SetNote("Nothing to search in Auctionator.", true)
        self:Render()
        return
    end
    if ns.UI and ns.UI.ShowAuctionatorSearch then
        ns.UI:ShowAuctionatorSearch(terms, true)
    end
end

function Board:Key(token)
    if not self:IsShown() then
        return true
    end
    if self.busy then
        if token == "Esc" or token == "q" then
            self:Hide()
        end
        return true
    end
    if self.pendingG then
        self.pendingG = false
        if token == "g" then
            self.cursor = 1
            self.top = 1
            self:Render(true)
        end
        return true
    end
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" or token == "q" or token == "Q" then
        self:Hide()
        return true
    elseif navigation == "Down" then
        self:Move(1)
    elseif navigation == "Up" then
        self:Move(-1)
    elseif token == "g" then
        self.pendingG = true
    elseif token == "G" then
        self.cursor = #self.items
        self:Render(true)
    elseif token == "C-d" or token == "PageDown" then
        self:Move(5)
    elseif token == "C-u" or token == "PageUp" then
        self:Move(-5)
    elseif token == "Backspace" and self.kind == "kit" then
        self.kind = "kits"
        self.kitName = nil
        self.cursor = 1
        self.top = 1
        self.noteText = ""
        self:Render()
    elseif token == "Enter" or token == "o" or token == "Space" then
        local item = self:Selected()
        if not item then
            return true
        end
        if self.kind == "targets" then
            self:RunSelectedTarget()
        elseif self.kind == "kits" then
            self:OpenKit(item.kit.name)
        elseif self.kind == "kit" then
            self:RunSelectedComponent()
        end
    elseif token == "r" then
        if self.kind == "targets" then
            local item = self:Selected()
            if item and item.target then
                self:RefreshTargets({ item.target })
            end
        elseif self.kind == "kit" then
            local kit = ns.Kits:Get(self.kitName)
            if kit then
                ns.Actions:RunKit(kit.name)
            end
        end
    elseif token == "R" then
        if self.kind == "targets" then
            self:SelectAllRefresh()
        elseif self.kind == "kit" then
            local kit = ns.Kits:Get(self.kitName)
            if kit then
                ns.Actions:RunKit(kit.name)
            end
        end
    elseif token == "e" then
        if self.kind == "targets" or self.kind == "kit" then
            self:EditSelected()
        end
    elseif token == "A" then
        self:SearchInAuctionator()
    elseif token == "d" or token == "Delete" then
        if self.kind ~= "kit" then
            self:DeleteSelected()
        end
    elseif token == "b" and self.kind == "kit" then
        local kit = ns.Kits:Get(self.kitName)
        if kit then
            ns.Kits:SetUseBags(kit.name, not kit.useBags)
            self:SetNote("Bag subtraction " .. (kit.useBags and "on" or "off") .. ".")
            self:Render()
        end
    end
    return true
end

function Board:ApplyTheme()
    if self:IsShown() then
        self:Render()
    end
end
