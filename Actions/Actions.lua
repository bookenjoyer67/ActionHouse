local ADDON_NAME, ns = ...
local Actions = ns.Actions or {}

ns.Actions = Actions

local DURATION_LABEL = { [1] = "2h", [2] = "8h", [3] = "24h" }

local trim = ns.Compat.Trim

local internal = Actions.internal or {}
Actions.internal = internal

local message = internal.message
local closeBoardIfNeeded = internal.closeBoardIfNeeded

-- Execution ----------------------------------------------------------------
function Actions:CheckLive(allowBoard)
    local UI = ns.UI
    if not UI or not UI:IsShown() or not UI.state then
        return false, "Open ActionHouse first."
    end
    if UI.state.demo then
        return false, "Live auction actions are unavailable in demo mode."
    end
    if ns.Scan and ns.UI.IsScanLocked and UI:IsScanLocked() then
        return false, "Scan lock is active. Press Esc to unlock controls."
    end
    if not ns.Auction or not ns.Auction:IsActive() then
        return false, "Open the auction house first."
    end
    if UI.state.mode == "BOARD" and not allowBoard then
        return false, "Close the board first."
    end
    return true
end

function Actions:SetSuppressHistory(value)
    if ns.Auction then
        ns.Auction.suppressHistory = value and true or false
    end
end

function Actions:FinishJob()
    local job = self.job
    self.job = nil
    if job and job.suppressHistory then
        self:SetSuppressHistory(false)
    end
    return job
end

function Actions:PauseKit(reason)
    local run = self.kitRun
    if not run then
        return
    end
    run.paused = true
    run.reason = reason or "stopped"
    self.transitioning = false
    message(
        string.format(
            "Kit %s paused: %s. :kit run %s resumes; :kit stop %s cancels.",
            tostring(run.name),
            tostring(run.reason),
            tostring(run.name),
            tostring(run.name)
        ),
        true
    )
end

function Actions:FailJob(reason)
    local job = self.job
    if job and job.kind == "observe" then
        self:FinishJob()
        self:AdvanceObserve()
        return
    end
    local wasKit = job and job.opts and job.opts.kit
    self:FinishJob()
    self.activeBuy = nil
    message(tostring(reason or "Action failed."), true)
    if wasKit then
        self:PauseKit(reason or "action failed")
    end
    if ns.UI and ns.UI.Touch then
        ns.UI:Touch()
    end
end

function Actions:Start(spec, opts)
    opts = opts or {}
    if not spec or (spec.kind ~= "buy" and spec.kind ~= "post" and spec.kind ~= "want") then
        message("Unknown market action.", true)
        return false
    end
    if self.buyQueue then
        message("A bulk buy is still in progress.", true)
        return false
    end
    if self.activeBuy then
        message("An auction action is already awaiting confirmation.", true)
        return false
    end
    if self.job or self.observe then
        message("Another market action is still in progress.", true)
        return false
    end
    if self.kitRun and not self.kitRun.paused and not opts.kit then
        message("A kit run is active. Confirm it, or use :kit stop " .. tostring(self.kitRun.name) .. ".", true)
        return false
    end
    if self.kitRun and self.kitRun.paused and not opts.kit then
        message("Kit " .. tostring(self.kitRun.name) .. " is paused. Resume or stop it first.", true)
        return false
    end
    local UI = ns.UI
    if UI and UI.sellForm and UI.sellForm:IsShown() then
        message("Finish or close the sell form first.", true)
        return false
    end
    if UI and UI.confirm and UI.confirm:IsShown() then
        message("Resolve the current confirmation first.", true)
        return false
    end
    local specCopy = {
        kind = spec.kind,
        itemID = tonumber(spec.itemID),
        itemName = spec.itemName,
        quantity = tonumber(spec.quantity),
        maxPrice = tonumber(spec.maxPrice),
        pricing = spec.pricing,
        duration = spec.duration,
    }
    if specCopy.kind == "post" then
        closeBoardIfNeeded()
        self.job = {
            kind = "post",
            spec = specCopy,
            stage = "post",
            opts = opts,
            armed = true,
        }
        self:StagePost(self.job)
        return true
    end
    local ok, err = self:CheckLive(opts.allowBoard)
    if not ok then
        message(err, true)
        return false
    end
    if ns.Auction.purchase or ns.Auction.quote or ns.Auction.quoteGuard then
        message("Finish the current commodity quote first.", true)
        return false
    end
    closeBoardIfNeeded()
    if UI.state.tab ~= "buy" then
        UI:SetTab("buy")
    end
    if not UI.state.demo and UI.state.tab ~= "buy" then
        message("Could not switch to Buy.", true)
        return false
    end
    self.job = {
        kind = opts.kind or "buy",
        spec = specCopy,
        stage = "resolve",
        opts = opts,
        armed = true,
        data = opts.data,
    }
    self:SendItemQuery(specCopy)
    return true
end

function Actions:ResolveKitAdd(parsed)
    if not parsed then
        message("Invalid kit component.", true)
        return false
    end
    if self.activeBuy or self.job or self.observe then
        message("Another market action is still in progress.", true)
        return false
    end
    if self.kitRun then
        message("Stop the active kit run before editing kits.", true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI.sellForm and UI.sellForm:IsShown() then
        message("Finish or close the sell form first.", true)
        return false
    end
    closeBoardIfNeeded()
    if UI.state.tab ~= "buy" then
        UI:SetTab("buy")
    end
    self.job = {
        kind = "kitadd",
        spec = {
            kind = "kitadd",
            itemName = parsed.itemName,
            quantity = parsed.quantity,
            maxPrice = parsed.maxPrice,
        },
        stage = "resolve",
        armed = true,
        opts = {},
        data = parsed,
    }
    self:SendItemQuery(self.job.spec)
    return true
end

function Actions:SkipAuctionatorImport(job, entry, reason)
    if not job or not entry then
        return
    end
    job.skipped = job.skipped or {}
    job.skipped[#job.skipped + 1] = string.format("%s (%s)", tostring(entry.name or "?"), tostring(reason or "skipped"))
end

function Actions:GetAuctionatorImportCap(job, entry, detail)
    local cap = tonumber(entry and entry.maxPrice)
    if not cap or cap < 1 then
        local Auctionator = ns.Market
        if not Auctionator or not Auctionator:Available() or type(Auctionator.Price) ~= "function" then
            return nil
        end
        local cacheKey = detail.__atorPriceKey
        if not cacheKey then
            cacheKey = Auctionator:PriceKey(detail.itemID, detail.itemLink, detail.itemKey)
            detail.__atorPriceKey = cacheKey
        end
        local info = Auctionator:Price(detail.itemID, {
            itemKey = detail.itemKey,
            itemLink = detail.itemLink,
            name = detail.name,
            cacheKey = cacheKey,
        })
        if not info or not tonumber(info.price) then
            return nil
        end
        local markup = tonumber(job.markup) or 0
        cap = math.floor(tonumber(info.price) * (100 + markup) / 100)
    end
    cap = math.floor(cap)
    if cap < 1 then
        cap = 1
    end
    return cap
end

function Actions:AddAuctionatorImportEntry(job, entry, detail)
    local cap = self:GetAuctionatorImportCap(job, entry, detail)
    if not cap then
        self:SkipAuctionatorImport(job, entry, "no price ceiling")
        return false
    end
    local kit, component = ns.Kits:AddComponent(
        job.kitName,
        detail.itemID,
        detail.name or entry.name,
        math.max(1, math.floor(tonumber(entry.quantity) or 1)),
        cap
    )
    if not kit or not component then
        self:SkipAuctionatorImport(job, entry, "could not add component")
        return false
    end
    job.imported = job.imported or {}
    job.imported[#job.imported + 1] = entry.name or detail.name
    return true
end

function Actions:AdvanceAuctionatorImport()
    local job = self.job
    if not job or job.kind ~= "kitimport" then
        return
    end
    while true do
        job.importIndex = (tonumber(job.importIndex) or 0) + 1
        local entry = job.entries and job.entries[job.importIndex]
        if not entry then
            local imported = job.imported or {}
            local skipped = job.skipped or {}
            local kitName = job.kitName
            self:FinishJob()
            local text = string.format(
                "Imported %d component%s into kit %s.",
                #imported,
                #imported == 1 and "" or "s",
                tostring(kitName)
            )
            if #skipped > 0 then
                text = text .. string.format(" Skipped %d entr%s; see messages.", #skipped, #skipped == 1 and "y" or "ies")
            end
            message(text, #imported == 0)
            for _, skippedText in ipairs(skipped) do
                ns:Print("Auctionator import skipped: " .. skippedText)
            end
            if
                ns.UI
                and ns.UI.board
                and ns.UI.board:IsShown()
                and ns.UI.board.kind == "kit"
                and ns.UI.board.kitName == kitName
            then
                ns.UI.board:Render()
            end
            return
        end
        local ok, err = self:CheckLive(true)
        if not ok then
            self:FailJob(err or "Auction house is unavailable.")
            return
        end
        if entry.itemID then
            self:AddAuctionatorImportEntry(job, entry, {
                itemID = entry.itemID,
                itemKey = entry.itemKey,
                itemLink = entry.itemLink,
                name = entry.name,
            })
        else
            job.stage = "resolve"
            self:SendItemQuery({ itemName = entry.name })
            return
        end
    end
end

function Actions:StartAuctionatorImport(kitName, entries, opts)
    opts = opts or {}
    kitName = trim(kitName)
    if kitName == "" then
        message("Usage: :auctionator import <list> [as <kit>] [markup <pct>]", true)
        return false
    end
    if type(entries) ~= "table" or #entries == 0 then
        message("That Auctionator shopping list has no importable entries.", true)
        return false
    end
    if self.activeBuy or self.job or self.observe then
        message("Another market action is still in progress.", true)
        return false
    end
    if self.kitRun then
        message("Stop the active kit run before importing a kit.", true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI and UI.sellForm and UI.sellForm:IsShown() then
        message("Finish or close the sell form first.", true)
        return false
    end
    closeBoardIfNeeded()
    if UI and UI.state.tab ~= "buy" then
        UI:SetTab("buy")
    end
    if opts.replace then
        ns.Kits:Delete(kitName)
    end
    local kit, kitErr = ns.Kits:GetOrCreate(kitName)
    if not kit then
        message(kitErr or "Could not create kit.", true)
        return false
    end
    self.job = {
        kind = "kitimport",
        kitName = kit.name,
        entries = entries,
        importIndex = 0,
        imported = {},
        skipped = {},
        markup = tonumber(opts.markup) or 0,
        stage = "resolve",
        armed = true,
        opts = { source = "auctionator" },
    }
    message(string.format("Importing %d entries from Auctionator into kit %s...", #entries, kit.name))
    self:AdvanceAuctionatorImport()
    return true
end

function Actions:SendItemQuery(spec)
    local query = spec.itemID and tostring(spec.itemID) or tostring(spec.itemName or "")
    if query == "" or query:find('"', 1, true) then
        self:FailJob("That item name cannot be queried.")
        return
    end
    if self.job then
        self.job.stage = "resolve"
        self.job.armed = true
    end
    ns.Auction:Search('"' .. query .. '"', true)
end

function Actions:StagePost(job)
    local ok, err = self:CheckLive(true)
    if not ok then
        self:FailJob(err)
        return
    end
    local spec = job.spec
    local Sell = ns.Sell
    local UI = ns.UI
    local function findRows()
        local result = {}
        local wanted = tostring(spec.itemName or ""):lower()
        for _, row in ipairs(Sell:GetRows() or {}) do
            local matchID = spec.itemID and tonumber(row.itemID) == tonumber(spec.itemID)
            local matchName = wanted ~= "" and tostring(row.name or ""):lower() == wanted
            if (matchID or (not spec.itemID and matchName)) and row.bag and row.slot then
                result[#result + 1] = row
            end
        end
        return result
    end
    if Sell:IsPosting() or Sell:GetForm() then
        self:FailJob("Finish or close the current sell form first.")
        return
    end
    local rows = findRows()
    if #rows == 0 then
        Sell:RefreshBags()
        rows = findRows()
    end
    if #rows == 0 then
        self:FailJob("No bag stacks match " .. tostring(spec.itemName or "that item") .. ".")
        return
    end
    local available = 0
    for _, row in ipairs(rows) do
        if row.kind ~= "commodity" then
            self:FailJob("Command posting currently supports commodity stacks only.")
            return
        end
        available = available + (tonumber(row.qty) or 0)
    end
    if available < (tonumber(spec.quantity) or 0) then
        self:FailJob(string.format("Only %d of %d available in bags.", available, tonumber(spec.quantity) or 0))
        return
    end
    local itemID = tonumber(rows[1].itemID)
    local rule = self:GetRule(itemID)
    local pricing = spec.pricing or (rule and rule.pricing)
    if not pricing then
        self:FailJob("No posting rule for that item. Add under <amount>, match, or at <price>.")
        return
    end
    local defaultDuration = ns.Sell and ns.Sell.DefaultDuration and ns.Sell:DefaultDuration() or 3
    local duration = spec.duration
        or (rule and rule.duration)
        or tonumber(ns.charDB and ns.charDB.sellDuration)
        or defaultDuration
    if ns.Sell and ns.Sell.NormalizeDuration then
        duration = ns.Sell:NormalizeDuration(duration)
    elseif duration < 1 or duration > 3 then
        duration = defaultDuration
    end
    UI:SetTab("sell")
    local opened = Sell:OpenBatchForm(rows)
    if not opened then
        self:FailJob("Could not prepare the posting form.")
        return
    end
    local form = Sell:GetForm()
    if not form then
        self:FailJob("Could not prepare the posting form.")
        return
    end
    local qtyOk, qtyErr = Sell:SetField(form, "quantity", spec.quantity)
    if not qtyOk then
        Sell:CloseForm()
        if UI.HideSellForm then
            UI:HideSellForm()
        end
        self:FailJob(qtyErr or "Quantity is unavailable.")
        return
    end
    local durOk = Sell:SetField(form, "duration", duration)
    if not durOk then
        Sell:CloseForm()
        if UI.HideSellForm then
            UI:HideSellForm()
        end
        self:FailJob("Could not set the posting duration.")
        return
    end
    local applied, applyErr = Sell:ApplyPostingRule(form, pricing)
    if not applied then
        Sell:CloseForm()
        if UI.HideSellForm then
            UI:HideSellForm()
        end
        self:FailJob(applyErr or "Could not apply the posting rule.")
        return
    end
    form.intentSpec = {
        kind = "post",
        itemID = form.itemID,
        itemName = form.name,
        quantity = spec.quantity,
        pricing = pricing,
        duration = duration,
    }
    self:FinishJob()
    message(
        string.format(
            "Posting form ready: %d × %s · %s · %s",
            spec.quantity,
            form.name,
            self:FormatPricing(pricing),
            ns.Sell and ns.Sell.DurationLabel and ns.Sell:DurationLabel(duration) or DURATION_LABEL[duration]
        )
    )
end

function Actions:PlanCommodityRows(rows, quantity, maxPrice)
    local lots = {}
    local total = 0
    local eligible = 0
    for _, row in ipairs(rows or {}) do
        if row.view == "commodity" then
            local price = tonumber(row.price or row.unitPrice)
            local qty = math.floor(tonumber(row.qty or row.quantity) or 0)
            if price and price > 0 and qty > 0 then
                lots[#lots + 1] = { price = price, qty = qty, row = row }
                total = total + qty
                if price <= maxPrice then
                    eligible = eligible + qty
                end
            end
        end
    end
    if total < quantity then
        return nil, string.format("Only %d available, need %d.", total, quantity)
    end
    if eligible < quantity then
        return nil,
            string.format("Only %d of %d available at or below %s.", eligible, quantity, ns.Money.FormatShort(maxPrice))
    end
    table.sort(lots, function(left, right)
        if left.price == right.price then
            return false
        end
        return left.price < right.price
    end)
    local need = quantity
    local cost = 0
    local lotCount = 0
    for _, lot in ipairs(lots) do
        if need <= 0 then
            break
        end
        if lot.price > maxPrice then
            break
        end
        local take = math.min(need, lot.qty)
        if lot.row.status == "yours" then
            return nil, "The cheapest lots include your own listing. Cancel it or use visual buy."
        end
        cost = cost + take * lot.price
        need = need - take
        lotCount = lotCount + 1
    end
    if need > 0 then
        return nil, "Not enough quantity within the price ceiling."
    end
    return {
        quantity = quantity,
        maxPrice = maxPrice,
        estimatedCost = cost,
        lotCount = lotCount,
        observation = ns.Targets:AnalyzeRows(rows, maxPrice),
    }
end

function Actions:HandleDetailRows()
    local job = self.job
    if not job then
        return
    end
    local rows = ns.Auction:GetRows()
    local detail = ns.Auction.detail
    if job.kind == "kitimport" then
        local entry = job.entries and job.entries[job.importIndex]
        if entry then
            if detail and detail.isCommodity then
                self:AddAuctionatorImportEntry(job, entry, detail)
            else
                self:SkipAuctionatorImport(job, entry, "not a commodity")
            end
        end
        self:AdvanceAuctionatorImport()
        return
    end
    if job.kind == "observe" then
        local request = job.request
        local observation
        if request.qty then
            observation = ns.Targets:AnalyzePurchase(rows, request.qty, request.maxPrice)
        else
            observation = ns.Targets:AnalyzeRows(rows, request.maxPrice)
        end
        observation.source = "check"
        if self.observe and request.itemID then
            self.observe.results[tonumber(request.itemID)] = observation
        end
        if request.targetKey then
            ns.Targets:Observe(request.targetKey, observation)
        end
        self:FinishJob()
        self:AdvanceObserve()
        return
    end
    if job.kind == "kitadd" then
        local detailData = ns.Auction.detail
        if not detailData or not detailData.isCommodity then
            self:FailJob("Kits currently support commodity items only.")
            return
        end
        local parsed = job.data
        local kit, err =
            ns.Kits:AddComponent(parsed.name, detailData.itemID, detailData.name, parsed.quantity, parsed.maxPrice)
        if not kit then
            self:FailJob(err)
            return
        end
        self:FinishJob()
        message(
            string.format(
                "Kit %s: %d × %s at or below %s.",
                kit.name,
                parsed.quantity,
                detailData.name,
                ns.Money.FormatShort(parsed.maxPrice)
            )
        )
        if ns.UI and ns.UI.board and ns.UI.board:IsShown() then
            ns.UI.board:Render()
        end
        return
    end
    if job.kind == "want" then
        local detailData = ns.Auction.detail
        if not detailData or not detailData.isCommodity then
            self:FailJob("Targets currently support commodity items only.")
            return
        end
        local target, err = ns.Targets:Add(detailData.itemID, detailData.name, job.spec.maxPrice)
        if not target then
            self:FailJob(err)
            return
        end
        self:FinishJob()
        message(string.format("Want: %s at or below %s.", target.name, ns.Money.FormatShort(target.maxPrice)))
        if ns.UI and ns.UI.board and ns.UI.board:IsShown() then
            ns.UI.board:Render()
        end
        return
    end
    if not detail or not detail.isCommodity then
        self:FailJob("Buy orders currently support commodity items only.")
        return
    end
    local plan, err = self:PlanCommodityRows(rows, job.spec.quantity, job.spec.maxPrice)
    if not plan then
        self:FailJob(err)
        return
    end
    local spec = job.spec
    spec.itemID = detail.itemID
    spec.itemName = detail.name or spec.itemName
    local opts = job.opts or {}
    local context = {
        kind = job.kind,
        spec = spec,
        obs = plan.observation,
        opts = opts,
        maxPrice = spec.maxPrice,
        quantity = spec.quantity,
        expectedCost = plan.estimatedCost,
        lotCount = plan.lotCount,
    }
    self:FinishJob()
    self.activeBuy = context
    if ns.Auction.quoteGuard then
        ns.Auction.quoteGuard = nil
    end
    ns.Auction.quoteGuard = context
    ns.Auction:StartCommodityPurchase(spec.quantity)
    if not ns.Auction.purchase then
        ns.Auction.quoteGuard = nil
        self.activeBuy = nil
        self:FailJob("Could not request a quote.")
        return
    end
    message(
        string.format(
            "Quote requested: %d × %s up to %s (%d lots).",
            spec.quantity,
            spec.itemName or "item",
            ns.Money.FormatShort(spec.maxPrice),
            plan.lotCount
        )
    )
end

function Actions:HandleQueryResults(kind)
    local job = self.job
    if not job or not job.armed then
        return
    end
    local mode = ns.Auction.mode
    if job.kind == "kitimport" then
        if job.stage == "resolve" and mode == "browse" and kind == "browse" then
            local entry = job.entries and job.entries[job.importIndex]
            local wanted = tostring(entry and entry.name or ""):lower()
            local exact
            local nonCommodity
            for _, row in ipairs(ns.Auction:GetRows() or {}) do
                if tostring(row.name or ""):lower() == wanted then
                    if row.kind == "commodity" then
                        exact = row
                        break
                    else
                        nonCommodity = row
                    end
                end
            end
            if exact then
                job.stage = "detail"
                ns.Auction:OpenItem(exact)
            else
                self:SkipAuctionatorImport(job, entry, nonCommodity and "not a commodity" or "no exact match")
                self:AdvanceAuctionatorImport()
            end
            return
        elseif job.stage == "detail" and mode == "detail" and kind == "detail" then
            self:HandleDetailRows()
            return
        end
        return
    end
    if job.stage == "resolve" then
        if mode == "browse" and kind == "browse" then
            local spec = job.spec
            local wanted = tostring(spec.itemName or ""):lower()
            local exact
            local nonCommodity
            for _, row in ipairs(ns.Auction:GetRows() or {}) do
                if tostring(row.name or ""):lower() == wanted then
                    if row.kind == "commodity" then
                        exact = row
                        break
                    else
                        nonCommodity = row
                    end
                end
            end
            if not exact then
                if nonCommodity then
                    self:FailJob("That item is not a commodity. Command actions currently support commodities only.")
                else
                    self:FailJob("No exact commodity match for " .. tostring(spec.itemName or "that item") .. ".")
                end
                return
            end
            job.stage = "detail"
            ns.Auction:OpenItem(exact)
            return
        elseif mode == "detail" and kind == "detail" then
            self:HandleDetailRows()
            return
        end
    elseif job.stage == "detail" and mode == "detail" and kind == "detail" then
        self:HandleDetailRows()
        return
    end
end

function Actions:OnDetailRows(detail, rows)
    if not detail or not detail.isCommodity or not ns.Targets then
        return
    end
    local key = ns.Targets:KeyFor(detail.itemID)
    local target = ns.Targets:Get(key)
    if not target then
        return
    end
    local observation = ns.Targets:AnalyzeRows(rows, target.maxPrice)
    observation.source = "view"
    ns.Targets:Observe(key, observation)
end
