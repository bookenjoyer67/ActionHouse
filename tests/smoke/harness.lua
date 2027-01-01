-- Shared headless WoW Forever UI test harness.
-- Builds the WoW stub environment, loads the addon files, exposes shared
-- state/helpers to ordered test chunks, and returns the shared env table.
local env = {}
local sharedNames = {}
local sharedList = {
    "keyboardFocus",
    "shiftDown",
    "mouseLeftDown",
    "autoPopulatePrice",
    "postItemNeedsConfirmation",
    "sellBatchEnabled",
    "throttleReady",
    "favoriteItemID",
    "favoriteAvailable",
    "favoriteMaxed",
    "keyInfoDelayedFor",
    "newObject",
    "gameTooltip",
    "pendingTimers",
    "flushTimers",
    "currentTime",
    "advanceTime",
    "browseResults",
    "commodityResults",
    "itemResults",
    "ownedResults",
    "bidResults",
    "calls",
    "pendingPostFrame",
    "ns",
    "files",
    "count",
    "check",
    "catcher",
    "keyDown",
    "enterPressed",
    "escapePressed",
    "tabPressed",
    "startCursor",
    "oldTab",
    "rowFrameFor",
    "visualOnlyRow",
    "visualCursorRow",
    "normalCursorRow",
    "oddCursorColor",
    "evenCursorRow",
    "evenCursorColor",
    "rowMouseDown",
    "rowMouseEnter",
    "rowMouseUp",
    "dragRow2",
    "dragRow3",
    "dragRow4",
    "dragUpdate",
    "visualMouseConfirm",
    "itemInfoRow",
    "changedCount",
    "originalChanged",
    "claymoreResult",
    "parsedLink",
    "parsedBad",
    "parsedErr",
    "parsedOpen",
    "openErr",
    "categoryLabelBeforeError",
    "filtersPanel",
    "typeLevel",
    "scaleBeforeWheel",
    "minBeforeWheel",
    "minAfterWheel",
    "uncollectedBefore",
    "cursorWhileEditing",
    "levelBeforeTyping",
    "filterLevelBefore",
    "favoriteName",
    "commodityRowFrame",
    "sellForm",
    "ownSellForm",
    "itemSellForm",
    "singleProgress",
    "offSellForm",
    "savedGetMoney",
    "depositSellForm",
    "noMoneySellForm",
    "savedItemInfo",
    "vendorPrice",
    "vendorPostCount",
    "savedPostItem",
    "openVendorWarningItemForm",
    "vendorForm",
    "warningText",
    "batchForm",
    "batchQuantityField",
    "batchHeader",
    "firstBatchProgress",
    "progressMessageBefore",
    "batchSelectedBefore",
    "secondBatchProgress",
    "multisellProgressState",
    "thirdBatchProgress",
    "reducedForm",
    "reducedStacks",
    "reducedHeader",
    "reducedProgress",
    "reducedMidProgress",
    "cancelForm",
    "partialForm",
    "queuedForm",
    "queuedState",
    "queuedRows",
    "sendingState",
    "multiState",
    "activeOwned",
    "cancelBeforeRightClick",
    "outbidIndex",
    "probeLines",
    "detailTimeRow",
    "buyShiftRow",
    "buyShiftFrame",
    "buyUnlinkedRow",
    "buyoutDetailKey",
    "copyItemResult",
    "detailLabel",
    "savedItemResult",
    "remainingItemResult",
    "setItemResults",
    "openItemDetail",
    "purchaseItemResultsRefresh",
    "bucket",
    "otherBucket",
    "preConfirmOpenCount",
    "savedOpenConfirm",
    "visualLow",
    "visualHigh",
    "ownPool",
    "ownErr",
    "noBuyoutPool",
    "noBuyoutErr",
    "failBucket",
    "throttleBucket",
    "fallbackBucket",
    "previousConfirmSetting",
    "confirmOffBucket",
    "abortBucket",
    "ownedShiftRow",
    "ownedShiftFrame",
    "ownedUnlinkedIndex",
    "cancelRow",
    "cursorBeforeCancel",
    "rowsBeforeCancel",
    "pinCancelRow",
    "pinCursor",
    "expiryCancelRow",
    "tabCancelRow",
    "originalSetColumns",
    "setColumnsCalls",
    "themeNames",
    "roseQuality",
    "NEW_THEME_NAMES",
    "themeLuminance",
    "themeContrast",
    "themeComposite",
    "midnightBg",
    "flashPeak",
    "flashIndex",
    "serialBeforePreview",
    "serialWithGagsOff",
    "nordBg",
    "scanListener",
    "scanFrame",
    "replicateFrame",
    "scanStartOk",
    "cursorBeforeScanKey",
    "queryBeforeScanAction",
    "scanSessionBeforeDismiss",
    "cursorBeforeUnlockedKey",
    "firstBrowseRow",
    "ignoredBefore",
    "oldHasFullBrowse",
    "heapBeforeMark",
    "memLines",
    "snapshotsBeforeAnim",
    "snapshotsWhileStopped",
    "oldChatInfo",
    "oldIsInGuild",
    "oldIsInGroup",
    "oldIsInRaid",
    "oldPrint",
    "updateSends",
    "updatePrefix",
    "updateMessages",
    "updatesBefore",
    "major",
    "minor",
    "patch",
    "newerVersion",
    "RunSettingsAndPluginsTests",
    "RunPromptKeyboardPropagationTests",
    "ctrlDown",
}
for _, name in ipairs(sharedList) do
    sharedNames[name] = true
end
setmetatable(env, {
    __index = function(_, key)
        if sharedNames[key] then
            return rawget(env, key)
        end
        return _G[key]
    end,
    __newindex = function(_, key, value)
        if sharedNames[key] then
            rawset(env, key, value)
        else
            _G[key] = value
        end
    end,
})
setfenv(1, env)

keyboardFocus = nil
shiftDown = false
ctrlDown = false
mouseLeftDown = false
autoPopulatePrice = true
postItemNeedsConfirmation = false
sellBatchEnabled = false
throttleReady = true
favoriteItemID = nil
favoriteAvailable = true
favoriteMaxed = false
keyInfoDelayedFor = nil

newObject = function(kind, name)
    local mouseImplyScripts = {
        OnEnter = true,
        OnLeave = true,
        OnMouseDown = true,
        OnMouseUp = true,
    }
    local obj = {
        __kind = kind,
        __name = name,
        __shown = true,
        __width = 1000,
        __height = 700,
        __text = "",
        __scripts = {},
        __hooks = {},
        __children = {},
        __attributes = {},
        __events = {},
        __level = 10,
        __points = {},
        __font = { path = "Fonts\\FRIZQT__.TTF", size = 12, flags = "" },
    }

    local methods = {
        GetName = function(self)
            return self.__name
        end,
        GetWidth = function(self)
            return self.__width
        end,
        GetHeight = function(self)
            return self.__height
        end,
        SetWidth = function(self, value)
            self.__width = value
        end,
        SetHeight = function(self, value)
            self.__height = value
        end,
        SetSize = function(self, width, height)
            self.__width = width
            self.__height = height
        end,
        Show = function(self)
            self.__shown = true
        end,
        Hide = function(self)
            self.__shown = false
        end,
        SetShown = function(self, shown)
            self.__shown = shown
        end,
        IsShown = function(self)
            return self.__shown
        end,
        IsVisible = function(self)
            return self.__shown
        end,
        SetFrameStrata = function(self, strata)
            self.__strata = strata
        end,
        GetFrameStrata = function(self)
            return rawget(self, "__strata") or "MEDIUM"
        end,
        SetScript = function(self, script, handler)
            self.__scripts[script] = handler
            if handler and mouseImplyScripts[script] then
                self.__mouseEnabled = true
            end
        end,
        GetScript = function(self, script)
            return self.__scripts[script]
        end,
        HookScript = function(self, script, handler)
            self.__hooks[script] = self.__hooks[script] or {}
            table.insert(self.__hooks[script], handler)
            local hooked = rawget(self, "__hookKinds")
            if not hooked then
                hooked = {}
                rawset(self, "__hookKinds", hooked)
            end
            if
                handler
                and mouseImplyScripts[script]
                and rawget(self, "__mouseEnabled") ~= false
                and not self.__scripts[script]
                and not hooked[script]
            then
                self.__mouseEnabled = true
            end
            hooked[script] = true
        end,
        RegisterForClicks = function(self, ...)
            self.__clicks = { ... }
        end,
        EnableMouse = function(self, enabled)
            self.__mouseEnabled = enabled and true or false
        end,
        IsMouseEnabled = function(self)
            return rawget(self, "__mouseEnabled") == true
        end,
        EnableMouseWheel = function(self, enabled)
            self.__mouseWheel = enabled and true or false
        end,
        IsMouseWheelEnabled = function(self)
            return rawget(self, "__mouseWheel") == true
        end,
        SetAttribute = function(self, key, value)
            self.__attributes[key] = value
        end,
        GetAttribute = function(self, key)
            return self.__attributes[key]
        end,
        RegisterEvent = function(self, event)
            self.__events[event] = true
        end,
        UnregisterEvent = function(self, event)
            self.__events[event] = nil
        end,
        CreateFontString = function(_, _, _layer, template)
            local child = newObject("FontString")
            local sizes = {
                ChatFontNormal = 12,
                GameFontHighlight = 12,
                GameFontHighlightSmall = 10,
                GameFontNormal = 12,
                GameFontNormalLarge = 16,
                GameFontNormalSmall = 10,
            }
            child.__font.size = sizes[template] or 12
            return child
        end,
        CreateTexture = function()
            return newObject("Texture")
        end,
        CreateFrame = function()
            return newObject("Frame")
        end,
        GetFrameLevel = function(self)
            return self.__level
        end,
        SetFrameLevel = function(self, level)
            self.__level = level
        end,
        GetPoint = function()
            return "CENTER", nil, "CENTER", 0, 0
        end,
        ClearAllPoints = function(self)
            self.__points = {}
        end,
        SetPoint = function(self, point, a, b, c, d)
            local entry = { point = point }
            if type(a) == "table" then
                entry.relativeTo = a
                entry.relativePoint = b
                entry.x = c
                entry.y = d
            elseif type(a) == "number" then
                entry.relativeTo = self:GetParent()
                entry.relativePoint = point
                entry.x = a
                entry.y = b
            else
                entry.relativeTo = a
                entry.relativePoint = b
            end
            self.__points[#self.__points + 1] = entry
            return self
        end,
        GetSize = function(self)
            return self.__width, self.__height
        end,
        SetScale = function(self, value)
            self.__scale = value
        end,
        GetScale = function(self)
            return rawget(self, "__scale") or 1
        end,
        GetFont = function(self)
            local font = self.__font
            if not font then
                return nil
            end
            return font.path, font.size, font.flags
        end,
        SetFont = function(self, path, size, flags)
            self.__font = { path = path, size = size, flags = flags or "" }
            return true
        end,
        GetChildren = function(self)
            return self.__children or {}
        end,
        GetParent = function()
            return UIParent
        end,
        GetObjectType = function(self)
            return self.__kind
        end,
        SetText = function(self, text)
            self.__text = tostring(text or "")
            self.__cursor = #self.__text
            self.__highlighted = false
        end,
        GetText = function(self)
            return self.__text
        end,
        GetStringWidth = function(self)
            return #self.__text * 6
        end,
        SetTextColor = function(self, r, g, b)
            self.__textColor = { r, g, b }
            return self
        end,
        SetColorTexture = function(self, r, g, b, a)
            self.__color = { r, g, b, a }
            return self
        end,
        SetTexture = function(self, path)
            self.__texture = path
            return self
        end,
        SetCursorPosition = function(self, position)
            self.__cursor = position
        end,
        GetCursorPosition = function(self)
            return self.__cursor or #self.__text
        end,
        HighlightText = function(self)
            self.__highlighted = true
        end,
        SetFocus = function(self)
            keyboardFocus = self
        end,
        ClearFocus = function(self)
            if keyboardFocus == self then
                keyboardFocus = nil
            end
        end,
        HasFocus = function(self)
            return keyboardFocus == self
        end,
        EnableGamePadButton = function(self, enabled)
            self.__gamepadButtonEnabled = enabled and true or false
        end,
        SetPropagateKeyboardInput = function(self, enabled)
            enabled = enabled and true or false
            self.__propagateKeyboardInput = enabled
            local calls = rawget(self, "__propagateKeyboardInputCalls")
            if not calls then
                calls = {}
                rawset(self, "__propagateKeyboardInputCalls", calls)
            end
            calls[#calls + 1] = enabled
        end,
    }

    setmetatable(obj, {
        __index = function(self, key)
            local method = methods[key]
            if method then
                return method
            end
            return function()
                return self
            end
        end,
    })

    return obj
end

UIParent = newObject("Frame", "UIParent")
UIParent.__createdFrames = {}

function CreateFrame(kind, name, parent, template)
    local obj = newObject(kind, name)
    obj.__template = template
    obj.__parent = parent
    if parent and type(parent.GetFrameLevel) == "function" then
        obj.__level = parent:GetFrameLevel() + 1
    end
    if parent and parent.__children then
        parent.__children[#parent.__children + 1] = obj
    end
    local created = UIParent.__createdFrames
    created[#created + 1] = obj
    return obj
end

function hooksecurefunc(target, name, callback)
    if type(target) == "string" then
        return
    end
    if type(target) ~= "table" or type(name) ~= "string" or type(callback) ~= "function" then
        return
    end
    local original = target[name]
    if type(original) ~= "function" then
        return
    end
    local byName = rawget(target, "__secureMethodHooks")
    if not byName then
        byName = {}
        rawset(target, "__secureMethodHooks", byName)
    end
    local hooks = byName[name]
    if not hooks then
        hooks = {}
        byName[name] = hooks
        target[name] = function(self, ...)
            local result = original(self, ...)
            for _, hook in ipairs(hooks) do
                hook(self, ...)
            end
            return result
        end
    end
    hooks[#hooks + 1] = callback
    return target[name]
end

gameTooltip = {
    __shown = false,
    __owner = nil,
    __link = nil,
    __lines = 0,
}
function gameTooltip:SetOwner(owner)
    self.__owner = owner
end
function gameTooltip:SetHyperlink(link)
    self.__link = link
end
function gameTooltip:Show()
    self.__shown = true
end
function gameTooltip:Hide()
    self.__shown = false
end
function gameTooltip:AddLine()
    self.__lines = self.__lines + 1
end
_G.GameTooltip = gameTooltip

gameTooltip.__compare = false
function GameTooltip_ShowCompareItem()
    gameTooltip.__compare = true
end
function GameTooltip_HideShoppingTooltips()
    gameTooltip.__compare = false
end

pendingTimers = {}
flushTimers = function(maxDelay)
    maxDelay = maxDelay or math.huge
    local timers = pendingTimers
    pendingTimers = {}
    local keep = {}
    for _, timer in ipairs(timers) do
        if timer.delay <= maxDelay then
            timer.callback()
        else
            keep[#keep + 1] = timer
        end
    end
    for _, timer in ipairs(keep) do
        pendingTimers[#pendingTimers + 1] = timer
    end
end

C_Timer = {
    After = function(delay, callback)
        pendingTimers[#pendingTimers + 1] = { delay = tonumber(delay) or 0, callback = callback }
    end,
    NewTimer = function(delay, callback)
        pendingTimers[#pendingTimers + 1] = { delay = tonumber(delay) or 0, callback = callback }
        return { Cancel = function() end }
    end,
}

function GetCurrentKeyBoardFocus()
    return keyboardFocus
end

function GetMouseFocus()
    return InputSim and InputSim.pointer or nil
end

function GetBuildInfo()
    return "1.60.1", "71037", "Nov 23 2026", 16001
end

function GetMoney()
    return 1234567
end

function time()
    return os.time()
end

currentTime = os.time()
function GetTime()
    return currentTime
end

advanceTime = function(seconds)
    currentTime = currentTime + seconds
end

function GetRealmName()
    return "TestRealm"
end

function UnitName()
    return "Tester"
end

function UnitGUID()
    return "Player-1"
end

function IsShiftKeyDown()
    return shiftDown
end

function IsMouseButtonDown(button)
    return button == "LeftButton" and mouseLeftDown
end

function IsControlKeyDown()
    return ctrlDown
end

function IsAltKeyDown()
    return false
end

WOW_PROJECT_ID = 42
WOW_PROJECT_CAMELOT = 42
SlashCmdList = {}
DEFAULT_CHAT_FRAME = {
    AddMessage = function() end,
}
ActionHouseDB = {}
ActionHouseCharDB = {}

Enum = {
    AuctionHouseSortOrder = {
        Price = 0,
        Name = 1,
        Buyout = 4,
        TimeRemaining = 5,
    },
    AuctionHouseFilter = {
        None = 0,
        UncollectedOnly = 1,
        UsableOnly = 2,
        CurrentExpansionOnly = 3,
        UpgradesOnly = 4,
        ExactMatch = 5,
        PoorQuality = 6,
        CommonQuality = 7,
        UncommonQuality = 8,
        RareQuality = 9,
        EpicQuality = 10,
        LegendaryQuality = 11,
        ArtifactQuality = 12,
    },
    ItemCommodityStatus = {
        Commodity = 2,
        Item = 1,
        Unknown = 0,
    },
    AuctionHouseNotification = {
        BidPlaced = 0,
        AuctionRemoved = 1,
        AuctionWon = 2,
        AuctionOutbid = 3,
        AuctionSold = 4,
        AuctionExpired = 5,
    },
}

browseResults = {
    {
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        minPrice = 1200,
        totalQuantity = 60,
        containsOwnerItem = false,
    },
    {
        itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        minPrice = 2000,
        totalQuantity = 10,
        containsOwnerItem = false,
    },
}

commodityResults = {
    {
        auctionID = 101,
        quantity = 20,
        unitPrice = 1150,
        timeLeftSeconds = 3600,
        owners = { "Seller A" },
        containsOwnerItem = false,
    },
    {
        auctionID = 102,
        quantity = 40,
        unitPrice = 1200,
        timeLeftSeconds = 7200,
        owners = { "Seller B" },
        containsOwnerItem = false,
    },
}

itemResults = {
    {
        auctionID = 201,
        itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2771",
        quantity = 1,
        bidAmount = 100000,
        buyoutAmount = 300000,
        timeLeft = 2,
        owners = { "Seller C" },
        containsOwnerItem = false,
    },
}

ownedResults = {
    {
        auctionID = 301,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        quantity = 20,
        bidAmount = 1000,
        buyoutAmount = 2000,
        timeLeftSeconds = 3600,
        status = 0,
        bidder = nil,
    },
    {
        auctionID = 302,
        itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2771",
        quantity = 1,
        bidAmount = 100000,
        buyoutAmount = 300000,
        timeLeftSeconds = 0,
        status = 1,
        bidder = "Tester",
    },
}

bidResults = {
    {
        auctionID = 401,
        itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2771",
        timeLeft = 1,
        minBid = 110000,
        bidAmount = 100000,
        buyoutAmount = 300000,
        bidder = "Player-1",
    },
    {
        auctionID = 402,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        timeLeft = 2,
        minBid = 1300,
        bidAmount = 1200,
        buyoutAmount = 2500,
        bidder = "OtherPlayer",
    },
}

calls = {}

pendingPostFrame = function(commodity)
    return {
        CachePendingPost = function(_, location, duration, quantity, bid, buyout)
            calls.cachePendingPost = {
                commodity = commodity,
                location = location,
                duration = duration,
                quantity = quantity,
                bid = bid,
                buyout = buyout,
            }
        end,
    }
end

do
    local auctionHouseFrame = newObject("Frame", "AuctionHouseFrame")
    auctionHouseFrame.__shown = false
    auctionHouseFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    auctionHouseFrame:SetFrameLevel(100)
    auctionHouseFrame.__showCount = 0
    auctionHouseFrame.__hideCount = 0
    local baseShow = auctionHouseFrame.Show
    local baseHide = auctionHouseFrame.Hide
    auctionHouseFrame.Show = function(self)
        baseShow(self)
        self.__showCount = (self.__showCount or 0) + 1
        for _, handler in ipairs((self.__hooks and self.__hooks.OnShow) or {}) do
            handler(self)
        end
        local script = self.__scripts and self.__scripts.OnShow
        if script then
            script(self)
        end
    end
    auctionHouseFrame.Hide = function(self)
        baseHide(self)
        self.__hideCount = (self.__hideCount or 0) + 1
        for _, handler in ipairs((self.__hooks and self.__hooks.OnHide) or {}) do
            handler(self)
        end
        -- Blizzard's AuctionHouseFrameMixin:OnHide closes the live AH session.
        if _G.C_AuctionHouse and type(_G.C_AuctionHouse.CloseAuctionHouse) == "function" then
            _G.C_AuctionHouse.CloseAuctionHouse()
        end
        if InputSim and type(InputSim.dispatchEvent) == "function" then
            InputSim.dispatchEvent("AUCTION_HOUSE_CLOSED")
        end
    end
    auctionHouseFrame.SetShown = function(self, shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end
    auctionHouseFrame:EnableMouse(true)
    auctionHouseFrame:EnableMouseWheel(true)
    local ahButton = CreateFrame("Button", "AuctionHouseFrameButton", auctionHouseFrame)
    ahButton:EnableMouse(true)
    ahButton:EnableMouseWheel(true)
    local ahRow = CreateFrame("Button", "AuctionHouseFrameRow", auctionHouseFrame)
    ahRow:EnableMouse(true)
    ahRow:EnableMouseWheel(false)
    local ahScroll = CreateFrame("ScrollFrame", "AuctionHouseFrameScroll", auctionHouseFrame)
    ahScroll:EnableMouse(true)
    ahScroll:EnableMouseWheel(true)
    local ahScrollChild = CreateFrame("Button", "AuctionHouseFrameScrollChild", ahScroll)
    ahScrollChild:EnableMouse(false)
    ahScrollChild:EnableMouseWheel(true)
    local plainChild = { __name = "AuctionHouseFramePlainChild" }
    auctionHouseFrame.__children[#auctionHouseFrame.__children + 1] = plainChild
    auctionHouseFrame.__testWidgets = {
        button = ahButton,
        row = ahRow,
        scroll = ahScroll,
        scrollChild = ahScrollChild,
        plain = plainChild,
    }
    local staticPopup = CreateFrame("Frame", "StaticPopup", UIParent)
    local staticPopupButton = CreateFrame("Button", "StaticPopup1Button1", staticPopup)
    staticPopupButton:EnableMouse(true)
    staticPopupButton:EnableMouseWheel(true)
    staticPopup.__testButton = staticPopupButton
    _G.StaticPopup = staticPopup
    auctionHouseFrame.CommoditiesSellFrame = pendingPostFrame(true)
    auctionHouseFrame.ItemSellFrame = pendingPostFrame(false)
    _G.AuctionHouseFrame = auctionHouseFrame
end

C_AuctionHouse = {
    IsThrottledMessageSystemReady = function()
        return throttleReady
    end,
    SendBrowseQuery = function(query)
        calls.browse = query
    end,
    GetBrowseResults = function()
        return browseResults
    end,
    HasFullBrowseResults = function()
        return true
    end,
    RequestMoreBrowseResults = function()
        calls.moreBrowse = true
    end,
    GetItemKeyInfo = function(itemKey)
        if keyInfoDelayedFor == itemKey.itemID then
            return nil
        end
        local names = {
            [2770] = "Copper Ore",
            [2771] = "Test Item",
            [2772] = "Copper Claymore",
        }
        return {
            itemID = itemKey.itemID,
            itemName = names[itemKey.itemID] or "Test Item",
            isCommodity = itemKey.itemID == 2770,
        }
    end,
    SendSearchQuery = function(itemKey, sort, split)
        calls.search = { itemKey = itemKey, sort = sort, split = split }
    end,
    ShouldAutoPopulatePrice = function()
        return autoPopulatePrice
    end,
    MakeItemKey = function(itemID, itemLevel, itemSuffix, battlePetSpeciesID)
        return {
            itemID = itemID,
            itemLevel = itemLevel or 0,
            itemSuffix = itemSuffix or 0,
            battlePetSpeciesID = battlePetSpeciesID or 0,
        }
    end,
    GetItemKeyFromItem = function(location)
        return {
            itemID = location.itemID,
            itemLevel = location.itemID == 2771 and 32 or 0,
            itemSuffix = 0,
            battlePetSpeciesID = 0,
        }
    end,
    GetNumCommoditySearchResults = function()
        return #commodityResults
    end,
    GetCommoditySearchResultInfo = function(_, index)
        return commodityResults[index]
    end,
    GetCommoditySearchResultsQuantity = function()
        return 60
    end,
    HasFullCommoditySearchResults = function()
        return true
    end,
    RequestMoreCommoditySearchResults = function()
        calls.moreCommodity = true
    end,
    StartCommoditiesPurchase = function(itemID, quantity)
        calls.startPurchase = { itemID = itemID, quantity = quantity }
    end,
    FavoritesAreAvailable = function()
        return favoriteAvailable
    end,
    HasFavorites = function()
        return favoriteItemID ~= nil
    end,
    HasMaxFavorites = function()
        return favoriteMaxed
    end,
    IsFavoriteItem = function(itemKey)
        return itemKey ~= nil and favoriteItemID == itemKey.itemID
    end,
    SetFavoriteItem = function(itemKey, setFavorite)
        calls.setFavorite = { itemKey = itemKey, setFavorite = setFavorite }
        if setFavorite then
            favoriteItemID = itemKey.itemID
        elseif favoriteItemID == itemKey.itemID then
            favoriteItemID = nil
        end
    end,
    SearchForFavorites = function(sorts)
        calls.searchFavorites = sorts
    end,
    ConfirmCommoditiesPurchase = function(itemID, quantity)
        calls.confirmPurchase = { itemID = itemID, quantity = quantity }
    end,
    CancelCommoditiesPurchase = function()
        calls.cancelPurchase = true
    end,
    PlaceBid = function(auctionID, amount)
        calls.placeBid = { auctionID = auctionID, amount = amount }
        calls.placeBids = calls.placeBids or {}
        calls.placeBids[#calls.placeBids + 1] = { auctionID = auctionID, amount = amount }
    end,
    HasFullItemSearchResults = function()
        return true
    end,
    GetNumItemSearchResults = function()
        return #itemResults
    end,
    GetItemSearchResultInfo = function(_, index)
        return itemResults[index]
    end,
    GetItemCommodityStatus = function(location)
        return location and location.itemID == 2770 and 2 or 1
    end,
    IsSellItemValid = function()
        return true
    end,
    GetAvailablePostCount = function()
        return 20
    end,
    CalculateItemDeposit = function()
        return 1000
    end,
    CalculateCommodityDeposit = function()
        return 500
    end,
    SupportsCopperValues = function()
        return true
    end,
    PostItem = function(location, duration, quantity, bid, buyout)
        calls.postItem = {
            location = location,
            duration = duration,
            quantity = quantity,
            bid = bid,
            buyout = buyout,
        }
        return postItemNeedsConfirmation
    end,
    ConfirmPostItem = function(location, duration, quantity, bid, buyout)
        calls.confirmPostItem = {
            location = location,
            duration = duration,
            quantity = quantity,
            bid = bid,
            buyout = buyout,
        }
    end,
    PostCommodity = function(location, duration, quantity, unitPrice)
        calls.postCommodity = {
            location = location,
            duration = duration,
            quantity = quantity,
            unitPrice = unitPrice,
        }
        calls.postCommodities = calls.postCommodities or {}
        calls.postCommodities[#calls.postCommodities + 1] = calls.postCommodity
        return false
    end,
    QueryOwnedAuctions = function(sorts)
        calls.queryOwned = sorts
        calls.queryOwnedCalls = (calls.queryOwnedCalls or 0) + 1
    end,
    GetNumOwnedAuctions = function()
        return #ownedResults
    end,
    GetOwnedAuctionInfo = function(index)
        calls.ownedInfoCalls = (calls.ownedInfoCalls or 0) + 1
        return ownedResults[index]
    end,
    CanCancelAuction = function()
        calls.canCancelCalls = (calls.canCancelCalls or 0) + 1
        return true
    end,
    GetCancelCost = function()
        calls.cancelCostCalls = (calls.cancelCostCalls or 0) + 1
        return 500
    end,
    CancelAuction = function(auctionID)
        calls.cancelAuction = auctionID
        calls.cancelAuctions = calls.cancelAuctions or {}
        calls.cancelAuctions[#calls.cancelAuctions + 1] = auctionID
    end,
    CancelSell = function()
        calls.cancelSell = true
    end,
    CloseAuctionHouse = function()
        calls.closeAuctionHouse = true
        calls.closeAuctionHouseCount = (calls.closeAuctionHouseCount or 0) + 1
    end,
    QueryBids = function(sorts, auctionIDs)
        if type(auctionIDs) ~= "table" then
            error("bad argument #2 to 'QueryBids' (table expected)", 2)
        end
        calls.queryBids = sorts
        calls.queryBidIDs = auctionIDs
    end,
    GetBids = function()
        return bidResults
    end,
    GetNumBids = function()
        return #bidResults
    end,
    GetBidInfo = function(index)
        return bidResults[index]
    end,
    GetAuctionInfoByID = function(auctionID)
        return { quantity = auctionID == 401 and 1 or 20 }
    end,
}

__securePopups = {}
StaticPopupDialogs = {
    CANCEL_AUCTION = {
        OnAccept = function(_, data)
            if data and data.auctionID then
                C_AuctionHouse.CancelAuction(data.auctionID)
            end
        end,
    },
    BUYOUT_AUCTION = {
        OnAccept = function(popup, data)
            local payload = data or (popup and popup.data)
            if payload and payload.auctionID and payload.buyout then
                C_AuctionHouse.PlaceBid(payload.auctionID, payload.buyout)
            end
            return true
        end,
    },
    BID_AUCTION = {
        OnAccept = function(_, data)
            if data and data.auctionID and data.bid then
                C_AuctionHouse.PlaceBid(data.auctionID, data.bid)
            end
        end,
    },
}
function StaticPopup_OnClick(dialog, index)
    if not dialog then
        return
    end
    if index == 1 then
        local info = StaticPopupDialogs[dialog.which]
        if info and type(info.OnAccept) == "function" then
            info.OnAccept(dialog, dialog.data)
        end
    end
    StaticPopup_Hide(dialog.which)
end
function StaticPopup_Show(which, _arg1, _arg2, data)
    local button = newObject("Button", "StaticPopup1Button1")
    button.__scripts.OnClick = function()
        StaticPopup_OnClick({ which = which, data = data }, 1)
        StaticPopup_Hide(which)
    end
    local popupText = newObject("FontString", "StaticPopup1Text")
    if which == "CANCEL_AUCTION" then
        popupText:SetText("Cancel this auction?")
    elseif which == "BUYOUT_AUCTION" then
        popupText:SetText("Buy this item?")
    elseif which == "BID_AUCTION" then
        popupText:SetText("Place this bid?")
    end
    local dialog = {
        __kind = "Frame",
        __hooks = {},
        __strata = "DIALOG",
        __level = 20,
        __resizeCalls = 1,
        which = which,
        data = data,
        button1 = button,
        Text = popupText,
        Resize = function(self)
            self.__resizeCalls = (self.__resizeCalls or 0) + 1
        end,
        GetName = function()
            return "StaticPopup1"
        end,
        GetFrameStrata = function(self)
            return self.__strata
        end,
        SetFrameStrata = function(self, strata)
            self.__strata = strata
        end,
        GetFrameLevel = function(self)
            return self.__level
        end,
        SetFrameLevel = function(self, level)
            self.__level = level
        end,
    }
    dialog.HookScript = function(self, script, handler)
        self.__hooks[script] = self.__hooks[script] or {}
        table.insert(self.__hooks[script], handler)
    end
    __securePopups[which] = dialog
    return dialog
end

function StaticPopup_Hide(which)
    local dialog = __securePopups[which]
    __securePopups[which] = nil
    if dialog and dialog.__hooks and dialog.__hooks.OnHide then
        for _, handler in ipairs(dialog.__hooks.OnHide) do
            handler(dialog)
        end
    end
end

C_Item = {
    GetItemInfo = function(itemID)
        if itemID == 2770 or itemID == 2771 then
            return (itemID == 2770 and "Copper Ore" or "Test Item"),
                nil,
                1,
                1,
                1,
                "Trade Goods",
                "Metal & Stone",
                20,
                "",
                nil,
                1
        end
        return nil
    end,
    GetItemInfoInstant = function(itemID)
        return itemID, "Trade Goods", "Metal & Stone", "", nil, 7, 7
    end,
    LockItem = function()
        return true
    end,
    UnlockItem = function()
        return true
    end,
    DoesItemExist = function()
        return true
    end,
    GetCurrentItemLevel = function(location)
        return location and location.itemID == 2771 and 32 or 0
    end,
    GetItemQuality = function(location)
        return location and location.itemID == 2771 and 3 or 1
    end,
}

ItemLocation = {
    CreateFromBagAndSlot = function(_, bag, slot)
        return {
            bag = bag,
            slot = slot,
            itemID = (slot == 1 or slot >= 3) and 2770 or 2771,
            IsValid = function()
                return true
            end,
            GetBagAndSlot = function(self)
                return self.bag, self.slot
            end,
        }
    end,
}

C_Container = {
    GetContainerNumSlots = function(bag)
        if bag == 0 then
            return sellBatchEnabled and 4 or 2
        end
        return 0
    end,
    GetContainerItemInfo = function(bag, slot)
        if bag ~= 0 then
            return nil
        end
        if slot == 1 then
            return {
                itemID = 2770,
                stackCount = 20,
                quality = 1,
                hyperlink = "|cffffffff|Hitem:2770::::::::::|h[Copper Ore]|h|r",
                iconFileID = 1,
            }
        elseif slot == 2 then
            return {
                itemID = 2771,
                stackCount = 1,
                quality = 3,
                hyperlink = "|cff0070dd|Hitem:2771::::::::::|h[Test Item]|h|r",
                iconFileID = 2,
            }
        elseif sellBatchEnabled and (slot == 3 or slot == 4) then
            return {
                itemID = 2770,
                stackCount = slot == 3 and 20 or 7,
                quality = 1,
                hyperlink = "|cffffffff|Hitem:2770::::::::::|h[Copper Ore]|h|r",
                iconFileID = 1,
            }
        end
        return nil
    end,
}

ns = {}
function SimulateSecurePopupClick(which)
    which = which or "CANCEL_AUCTION"
    local dialog = __securePopups[which]
    if not dialog then
        return
    end
    if dialog.button1 and dialog.button1.__scripts and dialog.button1.__scripts.OnClick then
        dialog.button1.__scripts.OnClick(dialog.button1)
    end
    if ns and ns.ProtectedActions then
        ns.ProtectedActions:OnStaticPopupClick(dialog, 1)
    end
end

function SimulatePopupCancel(which)
    which = which or "CANCEL_AUCTION"
    local dialog = __securePopups[which]
    if not dialog then
        return
    end
    StaticPopup_Hide(which)
    if ns and ns.ProtectedActions then
        ns.ProtectedActions:OnStaticPopupClick(dialog, 2)
    end
end
files = {
    "Core/Compat.lua",
    "Core/Market.lua",
    "Core/CancelService.lua",
    "Core/ProtectedActions.lua",
    "Core/Throttle.lua",
    "Theme/ThemePalettes.lua",
    "Theme/Theme.lua",
    "Util/Money.lua",
    "Util/Keys.lua",
    "Util/Gamepad.lua",
    "Core/Fonts.lua",
    "Core/State.lua",
    "Core/Settings.lua",
    "Plugins/PluginsRegistry.lua",
    "Plugins/PluginsTabs.lua",
    "Plugins/Plugins.lua",
    "History/HistoryStore.lua",
    "History/HistoryAuctionator.lua",
    "History/History.lua",
    "Core/Value.lua",
    "Core/Targets.lua",
    "Core/Kits.lua",
    "Core/Demo.lua",
    "Tutorial/TutorialLessons.lua",
    "Tutorial/TutorialPresentation.lua",
    "Tutorial/Tutorial.lua",
    "Core/CategoryData.lua",
    "Core/Categories.lua",
    "Core/ItemIndex.lua",
    "Core/Filters.lua",
    "Auction/AuctionCache.lua",
    "Auction/AuctionThrottle.lua",
    "Auction/AuctionQuery.lua",
    "Auction/AuctionRows.lua",
    "Auction/AuctionCommodity.lua",
    "Auction/AuctionOwnCancel.lua",
    "Auction/AuctionPrompts.lua",
    "Auction/AuctionBuyout.lua",
    "Auction/AuctionEvents.lua",
    "Auction/Auction.lua",
    "Sell/SellDuration.lua",
    "Sell/SellPriceModel.lua",
    "Sell/SellPriceEvents.lua",
    "Sell/SellBags.lua",
    "Sell/SellFields.lua",
    "Sell/SellPost.lua",
    "Sell/Sell.lua",
    "Manage/ManageNotices.lua",
    "Manage/ManageMarket.lua",
    "Manage/ManageRows.lua",
    "Manage/ManageCancel.lua",
    "Manage/Manage.lua",
    "Actions/ActionsParse.lua",
    "Actions/ActionsPluginBuy.lua",
    "Actions/ActionsKits.lua",
    "Actions/Actions.lua",
    "Core/Scan.lua",
    "UI/ListCells.lua",
    "UI/ListMouse.lua",
    "UI/ListRow.lua",
    "UI/List.lua",
    "UI/Prompt.lua",
    "UI/Help.lua",
    "UI/CategorySheet.lua",
    "UI/Confirm.lua",
    "UI/SellFormLayout.lua",
    "UI/SellFormInput.lua",
    "UI/SellForm.lua",
    "UI/ThemePicker.lua",
    "UI/History.lua",
    "UI/Board.lua",
    "UI/BoardRender.lua",
    "UI/BoardNavigation.lua",
    "UI/FiltersLayout.lua",
    "UI/FiltersEdit.lua",
    "UI/Filters.lua",
    "UI/SettingsLayout.lua",
    "UI/SettingsEdit.lua",
    "UI/SettingsActions.lua",
    "UI/Settings.lua",
    "UI/PluginManager.lua",
    "UI/Panel.lua",
    "UI/PanelPages.lua",
    "UI/PanelNavigation.lua",
    "UI/Tutorial.lua",
    "UI/TutorialLayout.lua",
    "UI/TutorialViews.lua",
    "UI/ScanUI.lua",
    "UI/KeyFocus.lua",
    "UI/Snapshots.lua",
    "UI/ThemeEffects.lua",
    "UI/UpdateDriver.lua",
    "UI/Panels.lua",
    "UI/Dialogs.lua",
    "UI/TutorialGlue.lua",
    "UI/Detail.lua",
    "UI/BlizzardShield.lua",
    "UI/Protected.lua",
    "UI/Framework.lua",
    "UI/Tabs.lua",
    "UI/Lifecycle.lua",
    "UI/Frame.lua",
    "Core/Keymap.lua",
    "Core/Memory.lua",
    "Core/UpdateCheck.lua",
    "Commands/CommandsCore.lua",
    "Commands/CommandsPlugins.lua",
    "Commands/CommandsBrowse.lua",
    "Commands/CommandsAuction.lua",
    "Commands/CommandsTargets.lua",
    "Commands/CommandsHistory.lua",
    "Commands/CommandsTheme.lua",
    "Commands/Commands.lua",
    "Core/Core.lua",
}

for _, path in ipairs(files) do
    local chunk, err = loadfile(path)
    assert(chunk, path .. ": " .. tostring(err))
    chunk("ActionHouse", ns)
end

do
    local pluginNamespace = {}
    local function loadAddonFile(path)
        local chunk, err = loadfile(path)
        assert(chunk, path .. ": " .. tostring(err))
        chunk("ActionHouse_Auctionator", pluginNamespace)
    end
    loadAddonFile("ActionHouse_Auctionator/Auctionator.lua")
    loadAddonFile("ActionHouse_Auctionator/Scan.lua")
    loadAddonFile("ActionHouse_Auctionator/ActionHouse_Auctionator.lua")
end

ns.db = {
    autoShow = false,
    confirm = "always",
    scrolloff = 3,
    theme = "midnight",
    textScale = 110,
    customThemes = {},
    buyQuantityAtPrice = true,
    themeGags = true,
    history = { cmd = {}, search = {} },
    priceHistory = { version = 1, items = {} },
    tutorial = { version = 1, promptSeen = true, completed = {} },
    ui = {},
}
ns.charDB = {}

count = 0
check = function(name, condition, detail)
    if condition then
        count = count + 1
        return
    end
    error("FAIL " .. name .. (detail and (" - " .. tostring(detail)) or ""), 2)
end


-- Shared test helpers moved ahead of the ordered test chunks.
InputSim = { pointer = nil }
function InputSim.fire(frame, script, ...)
    local handler = frame and frame.__scripts and frame.__scripts[script]
    if handler then
        return handler(frame, ...)
    end
end
function InputSim.hooks(frame, script, ...)
    local hooks = frame and frame.__hooks and frame.__hooks[script]
    if hooks then
        for _, hook in ipairs(hooks) do
            hook(frame, ...)
        end
    end
end
function InputSim.walk(frame, visit)
    local current = frame
    while current and current ~= UIParent do
        visit(current)
        local parent = rawget(current, "__parent")
        if not parent and current.GetParent then
            parent = current:GetParent()
        end
        if parent == current or parent == nil then
            break
        end
        current = parent
    end
end
function InputSim.simulatePointer(frame)
    if InputSim.pointer == frame then
        return
    end
    local previous = InputSim.pointer
    InputSim.pointer = frame
    if previous and previous ~= frame then
        InputSim.fire(previous, "OnLeave")
    end
    if frame then
        InputSim.fire(frame, "OnEnter")
    end
end
function InputSim.simulateMouseDown(frame, button)
    button = button or "LeftButton"
    if InputSim.pointer ~= frame then
        InputSim.simulatePointer(frame)
    end
    local handled = false
    local chain = {}
    InputSim.walk(frame, function(ancestor)
        chain[#chain + 1] = ancestor
    end)
    for _, ancestor in ipairs(chain) do
        if InputSim.fire(ancestor, "OnMouseDown", button) == true then
            handled = true
        end
        InputSim.hooks(ancestor, "OnMouseDown", button)
    end
    return handled
end
function InputSim.simulateMouseUp(frame, button)
    button = button or "LeftButton"
    local handled = false
    local chain = {}
    InputSim.walk(frame, function(ancestor)
        chain[#chain + 1] = ancestor
    end)
    for _, ancestor in ipairs(chain) do
        if InputSim.fire(ancestor, "OnMouseUp", button) == true then
            handled = true
        end
        InputSim.hooks(ancestor, "OnMouseUp", button)
    end
    return handled
end
function InputSim.simulateClick(frame, button)
    button = button or "LeftButton"
    local handled = InputSim.simulateMouseDown(frame, button)
    if InputSim.simulateMouseUp(frame, button) then
        handled = true
    end
    if frame.__scripts and frame.__scripts.OnClick then
        if InputSim.fire(frame, "OnClick", button) == true then
            handled = true
        end
    end
    InputSim.hooks(frame, "OnClick", button)
    return handled
end
function InputSim.simulateWheel(frame, delta)
    if InputSim.pointer ~= frame then
        InputSim.simulatePointer(frame)
    end
    local handled = false
    InputSim.walk(frame, function(ancestor)
        if InputSim.fire(ancestor, "OnMouseWheel", delta) == true then
            handled = true
        end
        InputSim.hooks(ancestor, "OnMouseWheel", delta)
    end)
    return handled
end
function InputSim.hitTest(rootFrames)
    local strataOrder = {
        BACKGROUND = 1,
        LOW = 2,
        MEDIUM = 3,
        HIGH = 4,
        DIALOG = 5,
        FULLSCREEN = 6,
        FULLSCREEN_DIALOG = 7,
        TOOLTIP = 8,
    }
    local frames = {}
    local seen = {}
    local function add(frame)
        if type(frame) ~= "table" or seen[frame] then
            return
        end
        seen[frame] = true
        frames[#frames + 1] = frame
        if type(frame.GetChildren) == "function" then
            local children = frame:GetChildren()
            if type(children) == "table" then
                for _, child in ipairs(children) do
                    if type(child) == "table" and type(child.GetFrameLevel) == "function" then
                        add(child)
                    end
                end
            end
        end
    end
    for _, root in ipairs(rootFrames) do
        add(root)
    end
    local function chainVisible(frame)
        local current = frame
        local visited = {}
        while current and current ~= UIParent and not visited[current] do
            visited[current] = true
            if type(current.IsShown) == "function" and not current:IsShown() then
                return false
            end
            current = rawget(current, "__parent")
        end
        return true
    end
    local function effectiveStrata(frame)
        local current = frame
        local visited = {}
        while type(current) == "table" and not visited[current] do
            visited[current] = true
            local strata = rawget(current, "__strata")
            if strata then
                return strata
            end
            current = rawget(current, "__parent")
        end
        return "MEDIUM"
    end
    local best, bestRank, bestLevel
    for _, frame in ipairs(frames) do
        if frame ~= UIParent
            and chainVisible(frame)
            and type(frame.IsMouseEnabled) == "function"
            and frame:IsMouseEnabled() then
            local strata = effectiveStrata(frame)
            local rank = strataOrder[strata] or 0
            local level = type(frame.GetFrameLevel) == "function" and frame:GetFrameLevel() or 0
            if not best or rank > bestRank or (rank == bestRank and level > bestLevel) then
                best, bestRank, bestLevel = frame, rank, level
            end
        end
    end
    return best
end
function InputSim.dispatchEvent(event, ...)
    local fired = 0
    for _, frame in ipairs(UIParent.__createdFrames) do
        if frame.__events and frame.__events[event] and frame.__scripts and frame.__scripts.OnEvent then
            frame.__scripts.OnEvent(frame, event, ...)
            fired = fired + 1
        end
    end
    return fired
end
function InputSim.pressKey(key)
    catcher.__heldKeys = {}
    keyDown(catcher, key)
end
function InputSim.pressEscape()
    catcher.__heldKeys = {}
    keyDown(catcher, "ESCAPE")
    InputSim.fire(catcher, "OnEscapePressed")
end
function InputSim.simulateGamepadButtonDown(button, frame)
    frame = frame or catcher
    return InputSim.fire(frame, "OnGamePadButtonDown", button)
end
function InputSim.simulateGamepadButtonUp(button, frame)
    frame = frame or catcher
    return InputSim.fire(frame, "OnGamePadButtonUp", button)
end
function InputSim.simulateGamepadButton(button, frame, hold)
    frame = frame or catcher
    local handled = InputSim.simulateGamepadButtonDown(button, frame)
    if hold then
        for _, elapsed in ipairs(hold) do
            InputSim.fire(ns.Gamepad.driver, "OnUpdate", elapsed)
        end
    end
    InputSim.simulateGamepadButtonUp(button, frame)
    return handled
end

rowFrameFor = function(index)
    for _, rowFrame in ipairs(ns.UI.list.rowFrames) do
        if rowFrame.dataIndex == index then
            return rowFrame
        end
    end
end

rowMouseDown = function(index, button)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnMouseDown then
        frame.__scripts.OnMouseDown(frame, button or "LeftButton")
    end
    return frame
end
rowMouseEnter = function(index)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnEnter then
        frame.__scripts.OnEnter(frame)
    end
    return frame
end
rowMouseUp = function(index, button)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnMouseUp then
        frame.__scripts.OnMouseUp(frame, button or "LeftButton")
    end
    return frame
end

typeLevel = function(text)
    local edit = filtersPanel.editorBox
    edit:SetText(text)
    local script = edit:GetScript("OnTextChanged")
    if script then
        script(edit, true)
    end
end

openVendorWarningItemForm = function()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local form = ns.Sell:GetForm()
    ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
    return form
end

copyItemResult = function(result)
    local copy = {}
    for key, value in pairs(result) do
        copy[key] = value
    end
    return copy
end

setItemResults = function(rows)
    for index = #itemResults, 1, -1 do
        itemResults[index] = nil
    end
    for index, row in ipairs(rows or {}) do
        itemResults[index] = row
    end
end

openItemDetail = function(rows)
    setItemResults(rows)
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.UI:PrimaryAction()
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
end

purchaseItemResultsRefresh = function(key)
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key or buyoutDetailKey)
end

themeLuminance = function(color)
    local function channel(value)
        if value <= 0.03928 then
            return value / 12.92
        end
        return ((value + 0.055) / 1.055) ^ 2.4
    end
    return (0.2126 * channel(color[1])) + (0.7152 * channel(color[2])) + (0.0722 * channel(color[3]))
end
themeContrast = function(foreground, background)
    local first, second = themeLuminance(foreground), themeLuminance(background)
    if first < second then
        first, second = second, first
    end
    return (first + 0.05) / (second + 0.05)
end
themeComposite = function(foreground, background)
    local alpha = foreground[4] or 1
    return {
        (foreground[1] * alpha) + (background[1] * (1 - alpha)),
        (foreground[2] * alpha) + (background[2] * (1 - alpha)),
        (foreground[3] * alpha) + (background[3] * (1 - alpha)),
        1,
    }
end

return env
