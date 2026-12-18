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

loadModule("Util/Money.lua")
loadModule("Util/Keys.lua")
loadModule("State.lua")
loadModule("History.lua")
loadModule("Demo.lua")
loadModule("Scan.lua")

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

eq("delta percent", Money.Delta(10000, "+10%"), 11000)
eq("delta copper", Money.Delta(10000, "-1c"), 9999)
eq("delta gold", Money.Delta(10000, "+5g"), 60000)
eq("delta absolute", Money.Delta(10000, "2g"), 20000)
eq("delta negative", Money.Delta(100, "-5g"), nil)

eq("key lower", Keys.Normalize("A", false, false, false), "a")
eq("key upper", Keys.Normalize("A", true, false, false), "A")
eq("key ctrl", Keys.Normalize("D", false, true, false), "C-d")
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

local sorted = State.New()
sorted.sort = { field = "name", asc = false }
sorted:SetRows(fixtureRows(3), true)
eq("sorted first", sorted.rows[1].name, "Item 003")
eq("sorted last", sorted.rows[3].name, "Item 001")

local filtered = State.New()
filtered.search = "item 02"
filtered:SetRows(fixtureRows(100), true)
eq("filtered count", filtered:GetRowCount(), 10)

local quality = State.New()
quality.filter = "quality=3"
quality:SetRows(fixtureRows(20), true)
eq("filter quality", quality:GetRowCount(), 4)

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

summary = History:Summarize(2770, commodityKey)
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
            GetAuctionPriceByItemID = function(itemID)
                if itemID == 2770 then
                    return 1450
                end
                return nil
            end,
        },
    },
}
fakeNow = fakeNow + 3600
local scanCount = History:RecordScan()
eq("history scan records tracked item", scanCount, 1)
record = History:GetRecord(2770, commodityKey)
eq("history scan adds sample", #record.samples, 3)
eq("history scan latest price", record.samples[3].market, 1450)
eq("history scan source", record.samples[3].src, "scan")
_G.Auctionator = nil

eq("history clear removes item", History:Clear(2770, commodityKey), true)
eq("history count after clear", History:Count(), 0)
History:Record(2770, { min = 1000, market = 1000, src = "view", name = "Copper Ore" }, { itemKey = commodityKey })
History:Record(2771, { min = 2000, market = 2000, src = "view", name = "Test Item" })
eq("history find by name", History:FindByName("Copper") ~= nil, true)
eq("history clear all", History:ClearAll(), 2)
eq("history count after clear all", History:Count(), 0)
History.clock = nil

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
ns.Compat = {
    IsAuctionHouseOpen = function()
        return ahOpen
    end,
}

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

io.write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
    os.exit(1)
end
