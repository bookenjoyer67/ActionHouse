local ADDON_NAME, ns = ...
local Actions = {}

ns.Actions = Actions

local DURATION_BY_TEXT = { ["2h"] = 1, ["8h"] = 2, ["24h"] = 3 }
local DURATION_LABEL = { [1] = "2h", [2] = "8h", [3] = "24h" }
local RULES_VERSION = 1
local MAX_RULES = 500
local KIT_STEP_DELAY = 0.9

local trim = ns.Compat.Trim

local function message(text, isError)
    if ns.UI and ns.UI.SetMessage then
        ns.UI:SetMessage(text, isError)
    elseif isError then
        ns:Print(text)
    end
end

local function stripQuotes(text)
    text = trim(text)
    if #text >= 2 then
        local first = text:sub(1, 1)
        local last = text:sub(-1)
        if (first == '"' or first == "'") and last == first then
            local inner = trim(text:sub(2, -2))
            if inner == "" then
                return nil, "Enter an item name."
            end
            return inner
        end
    end
    if text:find('"', 1, true) or text:find("'", 1, true) then
        return nil, "Close the item name with a matching quote."
    end
    return text
end

local function parseMoney(text)
    local value, err = ns.Money.Parse(text)
    if not value then
        return nil, err or "Invalid money amount."
    end
    value = math.floor(value)
    if value < 1 then
        return nil, "Price must be at least 1c."
    end
    return value
end

local function copyItemKey(itemKey)
    if type(itemKey) ~= "table" then
        return nil
    end
    local copy = {}
    for key, value in pairs(itemKey) do
        if type(value) ~= "table" and type(value) ~= "function" then
            copy[key] = value
        end
    end
    return copy
end

local function itemKeyMatches(expected, actual)
    if type(expected) ~= "table" or type(actual) ~= "table" then
        return true
    end
    return tostring(expected.itemID or "") == tostring(actual.itemID or "")
        and tostring(expected.itemLevel or 0) == tostring(actual.itemLevel or 0)
        and tostring(expected.itemSuffix or 0) == tostring(actual.itemSuffix or 0)
        and tostring(expected.battlePetSpeciesID or 0) == tostring(actual.battlePetSpeciesID or 0)
end

local function durationErrorText()
    if ns.Sell and ns.Sell.DurationErrorText then
        return ns.Sell:DurationErrorText()
    end
    return "Duration must be 2, 8, or 24 hours."
end

local function parseDuration(text)
    if not text then
        return nil
    end
    local lower = tostring(text):lower()
    if ns.Sell and ns.Sell.DurationIndexFromHours then
        local hours = tonumber(lower:match("^(%d+)h$"))
        local duration = hours and ns.Sell:DurationIndexFromHours(hours)
        if not duration then
            return nil, durationErrorText()
        end
        return duration
    end
    local duration = DURATION_BY_TEXT[lower]
    if not duration then
        return nil, durationErrorText()
    end
    return duration
end

local function parsePositiveInteger(text, label)
    local value = tonumber(text)
    if not value or value < 1 or value ~= math.floor(value) or value > 999999 then
        return nil, (label or "Quantity") .. " must be a positive whole number."
    end
    return value
end

function Actions:ParseBuy(text)
    text = trim(text)
    local quantityText, rest, moneyText = tostring(text or ""):match("^(%d+)%s+(.-)%s*<=%s*(.-)%s*$")
    if not quantityText or trim(moneyText) == "" then
        return nil, "Usage: :buy <qty> <item> <= <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice, moneyErr = parseMoney(moneyText)
    if not maxPrice then
        return nil, moneyErr
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return {
        kind = "buy",
        quantity = quantity,
        maxPrice = maxPrice,
        itemName = itemName,
    }
end

function Actions:ParsePost(text)
    text = trim(text)
    local quantityText, rest = tostring(text or ""):match("^(%d+)%s+(.+)$")
    if not quantityText then
        return nil, "Usage: :post <qty> <item> [under <amount>|match|at <price>] [2h|8h|24h]"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    rest = trim(rest)
    local duration
    local beforeDuration, durationText = rest:match("^(.-)%s+(%d+[hH])$")
    if durationText then
        duration, err = parseDuration(durationText)
        if not duration then
            return nil, err
        end
        rest = trim(beforeDuration)
    end
    local pricing
    local itemText, underText = rest:match("^(.-)%s+[Uu][Nn][Dd][Ee][Rr]%s+(%S+)$")
    if underText then
        local amount
        amount, err = parseMoney(underText)
        if not amount then
            return nil, "Undercut amount: " .. tostring(err)
        end
        pricing = { mode = "under", amount = amount }
        rest = trim(itemText)
    else
        local prefix, atText = rest:match("^(.-)%s+[Aa][Tt]%s+(%S+)$")
        if atText then
            local amount
            amount, err = parseMoney(atText)
            if not amount then
                return nil, "Fixed price: " .. tostring(err)
            end
            pricing = { mode = "fixed", amount = amount }
            rest = trim(prefix)
        else
            local matchItem = rest:match("^(.-)%s+[Mm][Aa][Tt][Cc][Hh]$")
            if matchItem then
                pricing = { mode = "match" }
                rest = trim(matchItem)
            end
        end
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return {
        kind = "post",
        quantity = quantity,
        itemName = itemName,
        pricing = pricing,
        duration = duration,
    }
end

function Actions:ParseWant(text)
    text = trim(text)
    local itemText, moneyText = tostring(text or ""):match("^(.-)%s*<=%s*(.-)%s*$")
    if not itemText or trim(moneyText) == "" then
        return nil, "Usage: :want <item> <= <unit-price>"
    end
    local maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    local itemName
    itemName, err = stripQuotes(itemText)
    if not itemName then
        return nil, err
    end
    return {
        kind = "want",
        itemName = itemName,
        maxPrice = maxPrice,
    }
end

function Actions:ParseKitAdd(text)
    text = trim(text)
    local name, quantityText, rest, moneyText = tostring(text or ""):match("^(%S+)%s+(%d+)%s+(.-)%s*<=%s*(%S+)%s*$")
    if not name then
        return nil, "Usage: :kit add <name> <qty> <item> <= <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice
    maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    local itemName
    itemName, err = stripQuotes(rest)
    if not itemName then
        return nil, err
    end
    return { name = name, quantity = quantity, maxPrice = maxPrice, itemName = itemName }
end

function Actions:ParseQuantityAndPrice(text)
    local quantityText, moneyText = tostring(text or ""):match("^(%d+)%s+(%S+)%s*$")
    if not quantityText then
        return nil, "Enter: <qty> <unit-price>"
    end
    local quantity, err = parsePositiveInteger(quantityText, "Quantity")
    if not quantity then
        return nil, err
    end
    local maxPrice
    maxPrice, err = parseMoney(moneyText)
    if not maxPrice then
        return nil, err
    end
    return quantity, maxPrice
end

function Actions:ParsePrice(text)
    local value, err = parseMoney(trim(text))
    if not value then
        return nil, err or "Enter a price."
    end
    return value
end

function Actions:FormatPricing(pricing)
    if type(pricing) ~= "table" then
        return "no rule"
    end
    if pricing.mode == "match" then
        return "match lowest"
    elseif pricing.mode == "under" then
        return "lowest -" .. ns.Money.FormatShort(tonumber(pricing.amount) or 0)
    elseif pricing.mode == "fixed" then
        return "at " .. ns.Money.FormatShort(tonumber(pricing.amount) or 0)
    end
    return "no rule"
end

-- Posting rules -------------------------------------------------------------

function Actions:EnsureRulesDB()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    local store = db.postRules
    if type(store) ~= "table" then
        store = { version = RULES_VERSION, items = {} }
        db.postRules = store
    end
    if type(store.items) ~= "table" then
        store.items = {}
    end
    store.version = RULES_VERSION
    return store
end

function Actions:GetRule(itemID)
    local store = self:EnsureRulesDB()
    itemID = tonumber(itemID)
    if not store or not itemID then
        return nil
    end
    return store.items[itemID]
end

function Actions:SetRule(itemID, pricing, duration, name)
    if ns.db and ns.db.postRulesEnabled == false then
        return false
    end
    itemID = tonumber(itemID)
    if not itemID or type(pricing) ~= "table" then
        return false
    end
    if pricing.mode ~= "under" and pricing.mode ~= "match" then
        return false
    end
    local store = self:EnsureRulesDB()
    if not store then
        return false
    end
    if not store.items[itemID] then
        local count = 0
        for _ in pairs(store.items) do
            count = count + 1
        end
        if count >= MAX_RULES then
            return false
        end
    end
    local normalizedDuration
    if ns.Sell and ns.Sell.NormalizeDuration then
        normalizedDuration = ns.Sell:NormalizeDuration(duration)
    else
        normalizedDuration = tonumber(duration) or 3
    end
    store.items[itemID] = {
        name = name and trim(name) ~= "" and trim(name) or nil,
        duration = normalizedDuration,
        pricing = {
            mode = pricing.mode,
            amount = pricing.mode == "under" and math.max(1, math.floor(tonumber(pricing.amount) or 1)) or nil,
        },
    }
    return true
end

function Actions:ForgetRule(itemID)
    local store = self:EnsureRulesDB()
    itemID = tonumber(itemID)
    if not store or not itemID or not store.items[itemID] then
        return false
    end
    store.items[itemID] = nil
    return true
end

function Actions:ListRules()
    local store = self:EnsureRulesDB()
    local result = {}
    if not store then
        return result
    end
    for itemID, rule in pairs(store.items) do
        local name = rule.name
        if not name and ns.History and ns.History.FindRecord then
            local _, record = ns.History:FindRecord(itemID)
            name = record and record.name
        end
        result[#result + 1] = {
            itemID = tonumber(itemID),
            name = name or ("Item " .. tostring(itemID)),
            rule = rule,
        }
    end
    table.sort(result, function(left, right)
        return tostring(left.name):lower() < tostring(right.name):lower()
    end)
    return result
end

function Actions:ClearRules()
    local store = self:EnsureRulesDB()
    local count = 0
    if not store then
        return 0
    end
    for itemID in pairs(store.items) do
        store.items[itemID] = nil
        count = count + 1
    end
    return count
end

-- Repeat --------------------------------------------------------------------

function Actions:RememberLast(spec, quantity)
    if not spec then
        return
    end
    local copy = {
        kind = spec.kind,
        itemID = tonumber(spec.itemID),
        itemName = spec.itemName,
        quantity = tonumber(quantity) or tonumber(spec.quantity),
    }
    if spec.kind == "buy" then
        copy.maxPrice = tonumber(spec.maxPrice)
    elseif spec.kind == "post" then
        copy.duration = tonumber(spec.duration)
        if type(spec.pricing) == "table" and spec.pricing.mode ~= "fixed" then
            copy.pricing = {
                mode = spec.pricing.mode,
                amount = spec.pricing.amount and math.max(1, math.floor(tonumber(spec.pricing.amount) or 1)) or nil,
            }
        end
    end
    self.last = copy
end

function Actions:Repeat(count)
    local last = self.last
    if not last then
        message("No action to repeat. Use :buy or :post first.")
        return false
    end
    local UI = ns.UI
    local row = UI and UI.state and UI.state:GetSelected()
    if not row then
        message("No row selected.", true)
        return false
    end
    local quantity = tonumber(count) or tonumber(last.quantity) or 1
    if quantity < 1 then
        quantity = tonumber(last.quantity) or 1
    end
    if last.kind == "buy" then
        if UI.state.tab ~= "buy" then
            message("Repeat buy on a Buy row.", true)
            return false
        end
        local spec = {
            kind = "buy",
            itemID = row.itemID,
            itemName = row.name,
            quantity = quantity,
            maxPrice = last.maxPrice,
        }
        if row.kind ~= "commodity" then
            message("Repeat buy supports commodity rows only.", true)
            return false
        end
        return self:Start(spec, { source = "repeat" })
    elseif last.kind == "post" then
        if UI.state.tab ~= "sell" then
            message("Repeat post on a Sell row.", true)
            return false
        end
        if row.kind ~= "commodity" then
            message("Repeat post supports commodity stacks only.", true)
            return false
        end
        if not last.pricing then
            message("The last post used a fixed price, which is not repeated. Use :post with a rule.", true)
            return false
        end
        local spec = {
            kind = "post",
            itemID = row.itemID,
            itemName = row.name,
            quantity = quantity,
            pricing = last.pricing,
            duration = last.duration,
        }
        return self:Start(spec, { source = "repeat" })
    end
    message("Nothing repeatable.", true)
    return false
end

-- Execution ----------------------------------------------------------------

local function closeBoardIfNeeded()
    if ns.UI and ns.UI.board and ns.UI.board:IsShown() and not ns.UI.board.busy then
        ns.UI.board:Hide()
    end
end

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

function Actions:PlanPluginBuySelection(rows)
    if type(rows) ~= "table" or #rows == 0 then
        return nil, "No rows selected."
    end
    local entries = {}
    local totalMax = 0
    local validCount = 0
    for _, row in ipairs(rows) do
        local itemID = type(row) == "table" and tonumber(row.itemID) or nil
        local name = type(row) == "table" and tostring(row.name or "") or ""
        local maxPrice = type(row) == "table" and math.floor(tonumber(row.buy) or 0) or 0
        local valid = itemID ~= nil and itemID > 0 and name:match("%S") ~= nil and maxPrice > 0
        local entry = {
            itemID = itemID,
            itemKey = type(row) == "table" and copyItemKey(row.itemKey) or nil,
            name = name:match("%S") and name or ("Item " .. tostring(itemID or "?")),
            maxPrice = maxPrice,
            quantity = 1,
            valid = valid,
            reason = valid and nil or "missing item or buy price",
        }
        entries[#entries + 1] = entry
        if valid then
            validCount = validCount + 1
            totalMax = totalMax + maxPrice
        end
    end
    if validCount == 0 then
        return nil, "Selected rows have no item with a listed buy price."
    end
    return entries, totalMax, validCount
end

function Actions:PluginBuyBusyReason()
    if self.buyQueue then
        return "A bulk buy is already in progress."
    end
    if self.activeBuy or self.job or self.observe then
        return "Another market action is still in progress."
    end
    if self.kitRun then
        return "Kit " .. tostring(self.kitRun.name) .. " is active. Stop it first."
    end
    local Auction = ns.Auction
    if
        Auction
        and (
            Auction.itemBuyout
            or Auction.purchase
            or Auction.quote
            or Auction.quoteGuard
            or Auction.ownCancel
            or Auction.actionPending
        )
    then
        return "Finish the current auction action first."
    end
    return nil
end

function Actions:RequestPluginBuy(rows)
    local entries, totalMaxOrErr, validCount = self:PlanPluginBuySelection(rows)
    if not entries then
        message(totalMaxOrErr or "No rows selected.", true)
        return false
    end
    local busy = self:PluginBuyBusyReason()
    if busy then
        message(busy, true)
        return false
    end
    if self.kitRun then
        message("A kit run is active. Stop it first.", true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI then
        if UI.sellForm and UI.sellForm:IsShown() then
            message("Finish or close the sell form first.", true)
            return false
        end
        if UI.confirm and UI.confirm:IsShown() then
            message("Resolve the current confirmation first.", true)
            return false
        end
    end
    closeBoardIfNeeded()
    local invalidCount = #entries - validCount
    local summary = string.format(
        "Buy %d selected item%s up to %s total? ActionHouse searches each item, buys only at or below its listed price, and asks y before each purchase.",
        validCount,
        validCount == 1 and "" or "s",
        ns.Money.Format(totalMaxOrErr or 0)
    )
    if invalidCount > 0 then
        summary = summary
            .. string.format(" %d selected row%s have no usable item price and will be skipped.", invalidCount, invalidCount == 1 and "" or "s")
    end
    if not UI or not UI.OpenConfirm then
        return false
    end
    local draft = { entries = entries, totalMax = totalMaxOrErr or 0 }
    UI:OpenConfirm(summary, function()
        self:StartPluginBuyQueue(draft)
    end, function()
        message("Bulk buy cancelled.")
    end, nil, {
        action = "buyout",
        visual = true,
        lots = validCount,
        source = "plugin-buy-queue",
    })
    return true
end

function Actions:StartPluginBuyQueue(draft)
    if not draft or type(draft.entries) ~= "table" or #draft.entries == 0 then
        return false
    end
    local busy = self:PluginBuyBusyReason()
    if busy then
        message(busy, true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    local UI = ns.UI
    if UI.state.tab ~= "buy" then
        UI:SetTab("buy")
    end
    if UI.state.tab ~= "buy" then
        message("Could not switch to Buy.", true)
        return false
    end
    self.buyQueue = {
        entries = draft.entries,
        index = 0,
        bought = 0,
        skipped = {},
        stage = "idle",
        token = 0,
        promptToken = 0,
    }
    self:StartNextPluginBuyItem()
    return true
end

function Actions:StartNextPluginBuyItem()
    local queue = self.buyQueue
    if not queue then
        return
    end
    queue.current = nil
    queue.stage = "idle"
    queue.token = (queue.token or 0) + 1
    local entry
    while queue.index < #queue.entries do
        queue.index = queue.index + 1
        local candidate = queue.entries[queue.index]
        if candidate.valid then
            entry = candidate
            break
        end
        queue.skipped[#queue.skipped + 1] = {
            name = candidate.name,
            reason = candidate.reason or "missing item or price",
        }
    end
    if not entry then
        self:FinishPluginBuyQueue()
        return
    end
    queue.current = entry
    local ok, err = self:CheckLive(true)
    if not ok then
        self:AbortPluginBuyQueue(err or "Bulk buy stopped.", true)
        return
    end
    local Auction = ns.Auction
    if
        not Auction
        or Auction.itemBuyout
        or Auction.purchase
        or Auction.quote
        or Auction.quoteGuard
        or Auction.ownCancel
        or Auction.actionPending
    then
        self:AbortPluginBuyQueue("another auction action is in progress", true)
        return
    end
    queue.stage = "search"
    local UI = ns.UI
    if UI and UI.SetMessage then
        UI:SetMessage(
            string.format("Bulk buy %d/%d: searching %s...", queue.index, #queue.entries, entry.name)
        )
    end
    Auction:Search(entry.name, true)
end

function Actions:SkipPluginBuyItem(reason, quiet)
    local queue = self.buyQueue
    if not queue or not queue.current then
        return
    end
    local entry = queue.current
    local text = tostring(reason or "unavailable")
    queue.skipped[#queue.skipped + 1] = { name = entry.name, reason = text }
    if not quiet then
        message(string.format("Skipped %s: %s.", entry.name, text), true)
    end
    queue.current = nil
    queue.stage = "idle"
    queue.token = (queue.token or 0) + 1
    local token = queue.token
    local function advance()
        if self.buyQueue ~= queue or queue.token ~= token then
            return
        end
        self:StartNextPluginBuyItem()
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, advance)
    else
        advance()
    end
end

function Actions:FinishPluginBuyQueue()
    local queue = self.buyQueue
    if not queue then
        return
    end
    self.buyQueue = nil
    queue.stage = "done"
    local bought = tonumber(queue.bought) or 0
    local skipped = queue.skipped or {}
    local text
    if #skipped == 0 then
        text = string.format("Bulk buy complete: bought %d item%s.", bought, bought == 1 and "" or "s")
    else
        local parts = {}
        for index = 1, math.min(#skipped, 3) do
            parts[#parts + 1] = string.format("%s (%s)", skipped[index].name, skipped[index].reason)
        end
        if #skipped > 3 then
            parts[#parts + 1] = string.format("+%d more", #skipped - 3)
        end
        text = string.format(
            "Bulk buy complete: bought %d item%s; skipped %d (%s).",
            bought,
            bought == 1 and "" or "s",
            #skipped,
            table.concat(parts, "; ")
        )
    end
    message(text, bought == 0 and #skipped > 0)
end

function Actions:AbortPluginBuyQueue(reason, isError, silent)
    local queue = self.buyQueue
    if not queue then
        return false
    end
    self.buyQueue = nil
    queue.stage = "aborted"
    queue.current = nil
    local confirm = ns.UI and ns.UI.confirm
    if confirm and confirm:IsShown() and confirm.meta and confirm.meta.pluginBuyQueue == queue then
        confirm:Close()
    end
    local Auction = ns.Auction
    if Auction then
        if Auction.itemBuyout and Auction.itemBuyout.pluginBuyQueue == queue then
            Auction:AbortItemBuyout(reason, false, true)
        end
        local context = Auction.purchase and (Auction.purchase.context or Auction.quoteGuard) or Auction.quoteGuard
        if context and context.kind == "pluginbuy" and context.queue == queue then
            Auction:CancelCommodityPurchase(true)
        end
    end
    if self.activeBuy and self.activeBuy.kind == "pluginbuy" and self.activeBuy.queue == queue then
        self.activeBuy = nil
    end
    if not silent then
        local bought = tonumber(queue.bought) or 0
        local text = reason and tostring(reason) or "Bulk buy stopped."
        text = string.format("%s Bought %d of %d selected rows.", text, bought, #queue.entries)
        message(text, isError)
    end
    return true
end

function Actions:HandlePluginBuyItemComplete(queue, entry, job)
    if self.buyQueue ~= queue or queue.current ~= entry then
        return
    end
    queue.bought = (tonumber(queue.bought) or 0) + (tonumber(job and job.quantity) or tonumber(entry.quantity) or 1)
    queue.current = nil
    queue.stage = "idle"
    self:StartNextPluginBuyItem()
end

function Actions:HandlePluginBuyItemAborted(queue, entry, reason, silent)
    if self.buyQueue ~= queue or queue.current ~= entry then
        return
    end
    self:AbortPluginBuyQueue(reason or "purchase stopped", true, silent)
end

function Actions:HandlePluginBuyItemDetail(queue, entry, rows)
    local Auction = ns.Auction
    local best
    local bestPrice
    local foundAny = false
    for _, row in ipairs(rows or {}) do
        if row.view == "item" and row.auctionID and row.status ~= "yours" then
            local price = math.floor(tonumber(row.buyout) or 0)
            if price > 0 then
                foundAny = true
                if price <= entry.maxPrice and (not bestPrice or price < bestPrice) then
                    best = row
                    bestPrice = price
                end
            end
        end
    end
    if not best then
        if foundAny then
            self:SkipPluginBuyItem(
                string.format("cheapest live buyout is above %s", ns.Money.FormatShort(entry.maxPrice)),
                false
            )
        else
            self:SkipPluginBuyItem("no live buyout listed", false)
        end
        return
    end
    local plan, err = Auction:PlanItemQuantityPurchase(best, tonumber(entry.quantity) or 1)
    if not plan then
        self:SkipPluginBuyItem(err or "could not plan the purchase", false)
        return
    end
    queue.stage = "confirm"
    queue.promptToken = (queue.promptToken or 0) + 1
    local token = queue.promptToken
    local text = string.format(
        "Buy %d %s for %s? Listed price cap: %s.",
        tonumber(plan.quantity) or 1,
        tostring(plan.name or entry.name),
        ns.Money.Format(plan.totalCost),
        ns.Money.FormatShort(entry.maxPrice)
    )
    ns.UI:OpenConfirm(text, function()
        local current = self.buyQueue
        if current ~= queue or queue.current ~= entry or queue.promptToken ~= token then
            return
        end
        plan.onComplete = function(job)
            self:HandlePluginBuyItemComplete(queue, entry, job)
        end
        plan.onAbort = function(job, reason, silent)
            self:HandlePluginBuyItemAborted(queue, entry, reason, silent)
        end
        plan.pluginBuyQueue = queue
        if not Auction:StartItemBuyoutPlan(plan) then
            if self.buyQueue == queue and queue.current == entry then
                self:SkipPluginBuyItem("the listing was no longer available", false)
            end
        end
    end, function()
        local current = self.buyQueue
        if current == queue and queue.current == entry and queue.promptToken == token then
            self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        end
    end, nil, {
        action = "buyout",
        visual = true,
        lots = tonumber(plan.quantity) or 1,
        source = "plugin-buy-queue",
        pluginBuyQueue = queue,
        promptToken = token,
    })
end

function Actions:HandlePluginBuyCommodityDetail(queue, entry, rows)
    local cheapest
    local cheapestPrice
    for _, row in ipairs(rows or {}) do
        if row.view == "commodity" then
            local price = tonumber(row.price) or 0
            local qty = tonumber(row.qty) or 0
            if price > 0 and qty > 0 and (not cheapestPrice or price < cheapestPrice) then
                cheapest = row
                cheapestPrice = price
            end
        end
    end
    if not cheapest then
        self:SkipPluginBuyItem("no live commodity lots listed", false)
        return
    end
    if cheapest.status == "yours" then
        self:SkipPluginBuyItem("the cheapest lot is your own listing", false)
        return
    end
    if cheapestPrice > entry.maxPrice then
        self:SkipPluginBuyItem(
            string.format("cheapest live price is above %s", ns.Money.FormatShort(entry.maxPrice)),
            false
        )
        return
    end
    local quantity = tonumber(entry.quantity) or 1
    queue.stage = "confirm"
    queue.promptToken = (queue.promptToken or 0) + 1
    local token = queue.promptToken
    local text = string.format(
        "Buy %d %s up to %s each? Live price: %s.",
        quantity,
        entry.name,
        ns.Money.FormatShort(entry.maxPrice),
        ns.Money.FormatShort(cheapestPrice)
    )
    ns.UI:OpenConfirm(text, function()
        local current = self.buyQueue
        if current ~= queue or queue.current ~= entry or queue.promptToken ~= token then
            return
        end
        local Auction = ns.Auction
        if
            not Auction.detail
            or tonumber(Auction.detail.itemID) ~= entry.itemID
            or not Auction.detail.isCommodity
        then
            self:SkipPluginBuyItem("the commodity is no longer open", false)
            return
        end
        local context = {
            kind = "pluginbuy",
            queue = queue,
            entry = entry,
            quantity = quantity,
            maxPrice = entry.maxPrice,
        }
        if Auction.quoteGuard then
            Auction.quoteGuard = nil
        end
        Auction.quoteGuard = context
        self.activeBuy = context
        queue.stage = "commodity"
        Auction:StartCommodityPurchase(quantity)
        if not Auction.purchase then
            if Auction.quoteGuard == context then
                Auction.quoteGuard = nil
            end
            if self.activeBuy == context then
                self.activeBuy = nil
            end
            if self.buyQueue == queue and queue.current == entry then
                self:SkipPluginBuyItem("could not request a commodity quote", false)
            end
        end
    end, function()
        local current = self.buyQueue
        if current == queue and queue.current == entry and queue.promptToken == token then
            self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        end
    end, nil, {
        action = "buyout",
        visual = true,
        lots = quantity,
        source = "plugin-buy-queue",
        pluginBuyQueue = queue,
        promptToken = token,
    })
end

function Actions:HandlePluginBuyResults(kind)
    local queue = self.buyQueue
    if not queue or not queue.current then
        return
    end
    local entry = queue.current
    local Auction = ns.Auction
    if not Auction then
        return
    end
    if queue.stage == "search" and kind == "browse" then
        if Auction.mode ~= "browse" then
            return
        end
        local exact
        local fallback
        for _, row in ipairs(Auction:GetRows() or {}) do
            if tonumber(row.itemID) == entry.itemID then
                if itemKeyMatches(entry.itemKey, row.itemKey) then
                    exact = row
                    break
                end
                fallback = fallback or row
            end
        end
        local row = exact or fallback
        if not row then
            self:SkipPluginBuyItem("no live item found", false)
            return
        end
        queue.stage = "detail"
        Auction:OpenItem(row)
        return
    end
    if queue.stage == "detail" and kind == "detail" then
        if Auction.mode ~= "detail" or not Auction.detail then
            return
        end
        if tonumber(Auction.detail.itemID) ~= entry.itemID then
            return
        end
        if Auction.detail.isCommodity then
            self:HandlePluginBuyCommodityDetail(queue, entry, Auction:GetRows() or {})
        else
            self:HandlePluginBuyItemDetail(queue, entry, Auction:GetRows() or {})
        end
    end
end

function Actions:OnAuctionResults(kind)
    if self.buyQueue then
        self:HandlePluginBuyResults(kind)
        return
    end
    if self.job then
        self:HandleQueryResults(kind)
    end
end

function Actions:OnAuctionFailed(_, reason)
    if self.buyQueue then
        local queue = self.buyQueue
        if queue and queue.current then
            self:SkipPluginBuyItem(reason or "auction query failed", false)
        else
            self:AbortPluginBuyQueue(reason or "auction query failed", true)
        end
        return
    end
    if self.job then
        self:FailJob(reason or "Auction house query failed.")
    end
end

-- Quote and purchase lifecycle ----------------------------------------------

function Actions:CheckQuote(guard, quote)
    if not guard or not quote then
        return true
    end
    if ns.Auction.quoteGuard == guard then
        ns.Auction.quoteGuard = nil
    end
    local maxTotal = (tonumber(guard.quantity) or 0) * (tonumber(guard.maxPrice) or 0)
    if maxTotal > 0 and (tonumber(quote.totalPrice) or 0) > maxTotal then
        local reason = string.format(
            "Quote for %s exceeds the %s ceiling; purchase cancelled.",
            ns.Money.Format(quote.totalPrice),
            ns.Money.FormatShort(guard.maxPrice)
        )
        if guard.kind == "pluginbuy" then
            guard.failedReason = reason
            if ns.Auction and ns.Auction.purchase then
                ns.Auction.purchase.context = guard
            end
        end
        ns.Auction:CancelCommodityPurchase(true)
        self.activeBuy = nil
        message(reason, true)
        if guard.kind == "kitbuy" then
            self:PauseKit("quote exceeded a component cap")
        elseif guard.kind == "pluginbuy" then
            if self.buyQueue and guard.queue == self.buyQueue and self.buyQueue.current == guard.entry then
                self:SkipPluginBuyItem(reason, true)
            end
        end
        return false
    end
    if guard.kind == "pluginbuy" then
        quote.requireConfirm = true
        quote.pluginBuyQueue = guard.queue
    end
    if guard.kind == "kitbuy" and self.kitRun and (tonumber(self.kitRun.budget) or 0) > 0 then
        local run = self.kitRun
        local reserve = 0
        for index = (run.index or 1) + 1, #(run.steps or {}) do
            local step = run.steps[index]
            if step then
                reserve = reserve
                    + (tonumber(step.estimate) or ((tonumber(step.buyQty) or 0) * (tonumber(step.maxPrice) or 0)))
            end
        end
        local allowed = (tonumber(run.budget) or 0) - (tonumber(run.spent) or 0) - reserve
        if (tonumber(quote.totalPrice) or 0) > allowed then
            ns.Auction:CancelCommodityPurchase(true)
            self.activeBuy = nil
            message(
                string.format(
                    "Quote for %s would exceed the remaining kit budget (%s available); purchase cancelled.",
                    ns.Money.Format(quote.totalPrice),
                    ns.Money.FormatShort(math.max(0, allowed))
                ),
                true
            )
            self:PauseKit("budget exceeded")
            return false
        end
    end
    guard.quote = quote
    guard.actualCost = tonumber(quote.totalPrice) or 0
    if quote.source ~= "selection" and guard.lotCount then
        quote.lotCount = guard.lotCount
        quote.source = "selection"
        quote.estimatedTotal = guard.expectedCost
        quote.maxPrice = guard.maxPrice
    end
    return true
end

function Actions:OnPurchaseSucceeded(context, quote)
    context = context or self.activeBuy
    local guard = ns.Auction and ns.Auction.quoteGuard
    if not context and guard and guard.quote == quote then
        context = guard
    end
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            queue.bought = (tonumber(queue.bought) or 0) + (tonumber(context.quantity) or 1)
            queue.current = nil
            queue.stage = "idle"
            self:StartNextPluginBuyItem()
        end
        if ns.UI and ns.UI.Touch then
            ns.UI:Touch()
        end
        return
    end
    if not context or not context.spec then
        return
    end
    local spec = context.spec
    self:RememberLast(spec, spec.quantity)
    if context.obs then
        context.obs.source = "purchase"
        context.obs.canFill = true
        if context.kind == "buy" then
            ns.Targets:Observe(ns.Targets:KeyFor(spec.itemID), context.obs)
        end
    end
    if context.kind == "kitbuy" and self.kitRun then
        self:HandleKitPurchaseSuccess(context, quote)
    end
    if ns.UI and ns.UI.Touch then
        ns.UI:Touch()
    end
end

function Actions:OnPurchaseCancelled(context)
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            if context.failedReason then
                self:SkipPluginBuyItem(context.failedReason, true)
            else
                self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
            end
        end
        return
    end
    if context and context.kind == "kitbuy" and self.kitRun then
        self:PauseKit("purchase cancelled")
    end
end

function Actions:OnPurchaseFailed(context, reason)
    self.activeBuy = nil
    if context and context.kind == "pluginbuy" then
        local queue = self.buyQueue
        if queue and context.queue == queue and queue.current == context.entry then
            self:SkipPluginBuyItem(reason or "purchase failed", false)
        end
        return
    end
    if context and context.kind == "kitbuy" and self.kitRun then
        self:PauseKit(reason or "purchase failed")
    end
end

function Actions:OnPostSucceeded(form)
    if not form or not form.intentSpec then
        return
    end
    local spec = form.intentSpec
    local quantity = spec.quantity
    if ns.Sell and ns.Sell.GetFormQuantity then
        local ok, qty = pcall(ns.Sell.GetFormQuantity, ns.Sell, form)
        if ok and tonumber(qty) then
            quantity = tonumber(qty)
        end
    end
    local pricing = spec.pricing
    if type(pricing) == "table" and pricing.mode ~= "fixed" then
        local actualDuration = spec.duration
        if ns.Sell and ns.Sell.GetField then
            local field = ns.Sell:GetField(form, "duration")
            if field and field.value then
                actualDuration = field.value
            end
        end
        self:SetRule(form.itemID, pricing, actualDuration, form.name)
        self:RememberLast({
            kind = "post",
            itemID = form.itemID,
            itemName = form.name,
            quantity = quantity,
            pricing = pricing,
            duration = actualDuration,
        }, quantity)
    end
    form.intentSpec = nil
end

-- Observation queue ---------------------------------------------------------

function Actions:ObserveMany(requests, done)
    if self.observe or self.job or self.activeBuy or self.buyQueue then
        message("Another market action is still in progress.", true)
        if done then
            done({}, true)
        end
        return false
    end
    if not requests or #requests == 0 then
        if done then
            done({}, false)
        end
        return true
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        if done then
            done({}, true)
        end
        return false
    end
    self.observe = {
        requests = requests,
        index = 0,
        results = {},
        done = done,
        cancelled = false,
    }
    self:StartNextObserve()
    return true
end

function Actions:StartNextObserve()
    local observe = self.observe
    if not observe then
        return
    end
    if observe.cancelled or observe.index >= #observe.requests then
        self:FinishObserve()
        return
    end
    observe.index = observe.index + 1
    local request = observe.requests[observe.index]
    if not request or not request.itemID then
        self:StartNextObserve()
        return
    end
    local liveOk, liveErr = self:CheckLive(true)
    if not liveOk then
        observe.cancelled = true
        message(liveErr, true)
        self:FinishObserve()
        return
    end
    self.job = {
        kind = "observe",
        request = request,
        stage = "resolve",
        armed = true,
        opts = { background = true },
        suppressHistory = true,
    }
    self:SetSuppressHistory(true)
    self:SendItemQuery({ itemID = request.itemID, itemName = request.name })
end

function Actions:AdvanceObserve()
    local observe = self.observe
    if not observe then
        return
    end
    if observe.cancelled or observe.index >= #observe.requests then
        self:FinishObserve()
    else
        self:StartNextObserve()
    end
end

function Actions:FinishObserve()
    local observe = self.observe
    if not observe then
        return
    end
    self.observe = nil
    local callback = observe.done
    if callback then
        local ok, err = pcall(callback, observe.results, observe.cancelled)
        if not ok then
            message("Target check callback failed: " .. tostring(err), true)
        end
    end
end

function Actions:CancelBackground()
    local observe = self.observe
    if not observe then
        return
    end
    observe.cancelled = true
    if not self.job then
        self:FinishObserve()
    end
end

function Actions:CancelPending()
    if self.buyQueue then
        self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        return
    end
    local job = self.job
    if not job then
        return
    end
    if job.kind == "observe" then
        self:CancelBackground()
        return
    end
    local wasKit = job.opts and job.opts.kit
    local importKit = job.kind == "kitimport" and job.kitName or nil
    self:FinishJob()
    if wasKit then
        self:PauseKit("resolution cancelled")
    elseif importKit then
        message("Auctionator import cancelled; partial components may remain in kit " .. tostring(importKit) .. ".")
    else
        message("Action cancelled.")
    end
end

-- Kit runs ------------------------------------------------------------------

function Actions:HandleKitPurchaseSuccess(context, quote)
    local run = self.kitRun
    if not run then
        return
    end
    run.spent = (tonumber(run.spent) or 0) + (tonumber(quote and quote.totalPrice) or tonumber(context.actualCost) or 0)
    run.index = run.index + 1
    self.transitioning = true
    local token = (run.timerToken or 0) + 1
    run.timerToken = token
    C_Timer.After(KIT_STEP_DELAY, function()
        if self.kitRun ~= run or run.timerToken ~= token or run.paused then
            return
        end
        self.transitioning = false
        self:NextKitStep()
    end)
end

function Actions:NextKitStep()
    local run = self.kitRun
    if not run or run.paused then
        return
    end
    local step = run.steps[run.index]
    if not step then
        local spent = tonumber(run.spent) or 0
        local name = run.name
        self.kitRun = nil
        self.transitioning = false
        message(string.format("Kit %s complete. Spent %s.", tostring(name), ns.Money.FormatShort(spent)))
        if ns.UI and ns.UI.OpenBoard then
            ns.UI:OpenBoard("kit", { kit = name })
        end
        return
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        self:PauseKit(err)
        return
    end
    if self.activeBuy or self.job then
        self:PauseKit("another action interrupted the run")
        return
    end
    local spec = {
        kind = "buy",
        itemID = step.itemID,
        itemName = step.name,
        quantity = step.buyQty,
        maxPrice = step.maxPrice,
    }
    local started = self:Start(spec, {
        kind = "kitbuy",
        kit = true,
        source = "kit",
    })
    if not started then
        self:PauseKit("could not start the next component")
    end
end

function Actions:RunKit(name, opts)
    opts = opts or {}
    if not ns.Kits then
        message("Kits are unavailable.", true)
        return false
    end
    local kit = ns.Kits:Get(name)
    if not kit then
        message("No kit named " .. tostring(name) .. ".", true)
        return false
    end
    if #(kit.components or {}) == 0 then
        message("Kit " .. kit.name .. " has no components.", true)
        return false
    end
    if self.job or self.observe or self.activeBuy or self.buyQueue then
        message("Another market action is still in progress.", true)
        return false
    end
    if self.kitRun and not (self.kitRun.paused and self.kitRun.id == kit.id) then
        local reason = self.kitRun.paused and " is already paused. Stop it first." or " is already running."
        message("Kit " .. tostring(self.kitRun.name) .. reason, true)
        return false
    end
    local ok, err = self:CheckLive(true)
    if not ok then
        message(err, true)
        return false
    end
    if ns.UI.sellForm and ns.UI.sellForm:IsShown() then
        message("Finish or close the sell form first.", true)
        return false
    end
    local priorRun = self.kitRun
    local spent = priorRun and priorRun.id == kit.id and priorRun.spent or 0
    local plan = ns.Kits:Plan(kit)
    local requests = {}
    for _, row in ipairs(plan.rows) do
        if row.buyQty > 0 then
            requests[#requests + 1] = {
                itemID = row.itemID,
                name = row.name,
                qty = row.buyQty,
                maxPrice = row.maxPrice,
                targetKey = ns.Targets:KeyFor(row.itemID),
            }
        end
    end
    if #requests == 0 then
        if priorRun and priorRun.id == kit.id then
            self.kitRun = nil
        end
        message("Kit " .. kit.name .. " is already covered by your bags.")
        if ns.UI.OpenBoard then
            ns.UI:OpenBoard("kit", { kit = kit.name })
        end
        return true
    end
    if ns.UI.OpenBoard then
        ns.UI:OpenBoard("kit", { kit = kit.name, busy = true, note = "Checking current prices..." })
    end
    local started = self:ObserveMany(requests, function(results, cancelled)
        if cancelled then
            if ns.UI.board and ns.UI.board:IsShown() then
                ns.UI.board:SetBusy(false)
            end
            local run = self.kitRun
            if run and run.id == kit.id and not run.paused then
                self.kitRun = nil
            end
            return
        end
        local blockers = {}
        local steps = {}
        local estimatedTotal = 0
        for _, request in ipairs(requests) do
            local obs = results[request.itemID]
            if
                not obs
                or (tonumber(obs.best) or math.huge) > request.maxPrice
                or (tonumber(obs.available) or 0) < request.qty
            then
                blockers[#blockers + 1] = string.format(
                    "%s (%d needed at ≤%s)",
                    request.name,
                    request.qty,
                    ns.Money.FormatShort(request.maxPrice)
                )
            else
                local cost = tonumber(obs.estimatedCost) or (request.qty * (tonumber(obs.best) or request.maxPrice))
                estimatedTotal = estimatedTotal + cost
                steps[#steps + 1] = {
                    itemID = request.itemID,
                    name = request.name,
                    buyQty = request.qty,
                    maxPrice = request.maxPrice,
                    estimate = cost,
                    observation = obs,
                }
            end
        end
        local budget = tonumber(kit.budget) or 0
        if #blockers == 0 and budget > 0 and (spent + estimatedTotal) > budget then
            blockers[#blockers + 1] = string.format(
                "budget: estimate %s + spent %s exceeds %s",
                ns.Money.FormatShort(estimatedTotal),
                ns.Money.FormatShort(spent),
                ns.Money.FormatShort(budget)
            )
        end
        if #blockers > 0 then
            if ns.Kits then
                ns.Kits.lastObservations = results
                ns.Kits.lastObservationsKit = kit.id
            end
            if ns.UI.board and ns.UI.board:IsShown() then
                ns.UI.board:SetBusy(false)
                ns.UI.board:SetNote("Blocked: " .. table.concat(blockers, "; "), true)
                ns.UI.board:Render()
            end
            message("Kit " .. kit.name .. " blocked: " .. table.concat(blockers, "; "), true)
            return
        end
        self.kitRun = {
            id = kit.id,
            name = kit.name,
            steps = steps,
            index = 1,
            spent = spent,
            budget = budget,
            paused = false,
            observations = results,
        }
        if ns.Kits then
            ns.Kits.lastObservations = results
            ns.Kits.lastObservationsKit = kit.id
        end
        if ns.UI.board and ns.UI.board:IsShown() then
            ns.UI.board:Hide()
        end
        self:NextKitStep()
    end)
    if not started and ns.UI.board and ns.UI.board:IsShown() then
        ns.UI.board:SetBusy(false)
        ns.UI.board:Render()
    end
    return started
end

function Actions:StopKit(name)
    local run = self.kitRun
    if not run then
        message("No kit run is active.")
        return false
    end
    if name and tostring(name):lower() ~= tostring(run.id) then
        message("Kit " .. tostring(run.name) .. " is the active run, not " .. tostring(name) .. ".", true)
        return false
    end
    run.paused = true
    if self.activeBuy and self.activeBuy.kind == "kitbuy" then
        if ns.Auction and ns.Auction.CancelCommodityPurchase then
            ns.Auction:CancelCommodityPurchase(true)
        end
        self.activeBuy = nil
    end
    if self.job and self.job.opts and self.job.opts.kit then
        self:FinishJob()
    end
    local label = run.name
    self.kitRun = nil
    self.transitioning = false
    message("Kit " .. tostring(label) .. " stopped.")
    if ns.UI.board and ns.UI.board:IsShown() then
        ns.UI.board:SetBusy(false)
        ns.UI.board:Render()
    end
    return true
end

function Actions:CapturesKeys()
    if self.buyQueue then
        return true
    end
    if self.observe and not (ns.UI and ns.UI.board and ns.UI.board:IsShown()) then
        return true
    end
    if self.job then
        return true
    end
    if self.transitioning then
        return true
    end
    if self.kitRun and not self.kitRun.paused and not self.activeBuy and not self.job then
        return true
    end
    return false
end

function Actions:HandleCapturedKey(token)
    if token == "Esc" then
        if self.buyQueue then
            self:AbortPluginBuyQueue("Bulk buy cancelled.", false)
        elseif self.kitRun and not self.kitRun.paused and not self.job then
            self:StopKit()
        elseif self.observe and not self.job then
            self:CancelBackground()
        else
            self:CancelPending()
        end
    end
    return true
end

function Actions:OnUIHidden()
    if self.buyQueue then
        self:AbortPluginBuyQueue("Auction house closed.", false, true)
    end
    if self.job then
        local job = self.job
        if job.kind == "observe" then
            self.job = nil
            self:SetSuppressHistory(false)
            if self.observe then
                self.observe.cancelled = true
                self:FinishObserve()
            end
        else
            local wasKit = job.opts and job.opts.kit
            self:FinishJob()
            if wasKit and self.kitRun then
                self.kitRun.paused = true
            end
        end
    end
    if self.observe then
        self.observe.cancelled = true
        if not self.job then
            self:FinishObserve()
        end
    end
    if self.kitRun and not self.kitRun.paused then
        self:PauseKit("auction house closed")
    end
    self.activeBuy = nil
    self.transitioning = false
end
