local ns = {}
local passed = 0
local failed = 0

local function loadModule(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("ActionHouse", ns)
end

local function check(name, condition, detail)
    if condition then
        passed = passed + 1
        return
    end
    failed = failed + 1
    io.write("FAIL ", name, detail and (" - " .. tostring(detail)) or "", "\n")
end

local function eq(name, actual, expected)
    check(name, actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

loadModule("Core/Compat.lua")
_G.GetNormalizedRealmName = function()
    return nil
end
_G.GetRealmName = function()
    return "TestRealm"
end
eq("compat realm falls back to GetRealmName", ns.Compat.RealmName(), "TestRealm")
local savedTimeLeft = rawget(_G, "AUCTION_TIME_LEFT3")
_G.AUCTION_TIME_LEFT3 = nil
eq("compat auction time band has fallback", ns.Compat.FormatAuctionTime(2), "Long")
_G.AUCTION_TIME_LEFT3 = savedTimeLeft
_G.GetNormalizedRealmName = nil
ns.Compat.ahOpen = true
do
    local oldFrame = rawget(_G, "AuctionHouseFrame")
    local oldAPI = rawget(_G, "C_AuctionHouse")
    local oldAhOpen = ns.Compat.ahOpen
    _G.AuctionHouseFrame = {
        IsShown = function()
            return false
        end,
    }
    _G.C_AuctionHouse = nil
    ns.Compat.ahOpen = true
    eq("compat AH open uses tracked AUCTION_HOUSE_SHOW state", ns.Compat:IsAuctionHouseOpen(), true)
    ns.Compat.ahOpen = false
    eq("compat AH closed uses tracked AUCTION_HOUSE_CLOSED state", ns.Compat:IsAuctionHouseOpen(), false)
    ns.Compat.ahOpen = nil
    eq("compat AH open defaults false without API or tracked state", ns.Compat:IsAuctionHouseOpen(), false)
    _G.C_AuctionHouse = {
        IsAuctionHouseOpen = function()
            return true
        end,
    }
    eq("compat AH open prefers C_AuctionHouse", ns.Compat:IsAuctionHouseOpen(), true)
    _G.C_AuctionHouse = {
        IsAuctionHouseOpen = function()
            return false
        end,
    }
    ns.Compat.ahOpen = true
    eq("compat AH closed prefers C_AuctionHouse", ns.Compat:IsAuctionHouseOpen(), false)
    _G.AuctionHouseFrame = oldFrame
    _G.C_AuctionHouse = oldAPI
    ns.Compat.ahOpen = oldAhOpen
end
loadModule("Util/Money.lua")
loadModule("Util/Keys.lua")
loadModule("Util/Gamepad.lua")
loadModule("Core/CancelService.lua")
loadModule("Core/ProtectedActions.lua")
loadModule("Core/State.lua")
loadModule("Core/Market.lua")
loadModule("History/HistoryStore.lua")
loadModule("History/HistoryAuctionator.lua")
loadModule("History/History.lua")
loadModule("Core/Value.lua")
loadModule("Core/Targets.lua")
loadModule("Core/Kits.lua")
loadModule("Actions/ActionsParse.lua")
loadModule("Actions/ActionsPluginBuy.lua")
loadModule("Actions/ActionsKits.lua")
loadModule("Actions/Actions.lua")
loadModule("Core/Demo.lua")
loadModule("Tutorial/TutorialLessons.lua")
loadModule("Tutorial/TutorialPresentation.lua")
loadModule("Tutorial/Tutorial.lua")
loadModule("Core/CategoryData.lua")
loadModule("Core/Categories.lua")
loadModule("Core/ItemIndex.lua")
loadModule("Core/Filters.lua")
loadModule("Core/Scan.lua")
loadModule("Commands/CommandsCore.lua")
loadModule("Commands/CommandsPlugins.lua")
loadModule("Commands/CommandsBrowse.lua")
loadModule("Commands/CommandsAuction.lua")
loadModule("Commands/CommandsTargets.lua")
loadModule("Commands/CommandsHistory.lua")
loadModule("Commands/CommandsTheme.lua")
loadModule("Commands/Commands.lua")

do
    local expected = {
        "help",
        "tutorial",
        "demo",
        "probe",
        "probedump",
        "keytest",
        "status",
        "mem",
        "throttle",
        "reload",
        "back",
        "refresh",
        "price",
        "live",
        "toggle",
        "focus",
        "q",
        "blizzard",
        "tab",
        "sell",
        "owned",
        "bids",
        "upgrades",
        "settings",
        "plugins",
        "raise",
        "search",
        "filter",
        "clear",
        "sort",
        "set",
        "messages",
        "version",
        "update",
        "buy",
        "bid",
        "post",
        "cancel",
        "more",
        "auctionator",
        "scan",
        "want",
        "wants",
        "unwant",
        "kits",
        "kit",
        "rules",
        "history",
        "filters",
        "favorites",
        "theme",
    }
    local names = ns.Commands:Complete("")
    eq("command table count", #names, #expected)
    eq("command table order", table.concat(names, ","), table.concat(expected, ","))
    eq("command table first entry", names[1], "help")
    eq("command table plugins entry", names[25], "plugins")
    eq("command table buy entry", names[35], "buy")
    eq("command table last entry", names[#names], "theme")
    eq("command table alias lookup", ns.Commands:IsCoreCommand("hist"), true)
end

do
    local pluginNs = {}
    local function loadAddonFile(path)
        local chunk, err = loadfile(path)
        assert(chunk, path .. ": " .. tostring(err))
        chunk("ActionHouse_Auctionator", pluginNs)
    end
    loadAddonFile("ActionHouse_Auctionator/Auctionator.lua")
    loadAddonFile("ActionHouse_Auctionator/Scan.lua")
    pluginNs.db = {
        auctionatorPrices = true,
        auctionatorAutoScan = false,
        auctionatorScanAfterAction = false,
        auctionatorPeriodicScan = false,
        auctionatorScanInterval = 60,
        auctionatorLastScanAt = 0,
    }
    pluginNs.enabled = true
    pluginNs.api = {
        Now = function()
            return ns.Compat.Now()
        end,
        Notify = function(text, isError)
            if type(ns.Notify) == "function" then
                return ns:Notify(text, isError)
            end
        end,
        IsAuctionHouseOpen = function()
            return type(ns.Compat.IsAuctionHouseOpen) == "function" and ns.Compat:IsAuctionHouseOpen() or false
        end,
        IsScanBusy = function()
            return false, nil
        end,
        RecordScanHistory = function()
            return ns.History and ns.History:RecordScan() or 0
        end,
        NotifyExternalDataChanged = function()
            ns.Market:OnDatabaseUpdate()
        end,
        IsMarketQueryPending = function()
            return ns.Manage and ns.Manage:IsMarketQueryPending() or false
        end,
        ScheduleMarketCheck = function(delay)
            if ns.Manage then
                pcall(ns.Manage.ScheduleMarketCheck, ns.Manage, delay)
            end
        end,
        ResumeSellPriceAfterMarket = function()
            if ns.Sell then
                pcall(ns.Sell.ResumePriceAfterMarket, ns.Sell)
            end
        end,
    }
    pluginNs.onDatabaseUpdate = function()
        ns.Market:OnDatabaseUpdate()
    end
    ns.Market:RegisterProvider("test.auctionator", pluginNs.Auctionator)
    ns.Scan:RegisterProvider("test.auctionator", pluginNs.Scan)
    ns._testAuctionatorProvider = pluginNs
end

local Money = ns.Money
local Keys = ns.Keys
local State = ns.State
local History = ns.History
local Demo = ns.Demo
local Scan = ns.Scan

eq("money parse 1g 2s 3c", Money.Parse("1g 2s 3c"), 10203)
eq("money parse 1.5g", Money.Parse("1.5g"), 15000)
eq("money parse 2g50s", Money.Parse("2g50s"), 25000)
eq("money parse 15000c", Money.Parse("15000c"), 15000)
eq("money parse bare", Money.Parse("15000"), 15000)
eq("money parse zero", Money.Parse("0"), 0)
eq("money parse invalid", Money.Parse("abc"), nil)
eq("money parse negative", Money.Parse("-1c"), nil)
eq("money format full", Money.Format(10203), "1g 2s 3c")
eq("money format zero", Money.Format(0), "0c")
eq("money format short gold", Money.FormatShort(10000), "1g")
eq("money format short mix", Money.FormatShort(10101), "1g 1s")
eq("money format short copper", Money.FormatShort(101), "1s 1c")

eq("quantity max", Money.ParseQuantity("max", 120), 120)
eq("quantity all", Money.ParseQuantity("all", 120), 120)
eq("quantity valid", Money.ParseQuantity("25", 120), 25)
eq("quantity too big", Money.ParseQuantity("121", 120), nil)
eq("quantity zero", Money.ParseQuantity("0", 120), nil)
eq("quantity invalid", Money.ParseQuantity("1.5", 120), nil)

eq("key lower", Keys.Normalize("A", false, false, false), "a")
eq("key upper", Keys.Normalize("A", true, false, false), "A")
eq("key ctrl", Keys.Normalize("D", false, true, false), "C-d")
eq("key ctrl equals", Keys.Normalize("=", false, true, false), "C-=")
eq("key ctrl plus", Keys.Normalize("=", true, true, false), "C-+")
eq("key ctrl minus", Keys.Normalize("-", false, true, false), "C--")
eq("key ctrl underscore", Keys.Normalize("-", true, true, false), "C-_")
eq("key colon", Keys.Normalize("SEMICOLON", true, false, false), ":")
eq("key colon char", Keys.Normalize(";", true, false, false), ":")
eq("key slash", Keys.Normalize("SLASH", false, false, false), "/")
eq("key question", Keys.Normalize("/", true, false, false), "?")
eq("key escape", Keys.Normalize("ESCAPE", false, false, false), "Esc")
eq("key shift tab", Keys.Normalize("TAB", true, false, false), "S-Tab")
eq("key digit", Keys.Normalize("1", false, false, false), "1")
eq("key shifted digit", Keys.Normalize("8", true, false, false), "*")
eq("key shifted hash", Keys.Normalize("3", true, false, false), "#")
eq("key space", Keys.Normalize("SPACE", false, false, false), "Space")
eq("nav down j", Keys.Navigation("j"), "Down")
eq("nav down s", Keys.Navigation("s"), "Down")
eq("nav down arrow", Keys.Navigation("Down"), "Down")
eq("nav up k", Keys.Navigation("k"), "Up")
eq("nav up w", Keys.Navigation("w"), "Up")
eq("nav up arrow", Keys.Navigation("Up"), "Up")
eq("nav next l", Keys.Navigation("l"), "Tab")
eq("nav next d", Keys.Navigation("d"), "Tab")
eq("nav next tab", Keys.Navigation("Tab"), "Tab")
eq("nav previous h", Keys.Navigation("h"), "S-Tab")
eq("nav previous a", Keys.Navigation("a"), "S-Tab")
eq("nav previous shift tab", Keys.Navigation("S-Tab"), "S-Tab")
eq("nav leaves uppercase A alone", Keys.Navigation("A"), nil)
eq("nav leaves unknown alone", Keys.Navigation("x"), nil)
check("left click name", Keys.IsLeftClick("LeftButton"))
check("left click number", Keys.IsLeftClick(1))
check("right click name", Keys.IsRightClick("RightButton"))
check("right click number", Keys.IsRightClick(2))
check("middle click name", Keys.IsMiddleClick("MiddleButton"))
check("middle click number", Keys.IsMiddleClick(3))
check("right click rejects left", not Keys.IsRightClick("LeftButton") and not Keys.IsRightClick(1))

local function fixtureRows(count)
    local rows = {}
    for index = 1, count do
        rows[index] = {
            name = string.format("Item %03d", index),
            quality = (index % 5),
            level = index,
            qty = index * 2,
            price = index * 100,
            buyout = index * 200,
            time = "12h",
            timeValue = index,
            kind = index % 2 == 0 and "commodity" or "item",
            status = "active",
            seller = "Seller " .. index,
        }
    end
    return rows
end

local state = State.New()
state:SetRows(fixtureRows(100), true)
eq("state count", state:GetRowCount(), 100)
eq("state cursor start", state.cursor, 1)
state:Move(5)
eq("state move", state.cursor, 6)
state:End()
eq("state end", state.cursor, 100)
state:Home()
eq("state home", state.cursor, 1)
state:SetCursor(50)
state:EnsureVisible(10, 2)
check(
    "state cursor visible",
    state.cursor >= state.top and state.cursor <= state.top + 9,
    state.cursor .. "/" .. state.top
)
state:Page(1, 10)
check("state page", state.cursor > 50, state.cursor)

state:SetCursor(1)
state:StartVisual()
state:SetCursor(7)
local from, to = state:GetVisualRange()
eq("visual from", from, 1)
eq("visual to", to, 7)
eq("visual selection", #state:GetSelection(), 7)
state:StopVisual()
state:StartVisualAt(4, 2)
from, to = state:GetVisualRange()
eq("visual start at anchor", from, 2)
eq("visual start at cursor", to, 4)
eq("visual start at selection", #state:GetSelection(), 3)
state:StopVisual()

local CancelService = ns.CancelService
local cancelRows = { { id = 1 }, { id = 2 }, { id = 3 } }
local cancelJob = CancelService.NewJob(cancelRows, 1)
eq("cancel job total", cancelJob.total, 3)
eq("cancel job skipped", cancelJob.skipped, 1)
eq("cancel job state", cancelJob.state, "ready")
local nextCancelRow = CancelService.NextRow(cancelJob, function(row)
    return row.id ~= 2
end)
eq("cancel next row", nextCancelRow and nextCancelRow.id, 1)
local key = CancelService.RecordPending(cancelJob, 1, nextCancelRow)
eq("cancel pending key", key, 1)
eq("cancel pending count", CancelService.PendingCount(cancelJob), 1)
eq("cancel pending index", cancelJob.index, 2)
eq("cancel pending state", cancelJob.state, "awaiting-server")
local token = CancelService.BeginPrompt(cancelJob, 42)
eq("cancel prompt token", token, 1)
check("cancel prompt awaits", cancelJob.awaitingConfirm == true and cancelJob.state == "awaiting-confirm")
CancelService.ClearPrompt(cancelJob)
check(
    "cancel prompt cleared",
    cancelJob.awaitingConfirm == false
        and cancelJob.promptToken == 2
)
local thirdRow = CancelService.NextRow(cancelJob, function(row)
    return row.id ~= 2
end)
eq("cancel skips ineligible row", thirdRow and thirdRow.id, 3)
eq("cancel skipped count", cancelJob.skipped, 2)
CancelService.RecordPending(cancelJob, 3, thirdRow)
eq("cancel two pending", CancelService.PendingCount(cancelJob), 2)
local takenKey, takenRow = CancelService.TakePending(cancelJob, 1)
eq("cancel take pending key", takenKey, 1)
eq("cancel take pending row", takenRow and takenRow.id, 1)
eq("cancel pending after take", CancelService.PendingCount(cancelJob), 1)
eq("cancel drop pending", CancelService.DropPending(cancelJob), 1)
check("cancel drop marks failed", cancelJob.failed == 1 and CancelService.PendingCount(cancelJob) == 0)
CancelService.Clear(cancelJob, "aborted")
eq("cancel clear state", cancelJob.state, "aborted")
check("cancel clear resets queue", cancelJob.awaitingConfirm == false and next(cancelJob.pending) == nil)

local stoppedJob = CancelService.NewJob(cancelRows, 0)
CancelService.RecordPending(stoppedJob, 1, cancelRows[1])
CancelService.ClearPrompt(stoppedJob)
eq("cancel stop remaining count", CancelService.StopRemaining(stoppedJob), 2)
eq("cancel stopped skipped", stoppedJob.skipped, 2)
eq("cancel stopped index", stoppedJob.index, 4)
eq("cancel stopping state", stoppedJob.state, "stopping")
check(
    "cancel stopped complete",
    not ((stoppedJob.index or 1) > (stoppedJob.total or 0) and CancelService.PendingCount(stoppedJob) == 0 and not stoppedJob.awaitingConfirm)
)
CancelService.TakePending(stoppedJob, 1)
check(
    "cancel stopped complete after settle",
    (stoppedJob.index or 1) > (stoppedJob.total or 0) and CancelService.PendingCount(stoppedJob) == 0 and not stoppedJob.awaitingConfirm
)

local protected = ns.ProtectedActions
check(
    "blocked action matcher recognizes AuctionHouse and calls",
    protected:IsBlockedAuctionAction("ActionHouse", "CancelAuction")
        and protected:IsBlockedAuctionAction("Other", "PlaceBid")
        and not protected:IsBlockedAuctionAction("Other", "SomeUnrelatedCall")
)

local early = State.New()
eq("default scrolloff gives bottom lookahead", early.scrolloff, 10)
early:SetRows(fixtureRows(40), true)
early:SetCursor(12)
early:EnsureVisible(20)
eq("scroll starts around the middle", early.top, 2)
check("cursor keeps rows visible below", early.cursor - early.top == 10, early.cursor - early.top)

local sorted = State.New()
sorted.sort = { field = "name", asc = false }
sorted:SetRows(fixtureRows(3), true)
eq("sorted first", sorted.rows[1].name, "Item 003")
eq("sorted last", sorted.rows[3].name, "Item 001")

local ownedSorted = State.New()
ownedSorted.tab = "owned"
ownedSorted.sort = { field = "time", asc = true }
ownedSorted:SetRows({
    { name = "ActiveSoon", view = "owned", status = "active", timeValue = 10 },
    { name = "SoldLate", view = "owned", status = "sold", timeValue = 300 },
    { name = "Expired", view = "owned", status = "expired", timeValue = 5 },
    { name = "SoldEarly", view = "owned", status = "sold", timeValue = 100 },
}, true)
eq("owned sold sort pins sold first", ownedSorted.rows[1].name, "SoldEarly")
eq("owned sold sort orders sold group", ownedSorted.rows[2].name, "SoldLate")
eq("owned sold sort keeps non-sold order", ownedSorted.rows[3].name, "Expired")
eq("owned sold sort leaves active last", ownedSorted.rows[4].name, "ActiveSoon")
ownedSorted.sort = { field = "time", asc = false }
ownedSorted:SetRows(ownedSorted.rawRows, true)
eq("owned sold desc keeps sold first", ownedSorted.rows[1].name, "SoldLate")
eq("owned sold desc orders sold group", ownedSorted.rows[2].name, "SoldEarly")
eq("owned sold desc keeps active before expired", ownedSorted.rows[3].name, "ActiveSoon")
eq("owned sold desc leaves expired last", ownedSorted.rows[4].name, "Expired")
ownedSorted.sort = { field = "name", asc = true }
ownedSorted:SetRows(ownedSorted.rawRows, true)
eq("owned name sort pins sold first", ownedSorted.rows[1].name, "SoldEarly")
eq("owned name sort orders sold group", ownedSorted.rows[2].name, "SoldLate")
eq("owned name sort orders non-sold", ownedSorted.rows[3].name, "ActiveSoon")
eq("owned name sort leaves expired last", ownedSorted.rows[4].name, "Expired")

local buyoutSorted = State.New()
buyoutSorted.sort = { field = "buyout", asc = true }
buyoutSorted:SetRows({
    { name = "Commodity", kind = "commodity", price = 1500, buyout = 50 },
    { name = "Item", kind = "item", price = 100, buyout = 1000 },
    { name = "Browse", kind = "item", view = "browse", price = 500 },
    { name = "OwnedCommodity", kind = "commodity", price = 0, buyout = 200 },
}, true)
eq("buyout sort allows missing unit price", buyoutSorted.rows[1].name, "OwnedCommodity")
eq("buyout sort uses min price for browse rows", buyoutSorted.rows[2].name, "Browse")
eq("buyout sort keeps buyout for item rows", buyoutSorted.rows[3].name, "Item")
eq("buyout sort uses unit price for commodity rows", buyoutSorted.rows[4].name, "Commodity")

local filtered = State.New()
filtered.search = "item 02"
filtered:SetRows(fixtureRows(100), true)
eq("filtered count", filtered:GetRowCount(), 10)

local quality = State.New()
quality.filter = "quality=3"
quality:SetRows(fixtureRows(20), true)
eq("filter quality", quality:GetRowCount(), 4)

local negatedQuality = State.New()
negatedQuality.filter = "-quality=3"
negatedQuality:SetRows(fixtureRows(20), true)
eq("filter negated quality", negatedQuality:GetRowCount(), 16)

local stableSort = State.New()
stableSort.sort = { field = "price", asc = true }
stableSort:SetRows({
    { name = "First", price = 100 },
    { name = "Second", price = 100 },
    { name = "Third", price = 50 },
}, true)
eq("sort is stable and keeps insertion order", stableSort.rows[2].name, "First")
eq("sort keeps stable tie order", stableSort.rows[3].name, "Second")

for _, tab in ipairs({ "buy", "sell", "owned", "bids" }) do
    local rows = Demo.GetRows(tab)
    check("demo " .. tab .. " rows", #rows > 0, #rows)
    check("demo " .. tab .. " fields", rows[1].name and rows[1].kind and rows[1].status, "missing fields")
end

ns.db = {
    priceHistory = { version = 1, items = {} },
}
_G.GetRealmName = function()
    return "TestRealm"
end
local fakeNow = 1700000000
History.clock = function()
    return fakeNow
end

local commodityKey = {
    itemID = 2770,
    itemLevel = 0,
    itemSuffix = 0,
    battlePetSpeciesID = 0,
}
eq("history commodity key", History:KeyFor(2770, commodityKey), "TestRealm|2770")
eq(
    "history item variant key",
    History:KeyFor(2771, { itemID = 2771, itemLevel = 32, itemSuffix = 1, battlePetSpeciesID = 0 }),
    "TestRealm|2771:32:1:0"
)
eq("history rejects invalid item", History:KeyFor(0, nil), nil)

local commodityRows = {
    { price = 1200, qty = 20 },
    { price = 1000, qty = 10 },
    { price = 1100, qty = 30 },
}
History:RecordView(2770, commodityKey, commodityRows, true, "Copper Ore")
local record = History:GetRecord(2770, commodityKey)
check("history view recorded", record ~= nil and #record.samples == 1, record and #record.samples)
eq("history view min price", record.samples[1].min, 1000)
eq("history weighted market", record.samples[1].market, 1100)
eq("history view qty", record.samples[1].qty, 60)
eq("history view count", record.samples[1].count, 3)

History:Record(2770, {
    t = fakeNow + 120,
    min = 1050,
    market = 1080,
    qty = 50,
    count = 2,
    src = "view",
}, { itemKey = commodityKey })
record = History:GetRecord(2770, commodityKey)
eq("history coalesces close samples", #record.samples, 1)
eq("history coalesce updates price", record.samples[1].market, 1080)

fakeNow = fakeNow + 3600
History:Record(2770, {
    t = fakeNow,
    min = 1300,
    market = 1350,
    qty = 40,
    count = 4,
    src = "scan",
}, { itemKey = commodityKey })
record = History:GetRecord(2770, commodityKey)
eq("history adds sample after coalesce window", #record.samples, 2)

local summary = History:Summarize(2770, commodityKey)
check("history summary exists", summary ~= nil and summary.count == 2, summary and summary.count)
eq("history summary current", summary.current, 1350)
eq("history summary first", summary.first, 1080)
eq("history summary min", summary.min, 1080)
eq("history summary max", summary.max, 1350)
eq("history summary average", summary.average, 1215)
eq("history summary median", summary.median, 1215)
eq("history summary rising", summary.trend, "rising")
check("history summary positive change", summary.changePct > 20, summary.changePct)
check("history summary volatility", summary.volatility > 0 and summary.volatility < 15, summary.volatility)
check("history summary ema", summary.ema ~= nil and summary.ema > 1100 and summary.ema <= 1350, summary.ema)

local keyByID = History:FindRecord(2770, nil)
eq("history fallback finds variant by item id", keyByID, "TestRealm|2770")

local noHistory = History:Summarize(2771, nil)
eq("history empty summary", noHistory, nil)

local fallingSamples = {
    { t = 1000, min = 100, market = 500, src = "scan" },
    { t = 2000, min = 100, market = 400, src = "scan" },
    { t = 3000, min = 100, market = 300, src = "scan" },
}
local falling = History:SummarizeSamples(fallingSamples, {
    windowSeconds = 0,
    now = 4000,
})
eq("history falling trend", falling.trend, "falling")
check("history falling pct", falling.changePct < 0, falling.changePct)
eq("history falling previous pct", falling.prevPct, -25)

local flat = History:SummarizeSamples({
    { t = 1000, min = 500, market = 500 },
    { t = 2000, min = 500, market = 500 },
}, { windowSeconds = 0, now = 3000 })
eq("history flat trend", flat.trend, "stable")

local single = History:SummarizeSamples({
    { t = 1000, min = 500, market = 500 },
}, { windowSeconds = 0, now = 3000 })
eq("history single sample trend", single.trend, "stable")
eq("history single sample median", single.median, 500)

local demoRow = Demo.GetRows("buy")[1]
local demoHistory = Demo.GetHistory(demoRow)
check("demo history samples", type(demoHistory) == "table" and #demoHistory >= 5, type(demoHistory))
local demoSummary = History:SummarizeSamples(demoHistory, {
    windowSeconds = 0,
    now = History:Now(),
})
check("demo history summarizes", demoSummary ~= nil and demoSummary.count >= 5, demoSummary and demoSummary.count)

_G.Auctionator = {
    API = {
        v1 = {
            GetAuctionPriceByItemID = function(callerID, itemID)
                if callerID ~= "ActionHouse" then
                    return nil
                end
                if itemID == 2770 then
                    return 1450
                end
                return nil
            end,
        },
    },
}
if ns.Market then
    ns.Market:Invalidate()
end
fakeNow = fakeNow + 3600
local scanCount = History:RecordScan()
eq("history scan records tracked item", scanCount, 1)
record = History:GetRecord(2770, commodityKey)
eq("history scan adds sample", #record.samples, 3)
eq("history scan latest price", record.samples[3].market, 1450)
eq("history scan source", record.samples[3].src, "scan")
_G.Auctionator = nil
if ns.Market then
    ns.Market:Invalidate()
end

eq("history clear removes item", History:Clear(2770, commodityKey), true)
eq("history count after clear", History:Count(), 0)
History:Record(2770, { min = 1000, market = 1000, src = "view", name = "Copper Ore" }, { itemKey = commodityKey })
History:Record(2771, { min = 2000, market = 2000, src = "view", name = "Test Item" })
eq("history find by name", History:FindByName("Copper") ~= nil, true)
eq("history clear all", History:ClearAll(), 2)
eq("history count after clear all", History:Count(), 0)
do
    for index = 1, 501 do
        History:Record(10000 + index, {
            t = index,
            min = 100,
            market = 100,
            src = "view",
        }, { deferLimit = true })
    end
    local revisionBeforeLimit = History:Revision()
    History:EnforceItemLimit(nil)
    check("history limit removal bumps revision", History:Revision() > revisionBeforeLimit)
    check("history limit removes oldest record", History:FindRecord(10001) == nil and History:Count() == 500)
    History:ClearAll()
    History:Record(10001, { t = 1, min = 100, market = 100, src = "view" })
    local indexedKey = History:FindRecord(10001)
    check("history item id index finds record", indexedKey ~= nil)
    History:ClearKey(indexedKey)
    check("history item id index invalidates on clear", History:FindRecord(10001) == nil)
    History:Record(10001, { t = 2, min = 100, market = 100, src = "view" })
    check("history item id index updates after write", History:FindRecord(10001) ~= nil)
    History:ClearAll()
    History:Record(20001, { t = fakeNow, min = 100, market = 100, src = "view" })
    local stored = ns.db.priceHistory.items[History:KeyFor(20001)]
    check("history stores packed samples without legacy samples", stored and type(stored.packed) == "table" and stored.samples == nil)
    for index = 1, 35 do
        History:Record(20001, { t = fakeNow + index * 1000, min = 100, market = 100, src = "view" }, { coalesce = 0 })
    end
    check("history sample cap enforced", History:SampleCount(stored) <= 30 and History:SampleCount(stored) > 0)
    local hydrated = History:GetRecord(20001)
    check("history hydration returns samples copy", hydrated and type(hydrated.samples) == "table" and hydrated.packed == nil and stored.samples == nil)
    ns.db.priceHistory.items["TestRealm|20002"] = {
        itemID = 20002,
        samples = { { t = 1000, min = 50, market = 60, src = "view" } },
    }
    History:Init()
    local migrated = ns.db.priceHistory.items["TestRealm|20002"]
    check("history migrates legacy samples", migrated and type(migrated.packed) == "table" and migrated.samples == nil)
    History:ClearAll()
    History:Record(30001, { t = 100, min = 1, market = 1, src = "view", name = "Copper Ore" }, { coalesce = 0 })
    History:Record(30002, { t = 200, min = 1, market = 1, src = "view", name = "Copper Ore" }, { coalesce = 0 })
    History:Record(30003, { t = 300, min = 1, market = 1, src = "view", name = "Copper Ore Extra" }, { coalesce = 0 })
    local exactTrack = History:FindByName("Copper Ore")
    check("history find by name prefers newest exact match", exactTrack and exactTrack.itemID == 30002, exactTrack and exactTrack.itemID)
    History:ClearAll()
end
History.clock = nil

-- Auctionator bridge, history import, and fallback pricing -------------------
do
    local A = ns.Market
    local P = ns._testAuctionatorProvider.Auctionator
    local oldDB = ns.db
    local oldClock = History.clock
    local dayZero = fakeNow - 6 * 86400
    local mock = {
        calls = {},
        priceID = 1200,
        priceLink = 1100,
        ageID = 2,
        ageLink = 3,
        days = {
            { rawDay = 2, minSeen = 1000, maxSeen = 1200, available = 5 },
            { rawDay = 3, minSeen = 1000, maxSeen = 1150, available = 6 },
            { rawDay = 4, minSeen = 1000, maxSeen = 1100, available = 7 },
            { rawDay = 5, minSeen = 1000, maxSeen = 1050, available = 8 },
        },
    }
    local v1 = {}
    v1.GetAuctionPriceByItemID = function(callerID, itemID)
        mock.priceCalls = (mock.priceCalls or 0) + 1
        mock.calls.priceID = { callerID, itemID }
        if callerID ~= "ActionHouse" then
            return nil
        end
        if itemID == 2770 then
            return mock.priceID
        elseif itemID == 2771 then
            return 700
        end
        return nil
    end
    v1.GetAuctionPriceByItemLink = function(callerID, link)
        mock.calls.priceLink = { callerID, link }
        if callerID == "ActionHouse" and link then
            return mock.priceLink
        end
        return nil
    end
    v1.GetAuctionAgeByItemID = function(callerID, itemID)
        if callerID == "ActionHouse" and itemID == 2770 then
            return mock.ageID
        end
        return nil
    end
    v1.GetAuctionAgeByItemLink = function(callerID, link)
        if callerID == "ActionHouse" and link then
            return mock.ageLink
        end
        return nil
    end
    v1.IsAuctionDataExactByItemID = function(callerID, itemID)
        return callerID == "ActionHouse" and itemID == 2770
    end
    v1.ConvertFromSearchString = function(callerID, text)
        mock.calls.parse = { callerID, text }
        return { searchString = '"Copper Ore"', quantity = 5, maxPrice = 1500 }
    end
    v1.ConvertToSearchString = function(callerID, term)
        mock.calls.format = { callerID, term }
        return string.format(
            '"%s"|q=%d|max=%s',
            tostring(term.searchString),
            tonumber(term.quantity) or 1,
            tostring(term.maxPrice or 0)
        )
    end
    v1.GetShoppingListItems = function(callerID, name)
        if callerID == "ActionHouse" and name == "Ore" then
            return { '"Copper Ore";;;;;;;;;;;2;;5' }
        end
        return nil
    end
    v1.CreateShoppingList = function(callerID, name, items)
        mock.calls.created = { callerID = callerID, name = name, items = items }
    end
    v1.MultiSearchExact = function(callerID, terms)
        mock.calls.search = { callerID = callerID, exact = true, terms = terms }
    end
    v1.RegisterForDBUpdate = function(callerID, callback)
        mock.calls.listenerCaller = callerID
        mock.listener = callback
    end
    local manager = {}
    function manager:GetCount()
        return 1
    end
    function manager:GetByIndex(index)
        if index ~= 1 then
            return nil
        end
        local list = { name = "Ore", isTemporary = false }
        list.GetName = function()
            return list.name
        end
        list.IsTemporary = function()
            return list.isTemporary
        end
        return list
    end
    local database = {
        db = {
            ["2771"] = { l = { ["3"] = 700 }, h = { ["3"] = 800 }, a = { ["3"] = 2 }, m = 700 },
        },
    }
    function database:GetPriceHistory(historyKey)
        if historyKey == "2770" then
            return mock.days
        elseif historyKey == "2771" then
            return { { rawDay = 3, minSeen = 700, maxSeen = 800, available = 2 } }
        end
        return {}
    end
    _G.Auctionator = {
        API = { v1 = v1 },
        Shopping = { ListManager = manager },
        Database = database,
        Constants = { SCAN_DAY_0 = dayZero },
    }
    A:Invalidate()
    A:Init()
    eq("auctionator bridge registers listener with caller id", mock.calls.listenerCaller, "ActionHouse")

    local link = "|cffffffff|Hitem:2770::::::::1:::::|h[Copper Ore]|h|r"
    local info = A:Price(2770, { itemLink = link })
    check("auctionator price by link", info ~= nil and info.price == 1100, info and info.price)
    eq("auctionator link age", info and info.age, 3)
    eq("auctionator link caller id", mock.calls.priceLink and mock.calls.priceLink[1], "ActionHouse")
    info = A:Price(2770)
    check("auctionator price by id", info ~= nil and info.price == 1200, info and info.price)
    eq("auctionator id age", info and info.age, 2)
    local priceCallsBeforeHit = mock.priceCalls
    local cacheCountBeforeHit = P.cacheCount
    local cachedInfo = A:Price(2770)
    check(
        "auctionator price cache hit avoids lookup and count bump",
        cachedInfo == info and mock.priceCalls == priceCallsBeforeHit and P.cacheCount == cacheCountBeforeHit,
        tostring(mock.priceCalls) .. "/" .. tostring(P.cacheCount)
    )
    local mutableKey = { itemID = 2770, itemLevel = 1, itemSuffix = 0, battlePetSpeciesID = 0 }
    local suffixBefore = A:PriceKey(2770, nil, mutableKey)
    mutableKey.itemLevel = 2
    local suffixAfter = A:PriceKey(2770, nil, mutableKey)
    check(
        "auctionator price key tracks mutable item key fields",
        suffixBefore ~= suffixAfter and suffixAfter:find(":2:0:0", 1, true) ~= nil,
        suffixBefore .. "/" .. suffixAfter
    )
    check("auctionator label", A:Label(info):find("Auctionator low", 1, true) ~= nil and A:Label(info):find("2d ago", 1, true) ~= nil)
    check("auctionator format age", A:FormatAge(0) == "today" and A:FormatAge(2) == "2d ago")


    P.priceCache = { stale = true }
    P.cacheCount = 4000
    info = A:Price(999999)
    check(
        "auctionator negative cache respects limit",
        info == nil and P.cacheCount == 1 and P.priceCache.stale == nil,
        tostring(info) .. "/" .. tostring(P.cacheCount)
    )
    A:Invalidate()

    mock.priceID = 1300
    mock.listener()
    info = A:Price(2770)
    check("auctionator database update invalidates price cache", info ~= nil and info.price == 1300, info and info.price)

    local historyEntries = A:History(2770)
    check("auctionator history entries", type(historyEntries) == "table" and #historyEntries == 4, historyEntries and #historyEntries)
    eq("auctionator history low", historyEntries and historyEntries[1].min, 1000)
    check("auctionator history timestamps", historyEntries and historyEntries[1].dayStart == dayZero + 2 * 86400)

    local names = A:ListNames()
    eq("auctionator list names", names[1], "Ore")
    local items = A:GetListItems("Ore")
    eq("auctionator list items", items and items[1], '"Copper Ore";;;;;;;;;;;2;;5')
    local parsed = A:ParseListEntry(items[1])
    check("auctionator parse list entry", parsed ~= nil and parsed.name == "Copper Ore", parsed and parsed.name)
    eq("auctionator parse list quantity", parsed and parsed.quantity, 5)
    eq("auctionator parse list ceiling", parsed and parsed.maxPrice, 1500)
    eq("auctionator parse caller id", mock.calls.parse and mock.calls.parse[1], "ActionHouse")
    local formatted = A:FormatListEntry("Copper Ore", 5, 1500)
    check("auctionator format list entry", formatted == '"Copper Ore"|q=5|max=1500', formatted)
    check("auctionator create list", A:CreateList("ActionHouse - Kit", { formatted }) == true)
    eq("auctionator create list caller id", mock.calls.created and mock.calls.created.callerID, "ActionHouse")
    eq("auctionator create list name", mock.calls.created and mock.calls.created.name, "ActionHouse - Kit")
    check("auctionator multi search", A:MultiSearch({ "Copper Ore" }, true) == true)
    check(
        "auctionator multi search caller id",
        mock.calls.search and mock.calls.search.callerID == "ActionHouse" and mock.calls.search.exact == true,
        mock.calls.search and mock.calls.search.callerID
    )
    local statusLines = A:StatusLines()
    check("auctionator status lines", type(statusLines) == "table" and #statusLines > 0 and statusLines[1]:find("Auctionator", 1, true) ~= nil)

    ns.db = {
        priceHistory = { version = 1, items = {} },
        targets = { version = 1, byRealm = {} },
        kits = { version = 1, list = {} },
        postRules = { version = 1, items = {} },
        postRulesEnabled = true,
        valueLens = true,
        auctionatorPrices = true,
    }
    History.clock = function()
        return fakeNow
    end
    A:Invalidate()

    local added, considered = History:ImportAuctionatorHistory(2770, commodityKey, "Copper Ore")
    eq("auctionator history import added", added, 4)
    eq("auctionator history import considered", considered, 4)
    local importedRecord = History:GetRecord(2770, commodityKey)
    check("auctionator history import record", importedRecord ~= nil and #importedRecord.samples == 4, importedRecord and #importedRecord.samples)
    eq("auctionator history import source", importedRecord and importedRecord.samples[1].src, "auctionator")
    eq("auctionator history import low", importedRecord and importedRecord.samples[1].min, 1000)
    eq("auctionator history import qty", importedRecord and importedRecord.samples[1].qty, 5)
    added, considered = History:ImportAuctionatorHistory(2770, commodityKey, "Copper Ore")
    eq("auctionator history import deduplicates", added, 0)
    eq("auctionator history import dedupe considered", considered, 4)

    mock.days = {
        { rawDay = 2, minSeen = 1000, maxSeen = 1200, available = 5 },
        { rawDay = 3, minSeen = 1000, maxSeen = 1150, available = 6 },
        { rawDay = 4, minSeen = 1000, maxSeen = 1100, available = 7 },
        { rawDay = 5, minSeen = 1000, maxSeen = 1050, available = 8 },
        { rawDay = 6, minSeen = 850, maxSeen = 900, available = 9 },
    }
    local sync = History:SyncAuctionator("tracked")
    check("auctionator sync tracked checked", sync.checked >= 1, sync.checked)
    eq("auctionator sync tracked updated", sync.updated, 1)
    eq("auctionator sync tracked samples", sync.samples, 1)
    sync = History:SyncAuctionator("all")
    check("auctionator sync all checks database keys", sync.checked >= 2, sync.checked)
    local otherRecord = History:GetRecord(2771, nil)
    check("auctionator sync all imports db item", otherRecord ~= nil and otherRecord.samples[1].src == "auctionator")

    History:ClearAll()
    History:Record(2770, { t = fakeNow, min = 500, market = 500, src = "view" }, { itemKey = commodityKey })
    local backfilled = History:ImportAuctionatorHistory(2770, commodityKey, "Copper Ore")
    eq("auctionator history import backfills out of order", backfilled, 4)
    local ordered = History:GetRecord(2770, commodityKey)
    check(
        "auctionator history import keeps chronological order",
        ordered
            and #ordered.samples == 5
            and ordered.samples[1].src == "auctionator"
            and ordered.samples[5].src == "view"
            and ordered.samples[5].t == fakeNow,
        ordered and #ordered.samples
    )

    History:ClearAll()
    mock.days = {
        { rawDay = 2, minSeen = 1000, maxSeen = 1200, available = 5 },
        { rawDay = 3, minSeen = 1000, maxSeen = 1150, available = 6 },
        { rawDay = 4, minSeen = 1000, maxSeen = 1100, available = 7 },
        { rawDay = 5, minSeen = 1000, maxSeen = 1050, available = 8 },
    }
    mock.priceID = 1200
    A:Invalidate()
    local row = { view = "commodity", itemID = 2770, price = 500, qty = 10, name = "Copper Ore" }
    local compare = ns.Value:Compare(row)
    check("value lens does not auto-import auctionator history", compare == nil and History:GetRecord(2770, commodityKey) == nil)
    History:ImportAuctionatorHistory(2770, commodityKey, "Copper Ore")
    compare = ns.Value:Compare(row)
    check("value lens uses explicitly imported auctionator history", compare ~= nil and compare.rounded == -50, compare and compare.rounded)
    check("value lens marks auctionator source", (compare and compare.auctionatorCount or 0) >= 3, compare and compare.auctionatorCount)
    ns.Value:Annotate(row)
    check("value detail labels auctionator", tostring(row.valueDetail):find("Auctionator", 1, true) ~= nil, row.valueDetail)

    ns.Targets:ClearAll()
    local target = ns.Targets:Add(2770, "Copper Ore", 1300)
    local status, label = ns.Targets:Status(target)
    eq("target auctionator cached ready", status, "cached-ready")
    eq("target auctionator cached label", label, "cached at target")
    ns.Targets:Add(2770, "Copper Ore", 1000)
    status, label = ns.Targets:Status(ns.Targets:Get(target.key))
    eq("target auctionator cached above", status, "cached-above")
    check("target auctionator cached gap", tostring(label):find("cached +", 1, true) == 1, label)
    ns.Targets:Observe(target.key, {
        best = 900,
        available = 5,
        totalQty = 5,
        observedAt = fakeNow,
        source = "check",
    })
    status = ns.Targets:Status(ns.Targets:Get(target.key))
    eq("target live check overrides auctionator cache", status, "ready")

    ns.Kits:Delete("AuctionatorKit")
    ns.Kits:AddComponent("AuctionatorKit", 2771, "Test Item", 2, 1500)
    local kit = ns.Kits:Get("AuctionatorKit")
    local plan = ns.Kits:Plan(kit, {
        bagCount = function()
            return 0
        end,
    })
    eq("kit plan auctionator estimate", plan.rows[1].estimate, 1400)
    eq("kit plan auctionator source", plan.rows[1].estimateSource, "Auctionator")
    eq("kit plan auctionator status", plan.rows[1].status, "cached-ready")
    eq("kit plan auctionator label", plan.rows[1].label, "within cap (cached)")

    _G.Auctionator = nil
    A:Invalidate()
    History:ClearAll()
    ns.Targets:ClearAll()
    ns.Kits:Delete("AuctionatorKit")
    History.clock = oldClock
    ns.db = oldDB
end

local liveState = State.New()
liveState.live = true
liveState.search = "zzz"
liveState:SetRows(fixtureRows(5), true)
eq("live rows bypass filter", liveState:GetRowCount(), 5)
eq("live cursor", liveState.cursor, 1)

local counted = State.New()
counted:PushCount("1")
counted:PushCount("2")
eq("count take", counted:TakeCount(), 12)
eq("count reset", counted:TakeCount(), 1)

local notifications = {}
ns.Notify = function(_, text, isError)
    notifications[#notifications + 1] = { text = text, isError = isError and true or false }
end

local ahOpen = true
ns.Compat.IsAuctionHouseOpen = function()
    return ahOpen
end

_G.Auctionator = nil
_G.AuctionatorIncrementalScanFrame = nil
_G.AuctionatorFullScanFrame = nil
eq("scan unavailable without auctionator", Scan:Available(), false)
local scanOk, scanMessage = Scan:Start("auto")
eq("scan refuses missing auctionator", scanOk, false)
check("scan missing message", tostring(scanMessage):find("Auctionator", 1, true) ~= nil, scanMessage)

local incrementalCalls = 0
local incrementalFrame = {
    doingFullScan = false,
    InitiateScan = function(self)
        incrementalCalls = incrementalCalls + 1
        self.doingFullScan = true
    end,
}
local replicateCalls = 0
local replicateAllowed = true
local replicateFrame = {
    inProgress = false,
    CanInitiate = function()
        return replicateAllowed
    end,
    NextScanMessage = function()
        return "Next replicate scan in 5 minutes."
    end,
    InitiateScan = function(self)
        replicateCalls = replicateCalls + 1
        self.inProgress = true
    end,
}
local replicateSetting = false
local registeredListener
local registeredEvents
local bus = {
    Register = function(_, busListener, events)
        registeredListener = busListener
        registeredEvents = events
    end,
}
_G.Auctionator = {
    State = {
        IncrementalScanFrameRef = incrementalFrame,
        FullScanFrameRef = replicateFrame,
    },
    Config = {
        Options = { REPLICATE_SCAN = "replicate" },
        Get = function(option)
            if option == "replicate" then
                return replicateSetting
            end
            return false
        end,
    },
    EventBus = bus,
}

eq("scan available with auctionator", Scan:Available(), true)
ahOpen = false
scanOk, scanMessage = Scan:Start("auto")
eq("scan requires open AH", scanOk, false)
check("scan AH message", tostring(scanMessage):find("auction house", 1, true) ~= nil, scanMessage)

ahOpen = true
scanOk, scanMessage = Scan:Start("auto")
eq("scan starts incremental", scanOk, true)
eq("scan incremental calls", incrementalCalls, 1)
check("scan registered listener", registeredListener ~= nil and #registeredEvents >= 4, "listener missing")
check("scan started message", tostring(scanMessage):find("started", 1, true) ~= nil, scanMessage)
local isScanning, scanKind = Scan:IsScanning()
eq("scan reports scanning", isScanning, true)
eq("scan reports incremental", scanKind, "incremental")
scanOk, scanMessage = Scan:Start("incremental")
eq("scan refuses while running", scanOk, false)
eq("scan no duplicate incremental", incrementalCalls, 1)
check("scan busy message", tostring(scanMessage):find("already running", 1, true) ~= nil, scanMessage)

registeredListener:ReceiveEvent("full_incremental_scan_progress", 0.5)
check("scan status progress", Scan:Status():find("50%", 1, true) ~= nil, Scan:Status())
incrementalFrame.doingFullScan = false
registeredListener:ReceiveEvent("full_incremental_scan_complete")
eq("scan clears running", (Scan:IsScanning()), false)
check(
    "scan complete notified",
    #notifications > 0 and notifications[#notifications].text:find("complete", 1, true) ~= nil,
    notifications[#notifications] and notifications[#notifications].text
)

replicateSetting = true
scanOk, scanMessage = Scan:Start("auto")
eq("scan auto replicate", scanOk, true)
eq("scan replicate calls", replicateCalls, 1)
check("scan replicate message", tostring(scanMessage):find("replicate scan started", 1, true) ~= nil, scanMessage)
replicateFrame.inProgress = false
registeredListener:ReceiveEvent("replicate_scan_complete")

replicateAllowed = false
scanOk, scanMessage = Scan:Start("replicate")
eq("scan replicate cooldown refused", scanOk, false)
eq("scan cooldown no call", replicateCalls, 1)
eq("scan cooldown uses next message", scanMessage, "Next replicate scan in 5 minutes.")
check("scan status ready", Scan:Status():find("Auctionator ready", 1, true) ~= nil, Scan:Status())

local sessionsBeforeExternal = Scan:GetSnapshot().session
incrementalFrame.doingFullScan = true
local externalRunning, externalKind = Scan:IsScanning()
eq("scan detects external frame scan", externalRunning, true)
eq("scan external kind", externalKind, "incremental")
local externalSnapshot = Scan:GetSnapshot()
check("scan external opens a new session", externalSnapshot.session > sessionsBeforeExternal)
eq("scan external starts indeterminate", externalSnapshot.hasProgress, false)
Scan:Poll()
eq("scan poll keeps same session", Scan:GetSnapshot().session, externalSnapshot.session)
registeredListener:ReceiveEvent("full_incremental_scan_progress", 0.35)
check("scan external receives progress", Scan:GetSnapshot().hasProgress == true)
eq("scan external progress value", Scan:GetSnapshot().progress, 0.35)
Scan:OnAuctionHouseClosed()
eq("scan AH close ends session", Scan:GetSnapshot().running, false)
incrementalFrame.doingFullScan = false
registeredListener:ReceiveEvent("full_incremental_scan_complete")
eq("scan late complete does not reopen session", Scan:GetSnapshot().running, false)
eq("scan late complete keeps session id", Scan:GetSnapshot().session, externalSnapshot.session)

do
    local Tutorial = ns.Tutorial
    local oldTutorialDB = ns.db.tutorial
    local oldTheme = ns.Theme
    local oldCharDB = ns.charDB
    local fake = {
        shown = true,
        logs = {},
        themeNames = {},
        restoredOrigins = {},
    }
    function fake:CaptureTutorialOrigin()
        return {
            shown = self.shown,
            live = false,
            demo = true,
            ahOpen = false,
            tab = "buy",
            search = "origin",
            cursor = 2,
        }
    end
    function fake:IsShown()
        return self.shown == true
    end
    function fake:CanUse()
        return true
    end
    function fake:EnterTutorialDemo(tab)
        self.shown = true
        self.enteredTab = tab
        self.enteredCount = (self.enteredCount or 0) + 1
        return true
    end
    function fake:ShowDemo(tab)
        self.shown = true
        self.demoTab = tab
        self.enteredCount = (self.enteredCount or 0) + 1
    end
    function fake:Hide()
        self.shown = false
    end
    function fake:RestoreTutorialOrigin(origin)
        self.restoredOrigins[#self.restoredOrigins + 1] = origin
        self.shown = origin.shown
    end
    function fake:ShowTutorialCoach(view)
        self.coach = view
    end
    function fake:HideTutorialCoach()
        self.coachHidden = true
        self.coach = nil
    end
    function fake:ShowTutorialHub(view)
        self.hub = view
        self.hubHidden = false
    end
    function fake:HideTutorialHub()
        self.hub = nil
        self.hubHidden = true
    end
    function fake:HideTutorialAll()
        self.coach = nil
        self.hub = nil
        self.hubHidden = true
    end
    function fake:SetTutorialInset() end
    function fake:SetMessage(text)
        self.message = text
    end
    function fake:FocusKeys() end

    local themeCalls = {}
    ns.Theme = {
        Name = function()
            return "origin-theme"
        end,
        Set = function(_, name, persist, preview)
            themeCalls[#themeCalls + 1] = { name = name, persist = persist, preview = preview }
            return true
        end,
    }
    ns.charDB = { version = 1 }
    ns.db.tutorial = nil
    Tutorial.ui = fake
    Tutorial.active = false
    Tutorial.session = false
    Tutorial.origin = nil
    Tutorial.pendingOrigin = nil

    local db = Tutorial:GetDB()
    eq("tutorial defaults prompt unseen", db.promptSeen, false)
    eq("tutorial defaults no completions", next(db.completed), nil)
    check("tutorial fresh account has no update notice", Tutorial:ShowUpdateNotice() == false)
    eq("tutorial fresh account revision not stamped by notice", db.revision, nil)
    check("tutorial prompt eligible", Tutorial:ShouldPrompt() == true)
    check("tutorial first run auto-starts", Tutorial:PresentWelcome() == true)
    eq("tutorial prompt marked seen when started", db.promptSeen, true)
    eq("tutorial first run marks current revision", db.revision, 2)
    eq("tutorial first run starts first lesson", fake.coach.lessonId, "core")
    eq("tutorial first run starts at first step", fake.coach.stepId, "move")
    check("tutorial first run has no hub gate", fake.hub == nil)
    check("tutorial first run is active", Tutorial:IsActive() == true)
    check("tutorial first run not prompted twice", Tutorial:ShouldPrompt() == false)
    check("tutorial first run does not duplicate", Tutorial:PresentWelcome() == false)
    eq("tutorial account data only", ns.charDB.tutorial, nil)
    Tutorial:Exit()
    eq("tutorial first run exit restores normal state", fake.shown, true)
    eq("tutorial first run exit ends session", Tutorial:IsSessionOpen(), false)

    -- A character change must not reset or duplicate progress. Returning accounts
    -- with an older tutorial receive one update notice, independent of character.
    ns.charDB = { version = 1 }
    ns.db.tutorial = { version = 1, promptSeen = true, completed = { core = true } }
    local tutorialMessages = {}
    local oldPrint = ns.Print
    ns.Print = function(_, text)
        tutorialMessages[#tutorialMessages + 1] = text
    end
    check("tutorial returning account gets update notice", Tutorial:ShowUpdateNotice() == true)
    eq("tutorial update notice printed once", #tutorialMessages, 1)
    check(
        "tutorial update notice points to tutorial",
        tutorialMessages[1] and tutorialMessages[1]:find(":tutorial", 1, true) ~= nil,
        tutorialMessages[1]
    )
    eq("tutorial update notice stamps current revision", ns.db.tutorial.revision, 2)
    check("tutorial update notice does not repeat", Tutorial:ShowUpdateNotice() == false)
    ns.charDB = { version = 1 }
    check("tutorial update notice stays account-wide", Tutorial:ShowUpdateNotice() == false)
    eq("tutorial update notice stays printed once", #tutorialMessages, 1)
    ns.Print = oldPrint
    fake.shown = true
    local started, startErr = Tutorial:Start("core", { resume = false })
    eq("tutorial core starts", started, true)
    eq("tutorial start no error", startErr, nil)
    eq("tutorial core enters demo buy", fake.enteredTab, "buy")
    eq("tutorial core first step", fake.coach.stepId, "move")
    eq("tutorial position saved on start", ns.db.tutorial.position.step, "move")
    Tutorial:Notify("cursor_moved", { delta = -1 })
    eq("tutorial wrong direction does not advance", fake.coach.stepId, "move")
    Tutorial:Notify("cursor_moved", { delta = -1 })
    check("tutorial hint after repeated misses", type(fake.coach.feedback) == "string" and fake.coach.feedback ~= "")
    Tutorial:Notify("cursor_moved", { delta = 1 })
    eq("tutorial movement advances to mouse info", fake.coach.stepId, "mouse")
    eq("tutorial mouse step is informational", fake.coach.info, true)
    eq("tutorial mouse info continues to search", Tutorial:Continue(), true)
    eq("tutorial mouse step reaches search", fake.coach.stepId, "search")
    Tutorial:Notify("search_submitted", { text = "   ", tab = "buy" })
    eq("tutorial empty search ignored", fake.coach.stepId, "search")
    Tutorial:Notify("search_submitted", { text = "copper", tab = "buy" })
    eq("tutorial search advances to filter info", fake.coach.stepId, "filters")
    eq("tutorial filter step is informational", fake.coach.info, true)
    eq("tutorial filter info continues to buy", Tutorial:Continue(), true)
    eq("tutorial filter step reaches buy", fake.coach.stepId, "buy")
    Tutorial:Notify("confirm_resolved", { accepted = false, action = "buy", source = "demo" })
    eq("tutorial declined buy does not advance", fake.coach.stepId, "buy")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "bid", source = "demo" })
    eq("tutorial bid does not satisfy buy", fake.coach.stepId, "buy")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "buy", source = "demo" })
    eq("tutorial buy advances to visual mode in core", fake.coach.stepId, "visual_start")
    Tutorial:Notify("visual_started")
    eq("tutorial core visual starts", fake.coach.stepId, "visual_buy")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "buy", visual = true, lots = 1, source = "demo" })
    eq("tutorial core visual requires two lots", fake.coach.stepId, "visual_buy")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "buy", visual = true, lots = 2, source = "demo" })
    eq("tutorial core visual advances to inspection info", fake.coach.stepId, "inspect")
    eq("tutorial inspection step is informational", fake.coach.info, true)
    eq("tutorial inspection info continues to sell", Tutorial:Continue(), true)
    eq("tutorial inspection step reaches sell", fake.coach.stepId, "sell")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "post", source = "demo" })
    eq("tutorial sell advances", fake.coach.stepId, "owned")
    Tutorial:Notify("confirm_resolved", { accepted = true, action = "cancel", source = "demo" })
    eq("tutorial accepted cancel does not satisfy decline", fake.coach.stepId, "owned")
    Tutorial:Notify("confirm_resolved", { accepted = false, action = "cancel", source = "demo" })
    eq("tutorial decline cancel advances", fake.coach.stepId, "bids")
    Tutorial:Notify("tab_changed", { tab = "sell" })
    eq("tutorial wrong tab ignored", fake.coach.stepId, "bids")
    Tutorial:Notify("tab_changed", { tab = "bids" })
    eq("tutorial bids tab advances", fake.coach.stepId, "help")
    Tutorial:Notify("help_shown")
    eq("tutorial opening help does not complete step", fake.coach.stepId, "help")
    Tutorial:Notify("help_closed")
    eq("tutorial closing help advances", fake.coach.stepId, "command")
    Tutorial:Notify("command_ran", { command = "version", rest = "", ok = false })
    eq("tutorial failed command ignored", fake.coach.stepId, "command")
    Tutorial:Notify("command_ran", { command = "version", rest = "", ok = true })
    check("tutorial first lesson complete", ns.db.tutorial.completed.core == true)
    eq("tutorial next lesson starts automatically", fake.coach.lessonId, "themes")
    eq("tutorial next lesson starts at its first step", fake.coach.stepId, "preview")
    eq("tutorial autoplay saves next position", ns.db.tutorial.position.lesson, "themes")
    eq("tutorial autoplay saved next step", ns.db.tutorial.position.step, "preview")
    check("tutorial autoplay stays active", Tutorial:IsActive() == true)
    check("tutorial no hub between lessons", fake.hub == nil)

    local seenLessons = {}
    local guard = 0
    while Tutorial:IsActive() and guard < 50 do
        local lessonId = Tutorial:CurrentLesson().id
        seenLessons[lessonId] = true
        Tutorial:Skip()
        guard = guard + 1
    end
    check(
        "tutorial skip reaches all remaining lessons",
        seenLessons.themes and seenLessons.history and seenLessons.power
    )
    check("tutorial all lessons complete", Tutorial:AllCompleted() == true)
    eq("tutorial final completion clears position", ns.db.tutorial.position, nil)
    eq("tutorial final completion hub mode", fake.hub.mode, "complete")
    eq("tutorial final completion title", fake.hub.title, "Tutorial complete")
    eq("tutorial final primary replays tutorial", fake.hub.primaryLabel, "Replay tutorial")
    eq("tutorial active false after full completion", Tutorial:IsActive(), false)
    check("tutorial completion still has session for return", Tutorial:IsSessionOpen() == true)
    local restoredBefore = #fake.restoredOrigins
    Tutorial:CloseHub()
    eq("tutorial completion close restores origin", #fake.restoredOrigins, restoredBefore + 1)
    eq("tutorial completion close ends session", Tutorial:IsSessionOpen(), false)

    -- Resume uses the saved step on another character and setup starts at that step.
    local resumeOK = Tutorial:Start("core", { resume = false })
    eq("tutorial replay starts", resumeOK, true)
    Tutorial:Notify("cursor_moved", { delta = 1 })
    Tutorial:Continue()
    Tutorial:Notify("search_submitted", { text = "copper", tab = "buy" })
    eq("tutorial replay position", ns.db.tutorial.position.step, "filters")
    Tutorial:Stop("test")
    eq("tutorial stop preserves active false", Tutorial:IsActive(), false)
    eq("tutorial stop preserves position", ns.db.tutorial.position.step, "filters")
    eq("tutorial stop hides coach", fake.coach, nil)
    ns.charDB = { version = 1 }
    Tutorial:Start("core", { resume = true })
    eq("tutorial resume lands on saved step", fake.coach.stepId, "filters")
    Tutorial:Continue()
    eq("tutorial resume continues forward", fake.coach.stepId, "buy")
    Tutorial:Back()
    eq("tutorial back goes to previous info step", fake.coach.stepId, "filters")
    Tutorial:Back()
    eq("tutorial back goes to search", fake.coach.stepId, "search")
    Tutorial:Back()
    eq("tutorial back goes to mouse info", fake.coach.stepId, "mouse")
    Tutorial:Back()
    eq("tutorial back reaches move", fake.coach.stepId, "move")
    eq("tutorial back clamps at first step", Tutorial:Back(), false)
    Tutorial:Skip()
    eq("tutorial skip advances", fake.coach.stepId, "mouse")
    Tutorial:Continue()
    eq("tutorial skip reaches search", fake.coach.stepId, "search")
    Tutorial:Exit()
    eq("tutorial exit restores session false", Tutorial:IsSessionOpen(), false)
    eq("tutorial replay keeps completed mark", ns.db.tutorial.completed.core, true)

    -- Table of contents lists every lesson and returns to the current step when closed.
    Tutorial:Start("core", { resume = false })
    Tutorial:Notify("cursor_moved", { delta = 1 })
    Tutorial:Continue()
    Tutorial:Notify("search_submitted", { text = "copper", tab = "buy" })
    Tutorial:Continue()
    Tutorial:OpenContents()
    eq("tutorial contents mode", fake.hub.mode, "toc")
    eq("tutorial contents lists every lesson", #fake.hub.lessons, #Tutorial:Lessons())
    check("tutorial contents includes every page", fake.hub.lessons[2].id == "themes")
    check("tutorial contents marks current lesson", fake.hub.lessons[1].current == true)
    check("tutorial contents keeps lesson active", Tutorial:IsActive() == true)
    Tutorial:CloseHub()
    eq("tutorial contents close hides hub", fake.hub, nil)
    eq("tutorial contents close returns to current step", fake.coach.stepId, "buy")
    check("tutorial contents close keeps active", Tutorial:IsActive() == true)
    Tutorial:OpenContents()
    local restoredBeforeContentsJump = #fake.restoredOrigins
    Tutorial:Start("themes", { resume = false })
    eq("tutorial contents jump starts chosen lesson", fake.coach.lessonId, "themes")
    eq("tutorial contents jump keeps session", #fake.restoredOrigins, restoredBeforeContentsJump)
    Tutorial:Exit()

    ns.db.tutorial.position = { lesson = "core", step = "removed-step" }
    eq("tutorial stale position ignored", Tutorial:Position(), nil)
    Tutorial:Start("core", { resume = true })
    eq("tutorial stale position falls back to first step", fake.coach.stepId, "move")
    Tutorial:Stop("test")

    Tutorial:Start("core", { resume = false })
    Tutorial:SetPaused(true)
    Tutorial:Notify("cursor_moved", { delta = 1 })
    eq("tutorial paused combat blocks progress", fake.coach.stepId, "move")
    Tutorial:SetPaused(false)
    Tutorial:Notify("cursor_moved", { delta = 1 })
    eq("tutorial resumes after combat", fake.coach.stepId, "mouse")
    Tutorial:Continue()
    eq("tutorial combat resume continues to search", fake.coach.stepId, "search")
    Tutorial:Exit()

    Tutorial:Start("themes", { resume = false })
    eq("tutorial theme does not snapshot for restore", Tutorial.themeBefore, nil)
    Tutorial:Notify("command_ran", { command = "theme", rest = "", ok = true })
    eq("tutorial opening theme menu does not complete", fake.coach.stepId, "preview")
    Tutorial:Notify("theme_applied", { theme = "" })
    eq("tutorial empty theme application ignored", fake.coach.stepId, "preview")
    local themeCallsBefore = #themeCalls
    Tutorial:Notify("theme_applied", { theme = "espresso" })
    check("tutorial theme completes", ns.db.tutorial.completed.themes == true)
    eq("tutorial theme stays applied", #themeCalls, themeCallsBefore)
    eq("tutorial theme advances to history", fake.coach.lessonId, "history")
    Tutorial:Exit()

    Tutorial:Start("history", { resume = false })
    eq("tutorial history starts with info", fake.coach.info, true)
    eq("tutorial info step ignores events", Tutorial:Notify("history_closed"), false)
    eq("tutorial continue advances info", Tutorial:Continue(), true)
    eq("tutorial history action step", fake.coach.stepId, "history")
    Tutorial:Notify("history_closed")
    check("tutorial history completes", ns.db.tutorial.completed.history == true)
    Tutorial:Exit()

    Tutorial:Start("power", { resume = false })
    Tutorial:Notify("command_ran", { command = "status", rest = "", ok = true })
    eq("tutorial power advances to info step", fake.coach.stepId, "more")
    eq(
        "tutorial power info ignores events",
        Tutorial:Notify("command_ran", { command = "status", rest = "", ok = true }),
        false
    )
    Tutorial:Continue()
    check("tutorial power completes", ns.db.tutorial.completed.power == true)
    Tutorial:Exit()

    -- A hub opened with no visible window shows a demo backdrop and hides it on close.
    Tutorial:OnUIHidden()
    fake.shown = false
    Tutorial:OpenHub()
    eq("tutorial hidden hub opens backdrop", fake.shown, true)
    eq("tutorial hidden hub mode", fake.hub.mode, "hub")
    Tutorial:CloseHub()
    eq("tutorial hidden hub close hides backdrop", fake.shown, false)

    Tutorial:Reset()
    eq("tutorial reset clears completions", next(ns.db.tutorial.completed), nil)
    eq("tutorial reset clears position", ns.db.tutorial.position, nil)
    eq("tutorial reset clears prompt seen", ns.db.tutorial.promptSeen, false)
    eq("tutorial reset stamps current revision", ns.db.tutorial.revision, 2)
    check("tutorial reset does not queue update notice", Tutorial:ShowUpdateNotice() == false)
    eq("tutorial reset leaves character data alone", ns.charDB.tutorial, nil)
    check("tutorial reset makes prompt eligible", Tutorial:ShouldPrompt() == true)

    ns.db.tutorial = oldTutorialDB
    ns.Theme = oldTheme
    ns.charDB = oldCharDB
end

-- Market actions, targets, kits, and value lens -----------------------------
do
    local Actions = ns.Actions
    local Targets = ns.Targets
    local Kits = ns.Kits
    local Value = ns.Value
    local oldDB = ns.db
    local oldClock = History.clock

    local buy, err = Actions:ParseBuy('20 "Copper Ore" <= 45s')
    check("parse buy quoted", buy ~= nil, err)
    eq("parse buy quantity", buy and buy.quantity, 20)
    eq("parse buy cap", buy and buy.maxPrice, 4500)
    eq("parse buy item", buy and buy.itemName, "Copper Ore")

    buy, err = Actions:ParseBuy(" 3 Copper Ore <= 1g 5s")
    check("parse buy unquoted spaces", buy ~= nil, err)
    eq("parse buy unquoted item", buy and buy.itemName, "Copper Ore")
    eq("parse buy cap mixed", buy and buy.maxPrice, 10500)

    buy, err = Actions:ParseBuy("20 Copper Ore")
    check("parse buy requires ceiling", buy == nil and err ~= nil)

    local postSpec = Actions:ParsePost('20 "Linen Cloth" under 1c 24h')
    check("parse post under", postSpec ~= nil)
    eq("parse post item", postSpec and postSpec.itemName, "Linen Cloth")
    eq("parse post pricing mode", postSpec and postSpec.pricing and postSpec.pricing.mode, "under")
    eq("parse post pricing amount", postSpec and postSpec.pricing and postSpec.pricing.amount, 1)
    eq("parse post duration", postSpec and postSpec.duration, 3)

    postSpec = Actions:ParsePost("4 Linen Cloth match 8h")
    eq("parse post match", postSpec and postSpec.pricing and postSpec.pricing.mode, "match")
    eq("parse post 8h", postSpec and postSpec.duration, 2)

    postSpec = Actions:ParsePost("4 Linen Cloth at 1g 2h")
    eq("parse post fixed", postSpec and postSpec.pricing and postSpec.pricing.mode, "fixed")
    eq("parse post fixed amount", postSpec and postSpec.pricing and postSpec.pricing.amount, 10000)
    eq("parse post fixed duration", postSpec and postSpec.duration, 1)

    postSpec = Actions:ParsePost("4 Linen Cloth at 1g 48h")
    check("parse post rejects retail duration", postSpec == nil)

    postSpec = Actions:ParsePost("4 Under")
    eq("parse post item named under", postSpec and postSpec.itemName, "Under")
    eq("parse post no implicit pricing", postSpec and postSpec.pricing, nil)

    postSpec, err = Actions:ParsePost("4 Linen Cloth 7h")
    check("parse post rejects invalid duration", postSpec == nil and err ~= nil)

    local want = Actions:ParseWant('"Copper Ore" <= 80s')
    eq("parse want kind", want and want.kind, "want")
    eq("parse want cap", want and want.maxPrice, 8000)
    eq("parse want item", want and want.itemName, "Copper Ore")
    want = Actions:ParseWant("Copper Ore <= 80s")
    eq("parse want unquoted item", want and want.itemName, "Copper Ore")
    want = Actions:ParseWant('5 "Copper Ore" <= 80s')
    eq("parse want rejects leading quantity", want, nil)

    local kitAdd, kitErr = Actions:ParseKitAdd('flask 20 "Fel Lotus" <= 2g')
    check("parse kit add", kitAdd ~= nil, kitErr)
    eq("parse kit name", kitAdd and kitAdd.name, "flask")
    eq("parse kit item", kitAdd and kitAdd.itemName, "Fel Lotus")
    eq("parse kit cap", kitAdd and kitAdd.maxPrice, 20000)

    local qty, price = Actions:ParseQuantityAndPrice("12 45s")
    eq("parse edit qty", qty, 12)
    eq("parse edit price", price, 4500)

    ns.db = { postRulesEnabled = true }
    check("rule set", Actions:SetRule(2770, { mode = "under", amount = 2 }, 2) == true)
    local rule = Actions:GetRule(2770)
    eq("rule mode", rule and rule.pricing and rule.pricing.mode, "under")
    eq("rule amount", rule and rule.pricing and rule.pricing.amount, 2)
    eq("rule duration", rule and rule.duration, 2)
    eq("rule fixed is not stored", Actions:SetRule(2770, { mode = "fixed", amount = 5000 }, 2), false)
    ns.db.postRulesEnabled = false
    Actions:SetRule(2771, { mode = "match" }, 2)
    eq("rule disabled is not stored", Actions:GetRule(2771), nil)
    ns.db.postRulesEnabled = true
    check("rule forget", Actions:ForgetRule(2770) == true)
    eq("rule forgotten", Actions:GetRule(2770), nil)

    History.clock = function()
        return 2000000
    end
    ns.db = {
        priceHistory = { version = 1, items = {} },
        targets = { version = 1, byRealm = {} },
        kits = { version = 1, list = {} },
        postRules = { version = 1, items = {} },
        valueLens = true,
        postRulesEnabled = true,
    }
    Value:ClearCache()
    for index = 3, 0, -1 do
        History:Record(2770, {
            min = 900,
            market = 1000,
            qty = 50,
            t = 2000000 - index * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = commodityKey, name = "Copper Ore" })
    end
    local compare = Value:Compare({ view = "commodity", itemID = 2770, price = 720 })
    check("value compares to lowest basis", compare ~= nil, compare and compare.pct)
    eq("value median lowest basis pct", compare and compare.rounded, -20)
    eq("value label signed", compare and compare.label, "-20%")
    eq("value insufficient history", Value:Compare({ view = "commodity", itemID = 9999, price = 100 }), nil)
    local rows = {
        { view = "commodity", itemID = 2770, price = 720, name = "Copper Ore" },
        { view = "commodity", itemID = 9999, price = 100, name = "Unknown" },
    }
    Value:DecorateRows(rows)
    eq("value annotates row", rows[1].valueText, "-20%")
    eq("value leaves unknown blank", rows[2].valueText, nil)
    Value:ClearCache()
    check(
        "value caches insufficient history",
        Value:Compare({ view = "commodity", itemID = 9999, price = 100 }) == nil
    )
    for index = 2, 0, -1 do
        History:Record(9999, {
            min = 100,
            market = 100,
            t = 2000000 - index * 3600,
            src = "scan",
        }, { coalesce = 0 })
    end
    local lateCompare = Value:Compare({ view = "commodity", itemID = 9999, price = 80 })
    check(
        "value negative cache invalidates after new history",
        lateCompare ~= nil and lateCompare.rounded == -20,
        lateCompare and lateCompare.rounded
    )
    local savedValueClock = History.clock
    History.clock = function()
        return 2000000 + 31 * 86400
    end
    check(
        "value cache invalidates when history window rolls",
        Value:Compare({ view = "commodity", itemID = 2770, price = 720 }) == nil
    )
    History.clock = savedValueClock

    local target, targetErr = Targets:Add(2770, "Copper Ore", 1000)
    check("target add", target ~= nil, targetErr)
    eq("target stores no quantity", target and target.quantity, nil)
    local observation = Targets:AnalyzeRows({
        { view = "commodity", price = 900, qty = 5, status = "yours" },
        { view = "commodity", price = 1000, qty = 10, status = "active" },
        { view = "commodity", price = 1100, qty = 10, status = "active" },
    }, 1000)
    eq("observation excludes own best", observation.best, 1000)
    eq("observation excludes own quantity", observation.available, 10)
    local purchase = Targets:AnalyzePurchase({
        { view = "commodity", price = 900, qty = 5, status = "active" },
        { view = "commodity", price = 1000, qty = 10, status = "active" },
    }, 15, 1100)
    check("purchase analysis fills within cap", purchase.canFill == true)
    eq("purchase analysis estimated cost", purchase.estimatedCost, 5 * 900 + 10 * 1000)
    Targets:Observe(target.key, observation)
    local status, label = Targets:Status(target)
    eq("target status ready", status, "ready")
    eq("target status label", label, "at target")
    Targets:Add(2770, "Copper Ore", 950)
    eq("target update ceiling", Targets:Get(target.key).maxPrice, 950)
    status, label = Targets:Status(Targets:Get(target.key))
    eq("target updated status above", status, "above")
    eq("target updated status gap", label, "+50c above")
    eq("target update stores no quantity", Targets:Get(target.key).quantity, nil)
    eq("target find by name", Targets:Find("copper ore") == Targets:Get(target.key), true)

    local kit, kitAddErr = Kits:AddComponent("flask", 2770, "Copper Ore", 20, 1000)
    check("kit component add", kit ~= nil, kitAddErr)
    Kits:AddComponent("flask", 10940, "Linen Cloth", 4, 500)
    kit = Kits:Get("Flask")
    check("kit get case insensitive", kit ~= nil)
    local plan = Kits:Plan(kit, {
        bagCount = function(itemID)
            return itemID == 2770 and 5 or 0
        end,
    })
    eq("kit plan rows", #plan.rows, 2)
    eq("kit plan bag subtraction", plan.rows[1].buyQty, 15)
    eq("kit plan no bags for second", plan.rows[2].buyQty, 4)
    eq("kit plan max cost", plan.totalCap, 15 * 1000 + 4 * 500)
    Kits:SetUseBags("flask", false)
    plan = Kits:Plan(kit, {
        bagCount = function()
            return 99
        end,
    })
    eq("kit bags off buys all", plan.rows[1].buyQty, 20)
    check("kit reserved name rejected", Kits:GetOrCreate("run") == nil)
    check("kit update component", Kits:UpdateComponent("flask", 2770, 10, 800) == true)
    eq("kit component updated", kit.components[1].quantity, 10)
    check("kit budget", Kits:SetBudget("flask", 50000) == true)
    eq("kit budget saved", Kits:Get("flask").budget, 50000)

    Actions:RememberLast({ kind = "buy", itemName = "Copper Ore", quantity = 20, maxPrice = 4500 }, 20)
    local last = Actions.last
    eq("last action remembered", last and last.kind, "buy")
    eq("last action cap", last and last.maxPrice, 4500)
    Actions:RememberLast({
        kind = "post",
        itemName = "Linen Cloth",
        quantity = 4,
        pricing = { mode = "under", amount = 1 },
        duration = 2,
    }, 4)
    last = Actions.last
    eq("last post remembered", last and last.pricing and last.pricing.mode, "under")

    Actions.last = nil
    ns.db = oldDB
    History.clock = oldClock
end

do
    local Categories = ns.Categories
    check("categories module loaded", Categories ~= nil)

    local weapon = Categories.Resolve("@weapon")
    check("category class resolves", weapon ~= nil and weapon.classID == 2 and weapon.subClassID == nil)
    eq("category class canonical label", weapon and weapon.label, "@weapon")

    local sword = Categories.Resolve("@Weapons/One_Handed_Sword")
    check(
        "category subclass alias resolves",
        sword ~= nil and sword.classID == 2 and sword.subClassID == 7,
        sword and sword.subClassID
    )
    eq("category subclass canonical label", sword and sword.label, "@weapon/sword")

    local plate = Categories.Resolve("@armour/plate")
    check("category armor alias resolves", plate ~= nil and plate.classID == 4 and plate.subClassID == 4)
    local herb = Categories.Resolve("@tradegoods/herb")
    check("category trade goods resolves", herb ~= nil and herb.classID == 7 and herb.subClassID == 9)

    local weaponFilter = Categories.ToFilter(weapon)
    check(
        "category class filter shape",
        weaponFilter ~= nil and weaponFilter.classID == 2 and weaponFilter.subClassID == nil
    )
    local swordFilter = Categories.ToFilter(sword)
    check(
        "category subclass filter shape",
        swordFilter ~= nil and swordFilter.classID == 2 and swordFilter.subClassID == 7
    )

    local parsed = Categories.ParseInput("@weapon/sword copper ore")
    check(
        "category qualifier splits text",
        parsed ~= nil and parsed.action == "category" and parsed.category.label == "@weapon/sword"
            and parsed.remainder == "copper ore",
        parsed and parsed.remainder
    )
    local cleared = Categories.ParseInput("@clear copper")
    check(
        "category clear qualifier",
        cleared ~= nil and cleared.action == "clear" and cleared.remainder == "copper"
    )
    local noQualifier = Categories.ParseInput("copper")
    eq("category parser ignores plain text", noQualifier, nil)
    local badClass, badClassErr = Categories.ParseInput("@nonsense")
    check("category unknown class rejected", badClass == nil and type(badClassErr) == "string", badClassErr)
    local badSub, badSubErr = Categories.ParseInput("@weapon/nonsense")
    check("category unknown subclass rejected", badSub == nil and type(badSubErr) == "string", badSubErr)
    local deep = Categories.ParseInput("@weapon/sword/extra")
    check("category extra depth rejected", deep == nil)
    local keySub = Categories.ParseInput("@key/extra")
    check("category subclass on class without subclasses rejected", keySub == nil)
    check("category qualifier detection", Categories.IsQualifier("  /@weapon") == true)
    check("category qualifier ignores plain search", Categories.IsQualifier("copper") == false)

    local classMatches = Categories.Complete("@weap")
    eq("category completion class", classMatches[1], "@weapon")
    local subMatches = Categories.Complete("@weapon/sw")
    eq("category completion subclass", subMatches[1], "@weapon/sword")
    local clearMatches = Categories.Complete("@cl")
    eq("category completion clear", clearMatches[1], "@clear")
    eq("category completion ignores plain text", #Categories.Complete("copper"), 0)

    local tree = Categories.Tree()
    check("category tree loaded", type(tree) == "table" and #tree >= 10, tree and #tree)
    local armorTree
    local classCount = 0
    for _, class in ipairs(tree) do
        classCount = classCount + 1
        check("category tree class has slug", type(class.slug) == "string" and class.slug ~= "")
        check("category tree class has children", type(class.children) == "table")
        if class.slug == "armor" then
            armorTree = class
        end
    end
    eq("category tree fallback class count", classCount, 17)
    check("category tree armor exists", armorTree ~= nil)
    local armorHasMail = false
    for _, child in ipairs(armorTree and armorTree.children or {}) do
        if child.slug == "mail" then
            armorHasMail = true
        end
    end
    check("category tree armor includes mail", armorHasMail)

    local mailBoots = Categories.ParseInput("@armor/mail boots")
    check(
        "category mail boots is subclass plus text",
        mailBoots ~= nil
            and mailBoots.action == "category"
            and mailBoots.category.label == "@armor/mail"
            and mailBoots.remainder == "boots",
        mailBoots and mailBoots.remainder
    )
    local legacyBadBoots = Categories.ParseInput("@armor/mail/boots")
    check("category fallback rejects boots slot", legacyBadBoots == nil)

    local savedAuctionCategories = rawget(_G, "AuctionCategories")
    _G.AuctionCategories = {
        {
            name = "Weapons",
            filters = { { classID = 2, subClassID = 7 } },
            subCategories = {
                {
                    name = "One-Handed",
                    filters = { { classID = 2, subClassID = 7 } },
                    subCategories = {
                        { name = "Sword 1H", filters = { { classID = 2, subClassID = 7 } } },
                    },
                },
            },
        },
        {
            name = "Armor",
            filters = {
                { classID = 4, subClassID = 3 },
                { classID = 4, subClassID = 3, inventoryType = 7 },
            },
            subCategories = {
                {
                    name = "Mail",
                    filters = {
                        { classID = 4, subClassID = 3 },
                        { classID = 4, subClassID = 3, inventoryType = 7 },
                    },
                    subCategories = {
                        {
                            name = "Feet",
                            filters = { { classID = 4, subClassID = 3, inventoryType = 7 } },
                        },
                    },
                },
            },
        },
    }
    local importedTree = Categories.Tree()
    eq("blizzard category top-level count", #importedTree, 2)
    eq("blizzard category top-level name", importedTree[2].name, "Armor")
    eq("blizzard category nested path", importedTree[2].children[1].children[1].path, "armor/mail/feet")
    eq("blizzard category nested label", importedTree[2].children[1].children[1].label, "@armor/mail/feet")
    check("blizzard category nested searchable", importedTree[2].children[1].children[1].searchable == true)

    local feetCategory = Categories.Resolve("@armor/mail/feet")
    check(
        "blizzard category feet resolves",
        feetCategory ~= nil
            and feetCategory.classID == 4
            and feetCategory.subClassID == 3
            and feetCategory.inventoryType == 7
            and feetCategory.label == "@armor/mail/feet",
        feetCategory and feetCategory.label
    )
    local feetFilters = Categories.ToFilters(feetCategory)
    check(
        "blizzard category feet filter carries inventory type",
        #feetFilters == 1
            and feetFilters[1].classID == 4
            and feetFilters[1].subClassID == 3
            and feetFilters[1].inventoryType == 7
    )
    local bootsCategory = Categories.Resolve("@armor/mail/boots")
    check(
        "blizzard category boots alias resolves to feet",
        bootsCategory ~= nil and bootsCategory.label == "@armor/mail/feet" and bootsCategory.inventoryType == 7
    )
    local parsedFeet = Categories.ParseInput("@armor/mail/feet boots")
    check(
        "blizzard category path combines with text",
        parsedFeet ~= nil
            and parsedFeet.action == "category"
            and parsedFeet.category.label == "@armor/mail/feet"
            and parsedFeet.remainder == "boots",
        parsedFeet and parsedFeet.remainder
    )
    local swordPath = Categories.Resolve("@weapons/one-handed/sword-1h")
    check(
        "blizzard category full weapon path resolves",
        swordPath ~= nil
            and swordPath.classID == 2
            and swordPath.subClassID == 7
            and swordPath.label == "@weapons/one-handed/sword-1h",
        swordPath and swordPath.label
    )
    local swordAliasTop = Categories.Resolve("@weapon/one-handed/sword-1h")
    check(
        "blizzard category inherits legacy top-level alias",
        swordAliasTop ~= nil and swordAliasTop.label == "@weapons/one-handed/sword-1h"
    )
    local nestedComplete = Categories.Complete("@armor/mail/")
    eq("blizzard category nested completion", nestedComplete[1], "@armor/mail/feet")
    local bootsComplete = Categories.Complete("@armor/mail/b")
    eq("blizzard category alias completion", bootsComplete[1], "@armor/mail/boots")
    local weaponAliasComplete = Categories.Complete("@weapon/one")
    eq("blizzard category preserves typed alias prefix", weaponAliasComplete[1], "@weapon/one-handed")
    local weaponCanonicalComplete = Categories.Complete("@weapons/one")
    eq("blizzard category canonical path completion", weaponCanonicalComplete[1], "@weapons/one-handed")
    _G.AuctionCategories = savedAuctionCategories

end

do
    local F = ns.Filters
    check("filters module loaded", F ~= nil)
    local defaults = F.Default()
    check("filter defaults all rarities", defaults.rarities.poor == true and defaults.rarities.artifact == true)
    check("filter defaults no levels or flags", defaults.minLevel == nil and defaults.maxLevel == nil and not defaults.uncollected)
    check("filter defaults valid", F.Validate(defaults) == true)
    check("filter defaults summary empty", F.Summary(defaults) == nil)
    check("filter defaults build no normal filters", #F.BuildFilterList(defaults, false) == 0)

    local exactDefault = F.BuildFilterList(defaults, true)
    eq("filter exact default count", #exactDefault, 8)
    eq("filter exact default starts with exact", exactDefault[1], 5)
    eq("filter exact default ends with artifact", exactDefault[8], 12)

    local min, minErr = F.ParseLevel(" 12 ")
    eq("filter parse min level", min, 12)
    eq("filter parse min level no error", minErr, nil)
    local blank, blankErr = F.ParseLevel("")
    check("filter parse blank level", blank == nil and blankErr == nil)
    local bad, badErr = F.ParseLevel("abc")
    check("filter parse invalid level", bad == nil and type(badErr) == "string")
    local zero = F.ParseLevel("0")
    check("filter parse zero level rejected", zero == nil)

    local invalidRange = F.Copy(defaults)
    invalidRange.minLevel = 20
    invalidRange.maxLevel = 10
    local rangeOk, rangeErr = F.Validate(invalidRange)
    check("filter min greater than max rejected", not rangeOk and type(rangeErr) == "string", rangeErr)

    local noRarity = F.Copy(defaults)
    for rarityKey in pairs(noRarity.rarities) do
        noRarity.rarities[rarityKey] = false
    end
    local rarityOk, rarityErr = F.Validate(noRarity)
    check("filter all rarities off rejected", not rarityOk and type(rarityErr) == "string", rarityErr)

    local custom = F.Copy(defaults)
    custom.minLevel = 10
    custom.maxLevel = 20
    custom.uncollected = true
    custom.usable = true
    custom.rarities.poor = false
    custom.rarities.artifact = false
    local customFilters = F.BuildFilterList(custom, false)
    eq("filter custom rarity count", #customFilters, 7)
    eq("filter custom starts at common", customFilters[1], 7)
    eq("filter custom ends with flags", customFilters[7], 2)
    check(
        "filter custom includes usable and uncollected",
        customFilters[4] == 10 and customFilters[5] == 11 and customFilters[6] == 1 and customFilters[7] == 2
    )
    local customExact = F.BuildFilterList(custom, true)
    eq("filter custom exact starts with exact", customExact[1], 5)
    eq("filter custom exact count", #customExact, 8)
    local minLevel, maxLevel = F.LevelFields(custom)
    check("filter level fields", minLevel == 10 and maxLevel == 20)
    local summary = F.Summary(custom)
    check(
        "filter summary includes active controls",
        type(summary) == "string"
            and summary:find("lvl 10-20", 1, true) ~= nil
            and summary:find("uncollected", 1, true) ~= nil
            and summary:find("usable", 1, true) ~= nil,
        summary
    )
end

do
    local ItemIndex = ns.ItemIndex
    check("item index module loaded", ItemIndex ~= nil)
    local oldDB = ns.db
    ns.db = { itemIndex = { version = 1, items = {} } }
    check("item index observe adds item", ItemIndex:Observe(2770, "Copper Ore") == true)
    check("item index observe duplicate is no-op", ItemIndex:Observe(2770, "Copper Ore") == false)
    check("item index observe second item", ItemIndex:Observe(123, "Copper Bar") == true)
    check("item index observe no id item", ItemIndex:Observe(0, "Zebra Hide") == true)
    check("item index ignores placeholder names", ItemIndex:Observe(999, "Item 999") == false)

    local prefix = ItemIndex:Complete("copp")
    check("item index prefix completion returns matches", #prefix == 2, #prefix)
    eq("item index prefix completion sorted", prefix[1], "Copper Bar")
    eq("item index prefix completion second", prefix[2], "Copper Ore")
    eq("item index completion is case insensitive", ItemIndex:Complete("COPP")[1], "Copper Bar")
    local quoted = ItemIndex:Complete('"copp')
    eq("item index quoted completion", quoted[1], '"Copper Bar"')
    eq("item index completion skips category queries", #ItemIndex:Complete("@copp"), 0)
    eq("item index completion respects limit", #ItemIndex:Complete("co", 1), 1)
    eq("item index completion zero limit", #ItemIndex:Complete("copp", 0), 0)
    eq("item index completion negative limit", #ItemIndex:Complete("copp", -3), 0)
    eq("item index completion caps limit", #ItemIndex:Complete("co", 99), 2)
    check("item index allows same name under another id", ItemIndex:Observe(9999, "Copper Bar") == true)
    eq("item index deduped completion count", #ItemIndex:Complete("copper"), 2)
    local observedRows = { { itemID = 4242, name = "Observed Row" } }
    eq("item index observes rows", ItemIndex:ObserveRows(observedRows), 1)
    eq("item index skips unchanged observed rows", ItemIndex:ObserveRows(observedRows), 0)

    ns.db.priceHistory = {
        items = {
            ["Test|2770"] = { itemID = 2770, name = "Copper Ore" },
            ["Test|500"] = { itemID = 500, name = "Fel Lotus" },
        },
    }
    ns.db.targets = { byRealm = { TestRealm = { ["TestRealm|600"] = { itemID = 600, name = "Linen Cloth" } } } }
    ns.db.kits = { list = { flask = { components = { { itemID = 700, name = "Flask of Wisdom" } } } } }
    ns.db.postRules = { items = { [800] = { name = "Arcane Powder" } } }
    ItemIndex:RefreshFromDB()
    eq("item index seeds price history", ItemIndex:Complete("fel l")[1], "Fel Lotus")
    eq("item index seeds targets", ItemIndex:Complete("linen")[1], "Linen Cloth")
    eq("item index seeds kits", ItemIndex:Complete("flask of")[1], "Flask of Wisdom")
    eq("item index seeds post rules", ItemIndex:Complete("arcane")[1], "Arcane Powder")

    local oldAuctionatorKeys = ns.Market.AllHistoryKeys
    local oldCItem = rawget(_G, "C_Item")
    ns.Market.AllHistoryKeys = function()
        return { { itemID = 900 } }
    end
    _G.C_Item = {
        GetItemInfo = function(itemID)
            if itemID == 900 then
                return "Ghost Mushroom"
            end
            return nil
        end,
    }
    eq("item index refreshes from auctionator keys", ItemIndex:RefreshFromProvider(), 1)
    eq("item index auctionator item completes", ItemIndex:Complete("ghost")[1], "Ghost Mushroom")
    local allKeyCalls = 0
    ns.Market.AllHistoryKeys = function()
        allKeyCalls = allKeyCalls + 1
        return { { itemID = 901 } }
    end
    local indexStore = ns.db.itemIndex
    indexStore.count = 5000
    eq("item index auctionator refresh skips at cap", ItemIndex:RefreshFromProvider(), 0)
    check("item index auctionator avoids db scan at cap", allKeyCalls == 0, allKeyCalls)
    ns.Market.AllHistoryKeys = oldAuctionatorKeys
    _G.C_Item = oldCItem
    ns.db = oldDB
end


do
    local oldFonts, oldTheme, oldDB, oldUI, oldUpdateCheck = ns.Fonts, ns.Theme, ns.db, ns.UI, ns.UpdateCheck
    local themeName = "midnight"
    ns.Fonts = { MIN = 50, MAX = 200, STEP = 5, GetPercent = function()
        return ns.db.textScale
    end }
    ns.Theme = {
        Name = function()
            return themeName
        end,
        IsValid = function(_, value)
            return value == "midnight" or value == "solarized"
        end,
        GetNames = function()
            return { "midnight", "solarized" }
        end,
        Set = function(_, value)
            if value ~= "midnight" and value ~= "solarized" then
                return false, "Unknown theme."
            end
            themeName = value
            ns.db.theme = value
            return true
        end,
    }
    ns.UI = {
        SetTextScale = function(_, value)
            if value < 50 or value > 200 then
                return nil
            end
            ns.db.textScale = math.floor(value + 0.5)
            return ns.db.textScale
        end,
        SetMessage = function() end,
    }
    ns.db = {
        autoShow = true,
        confirm = "always",
        updateNotices = true,
        scrolloff = 10,
        theme = "midnight",
        textScale = 100,
        themeGags = true,
        valueLens = true,
        buyQuantityAtPrice = true,
        postRulesEnabled = true,
        auctionatorPrices = true,
        auctionatorAutoScan = false,
        auctionatorOwnedScan = true,
    }
    ns.UpdateCheck = { applied = false, ApplySetting = function(self)
        self.applied = true
    end }
    loadModule("Core/Settings.lua")
    loadModule("Plugins/PluginsRegistry.lua")
    loadModule("Plugins/PluginsTabs.lua")
    loadModule("Plugins/Plugins.lua")
    local Settings = ns.Settings

    local ok = Settings:Set("auto", "off")
    check("settings switch applies", ok and ns.db.autoShow == false)
    ok = Settings:Set("auto", "1")
    check("settings switch aliases apply", ok and ns.db.autoShow == true)
    ok = Settings:Set("auto", "maybe")
    check("settings switch rejects bad values", not ok and ns.db.autoShow == true)
    ok = Settings:Set("confirm", "threshold")
    check("settings keeps threshold as always alias", ok and Settings:Get("confirm") == "always" and ns.db.confirm == "always")
    ok = Settings:Set("confirm", "off")
    check("settings choices apply", ok and Settings:Display("confirm") == "Off")
    ok = Settings:Set("confirm", "sometimes")
    check("settings choices reject bad values", not ok and ns.db.confirm == "off")
    ok = Settings:Set("scrolloff", "17.8")
    check("settings numbers floor accepted values", ok and ns.db.scrolloff == 17)
    ok = Settings:Set("scrolloff", "21")
    check("settings numbers reject above range", not ok and ns.db.scrolloff == 17)
    ok = Settings:Set("text", "125")
    check("settings text scale applies", ok and ns.db.textScale == 125 and Settings:Display("text") == "125%")
    ok = Settings:Set("text", "205")
    check("settings text scale rejects above range", not ok and ns.db.textScale == 125)
    ok = Settings:Set("theme", "solarized")
    check("settings theme applies", ok and themeName == "solarized" and Settings:Get("theme") == "solarized")
    ok = Settings:Set("theme", "missing")
    check("settings theme rejects unknown", not ok and themeName == "solarized")
    ok = Settings:Set("update", "off")
    check("settings update notice side effect", ok and ns.db.updateNotices == false and ns.UpdateCheck.applied == true)
    ok = Settings:SetByKey("textscale", "140")
    check("settings command alias resolves", ok and ns.db.textScale == 140)
    ok = Settings:SetByKey("updates", "on")
    check("settings updates command alias resolves", ok and ns.db.updateNotices == true)
    local before = ns.db.scrolloff
    Settings:Step("scrolloff", 1)
    check("settings numeric step applies", ns.db.scrolloff == before + 1)
    Settings:Set("scrolloff", "20")
    Settings:Step("scrolloff", 1)
    check("settings numeric step clamps high", ns.db.scrolloff == 20)
    Settings:Set("auto", "on")
    Settings:Step("auto", 1)
    check("settings switch step toggles", ns.db.autoShow == false)
    Settings:Set("confirm", "off")
    Settings:Step("confirm", 1)
    check("settings choice step wraps", Settings:Get("confirm") == "always")
    local unknownOk, unknownMessage = Settings:Set("missing", "on")
    check("settings unknown rejected", not unknownOk and unknownMessage:find("Unknown setting", 1, true) ~= nil)

    local Plugins = ns.Plugins
    local factory = function()
        return {}
    end
    local handle, err = Plugins:Register({
        id = "test.valid",
        name = "Valid Test",
        apiVersion = Plugins.API_VERSION,
        create = factory,
    })
    check("plugin registration succeeds", handle ~= nil and err == nil and #Plugins:List() == 1)
    local duplicate = Plugins:Register({
        id = "test.valid",
        name = "Duplicate",
        apiVersion = Plugins.API_VERSION,
        create = factory,
    })
    check("plugin rejects duplicate id", duplicate == nil)
    local incompatible = Plugins:Register({
        id = "test.future",
        name = "Future",
        apiVersion = Plugins.API_VERSION + 1,
        create = factory,
    })
    check("plugin rejects incompatible api", incompatible == nil)
    local invalid = Plugins:Register({
        id = "bad id",
        name = "Bad",
        apiVersion = Plugins.API_VERSION,
        create = factory,
    })
    check("plugin rejects invalid id", invalid == nil)
    local reserved = Plugins:Register({
        id = "settings",
        name = "Reserved",
        apiVersion = Plugins.API_VERSION,
        create = factory,
    })
    check("plugin rejects reserved settings id", reserved == nil)
    local unavailable = Plugins:Register({
        id = "test.unavailable",
        name = "Unavailable",
        apiVersion = Plugins.API_VERSION,
        create = factory,
        available = function()
            return false
        end,
    })
    check("plugin unavailable state", unavailable ~= nil and not Plugins:IsAvailable(Plugins:Get("test.unavailable")))
    local broken = Plugins:Register({
        id = "test.broken",
        name = "Broken",
        apiVersion = Plugins.API_VERSION,
        create = factory,
        available = function()
            error("availability failed")
        end,
    })
    check("plugin availability errors are contained", broken ~= nil and not Plugins:IsAvailable(Plugins:Get("test.broken")))
    check("plugin public api exposes version", _G.ActionHouseAPI.APIVersion == Plugins.API_VERSION)
    check("plugin unregister removes registration", handle.Unregister() == true and Plugins:Get("test.valid") == nil)
    check("plugin unregister is idempotent", handle.Unregister() == false)
    unavailable.Unregister()
    broken.Unregister()

    local noContentV1 = Plugins:Register({
        id = "test.empty",
        name = "Empty",
        apiVersion = 1,
    })
    check("v1 plugin requires a page or settings", noContentV1 == nil)
    local v1Plugin = Plugins:Register({
        id = "test.v1",
        name = "V1",
        apiVersion = 1,
        create = factory,
    })
    check("v1 plugin remains accepted", v1Plugin ~= nil and v1Plugin.apiVersion == 1)
    if v1Plugin then
        v1Plugin.Unregister()
    end
    local v2Plugin = Plugins:Register({
        id = "test.v2-empty",
        name = "V2 Empty",
        apiVersion = Plugins.API_VERSION,
    })
    check("v2 plugin can register without a page or settings", v2Plugin ~= nil)
    if v2Plugin then
        v2Plugin.Unregister()
    end

    local store = { enabled = true, mode = "alpha", level = 4 }
    local settingsOnly = Plugins:Register({
        id = "test.settings-only",
        name = "Settings Only",
        apiVersion = Plugins.API_VERSION,
        settings = {
            items = {
                {
                    id = "enabled",
                    label = "Enabled",
                    kind = "switch",
                    get = function()
                        return store.enabled
                    end,
                    set = function(value)
                        store.enabled = value
                    end,
                },
                {
                    id = "mode",
                    label = "Mode",
                    kind = "choice",
                    choices = {
                        { value = "alpha", label = "Alpha" },
                        { value = "beta", label = "Beta" },
                    },
                    get = function()
                        return store.mode
                    end,
                    set = function(value)
                        store.mode = value
                    end,
                },
                {
                    id = "level",
                    label = "Level",
                    kind = "number",
                    min = 1,
                    max = 6,
                    get = function()
                        return store.level
                    end,
                    set = function(value)
                        store.level = value
                    end,
                },
                {
                    id = "reject",
                    label = "Reject",
                    kind = "switch",
                    get = function()
                        return false
                    end,
                    set = function()
                        return false, "blocked"
                    end,
                },
                {
                    id = "broken-read",
                    label = "Broken Read",
                    kind = "switch",
                    get = function()
                        error("read failed")
                    end,
                    set = function() end,
                },
                {
                    id = "broken-write",
                    label = "Broken Write",
                    kind = "switch",
                    get = function()
                        return false
                    end,
                    set = function()
                        error("write failed")
                    end,
                },
            },
        },
    })
    local entry = settingsOnly and Plugins:Get("test.settings-only")
    check(
        "settings-only plugin registers without page",
        entry ~= nil and not Plugins:HasPage(entry) and Plugins:HasSettings(entry)
    )
    local provider = Plugins:SettingsFor(entry)
    check("plugin settings use plugin name as default title", Plugins:SettingsTitle(entry) == "Settings Only")
    check("plugin settings provider reads values", provider:Get("enabled") == true and provider:Display("mode") == "Alpha")
    local ok, message = provider:Set("enabled", "off")
    check("plugin settings switch calls setter", ok and store.enabled == false and message == "enabled = off")
    ok = provider:Set("mode", "beta")
    check("plugin settings choice validates and applies", ok and store.mode == "beta")
    ok = provider:Set("mode", "gamma")
    check("plugin settings choice rejects unknown values", not ok and store.mode == "beta")
    ok = provider:Set("level", "7")
    check("plugin settings number rejects above range", not ok and store.level == 4)
    ok = provider:Set("level", "5")
    check("plugin settings number applies", ok and store.level == 5)
    provider:Step("level", 1)
    check("plugin settings number step clamps", store.level == 6)
    provider:Step("level", -1)
    check("plugin settings number step decrements", store.level == 5)
    local rejectOk, rejectMessage = provider:Set("reject", "on")
    check(
        "plugin settings setter rejection is returned",
        not rejectOk and rejectMessage:find("Plugin rejected Reject: blocked", 1, true) ~= nil
    )
    local writeOk, writeMessage = provider:Set("broken-write", "on")
    check(
        "plugin settings setter errors are contained",
        not writeOk
            and writeMessage:find("Plugin setting failed:", 1, true) ~= nil
            and writeMessage:find("write failed", 1, true) ~= nil
    )
    provider:Get("broken-read")
    check(
        "plugin settings getter errors are contained and shown",
        provider:ErrorFor("broken-read") ~= nil and provider:Display("broken-read") == "Error"
    )

    local badSchema = Plugins:Register({
        id = "test.bad-settings",
        name = "Bad Settings",
        apiVersion = Plugins.API_VERSION,
        settings = {
            items = {
                { id = "x", label = "X", kind = "unknown", get = function() end, set = function() end },
            },
        },
    })
    check("plugin rejects unsupported setting kind", badSchema == nil)
    local duplicateSetting = Plugins:Register({
        id = "test.duplicate-settings",
        name = "Duplicate Settings",
        apiVersion = Plugins.API_VERSION,
        settings = {
            items = {
                { id = "x", label = "X", kind = "switch", get = function() end, set = function() end },
                { id = "x", label = "Y", kind = "switch", get = function() end, set = function() end },
            },
        },
    })
    check("plugin rejects duplicate setting ids", duplicateSetting == nil)
    local badRange = Plugins:Register({
        id = "test.bad-range",
        name = "Bad Range",
        apiVersion = Plugins.API_VERSION,
        settings = {
            items = {
                { id = "x", label = "X", kind = "number", min = 5, max = 1, get = function() end, set = function() end },
            },
        },
    })
    check("plugin rejects inverted numeric range", badRange == nil)
    settingsOnly.Unregister()

    local lifecycleCallbacks = {}
    local lifecycle = Plugins:Register({
        id = "test.lifecycle",
        name = "Lifecycle",
        apiVersion = Plugins.API_VERSION,
        create = factory,
        onEnabledChanged = function(enabled)
            lifecycleCallbacks[#lifecycleCallbacks + 1] = enabled
        end,
    })
    local lifecycleEntry = Plugins:Get("test.lifecycle")
    check("plugin enabled by default", lifecycle ~= nil and Plugins:IsEnabled(lifecycleEntry) == true)
    check("public api reports enabled plugin", _G.ActionHouseAPI.IsPluginEnabled("test.lifecycle") == true)
    local enableOk, enableMessage = Plugins:SetEnabled("test.lifecycle", false)
    check(
        "plugin disable persists and notifies",
        enableOk
            and enableMessage == "Lifecycle disabled."
            and ns.db.disabledPlugins["test.lifecycle"] == true
            and Plugins:IsEnabled("test.lifecycle") == false
            and _G.ActionHouseAPI.IsPluginEnabled("test.lifecycle") == false
            and lifecycleCallbacks[1] == false
    )
    local apiEntry
    for _, item in ipairs(_G.ActionHouseAPI.GetPlugins()) do
        if item.id == "test.lifecycle" then
            apiEntry = item
            break
        end
    end
    check("public plugin listing includes enabled state", apiEntry ~= nil and apiEntry.enabled == false)
    enableOk, enableMessage = Plugins:SetEnabled("test.lifecycle", false)
    check(
        "disabling an already disabled plugin is idempotent",
        enableOk and enableMessage:find("already disabled", 1, true) ~= nil and #lifecycleCallbacks == 1
    )
    enableOk, enableMessage = Plugins:SetEnabled("test.lifecycle", true)
    check(
        "plugin re-enable clears disabled state and notifies",
        enableOk
            and enableMessage == "Lifecycle enabled."
            and ns.db.disabledPlugins["test.lifecycle"] == nil
            and Plugins:IsEnabled("test.lifecycle") == true
            and lifecycleCallbacks[2] == true
    )
    local unknownOk = Plugins:SetEnabled("test.unknown", false)
    check("disabling unknown plugin fails", unknownOk == false)
    local badCallback = Plugins:Register({
        id = "test.bad-callback",
        name = "Bad Callback",
        apiVersion = Plugins.API_VERSION,
        create = factory,
        onEnabledChanged = true,
    })
    check("plugin rejects invalid enabled callback", badCallback == nil)
    local brokenCallback = Plugins:Register({
        id = "test.broken-callback",
        name = "Broken Callback",
        apiVersion = Plugins.API_VERSION,
        create = factory,
        onEnabledChanged = function()
            error("callback failed")
        end,
    })
    local callbackOk, callbackMessage, callbackError = Plugins:SetEnabled("test.broken-callback", false)
    check(
        "enabled-change callback errors are contained",
        callbackOk
            and callbackError == true
            and callbackMessage:find("callback failed", 1, true) ~= nil
            and Plugins:IsEnabled("test.broken-callback") == false
    )
    brokenCallback.Unregister()
    lifecycle.Unregister()

    ns.Fonts, ns.Theme, ns.db, ns.UI, ns.UpdateCheck = oldFonts, oldTheme, oldDB, oldUI, oldUpdateCheck
end

do
    local oldDB, oldUI = ns.db, ns.UI
    ns.db = { disabledPlugins = {} }
    local handle, registerErr = ns.Plugins:Register({
        id = "test.api-v2",
        name = "API V2",
        version = "1.2.3",
        description = "API contract test plugin",
        apiVersion = 2,
    })
    check("v2 plugin handle registration", handle ~= nil and registerErr == nil and handle.apiVersion == 2)

    local runCalls = {}
    local added, addErr = handle:AddCommand({
        name = "hello",
        aliases = { "hi" },
        usage = "hello <name>",
        desc = "Say hello",
        allowDuringScan = true,
        complete = function()
            return { "world", "there" }
        end,
        run = function(rest)
            runCalls[#runCalls + 1] = rest
        end,
    })
    check("plugin handle registers command", added == true and addErr == nil)
    local duplicateCommand = handle:AddCommand({
        name = "hi",
        run = function() end,
    })
    check("plugin command rejects duplicate alias", duplicateCommand == false)
    local command, commandEntry = ns.Plugins:FindCommand("HI")
    check(
        "plugin command lookup resolves aliases",
        command ~= nil and command.name == "hello" and commandEntry ~= nil and commandEntry.id == "test.api-v2"
    )
    local names = ns.Plugins:CommandNames()
    check("plugin command names include enabled command", names[1] == "hello")

    local eventCalls = {}
    local unsubscribe = handle:On("test_event", function(payload)
        eventCalls[#eventCalls + 1] = payload and payload.value or "missing"
    end)
    check("plugin event subscription returns unsubscribe", type(unsubscribe) == "function")
    ns.Plugins:Emit("test_event", { value = 1 })
    check("plugin event delivered when enabled", #eventCalls == 1 and eventCalls[1] == 1)
    check("unsubscribe stops plugin event delivery", unsubscribe() == true)
    ns.Plugins:Emit("test_event", { value = 2 })
    check("unsubscribed plugin event is not delivered again", #eventCalls == 1)
    handle:On("broken_event", function()
        error("event boom")
    end)
    ns.Plugins:Emit("broken_event", {})
    check(
        "plugin event errors are contained and recorded",
        type(ns.Plugins:Get("test.api-v2").lastError) == "string"
            and ns.Plugins:Get("test.api-v2").lastError:find("event boom", 1, true) ~= nil
    )

    local toggleEvents = {}
    handle:On("toggle_event", function(payload)
        toggleEvents[#toggleEvents + 1] = payload.enabled
    end)
    handle:On("plugin_enabled_changed", function(payload)
        toggleEvents[#toggleEvents + 1] = "self:" .. tostring(payload.enabled)
    end)
    local observerHandle = ns.Plugins:Register({
        id = "test.api-v2-observer",
        name = "Observer",
        apiVersion = 2,
    })
    local observed = {}
    observerHandle:On("plugin_enabled_changed", function(payload)
        if payload.pluginId == "test.api-v2" then
            observed[#observed + 1] = payload.enabled
        end
    end)
    observerHandle:On("toggle_event", function(payload)
        observed[#observed + 1] = "toggle:" .. tostring(payload.enabled)
    end)

    check(
        "plugin status lines registration",
        handle:AddStatusLines(function()
            return { "line one", "line two" }
        end) == true
    )
    handle:AddStatusLines(function()
        error("status boom")
    end)
    local statusLines = ns.Plugins:StatusLines()
    local joinedStatus = table.concat(statusLines, "|")
    check(
        "plugin status lines include enabled plugin output and errors",
        joinedStatus:find("API V2: line one", 1, true) ~= nil
            and joinedStatus:find("API V2: line two", 1, true) ~= nil
            and joinedStatus:find("status failed", 1, true) ~= nil,
        joinedStatus
    )

    local conflictOk, conflictErr = handle:ProvideMarketData({})
    check(
        "market provider rejects conflicting plugin provider",
        conflictOk == false and tostring(conflictErr):find("already registered", 1, true) ~= nil,
        conflictErr
    )
    local scanConflictOk, scanConflictErr = handle:ProvideScanner({})
    check(
        "scan provider rejects conflicting plugin provider",
        scanConflictOk == false and tostring(scanConflictErr):find("already registered", 1, true) ~= nil,
        scanConflictErr
    )

    local savedMarket = ns.Market:Provider()
    local savedMarketId = ns.Market:Provider() and "test.auctionator" or nil
    local savedScan = ns.Scan:Provider()
    ns.Market:UnregisterProvider("test.auctionator")
    ns.Scan:UnregisterProvider("test.auctionator")
    local fakeMarket = {
        Available = function()
            return true
        end,
        Price = function()
            return { price = 123 }
        end,
    }
    local fakeScan = {
        Available = function()
            return true
        end,
    }
    local provideOk, provideErr = handle:ProvideMarketData(fakeMarket)
    check("plugin handle provides market data", provideOk == true and provideErr == nil)
    local scanProvideOk, scanProvideErr = handle:ProvideScanner(fakeScan)
    check("plugin handle provides scanner", scanProvideOk == true and scanProvideErr == nil)
    check(
        "plugin provider becomes active when enabled",
        ns.Market:Provider() == fakeMarket and ns.Scan:Available() == true
    )

    ns.Plugins:SetEnabled("test.api-v2", false)
    ns.Plugins:Emit("test_event", { value = 3 })
    local disabledInfo = _G.ActionHouseAPI.GetPlugin("test.api-v2")
    check(
        "disabled plugin gates providers, commands, and events",
        ns.Market:Provider() == nil
            and ns.Scan:Available() == false
            and ns.Plugins:CommandNames()[1] == nil
            and #eventCalls == 1
            and disabledInfo ~= nil
            and disabledInfo.enabled == false
    )
    check(
        "disable event reaches other plugins but is skipped by disabled plugin",
        #toggleEvents == 0 and #observed == 1 and observed[1] == false,
        tostring(#toggleEvents) .. "/" .. tostring(#observed)
    )
    ns.Plugins:SetEnabled("test.api-v2", true)
    handle:On("test_event", function(payload)
        eventCalls[#eventCalls + 1] = payload.value
    end)
    ns.Plugins:Emit("test_event", { value = 4 })
    ns.Plugins:Emit("toggle_event", { enabled = true })
    check(
        "re-enabled plugin restores providers and events",
        ns.Market:Provider() == fakeMarket
            and ns.Scan:Available() == true
            and #eventCalls == 2
            and eventCalls[2] == 4
            and #toggleEvents == 2
            and toggleEvents[1] == "self:true"
            and toggleEvents[2] == true
            and #observed == 3
            and observed[2] == true
            and observed[3] == "toggle:true"
    )

    local apiInfo = _G.ActionHouseAPI.GetPlugin("test.api-v2")
    local listedInfo
    for _, item in ipairs(_G.ActionHouseAPI.GetPlugins()) do
        if item.id == "test.api-v2" then
            listedInfo = item
            break
        end
    end
    check(
        "plugin metadata exposes version, capabilities, commands, and errors",
        apiInfo ~= nil
            and apiInfo.apiVersion == 2
            and apiInfo.version == "1.2.3"
            and apiInfo.commands[1] == "hello"
            and listedInfo ~= nil
            and listedInfo.lastError ~= nil
            and _G.ActionHouseAPI.IsPluginAvailable("test.api-v2") == true
            and _G.ActionHouseAPI.IsPluginAvailable("test.missing") == false
    )

    handle.Unregister()
    observerHandle.Unregister()
    check(
        "unregistering plugin cleans command, provider, events, and status",
        ns.Plugins:Get("test.api-v2") == nil
            and ns.Plugins:FindCommand("hello") == nil
            and ns.Market:Provider() == nil
            and ns.Scan:Available() == false
            and #ns.Plugins:StatusLines() == 0
    )
    if savedMarket and savedMarketId then
        ns.Market:RegisterProvider(savedMarketId, savedMarket)
    end
    if savedScan then
        ns.Scan:RegisterProvider("test.auctionator", savedScan)
    end
    ns.db = oldDB
    ns.UI = oldUI
end

do
    local function readFile(path)
        local handle = assert(io.open(path, "rb"))
        local contents = handle:read("*a")
        handle:close()
        return (contents:gsub("\r", ""))
    end

    local pluginToc = readFile("ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.toc")
    check(
        "cheap upgrades plugin addon requires actionhouse and cheap upgrades",
        pluginToc:find("\n## Dependencies: ActionHouse, CheapUpgrades\n", 1, true) ~= nil
    )
    local actionToc = readFile("ActionHouse.toc")
    check(
        "actionhouse no longer lists the cheap upgrades plugin file",
        actionToc:find("Plugins/CheapUpgrades.lua", 1, true) == nil
    )
    check(
        "actionhouse no longer optionally depends on cheap upgrades",
        actionToc:find("\n## OptionalDeps: CheapUpgrades", 1, true) == nil
    )
    check(
        "actionhouse no longer loads or depends on auctionator integration",
        actionToc:find("\nAuctionator.lua\n", 1, true) == nil
            and actionToc:find("OptionalDeps: Auctionator", 1, true) == nil
            and actionToc:find("\nCore/Market.lua\n", 1, true) ~= nil
    )
    local auctionatorToc = readFile("ActionHouse_Auctionator/ActionHouse_Auctionator.toc")
    check(
        "auctionator plugin addon requires actionhouse and auctionator",
        auctionatorToc:find("\n## Dependencies: ActionHouse, Auctionator\n", 1, true) ~= nil
            and auctionatorToc:find("\n## SavedVariables: ActionHouseAuctionatorDB\n", 1, true) ~= nil
    )

    ns.Market:UnregisterProvider("test.auctionator")
    ns.Scan:UnregisterProvider("test.auctionator")
    check("auctionator fallback prices are unavailable without provider", ns.Market:Price(2770) == nil)
    local added, considered = ns.History:ImportAuctionatorHistory(2770, nil, "Copper Ore")
    check("auctionator history import is a no-op without provider", added == 0 and considered == 0)
    check("auctionator scan is unavailable without provider", ns.Scan:Available() == false)
    local started, startMessage = ns.Scan:Start("incremental")
    check(
        "auctionator scan refuses to start without provider",
        started == false and tostring(startMessage):find("not enabled", 1, true) ~= nil,
        startMessage
    )
    check(
        "auctionator status reports plugin addon disabled without provider",
        ns.Scan:Status():find("not enabled", 1, true) ~= nil,
        ns.Scan:Status()
    )

    local savedActionHouseDB = _G.ActionHouseDB
    local savedAuctionatorDB = _G.ActionHouseAuctionatorDB
    local savedAPI = _G.ActionHouseAPI
    _G.ActionHouseDB = {
        auctionatorPrices = false,
        auctionatorAutoScan = true,
        auctionatorScanInterval = 15,
    }
    _G.ActionHouseAuctionatorDB = nil
    _G.ActionHouseAPI = {
        APIVersion = 1,
        RegisterPlugin = function()
            return { Unregister = function() end }
        end,
        RegisterMarketData = function()
            return true
        end,
        RegisterScanProvider = function()
            return true
        end,
    }
    local pluginNs = {}
    local mainChunk, mainErr = loadfile("ActionHouse_Auctionator/ActionHouse_Auctionator.lua")
    assert(mainChunk, "ActionHouse_Auctionator.lua: " .. tostring(mainErr))
    mainChunk("ActionHouse_Auctionator", pluginNs)
    local migrated = _G.ActionHouseAuctionatorDB or {}
    check(
        "auctionator plugin migrates legacy ActionHouseDB settings",
        migrated.auctionatorPrices == false
            and migrated.auctionatorAutoScan == true
            and migrated.auctionatorScanInterval == 15
            and migrated.migrated == true,
        tostring(migrated.auctionatorPrices) .. "/" .. tostring(migrated.auctionatorAutoScan) .. "/" .. tostring(migrated.auctionatorScanInterval)
    )
    check(
        "auctionator plugin settings defaults fill missing keys",
        migrated.auctionatorPeriodicScan == false
            and migrated.auctionatorScanAfterAction == false
            and migrated.auctionatorLastScanAt == 0
    )
    _G.ActionHouseDB = savedActionHouseDB
    _G.ActionHouseAuctionatorDB = savedAuctionatorDB
    _G.ActionHouseAPI = savedAPI
end

local function RunDealFinderUnitTests()
    local function readFile(path)
        local handle = assert(io.open(path, "rb"))
        local contents = handle:read("*a")
        handle:close()
        return (contents:gsub("\r", ""))
    end

    local toc = readFile("ActionHouse_DealFinder/ActionHouse_DealFinder.toc")
    local mainToc = readFile("ActionHouse.toc")
    local mainVersion = mainToc:match("\n## Version:%s*([^\n]+)")
    check(
        "deal finder toc declares dependency and saved variables",
        toc:find("\n## Dependencies: ActionHouse\n", 1, true) ~= nil
            and toc:find("\n## SavedVariables: ActionHouseDealFinderDB\n", 1, true) ~= nil
    )
    check(
        "deal finder toc version matches actionhouse",
        mainVersion ~= nil and toc:find("\n## Version: " .. mainVersion .. "\n", 1, true) ~= nil,
        tostring(mainVersion)
    )

    local savedDB = _G.ActionHouseDealFinderDB
    local savedAPI = _G.ActionHouseAPI
    _G.ActionHouseDealFinderDB = nil
    local pluginNs = {}
    local dealsChunk, dealsErr = loadfile("ActionHouse_DealFinder/Deals.lua")
    assert(dealsChunk, dealsErr)
    dealsChunk("ActionHouse_DealFinder", pluginNs)
    local disenchantChunk, disenchantErr = loadfile("ActionHouse_DealFinder/Disenchant.lua")
    assert(disenchantChunk, disenchantErr)
    disenchantChunk("ActionHouse_DealFinder", pluginNs)
    local Deals = pluginNs.Deals
    local Disenchant = pluginNs.Disenchant
    local db = Deals:Init()
    check(
        "deal finder initializes settings defaults",
        db.version == 1
            and Deals:GetFlipDiscount() == 30
            and Deals:GetFlipMaxAge() == 7
            and Deals:GetFlipQty() == 20
            and Deals:GetFlipFalling() == false
    )
    check("deal finder rejects discount below minimum", Deals:SetFlipDiscount(4) == false)
    check("deal finder rejects discount above maximum", Deals:SetFlipDiscount(91) == false)
    check("deal finder rejects fractional discount", Deals:SetFlipDiscount(30.5) == false)
    check("deal finder accepts valid discount", Deals:SetFlipDiscount(30) == true and Deals:GetFlipDiscount() == 30)
    check("deal finder rejects bad max age", Deals:SetFlipMaxAge(0) == false and Deals:SetFlipMaxAge(31) == false)
    check("deal finder accepts valid max age", Deals:SetFlipMaxAge(7) == true)
    check("deal finder rejects bad quantity cap", Deals:SetFlipQty(0) == false and Deals:SetFlipQty(1001) == false)
    check("deal finder accepts valid quantity cap", Deals:SetFlipQty(20) == true)
    check("deal finder stores falling setting", Deals:SetFlipFalling(true) == true and Deals:GetFlipFalling() == true)
    Deals:SetFlipFalling(false)

    local function stableSummary(median, current, count, trend)
        return {
            count = count or 5,
            median = median,
            current = current or median,
            trend = trend or "stable",
            slopePct = 0,
            lastQty = 100,
        }
    end
    local universe = {
        {
            name = "Deep Discount",
            itemID = 2770,
            qty = 10,
            quote = { price = 500, qty = 10, source = "buy", age = 0 },
            history = { recent = stableSummary(1000, 1000, 5) },
        },
        {
            name = "Small Discount",
            itemID = 2771,
            quote = { price = 750, qty = 3, source = "history", age = 3600 },
            history = { recent = stableSummary(1000, 1000, 5) },
        },
        {
            name = "Cut Eats Margin",
            itemID = 2772,
            quote = { price = 960, qty = 1, source = "buy", age = 0 },
            history = { recent = stableSummary(1000, 1000, 5) },
        },
        {
            name = "Falling Market",
            itemID = 2773,
            quote = { price = 500, qty = 10, source = "auctionator", age = 60 },
            history = { recent = stableSummary(1000, 900, 6, "falling") },
        },
        {
            name = "Stale Quote",
            itemID = 2774,
            quote = { price = 500, qty = 10, source = "history", age = 8 * 86400 },
            history = { recent = stableSummary(1000, 1000, 5) },
        },
        {
            name = "Thin History",
            itemID = 2775,
            quote = { price = 500, qty = 10, source = "buy", age = 0 },
            history = { recent = stableSummary(1000, 1000, 2) },
        },
        {
            name = "Capped Quantity",
            itemID = 2776,
            quote = { price = 500, qty = 1002, source = "buy", age = 0 },
            history = { recent = stableSummary(1000, 1000, 5) },
        },
        {
            name = "No History",
            itemID = 2777,
            quote = { price = 100, qty = 5, source = "buy", age = 0 },
        },
    }
    local flip = Deals:FlipCandidates(universe, { discount = 30, maxAgeDays = 7, qtyCap = 20 }, function(value)
        return value .. "c"
    end)
    check(
        "deal finder flip requires recent discount quality and positive net",
        #flip == 2 and flip[1].name == "Capped Quantity" and flip[2].name == "Deep Discount"
    )
    local deep
    for _, row in ipairs(flip) do
        if row.name == "Deep Discount" then
            deep = row
        end
    end
    check(
        "deal finder flip uses conservative recent resale after undercut and cut",
        deep
            and deep.buy == 500
            and deep.typical == 1000
            and deep.net == 449
            and deep.profit == 4490
            and deep.qty == 10
            and deep.estimateQty == 10
            and deep.source == "Buy"
    )
    local capped = flip[1]
    check(
        "deal finder flip caps quantity for total estimate",
        capped
            and capped.name == "Capped Quantity"
            and capped.qty == 1002
            and capped.estimateQty == 20
            and capped.profit == 8980
    )
    local lowThreshold = Deals:FlipCandidates(universe, {
        discount = 3,
        maxAgeDays = 7,
        qtyCap = 20,
        allowFalling = true,
    }, nil)
    local small
    for _, row in ipairs(lowThreshold) do
        if row.name == "Small Discount" then
            small = row
        end
    end
    check(
        "deal finder flip rejects falling by default and can allow it",
        #lowThreshold == 4 and small ~= nil
    )
    local excluded = {}
    for _, row in ipairs(lowThreshold) do
        excluded[row.name] = true
    end
    check(
        "deal finder flip excludes stale, thin, no-history, and negative-margin rows",
        not excluded["Cut Eats Margin"]
            and not excluded["Stale Quote"]
            and not excluded["Thin History"]
            and not excluded["No History"]
            and excluded["Falling Market"]
    )
    universe[1].name = "Mutated"
    check("deal finder flip copies source rows", deep.name == "Deep Discount")

    local categoryCases = {
        { itemType = "Trade Goods", classID = 7, expected = "materials" },
        { itemType = "Consumable", classID = 0, expected = "consumables" },
        { itemType = "Recipe", classID = 9, expected = "recipes" },
        { itemType = "Gem", classID = 3, expected = "gems" },
        { itemType = "Armor", classID = 4, expected = "armor" },
        { itemType = "Weapon", classID = 2, expected = "weapons" },
        { itemType = "Container", classID = 1, expected = "containers" },
        { itemType = "Miscellaneous", itemSubType = "Battle Pets", classID = 17, expected = "pets" },
    }
    local categoriesOk = true
    for _, case in ipairs(categoryCases) do
        if Deals:CategoryFor(case) ~= case.expected then
            categoriesOk = false
            break
        end
    end
    check("deal finder classifies item categories", categoriesOk)
    local filterRows = {
        {
            name = "Cheap Ore",
            category = "materials",
            categoryLabel = "Materials",
            source = "Buy",
            sourceType = "buy",
            profit = 25000,
            net = 500,
            buy = 100,
            qty = 50,
            ageDays = 0,
            discount = 40,
            trend = "stable",
        },
        {
            name = "Cheap Potion",
            category = "consumables",
            categoryLabel = "Consumables",
            source = "Auctionator 1d",
            sourceType = "auctionator",
            profit = 5000,
            net = 100,
            buy = 200,
            qty = 50,
            ageDays = 1,
            discount = 20,
            trend = "falling",
        },
    }
    local filtered = Deals:FilterRows(filterRows, "cat=mats src=buy profit>=1g disc>=25 qty>=20 -trend=falling")
    check(
        "deal finder filter supports category, source, aliases, money, and negation",
        #filtered == 1 and filtered[1].name == "Cheap Ore"
    )
    local sourceFiltered = Deals:FilterRows(filterRows, "src=ator profit>=50s")
    check("deal finder filter supports source alias and money suffix", #sourceFiltered == 1 and sourceFiltered[1].name == "Cheap Potion")
    check("deal finder filter keeps non-matches out", #Deals:FilterRows(filterRows, "cat=recipes") == 0)
    Deals:SetFilter("flip", "cat=materials profit>=1g")
    local persistedFilter = Deals:GetFilter("flip")
    check(
        "deal finder persists per-tab structured filter",
        persistedFilter.categories.materials == true
            and persistedFilter.categories.consumables == false
            and persistedFilter.minProfit == 10000
    )
    Deals:ClearFilter("flip")
    check(
        "deal finder clears structured filter to defaults",
        Deals:GetFilter("flip").categories.materials == true
            and Deals:GetFilter("flip").minProfit == 0
    )

    local materialUniverse = {
        {
            name = "Glowing Armor",
            itemID = 2772,
            quality = 3,
            level = 35,
            itemType = "Armor",
            itemSubType = "Mail",
            classID = 4,
            quote = { price = 300, qty = 5, source = "buy", age = 0 },
        },
        {
            name = "Vision Dust",
            itemID = 11137,
            quote = { price = 100, qty = 100, source = "history", age = 3600 },
        },
        {
            name = "Lesser Mystic Essence",
            itemID = 11134,
            quote = { price = 200, qty = 100, source = "history", age = 3600 },
        },
        {
            name = "Cheap Consumable",
            itemID = 2773,
            quality = 1,
            level = 10,
            itemType = "Consumable",
            classID = 0,
            quote = { price = 10, qty = 10, source = "buy", age = 0 },
        },
    }
    local disenchant = Disenchant:Candidates(materialUniverse, { maxAgeDays = 7, qtyCap = 20 }, function(value)
        return value .. "c"
    end, 0)
    check(
        "deal finder disenchant computes conservative minimum material value",
        #disenchant == 1
            and disenchant[1].name == "Glowing Armor"
            and disenchant[1].buy == 300
            and disenchant[1].typical == 380
            and disenchant[1].net == 80
            and disenchant[1].profit == 400
            and disenchant[1].category == "armor"
    )
    check(
        "deal finder disenchant warns when enchanting is missing",
        disenchant[1].marketDetail:find("Enchanting required", 1, true) ~= nil
    )
    local disenchantSkilled = Disenchant:Candidates(materialUniverse, { maxAgeDays = 7, qtyCap = 20 }, nil, 200)
    check(
        "deal finder disenchant handles eligible skill",
        #disenchantSkilled == 1 and not disenchantSkilled[1].marketDetail:find("WARNING", 1, true)
    )
    local missingMaterial = Disenchant:Candidates({
        materialUniverse[1],
        materialUniverse[2],
    }, { maxAgeDays = 7, qtyCap = 20 }, nil, 0)
    check("deal finder disenchant excludes missing material prices", #missingMaterial == 0)

    local vendorUniverse = {
        {
            name = "Vendor A",
            itemID = 1,
            vendorPrice = 700,
            quote = { price = 500, qty = 3, source = "buy", age = 0 },
        },
        {
            name = "Vendor B",
            itemID = 2,
            vendorPrice = 150,
            quote = { price = 100, qty = 10, source = "buy", age = 0 },
        },
        {
            name = "Vendor History",
            itemID = 3,
            vendorPrice = 150,
            quote = { price = 100, qty = 10, source = "history", age = 3600 },
        },
        {
            name = "Vendor Stale",
            itemID = 4,
            vendorPrice = 700,
            quote = { price = 100, qty = 10, source = "history", age = 8 * 86400 },
        },
        {
            name = "No Profit",
            itemID = 5,
            vendorPrice = 200,
            quote = { price = 200, qty = 10, source = "buy", age = 0 },
        },
        {
            name = "No Vendor",
            itemID = 6,
            vendorPrice = 0,
            quote = { price = 100, qty = 10, source = "buy", age = 0 },
        },
    }
    local vendor = Deals:VendorCandidates(vendorUniverse, { maxAgeDays = 7 }, function(value)
        return value .. "c"
    end)
    check(
        "deal finder vendor filters below-vendor rows and sorts by total profit",
        #vendor == 3 and vendor[1].name == "Vendor A" and vendor[2].name == "Vendor B"
    )
    check(
        "deal finder vendor uses vendor price without auction cut",
        vendor[1].buy == 500
            and vendor[1].vendor == 700
            and vendor[1].profitUnit == 200
            and vendor[1].profit == 600
            and vendor[1].source == "Buy"
    )
    local vendorHistory
    for _, row in ipairs(vendor) do
        if row.name == "Vendor History" then
            vendorHistory = row
        end
    end
    check(
        "deal finder vendor uses conservative non-live quantity and source age",
        vendorHistory
            and vendorHistory.qty == 1
            and vendorHistory.profit == 50
            and vendorHistory.source == "History 1h"
    )

    local registered
    local tabs = {}
    local commands = {}
    local statusCallback
    local openedTab
    _G.ActionHouseDealFinderDB = nil
    _G.ActionHouseAPI = {
        APIVersion = 2,
        RegisterPlugin = function(descriptor)
            registered = descriptor
            return {
                AddMainTab = function(_, tab)
                    tabs[tab.id] = tab
                    return true
                end,
                AddCommand = function(_, command)
                    commands[command.name] = command
                    return true
                end,
                AddStatusLines = function(_, callback)
                    statusCallback = callback
                    return true
                end,
            }
        end,
        OpenMainTab = function(id)
            openedTab = id
            return true
        end,
        Notify = function() end,
        RefreshUI = function() end,
    }
    local mainChunk, mainErr = loadfile("ActionHouse_DealFinder/ActionHouse_DealFinder.lua")
    assert(mainChunk, mainErr)
    mainChunk("ActionHouse_DealFinder", pluginNs)
    check(
        "deal finder registers plugin descriptor and setting",
        registered
            and registered.id == "actionhouse.deal-finder"
            and registered.name == "Deal Finder"
            and registered.apiVersion == 2
            and registered.settings.title == "Deal Finder"
            and registered.settings.items[1].id == "flipdiscount"
            and registered.settings.items[1].min == 5
            and registered.settings.items[1].max == 90
            and registered.settings.items[1].step == 5
            and registered.settings.items[2].id == "flipmaxage"
            and registered.settings.items[2].min == 1
            and registered.settings.items[2].max == 30
            and registered.settings.items[3].id == "flipqty"
            and registered.settings.items[3].min == 1
            and registered.settings.items[3].max == 1000
            and registered.settings.items[4].id == "flipfalling"
            and registered.settings.items[4].kind == "switch"
    )
    check(
        "deal finder registers Flip, Vendor, and Disenchant main tabs",
        tabs.flip
            and tabs.vendor
            and tabs.disenchant
            and tabs.flip.name == "Flip"
            and tabs.vendor.name == "Vendor"
            and tabs.disenchant.name == "Disenchant"
            and tabs.flip.defaultSort.field == "profit"
            and tabs.flip.defaultSort.asc == false
    )
    local context = {
        getDealUniverse = function()
            return {
                {
                    name = "Copper Ore",
                    itemID = 2770,
                    quote = { price = 500, qty = 10, source = "buy", age = 0 },
                    history = { recent = stableSummary(1000, 1000, 5) },
                },
                {
                    name = "Vendor Item",
                    itemID = 2771,
                    vendorPrice = 1500,
                    quote = { price = 1000, qty = 5, source = "buy", age = 0 },
                },
                {
                    name = "History Vendor",
                    itemID = 2772,
                    vendorPrice = 1200,
                    quote = { price = 1000, qty = 50, source = "auctionator", age = 120 },
                },
            }
        end,
        getBuyRows = function()
            return {}
        end,
        formatMoney = function(value)
            return value .. "c"
        end,
    }
    local flipRows = tabs.flip.getRows(context)
    local vendorRowsFromTab = tabs.vendor.getRows(context)
    check("deal finder Flip tab produces candidates", #flipRows == 1 and flipRows[1].name == "Copper Ore")
    check(
        "deal finder Vendor tab produces candidates from broad universe",
        #vendorRowsFromTab == 2 and vendorRowsFromTab[1].name == "Vendor Item"
    )
    registered.settings.items[1].set(60)
    check(
        "deal finder setting updates threshold and active tab rows",
        Deals:GetFlipDiscount() == 60 and #tabs.flip.getRows(context) == 0
    )
    registered.settings.items[1].set(30)
    registered.settings.items[2].set(1)
    registered.settings.items[3].set(5)
    registered.settings.items[4].set(true)
    check(
        "deal finder freshness, quantity, and falling settings apply",
        Deals:GetFlipMaxAge() == 1 and Deals:GetFlipQty() == 5 and Deals:GetFlipFalling() == true
    )
    registered.settings.items[2].set(7)
    registered.settings.items[3].set(20)
    registered.settings.items[4].set(false)
    tabs.flip.getRows(context)
    check(
        "deal finder registers flip/vendor/disenchant commands and status",
        commands.flip ~= nil
            and commands.flip.aliases[1] == "flips"
            and commands.vendor ~= nil
            and commands.disenchant ~= nil
            and commands.disenchant.aliases[1] == "de"
            and type(statusCallback) == "function"
    )
    commands.flip.run("")
    commands.vendor.run("")
    commands.disenchant.run("")
    check("deal finder commands open their main tabs", openedTab == "disenchant")
    local status = statusCallback()
    check(
        "deal finder status reports threshold and candidate counts",
        status:find("flip threshold: 30%", 1, true) ~= nil
            and status:find("flip rows: 1", 1, true) ~= nil
            and status:find("vendor rows: 2", 1, true) ~= nil
            and status:find("disenchant rows:", 1, true) ~= nil,
        tostring(status)
    )

    do
        local cacheRevisions = {
            history = 1,
            market = 1,
            marketProvider = "test",
            buyRows = 1,
            itemMeta = 1,
            nowBucket = 1,
        }
        local universeCalls = 0
        local viewCalls = 0
        local cacheUniverse = {
            {
                name = "Copper Ore",
                itemID = 2770,
                itemType = "Trade Goods",
                classID = 7,
                quote = { price = 500, qty = 10, source = "buy", age = 0 },
                history = { recent = stableSummary(1000, 1000, 5) },
            },
            {
                name = "Vendor Item",
                itemID = 2771,
                vendorPrice = 1500,
                quote = { price = 1000, qty = 5, source = "buy", age = 0 },
            },
            {
                name = "Glowing Armor",
                itemID = 99001,
                quality = 3,
                level = 35,
                itemType = "Armor",
                classID = 4,
                quote = { price = 300, qty = 5, source = "buy", age = 0 },
            },
            {
                name = "Vision Dust",
                itemID = 11137,
                quote = { price = 100, qty = 100, source = "history", age = 3600 },
            },
            {
                name = "Lesser Mystic Essence",
                itemID = 11134,
                quote = { price = 200, qty = 100, source = "history", age = 3600 },
            },
        }
        local cacheContext = {
            getDataRevisions = function()
                return {
                    history = cacheRevisions.history,
                    market = cacheRevisions.market,
                    marketProvider = cacheRevisions.marketProvider,
                    buyRows = cacheRevisions.buyRows,
                    itemMeta = cacheRevisions.itemMeta,
                    nowBucket = cacheRevisions.nowBucket,
                }
            end,
            getDealUniverse = function()
                universeCalls = universeCalls + 1
                return cacheUniverse
            end,
            getDealUniverseView = function()
                viewCalls = viewCalls + 1
                return cacheUniverse
            end,
            getBuyRows = function()
                return {}
            end,
            formatMoney = function(value)
                return value .. "c"
            end,
        }
        local firstFlip = tabs.flip.getRows(cacheContext)
        local firstVendor = tabs.vendor.getRows(cacheContext)
        local firstDisenchant = tabs.disenchant.getRows(cacheContext)
        check(
            "deal finder tabs read one shared deal universe view",
            universeCalls == 0 and viewCalls == 3 and #firstFlip == 1 and #firstVendor == 1 and #firstDisenchant == 1
        )
        local cachedAgain = tabs.flip.getRows(cacheContext)
        cachedAgain[1] = { name = "Replacement Row" }
        table.remove(cachedAgain, 1)
        local afterMutation = tabs.flip.getRows(cacheContext)
        check(
            "deal finder cache hit returns an isolated row array and reuses view",
            universeCalls == 0 and viewCalls == 3 and #afterMutation == 1 and afterMutation[1].name == "Copper Ore"
        )
        local beforeFilter = viewCalls
        Deals:SetFilter("flip", "cat=armor")
        check(
            "deal finder filter invalidation refreshes rows through read-only view",
            #tabs.flip.getRows(cacheContext) == 0 and universeCalls == 0 and viewCalls == beforeFilter + 1
        )
        Deals:ClearFilter("flip")
        check(
            "deal finder filter clear refreshes cached candidates",
            #tabs.flip.getRows(cacheContext) == 1 and universeCalls == 0 and viewCalls == beforeFilter + 2
        )
        Deals:SetFlipDiscount(60)
        check(
            "deal finder setting invalidation refreshes rows through read-only view",
            #tabs.flip.getRows(cacheContext) == 0 and universeCalls == 0 and viewCalls == beforeFilter + 3
        )
        Deals:SetFlipDiscount(30)
        local beforeBuyRevision = viewCalls
        cacheRevisions.buyRows = 2
        cacheUniverse[1].quote.price = 450
        local refreshedFlip = tabs.flip.getRows(cacheContext)
        check(
            "deal finder Buy revision invalidates candidate and view caches",
            viewCalls == beforeBuyRevision + 1
                and universeCalls == 0
                and #refreshedFlip == 1
                and refreshedFlip[1].buy == 450
        )
        for _, field in ipairs({ "history", "market", "marketProvider", "itemMeta", "nowBucket" }) do
            local before = viewCalls
            cacheRevisions[field] = "next"
            local rows = tabs.flip.getRows(cacheContext)
            check(
                "deal finder revision invalidates deal rows: " .. field,
                viewCalls == before + 1 and universeCalls == 0 and #rows == 1
            )
        end
        local beforeDisable = viewCalls
        registered.onEnabledChanged(false)
        registered.onEnabledChanged(true)
        local afterReenable = tabs.flip.getRows(cacheContext)
        check(
            "deal finder disable/re-enable clears cached candidates",
            viewCalls == beforeDisable + 1 and universeCalls == 0 and #afterReenable == 1
        )
    end

    _G.ActionHouseDealFinderDB = savedDB
    _G.ActionHouseAPI = savedAPI
end
RunDealFinderUnitTests()

do
    local sourceKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 }
    local rows = {
        { itemID = 2771, itemKey = sourceKey, name = "Test Item", buy = 300000, qty = 4 },
        { itemID = 2772, name = "Copper Claymore", buy = 150000, qty = 1 },
        { name = "Broken Row", buy = 0 },
    }
    local entries, total, validCount = ns.Actions:PlanPluginBuySelection(rows)
    check(
        "plugin buy plan accepts selected item rows and caps total",
        entries ~= nil
            and #entries == 3
            and validCount == 2
            and total == 450000
            and entries[1].quantity == 1
            and entries[1].maxPrice == 300000
            and entries[3].valid == false
    )
    sourceKey.itemLevel = 0
    check(
        "plugin buy plan copies selected item keys",
        entries ~= nil and entries[1].itemKey.itemLevel == 32
    )
    local none, noneErr = ns.Actions:PlanPluginBuySelection({
        { name = "No Price", buy = 0 },
    })
    check(
        "plugin buy plan rejects selections without usable prices",
        none == nil and tostring(noneErr):find("listed buy price", 1, true) ~= nil,
        tostring(noneErr)
    )
end

-- Non-commodity bulk planning: one 4-auction price bucket at 25s.
do
    local auctionNs = {
        Compat = ns.Compat,
        Filters = ns.Filters,
        Money = ns.Money,
        CancelService = ns.CancelService,
        Scan = ns.Scan,
    }
    for _, path in ipairs({
        "Auction/AuctionCommodity.lua",
        "Auction/AuctionOwnCancel.lua",
        "Auction/AuctionPrompts.lua",
        "Auction/AuctionBuyout.lua",
        "Auction/AuctionEvents.lua",
        "Auction/Auction.lua",
    }) do
        local chunk, err = loadfile(path)
        assert(chunk, err)
        chunk("ActionHouse", auctionNs)
    end
    local Auction = auctionNs.Auction
    local itemKey = { itemID = 805, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local sackRow = { view = "item", auctionID = 501, qty = 4, buyout = 2500, status = "active" }
    local otherRow = { view = "item", auctionID = 502, qty = 2, buyout = 3000, status = "active" }
    local auction = setmetatable({
        active = true,
        detail = {
            itemID = 805,
            itemKey = itemKey,
            keyString = "805:0:0:0",
            name = "Large Blue Sack",
            isCommodity = false,
        },
        rows = { sackRow, otherRow },
    }, { __index = Auction })
    local plan, planErr = auction:PlanItemQuantityPurchase(sackRow, 4)
    check("4x sack bucket plan exists", plan ~= nil, planErr)
    if plan then
        eq("4x sack bucket plan quantity", plan.quantity, 4)
        eq("4x sack bucket plan steps", #plan.steps, 4)
        eq("4x sack bucket plan total cost", plan.totalCost, 10000)
        eq("4x sack bucket plan first auction", plan.firstAuctionID, 501)
        eq("4x sack bucket plan restricts price", plan.restrictPrice, true)
        local samePrice = true
        for _, step in ipairs(plan.steps) do
            if step.price ~= 2500 then
                samePrice = false
            end
        end
        check("4x sack bucket plan stays at 25s", samePrice)
    end
    local tooMany, tooManyErr = auction:PlanItemQuantityPurchase(sackRow, 5)
    check(
        "4x sack bucket plan rejects another price bucket quantity",
        tooMany == nil and tostring(tooManyErr):find("Only 4 items", 1, true) ~= nil,
        tooManyErr
    )
end

-- Theme palette data (split from Theme.lua) --------------------------------
do
    local themeNs = {}
    local chunk, err = loadfile("Theme/ThemePalettes.lua")
    assert(chunk, err)
    chunk("ActionHouse", themeNs)
    local palettes = themeNs.ThemePalettes
    eq("theme palettes exported", type(palettes), "table")

    local expectedNames = {
        "midnight",
        "parchment",
        "highcontrast",
        "nord",
        "espresso",
        "catppuccin-mocha",
        "catppuccin-macchiato",
        "catppuccin-frappe",
        "catppuccin-latte",
        "dracula",
        "gruvbox-dark",
        "tokyo-night",
        "rose-pine",
        "stormwind",
        "orgrimmar",
        "moonglade",
        "icecrown",
        "fel",
        "molten-core",
        "flash-bang",
        "sap",
        "literally-me",
        "kenergy",
        "blade-runner-2049",
        "duskwood",
        "ironforge",
        "thunder-bluff",
        "zandalar",
        "elwynn",
        "dalaran",
        "blackrock-spire",
        "ungoro",
        "murloc",
        "hearthstone-inn",
        "kanagawa",
        "everforest",
        "solarized-light",
    }
    local expectedSet = {}
    for _, name in ipairs(expectedNames) do
        expectedSet[name] = true
    end
    local paletteCount = 0
    local unexpected = {}
    for name in pairs(palettes) do
        paletteCount = paletteCount + 1
        if not expectedSet[name] then
            unexpected[#unexpected + 1] = name
        end
    end
    eq("theme palette name count", paletteCount, #expectedNames)
    check("theme palettes have no unexpected names", #unexpected == 0, table.concat(unexpected, ","))
    for _, name in ipairs(expectedNames) do
        check("theme palette present " .. name, palettes[name] ~= nil)
    end

    local expectedSlots = {
        "bg",
        "panelBg",
        "titleBg",
        "statusBg",
        "border",
        "text",
        "dim",
        "selectedText",
        "gold",
        "red",
        "green",
        "purple",
        "blue",
        "blockerBg",
        "tabActiveBg",
        "tabInactiveBg",
        "rowStripe1",
        "rowStripe2",
        "cursorFill",
        "cursorBar",
        "cursorOutline",
        "visualFill",
        "visualBar",
        "progressBg",
        "progressFill",
    }
    local qualityPalettes = 0
    for _, name in ipairs(expectedNames) do
        local palette = palettes[name]
        local missing = {}
        for _, slot in ipairs(expectedSlots) do
            local color = palette and palette[slot]
            if type(color) ~= "table" or type(color[1]) ~= "number" or type(color[2]) ~= "number"
                or type(color[3]) ~= "number" or (color[4] ~= nil and type(color[4]) ~= "number") then
                missing[#missing + 1] = slot
            end
        end
        check("theme palette slots " .. name, #missing == 0, table.concat(missing, ","))
        if palette and palette.quality then
            qualityPalettes = qualityPalettes + 1
            local qualityOk = palette.quality[0] ~= nil
                and palette.quality[7] ~= nil
                and palette.quality[8] == nil
                and palette.quality[-1] == nil
            if qualityOk then
                for index = 0, 7 do
                    local color = palette.quality[index]
                    if type(color) ~= "table" or type(color[1]) ~= "number"
                        or type(color[2]) ~= "number" or type(color[3]) ~= "number" then
                        qualityOk = false
                    end
                end
            end
            check("theme quality normalized 0..7 " .. name, qualityOk)
        end
    end
    eq("theme palettes with quality arrays", qualityPalettes, 16)

    local midnight = palettes.midnight
    eq("midnight bg red", midnight.bg[1], 0.025)
    eq("midnight bg green", midnight.bg[2], 0.025)
    eq("midnight bg blue", midnight.bg[3], 0.03)
    eq("midnight bg alpha", midnight.bg[4], 0.97)
    eq("midnight border red", midnight.border[1], 0.55)
    eq("midnight border green", midnight.border[2], 0.42)
    eq("midnight border blue", midnight.border[3], 0.12)
    eq("midnight cursor bar alpha", midnight.cursorBar[4], 1)

    local parchment = palettes.parchment
    eq("parchment bg red", parchment.bg[1], 0.92)
    eq("parchment bg green", parchment.bg[2], 0.87)
    eq("parchment bg blue", parchment.bg[3], 0.75)

    local mocha = palettes["catppuccin-mocha"]
    eq("catppuccin mocha bg red", mocha.bg[1], 17 / 255)
    eq("catppuccin mocha bg green", mocha.bg[2], 17 / 255)
    eq("catppuccin mocha bg blue", mocha.bg[3], 27 / 255)
    eq("catppuccin mocha bg alpha", mocha.bg[4], 0.97)
    eq("catppuccin mocha border green", mocha.border[2], 71 / 255)

    local rose = palettes["rose-pine"]
    eq("rose-pine quality0 red", rose.quality[0][1], 110 / 255)
    eq("rose-pine quality0 green", rose.quality[0][2], 106 / 255)
    eq("rose-pine quality0 blue", rose.quality[0][3], 134 / 255)
    eq("rose-pine quality7 red", rose.quality[7][1], 235 / 255)
    eq("rose-pine quality7 alpha", rose.quality[7][4], 1)

    local solarized = palettes["solarized-light"]
    eq("solarized light bg red", solarized.bg[1], 253 / 255)
    eq("solarized light bg green", solarized.bg[2], 246 / 255)
    eq("solarized light bg blue", solarized.bg[3], 227 / 255)
    eq("solarized light quality0 green", solarized.quality[0][2], 107 / 255)
end

io.write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
    os.exit(1)
end
