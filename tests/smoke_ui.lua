local keyboardFocus = nil
local shiftDown = false
ctrlDown = false
local mouseLeftDown = false
local autoPopulatePrice = true
local postItemNeedsConfirmation = false
local sellBatchEnabled = false
local throttleReady = true
local favoriteItemID = nil
local favoriteAvailable = true
local favoriteMaxed = false
local keyInfoDelayedFor = nil

local function newObject(kind, name)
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

local gameTooltip = {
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

local pendingTimers = {}
local function flushTimers(maxDelay)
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

local currentTime = os.time()
function GetTime()
    return currentTime
end

local function advanceTime(seconds)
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

local browseResults = {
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

local commodityResults = {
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

local itemResults = {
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

local ownedResults = {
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

local bidResults = {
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

local calls = {}

local function pendingPostFrame(commodity)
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

local ns = {}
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
local files = {
    "Compat.lua",
    "Market.lua",
    "CancelService.lua",
    "ProtectedActions.lua",
    "Throttle.lua",
    "ThemePalettes.lua",
    "Theme.lua",
    "Util/Money.lua",
    "Util/Keys.lua",
    "Util/Gamepad.lua",
    "Fonts.lua",
    "State.lua",
    "Settings.lua",
    "PluginsRegistry.lua",
    "PluginsTabs.lua",
    "Plugins.lua",
    "HistoryStore.lua",
    "HistoryAuctionator.lua",
    "History.lua",
    "Value.lua",
    "Targets.lua",
    "Kits.lua",
    "Demo.lua",
    "TutorialLessons.lua",
    "TutorialPresentation.lua",
    "Tutorial.lua",
    "Categories.lua",
    "ItemIndex.lua",
    "Filters.lua",
    "AuctionCache.lua",
    "AuctionThrottle.lua",
    "AuctionQuery.lua",
    "AuctionRows.lua",
    "AuctionCommodity.lua",
    "AuctionBuyout.lua",
    "AuctionEvents.lua",
    "Auction.lua",
    "SellPricing.lua",
    "SellBags.lua",
    "SellFields.lua",
    "SellPost.lua",
    "Sell.lua",
    "ManageNotices.lua",
    "ManageMarket.lua",
    "ManageRows.lua",
    "ManageCancel.lua",
    "Manage.lua",
    "ActionsParse.lua",
    "ActionsPluginBuy.lua",
    "ActionsKits.lua",
    "Actions.lua",
    "Scan.lua",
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
    "UI/FiltersLayout.lua",
    "UI/FiltersEdit.lua",
    "UI/Filters.lua",
    "UI/Settings.lua",
    "UI/PluginManager.lua",
    "UI/Panel.lua",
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
    "UI/Frame.lua",
    "Keymap.lua",
    "Memory.lua",
    "UpdateCheck.lua",
    "CommandsCore.lua",
    "CommandsPlugins.lua",
    "CommandsBrowse.lua",
    "CommandsAuction.lua",
    "CommandsTargets.lua",
    "CommandsHistory.lua",
    "CommandsTheme.lua",
    "Commands.lua",
    "Core.lua",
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

local count = 0
local function check(name, condition, detail)
    if condition then
        count = count + 1
        return
    end
    error("FAIL " .. name .. (detail and (" - " .. tostring(detail)) or ""), 2)
end

ns.UI:Init()
check("frame created", ns.UI.frame ~= nil)
check("state created", ns.UI.state ~= nil)
ns.UI:ShowDemo("buy")
flushTimers()
check("demo shown", ns.UI:IsShown())
check("demo rows", ns.UI.state:GetRowCount() > 10, ns.UI.state:GetRowCount())
check("focus captured", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
check("saved text scale applied", ns.UI.titleBar.title.__font.size == 23, ns.UI.titleBar.title.__font.size)
ns.UI:SetTextScale(100)
check(
    "text scale reset leaves window scale",
    ns.UI.frame:GetScale() == 1 and ns.UI.titleBar.title.__font.size == 21,
    tostring(ns.UI.frame:GetScale()) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
check(
    "100% is the rebased old 130% baseline",
    ns.UI.titleBar.title.__font.size == 21
        and ns.UI.prompt.edit.__font.size == 16
        and ns.UI.list.rowFrames[1].texts[1].__font.size == 13
        and math.abs(ns.UI.list.rowFrames[1]:GetHeight() - (18 * 1.3)) < 0.01
        and math.abs(ns.UI.help.lines[1]:GetHeight() - (16 * 1.3)) < 0.01
        and math.abs(ns.UI.confirm.text:GetHeight() - (48 * 1.3)) < 0.01,
    tostring(ns.UI.titleBar.title.__font.size)
        .. "/"
        .. tostring(ns.UI.list.rowFrames[1]:GetHeight())
        .. "/"
        .. tostring(ns.UI.help.lines[1]:GetHeight())
)
check("rows rendered", #ns.UI.list.rowFrames > 0, #ns.UI.list.rowFrames)

do
    local expectedWidth = ns.Fonts:Scale(56)
    local expectedHeight = ns.Fonts:Scale(18)
    local compact = true
    local detail = ""
    for _, tab in ipairs(ns.UI:GetTabs()) do
        local button = ns.UI.tabButtons[tab]
        if
            not button
            or math.abs(button:GetWidth() - expectedWidth) > 0.01
            or math.abs(button:GetHeight() - expectedHeight) > 0.01
        then
            compact = false
            detail = tostring(tab)
                .. ":"
                .. tostring(button and button:GetWidth())
                .. "x"
                .. tostring(button and button:GetHeight())
            break
        end
    end
    check(
        "main tabs use compact Results/Filters dimensions by default",
        compact
            and ns.UI.tabButtons.buy.text.__font.size == ns.UI.searchBar.resultsTab.text.__font.size,
        detail
    )
end

do
    local renderProbe = {
        row = ns.UI.list.rowFrames[1],
        nameSetCalls = 0,
        colorCalls = 0,
        bgCalls = 0,
        cursorCalls = 0,
    }
    renderProbe.name = renderProbe.row.texts[2]
    renderProbe.bg = renderProbe.row.bg
    renderProbe.cursor = renderProbe.row.cursorBar
    renderProbe.data = ns.UI.state.rows[ns.UI.state.top]
    renderProbe.savedName = renderProbe.data.name
    renderProbe.originalSetText = renderProbe.name.SetText
    renderProbe.originalSetColor = renderProbe.name.SetTextColor
    renderProbe.originalBgColor = renderProbe.bg.SetColorTexture
    renderProbe.originalCursorColor = renderProbe.cursor.SetColorTexture
    renderProbe.name.SetText = function(self, value)
        renderProbe.nameSetCalls = renderProbe.nameSetCalls + 1
        return renderProbe.originalSetText(self, value)
    end
    renderProbe.name.SetTextColor = function(self, r, g, b)
        renderProbe.colorCalls = renderProbe.colorCalls + 1
        return renderProbe.originalSetColor(self, r, g, b)
    end
    renderProbe.bg.SetColorTexture = function(self, r, g, b, a)
        renderProbe.bgCalls = renderProbe.bgCalls + 1
        return renderProbe.originalBgColor(self, r, g, b, a)
    end
    renderProbe.cursor.SetColorTexture = function(self, r, g, b, a)
        renderProbe.cursorCalls = renderProbe.cursorCalls + 1
        return renderProbe.originalCursorColor(self, r, g, b, a)
    end
    ns.UI.list:Refresh()
    check(
        "unchanged row refresh skips text and color calls",
        renderProbe.nameSetCalls == 0
            and renderProbe.colorCalls == 0
            and renderProbe.bgCalls == 0
            and renderProbe.cursorCalls == 0,
        renderProbe.nameSetCalls
            .. "/"
            .. renderProbe.colorCalls
            .. "/"
            .. renderProbe.bgCalls
            .. "/"
            .. renderProbe.cursorCalls
    )
    renderProbe.data.name = "Optimization probe"
    ns.UI.list:Refresh()
    check(
        "changed row data still redraws cached text",
        renderProbe.nameSetCalls == 1 and renderProbe.name:GetText():find("Optimization probe", 1, true) ~= nil,
        renderProbe.nameSetCalls .. "/" .. tostring(renderProbe.name:GetText())
    )
    renderProbe.data.name = renderProbe.savedName
    renderProbe.name.SetText = nil
    renderProbe.name.SetTextColor = nil
    renderProbe.bg.SetColorTexture = nil
    renderProbe.cursor.SetColorTexture = nil
    ns.UI.list:Refresh()

    renderProbe.statusText = ns.UI.statusBar.left
    renderProbe.messageText = ns.UI.message
    renderProbe.detailText = ns.UI.detail
    renderProbe.originalStatusSetText = renderProbe.statusText.SetText
    renderProbe.originalMessageSetText = renderProbe.messageText.SetText
    renderProbe.originalDetailSetText = renderProbe.detailText.SetText
    renderProbe.statusCalls = 0
    renderProbe.messageCalls = 0
    renderProbe.detailCalls = 0
    renderProbe.statusText.SetText = function(self, value)
        renderProbe.statusCalls = renderProbe.statusCalls + 1
        return renderProbe.originalStatusSetText(self, value)
    end
    renderProbe.messageText.SetText = function(self, value)
        renderProbe.messageCalls = renderProbe.messageCalls + 1
        return renderProbe.originalMessageSetText(self, value)
    end
    renderProbe.detailText.SetText = function(self, value)
        renderProbe.detailCalls = renderProbe.detailCalls + 1
        return renderProbe.originalDetailSetText(self, value)
    end
    ns.UI:UpdateStatus()
    ns.UI:RefreshDetails()
    check(
        "unchanged status and detail skip text calls",
        renderProbe.statusCalls == 0 and renderProbe.messageCalls == 0 and renderProbe.detailCalls == 0,
        renderProbe.statusCalls .. "/" .. renderProbe.messageCalls .. "/" .. renderProbe.detailCalls
    )
    renderProbe.savedMessage = ns.UI.messageText
    renderProbe.savedMessageError = ns.UI.messageIsError
    ns.UI.messageText = "Optimization status probe"
    ns.UI:UpdateStatus()
    check(
        "changed status message still redraws",
        renderProbe.messageCalls == 1 and renderProbe.messageText:GetText() == "Optimization status probe",
        renderProbe.messageCalls .. "/" .. tostring(renderProbe.messageText:GetText())
    )
    ns.UI.messageText = renderProbe.savedMessage
    ns.UI.messageIsError = renderProbe.savedMessageError
    renderProbe.statusText.SetText = nil
    renderProbe.messageText.SetText = nil
    renderProbe.detailText.SetText = nil
    ns.UI:UpdateStatus()
end
;(function()
    local targetRow = ns.UI.list.rowFrames[1]
    local savedItemIcon = ns.ItemIcon
    local calls = 0
    local function resetIcons()
        for _, row in ipairs(ns.UI.list.rowFrames) do
            local render = rawget(row, "render")
            if render then
                render.icon = nil
                render.iconID = nil
                render.iconLink = nil
                render.iconProvided = nil
            end
            row.icon:Hide()
        end
    end
    resetIcons()
    ns.ItemIcon = function()
        calls = calls + 1
        if calls == 1 then
            return nil
        end
        return "icon-retry"
    end
    ns.UI.list:Refresh()
    local firstHidden = not targetRow.icon:IsShown()
    ns.UI.list:Refresh()
    local retried = targetRow.icon:IsShown() and targetRow.render.icon == "icon-retry" and calls >= 2
    ns.ItemIcon = savedItemIcon
    resetIcons()
    ns.UI.list:Refresh()
    check("list retries unresolved icons", firstHidden and retried, tostring(calls))
end)()
;(function()
    local savedPrice = ns.Market.Price
    local savedLabel = ns.Market.Label
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedDemo = ns.UI.state.demo
    local calls = 0
    ns.Market.Price = function()
        calls = calls + 1
        if calls >= 2 then
            return { price = 123, age = 0, source = "Auctionator" }
        end
        return nil
    end
    ns.Market.Label = function()
        return "labelled"
    end
    local probeRow = {
        view = "browse",
        itemID = 424242,
        itemKey = { itemID = 424242 },
        name = "Detail Cache Probe",
    }
    ns.UI.state.rows = { probeRow }
    ns.UI.state.cursor = 1
    ns.UI.state.top = 1
    ns.UI.state.demo = false
    ns.UI.detailText = nil
    ns.UI.detailMemo = nil
    ns.UI:RefreshDetails()
    local firstDetail = ns.UI.detailText or ""
    probeRow.itemLink = "item:424242"
    ns.UI:RefreshDetails()
    local retriedDetail = ns.UI.detailText or ""
    ns.UI.state.rows = {}
    ns.UI:RefreshDetails()
    local noRowsText = ns.UI.detailText or ""
    ns.UI.state.rows = { probeRow }
    ns.UI:RefreshDetails()
    local restoredDetail = ns.UI.detailText or ""
    ns.Market.Price = savedPrice
    ns.Market.Label = savedLabel
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.demo = savedDemo
    ns.UI.detailText = nil
    ns.UI.detailMemo = nil
    ns.UI:RefreshDetails()
    check(
        "detail auctionator label invalidates when row link resolves",
        calls >= 2 and firstDetail:find("labelled", 1, true) == nil and retriedDetail:find("labelled", 1, true) ~= nil,
        tostring(calls) .. "/" .. retriedDetail
    )
    check(
        "detail memo clears no-rows state on restored selection",
        noRowsText == "No rows." and restoredDetail:find("Detail Cache Probe", 1, true) ~= nil,
        noRowsText .. "/" .. restoredDetail
    )
end)()

check(
    "demo detail shows history summary",
    type(ns.UI.detail:GetText()) == "string" and ns.UI.detail:GetText():find("hist ", 1, true) ~= nil,
    ns.UI.detail:GetText()
)
;(function()
    local auction = ns.Auction
    local saved = {
        favoritesQuery = auction.favoritesQuery,
        category = auction.category,
        exactSearch = auction.exactSearch,
        queryText = auction.queryText,
        queryRaw = auction.queryRaw,
        mode = auction.mode,
        detail = auction.detail,
        rows = auction.rows,
        pending = auction.pending,
        maxQuantity = auction.maxQuantity,
        sortField = auction.sortField,
        sortAsc = auction.sortAsc,
        filters = auction.filters,
    }
    auction.favoritesQuery = false
    auction.category = nil
    auction.exactSearch = false
    auction.queryText = "alpha"
    auction.queryRaw = "alpha"
    auction.mode = "browse"
    auction.detail = nil
    local queryLabel = auction:GetQueryLabel()
    local queryCached = auction:GetQueryLabel()
    auction.queryText = "beta"
    auction.queryRaw = "beta"
    local queryChanged = auction:GetQueryLabel()

    auction.sortField = "price"
    auction.sortAsc = true
    local sortLabel = auction:GetSortLabel()
    auction.sortAsc = false
    local sortChanged = auction:GetSortLabel()

    auction.rows = {}
    auction.pending = nil
    auction.maxQuantity = nil
    local resultLabel = auction:GetResultLabel()
    auction.rows = { {}, {} }
    local resultChanged = auction:GetResultLabel()
    auction.pending = "browse"
    local pendingChanged = auction:GetResultLabel()

    auction.filters = { minLevel = 5 }
    local filterLabel = auction:GetFilterSummary()
    auction.filters = { minLevel = 10 }
    local filterChanged = auction:GetFilterSummary()

    auction.favoritesQuery = saved.favoritesQuery
    auction.category = saved.category
    auction.exactSearch = saved.exactSearch
    auction.queryText = saved.queryText
    auction.queryRaw = saved.queryRaw
    auction.mode = saved.mode
    auction.detail = saved.detail
    auction.rows = saved.rows
    auction.pending = saved.pending
    auction.maxQuantity = saved.maxQuantity
    auction.sortField = saved.sortField
    auction.sortAsc = saved.sortAsc
    auction.filters = saved.filters
    check(
        "auction label caches invalidate on input changes",
        queryLabel == "/alpha"
            and queryCached == queryLabel
            and queryChanged == "/beta"
            and sortLabel == "price asc"
            and sortChanged == "price desc"
            and resultLabel == "0 rows"
            and resultChanged == "2 rows"
            and pendingChanged == "2 rows  loading"
            and filterLabel ~= filterChanged,
        tostring(queryLabel)
            .. "/"
            .. tostring(queryChanged)
            .. "/"
            .. tostring(sortChanged)
            .. "/"
            .. tostring(pendingChanged)
    )
end)()

local catcher = ns.UI.catcher
local keyDown = catcher.__scripts.OnKeyDown
local enterPressed = catcher.__scripts.OnEnterPressed
local escapePressed = catcher.__scripts.OnEscapePressed
local tabPressed = catcher.__scripts.OnTabPressed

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

shiftDown = true
keyDown(catcher, "=")
shiftDown = false
check(
    "legacy plus key no longer zooms",
    ns.db.textScale == 100 and ns.UI.messageText == "Unknown key: +  (press ? for help)",
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText)
)
keyDown(catcher, "-")
check(
    "legacy minus key no longer zooms",
    ns.db.textScale == 100 and ns.UI.messageText == "Unknown key: -  (press ? for help)",
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText)
)
ns.UI:SetTextScale(100)
ctrlDown = true
keyDown(catcher, "=")
check(
    "ctrl equals zooms in and saves setting",
    ns.db.textScale == 105 and ns.UI.messageText == "Text size: 105%" and ns.UI.titleBar.title.__font.size == 22,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
check("text scaling leaves window size alone", ns.UI.frame:GetScale() == 1, ns.UI.frame:GetScale())
shiftDown = true
keyDown(catcher, "=")
shiftDown = false
check("ctrl shift equals zooms in", ns.db.textScale == 110, ns.db.textScale)
keyDown(catcher, "-")
check("ctrl minus zooms out", ns.db.textScale == 105, ns.db.textScale)
shiftDown = true
keyDown(catcher, "-")
shiftDown = false
check("ctrl shift minus zooms out", ns.db.textScale == 100, ns.db.textScale)
do
    local cursorBefore = ns.UI.state.cursor
    ctrlDown = true
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, 1)
    check(
        "ctrl wheel zooms in on the main list",
        ns.db.textScale == 105 and ns.UI.state.cursor == cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor) .. "/" .. tostring(cursorBefore)
    )
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, -1)
    check(
        "ctrl wheel zooms out on the main list",
        ns.db.textScale == 100 and ns.UI.state.cursor == cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor)
    )
    ctrlDown = false
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, -1)
    check(
        "plain wheel still scrolls the main list",
        ns.db.textScale == 100 and ns.UI.state.cursor ~= cursorBefore,
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.cursor) .. "/" .. tostring(cursorBefore)
    )
    ns.UI.state:SetCursor(cursorBefore)
    ns.UI:Refresh()
end
ctrlDown = true
ns.UI:SetTextScale(50)
keyDown(catcher, "-")
check("text scale clamps at minimum", ns.db.textScale == 50, ns.db.textScale)
ns.UI:SetTextScale(200)
keyDown(catcher, "=")
check(
    "text scale clamps at maximum with feedback",
    ns.db.textScale == 200 and ns.UI.messageText == "Text size: 200%" and ns.UI.titleBar.title.__font.size == 42,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.messageText) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
ns.UI:SetTextScale(196)
keyDown(catcher, "=")
check("off-step scale clamps up to maximum", ns.db.textScale == 200, ns.db.textScale)
ns.UI:SetTextScale(52)
keyDown(catcher, "-")
check("off-step scale clamps down to minimum", ns.db.textScale == 50, ns.db.textScale)
ctrlDown = false
ns.UI:SetTextScale(100)
do
    ns.UI:SetTextScale(200)
    local scaledWidth = ns.UI.tabButtons.buy:GetWidth()
    local scaledHeight = ns.UI.tabButtons.buy:GetHeight()
    check(
        "main tabs scale compactly with text size",
        math.abs(scaledWidth - ns.Fonts:Scale(56)) < 0.01
            and math.abs(scaledHeight - ns.Fonts:Scale(18)) < 0.01,
        tostring(scaledWidth) .. "x" .. tostring(scaledHeight)
    )
    ns.UI:SetTextScale(100)
    check(
        "main tabs restore compact dimensions at 100% text size",
        math.abs(ns.UI.tabButtons.buy:GetWidth() - ns.Fonts:Scale(56)) < 0.01
            and math.abs(ns.UI.tabButtons.buy:GetHeight() - ns.Fonts:Scale(18)) < 0.01
    )
end
ns.UI:ShowHelp()
ctrlDown = true
keyDown(catcher, "=")
ctrlDown = false
check(
    "ctrl zoom works while help is open",
    ns.UI.state.mode == "HELP" and ns.UI.help:IsShown() and ns.db.textScale == 105,
    tostring(ns.UI.state.mode) .. "/" .. tostring(ns.db.textScale)
)
keyDown(catcher, "q")
check("help closes after zoom", ns.UI.state.mode ~= "HELP" and not ns.UI.help:IsShown(), ns.UI.state.mode)
ns.UI:SetTextScale(100)
ns.Commands:Run("set text=110")
check(
    "set text command",
    ns.db.textScale == 110 and ns.UI.titleBar.title.__font.size == 23 and ns.UI.prompt.edit.__font.size == 17,
    tostring(ns.db.textScale)
        .. "/"
        .. tostring(ns.UI.titleBar.title.__font.size)
        .. "/"
        .. tostring(ns.UI.prompt.edit.__font.size)
)
check(
    "dynamic row fonts scale too",
    ns.UI.list.rowFrames[1].texts[1].__font.size == 14,
    ns.UI.list.rowFrames[1].texts[1].__font.size
)
ns.Commands:Run("set text=200")
check(
    "set text accepts expanded maximum",
    ns.db.textScale == 200 and ns.UI.titleBar.title.__font.size == 42,
    tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.titleBar.title.__font.size)
)
ns.Commands:Run("set text=205")
check(
    "set text rejects above expanded range",
    ns.UI.messageText == "text must be 50-200." and ns.db.textScale == 200,
    ns.UI.messageText .. "/" .. tostring(ns.db.textScale)
)
ns.Commands:Run("set text=50")
check(
    "set text accepts expanded minimum",
    ns.db.textScale == 50,
    tostring(ns.db.textScale)
)
ns.Commands:Run("set text=45")
check(
    "set text rejects below expanded range",
    ns.UI.messageText == "text must be 50-200." and ns.db.textScale == 50,
    ns.UI.messageText .. "/" .. tostring(ns.db.textScale)
)
ns.UI:SetTextScale(100)
check(
    "text scale reset restores base sizes",
    ns.db.textScale == 100
        and ns.UI.titleBar.title.__font.size == 21
        and ns.UI.prompt.edit.__font.size == 16
        and ns.UI.list.rowFrames[1].texts[1].__font.size == 13
)
check(
    "layout resets with text scale",
    math.abs(ns.UI.list.rowFrames[1]:GetHeight() - (18 * 1.3)) < 0.01
        and math.abs(ns.UI.confirm.text:GetHeight() - (48 * 1.3)) < 0.01
        and math.abs(ns.UI.sellForm.progressRows[1]:GetHeight() - (15 * 1.3)) < 0.01
)
do
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    UIParent.__width = 760
    UIParent.__height = 520
    ns.UI:SetTextScale(200)
    local maxWidth = 760 - ns.Fonts:Scale(20) + 0.01
    local maxHeight = 520 - ns.Fonts:Scale(20) + 0.01
    check(
        "max zoom panels fit a narrow parent",
        ns.UI.confirm.frame:GetWidth() <= maxWidth
            and ns.UI.sellForm.frame:GetWidth() <= maxWidth
            and ns.UI.sellForm.frame:GetHeight() <= maxHeight
            and ns.UI.themePicker.frame:GetWidth() <= maxWidth
            and ns.UI.themePicker.frame:GetHeight() <= maxHeight
            and ns.UI.historyPanel.frame:GetWidth() <= maxWidth
            and ns.UI.historyPanel.frame:GetHeight() <= maxHeight
            and ns.UI.tutorialPanel.hubFrame:GetWidth() <= maxWidth
            and ns.UI.tutorialPanel.hubFrame:GetHeight() <= maxHeight,
        tostring(ns.UI.sellForm.frame:GetWidth())
            .. "x"
            .. tostring(ns.UI.sellForm.frame:GetHeight())
            .. "/"
            .. tostring(ns.UI.themePicker.frame:GetHeight())
    )
    check(
        "max zoom theme picker reduces visible rows",
        ns.UI.themePicker.visibleRows >= 1 and ns.UI.themePicker.visibleRows < 10,
        ns.UI.themePicker.visibleRows
    )
    check(
        "max zoom sell form enables scrolling",
        (ns.UI.sellForm.maxScroll or 0) > 0,
        ns.UI.sellForm.maxScroll
    )
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
end
do
    local region = {
        SetFont = function(self, path, size, flags)
            self.path = path
            self.size = size
            self.flags = flags
        end,
        GetFontObject = function()
            return {
                GetFont = function()
                    return "Fonts\\FRIZQT__.TTF", 10, ""
                end,
            }
        end,
    }
    ns.Fonts:Attach(region)
    check("font object fallback scales text", region.size == 13, region.size)
end

local startCursor = ns.UI.state.cursor
keyDown(catcher, "J")
check("catcher j moves", ns.UI.state.cursor == startCursor + 1, ns.UI.state.cursor)
shiftDown = true
keyDown(catcher, "G")
shiftDown = false
check("catcher G goes to end", ns.UI.state.cursor == ns.UI.state:GetRowCount())

local oldTab = ns.UI.state.tab
tabPressed(catcher)
check("catcher tab switches", ns.UI.state.tab ~= oldTab, ns.UI.state.tab)
ns.UI:SetTab("buy")

ns.UI.state:SetCursor(3)
keyDown(catcher, "S")
check("catcher s moves down", ns.UI.state.cursor == 4, ns.UI.state.cursor)
keyDown(catcher, "2")
keyDown(catcher, "S")
check("catcher s supports counts", ns.UI.state.cursor == 6, ns.UI.state.cursor)
keyDown(catcher, "W")
check("catcher w moves up", ns.UI.state.cursor == 5, ns.UI.state.cursor)
keyDown(catcher, "2")
keyDown(catcher, "W")
check("catcher w supports counts", ns.UI.state.cursor == 3, ns.UI.state.cursor)
ns.UI.state:SetCursor(1)

ns.UI:SetTab("buy")
keyDown(catcher, "D")
check("catcher d switches to next tab", ns.UI.state.tab == "sell", ns.UI.state.tab)
keyDown(catcher, "A")
check("catcher a switches to previous tab", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI.state:SetCursor(3)
ns.UI.state:StopVisual()
shiftDown = true
keyDown(catcher, "V")
shiftDown = false
check(
    "V starts visual on current row",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 3 and ns.UI.state.cursor == 3,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
keyDown(catcher, "J")
check(
    "V selection extends with movement",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 3 and ns.UI.state.cursor == 4,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
local function rowFrameFor(index)
    for _, rowFrame in ipairs(ns.UI.list.rowFrames) do
        if rowFrame.dataIndex == index then
            return rowFrame
        end
    end
end
local visualOnlyRow = rowFrameFor(3)
local visualCursorRow = rowFrameFor(4)
check(
    "visual row shows visual bar",
    visualOnlyRow
        and visualOnlyRow.visualBar:IsShown()
        and not visualOnlyRow.cursorBar:IsShown()
        and visualOnlyRow.bg.__color ~= nil,
    visualOnlyRow and visualOnlyRow.visualBar:IsShown()
)
check(
    "visual cursor row shows both bars and outline",
    visualCursorRow
        and visualCursorRow.visualBar:IsShown()
        and visualCursorRow.cursorBar:IsShown()
        and visualCursorRow.cursorTop:IsShown()
        and visualCursorRow.cursorBottom:IsShown()
        and visualCursorRow.bg.__color ~= nil,
    visualCursorRow and visualCursorRow.cursorBar:IsShown()
)
check(
    "cursor row background differs from visual row",
    visualCursorRow
        and visualOnlyRow
        and visualCursorRow.bg.__color ~= nil
        and visualOnlyRow.bg.__color ~= nil
        and visualCursorRow.bg.__color[1] ~= visualOnlyRow.bg.__color[1],
    visualCursorRow and visualCursorRow.bg.__color and visualCursorRow.bg.__color[1]
)
shiftDown = true
keyDown(catcher, "V")
shiftDown = false
check("V toggles visual off", ns.UI.state.mode == "NORMAL" and ns.UI.state.visualAnchor == nil)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
local normalCursorRow = rowFrameFor(1)
check(
    "normal cursor shows cursor bar without visual",
    normalCursorRow
        and not normalCursorRow.visualBar:IsShown()
        and normalCursorRow.cursorBar:IsShown()
        and normalCursorRow.bg.__color ~= nil,
    normalCursorRow and normalCursorRow.cursorBar:IsShown()
)
local oddCursorColor = normalCursorRow and normalCursorRow.bg.__color
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
local evenCursorRow = rowFrameFor(2)
local evenCursorColor = evenCursorRow and evenCursorRow.bg.__color
check(
    "cursor background stays identical on alternating rows",
    oddCursorColor ~= nil
        and evenCursorColor ~= nil
        and math.abs(oddCursorColor[1] - evenCursorColor[1]) < 0.001
        and math.abs(oddCursorColor[2] - evenCursorColor[2]) < 0.001
        and math.abs(oddCursorColor[3] - evenCursorColor[3]) < 0.001,
    evenCursorColor and evenCursorColor[1]
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

local function rowMouseDown(index, button)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnMouseDown then
        frame.__scripts.OnMouseDown(frame, button or "LeftButton")
    end
    return frame
end
local function rowMouseEnter(index)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnEnter then
        frame.__scripts.OnEnter(frame)
    end
    return frame
end
local function rowMouseUp(index, button)
    local frame = rowFrameFor(index)
    if frame and frame.__scripts.OnMouseUp then
        frame.__scripts.OnMouseUp(frame, button or "LeftButton")
    end
    return frame
end

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
mouseLeftDown = true
rowMouseDown(2, "LeftButton")
check(
    "left click selects a row and clears visual",
    ns.UI.state.cursor == 2 and ns.UI.state.mode == "NORMAL" and ns.UI.state.visualAnchor == nil,
    tostring(ns.UI.state.cursor) .. "/" .. tostring(ns.UI.state.mode)
)
check(
    "left click arms drag release tracking",
    ns.UI.list.mouseDrag ~= nil and ns.UI.list.frame:GetScript("OnUpdate") ~= nil
)
rowMouseEnter(2)
check("drag within the same row stays normal", ns.UI.state.mode == "NORMAL")
mouseLeftDown = false
rowMouseUp(2, "LeftButton")
check(
    "left release without crossing rows stays normal",
    ns.UI.state.mode == "NORMAL"
        and ns.UI.state.visualAnchor == nil
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

mouseLeftDown = true
rowMouseDown(2, "LeftButton")
rowMouseEnter(4)
check(
    "drag across rows enters visual with anchored range",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 2 and ns.UI.state.cursor == 4,
    tostring(ns.UI.state.mode) .. "/" .. tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
local dragRow2 = rowFrameFor(2)
local dragRow3 = rowFrameFor(3)
local dragRow4 = rowFrameFor(4)
check(
    "drag visual highlights the crossed rows",
    dragRow2
        and dragRow2.visualBar:IsShown()
        and dragRow3
        and dragRow3.visualBar:IsShown()
        and dragRow4
        and dragRow4.visualBar:IsShown()
        and dragRow4.cursorBar:IsShown()
)
rowMouseEnter(1)
check(
    "drag upward extends the same visual anchor",
    ns.UI.state.mode == "VISUAL" and ns.UI.state.visualAnchor == 2 and ns.UI.state.cursor == 1,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
check("drag selection contains two rows", #ns.UI.state:GetSelection() == 2, #ns.UI.state:GetSelection())
mouseLeftDown = false
rowMouseUp(1, "LeftButton")
check(
    "drag release keeps visual selection for follow-up actions",
    ns.UI.state.mode == "VISUAL"
        and ns.UI.state.visualAnchor == 2
        and ns.UI.state.cursor == 1
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

mouseLeftDown = true
rowMouseDown(3, "LeftButton")
rowMouseEnter(5)
mouseLeftDown = false
local dragUpdate = ns.UI.list.frame:GetScript("OnUpdate")
if dragUpdate then
    dragUpdate(ns.UI.list.frame)
end
check(
    "left release outside a row ends drag tracking",
    ns.UI.state.mode == "VISUAL"
        and ns.UI.state.visualAnchor == 3
        and ns.UI.state.cursor == 5
        and ns.UI.list.mouseDrag == nil
        and ns.UI.list.frame:GetScript("OnUpdate") == nil
)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
rowMouseDown(2, "RightButton")
local visualMouseConfirm = ns.UI.confirm:IsShown() and ns.UI.confirm.text:GetText() or ""
check(
    "right click inside visual uses the selected range",
    ns.UI.confirm:IsShown()
        and ns.UI.confirm.meta
        and ns.UI.confirm.meta.visual == true
        and ns.UI.confirm.meta.lots == 3
        and visualMouseConfirm:find("3 selected lots", 1, true) ~= nil,
    visualMouseConfirm
)
ns.UI.confirm:Resolve(false)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
rowMouseDown(5, "RightButton")
check(
    "right click outside visual collapses to the clicked row",
    ns.UI.state.visualAnchor == nil and ns.UI.state.cursor == 5,
    tostring(ns.UI.state.visualAnchor) .. "/" .. tostring(ns.UI.state.cursor)
)
check(
    "collapsed right click runs a single-row action",
    ns.UI.confirm:IsShown() and ns.UI.confirm.meta and not ns.UI.confirm.meta.visual,
    ns.UI.confirm.meta and tostring(ns.UI.confirm.meta.visual)
)
ns.UI.confirm:Resolve(false)

ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI.state.mode = "CONFIRM"
rowMouseDown(4, "LeftButton")
check(
    "row mouse input is ignored while a modal is active",
    ns.UI.state.cursor == 1 and ns.UI.list.mouseDrag == nil and ns.UI.state.mode == "CONFIRM"
)
ns.UI.state.mode = "NORMAL"
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

ns.UI:ShowDemo("bids")
flushTimers()
check(
    "Bids title hint omits right-click action",
    ns.UI.titleBar.hint:GetText() == "? help    :q quit",
    ns.UI.titleBar.hint:GetText()
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
rowMouseDown(2, "RightButton")
check(
    "right click does nothing on Bids",
    ns.UI.state.cursor == 1 and not ns.UI.confirm:IsShown() and ns.UI.state.tab == "bids",
    tostring(ns.UI.state.cursor) .. "/" .. tostring(ns.UI.confirm:IsShown())
)
ns.UI:ShowDemo("buy")
flushTimers()
check(
    "Buy tab hints advertise right click",
    ns.UI.titleBar.hint:GetText():find("right click opens/buys", 1, true) ~= nil
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("right click", 1, true) ~= nil,
    tostring(ns.UI.titleBar.hint:GetText()) .. " / " .. tostring(ns.UI.messageText)
)
check(
    "Demo startup message advertises right click",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("right click rows", 1, true) ~= nil,
    ns.UI.messageText
)
ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
enterPressed(catcher)
check("catcher enter opens confirm", ns.UI.confirm:IsShown())
check("confirm mode", ns.UI.state.mode == "CONFIRM", ns.UI.state.mode)
escapePressed(catcher)
check("catcher escape cancels", not ns.UI.confirm:IsShown())
check("confirm mode reset", ns.UI.state.mode == "NORMAL", ns.UI.state.mode)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
keyDown(catcher, "SPACE")
check("catcher space opens confirm like enter", ns.UI.confirm:IsShown())
check("catcher space does not page down", ns.UI.state.top == 1, ns.UI.state.top)
escapePressed(catcher)
check(
    "space confirm cancelled by escape",
    not ns.UI.confirm:IsShown() and ns.UI.state.mode == "NORMAL",
    ns.UI.state.mode
)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
keyDown(catcher, "SPACE")
check(
    "space in visual opens confirm like enter",
    ns.UI.confirm:IsShown() and ns.UI.confirm.meta and ns.UI.confirm.meta.visual == true,
    ns.UI.confirm.meta and tostring(ns.UI.confirm.meta.visual)
)
ns.UI.confirm:Resolve(false)
ns.UI.state:StopVisual()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()

shiftDown = true
keyDown(catcher, "B")
shiftDown = false
check("B confirm opened", ns.UI.confirm:IsShown())
keyDown(catcher, "Y")
check("B confirm closed", not ns.UI.confirm:IsShown())

do
    local confirmClickYes = 0
    local confirmClickNo = 0
    ns.UI:OpenConfirm("Clickable confirm?", function()
        confirmClickYes = confirmClickYes + 1
    end, function()
        confirmClickNo = confirmClickNo + 1
    end)
    check(
        "confirm dialog shows clickable buttons",
        ns.UI.confirm.confirmButton:IsShown()
            and ns.UI.confirm.cancelButton:IsShown()
            and ns.UI.confirm.confirmButton.label:GetText() == "Confirm"
            and ns.UI.confirm.cancelButton.label:GetText() == "Cancel"
    )
    check(
        "confirm button uses the secure macro overlay above the dialog",
        ns.UI.confirm.confirmButton:GetObjectType() == "Button"
            and ns.UI.confirm.confirmButton.__template == "InsecureActionButtonTemplate"
            and ns.UI.confirm.confirmButton:GetAttribute("useOnKeyDown") == false
            and ns.UI.confirm.confirmButton:GetAttribute("type") == "macro"
            and ns.UI.confirm.confirmButton:GetAttribute("macrotext")
                == '/run ActionHouseVimFrame:ProtectedClick("confirm")'
            and ns.UI.confirm.confirmButton.__clicks
            and ns.UI.confirm.confirmButton.__clicks[1] == "LeftButtonUp"
            and ns.UI.confirm.confirmButton.__scripts.OnClick == nil
            and ns.UI.confirm.confirmButton:GetFrameLevel() > ns.UI.confirm.frame:GetFrameLevel()
    )
    check(
        "cancel button is a normal clickable button above the dialog",
        ns.UI.confirm.cancelButton:GetObjectType() == "Button"
            and rawget(ns.UI.confirm.cancelButton, "__template") == nil
            and ns.UI.confirm.cancelButton.__clicks
            and ns.UI.confirm.cancelButton.__clicks[1] == "LeftButtonUp"
            and type(ns.UI.confirm.cancelButton.__scripts.OnClick) == "function"
            and ns.UI.confirm.cancelButton:GetFrameLevel() > ns.UI.confirm.frame:GetFrameLevel()
    )
    ns.UI.confirm:SetConfirmBusy(true)
    check(
        "confirm busy state disables and relabels the button",
        ns.UI.confirm.confirmButton.label:GetText() == "Waiting..."
            and ns.UI.confirm.confirmButton.bg.__color[1] == ns.Theme:Current().dim[1]
    )
    ns.UI.confirm:SetConfirmBusy(false)
    check(
        "confirm ready state restores the button",
        ns.UI.confirm.confirmButton.label:GetText() == "Confirm"
    )
    check(
        "secure confirm button only registers a left click",
        #ns.UI.confirm.confirmButton.__clicks == 1
            and ns.UI.confirm.confirmButton.__clicks[1] == "LeftButtonUp"
    )
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "confirm button accepts the dialog",
        not ns.UI.confirm:IsShown() and confirmClickYes == 1 and confirmClickNo == 0
    )

    ns.UI:OpenConfirm("Clickable cancel?", function()
        confirmClickYes = confirmClickYes + 1
    end, function()
        confirmClickNo = confirmClickNo + 1
    end)
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton)
    check(
        "cancel button dismisses the dialog",
        not ns.UI.confirm:IsShown() and confirmClickYes == 1 and confirmClickNo == 1
    )

    local cooldownClickYes = 0
    ns.UI:OpenConfirm("Cooldown click?", function()
        cooldownClickYes = cooldownClickYes + 1
    end, nil, nil, { cooldown = 1 })
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "confirm button accepts a single click without keyboard cooldown",
        not ns.UI.confirm:IsShown() and cooldownClickYes == 1
    )
    ns.UI:OpenConfirm("Cooldown key?", function()
        cooldownClickYes = cooldownClickYes + 1
    end, nil, nil, { cooldown = 1 })
    ns.UI.confirm:Key("y")
    check(
        "keyboard confirm still respects dialog cooldown",
        ns.UI.confirm:IsShown() and cooldownClickYes == 1
    )
    ns.UI.confirm.openedAt = GetTime() - 2
    ns.UI.confirm:Key("y")
    check(
        "keyboard confirm accepts after cooldown",
        not ns.UI.confirm:IsShown() and cooldownClickYes == 2
    )

    local keyConfirmYes = 0
    ns.UI:OpenConfirm("Space key confirm?", function()
        keyConfirmYes = keyConfirmYes + 1
    end)
    check(
        "confirm hint advertises enter and space",
        ns.UI.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil,
        ns.UI.confirm.hint:GetText()
    )
    ns.UI.confirm:Key("Space")
    check(
        "space accepts confirm dialog",
        not ns.UI.confirm:IsShown() and keyConfirmYes == 1
    )
    ns.UI:OpenConfirm("Enter key confirm?", function()
        keyConfirmYes = keyConfirmYes + 1
    end)
    ns.UI.confirm:Key("Enter")
    check(
        "enter accepts confirm dialog",
        not ns.UI.confirm:IsShown() and keyConfirmYes == 2
    )

    local blockedClickYes = 0
    local blockedClickNotices = 0
    ns.UI:OpenConfirm("Blocked click?", function()
        blockedClickYes = blockedClickYes + 1
    end, nil, nil, {
        canResolve = function()
            return false
        end,
        onBlocked = function()
            blockedClickNotices = blockedClickNotices + 1
        end,
    })
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "blocked confirm button keeps dialog open",
        ns.UI.confirm:IsShown() and blockedClickYes == 0 and blockedClickNotices == 1
    )
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton)
    check("blocked dialog still cancels by click", not ns.UI.confirm:IsShown())
end

ns.UI:OpenCommand()
check("prompt open", ns.UI:IsPromptOpen())
check("prompt starts empty", ns.UI.prompt.edit:GetText() == "", ns.UI.prompt.edit:GetText())
check("prompt focus deferred", not ns.UI.prompt.edit:HasFocus())
flushTimers()
check("prompt focused after defer", ns.UI.prompt.edit:HasFocus())
ns.UI.prompt.edit:SetText("demo sell")
ns.UI.prompt:Submit()
check("switched to sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
check("prompt closed", not ns.UI:IsPromptOpen())
check("sell rows", ns.UI.state:GetRowCount() > 3, ns.UI.state:GetRowCount())

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("demo")
ns.Keymap:OnKey("Space", "SPACE")
check(
    "space in text prompt does not submit",
    ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "demo",
    ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()

ns.UI:StartKeytest()
check("keytest on", ns.UI.state.keytest)
ns.Keymap:OnKey("j", "J")
check("keytest stays", ns.UI.state.keytest)
ns.Keymap:OnKey("Esc", "ESCAPE")
check("keytest off", not ns.UI.state.keytest)

ns.UI:OpenSearch()
ns.UI.prompt.edit:SetText("copper")
ns.UI.prompt:Submit()
check("search applied", ns.UI.state.search == "copper")
check("search filters", ns.UI.state:GetRowCount() > 0 and ns.UI.state:GetRowCount() < 10, ns.UI.state:GetRowCount())

ns.UI:OpenSearch()
ns.UI.prompt.edit:SetText("@weapon")
ns.UI.prompt:Submit()
check(
    "category search rejected outside live buy",
    ns.UI.state.search == "copper" and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("live Buy", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "buy filters rejected outside live buy",
    ns.UI:OpenFilters() == false
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("live Buy", 1, true) ~= nil
        and not ns.UI.filtersPanel:IsShown(),
    ns.UI.messageText
)

ns.UI:OpenSearch()
check("search prompt reopens cleanly", ns.UI.prompt.edit:GetText() == "copper", ns.UI.prompt.edit:GetText())

ns.UI:OpenSearch()
flushTimers()
check("search prompt keeps previous query", ns.UI.prompt.edit:GetText() == "copper", ns.UI.prompt.edit:GetText())
check("search prompt selects previous query", ns.UI.prompt.edit.__highlighted == true)
ns.UI.prompt:Close()

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("demo sell")
flushTimers()
check("command prompt does not select existing text", ns.UI.prompt.edit.__highlighted ~= true)
ns.UI.prompt:Close()

ns.UI:Hide()
check("hidden", not ns.UI:IsShown())

ns.UI:Hide()
ns.db.autoShow = true
ns.UI:OnAuctionHouseShow()
check("auto-open live", ns.UI:IsShown() and not ns.UI.state.demo)
check("live tab", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI:SetSearch("copper")
check("browse query sent", calls.browse ~= nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("browse rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("browse row view", ns.UI.state.rows[1].view == "browse", ns.UI.state.rows[1].view)
check("browse row name", ns.UI.state.rows[1].name == "Copper Ore", ns.UI.state.rows[1].name)

do
    local searchDedupe = {
        queuedBefore = ns.Auction.diagnostics and ns.Auction.diagnostics.queuedSearches or 0,
    }
    calls.browse = nil
    ns.UI:SetSearch("copper")
    check("fresh repeated search does not resend", calls.browse == nil)
    check("fresh repeated search keeps results", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

    ns.Auction:Refresh()
    check("explicit refresh resends the same query", calls.browse ~= nil)
    calls.browse = nil
    ns.UI:SetSearch("copper")
    check(
        "same search while browse pending does not queue",
        calls.browse == nil
            and ns.Auction.browseQueued == nil
            and (ns.Auction.diagnostics.queuedSearches or 0) == searchDedupe.queuedBefore,
        tostring(ns.Auction.browseQueued)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("pending duplicate does not send after results", calls.browse == nil)
    check("pending duplicate keeps result rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

    calls.browse = nil
    ns.UI:SetSearch("copper")
    check("repeated search inside freshness window does not resend", calls.browse == nil)
    advanceTime(3)
    ns.UI:SetSearch("copper")
    check("repeated search after freshness window refreshes", calls.browse ~= nil)
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
end

local itemInfoRow = browseResults[1] and ns.UI.state.rows[1]
itemInfoRow.name = "Stale item name"
ns.Auction:RemoveCache("itemMeta", 2770)
local changedCount = 0
local originalChanged = ns.Auction.Changed
ns.Auction.Changed = function(auction, ...)
    changedCount = changedCount + 1
    return originalChanged(auction, ...)
end
ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2770)
ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2770)
check("queued item info waits for batch", changedCount == 0 and itemInfoRow.name == "Stale item name")
flushTimers(0)
check(
    "item info batch changes once",
    changedCount == 1 and itemInfoRow.name == "Copper Ore",
    string.format("changes=%d name=%s", changedCount, tostring(itemInfoRow.name))
)
ns.Auction.Changed = originalChanged
check(
    "normal search has no exact filter",
    calls.browse ~= nil and type(calls.browse.filters) == "table" and #calls.browse.filters == 0,
    calls.browse and calls.browse.filters and #calls.browse.filters
)

local claymoreResult = {
    itemKey = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    minPrice = 2500,
    totalQuantity = 5,
    containsOwnerItem = false,
}
table.insert(browseResults, claymoreResult)

calls.browse = nil
ns.UI:SetSearch('"Copper Ore"')
check(
    "quoted exact search sends exact filter",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
check(
    "quoted exact search includes default quality filters",
    calls.browse ~= nil
        and calls.browse.filters ~= nil
        and #calls.browse.filters == 8
        and calls.browse.filters[2] == 6
        and calls.browse.filters[8] == 12,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
check("exact query label quoted", ns.Auction:GetQueryLabel() == '"Copper Ore"', ns.Auction:GetQueryLabel())
check("exact query raw preserved", ns.Auction:GetQueryText() == '"Copper Ore"', ns.Auction:GetQueryText())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
check(
    "exact search excludes partial name",
    ns.UI.state.rows[1] ~= nil and ns.UI.state.rows[1].name == "Copper Ore",
    ns.UI.state.rows[1] and ns.UI.state.rows[1].name
)
calls.browse = nil
ns.UI:SetSearch('"copper ore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search case insensitive", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
calls.browse = nil
ns.UI:SetSearch('"Copper Ore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact search reset rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
calls.browse = nil
ns.Auction:Refresh()
check(
    "exact refresh keeps exact filter",
    calls.browse ~= nil and calls.browse.filters ~= nil and calls.browse.filters[1] == 5,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("exact refresh keeps filtered rows", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())

local parsedLink = ns.Auction:ParseSearchInput('"|cffffffff|Hitem:2770::::::::::|h[Copper Ore]|h|r"')
check(
    "quoted item link parses item id",
    parsedLink ~= nil and parsedLink.exact == true and parsedLink.itemID == 2770,
    parsedLink and parsedLink.itemID
)
local parsedBad, parsedErr = ns.Auction:ParseSearchInput('""')
check("empty quoted search rejected", parsedBad == nil and type(parsedErr) == "string", parsedErr)
local parsedOpen, openErr = ns.Auction:ParseSearchInput('"Copper Ore')
check("unclosed quoted search rejected", parsedOpen == nil and type(openErr) == "string", openErr)

ns.Auction.keyInfo = {}
keyInfoDelayedFor = 2772
ns.UI:SetSearch('"Copper Claymore"')
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("delayed item name skipped during exact filter", ns.UI.state:GetRowCount() == 0, ns.UI.state:GetRowCount())
keyInfoDelayedFor = nil
ns.Auction:OnEvent("ITEM_KEY_ITEM_INFO_RECEIVED", 2772)
flushTimers()
check("delayed item name rebuilds exact filter", ns.UI.state:GetRowCount() == 1, ns.UI.state:GetRowCount())
check(
    "delayed item resolves to claymore",
    ns.UI.state.rows[1] ~= nil and ns.UI.state.rows[1].name == "Copper Claymore",
    ns.UI.state.rows[1] and ns.UI.state.rows[1].name
)

table.remove(browseResults)
ns.Auction.keyInfo = {}
calls.browse = nil
ns.UI:SetSearch("copper")
check("normal search restored after exact", calls.browse ~= nil and #calls.browse.filters == 0)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("normal search includes unfiltered results", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

calls.browse = nil
ns.UI:SetSearch("@weapon")
check(
    "category class search sends native filter and keeps text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 1
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.itemClassFilters[1].subClassID == nil,
    calls.browse and calls.browse.searchString
)
check("category class query label", ns.Auction:GetQueryLabel() == "@weapon /copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("iron")
check(
    "text search preserves active category",
    calls.browse ~= nil
        and calls.browse.searchString == "iron"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
)
check("category text-only query label", ns.Auction:GetQueryLabel() == "@weapon /iron", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("@weapon/sword copper")
check(
    "category subclass search sends filter and text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.itemClassFilters[1].subClassID == 7,
    calls.browse and calls.browse.itemClassFilters and calls.browse.itemClassFilters[1]
)
check("category subclass query label", ns.Auction:GetQueryLabel() == "@weapon/sword /copper", ns.Auction:GetQueryLabel())
check("category query text excludes qualifier", ns.Auction:GetQueryText() == "copper", ns.Auction:GetQueryText())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Auction:Refresh()
check(
    "category filter survives refresh",
    calls.browse ~= nil
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].subClassID == 7
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:OpenSearch()
check(
    "search prompt prefill keeps text only",
    ns.UI.prompt.edit:GetText() == "copper",
    ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()

calls.browse = nil
ns.UI:SetSearch("@armor/plate")
check(
    "category change keeps current text",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 4
        and calls.browse.itemClassFilters[1].subClassID == 4,
    calls.browse and calls.browse.searchString
)
check("category armor query label", ns.Auction:GetQueryLabel() == "@armor/plate /copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

CategoryTestSavedAuctionCategories = rawget(_G, "AuctionCategories")
_G.AuctionCategories = {
    {
        name = "Armor",
        filters = { { classID = 4, subClassID = 3 } },
        subCategories = {
            {
                name = "Mail",
                filters = { { classID = 4, subClassID = 3 } },
                subCategories = {
                    { name = "Feet", filters = { { classID = 4, subClassID = 3, inventoryType = 7 } } },
                },
            },
        },
    },
}
calls.browse = nil
ns.UI:SetSearch("@armor/mail/feet")
check(
    "blizzard category path sends imported filter",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 1
        and calls.browse.itemClassFilters[1].classID == 4
        and calls.browse.itemClassFilters[1].subClassID == 3
        and calls.browse.itemClassFilters[1].inventoryType == 7,
    calls.browse and calls.browse.itemClassFilters and calls.browse.itemClassFilters[1]
)
check(
    "blizzard category path query label",
    ns.Auction:GetQueryLabel() == "@armor/mail/feet /copper",
    ns.Auction:GetQueryLabel()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
_G.AuctionCategories = CategoryTestSavedAuctionCategories

calls.browse = nil
ns.UI:SetSearch("@clear")
check(
    "category clear restores text-only query",
    calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.itemClassFilters ~= nil
        and #calls.browse.itemClassFilters == 0
        and ns.Auction.category == nil,
    calls.browse and #calls.browse.itemClassFilters
)
check("category clear query label", ns.Auction:GetQueryLabel() == "/copper", ns.Auction:GetQueryLabel())
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch('@weapon "Copper Ore"')
check(
    "category combines with exact search",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2,
    calls.browse and calls.browse.searchString
)
check(
    "category exact query label",
    ns.Auction:GetQueryLabel() == '@weapon "Copper Ore"',
    ns.Auction:GetQueryLabel()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:SetSearch("@weapon/sword ore")
calls.browse = nil
local categoryLabelBeforeError = ns.Auction:GetQueryLabel()
ns.UI:SetSearch("@weapon/nope")
check(
    "invalid category leaves search unchanged",
    calls.browse == nil
        and ns.Auction:GetQueryLabel() == categoryLabelBeforeError
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Unknown", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "category completion suggests class",
    ns.UI:SearchHistoryMatches("@weap")[1] == "@weapon",
    ns.UI:SearchHistoryMatches("@weap")[1]
)
check(
    "category completion suggests subclass",
    ns.UI:SearchHistoryMatches("@weapon/sw")[1] == "@weapon/sword",
    ns.UI:SearchHistoryMatches("@weapon/sw")[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
calls.browse = nil
ns.UI:SetSearch("@clear")
check("category cleanup leaves no filter", ns.Auction.category == nil and #calls.browse.itemClassFilters == 0)
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Keymap:OnKey("F", "F")
local filtersPanel = ns.UI.filtersPanel
check(
    "filter view opens in live buy without query",
    filtersPanel:IsShown()
        and ns.UI.state.mode == "FILTERS"
        and not ns.UI.listArea:IsShown()
        and calls.browse == nil,
    tostring(ns.UI.state.mode)
)
ns.Keymap:OnKey("B", "B")
check("filter view isolates buy actions", not ns.UI.confirm:IsShown())
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter toggle stages uncollected without query",
    filtersPanel.draft.uncollected == true and calls.browse == nil
)
ns.Keymap:OnKey("A", "A")
check(
    "filter apply sends one browse query",
    not filtersPanel:IsShown()
        and ns.UI.state.mode == "NORMAL"
        and calls.browse ~= nil
        and calls.browse.searchString == "copper"
        and calls.browse.filters ~= nil
        and #calls.browse.filters == 1
        and calls.browse.filters[1] == 1
        and calls.browse.minLevel == nil
        and calls.browse.maxLevel == nil,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
check(
    "filter summary shown in search bar",
    ns.Auction:GetFilterSummary() == "uncollected"
        and type(ns.UI.searchBar.stats:GetText()) == "string"
        and ns.UI.searchBar.stats:GetText():find("filters:", 1, true) ~= nil,
    ns.Auction:GetFilterSummary()
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:OpenFilters()
check("filter draft reflects applied state", filtersPanel.draft.uncollected == true)
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("j", "j")
ns.Keymap:OnKey("Enter", "ENTER")
check("filter usable toggle staged", filtersPanel.draft.usable == true and calls.browse == nil)
local function typeLevel(text)
    local edit = filtersPanel.editorBox
    edit:SetText(text)
    local script = edit:GetScript("OnTextChanged")
    if script then
        script(edit, true)
    end
end

filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter level edit opens filter-owned editor",
    filtersPanel:IsEditingText() and not ns.UI.prompt:IsShown() and filtersPanel.editorFrame:IsShown()
)
check(
    "filter level row hides old value while editing",
    filtersPanel.rows[1].value:GetText() == "" and filtersPanel.editorBox:GetText() == ""
)
typeLevel("1")
check("filter level editor mirrors typing", filtersPanel.editorBox:GetText() == "1")
typeLevel("10")
check("filter level editor shows full input", filtersPanel.editorBox:GetText() == "10")
typeLevel("")
check("filter level editor clears input", filtersPanel.editorBox:GetText() == "")
typeLevel("10")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter minimum level staged and displayed",
    filtersPanel.draft.minLevel == 10
        and filtersPanel.rows[1].value:GetText() == "10"
        and not filtersPanel:IsEditingText()
        and not filtersPanel.editorFrame:IsShown()
        and calls.browse == nil
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("99")
check(
    "filter level preview updates before cancel",
    filtersPanel.editorBox:GetText() == "99" and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter level cancel restores staged display",
    filtersPanel:IsShown()
        and not filtersPanel:IsEditingText()
        and filtersPanel.rows[1].value:GetText() == "10"
        and filtersPanel.draft.minLevel == 10
)
filtersPanel.cursor = 2
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("20")
check(
    "filter maximum editor mirrors typing",
    filtersPanel.editorBox:GetText() == "20" and filtersPanel.rows[2].value:GetText() == ""
)
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter maximum level staged and displayed",
    filtersPanel.draft.maxLevel == 20 and filtersPanel.rows[2].value:GetText() == "20"
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("abc")
check(
    "filter level editor strips non-digits and keeps value hidden",
    filtersPanel.editorBox:GetText() == "" and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter rejected characters leave staged level intact",
    filtersPanel.draft.minLevel == 10 and filtersPanel.rows[1].value:GetText() == "10"
)
filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
typeLevel("30")
ns.Keymap:OnKey("Enter", "ENTER")
check(
    "filter invalid level range rejected",
    filtersPanel.draft.minLevel == 10
        and filtersPanel.rows[1].value:GetText() == "10"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("cannot be greater", 1, true) ~= nil,
    ns.UI.messageText
)
filtersPanel.cursor = 5
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check("filter rarity toggle staged", filtersPanel.draft.rarities.poor == false)
ns.Keymap:OnKey("A", "A")
check(
    "filter apply includes levels, flags, and selected rarities",
    calls.browse ~= nil
        and calls.browse.minLevel == 10
        and calls.browse.maxLevel == 20
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 7
        and calls.browse.filters[6] == 12
        and calls.browse.filters[7] == 1
        and calls.browse.filters[8] == 2
        and #calls.browse.filters == 8,
    calls.browse and calls.browse.filters and #calls.browse.filters
)
calls.browse = nil
ns.UI:OpenFilters()
check(
    "filter level display persists after reopen",
    filtersPanel.rows[1].value:GetText() == "10" and filtersPanel.rows[2].value:GetText() == "20"
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check("filter reopen cancel leaves query unchanged", not filtersPanel:IsShown() and calls.browse == nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch("@weapon")
check(
    "category combines with active filters",
    calls.browse ~= nil
        and calls.browse.itemClassFilters ~= nil
        and calls.browse.itemClassFilters[1].classID == 2
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 7
        and calls.browse.minLevel == 10
        and calls.browse.maxLevel == 20
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.UI:SetSearch('@weapon "Copper Ore"')
check(
    "exact search combines with active filters",
    calls.browse ~= nil
        and calls.browse.searchString == "Copper Ore"
        and calls.browse.filters ~= nil
        and calls.browse.filters[1] == 5
        and calls.browse.filters[2] == 7
        and calls.browse.itemClassFilters[1].classID == 2,
    calls.browse and calls.browse.filters and calls.browse.filters[1]
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI:SetSearch("@clear copper")
calls.browse = nil
ns.UI:OpenFilters()
ns.Keymap:OnKey("C", "C")
check(
    "filter clear restores defaults and query",
    not filtersPanel:IsShown()
        and ns.Auction:GetFilterSummary() == nil
        and calls.browse ~= nil
        and #calls.browse.filters == 0
        and calls.browse.minLevel == nil
        and calls.browse.maxLevel == nil
        and ns.Auction.filters.minLevel == nil
        and ns.Auction.filters.rarities.poor == true
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

calls.browse = nil
ns.Commands:Run("filters")
check(
    "filters command opens picker",
    ns.UI.filtersPanel:IsShown() and ns.UI.state.mode == "FILTERS" and calls.browse == nil
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "filter escape cancels without query",
    not ns.UI.filtersPanel:IsShown() and ns.UI.state.mode == "NORMAL" and calls.browse == nil
)

;(function()
ns.UI:OpenFilters()
calls.browse = nil
filtersPanel.cursor = 1
filtersPanel:Render()
local scaleBeforeWheel = ns.db.textScale
local minBeforeWheel = filtersPanel.draft.minLevel or 0
InputSim.simulateWheel(filtersPanel.rows[1], 1)
check(
    "filter wheel adjusts minimum level without zooming",
    filtersPanel.draft.minLevel == minBeforeWheel + 1 and ns.db.textScale == scaleBeforeWheel,
    tostring(filtersPanel.draft.minLevel) .. " / " .. tostring(ns.db.textScale)
)
local minAfterWheel = filtersPanel.draft.minLevel
filtersPanel.rows[1].plus.__scripts.OnClick(filtersPanel.rows[1].plus)
check("filter plus click adjusts minimum level", filtersPanel.draft.minLevel == minAfterWheel + 1)
filtersPanel.rows[1].minus.__scripts.OnClick(filtersPanel.rows[1].minus)
check("filter minus click adjusts minimum level", filtersPanel.draft.minLevel == minAfterWheel)
local uncollectedBefore = filtersPanel.draft.uncollected
filtersPanel.rows[3].__scripts.OnMouseDown(filtersPanel.rows[3], "RightButton")
check(
    "filter right click toggles boolean row",
    filtersPanel.draft.uncollected == not uncollectedBefore and filtersPanel.cursor == 3,
    tostring(filtersPanel.draft.uncollected)
)
filtersPanel.rows[3].__scripts.OnMouseDown(filtersPanel.rows[3], "RightButton")
check("filter second right click toggles boolean back", filtersPanel.draft.uncollected == uncollectedBefore)

filtersPanel.cursor = 1
filtersPanel:Render()
ns.Keymap:OnKey("Enter", "ENTER")
check("filter level editor captures focus", filtersPanel:IsEditingText())
local cursorWhileEditing = filtersPanel.cursor
local levelBeforeTyping = filtersPanel.draft.minLevel
ns.Keymap:OnKey("j", "j")
check(
    "letters typed in level editor do not trigger filter navigation",
    filtersPanel:IsEditingText()
        and filtersPanel.cursor == cursorWhileEditing
        and filtersPanel.draft.minLevel == levelBeforeTyping
)
ns.Keymap:OnKey("4", "4")
check(
    "digits typed in level editor update preview without staging",
    filtersPanel.editorBox:GetText():find("4", 1, true) ~= nil
        and filtersPanel.draft.minLevel == levelBeforeTyping
)
ns.Keymap:OnKey("Esc", "ESCAPE")
check(
    "escape in level editor cancels edit but keeps filters open",
    filtersPanel:IsShown() and not filtersPanel:IsEditingText() and ns.UI.state.mode == "FILTERS"
)
flushTimers()
check("filter editor cancel restores key catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
filtersPanel.cursor = 1
filtersPanel:Render()
local filterLevelBefore = filtersPanel.draft.minLevel or 0
ns.Keymap:OnKey("=", "=")
check("filter = increases selected level", filtersPanel.draft.minLevel == filterLevelBefore + 1)
ns.Keymap:OnKey("-", "-")
check("filter - decreases selected level", (filtersPanel.draft.minLevel or 0) == filterLevelBefore)
filtersPanel.top = 1
filtersPanel.cursor = 1
filtersPanel:Render()
InputSim.simulatePointer(filtersPanel.rows[1].valueHit)
ns.Keymap:OnKey("i", "i")
check(
    "i over hovered filter level opens editor and hides old value",
    filtersPanel:IsEditingText() and filtersPanel.rows[1].value:GetText() == ""
)
ns.Keymap:OnKey("Esc", "ESCAPE")
flushTimers()
ns.Keymap:OnKey("4", "4")
check(
    "number over hovered filter level defers editor focus",
    filtersPanel:IsEditingText()
        and filtersPanel.editorBox:GetText() == "4"
        and keyboardFocus ~= filtersPanel.editorBox,
    tostring(filtersPanel.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == filtersPanel.editorBox)
)
flushTimers()
check(
    "number over hovered filter level opens editor with one digit",
    filtersPanel:IsEditingText()
        and filtersPanel.editorBox:GetText() == "4"
        and keyboardFocus == filtersPanel.editorBox,
    tostring(filtersPanel.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == filtersPanel.editorBox)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
InputSim.simulatePointer(nil)
filtersPanel.cursor = 2
filtersPanel:Render()
ns.Keymap:OnKey("e", "e")
check(
    "e edits Vim cursor level without mouse hover",
    filtersPanel:IsEditingText() and filtersPanel.editing == "max",
    tostring(filtersPanel.editing)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
filtersPanel.rows[1].__scripts.OnLeave(filtersPanel.rows[1])
filtersPanel.cursor = 2
filtersPanel:Render()
filtersPanel.rows[2].valueHit.__scripts.OnMouseDown(filtersPanel.rows[2].valueHit, "RightButton")
check(
    "right click on filter level opens editor",
    filtersPanel:IsEditingText() and filtersPanel.editing == "max",
    tostring(filtersPanel.editing)
)
ns.Keymap:OnKey("Esc", "ESCAPE")
ns.Keymap:OnKey("Esc", "ESCAPE")
check("filter panel still closes from navigation mode", not filtersPanel:IsShown())
end)();

calls.browse = nil
ns.UI:SetSearch("@weapon")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.UI:SetSearch("@clear")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Keymap:OnKey("f", "f")
check(
    "f favorite toggles on",
    calls.setFavorite ~= nil and calls.setFavorite.setFavorite == true and calls.setFavorite.itemKey.itemID == 2770,
    calls.setFavorite and calls.setFavorite.itemKey and calls.setFavorite.itemKey.itemID
)
local favoriteName = ns.UI.list.rowFrames[1].texts[2]:GetText()
check("favorite marker shown", type(favoriteName) == "string" and favoriteName:find("* ", 1, true) == 1, favoriteName)
calls.setFavorite = nil
ns.Keymap:OnKey("f", "f")
check("f favorite toggles off", calls.setFavorite ~= nil and calls.setFavorite.setFavorite == false)
ns.Keymap:OnKey("f", "f")
check("favorite restored for search test", calls.setFavorite ~= nil and calls.setFavorite.setFavorite == true)
favoriteMaxed = true
ns.Auction.favoriteCache = {}
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.setFavorite = nil
ns.Keymap:OnKey("f", "f")
check(
    "favorite max blocks add",
    calls.setFavorite == nil and type(ns.UI.messageText) == "string" and ns.UI.messageText:find("full", 1, true) ~= nil,
    ns.UI.messageText
)
favoriteMaxed = false
calls.searchFavorites = nil
ns.Commands:Run("favorites")
check("favorites search sent", calls.searchFavorites ~= nil)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("favorites query label", ns.Auction:GetQueryLabel() == "favorites", ns.Auction:GetQueryLabel())
check("favorites rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())

calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "default open requests favorites",
    calls.searchFavorites ~= nil and ns.Auction.favoritesQuery == true and ns.UI.state.tab == "buy",
    calls.searchFavorites and ns.Auction.favoritesQuery
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("default open stays on favorites", ns.Auction:GetQueryLabel() == "favorites" and ns.UI.state:GetRowCount() == 2)

favoriteItemID = nil
calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "default open with no favorites stays empty favorites",
    calls.searchFavorites == nil
        and ns.Auction.favoritesQuery == true
        and ns.UI.state:GetRowCount() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No favorite items", 1, true) ~= nil,
    ns.UI.messageText
)

favoriteItemID = 2770
favoriteAvailable = false
calls.searchFavorites = nil
ns.UI:ShowReal()
check(
    "unavailable favorites fall back to normal buy",
    calls.searchFavorites == nil
        and ns.Auction.favoritesQuery == false
        and ns.Auction.hasQueried == false
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("not available", 1, true) ~= nil,
    ns.UI.messageText
)
favoriteAvailable = true
calls.searchFavorites = nil
ns.UI:ShowReal()
check("favorites default restored", calls.searchFavorites ~= nil and ns.Auction.favoritesQuery == true)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
check("detail search sent", calls.search ~= nil)
ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check("commodity rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("commodity view", ns.UI.state.rows[1].view == "commodity", ns.UI.state.rows[1].view)
check("commodity qty", ns.UI.state.rows[1].qty == 20, ns.UI.state.rows[1].qty)
check(
    "commodity detail records price history",
    ns.History:GetRecord(2770, ns.Auction.detail.itemKey) ~= nil
        and #ns.History:GetRecord(2770, ns.Auction.detail.itemKey).samples == 1,
    ns.History:Count()
)
check(
    "detail shows inline price history",
    type(ns.UI.detail:GetText()) == "string" and ns.UI.detail:GetText():find("hist ", 1, true) ~= nil,
    ns.UI.detail:GetText()
)
ns.Commands:Run("history")
check("history panel opens", ns.UI.historyPanel:IsShown())
check("history mode active", ns.UI.state.mode == "HISTORY", ns.UI.state.mode)
check(
    "history panel summary rendered",
    type(ns.UI.historyPanel.summaryLine1:GetText()) == "string"
        and ns.UI.historyPanel.summaryLine1:GetText():find("Samples", 1, true) ~= nil,
    ns.UI.historyPanel.summaryLine1:GetText()
)
ns.UI.historyPanel:Key("Esc")
check("history panel closes", not ns.UI.historyPanel:IsShown() and ns.UI.state.mode == "NORMAL", ns.UI.state.mode)
ns.Commands:Run("history 2770")
check("history by item id opens", ns.UI.historyPanel:IsShown())
ns.UI.historyPanel:Key("Esc")
local commodityRowFrame
for _, rowFrame in ipairs(ns.UI.list.rowFrames) do
    if rowFrame.dataIndex == 2 then
        commodityRowFrame = rowFrame
        break
    end
end
check(
    "commodity name uses item quality color",
    commodityRowFrame
        and commodityRowFrame.texts[2].__textColor
        and commodityRowFrame.texts[2].__textColor[2] > 0.99
        and commodityRowFrame.texts[2].__textColor[3] > 0.99,
    commodityRowFrame and commodityRowFrame.texts[2].__textColor and commodityRowFrame.texts[2].__textColor[2]
)
check(
    "commodity row has box around name",
    commodityRowFrame
        and commodityRowFrame.nameBox
        and commodityRowFrame.nameBox:IsShown()
        and rawget(commodityRowFrame, "badge") == nil
)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt opened", ns.UI:IsPromptOpen())
check("qty prompt starts at price qty", ns.UI.prompt.edit:GetText() == "20", ns.UI.prompt.edit:GetText())
check("qty prompt selects the price qty", ns.UI.prompt.edit.__highlighted == true)
ns.UI.prompt.edit:SetText("5")
ns.UI.prompt.edit.__scripts.OnKeyDown(ns.UI.prompt.edit, "SPACE")
check(
    "space in qty prompt submits it",
    not ns.UI:IsPromptOpen() and calls.startPurchase ~= nil and calls.startPurchase.quantity == 5,
    tostring(calls.startPurchase and calls.startPurchase.quantity)
)
ns.Auction:CancelCommodityPurchase(true)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt reopens after space submit", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("")
ns.UI.prompt:Submit()
check("empty qty falls back to price qty", calls.startPurchase ~= nil and calls.startPurchase.quantity == 20)
ns.Auction:CancelCommodityPurchase(true)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Commands:Run("set buyqty=off")
check("set buyqty off", ns.db.buyQuantityAtPrice == false)
ns.UI:PrimaryAction()
flushTimers()
check("qty prompt off starts at 1", ns.UI.prompt.edit:GetText() == "1", ns.UI.prompt.edit:GetText())
ns.UI.prompt.edit:SetText("3")
ns.Keymap:OnKey("Space", "SPACE")
check(
    "space through keymap submits qty prompt",
    not ns.UI:IsPromptOpen() and calls.startPurchase ~= nil and calls.startPurchase.quantity == 3,
    tostring(calls.startPurchase and calls.startPurchase.quantity)
)
ns.Auction:CancelCommodityPurchase(true)
ns.UI:PrimaryAction("buyout", 7)
flushTimers()
check("qty prompt explicit count wins", ns.UI.prompt.edit:GetText() == "7", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()
ns.Commands:Run("set buyqty=on")
check("set buyqty on", ns.db.buyQuantityAtPrice == true)

commodityResults[2].unitPrice = 1150
ns.Auction:BuildRows()
check(
    "price qty aggregates same price",
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[1]) == 60,
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[1])
)
commodityResults[2].unitPrice = 1200
ns.Auction:BuildRows()
check(
    "price qty uses selected price",
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[2]) == 40,
    ns.Auction:GetCommodityPriceQuantity(ns.Auction:GetRows()[2])
)

ns.UI:BuySelected(5)
check("purchase started", calls.startPurchase ~= nil and calls.startPurchase.quantity == 5)
ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1150, 5750)
check("quote confirm", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(true)
check("purchase confirmed", calls.confirmPurchase ~= nil and calls.confirmPurchase.quantity == 5)
ns.Auction:CancelCommodityPurchase(true)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.confirmPurchase = nil
ns.Keymap:OnKey("b", "b")
check(
    "visual b starts one total purchase",
    calls.startPurchase ~= nil and calls.startPurchase.quantity == 60,
    calls.startPurchase and calls.startPurchase.quantity
)
check(
    "visual buy purchase context",
    ns.Auction.purchase ~= nil
        and ns.Auction.purchase.source == "selection"
        and ns.Auction.purchase.lotCount == 2
        and ns.Auction.purchase.maxPrice == 1200
        and ns.Auction.purchase.estimatedTotal == 71000,
    ns.Auction.purchase and ns.Auction.purchase.estimatedTotal
)
check("visual buy leaves visual mode", ns.UI.state.mode == "NORMAL", ns.UI.state.mode)
ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1190, 71400)
check("visual buy quote confirm", ns.UI.confirm:IsShown())
check(
    "visual buy quote mentions lots",
    type(ns.UI.confirm.text:GetText()) == "string" and ns.UI.confirm.text:GetText():find("2 price lots", 1, true) ~= nil,
    ns.UI.confirm.text and ns.UI.confirm.text:GetText()
)
ns.UI.confirm:Resolve(true)
check(
    "visual buy confirms total quantity",
    calls.confirmPurchase ~= nil and calls.confirmPurchase.quantity == 60,
    calls.confirmPurchase and calls.confirmPurchase.quantity
)
ns.Auction:CancelCommodityPurchase(true)

-- Bulk selection including own commodity listings.
commodityResults[1].containsOwnerItem = true
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
check(
    "own-lot bulk selection uses Blizzard cancel popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 101
        and calls.startPurchase == nil
        and #(calls.cancelAuctions or {}) == 0,
    ns.UI.messageText
)
SimulatePopupCancel()
check(
    "declining own-lot cancel makes no calls",
    ns.Auction.ownCancel == nil
        and __securePopups.CANCEL_AUCTION == nil
        and calls.startPurchase == nil
        and #(calls.cancelAuctions or {}) == 0
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("buy")
SimulateSecurePopupClick()
check(
    "accepting cancels own lot before buying",
    ns.Auction.ownCancel ~= nil
        and calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and calls.cancelAuctions[1] == 101
        and calls.startPurchase == nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "bulk buy continues with other sellers after cancel",
    ns.Auction.ownCancel == nil
        and calls.startPurchase ~= nil
        and calls.startPurchase.quantity == 40
        and ns.Auction.purchase ~= nil
        and ns.Auction.purchase.lotCount == 1,
    calls.startPurchase and calls.startPurchase.quantity
)
ns.Auction:CancelCommodityPurchase(true)

commodityResults[1].containsOwnerItem = true
commodityResults[2].containsOwnerItem = true
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
check(
    "own-only bulk selection opens Blizzard cancel popup with key hint",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 101
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("Cancel this auction?", 1, true) ~= nil
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
        and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
)
ns.Keymap:OnKey("y", "Y")
check(
    "own-only selection sends first cancellation from keyboard y",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and calls.cancelAuctions[1] == 101
        and ns.Auction.ownCancel ~= nil
        and __securePopups.CANCEL_AUCTION == nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
check(
    "own-lot next popup waits for previous cancel event",
    __securePopups.CANCEL_AUCTION == nil and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "own-only selection reopens Blizzard popup for next cancellation",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 1
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == 102
        and ns.Auction.ownCancel ~= nil
        and calls.startPurchase == nil,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
)
SimulateSecurePopupClick()
check(
    "own-only selection sends second cancellation from popup",
    calls.cancelAuctions ~= nil
        and #calls.cancelAuctions == 2
        and calls.cancelAuctions[2] == 102
        and ns.Auction.ownCancel ~= nil,
    calls.cancelAuctions and #calls.cancelAuctions
)
ns.Auction:OnEvent("AUCTION_CANCELED", 102)
check("own-only selection does not purchase", calls.startPurchase == nil and ns.Auction.ownCancel == nil)
ns.Auction:ClearPending()
ns.Auction:ResetBrowseRequests()

commodityResults[1].containsOwnerItem = true
commodityResults[2].containsOwnerItem = false
ns.Auction:BuildRows()
ns.UI:LoadRows(true)
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
calls.startPurchase = nil
calls.cancelAuctions = {}
ns.UI:PrimaryAction("buy")
SimulateSecurePopupClick()
ns.Auction:OnEvent("UI_ERROR_MESSAGE", "Auction cancel failed.")
check(
    "cancel error aborts bulk continuation",
    ns.Auction.ownCancel == nil and calls.startPurchase == nil and #(calls.cancelAuctions or {}) == 1
)
ns.Auction:OnEvent("AUCTION_CANCELED", 101)
check(
    "late cancel event cannot resume aborted bulk purchase",
    calls.startPurchase == nil and ns.Auction.ownCancel == nil
)

commodityResults[1].containsOwnerItem = false
ns.Auction:BuildRows()
ns.UI:LoadRows(true)

ns.UI:Back()
check("back to browse", ns.Auction.mode == "browse" and #ns.UI.state.rows == 2, ns.Auction.mode)
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent(
    "ITEM_SEARCH_RESULTS_UPDATED",
    { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
)
check("item rows", #ns.UI.state.rows == 1 and ns.UI.state.rows[1].view == "item", #ns.UI.state.rows)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.Commands:Run("bid")
check(
    "bid confirm uses Blizzard bid popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BID_AUCTION ~= nil
        and __securePopups.BID_AUCTION.data.auctionID == 201
        and __securePopups.BID_AUCTION.data.bid == 100000
        and calls.placeBid == nil,
    tostring(__securePopups.BID_AUCTION and __securePopups.BID_AUCTION.data.bid)
)
SimulateSecurePopupClick("BID_AUCTION")
check("bid sent", calls.placeBid ~= nil and calls.placeBid.amount == 100000)
ns.Auction:OnEvent("BIDS_UPDATED")

calls.search = nil
calls.browse = nil
ns.UI:SetSearch('"2770"')
check(
    "quoted item id routes to detail search",
    calls.browse == nil and calls.search ~= nil and calls.search.itemKey.itemID == 2770,
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID
)
check("quoted item id enters detail", ns.Auction.mode == "detail", ns.Auction.mode)
ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "quoted item id detail keeps query",
    ns.Auction:GetQueryLabel() == '"2770" > Copper Ore',
    ns.Auction:GetQueryLabel()
)
check("quoted item id row count", #ns.UI.state.rows == 2, #ns.UI.state.rows)
check("quoted item id raw prompt text", ns.Auction:GetQueryText() == '"2770"', ns.Auction:GetQueryText())

for _, handler in ipairs((ns.UI.blocker.__hooks and ns.UI.blocker.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.blocker, "MiddleButton")
end
check("middle click on blocker does not go back", ns.Auction.mode == "detail", ns.Auction.mode)
for _, handler in ipairs(
    (ns.UI.list.rowFrames[1] and ns.UI.list.rowFrames[1].__hooks and ns.UI.list.rowFrames[1].__hooks.OnMouseDown) or {}
) do
    handler(ns.UI.list.rowFrames[1], "MiddleButton")
end
check("middle click on list row goes back from item detail", ns.Auction.mode == "browse", ns.Auction.mode)

ns.UI:SetTab("sell")
check("sell tab", ns.UI.state.tab == "sell", ns.UI.state.tab)
check("sell rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
check("sell row view", ns.UI.state.rows[1].view == "sell", ns.UI.state.rows[1].view)
ns.UI:SetSearch("")
check("empty sell search stays on sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
calls.browse = nil
ns.UI:SetSearch("no-such-bag-item")
check(
    "zero-result sell search switches to buy",
    ns.UI.state.tab == "buy"
        and calls.browse ~= nil
        and calls.browse.searchString == "no-such-bag-item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No matches on Sell", 1, true) ~= nil,
    ns.UI.state.tab .. " / " .. tostring(calls.browse and calls.browse.searchString)
)
ns.Auction:ClearPending()
ns.Auction:ResetBrowseRequests()
ns.UI:SetTab("sell")
check("sell restored after fallback search", ns.UI.state.tab == "sell" and ns.UI.state:GetRowCount() == 2)
;(function()
    local refreshCount = 0
    local originalRefreshBags = ns.Sell.RefreshBags
    ns.Sell.RefreshBags = function(sell, ...)
        refreshCount = refreshCount + 1
        return originalRefreshBags(sell, ...)
    end
    ns.Sell:ScheduleBagRefresh()
    flushTimers(0.2)
    local onSell = refreshCount
    ns.UI:SetTab("buy")
    ns.Sell:ScheduleBagRefresh()
    ns.Sell:OnEvent("BAG_UPDATE_DELAYED")
    ns.Sell:OnEvent("ITEM_LOCK_CHANGED")
    flushTimers(0.2)
    local onBuy = refreshCount
    ns.Sell.RefreshBags = originalRefreshBags
    ns.UI:SetTab("sell")
    check("bag refresh runs on sell tab", onSell == 1, onSell)
    check("bag refresh is suppressed outside sell tab", onBuy == onSell, onBuy)
end)()
check(
    "Sell tab hints advertise right click",
    ns.UI.titleBar.hint:GetText():find("right click posts", 1, true) ~= nil
        and ns.UI.messageText:find("right click posts", 1, true) ~= nil,
    tostring(ns.UI.titleBar.hint:GetText()) .. " / " .. tostring(ns.UI.messageText)
)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
check("sell form shown", ns.UI.sellForm:IsShown())
check("sell form mode", ns.UI.state.mode == "SELLFORM", ns.UI.state.mode)
local sellForm = ns.Sell:GetForm()
check("sell form item", sellForm ~= nil and sellForm.itemID == 2770)
do
    local scaleBefore = ns.db.textScale
    ctrlDown = true
    keyDown(catcher, "=")
    ctrlDown = false
    check(
        "ctrl equals zooms while sell form is open",
        ns.db.textScale == scaleBefore + 5 and ns.UI.state.mode == "SELLFORM",
        tostring(ns.db.textScale) .. "/" .. tostring(ns.UI.state.mode)
    )
    ns.UI:SetTextScale(scaleBefore)
    do
        local priceBefore = ns.Sell:GetField(sellForm, "unitPrice").value
        ctrlDown = true
        ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
        ctrlDown = false
        check(
            "ctrl wheel over sell price zooms without changing the price",
            ns.db.textScale == scaleBefore + 5 and ns.Sell:GetField(sellForm, "unitPrice").value == priceBefore,
            tostring(ns.db.textScale) .. "/" .. tostring(ns.Sell:GetField(sellForm, "unitPrice").value)
        )
        ns.UI:SetTextScale(scaleBefore)
    end

    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    local initialSelected = sellForm.selected
    UIParent.__width = 760
    UIParent.__height = 520
    ns.UI:SetTextScale(200)
    check(
        "sell form fits and scrolls at max zoom",
        ns.UI.sellForm.frame:GetWidth() <= 760 - ns.Fonts:Scale(20) + 0.01
            and ns.UI.sellForm.frame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01
            and (ns.UI.sellForm.maxScroll or 0) > 0,
        tostring(ns.UI.sellForm.frame:GetWidth())
            .. "x"
            .. tostring(ns.UI.sellForm.frame:GetHeight())
            .. "/"
            .. tostring(ns.UI.sellForm.maxScroll)
    )
    sellForm.selected = 1
    ns.UI.sellForm.ensureSelected = true
    ns.UI.sellForm:Render()
    local fieldCount = #sellForm.fields
    check("sell form starts scrolled to top", ns.UI.sellForm.scroll == 0, ns.UI.sellForm.scroll)
    ns.UI.sellForm:Select(fieldCount - 1)
    check(
        "sell form scrolls to keep the selected field visible",
        ns.UI.sellForm.scroll > 0 and ns.UI.sellForm.scroll <= ns.UI.sellForm.maxScroll,
        ns.UI.sellForm.scroll
    )
    local selectedScroll = ns.UI.sellForm.scroll
    ns.UI.sellForm:ScrollViewport(-ns.Fonts:Scale(20))
    check(
        "sell form manual scroll is not snapped back",
        ns.UI.sellForm.scroll < selectedScroll,
        tostring(ns.UI.sellForm.scroll) .. "/" .. tostring(selectedScroll)
    )
    ns.UI.sellForm:Render()
    check(
        "sell form render keeps manual scroll position",
        ns.UI.sellForm.scroll < selectedScroll,
        ns.UI.sellForm.scroll
    )
    ns.UI.sellForm:ScrollViewport(ns.UI.sellForm.maxScroll)
    check(
        "sell form scroll clamps to content bottom",
        ns.UI.sellForm.scroll == ns.UI.sellForm.maxScroll,
        ns.UI.sellForm.scroll
    )
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
    sellForm.selected = initialSelected
    ns.UI.sellForm.ensureSelected = true
    ns.UI.sellForm:Render()
end
check("auto price starts at vendor", sellForm and sellForm.priceSource == "vendor")
check(
    "vendor default is silver rounded",
    ns.Sell:GetField(sellForm, "unitPrice").value == 100,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
check(
    "auto commodity query sent",
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID == 2770,
    calls.search and calls.search.itemKey and calls.search.itemKey.itemID
)
check("sell price lookup allows other queries", ns.Auction:CanQuery())
throttleReady = false
ns.Throttle:RefreshReady()
check("throttle false does not block queries", ns.Auction:CanQuery())
check("throttle wait label", ns.Throttle:GetLabel() == "thr: WAIT", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
check("throttle queued label", ns.Throttle:GetLabel() == "thr: QUEUED 1", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
check("throttle sent label", ns.Throttle:GetLabel() == "thr: SENT", ns.Throttle:GetLabel())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED")
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
throttleReady = true
ns.Throttle:RefreshReady()
check("throttle ready label", ns.Throttle:GetLabel() == "thr: OK", ns.Throttle:GetLabel())
;(function()
    local originalReady = C_AuctionHouse.IsThrottledMessageSystemReady
    local readyCalls = 0
    C_AuctionHouse.IsThrottledMessageSystemReady = function()
        readyCalls = readyCalls + 1
        return throttleReady
    end
    ns.UI:UpdateStatus()
    C_AuctionHouse.IsThrottledMessageSystemReady = originalReady
    check("status update refreshes throttle readiness once", readyCalls == 1, readyCalls)
end)()
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "auto commodity undercuts lowest",
    ns.Sell:GetField(sellForm, "unitPrice").value == 1149,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
ns.Sell:SetField(sellForm, "unitPrice", 1200)
ns.Sell:ApplyMarketPrice(sellForm, 500, nil, nil, false)
check(
    "manual price is not overwritten",
    ns.Sell:GetField(sellForm, "unitPrice").value == 1200,
    ns.Sell:GetField(sellForm, "unitPrice").value
)
ns.Sell:SetField(sellForm, "duration", 3)
ns.UI.sellForm:Render()
do
    local durationOptions = ns.UI.sellForm.durationOptions
    check(
        "sell form exposes clickable quantity duration and unit price rows",
        ns.UI.sellForm.fields[1]:GetObjectType() == "Frame"
            and ns.UI.sellForm.fields[1].label:GetText():find("Quantity", 1, true) ~= nil
            and ns.UI.sellForm.fields[2].label:GetText():find("Duration", 1, true) ~= nil
            and ns.UI.sellForm.fields[3].label:GetText():find("Unit price", 1, true) ~= nil
            and rawget(ns.UI.sellForm.fields[1], "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.fields[2], "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.fields[3], "__ahKeyFocusBound") == true
    )
    check(
        "sell form exposes three inline mouse and keyboard duration options",
        #durationOptions == 3
            and durationOptions[1].label:GetText() == "2h"
            and durationOptions[2].label:GetText() == "8h"
            and durationOptions[3].label:GetText() == "24h"
            and durationOptions[1].selected == false
            and durationOptions[2].selected == false
            and durationOptions[3].selected == true
            and rawget(durationOptions[1], "__ahKeyFocusBound") == true
            and rawget(durationOptions[2], "__ahKeyFocusBound") == true
            and rawget(durationOptions[3], "__ahKeyFocusBound") == true
    )
    durationOptions[2].__scripts.OnMouseDown(durationOptions[2], "RightButton")
    check(
        "right click on a duration option is ignored",
        not ns.UI:IsPromptOpen() and sellForm.selected == 1 and ns.Sell:GetField(sellForm, "duration").value == 3
    )
    durationOptions[2].__scripts.OnMouseDown(durationOptions[2], "LeftButton")
    check(
        "clicking a duration option selects it without opening a prompt",
        not ns.UI:IsPromptOpen()
            and sellForm.selected == 2
            and ns.Sell:GetField(sellForm, "duration").value == 2
            and durationOptions[2].selected == true
            and durationOptions[3].selected == false
    )
    durationOptions[1].__scripts.OnMouseDown(durationOptions[1], "LeftButton")
    check("clicking 2h updates the form", ns.Sell:GetField(sellForm, "duration").value == 1)
    do
        local scaleBefore = ns.db.textScale
        keyDown(catcher, "-")
        check(
            "minus adjusts sell duration without zooming",
            ns.Sell:GetField(sellForm, "duration").value == 1 and ns.db.textScale == scaleBefore,
            tostring(ns.Sell:GetField(sellForm, "duration").value) .. "/" .. tostring(ns.db.textScale)
        )
    end
    ns.UI.sellForm:Key("+")
    check(
        "plus moves to 8h and keeps duration selected",
        ns.Sell:GetField(sellForm, "duration").value == 2 and sellForm.selected == 2
    )
    ns.UI.sellForm:Key("+")
    check("plus moves to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("+")
    check("plus stops at the last duration option", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("-")
    check("minus moves back to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("h")
    check("h moves duration back to 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    ns.UI.sellForm:Key("l")
    check("l moves duration to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("d")
    check("d moves duration to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("a")
    check("a moves duration back to 8h", ns.Sell:GetField(sellForm, "duration").value == 2)
    ns.UI.sellForm:Key("h")
    check("h stops at 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    ns.UI.sellForm:Key("l")
    ns.UI.sellForm:Key("l")
    check("l stops at 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    ns.UI.sellForm:Key("i")
    check("i does not open a duration prompt", not ns.UI:IsPromptOpen())
    ns.UI.sellForm:Key("e")
    check("e does not open a duration prompt", not ns.UI:IsPromptOpen())
    durationOptions[3].__scripts.OnMouseDown(durationOptions[3], "LeftButton")
    check("clicking 24h restores the duration", ns.Sell:GetField(sellForm, "duration").value == 3)
end
ns.UI.sellForm.fields[1].__scripts.OnMouseDown(ns.UI.sellForm.fields[1], "LeftButton")
check(
    "clicking quantity opens its prefilled editor",
    ns.UI:IsPromptOpen()
        and sellForm.selected == 1
        and ns.UI.prompt.edit:GetText() == tostring(sellForm.fields[1].value)
)
ns.UI.prompt.edit:SetText("10")
ns.UI.prompt:Submit()
check("clicking quantity updates the form", ns.Sell:GetField(sellForm, "quantity").value == 10)
ns.Sell:SetField(sellForm, "quantity", sellForm.available)
ns.Sell:SetField(sellForm, "unitPrice", 1300)
ns.UI.sellForm.input = nil
sellForm.selected = 1
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
ns.UI.sellForm.fields[3].__scripts.OnMouseDown(ns.UI.sellForm.fields[3], "LeftButton")
check(
    "clicking unit price starts inline input at first non-zero value",
    not ns.UI:IsPromptOpen()
        and sellForm.selected == 3
        and ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.part == "silver"
        and ns.UI.sellForm.input.text == "13"
        and ns.UI.sellForm.input.replace == true
        and ns.UI.sellForm.priceParts[3][1].label:GetText() == ""
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "13"
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == ""
        and ns.UI.sellForm.priceParts[3][2].selection:IsShown()
        and ns.UI.sellForm.priceParts[3][2].selection:GetWidth() > 0
        and ns.UI.sellForm.priceHint:IsShown()
        and ns.UI.sellForm.priceHint:GetText() == "Type a value, then press Tab to go to the next box."
)
ns.UI.sellForm:Key("4")
check(
    "first digit overwrites the selected value",
    ns.UI.sellForm.input.text == "4"
        and ns.UI.sellForm.input.replace == false
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "4_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("5")
ns.UI.sellForm:Key("6")
check(
    "typing replaces and limits silver to two digits",
    ns.UI.sellForm.input.text == "45"
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "45_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("Tab")
check(
    "tab saves silver and moves to copper",
    ns.Sell:GetField(sellForm, "unitPrice").value == 4500
        and ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.part == "copper"
        and ns.UI.sellForm.input.text == "0"
        and ns.UI.sellForm.input.replace == true
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == "0"
        and ns.UI.sellForm.priceParts[3][3].selection:IsShown()
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("7")
ns.UI.sellForm:Key("Tab")
check(
    "tab saves copper and wraps to gold",
    ns.Sell:GetField(sellForm, "unitPrice").value == 4507
        and ns.UI.sellForm.input.part == "gold"
)
ns.UI.sellForm:Key("2")
ns.UI.sellForm:Key("Enter")
check(
    "enter saves the typed gold value and exits input",
    ns.Sell:GetField(sellForm, "unitPrice").value == 24507
        and ns.UI.sellForm.input == nil
        and sellForm.priceTouched == true
        and sellForm.priceSource == "manual"
        and ns.UI.sellForm.priceParts[3][1].label:GetText() == "2"
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "45"
        and ns.UI.sellForm.priceParts[3][3].label:GetText() == "7"
        and ns.UI.sellForm.priceParts[3][1].icon.__texture == "Interface\\MoneyFrame\\UI-GoldIcon"
        and ns.UI.sellForm.priceParts[3][2].icon.__texture == "Interface\\MoneyFrame\\UI-SilverIcon"
        and ns.UI.sellForm.priceParts[3][3].icon.__texture == "Interface\\MoneyFrame\\UI-CopperIcon"
        and ns.UI.sellForm.priceParts[3][1].icon:IsShown()
        and ns.UI.sellForm.priceParts[3][2].icon:IsShown()
        and ns.UI.sellForm.priceParts[3][3].icon:IsShown()
        and not ns.UI.sellForm.priceParts[3][1].selection:IsShown()
        and not ns.UI.sellForm.priceHint:IsShown()
)

ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "gold")
ns.UI.sellForm:Key("S-Tab")
check(
    "shift-tab saves and wraps gold to copper",
    ns.UI.sellForm.input ~= nil and ns.UI.sellForm.input.part == "copper"
)
ns.UI.sellForm:Key("9")
ns.UI.sellForm:Key("Esc")
check(
    "escape discards the pending value and exits input",
    ns.UI.sellForm.input == nil and ns.Sell:GetField(sellForm, "unitPrice").value == 12345
)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("+")
check(
    "plus adjusts selected input by one unit and clears selection",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.text == "24"
        and ns.UI.sellForm.input.replace == false
        and ns.UI.sellForm.priceParts[3][2].label:GetText() == "24_"
        and not ns.UI.sellForm.priceParts[3][2].selection:IsShown()
)
ns.UI.sellForm:Key("-")
check("minus adjusts pending input by one unit", ns.UI.sellForm.input.text == "23")
ns.UI.sellForm:Key("Esc")
check(
    "escape discards plus/minus input adjustments",
    ns.Sell:GetField(sellForm, "unitPrice").value == 12345
)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("=")
check("equals adjusts selected input like plus", ns.UI.sellForm.input.text == "24")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 9999)
ns.UI.sellForm:BeginInput(3, "silver")
ns.UI.sellForm:Key("+")
check("input plus clamps silver at 99", ns.UI.sellForm.input.text == "99")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 9900)
ns.UI.sellForm:BeginInput(3, "copper")
ns.UI.sellForm:Key("-")
check("input minus clamps copper at zero", ns.UI.sellForm.input.text == "0")
ns.UI.sellForm:Key("Esc")
ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "gold")
ns.UI.sellForm:Key("Backspace")
ns.UI.sellForm:Key("Enter")
check("empty typed value saves as zero", ns.Sell:GetField(sellForm, "unitPrice").value == 2345)
ns.Sell:SetField(sellForm, "unitPrice", 12345)
ns.UI.sellForm:BeginInput(3, "copper")
ns.UI.sellForm:Key("9")
ns.UI.sellForm:Render()
ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
check(
    "wheel commits pending input then adjusts hovered value",
    ns.UI.sellForm.input == nil and ns.Sell:GetField(sellForm, "unitPrice").value == 12409
)

ns.UI.sellForm.priceParts[3][1].__scripts.OnEnter(ns.UI.sellForm.priceParts[3][1])
sellForm.selected = 1
ns.UI.sellForm:Key("i")
check(
    "entering input starts at the hovered component",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.row == 3
        and ns.UI.sellForm.input.part == "gold"
)
ns.UI.sellForm:Key("Esc")
ns.UI.sellForm.priceParts[3][1].__scripts.OnLeave(ns.UI.sellForm.priceParts[3][1])
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseDown(ns.UI.sellForm.priceParts[3][3], "LeftButton")
check(
    "clicking a price component starts input at that component",
    ns.UI.sellForm.input ~= nil
        and ns.UI.sellForm.input.row == 3
        and ns.UI.sellForm.input.part == "copper"
        and not ns.UI:IsPromptOpen()
)
ns.UI.sellForm:Key("Esc")

ns.Sell:SetField(sellForm, "unitPrice", 230)
sellForm.selected = 1
ns.UI.sellForm:Key("Tab")
check("tab moves from quantity to duration", sellForm.selected == 2, sellForm.selected)
ns.UI.sellForm:Key("Tab")
check(
    "tab enters the price row at its first non-zero value",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "silver",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)
ns.UI.sellForm:Key("Tab")
check("tab wraps outside input to quantity", sellForm.selected == 1, sellForm.selected)
ns.Sell:SetField(sellForm, "unitPrice", 0)
ns.UI.sellForm:Key("S-Tab")
check(
    "all-zero price starts at gold",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "gold",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)
ns.Sell:SetField(sellForm, "unitPrice", 1)
sellForm.selected = 1
ns.UI.sellForm:Key("S-Tab")
check(
    "copper-only price starts at copper",
    sellForm.selected == 3 and ns.UI.sellForm.priceFocus == "copper",
    tostring(sellForm.selected) .. "/" .. tostring(ns.UI.sellForm.priceFocus)
)

ns.Sell:SetField(sellForm, "unitPrice", 0)
sellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
check("zero price focus starts at gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("l")
check("l moves focus right to silver", ns.UI.sellForm.priceFocus == "silver")
ns.UI.sellForm:Key("d")
check("d moves focus right to copper", ns.UI.sellForm.priceFocus == "copper")
ns.UI.sellForm:Key("l")
check("l stops at copper", ns.UI.sellForm.priceFocus == "copper")
ns.UI.sellForm:Key("h")
check("h moves focus left to silver", ns.UI.sellForm.priceFocus == "silver")
ns.UI.sellForm:Key("a")
check("a moves focus left to gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("h")
check("h stops at gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("+")
check("plus raises focused gold by 1g", ns.Sell:GetField(sellForm, "unitPrice").value == 10000)
ns.UI.sellForm:Key("-")
check("minus lowers focused gold by 1g", ns.Sell:GetField(sellForm, "unitPrice").value == 0)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("+")
check("plus raises focused silver by 1s", ns.Sell:GetField(sellForm, "unitPrice").value == 100)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("+")
check("plus raises focused copper by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 101)

ns.Sell:SetField(sellForm, "unitPrice", 0)
sellForm.selected = 1
ns.UI.sellForm:Render()
ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], 1)
check(
    "wheel over gold raises by 1g without selecting it",
    ns.Sell:GetField(sellForm, "unitPrice").value == 10000 and sellForm.selected == 1
)
ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
check("wheel over silver raises by 1s", ns.Sell:GetField(sellForm, "unitPrice").value == 10100)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
check("wheel over copper raises by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 10101)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], -1)
check("wheel down over copper lowers by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 10100)
ns.Sell:SetField(sellForm, "unitPrice", 99)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
check("copper wheel carries into silver", ns.Sell:GetField(sellForm, "unitPrice").value == 100)
ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], -1)
check("copper wheel borrows from silver", ns.Sell:GetField(sellForm, "unitPrice").value == 99)
ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], -1)
check("gold wheel stops at zero", ns.Sell:GetField(sellForm, "unitPrice").value == 0)

ns.UI.sellForm:Render()
do
    local fields = ns.UI.sellForm.fields
    local durationOptions = ns.UI.sellForm.durationOptions
    check(
        "sell form rows and duration options enable mouse wheel",
        fields[1].__mouseWheel == true
            and fields[2].__mouseWheel == true
            and fields[3].__mouseWheel == true
            and durationOptions[1].__mouseWheel == true
            and durationOptions[2].__mouseWheel == true
            and durationOptions[3].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][1].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][2].__mouseWheel == true
            and ns.UI.sellForm.priceParts[3][3].__mouseWheel == true
    )

    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.Sell:SetField(sellForm, "duration", 1)
    ns.Sell:SetField(sellForm, "unitPrice", 5)
    sellForm.selected = 1
    ns.UI.sellForm:Render()
    ns.UI.sellForm:Key("+")
    check("plus raises selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.UI.sellForm:Key("=")
    check("equals raises selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 7)
    ns.UI.sellForm:Key("-")
    check("minus lowers selected quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.UI.sellForm:Key("l")
    ns.UI.sellForm:Key("h")
    check("h and l do not adjust quantity", ns.Sell:GetField(sellForm, "quantity").value == 6)
    ns.Sell:SetField(sellForm, "quantity", 1)
    ns.UI.sellForm:Key("-")
    check("quantity stops at one", ns.Sell:GetField(sellForm, "quantity").value == 1)
    local maximumQuantity = ns.Sell:GetField(sellForm, "quantity").max
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    ns.UI.sellForm:Key("+")
    check("quantity stops at the available amount", ns.Sell:GetField(sellForm, "quantity").value == maximumQuantity)

    sellForm.selected = 1
    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.UI.sellForm:Render()
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    check(
        "wheel over quantity adjusts the hovered row without selecting it",
        ns.Sell:GetField(sellForm, "quantity").value == 6 and sellForm.selected == 1
    )
    fields[1].__scripts.OnMouseWheel(fields[1], -1)
    check("wheel down over quantity lowers by one", ns.Sell:GetField(sellForm, "quantity").value == 5)
    ns.Sell:SetField(sellForm, "quantity", 1)
    fields[1].__scripts.OnMouseWheel(fields[1], -1)
    check("wheel quantity stops at one", ns.Sell:GetField(sellForm, "quantity").value == 1)
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    check("wheel quantity stops at available", ns.Sell:GetField(sellForm, "quantity").value == maximumQuantity)

    sellForm.selected = 1
    ns.Sell:SetField(sellForm, "duration", 1)
    ns.UI.sellForm:Render()
    fields[2].__scripts.OnMouseWheel(fields[2], 1)
    check(
        "wheel over duration steps up without selecting it",
        ns.Sell:GetField(sellForm, "duration").value == 2 and sellForm.selected == 1
    )
    durationOptions[2].__scripts.OnMouseWheel(durationOptions[2], 1)
    check("wheel over duration option steps to 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    durationOptions[3].__scripts.OnMouseWheel(durationOptions[3], 1)
    check("wheel duration stops at 24h", ns.Sell:GetField(sellForm, "duration").value == 3)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    check("wheel duration steps down to 2h", ns.Sell:GetField(sellForm, "duration").value == 1)
    durationOptions[1].__scripts.OnMouseWheel(durationOptions[1], -1)
    check("wheel duration stops at 2h", ns.Sell:GetField(sellForm, "duration").value == 1)

    ns.Sell:SetField(sellForm, "unitPrice", 5)
    sellForm.priceTouched = false
    sellForm.priceSource = "vendor"
    ns.UI.sellForm:Render()
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    check(
        "wheel over price raises by 1c and marks it manual without selecting it",
        ns.Sell:GetField(sellForm, "unitPrice").value == 6
            and sellForm.priceTouched == true
            and sellForm.priceSource == "manual"
            and sellForm.selected == 1
    )
    fields[3].__scripts.OnMouseWheel(fields[3], -1)
    check("wheel down over price lowers by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 5)
    ns.Sell:SetField(sellForm, "unitPrice", 0)
    fields[3].__scripts.OnMouseWheel(fields[3], -1)
    check("wheel price stops at zero", ns.Sell:GetField(sellForm, "unitPrice").value == 0)
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    check("wheel raises zero price by 1c", ns.Sell:GetField(sellForm, "unitPrice").value == 1)

    sellForm.selected = 1
    ns.UI.sellForm:Key("s")
    check("s selects the next sell field", sellForm.selected == 2, sellForm.selected)
    ns.UI.sellForm:Key("w")
    check("w selects the previous sell field", sellForm.selected == 1, sellForm.selected)

    ns.Sell:SetField(sellForm, "quantity", 5)
    ns.Sell:SetField(sellForm, "duration", 2)
    ns.Sell:SetField(sellForm, "unitPrice", 5)
    local savedPosting = ns.Sell.posting
    ns.Sell.posting = true
    fields[1].__scripts.OnMouseWheel(fields[1], 1)
    fields[2].__scripts.OnMouseWheel(fields[2], 1)
    fields[3].__scripts.OnMouseWheel(fields[3], 1)
    ns.UI.sellForm.priceParts[3][1].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][1], 1)
    ns.UI.sellForm.priceParts[3][2].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][2], 1)
    ns.UI.sellForm.priceParts[3][3].__scripts.OnMouseWheel(ns.UI.sellForm.priceParts[3][3], 1)
    check(
        "wheel adjustments are ignored while posting",
        ns.Sell:GetField(sellForm, "quantity").value == 5
            and ns.Sell:GetField(sellForm, "duration").value == 2
            and ns.Sell:GetField(sellForm, "unitPrice").value == 5
    )
    ns.Sell.posting = savedPosting
    ns.Sell:SetField(sellForm, "quantity", maximumQuantity)
    ns.Sell:SetField(sellForm, "duration", 3)
end
ns.Sell:SetField(sellForm, "unitPrice", 1200)
sellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
ns.UI.sellForm:Key("i")
check("i enters inline price input", ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("Esc")
ns.UI.sellForm:Key("e")
check("e enters inline price input", ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("Esc")
check(
    "sell form exposes enabled post and close buttons",
    ns.UI.sellForm.postButton.label:GetText() == "Post Auction"
        and ns.UI.sellForm.cancelButton.label:GetText() == "Close"
        and not ns.UI.sellForm.postButton.disabled
        and not ns.UI.sellForm.cancelButton.disabled
)
calls.postCommodity = nil
ns.UI.frame:ProtectedClick("post")
check("post button posts without confirmation", not ns.UI.confirm:IsShown() and calls.postCommodity ~= nil)
check("commodity post sent", calls.postCommodity ~= nil)
check(
    "commodity post duration",
    calls.postCommodity and calls.postCommodity.duration == 3,
    calls.postCommodity and calls.postCommodity.duration
)
check(
    "commodity post price",
    calls.postCommodity and calls.postCommodity.unitPrice == 1200,
    calls.postCommodity and calls.postCommodity.unitPrice
)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("sell form closed after post", not ns.UI.sellForm:IsShown())

rowMouseDown(1, "RightButton")
check(
    "right click in Sell opens the posting form",
    ns.UI.sellForm:IsShown() and ns.UI.state.mode == "SELLFORM" and ns.Sell:GetForm() ~= nil,
    ns.UI.state.mode
)
check("right click in Sell selects the clicked bag row", ns.UI.state.cursor == 1, ns.UI.state.cursor)
check(
    "sell post button uses the secure macro overlay",
    ns.UI.sellForm.postButton:GetObjectType() == "Button"
        and ns.UI.sellForm.postButton.__template == "InsecureActionButtonTemplate"
        and ns.UI.sellForm.postButton:GetAttribute("type") == "macro"
        and ns.UI.sellForm.postButton:GetAttribute("useOnKeyDown") == false
        and ns.UI.sellForm.postButton:GetAttribute("macrotext")
            == '/run ActionHouseVimFrame:ProtectedClick("post")'
        and ns.UI.sellForm.postButton.__clicks
        and ns.UI.sellForm.postButton.__clicks[1] == "LeftButtonUp"
        and ns.UI.sellForm.postButton.__scripts.OnClick == nil
        and ns.UI.sellForm.postButton:GetFrameLevel() > ns.UI.sellForm.frame:GetFrameLevel()
)
check(
    "sell cancel button is a normal clickable button",
    ns.UI.sellForm.cancelButton:GetObjectType() == "Button"
        and rawget(ns.UI.sellForm.cancelButton, "__template") == nil
        and ns.UI.sellForm.cancelButton.__clicks
        and ns.UI.sellForm.cancelButton.__clicks[1] == "LeftButtonUp"
        and type(ns.UI.sellForm.cancelButton.__scripts.OnClick) == "function"
        and ns.UI.sellForm.cancelButton:GetFrameLevel() > ns.UI.sellForm.frame:GetFrameLevel()
)
ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "RightButton")
check("right click sell close button is ignored", ns.UI.sellForm:IsShown())
ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "LeftButton")
check("sell close button closes the form", not ns.UI.sellForm:IsShown() and ns.UI.state.mode == "NORMAL")

rowMouseDown(1, "RightButton")
check("right click reopens sell form for middle click", ns.UI.sellForm:IsShown())
for _, handler in ipairs((ns.UI.sellForm.frame.__hooks and ns.UI.sellForm.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.sellForm.frame, "MiddleButton")
end
check(
    "middle click closes sell form",
    not ns.UI.sellForm:IsShown() and ns.UI.state.mode == "NORMAL",
    ns.UI.state.mode
)

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local ownSellForm = ns.Sell:GetForm()
commodityResults[1].containsOwnerItem = true
ns.Manage:BuildOwnedRows()
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "own listing is not undercut",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1150,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
table.insert(ownedResults, {
    auctionID = 399,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2770",
    quantity = 10,
    bidAmount = 0,
    buyoutAmount = 1150,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
commodityResults[1].quantity = 30
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(ownSellForm)
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "competitive own listing undercuts by one copper",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1149,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
check(
    "competitive own listing has distinct price label",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm) == "competitive own listing - 1c",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm)
)
table.remove(ownedResults)
commodityResults[1].quantity = 20

table.insert(ownedResults, {
    auctionID = 398,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2770",
    quantity = 30,
    bidAmount = 0,
    buyoutAmount = 1150,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
commodityResults[1].quantity = 30
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(ownSellForm)
ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
check(
    "own bucket with no other seller does not undercut",
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value == 1150,
    ownSellForm and ns.Sell:GetField(ownSellForm, "unitPrice").value
)
check(
    "uncontested own listing keeps own listing label",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm) == "own listing",
    ownSellForm and ns.Sell:GetPriceLabel(ownSellForm)
)
table.remove(ownedResults)
commodityResults[1].quantity = 20
commodityResults[1].containsOwnerItem = false
ns.Manage:BuildOwnedRows()
ns.UI.sellForm:Hide()

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local itemSellForm = ns.Sell:GetForm()
check("item sell form", itemSellForm ~= nil and itemSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check("auto item bid", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
check(
    "auto item buyout undercuts",
    ns.Sell:GetField(itemSellForm, "buyout").value == 299999,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
table.insert(ownedResults, {
    auctionID = 397,
    itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
    itemLink = "item:2771",
    quantity = 1,
    bidAmount = 100000,
    buyoutAmount = 300000,
    timeLeftSeconds = 3600,
    status = 0,
    bidder = nil,
})
itemResults[1].containsOwnerItem = true
itemResults[1].quantity = 2
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check(
    "competitive own item stack undercuts by one copper",
    ns.Sell:GetField(itemSellForm, "buyout").value == 299999,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
itemResults[1].quantity = 1
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
check(
    "uncontested own item stack matches own price",
    ns.Sell:GetField(itemSellForm, "buyout").value == 300000,
    ns.Sell:GetField(itemSellForm, "buyout").value
)
table.remove(ownedResults)
itemResults[1].containsOwnerItem = false
ns.Manage:BuildOwnedRows()
ns.Sell:RequestPrice(itemSellForm)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
itemSellForm.selected = 3
ns.UI.sellForm.priceFocusManual = false
ns.UI.sellForm:Render()
check("starting bid starts at first non-zero gold", ns.UI.sellForm.priceFocus == "gold")
ns.UI.sellForm:Key("+")
check("plus raises focused bid gold by 1g", ns.Sell:GetField(itemSellForm, "bid").value == 110000)
ns.UI.sellForm:Key("-")
check("minus lowers focused bid gold by 1g", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("l")
ns.UI.sellForm:Key("-")
check("minus lowers focused bid copper by 1c", ns.Sell:GetField(itemSellForm, "bid").value == 99999)
ns.UI.sellForm:Key("+")
check("plus raises focused bid copper by 1c", ns.Sell:GetField(itemSellForm, "bid").value == 100000)
itemSellForm.selected = 4
ns.UI.sellForm.priceFocus = "copper"
ns.UI.sellForm.priceFocusManual = true
ns.UI.sellForm:Render()
ns.UI.sellForm:Key("-")
check("minus lowers buyout copper by 1c", ns.Sell:GetField(itemSellForm, "buyout").value == 299998)
ns.UI.sellForm:Key("+")
check("plus raises buyout copper by 1c", ns.Sell:GetField(itemSellForm, "buyout").value == 299999)
itemSellForm.selected = 1
ns.Sell:SetField(itemSellForm, "buyout", 300000)
postItemNeedsConfirmation = true
ns.UI.sellForm:Key("Enter")
postItemNeedsConfirmation = false
check("item post sent", calls.postItem ~= nil)
check("item post not confirmed by addon", calls.confirmPostItem == nil)
check("item post handed to confirmation frame", calls.cachePendingPost ~= nil)
check("item post no confirmation overlay", not ns.UI.confirm:IsShown())
check(
    "item post cache duration matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.duration == calls.postItem.duration,
    calls.cachePendingPost and calls.cachePendingPost.duration
)
check(
    "item post cache quantity matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.quantity == calls.postItem.quantity,
    calls.cachePendingPost and calls.cachePendingPost.quantity
)
check(
    "item post cache bid matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.bid == calls.postItem.bid,
    calls.cachePendingPost and calls.cachePendingPost.bid
)
check(
    "item post cache buyout matches",
    calls.cachePendingPost and calls.postItem and calls.cachePendingPost.buyout == calls.postItem.buyout,
    calls.cachePendingPost and calls.cachePendingPost.buyout
)
check("item post duration", calls.postItem and calls.postItem.duration == 3, calls.postItem and calls.postItem.duration)
check("item post buyout", calls.postItem and calls.postItem.buyout == 300000, calls.postItem and calls.postItem.buyout)
check("item sell form waiting on client", ns.UI.sellForm:IsShown())
check(
    "item post confirm notify",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Confirm", 1, true) ~= nil,
    ns.UI.messageText
)
local singleProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "single post progress shows confirming row",
    #singleProgress == 1
        and singleProgress[1].index == 1
        and singleProgress[1].total == 1
        and singleProgress[1].status == "posting"
        and singleProgress[1].confirmationRequired == true
        and singleProgress[1].label == "confirming",
    singleProgress[1] and singleProgress[1].label
)
check(
    "single post progress footer",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Confirm posting in Blizzard's dialog", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
check(
    "single post progress title is singular",
    type((ns.UI.sellForm.progressState or {}).title) == "string"
        and (ns.UI.sellForm.progressState or {}).title:find("1 stack, 1 item", 1, true) ~= nil,
    (ns.UI.sellForm.progressState or {}).title
)
check(
    "indeterminate post has no progress bar or animation",
    not ns.UI.sellForm.progressBar:IsShown()
        and (ns.UI.sellForm.progressState or {}).fraction == 0
        and not (ns.UI.sellForm.progressState or {}).hasProgress
        and ns.UI.sellForm.frame:GetScript("OnUpdate") == nil
)
do
    local progressBeforeTheme = ns.UI.sellForm.progressState
    ns.UI.sellForm:ApplyTheme()
    check("apply theme refreshes active post progress", ns.UI.sellForm.progressState ~= progressBeforeTheme)
end
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("item sell form closed", not ns.UI.sellForm:IsShown())
check("single progress clears on close", #(ns.UI.sellForm.progressSnapshot or {}) == 0)

-- Item click flow: edit fields by click, click Post, then confirm with Enter.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
itemSellForm = ns.Sell:GetForm()
check("item click flow form", itemSellForm ~= nil and itemSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
ns.UI.sellForm.fields[3].__scripts.OnMouseDown(ns.UI.sellForm.fields[3], "LeftButton")
check(
    "clicking item starting bid starts inline input",
    ns.UI.sellForm.input ~= nil and not ns.UI:IsPromptOpen() and itemSellForm.selected == 3
)
ns.UI.sellForm:Key("2")
ns.UI.sellForm:Key("Enter")
check(
    "item field inline input saves and keeps catcher focus",
    ns.Sell:GetField(itemSellForm, "bid").value == 20000
        and ns.UI.sellForm.input == nil
        and keyboardFocus == ns.UI.catcher,
    tostring(keyboardFocus)
)
ns.UI.sellForm.fields[4].__scripts.OnMouseDown(ns.UI.sellForm.fields[4], "LeftButton")
ns.UI.sellForm:Key("3")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Tab")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Tab")
ns.UI.sellForm:Key("0")
ns.UI.sellForm:Key("Enter")
check(
    "buyout inline input saves all three typed values",
    not ns.UI:IsPromptOpen()
        and ns.UI.sellForm.input == nil
        and ns.Sell:GetField(itemSellForm, "buyout").value == 300000
        and keyboardFocus == ns.UI.catcher,
    tostring(keyboardFocus)
)
calls.postItem = nil
postItemNeedsConfirmation = true
ns.UI.frame:ProtectedClick("post")
postItemNeedsConfirmation = false
check("item click flow Post posts item", calls.postItem ~= nil, calls.postItem and calls.postItem.buyout)
check("item click flow buyout value", calls.postItem and calls.postItem.buyout == 300000, calls.postItem and calls.postItem.buyout)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("item click flow closes form", not ns.UI.sellForm:IsShown())

-- Hiding the form also clears any open field prompt.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
ns.UI.sellForm.fields[4].__scripts.OnMouseDown(ns.UI.sellForm.fields[4], "LeftButton")
check("sell form hide setup input open", ns.UI.sellForm.input ~= nil)
ns.UI.sellForm:Hide()
check("sell form hide clears field input", ns.UI.sellForm.input == nil and not ns.UI.sellForm:IsShown())

autoPopulatePrice = false
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local offSellForm = ns.Sell:GetForm()
check("auto price off leaves price empty", offSellForm and ns.Sell:GetField(offSellForm, "unitPrice").value == 0)
check("auto price off has no query", offSellForm and offSellForm.priceQueryToken == nil)
ns.UI.sellForm:Hide()
autoPopulatePrice = true

local savedGetMoney = GetMoney

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local depositSellForm = ns.Sell:GetForm()
check("deposit test item form", depositSellForm ~= nil and depositSellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
calls.postItem = nil
GetMoney = function()
    return 500
end
ns.UI.sellForm:Key("Enter")
check("deposit shortfall refuses item post", calls.postItem == nil)
check(
    "deposit shortfall message names deposit",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Not enough gold", 1, true) ~= nil
        and ns.UI.messageText:find("deposit", 1, true) ~= nil,
    ns.UI.messageText
)
GetMoney = savedGetMoney
ns.UI.sellForm:Key("Space")
check("affordable deposit posts item from Space", calls.postItem ~= nil)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("affordable deposit form closed", not ns.UI.sellForm:IsShown())

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local noMoneySellForm = ns.Sell:GetForm()
check("missing money item form", noMoneySellForm ~= nil and noMoneySellForm.commodity == false)
ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
calls.postItem = nil
GetMoney = nil
ns.UI.sellForm:Key("Enter")
check("missing money still posts item", calls.postItem ~= nil)
GetMoney = savedGetMoney
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("missing money form closed", not ns.UI.sellForm:IsShown())

local savedItemInfo = C_Item.GetItemInfo
local vendorPrice = 400000
C_Item.GetItemInfo = function(value)
    if value == "|cff0070dd|Hitem:2771::::::::::|h[Test Item]|h|r" then
        return "Test Item", nil, 1, 1, 1, "Trade Goods", "Metal & Stone", 20, "", nil, vendorPrice, vendorPrice
    end
    return savedItemInfo(value)
end

local vendorPostCount = 0
local savedPostItem = C_AuctionHouse.PostItem
C_AuctionHouse.PostItem = function(...)
    vendorPostCount = vendorPostCount + 1
    return savedPostItem(...)
end

local function openVendorWarningItemForm()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local form = ns.Sell:GetForm()
    ns.Sell:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", itemResults[1].itemKey)
    return form
end

local vendorForm = openVendorWarningItemForm()
check("vendor warning item form", vendorForm ~= nil and vendorForm.commodity == false)
ns.Sell:SetField(vendorForm, "buyout", 300000)
vendorPostCount = 0
ns.UI.sellForm:Key("Enter")
local warningText = ns.UI.confirm.text:GetText()
check("vendor warning confirm shown", ns.UI.confirm:IsShown())
check("vendor warning blocks item post", vendorPostCount == 0, vendorPostCount)
check(
    "vendor warning text says vendor pays",
    type(warningText) == "string" and warningText:find("Vendor pays", 1, true) ~= nil,
    warningText
)
check(
    "vendor warning text says cut",
    type(warningText) == "string" and warningText:find("cut", 1, true) ~= nil,
    warningText
)
check("vendor warning keeps form open", ns.UI.sellForm:IsShown())
ns.UI.confirm:Resolve(true)
check("vendor warning accepted posts once", vendorPostCount == 1, vendorPostCount)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")

vendorForm = openVendorWarningItemForm()
check("vendor warning refused item form", vendorForm ~= nil and vendorForm.commodity == false)
ns.Sell:SetField(vendorForm, "buyout", 300000)
vendorPostCount = 0
ns.UI.sellForm:Key("Enter")
check("vendor warning second confirm shown", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(false)
check("vendor warning refused posts nothing", vendorPostCount == 0, vendorPostCount)
check("vendor warning refused keeps form open", ns.UI.sellForm:IsShown())

vendorPrice = 1000
ns.UI.sellForm:Key("Enter")
check(
    "vendor below auction net posts without confirm",
    vendorPostCount == 1 and not ns.UI.confirm:IsShown(),
    vendorPostCount
)
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")

C_Item.GetItemInfo = savedItemInfo
C_AuctionHouse.PostItem = savedPostItem

sellBatchEnabled = true
ns.UI:SetTab("sell")
check("batch sell rows", ns.UI.state:GetRowCount() == 4, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(4)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
check("mixed batch rejected", not ns.UI.sellForm:IsShown() and ns.Sell:GetForm() == nil)
check(
    "mixed batch message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("same item", 1, true) ~= nil,
    ns.UI.messageText
)

ns.UI.state:SetSearch("Copper Ore")
check("filtered copper rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.Keymap:OnKey("Enter", "ENTER")
check("batch form shown from Enter", ns.UI.sellForm:IsShown())
local batchForm = ns.Sell:GetForm()
check("batch stacks", batchForm ~= nil and #batchForm.stacks == 3, batchForm and #batchForm.stacks)
check("batch total qty", ns.Sell:GetFormQuantity(batchForm) == 47, ns.Sell:GetFormQuantity(batchForm))
local batchQuantityField = ns.Sell:GetField(batchForm, "quantity")
check(
    "batch quantity field defaults to total",
    batchQuantityField ~= nil and batchQuantityField.value == 47 and batchQuantityField.max == 47,
    batchQuantityField and batchQuantityField.value
)
check("batch deposit sum", ns.Sell:GetDeposit(batchForm) == 1500, ns.Sell:GetDeposit(batchForm))
local batchHeader = ns.UI.sellForm.itemLine:GetText()
check(
    "batch header shows stacks",
    type(batchHeader) == "string" and batchHeader:find("3 stacks", 1, true) ~= nil,
    batchHeader
)
ns.Sell:SetField(batchForm, "unitPrice", 1200)
check("batch total expected", ns.Sell:GetTotal(batchForm) == 56400, ns.Sell:GetTotal(batchForm))
batchForm.selected = 2
ns.UI.sellForm:Render()

calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check("batch single post sent", #(calls.postCommodities or {}) == 1, calls.postCommodities and #calls.postCommodities)
check(
    "batch post passes total quantity",
    calls.postCommodities
        and calls.postCommodities[1].quantity == 47
        and calls.postCommodities[1].duration == 3
        and calls.postCommodities[1].unitPrice == 1200
        and calls.postCommodities[1].location.slot == 1,
    calls.postCommodities and calls.postCommodities[1].quantity
)
check("batch form stays open", ns.UI.sellForm:IsShown() and ns.Sell:IsPosting())
check(
    "sell buttons lock and offer cancel while batch posting",
    ns.UI.sellForm.postButton.disabled
        and ns.UI.sellForm.postButton.label:GetText() == "Posting..."
        and not ns.UI.sellForm.cancelButton.disabled
        and ns.UI.sellForm.cancelButton.label:GetText() == "Cancel Remaining"
)
ns.UI.sellForm.fields[1].__scripts.OnMouseDown(ns.UI.sellForm.fields[1], "LeftButton")
check("clicking a sell field is ignored while posting", not ns.UI:IsPromptOpen())
ns.UI.sellForm.durationOptions[1].__scripts.OnMouseDown(ns.UI.sellForm.durationOptions[1], "LeftButton")
check(
    "clicking a duration option is ignored while posting",
    ns.Sell:GetField(batchForm, "duration").value == 3
        and ns.Sell:GetField(batchForm, "unitPrice").value == 1200
)
ns.UI.sellForm:Key("h")
ns.UI.sellForm:Key("l")
check(
    "h and l are ignored while posting",
    ns.Sell:GetField(batchForm, "duration").value == 3
        and ns.Sell:GetField(batchForm, "unitPrice").value == 1200
)
check(
    "batch progress message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("stack 1 of 3", 1, true) ~= nil,
    ns.UI.messageText
)
check("batch progress panel shown", ns.UI.sellForm.progress:IsShown())
local firstBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "batch progress shows active and pending stacks",
    #firstBatchProgress == 3
        and firstBatchProgress[1].status == "posting"
        and firstBatchProgress[2].status == "pending"
        and firstBatchProgress[3].status == "pending",
    firstBatchProgress[2] and firstBatchProgress[2].status
)
check(
    "batch progress footer has cancel hint",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Sending to auction house", 1, true) ~= nil
        and ns.UI.sellForm.footer:GetText():find("Esc cancel remaining", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
check(
    "sending batch shows no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown()
        and (ns.UI.sellForm.progressState or {}).fraction == 0
        and ns.UI.sellForm.frame:GetScript("OnUpdate") == nil
)
local progressMessageBefore = ns.UI.messageText
local batchSelectedBefore = batchForm.selected
ns.UI.sellForm:Key("Enter")
ns.UI.sellForm:Key("p")
ns.UI.frame:ProtectedClick("post")
check(
    "disabled post macro does not send extra stack",
    #(calls.postCommodities or {}) == 1,
    #calls.postCommodities
)
check("repeat enter does not send extra stack", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
check("repeat enter keeps progress message", ns.UI.messageText == progressMessageBefore, ns.UI.messageText)
ns.UI.sellForm:Key("i")
check("edit blocked while posting", not ns.UI:IsPromptOpen())
ns.UI.sellForm:Key("-")
check(
    "adjust blocked while posting",
    ns.Sell:GetField(batchForm, "quantity").value == 47,
    ns.Sell:GetField(batchForm, "quantity").value
)
ns.UI.sellForm:Key("j")
check("navigation blocked while posting", batchForm.selected == batchSelectedBefore, batchForm.selected)
ns.UI.sellForm:Key("q")
check("q blocked while posting", ns.UI.sellForm:IsShown())

ns.Sell:OnEvent("AUCTION_MULTISELL_START")
check("multisell start sends no extra post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
check("multisell progress sends no extra post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
local secondBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "multisell progress marks first posted and second active",
    #secondBatchProgress == 3
        and secondBatchProgress[1].status == "posted"
        and secondBatchProgress[2].status == "posting"
        and secondBatchProgress[3].status == "pending",
    secondBatchProgress[2] and secondBatchProgress[2].status
)
local multisellProgressState = (ns.UI.sellForm.progressState or {})
check(
    "multisell bar reflects reported progress",
    ns.UI.sellForm.progressBar:IsShown()
        and multisellProgressState.hasProgress
        and math.abs(multisellProgressState.fraction - (20 / 47)) < 0.0001
        and math.abs(
            ns.UI.sellForm.progressBarFill:GetWidth()
                - math.floor(ns.UI.sellForm.progressBar:GetWidth() * (20 / 47))
        ) < 0.01,
    tostring(multisellProgressState.fraction) .. "/" .. tostring(ns.UI.sellForm.progressBarFill:GetWidth())
)
check(
    "batch footer advances to second stack",
    type(ns.UI.sellForm.footer:GetText()) == "string"
        and ns.UI.sellForm.footer:GetText():find("Posting stack 2 of 3", 1, true) ~= nil,
    ns.UI.sellForm.footer:GetText()
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 40, 47)
local thirdBatchProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "multisell progress marks first two posted",
    #thirdBatchProgress == 3
        and thirdBatchProgress[1].status == "posted"
        and thirdBatchProgress[2].status == "posted"
        and thirdBatchProgress[3].status == "posting",
    thirdBatchProgress[3] and thirdBatchProgress[3].status
)
check("batch still posting before last event", ns.Sell:IsPosting() and ns.UI.sellForm:IsShown())
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 47, 47)
check("batch complete closes form", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check("batch progress hides on close", not ns.UI.sellForm.progress:IsShown())
check(
    "batch complete message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("3 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "batch complete sends only one post",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local reducedForm = ns.Sell:GetForm()
check(
    "batch rejects quantity over max",
    not ns.Sell:SetField(reducedForm, "quantity", 48),
    ns.Sell:GetField(reducedForm, "quantity").value
)
check(
    "batch rejects zero quantity",
    not ns.Sell:SetField(reducedForm, "quantity", 0),
    ns.Sell:GetField(reducedForm, "quantity").value
)
check("batch accepts reduced quantity", ns.Sell:SetField(reducedForm, "quantity", 25) == true)
local reducedStacks = ns.Sell:GetFormStacks(reducedForm)
check(
    "batch allocates reduced quantity across stacks",
    #reducedStacks == 2 and reducedStacks[1].quantity == 20 and reducedStacks[2].quantity == 5,
    reducedStacks[1] and reducedStacks[1].quantity .. "/" .. tostring(reducedStacks[2] and reducedStacks[2].quantity)
)
check("reduced batch deposit sum", ns.Sell:GetDeposit(reducedForm) == 1000, ns.Sell:GetDeposit(reducedForm))
ns.Sell:SetField(reducedForm, "unitPrice", 1200)
ns.UI.sellForm:Render()
check("reduced batch total expected", ns.Sell:GetTotal(reducedForm) == 30000, ns.Sell:GetTotal(reducedForm))
local reducedHeader = ns.UI.sellForm.itemLine:GetText()
check(
    "reduced batch header shows effective stacks",
    type(reducedHeader) == "string"
        and reducedHeader:find("2 stacks", 1, true) ~= nil
        and reducedHeader:find("25 items", 1, true) ~= nil,
    reducedHeader
)
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check(
    "reduced batch sends one post with reduced total",
    #(calls.postCommodities or {}) == 1 and calls.postCommodities[1].quantity == 25,
    calls.postCommodities and calls.postCommodities[1] and calls.postCommodities[1].quantity
)
check(
    "reduced batch progress uses effective count",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("stack 1 of 2", 1, true) ~= nil,
    ns.UI.messageText
)
local reducedProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "reduced batch progress shows only effective stacks",
    #reducedProgress == 2 and reducedProgress[1].quantity == 20 and reducedProgress[2].quantity == 5,
    reducedProgress[1] and reducedProgress[1].quantity
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 25)
local reducedMidProgress = (ns.UI.sellForm.progressSnapshot or {})
check(
    "reduced multisell progress marks first stack posted",
    #reducedMidProgress == 2 and reducedMidProgress[1].status == "posted" and reducedMidProgress[2].status == "posting",
    reducedMidProgress[2] and reducedMidProgress[2].status
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 25, 25)
check("reduced batch closes form", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check(
    "reduced batch complete message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("2 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "reduced batch sends no extra post",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local cancelForm = ns.Sell:GetForm()
ns.Sell:SetField(cancelForm, "unitPrice", 1200)
calls.postCommodities = {}
calls.cancelSell = nil
ns.UI.sellForm:Key("Enter")
check("cancel batch sends one post", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
check("cancel batch progress one posted", #(ns.UI.sellForm.progressSnapshot or {}) == 3)
ns.UI.sellForm:Key("Esc")
check("esc calls CancelSell", calls.cancelSell == true)
check("esc closes cancelled batch", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
check(
    "cancel reports partial post",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Posted 1 of 3 stacks; remaining cancelled.", 1, true) ~= nil,
    ns.UI.messageText
)
ns.UI.sellForm:Key("Enter")
ns.Sell:OnEvent("AUCTION_HOUSE_AUCTION_CREATED")
check("cancel sends no remaining stacks", #(calls.postCommodities or {}) == 1, #calls.postCommodities)

do
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(3)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local clickCancelForm = ns.Sell:GetForm()
    ns.Sell:SetField(clickCancelForm, "unitPrice", 1200)
    calls.postCommodities = {}
    calls.cancelSell = nil
    ns.UI.frame:ProtectedClick("post")
    check(
        "post button starts a batch post",
        #(calls.postCommodities or {}) == 1 and ns.Sell:IsPosting(),
        calls.postCommodities and #calls.postCommodities
    )
    check(
        "cancel remaining button is enabled after batch post",
        not ns.UI.sellForm.cancelButton.disabled
            and ns.UI.sellForm.cancelButton.label:GetText() == "Cancel Remaining"
    )
    ns.UI.sellForm.cancelButton.__scripts.OnClick(ns.UI.sellForm.cancelButton, "LeftButton")
    check("cancel remaining button calls CancelSell", calls.cancelSell == true)
    check(
        "cancel remaining button closes cancelled batch",
        not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown()
    )
end

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local partialForm = ns.Sell:GetForm()
ns.Sell:SetField(partialForm, "unitPrice", 1200)
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check(
    "partial failure one post sent",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
ns.Sell:OnEvent("UI_ERROR_MESSAGE", "Test failure")
check("partial failure stops posting", not ns.Sell:IsPosting(), tostring(ns.Sell:IsPosting()))
check("partial failure closes form", not ns.UI.sellForm:IsShown())
check(
    "partial failure message",
    type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Test failure", 1, true) ~= nil
        and ns.UI.messageText:find("1 of 3 stacks posted", 1, true) ~= nil,
    ns.UI.messageText
)
check(
    "no more posts after failure",
    #(calls.postCommodities or {}) == 1,
    calls.postCommodities and #calls.postCommodities
)

ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(3)
ns.UI:Refresh()
ns.UI:PrimaryAction("post")
local queuedForm = ns.Sell:GetForm()
ns.Sell:SetField(queuedForm, "unitPrice", 1200)
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
calls.postCommodities = {}
ns.UI.sellForm:Key("Enter")
check("queued post sends one call", #(calls.postCommodities or {}) == 1, #calls.postCommodities)
local queuedState = (ns.UI.sellForm.progressState or {})
check("queued post phase", queuedState.phase == "queued", queuedState.phase)
check(
    "queued post title",
    type(queuedState.title) == "string" and queuedState.title:find("Queued for auction house", 1, true) ~= nil,
    queuedState.title
)
check(
    "queued post footer",
    type(queuedState.footer) == "string" and queuedState.footer:find("Queued for auction house", 1, true) ~= nil,
    queuedState.footer
)
check(
    "queued post has no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown() and not queuedState.hasProgress and queuedState.fraction == 0
)
local queuedRows = (ns.UI.sellForm.progressSnapshot or {})
check("queued post row label", queuedRows[1] and queuedRows[1].label == "queued", queuedRows[1] and queuedRows[1].label)
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
local sendingState = (ns.UI.sellForm.progressState or {})
check("sent post phase", sendingState.phase == "sending", sendingState.phase)
check(
    "sent post footer",
    type(sendingState.footer) == "string" and sendingState.footer:find("Sending to auction house", 1, true) ~= nil,
    sendingState.footer
)
check(
    "sent post has no fake progress bar",
    not ns.UI.sellForm.progressBar:IsShown() and not sendingState.hasProgress and sendingState.fraction == 0
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 20, 47)
local multiState = (ns.UI.sellForm.progressState or {})
check(
    "multisell progress state",
    multiState.phase == "multisell" and multiState.posted == 20 and multiState.totalReported == 47,
    multiState.phase .. " " .. tostring(multiState.posted) .. "/" .. tostring(multiState.totalReported)
)
check(
    "multisell progress title",
    type(multiState.title) == "string" and multiState.title:find("20 / 47", 1, true) ~= nil,
    multiState.title
)
ns.Sell:OnEvent("AUCTION_MULTISELL_UPDATE", 47, 47)
check("queued flow completes", not ns.Sell:IsPosting() and not ns.UI.sellForm:IsShown())
ns.Throttle:OnEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
ns.Throttle:RefreshReady()

sellBatchEnabled = false
ns.UI.state:SetSearch("")
ns.UI:SetTab("owned")
check(
    "Owned tab hint advertises right click",
    ns.UI.titleBar.hint:GetText():find("right click cancels", 1, true) ~= nil,
    ns.UI.titleBar.hint:GetText()
)
check("owned query sent", calls.queryOwned ~= nil)
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("owned rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
local activeOwned
for index, row in ipairs(ns.UI.state.rows) do
    if row.status == "active" then
        activeOwned = index
    end
end
check("owned active row", activeOwned ~= nil)

-- Owned market status compares live price buckets and removes own listings.
do
    local savedCommodityResults = commodityResults
    local function checkMarket(buckets)
        commodityResults = buckets
        ns.Manage.marketResults = {}
        ns.Manage.marketProbe = nil
        ns.Manage.marketCheckScheduled = false
        ns.UI.state.tab = "owned"
        for _, ownedRow in ipairs(ns.Manage:GetOwnedRows()) do
            if ownedRow.auctionID == 301 then
                ns.Manage:StartMarketProbe(ownedRow)
                break
            end
        end
        ns.Manage:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
        for _, row in ipairs(ns.Manage:GetOwnedRows()) do
            if row.auctionID == 301 then
                return row
            end
        end
    end

    local row = checkMarket({
        { unitPrice = 2000, quantity = 30, containsOwnerItem = true, containsAccountItem = false },
    })
    check(
        "owned row is competitive when another seller matches the price",
        row and row.marketCode == "competitive" and row.marketLabel == "competitive",
        row and row.marketCode
    )
    check(
        "owned details name other quantity at same price",
        row and tostring(row.marketDetail):find("another seller has 10", 1, true) ~= nil,
        row and row.marketDetail
    )
    local cacheKey
    for key, cached in pairs(ns.Manage.marketResults or {}) do
        if cached.buckets then
            cacheKey = key
            break
        end
    end
    local savedCheckedAt = cacheKey and ns.Manage.marketResults[cacheKey].checkedAt
    if cacheKey then
        ns.Manage.marketResults[cacheKey].checkedAt = (GetTime and GetTime() or time()) - 60
    end
    ns.Manage:ApplyOwnedMarket(ns.Manage:GetOwnedRows())
    check(
        "stale market result keeps previous competitive label",
        row and row.marketCode == "competitive",
        row and row.marketCode
    )
    ns.Manage:ResetOwnedMarket()
    check(
        "leaving Owned keeps previous market label",
        row and row.marketCode == "competitive",
        row and row.marketCode
    )
    if cacheKey then
        ns.Manage.marketResults[cacheKey].checkedAt = savedCheckedAt
    end
    ns.Manage:ApplyOwnedMarket(ns.Manage:GetOwnedRows())
    ns.UI:LoadRows(true)
    ns.UI:Refresh()
    local marketIndex
    for index, data in ipairs(ns.UI.state.rows) do
        if data.auctionID == 301 then
            marketIndex = index
        end
    end
    local marketFrame = marketIndex and rowFrameFor(marketIndex)
    check(
        "owned MARKET column shows competitive",
        marketFrame and marketFrame.texts[8]:GetText() == "competitive",
        marketFrame and marketFrame.texts[8]:GetText()
    )

    row = checkMarket({
        { unitPrice = 2000, quantity = 20, containsOwnerItem = true, containsAccountItem = false },
    })
    check("owned row is best deal when bucket is only yours", row and row.marketCode == "best", row and row.marketCode)

    row = checkMarket({
        { unitPrice = 1500, quantity = 5, containsOwnerItem = false, containsAccountItem = false },
        { unitPrice = 2000, quantity = 20, containsOwnerItem = true, containsAccountItem = false },
    })
    check("owned row is undercut by a cheaper other seller", row and row.marketCode == "undercut", row and row.marketCode)
    check("owned undercut names lower price", row and row.marketDetail and row.marketDetail:find("15s", 1, true) ~= nil)

    commodityResults = savedCommodityResults
    ns.Manage.marketResults = {}
    ns.Manage:BuildOwnedRows()
    ns.Manage.marketScan = { active = true, completed = 1, total = 3, paused = true }
    ns.UI:LoadRows(true)
    ns.UI:Refresh()
    check(
        "market scan progress strip shows progress and pause",
        ns.UI.statusBar.left:GetText():find("market scan 1/3", 1, true) ~= nil
            and ns.UI.statusBar.left:GetText():find("paused", 1, true) ~= nil,
        ns.UI.statusBar.left:GetText()
    )
    ns.Manage.marketScan = nil
    ns.UI:Refresh()
    check("market scan strip clears when stopped", ns.UI.statusBar.left:GetText():find("market scan", 1, true) == nil)
end

local cancelBeforeRightClick = calls.cancelAuction
rowMouseDown(activeOwned or 1, "RightButton")
check(
    "right click in Owned opens Blizzard cancel popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID)
        and calls.cancelAuction == cancelBeforeRightClick,
    tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
)
SimulatePopupCancel()
check("cancelling Blizzard popup closes it without addon cancel", __securePopups.CANCEL_AUCTION == nil)
do
    local expectedID = ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "Enter in Owned opens Blizzard cancel popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "Space in Owned opens Blizzard cancel popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "Enter cancels a visual Owned selection through the popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID
            and ns.UI.state.visualAnchor == nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "Space cancels a visual Owned selection through the popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == expectedID
            and ns.UI.state.visualAnchor == nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulatePopupCancel()
end
ns.UI.state:SetCursor(activeOwned or 1)
ns.UI:Refresh()
ns.UI:PrimaryAction("cancel")
check(
    "owned cancel opens Blizzard popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.CANCEL_AUCTION ~= nil
        and __securePopups.CANCEL_AUCTION.data.auctionID == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID)
)
SimulateSecurePopupClick()
check("owned cancel sent", calls.cancelAuction == (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID), calls.cancelAuction)
ns.Manage:OnEvent("AUCTION_CANCELED", (ns.UI.state.rows[activeOwned or 1] and ns.UI.state.rows[activeOwned or 1].auctionID) or 301)

calls.queryBids = nil
calls.queryBidIDs = nil
ns.UI:SetTab("bids")
check("bids query sent", calls.queryBids ~= nil)
check(
    "bids query sends tracked auction ids",
    calls.queryBidIDs ~= nil and #calls.queryBidIDs == 2 and calls.queryBidIDs[1] == 401 and calls.queryBidIDs[2] == 402,
    calls.queryBidIDs and #calls.queryBidIDs
)
check(
    "bids query has no error message",
    ns.Manage.lastError == nil and type(ns.UI.messageText) == "string" and not ns.UI.messageText:find("failed", 1, true),
    tostring(ns.UI.messageText)
)
ns.Manage:OnEvent("BIDS_UPDATED")
flushTimers()
check("bid rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
local outbidIndex
for index, row in ipairs(ns.UI.state.rows) do
    if row.status == "outbid" then
        outbidIndex = index
    end
end
check("outbid row", outbidIndex ~= nil)
ns.UI.state:SetCursor(outbidIndex or 1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:PrimaryAction("bid")
check(
    "bid raise confirm uses Blizzard bid popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BID_AUCTION ~= nil
        and __securePopups.BID_AUCTION.data.auctionID == 402
        and __securePopups.BID_AUCTION.data.bid == 1300
        and calls.placeBid == nil,
    tostring(__securePopups.BID_AUCTION and __securePopups.BID_AUCTION.data.bid)
)
SimulateSecurePopupClick("BID_AUCTION")
check("bid raised", calls.placeBid ~= nil and calls.placeBid.amount == 1300, calls.placeBid and calls.placeBid.amount)
ns.Manage:OnEvent("BIDS_UPDATED")

ns.UI:OnAuctionHouseClosed()
check("closed hides live", not ns.UI:IsShown())

ns.UI:ShowDemo("buy")
check("demo works after live", ns.UI:IsShown() and ns.UI.state.demo)
ns.Commands:Run("b")
check(":b hides ActionHouse", not ns.UI:IsShown())

local probeLines = ns.Compat:Probe(false)
check("probe lines", type(probeLines) == "table" and #probeLines > 10, type(probeLines))
check("probe saved", ns.db.probe ~= nil and ns.db.probe.lines ~= nil)

gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0

ns.db.autoShow = true
ns.UI:OnAuctionHouseShow()
check("shift setup live", ns.UI:IsShown() and not ns.UI.state.demo)
check("shift setup buy", ns.UI.state.tab == "buy", ns.UI.state.tab)

ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("shift buy browse rows", ns.UI.state:GetRowCount() == 2, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent(
    "ITEM_SEARCH_RESULTS_UPDATED",
    { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
)
local detailTimeRow = ns.Auction:GetRows()[1]
itemResults[1].timeLeftSeconds = 9000
ns.Auction:BuildRows()
check(
    "item result prefers exact remaining seconds",
    detailTimeRow and ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time == "2h",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time
)
itemResults[1].timeLeftSeconds = nil
_G.AUCTION_TIME_LEFT3 = "Long"
ns.Auction:BuildRows()
check(
    "item result band maps to 1-based global string",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time == "Long",
    ns.Auction:GetRows()[1] and ns.Auction:GetRows()[1].time
)
_G.AUCTION_TIME_LEFT3 = nil
ns.Auction:BuildRows()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
local buyShiftRow = ns.UI.state:GetSelected()
check("shift buy row link", buyShiftRow and buyShiftRow.itemLink ~= nil, buyShiftRow and buyShiftRow.itemLink)
local buyShiftFrame = ns.UI.list.rowFrames[ns.UI.state.cursor - ns.UI.state.top + 1]
gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift buy tooltip shown", gameTooltip.__shown == true)
check("shift buy tooltip link", gameTooltip.__link == buyShiftRow.itemLink, gameTooltip.__link)
check("shift buy tooltip owner", buyShiftFrame ~= nil and gameTooltip.__owner == buyShiftFrame)
shiftDown = false
ns.UI:UpdateShiftComparison()
check("shift buy tooltip hidden", gameTooltip.__shown == false)
shiftDown = true
ns.UI:OnUpdate(0)
check("shift buy tooltip reshown via update", gameTooltip.__shown == true)
ns.Auction:Back()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
local buyUnlinkedRow = ns.UI.state:GetSelected()
check("shift buy unlinked row", buyUnlinkedRow and not buyUnlinkedRow.itemLink)
ns.UI:UpdateShiftComparison()
check("shift buy unlinked no tooltip", gameTooltip.__shown == false and ns.UI.shiftTooltipRow == nil)
check("shift comparison owns update driver", type(ns.UI.frame:GetScript("OnUpdate")) == "function")
shiftDown = false
ns.UI:OnUpdate(0)
check("idle UI releases update driver", ns.UI.frame:GetScript("OnUpdate") == nil)

-- Regression: buying a lot keeps the current item detail screen, including
-- the original query breadcrumb, instead of jumping back to browse results.
local buyoutDetailKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local function copyItemResult(result)
    local copy = {}
    for key, value in pairs(result) do
        copy[key] = value
    end
    return copy
end

-- Buying the last lot retries once before declaring the item empty.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
local detailLabel = ns.Auction:GetQueryLabel()
check(
    "detail label keeps original search query",
    detailLabel:find("/copper", 1, true) ~= nil and detailLabel:find("Test Item", 1, true) ~= nil,
    detailLabel
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check("buyout regression detail row", #ns.Auction:GetRows() == 1, #ns.Auction:GetRows())
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "buyout regression uses Blizzard buyout popup",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.buyout)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "buyout regression sent",
    calls.placeBid ~= nil and calls.placeBid.auctionID == 201 and calls.placeBid.amount == 300000,
    calls.placeBid and calls.placeBid.amount
)
local savedItemResult = table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
check(
    "buyout regression delays detail refresh after action",
    ns.Auction.mode == "detail" and ns.Auction.pending == nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.Auction.pending)
)
flushTimers(0.5)
check(
    "buyout regression refreshes detail after action",
    ns.Auction.mode == "detail"
        and ns.Auction.pending == "detail"
        and ns.Auction.pendingDetailReason == "action",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "empty post-buyout detail stays on the item",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item",
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. ns.Auction:GetQueryLabel()
)
check(
    "empty post-buyout detail starts verification",
    ns.Auction.pending == nil
        and #ns.Auction:GetRows() == 0
        and ns.UI.state:GetRowCount() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Refreshing listings", 1, true) ~= nil
        and not ns.UI.messageText:find("No lots", 1, true),
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
check(
    "post-buyout verification sends detail query",
    ns.Auction.pending == "detail"
        and ns.Auction.pendingDetailReason == "verify"
        and ns.Auction.mode == "detail",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "verified empty post-buyout detail explains how to leave",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and #ns.Auction:GetRows() == 0
        and ns.Auction:GetQueryLabel() == "/copper > Test Item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("No lots found", 1, true) ~= nil
        and not ns.UI.messageText:find("No lots remaining", 1, true)
        and ns.UI.messageText:find("Backspace", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. tostring(ns.UI.messageText)
)
check("buyout regression keeps query text", ns.Auction:GetQueryText() == "copper", ns.Auction:GetQueryText())
ns.UI:Back()
check(
    "back after empty post-buyout returns to browse",
    ns.Auction.mode == "browse" and ns.Auction:GetQueryLabel() == "/copper" and ns.UI.state:GetRowCount() == 2,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.state:GetRowCount())
)
table.insert(itemResults, 1, savedItemResult)

-- Buying one lot while another remains survives a transient empty update.
local remainingItemResult = copyItemResult(savedItemResult)
remainingItemResult.auctionID = 202
itemResults[1] = savedItemResult
itemResults[2] = remainingItemResult
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check("buyout regression starts with two detail rows", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
flushTimers(0.5)
check(
    "remaining-lot buyout refreshes detail after action",
    ns.Auction.mode == "detail" and ns.Auction.pendingDetailReason == "action",
    tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "transient empty post-buyout update waits for verification",
    ns.Auction.mode == "detail"
        and ns.Auction.pending == nil
        and #ns.Auction:GetRows() == 0
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Refreshing listings", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.messageText)
)
table.insert(itemResults, 1, remainingItemResult)
flushTimers(0.5)
check(
    "transient empty post-buyout verification refreshes detail",
    ns.Auction.pending == "detail" and ns.Auction.pendingDetailReason == "verify",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
check(
    "remaining-lot buyout stays on item detail",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item",
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. ns.Auction:GetQueryLabel()
)
check(
    "remaining-lot buyout shows the other listing",
    #ns.Auction:GetRows() == 1
        and #ns.UI.state.rows == 1
        and ns.UI.state.rows[1].auctionID == 202
        and type(ns.UI.messageText) == "string"
        and not ns.UI.messageText:find("No lots", 1, true),
    tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].auctionID)
)
ns.UI:Back()
check(
    "back after remaining-lot buyout returns to browse",
    ns.Auction.mode == "browse" and ns.UI.state:GetRowCount() == 2,
    tostring(ns.Auction.mode) .. "/" .. tostring(ns.UI.state:GetRowCount())
)
itemResults[1] = savedItemResult
itemResults[2] = nil

-- A post-buyout detail timeout keeps the item screen and asks for a refresh.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
calls.browse = nil
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
flushTimers(0.5)
flushTimers(10)
check(
    "post-buyout detail timeout stays on item detail",
    ns.Auction.mode == "detail"
        and ns.Auction.detail ~= nil
        and calls.browse == nil
        and ns.Auction:GetQueryLabel() == "/copper > Test Item"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("did not respond", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.browse) .. "/" .. tostring(ns.UI.messageText)
)
ns.UI:Back()
table.insert(itemResults, 1, savedItemResult)

-- Navigating away cancels a scheduled post-buyout refresh.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBid = nil
ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
check(
    "single buyout opens Blizzard popup without sending from addon",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 201
        and __securePopups.BUYOUT_AUCTION.data.buyout == 300000
        and calls.placeBid == nil,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
table.remove(itemResults, 1)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 201)
ns.UI:Back()
calls.search = nil
calls.browse = nil
flushTimers(0.5)
check(
    "stale post-buyout refresh is ignored after leaving detail",
    ns.Auction.mode == "browse"
        and calls.search == nil
        and calls.browse == nil
        and ns.Auction.pending == nil,
    tostring(ns.Auction.mode) .. "/" .. tostring(calls.search) .. "/" .. tostring(ns.Auction.pending)
)
table.insert(itemResults, 1, savedItemResult)

-- A non-purchase detail timeout still falls back to the saved results.
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
ns.UI:PrimaryAction()
flushTimers(10)
check(
    "detail timeout restores search results",
    ns.Auction.mode == "browse"
        and ns.Auction.detail == nil
        and ns.UI.state:GetRowCount() == 2
        and ns.Auction:GetQueryLabel() == "/copper"
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("did not respond", 1, true) ~= nil,
    tostring(ns.Auction.mode) .. "/" .. ns.Auction:GetQueryLabel() .. "/" .. tostring(ns.UI.messageText)
)

-- Non-commodity quantity buyout: a row is a price bucket of identical auctions.
local function setItemResults(rows)
    for index = #itemResults, 1, -1 do
        itemResults[index] = nil
    end
    for index, row in ipairs(rows or {}) do
        itemResults[index] = row
    end
end

local function openItemDetail(rows)
    setItemResults(rows)
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    ns.UI:PrimaryAction()
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", buyoutDetailKey)
end

local function purchaseItemResultsRefresh(key)
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key or buyoutDetailKey)
end

-- Buying four items from one 10-item price bucket, not from another price.
local bucket = copyItemResult(savedItemResult)
bucket.auctionID = 300
bucket.quantity = 10
bucket.buyoutAmount = 250
bucket.bidAmount = 200
bucket.containsOwnerItem = false
local otherBucket = copyItemResult(savedItemResult)
otherBucket.auctionID = 310
otherBucket.quantity = 5
otherBucket.buyoutAmount = 300000
otherBucket.containsOwnerItem = false
openItemDetail({ bucket, otherBucket })
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBids = {}
rowMouseDown(1, "RightButton")
check(
    "right click in Buy opens the item quantity prompt",
    ns.UI:IsPromptOpen()
        and ns.UI.prompt.edit:GetText() == "1"
        and not ns.UI.confirm:IsShown()
        and #(calls.placeBids or {}) == 0,
    ns.UI.prompt.edit and ns.UI.prompt.edit:GetText()
)
ns.UI.prompt:Close()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
calls.placeBids = {}
ns.UI:PrimaryAction("buyout")
check(
    "item buyout quantity prompt is prefilled with one",
    ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "1" and not ns.UI.confirm:IsShown(),
    ns.UI.prompt.edit and ns.UI.prompt.edit:GetText()
)
ns.UI.prompt.edit:SetText("11")
ns.UI.prompt:Submit()
check(
    "quantity above selected price bucket is rejected",
    ns.Auction.itemBuyout == nil
        and not ns.UI.confirm:IsShown()
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("exceeds maximum", 1, true) ~= nil
        and #(calls.placeBids or {}) == 0,
    tostring(ns.UI.messageText)
)
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("4")
local preConfirmOpenCount = 0
local savedOpenConfirm = ns.UI.OpenConfirm
ns.UI.OpenConfirm = function(ui, ...)
    preConfirmOpenCount = preConfirmOpenCount + 1
    return savedOpenConfirm(ui, ...)
end
ns.UI.prompt:Submit()
ns.UI.OpenConfirm = savedOpenConfirm
check(
    "bucket buyout goes straight to Blizzard popup without addon confirmation",
    preConfirmOpenCount == 0
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 300
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #(calls.placeBids or {}) == 0,
    tostring(preConfirmOpenCount)
        .. "/"
        .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
check(
    "first bucket buyout opens Blizzard popup without addon PlaceBid",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 300
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #(calls.placeBids or {}) == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "first bucket purchase sent from Blizzard popup",
    #(calls.placeBids or {}) == 1
        and calls.placeBids[1].auctionID == 300
        and calls.placeBids[1].amount == 250,
    calls.placeBids[1] and calls.placeBids[1].amount
)
check(
    "queue shows one buyout popup at a time",
    __securePopups.BUYOUT_AUCTION == nil and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("BIDS_UPDATED")
check(
    "bid update before settlement does not advance the bucket queue",
    #calls.placeBids == 1
        and ns.Auction.itemBuyout ~= nil
        and __securePopups.BUYOUT_AUCTION == nil
        and not ns.UI.confirm:IsShown()
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 300)
check(
    "bucket settlement refreshes the next listing",
    ns.Auction.pending == "detail" and ns.Auction.pendingDetailReason == "buyout-refresh",
    tostring(ns.Auction.pending) .. "/" .. tostring(ns.Auction.pendingDetailReason)
)
bucket.auctionID = 301
purchaseItemResultsRefresh()
check(
    "refreshed bucket row opens next Blizzard buyout popup",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 301
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("second bucket item sent", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 301)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 301)
bucket.auctionID = 302
purchaseItemResultsRefresh()
check(
    "third bucket Blizzard popup targets next auction",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 302
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("third bucket item sent", #calls.placeBids == 3 and calls.placeBids[3].auctionID == 302)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 302)
bucket.auctionID = 303
purchaseItemResultsRefresh()
check(
    "fourth bucket Blizzard popup targets next auction",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 303
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("fourth bucket item sent", #calls.placeBids == 4 and calls.placeBids[4].auctionID == 303)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 303)
check(
    "bucket bulk buyout completes at selected price",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 4
        and calls.placeBids[4].amount == 250
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Bulk buyout complete: 4 items", 1, true) ~= nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()
check("back to browse after bucket purchases", ns.Auction.mode == "browse")

-- Exact 4-auction price bucket at 25s: after each settled purchase the
-- refresh can briefly still return the purchased auctionID; retry the refresh
-- until the next auctionID is available instead of aborting the queue.
do
    local sack = copyItemResult(savedItemResult)
    sack.auctionID = 400
    sack.quantity = 4
    sack.buyoutAmount = 2500
    sack.bidAmount = 2000
    sack.containsOwnerItem = false
    openItemDetail({ sack })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check("4x sack quantity prompt opens", ns.UI:IsPromptOpen(), tostring(ns.UI.messageText))
    ns.UI.prompt.edit:SetText("4")
    ns.UI.prompt:Submit()
    check(
        "4x sack goes straight to first Blizzard popup without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 400
            and __securePopups.BUYOUT_AUCTION.data.buyout == 2500
            and #calls.placeBids == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "4x sack first auction sent",
        #calls.placeBids == 1
            and calls.placeBids[1].auctionID == 400
            and calls.placeBids[1].amount == 2500,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    local sackIDs = { 400, 401, 402, 403 }
    for index = 1, 3 do
        check(
            "4x sack waits for settlement before next popup " .. index,
            __securePopups.BUYOUT_AUCTION == nil and #calls.placeBids == index
        )
        ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", sackIDs[index])
        purchaseItemResultsRefresh()
        check(
            "4x sack stale refresh keeps queue active",
            ns.Auction.itemBuyout ~= nil and __securePopups.BUYOUT_AUCTION == nil,
            tostring(ns.UI.messageText)
        )
        sack.auctionID = sackIDs[index + 1]
        sack.quantity = 4 - index
        purchaseItemResultsRefresh()
        check(
            "4x sack refreshed auction " .. (index + 1) .. " popup opens",
            __securePopups.BUYOUT_AUCTION ~= nil
                and __securePopups.BUYOUT_AUCTION.data.auctionID == sackIDs[index + 1]
                and __securePopups.BUYOUT_AUCTION.data.buyout == 2500
                and #calls.placeBids == index,
            tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
        )
        SimulateSecurePopupClick("BUYOUT_AUCTION")
        check(
            "4x sack auction " .. (index + 1) .. " sent",
            #calls.placeBids == index + 1
                and calls.placeBids[index + 1].auctionID == sackIDs[index + 1]
                and calls.placeBids[index + 1].amount == 2500,
            calls.placeBids[index + 1]
                and (tostring(calls.placeBids[index + 1].auctionID) .. "/" .. tostring(calls.placeBids[index + 1].amount))
        )
    end
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", sackIDs[4])
    check(
        "4x sack bulk buyout completes all four at 25s",
        ns.Auction.itemBuyout == nil
            and #calls.placeBids == 4
            and tostring(ns.UI.messageText):find("Bulk buyout complete: 4 items for 1g", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end

-- Visual mode can buy across different price buckets.
local visualLow = copyItemResult(savedItemResult)
visualLow.auctionID = 320
visualLow.quantity = 1
visualLow.buyoutAmount = 250
visualLow.containsOwnerItem = false
local visualHigh = copyItemResult(savedItemResult)
visualHigh.auctionID = 321
visualHigh.quantity = 1
visualHigh.buyoutAmount = 500
visualHigh.containsOwnerItem = false
openItemDetail({ visualLow, visualHigh })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI.state:StartVisual()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
InputSim.pressKey("b")
check(
    "visual item buy skips quantity prompt and addon confirmation",
    not ns.UI:IsPromptOpen()
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 320
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
check(
    "visual first buyout opens Blizzard popup",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 320
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("visual first purchase sent", #calls.placeBids == 1 and calls.placeBids[1].auctionID == 320)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 320)
purchaseItemResultsRefresh()
check(
    "visual next bucket Blizzard popup becomes ready",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 321
        and __securePopups.BUYOUT_AUCTION.data.buyout == 500
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "visual second purchase uses next price bucket",
    #calls.placeBids == 2 and calls.placeBids[2].auctionID == 321 and calls.placeBids[2].amount == 500,
    calls.placeBids[2] and calls.placeBids[2].amount
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 321)
check("visual bucket buyout completes", ns.Auction.itemBuyout == nil and #calls.placeBids == 2)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Visual item buy includes every available item in the selected buckets.
do
    local visualManyLow = copyItemResult(savedItemResult)
    visualManyLow.auctionID = 322
    visualManyLow.quantity = 2
    visualManyLow.buyoutAmount = 250
    visualManyLow.containsOwnerItem = false
    local visualManyHigh = copyItemResult(savedItemResult)
    visualManyHigh.auctionID = 323
    visualManyHigh.quantity = 1
    visualManyHigh.buyoutAmount = 500
    visualManyHigh.containsOwnerItem = false
    openItemDetail({ visualManyLow, visualManyHigh })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    InputSim.pressKey("B")
    check(
        "visual item buy includes bucket quantities",
        not ns.UI:IsPromptOpen()
            and not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 322
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and #calls.placeBids == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "cancelled visual item buy places no bids",
        #calls.placeBids == 0
            and __securePopups.BUYOUT_AUCTION == nil
            and ns.Auction.itemBuyout == nil
            and not ns.UI.confirm:IsShown(),
        tostring(ns.Auction.itemBuyout)
    )
    ns.UI:Back()
end

local ownPool, ownErr = ns.Auction:GetItemBuyoutPool(bucket, {
    { view = "item", auctionID = 998, status = "yours", buyout = 250, qty = 1 },
})
check("bulk buyout rejects own listing", ownPool == nil and ownErr:find("own", 1, true) ~= nil, ownErr)
local noBuyoutPool, noBuyoutErr = ns.Auction:GetItemBuyoutPool(bucket, {
    { view = "item", auctionID = 999, buyout = 0, qty = 1 },
})
check("bulk buyout rejects missing buyout", noBuyoutPool == nil and noBuyoutErr:find("buyout", 1, true) ~= nil, noBuyoutErr)

-- Failure during refresh of the next listing stops remaining purchases.
local failBucket = copyItemResult(savedItemResult)
failBucket.auctionID = 330
failBucket.quantity = 2
failBucket.buyoutAmount = 250
failBucket.containsOwnerItem = false
openItemDetail({ failBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "failure test buyout popup opens",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 330
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 330)
ns.Auction:OnEvent("UI_ERROR_MESSAGE", "Auction not available.")
check(
    "refresh failure stops remaining bucket purchases",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 1
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("Bulk buyout stopped after 1 of 2 items", 1, true) ~= nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
flushTimers(10)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Throttle wait keeps the refreshed next prompt waiting until ready.
local throttleBucket = copyItemResult(savedItemResult)
throttleBucket.auctionID = 340
throttleBucket.quantity = 2
throttleBucket.buyoutAmount = 250
throttleBucket.containsOwnerItem = false
openItemDetail({ throttleBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "throttle test first popup opens",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 340
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 340)
throttleReady = false
throttleBucket.auctionID = 341
purchaseItemResultsRefresh()
check(
    "throttle wait keeps next bucket popup from opening",
    __securePopups.BUYOUT_AUCTION == nil
        and not ns.UI.confirm:IsShown()
        and ns.Auction.itemBuyout ~= nil
        and ns.Auction.itemBuyout.awaitingConfirm == true
        and #calls.placeBids == 1,
    tostring(ns.UI.messageText)
)
throttleReady = true
ns.Auction:RefreshNextItemBuyoutPromptIfWaiting(ns.Auction.itemBuyout)
check(
    "ready next bucket popup opens after throttle clears",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 341
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("ready next bucket prompt sends second purchase", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 341)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 341)
check("throttled bucket flow completes", ns.Auction.itemBuyout == nil and #calls.placeBids == 2)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Regression: an unconfirmed purchase times out without claiming success.
local fallbackBucket = copyItemResult(savedItemResult)
fallbackBucket.auctionID = 350
fallbackBucket.quantity = 2
fallbackBucket.buyoutAmount = 250
fallbackBucket.containsOwnerItem = false
openItemDetail({ fallbackBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "fallback test popup opens before sending",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 350
        and #calls.placeBids == 0
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("fallback test sent first purchase", #calls.placeBids == 1 and __securePopups.BUYOUT_AUCTION == nil)
flushTimers(1.5)
check(
    "unconfirmed buyout timeout aborts without reporting success",
    ns.Auction.itemBuyout == nil
        and #calls.placeBids == 1
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION == nil
        and type(ns.UI.messageText) == "string"
        and ns.UI.messageText:find("not confirmed", 1, true) ~= nil
        and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
    tostring(ns.UI.messageText)
)
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Confirm off still requires the hardware prompt for later items.
local previousConfirmSetting = ns.db.confirm
ns.db.confirm = "off"
local confirmOffBucket = copyItemResult(savedItemResult)
confirmOffBucket.auctionID = 360
confirmOffBucket.quantity = 2
confirmOffBucket.buyoutAmount = 250
confirmOffBucket.containsOwnerItem = false
openItemDetail({ confirmOffBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
check(
    "confirm off opens secure Blizzard buyout popup for first item",
    not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 360
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 0,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("confirm-off first popup sends first item", #calls.placeBids == 1 and calls.placeBids[1].auctionID == 360)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 360)
confirmOffBucket.auctionID = 361
purchaseItemResultsRefresh()
check(
    "confirm off still opens Blizzard popup for next item",
    __securePopups.BUYOUT_AUCTION ~= nil
        and __securePopups.BUYOUT_AUCTION.data.auctionID == 361
        and __securePopups.BUYOUT_AUCTION.data.buyout == 250
        and #calls.placeBids == 1,
    tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
)
SimulateSecurePopupClick("BUYOUT_AUCTION")
check("confirm-off popup sends second item", #calls.placeBids == 2 and calls.placeBids[2].auctionID == 361)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 361)
check("confirm-off bucket flow completes", ns.Auction.itemBuyout == nil)
ns.db.confirm = previousConfirmSetting
flushTimers(0.5)
purchaseItemResultsRefresh()
ns.UI:Back()

-- Leaving the detail aborts unsent purchases and closes the prompt.
local abortBucket = copyItemResult(savedItemResult)
abortBucket.auctionID = 370
abortBucket.quantity = 2
abortBucket.buyoutAmount = 250
abortBucket.containsOwnerItem = false
openItemDetail({ abortBucket })
calls.placeBids = {}
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
ns.UI:PrimaryAction("buyout")
ns.UI.prompt.edit:SetText("2")
ns.UI.prompt:Submit()
SimulateSecurePopupClick("BUYOUT_AUCTION")
check(
    "abort test sent first item",
    #calls.placeBids == 1 and __securePopups.BUYOUT_AUCTION == nil and ns.Auction.itemBuyout ~= nil
)
ns.UI:Back()
check(
    "leaving detail aborts bucket buyout",
    ns.Auction.itemBuyout == nil
        and ns.Auction.mode == "browse"
        and not ns.UI.confirm:IsShown()
        and __securePopups.BUYOUT_AUCTION == nil,
    tostring(ns.Auction.itemBuyout) .. "/" .. tostring(ns.Auction.mode)
)
ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 370)
check("aborted bucket buyout sends no remaining item", #calls.placeBids == 1)

;(function()
    -- Regression: BIDS_UPDATED alone does not settle a pending buyout.
    local bidsOnlyBucket = copyItemResult(savedItemResult)
    bidsOnlyBucket.auctionID = 380
    bidsOnlyBucket.quantity = 2
    bidsOnlyBucket.buyoutAmount = 250
    bidsOnlyBucket.containsOwnerItem = false
    openItemDetail({ bidsOnlyBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("BIDS_UPDATED")
    local bidsOnlyJob = ns.Auction.itemBuyout
    check(
        "BIDS_UPDATED alone does not complete the bulk buyout",
        bidsOnlyJob ~= nil
            and bidsOnlyJob.succeeded == 0
            and bidsOnlyJob.quantity == 0
            and ns.CancelService.PendingCount(bidsOnlyJob) == 1
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:AbortItemBuyout("test cleanup", false, true)
    ns.UI:Back()

    -- Regression: a completion for an unrelated auction is ignored.
    local wrongIDBucket = copyItemResult(savedItemResult)
    wrongIDBucket.auctionID = 390
    wrongIDBucket.quantity = 2
    wrongIDBucket.buyoutAmount = 250
    wrongIDBucket.containsOwnerItem = false
    openItemDetail({ wrongIDBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 999)
    local wrongIDJob = ns.Auction.itemBuyout
    check(
        "completion for an unrelated auction does not settle pending purchase",
        wrongIDJob ~= nil
            and wrongIDJob.succeeded == 0
            and wrongIDJob.quantity == 0
            and ns.CancelService.PendingCount(wrongIDJob) == 1
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("BIDS_UPDATED")
    check(
        "wrong-auction completion and bid update leave pending purchase",
        ns.Auction.itemBuyout == wrongIDJob
            and wrongIDJob.succeeded == 0
            and wrongIDJob.quantity == 0
            and ns.CancelService.PendingCount(wrongIDJob) == 1
            and #calls.placeBids == 1
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:AbortItemBuyout("test cleanup", false, true)
    ns.UI:Back()

    -- Regression: a blocked protected action aborts the active buyout.
    local blockedBucket = copyItemResult(savedItemResult)
    blockedBucket.auctionID = 395
    blockedBucket.quantity = 2
    blockedBucket.buyoutAmount = 250
    blockedBucket.containsOwnerItem = false
    openItemDetail({ blockedBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    ns.Auction:OnEvent("ADDON_ACTION_BLOCKED", "ActionHouse", "PlaceBid")
    check(
        "blocked action event aborts the active buyout with an error",
        ns.Auction.itemBuyout == nil
            and #calls.placeBids == 1
            and not ns.UI.confirm:IsShown()
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("blocked", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Single-action PlaceBid settles only on a matching purchase completion.
    local singleActionRow = copyItemResult(savedItemResult)
    singleActionRow.auctionID = 399
    singleActionRow.quantity = 1
    singleActionRow.buyoutAmount = 250
    singleActionRow.containsOwnerItem = false
    openItemDetail({ singleActionRow })
    calls.placeBid = nil
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:ConfirmBuyout(ns.UI.state:GetSelected())
    check(
        "single action opens Blizzard buyout popup without addon PlaceBid",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 399
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and calls.placeBid == nil
            and ns.Auction.actionPending == true,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "single action sends buyout from Blizzard popup",
        calls.placeBid ~= nil and calls.placeBid.auctionID == 399 and ns.Auction.actionPending == true,
        calls.placeBid and calls.placeBid.auctionID
    )
    ns.Auction:OnEvent("BIDS_UPDATED")
    check(
        "BIDS_UPDATED does not complete a single auction action",
        ns.Auction.actionPending == true
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Auction action completed", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 399)
    check(
        "single auction action completes on matching purchase event",
        ns.Auction.actionPending == false
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Auction action completed.", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end)()

-- Secure Blizzard BUYOUT_AUCTION popup flow regressions ---------------------
do
    local secureBucket = copyItemResult(savedItemResult)
    secureBucket.auctionID = 500
    secureBucket.quantity = 2
    secureBucket.buyoutAmount = 750
    secureBucket.containsOwnerItem = false
    openItemDetail({ secureBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("2")
    ns.UI.prompt:Submit()
    check(
        "secure buyout opens Blizzard popup for first auction",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 500
            and __securePopups.BUYOUT_AUCTION.data.buyout == 750
            and #(calls.placeBids or {}) == 0,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "addon confirm macro does not call PlaceBid for a secure buyout popup",
        #(calls.placeBids or {}) == 0
            and __securePopups.BUYOUT_AUCTION ~= nil
            and ns.UI.confirm.confirmButton:GetAttribute("macrotext")
                == '/run ActionHouseVimFrame:ProtectedClick("confirm")'
    )
    InputSim.pressKey("y")
    check(
        "keyboard y accepts Blizzard buyout popup through Blizzard OnAccept",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 500
            and calls.placeBids[1].amount == 750
            and __securePopups.BUYOUT_AUCTION == nil
            and ns.Auction.itemBuyout ~= nil,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 500)
    secureBucket.auctionID = 501
    secureBucket.quantity = 1
    purchaseItemResultsRefresh()
    check(
        "second secure buyout popup uses refreshed auction and step price",
        __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 501
            and __securePopups.BUYOUT_AUCTION.data.buyout == 750
            and #calls.placeBids == 1,
        tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "cancelling Blizzard buyout popup stops queue without claiming completion",
        ns.Auction.itemBuyout == nil
            and __securePopups.BUYOUT_AUCTION == nil
            and #calls.placeBids == 1
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("cancelled", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 501)
    check("late completion after popup cancel sends nothing more", #calls.placeBids == 1)
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Controller A confirms the secure popup through the same key path.
    local padBucket = copyItemResult(savedItemResult)
    padBucket.auctionID = 510
    padBucket.quantity = 1
    padBucket.buyoutAmount = 250
    padBucket.containsOwnerItem = false
    openItemDetail({ padBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("1")
    ns.UI.prompt:Submit()
    check(
        "controller test opens Blizzard buyout popup",
        __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 510
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250
            and #(calls.placeBids or {}) == 0
    )
    InputSim.simulateGamepadButton("PAD1")
    check(
        "controller A confirms Blizzard buyout popup once",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 510
            and calls.placeBids[1].amount == 250
            and __securePopups.BUYOUT_AUCTION == nil,
        calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Gamepad:SetActive(false)
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 510)
    check("controller buyout completes on confirmed purchase", ns.Auction.itemBuyout == nil)
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()

    -- Missing Blizzard popup support aborts the queue with a clear error.
    local missingBucket = copyItemResult(savedItemResult)
    missingBucket.auctionID = 520
    missingBucket.quantity = 1
    missingBucket.buyoutAmount = 250
    missingBucket.containsOwnerItem = false
    openItemDetail({ missingBucket })
    calls.placeBids = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("buyout")
    ns.UI.prompt.edit:SetText("1")
    local savedPopupShow = StaticPopup_Show
    StaticPopup_Show = function()
        return nil
    end
    ns.UI.prompt:Submit()
    StaticPopup_Show = savedPopupShow
    check(
        "unavailable Blizzard buyout popup aborts without purchase",
        ns.Auction.itemBuyout == nil
            and #(calls.placeBids or {}) == 0
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("unavailable", 1, true) ~= nil
            and ns.UI.messageText:find("Bulk buyout complete", 1, true) == nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(0.5)
    purchaseItemResultsRefresh()
    ns.UI:Back()
end
setItemResults({ savedItemResult })

ns.Manage.optimisticCancelled = {}
ownedResults[3] = {
    auctionID = 303,
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    quantity = 5,
    bidAmount = 900,
    buyoutAmount = 1800,
    timeLeftSeconds = 3600,
    status = 0,
}
ns.UI:SetTab("owned")
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("shift owned rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())

;(function()
    local function fireEvent(frame, event, ...)
        local handler = frame and frame.__scripts and frame.__scripts.OnEvent
        if handler then
            handler(frame, event, ...)
        end
    end

    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    shiftDown = false
    ns.UI.shiftCompareState = false
    ns.UI:ClearShiftComparison()
    gameTooltip.__shown = false
    gameTooltip.__owner = nil
    gameTooltip.__link = nil
    gameTooltip.__compare = false
    local shiftOwnedRow1 = ns.UI.state.rows[1]
    local shiftOwnedRow2 = ns.UI.state.rows[2]
    local shiftFrame1 = rowFrameFor(1)
    local shiftFrame2 = rowFrameFor(2)
    shiftDown = false
    fireEvent(ns.UI.updateEvents, "MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    check(
        "shift modifier event inspects cursor row without update",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1
            and gameTooltip.__compare == true
            and ns.UI.state.cursor == 1,
        tostring(gameTooltip.__link) .. "/" .. tostring(gameTooltip.__compare)
    )
    shiftDown = true
    rowMouseEnter(2)
    check(
        "shift hover does not replace cursor tooltip",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1,
        tostring(gameTooltip.__link)
    )
    ns.Keymap:OnKey("j", "J")
    check(
        "shift keyboard move updates cursor tooltip",
        ns.UI.state.cursor == 2
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    rowMouseEnter(1)
    local shiftFrameLeave = rowFrameFor(1)
    if shiftFrameLeave and shiftFrameLeave.__scripts.OnLeave then
        shiftFrameLeave.__scripts.OnLeave(shiftFrameLeave)
    end
    check(
        "shift row leave preserves cursor tooltip",
        gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(gameTooltip.__link)
    )
    ns.UI.list.frame.__scripts.OnMouseWheel(ns.UI.list.frame, 1)
    check(
        "shift wheel move updates cursor tooltip",
        ns.UI.state.cursor == 1
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow1.itemLink
            and gameTooltip.__owner == shiftFrame1,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    mouseLeftDown = true
    rowMouseDown(2, "LeftButton")
    rowMouseUp(2, "LeftButton")
    mouseLeftDown = false
    check(
        "shift click updates cursor tooltip",
        ns.UI.state.cursor == 2
            and gameTooltip.__shown == true
            and gameTooltip.__link == shiftOwnedRow2.itemLink
            and gameTooltip.__owner == shiftFrame2,
        tostring(ns.UI.state.cursor) .. "/" .. tostring(gameTooltip.__link)
    )
    shiftDown = false
    fireEvent(ns.UI.updateEvents, "MODIFIER_STATE_CHANGED", "LSHIFT", 0)
    check(
        "shift release hides cursor tooltip",
        gameTooltip.__shown == false
            and gameTooltip.__compare == false
            and ns.UI.shiftCompareState == false
            and ns.UI.frame:GetScript("OnUpdate") == nil,
        tostring(gameTooltip.__shown) .. "/" .. tostring(ns.UI.shiftCompareState)
    )
end)()

ns.UI.state:SetCursor(1)
ns.UI:Refresh()
local ownedShiftRow = ns.UI.state:GetSelected()
check("shift owned row link", ownedShiftRow and ownedShiftRow.itemLink ~= nil, ownedShiftRow and ownedShiftRow.itemLink)
local ownedShiftFrame = ns.UI.list.rowFrames[ns.UI.state.cursor - ns.UI.state.top + 1]
gameTooltip.__shown = false
gameTooltip.__owner = nil
gameTooltip.__link = nil
gameTooltip.__lines = 0
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift owned tooltip shown", gameTooltip.__shown == true)
check("shift owned tooltip link", gameTooltip.__link == ownedShiftRow.itemLink, gameTooltip.__link)
check("shift owned tooltip owner", ownedShiftFrame ~= nil and gameTooltip.__owner == ownedShiftFrame)
shiftDown = false
ns.UI:UpdateShiftComparison()
check("shift owned tooltip hidden", gameTooltip.__shown == false)
shiftDown = true
ns.UI:UpdateShiftComparison()
check("shift owned tooltip reshown", gameTooltip.__shown == true)
local ownedUnlinkedIndex
for index, row in ipairs(ns.UI.state.rows) do
    if not row.itemLink then
        ownedUnlinkedIndex = index
    end
end
check("shift owned unlinked row", ownedUnlinkedIndex ~= nil)
ns.UI.state:SetCursor(ownedUnlinkedIndex)
ns.UI:Refresh()
rowMouseEnter(1)
ns.UI:UpdateShiftComparison()
check(
    "shift owned unlinked cursor ignores linked hover",
    gameTooltip.__shown == false and ns.UI.shiftTooltipRow == nil,
    tostring(gameTooltip.__shown) .. "/" .. tostring(ns.UI.shiftTooltipRow)
)
if rowFrameFor(1).__scripts.OnLeave then
    rowFrameFor(1).__scripts.OnLeave(rowFrameFor(1))
end
shiftDown = false

ns.UI.state:SetCursor(2)
ns.UI:Refresh()
local cancelRow = ns.UI.state:GetSelected()
check("cancel cursor row is active", cancelRow and cancelRow.auctionID == 301, cancelRow and cancelRow.auctionID)
local cursorBeforeCancel = ns.UI.state.cursor
local rowsBeforeCancel = ns.UI.state:GetRowCount()
check("cancel accepted", ns.Manage:CancelOwned(cancelRow) == true)
check(
    "managed cancel opens Blizzard popup",
    __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == cancelRow.auctionID
)
SimulateSecurePopupClick()
for index, info in ipairs(ownedResults) do
    if info.auctionID == cancelRow.auctionID then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("AUCTION_CANCELED", cancelRow.auctionID)
flushTimers()
check("cancel drops row", ns.UI.state:GetRowCount() == rowsBeforeCancel - 1, ns.UI.state:GetRowCount())
check("cancel keeps cursor", ns.UI.state.cursor == cursorBeforeCancel, ns.UI.state.cursor)

calls.ownedInfoCalls = 0
calls.canCancelCalls = 0
calls.cancelCostCalls = 0
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
ns.Manage:OnEvent("AUCTION_CANCELED", 302)
flushTimers()
check(
    "cancel events coalesce into one owned rebuild",
    calls.ownedInfoCalls == #ownedResults,
    tostring(calls.ownedInfoCalls) .. "/" .. tostring(#ownedResults)
)
check(
    "cancel eligibility is lazy per selected row",
    calls.canCancelCalls <= 1 and calls.cancelCostCalls <= 1,
    tostring(calls.canCancelCalls) .. "/" .. tostring(calls.cancelCostCalls)
)
check("previous cancel pin cleared", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

ns.Manage.ownedTerminal = {}
ns.Manage.ownedSnapshots = {}
ns.Manage.ownedPendingByName = {}
ns.Manage.ownedNotices = {}
ownedResults = {
    {
        auctionID = 501,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        quantity = 1,
        bidAmount = 1000,
        buyoutAmount = 2000,
        timeLeftSeconds = 3000,
        status = 0,
        bidder = nil,
    },
    {
        auctionID = 502,
        itemKey = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2771",
        quantity = 1,
        bidAmount = 2000,
        buyoutAmount = 4000,
        timeLeftSeconds = 2000,
        status = 0,
        bidder = nil,
    },
    {
        auctionID = 503,
        itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
        itemLink = "item:2770",
        quantity = 1,
        bidAmount = 3000,
        buyoutAmount = 6000,
        timeLeftSeconds = 1000,
        status = 0,
        bidder = nil,
    },
}
ns.UI:SetTab("owned")
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("pin fixture rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
local pinCancelRow = ns.UI.state:GetSelected()
check("pin cancel row", pinCancelRow and pinCancelRow.auctionID == 502, pinCancelRow and pinCancelRow.auctionID)
local pinCursor = ns.UI.state.cursor
check("pin cancel accepted", ns.Manage:CancelOwned(pinCancelRow) == true)
check(
    "pin created",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 502,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)
SimulateSecurePopupClick()

ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("pin keeps cursor while auction present", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)
check(
    "pin survives refresh while auction present",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 502,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)

for index, info in ipairs(ownedResults) do
    if info.auctionID == 502 then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("pin keeps cursor on settling refresh", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)
check(
    "pin cleared once auction gone",
    ns.Manage.cancelPin == nil,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)

ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers(0)
check("ordinary refresh preserves cursor after pin cleared", ns.UI.state.cursor == pinCursor, ns.UI.state.cursor)

ns.Manage:OnEvent("AUCTION_CANCELED", 502)
flushTimers()
ns.UI.state:SetCursor(2)
ns.UI:Refresh()
local expiryCancelRow = ns.UI.state:GetSelected()
check(
    "expiry cancel row",
    expiryCancelRow and expiryCancelRow.auctionID == 501,
    expiryCancelRow and expiryCancelRow.auctionID
)
check("expiry cancel accepted", ns.Manage:CancelOwned(expiryCancelRow) == true)
SimulateSecurePopupClick()
advanceTime(21)
for index, info in ipairs(ownedResults) do
    if info.auctionID == 501 then
        table.remove(ownedResults, index)
        break
    end
end
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
flushTimers()
check("long delayed cancel keeps cursor after row removed", ns.UI.state.cursor == 1, ns.UI.state.cursor)
check("long delayed pin clears once auction gone", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

ns.Manage:OnEvent("AUCTION_CANCELED", 501)
flushTimers()
ns.UI.state:SetCursor(1)
ns.UI:Refresh()
local tabCancelRow = ns.UI.state:GetSelected()
check("tab switch cancel row", tabCancelRow and tabCancelRow.auctionID == 503, tabCancelRow and tabCancelRow.auctionID)
check("tab switch cancel accepted", ns.Manage:CancelOwned(tabCancelRow) == true)
SimulateSecurePopupClick()
check(
    "tab switch pin active",
    ns.Manage.cancelPin ~= nil and ns.Manage.cancelPin.auctionID == 503,
    ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID
)
ns.UI:SetTab("buy")
check("tab switch clears pin", ns.Manage.cancelPin == nil, ns.Manage.cancelPin and ns.Manage.cancelPin.auctionID)

calls.ownedInfoCalls = 0
ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
ns.Manage:OnEvent("AUCTION_CANCELED", 503)
flushTimers()
check("owned events do not rebuild while on buy tab", calls.ownedInfoCalls == 0, calls.ownedInfoCalls)

local originalSetColumns = ns.UI.List.SetColumns
local setColumnsCalls = 0
ns.UI.List.SetColumns = function(list, spec)
    setColumnsCalls = setColumnsCalls + 1
    return originalSetColumns(list, spec)
end
ns.UI:Refresh()
ns.UI:Refresh()
ns.UI.List.SetColumns = originalSetColumns
check("refresh reuses unchanged list columns", setColumnsCalls == 0, setColumnsCalls)

local themeNames = table.concat(ns.Theme:GetNames(), ",")
check(
    "theme names include all themes",
    themeNames:find("midnight", 1, true) ~= nil
        and themeNames:find("parchment", 1, true) ~= nil
        and themeNames:find("highcontrast", 1, true) ~= nil
        and themeNames:find("nord", 1, true) ~= nil
        and themeNames:find("espresso", 1, true) ~= nil
        and themeNames:find("catppuccin-mocha", 1, true) ~= nil
        and themeNames:find("catppuccin-macchiato", 1, true) ~= nil
        and themeNames:find("catppuccin-frappe", 1, true) ~= nil
        and themeNames:find("catppuccin-latte", 1, true) ~= nil
        and themeNames:find("dracula", 1, true) ~= nil
        and themeNames:find("gruvbox-dark", 1, true) ~= nil
        and themeNames:find("tokyo-night", 1, true) ~= nil
        and themeNames:find("rose-pine", 1, true) ~= nil
        and themeNames:find("stormwind", 1, true) ~= nil
        and themeNames:find("orgrimmar", 1, true) ~= nil
        and themeNames:find("moonglade", 1, true) ~= nil
        and themeNames:find("icecrown", 1, true) ~= nil
        and themeNames:find("fel", 1, true) ~= nil
        and themeNames:find("molten-core", 1, true) ~= nil
        and themeNames:find("flash-bang", 1, true) ~= nil
        and themeNames:find("sap", 1, true) ~= nil
        and themeNames:find("literally-me", 1, true) ~= nil
        and themeNames:find("kenergy", 1, true) ~= nil
        and themeNames:find("blade-runner-2049", 1, true) ~= nil
        and themeNames:find("duskwood", 1, true) ~= nil
        and themeNames:find("ironforge", 1, true) ~= nil
        and themeNames:find("thunder-bluff", 1, true) ~= nil
        and themeNames:find("zandalar", 1, true) ~= nil
        and themeNames:find("elwynn", 1, true) ~= nil
        and themeNames:find("dalaran", 1, true) ~= nil
        and themeNames:find("blackrock-spire", 1, true) ~= nil
        and themeNames:find("ungoro", 1, true) ~= nil
        and themeNames:find("murloc", 1, true) ~= nil
        and themeNames:find("hearthstone-inn", 1, true) ~= nil
        and themeNames:find("kanagawa", 1, true) ~= nil
        and themeNames:find("everforest", 1, true) ~= nil
        and themeNames:find("solarized-light", 1, true) ~= nil
        and themeNames:find("capuchin", 1, true) == nil,
    themeNames
)
for _, themeName in ipairs(ns.Theme:GetNames()) do
    local palette = ns.Theme:GetPalette(themeName)
    check(
        "theme palette contrast keys " .. themeName,
        palette ~= nil and palette.dim ~= nil and palette.selectedText ~= nil
    )
end
local roseQuality = ns.Theme:GetPalette("rose-pine").quality
check(
    "theme quality keyed from zero",
    roseQuality ~= nil and roseQuality[0] ~= nil and roseQuality[1] ~= nil and roseQuality[0][2] ~= roseQuality[1][2],
    roseQuality and roseQuality[1] and roseQuality[1][2]
)
check(
    "rose-pine uncommon quality is green",
    roseQuality ~= nil
        and roseQuality[2] ~= nil
        and roseQuality[2][2] > roseQuality[2][1]
        and roseQuality[2][2] > roseQuality[2][3],
    roseQuality and roseQuality[2] and roseQuality[2][2]
)
local NEW_THEME_NAMES = {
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
local function themeLuminance(color)
    local function channel(value)
        if value <= 0.03928 then
            return value / 12.92
        end
        return ((value + 0.055) / 1.055) ^ 2.4
    end
    return (0.2126 * channel(color[1])) + (0.7152 * channel(color[2])) + (0.0722 * channel(color[3]))
end
local function themeContrast(foreground, background)
    local first, second = themeLuminance(foreground), themeLuminance(background)
    if first < second then
        first, second = second, first
    end
    return (first + 0.05) / (second + 0.05)
end
local function themeComposite(foreground, background)
    local alpha = foreground[4] or 1
    return {
        (foreground[1] * alpha) + (background[1] * (1 - alpha)),
        (foreground[2] * alpha) + (background[2] * (1 - alpha)),
        (foreground[3] * alpha) + (background[3] * (1 - alpha)),
        1,
    }
end
for _, themeName in ipairs(NEW_THEME_NAMES) do
    local palette = ns.Theme:GetPalette(themeName)
    check("new theme exists " .. themeName, palette ~= nil and ns.Theme:GetDisplayName(themeName) ~= themeName)
    check(
        "new theme readable text " .. themeName,
        themeContrast(palette.text, palette.panelBg) >= 4.5
            and themeContrast(palette.dim, palette.panelBg) >= 4.5
            and themeContrast(palette.gold, palette.titleBg) >= 4.5,
        themeName
    )
    check(
        "new theme readable selection " .. themeName,
        themeContrast(palette.selectedText, themeComposite(palette.cursorFill, palette.rowStripe2)) >= 4.5,
        themeName
    )
    if palette.quality then
        for quality = 0, 7 do
            check(
                "new theme quality complete " .. themeName .. " " .. quality,
                palette.quality[quality] ~= nil and themeContrast(palette.quality[quality], palette.panelBg) >= 4.0
            )
        end
    end
end
check(
    "theme display names with spaces resolve",
    ns.Theme:IsValid("Flash Bang")
        and ns.Theme:IsValid("Molten Core")
        and ns.Theme:IsValid("Literally Me")
        and ns.Theme:IsValid("Blade Runner 2049")
        and ns.Theme:IsValid("Thunder Bluff")
        and ns.Theme:IsValid("Blackrock Spire")
        and ns.Theme:IsValid("Un'Goro Crater")
        and ns.Theme:IsValid("Hearthstone Inn")
        and ns.Theme:IsValid("Solarized Light")
)
check(
    "theme aliases resolve",
    ns.Theme:IsValid("flashbang")
        and ns.Theme:IsValid("gosling")
        and ns.Theme:IsValid("drive")
        and ns.Theme:IsValid("ken")
        and ns.Theme:IsValid("barbie")
        and ns.Theme:IsValid("br2049")
        and ns.Theme:IsValid("blackrock")
        and ns.Theme:IsValid("ungoro-crater")
        and ns.Theme:IsValid("un'goro")
        and ns.Theme:IsValid("crater")
        and ns.Theme:IsValid("hearthstone")
        and ns.Theme:IsValid("inn")
        and ns.Theme:IsValid("solarized")
        and ns.Theme:IsValid("sol-light")
)
local midnightBg = ns.Theme:Current().bg[1]
ns.Commands:Run("theme espresso")
check("espresso theme applied", ns.Theme:Name() == "espresso" and ns.db.theme == "espresso", ns.Theme:Name())
check("espresso changes palette", ns.Theme:Current().bg[1] ~= midnightBg)
ns.Commands:Run("theme capuchin")
check("legacy capuchin alias removed", ns.Theme:Name() == "espresso" and ns.db.theme == "espresso", ns.Theme:Name())
check(
    "legacy alias rejected as unknown",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown theme", 1, true) ~= nil,
    ns.UI.messageText
)
ns.db.theme = "capuchin"
ns.Theme:Init()
check(
    "saved capuchin migrates to espresso",
    ns.Theme:Name() == "espresso" and ns.db.theme == "espresso",
    tostring(ns.Theme:Name()) .. "/" .. tostring(ns.db.theme)
)
ns.Commands:Run("set theme=parchment")
check("set theme parchment", ns.Theme:Name() == "parchment" and ns.db.theme == "parchment", ns.Theme:Name())
check("parchment is light", ns.Theme:Current().bg[1] > 0.5, ns.Theme:Current().bg[1])
ns.Commands:Run("theme not-a-theme")
check("invalid theme rejected", ns.Theme:Name() == "parchment" and ns.db.theme == "parchment", ns.Theme:Name())
check(
    "invalid theme message",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown theme", 1, true) ~= nil,
    ns.UI.messageText
)

ns.Commands:Run("theme catppuccin-mocha")
check("catppuccin mocha dark", ns.Theme:Name() == "catppuccin-mocha" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-macchiato")
check("catppuccin macchiato applied", ns.Theme:Name() == "catppuccin-macchiato" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-frappe")
check("catppuccin frappe applied", ns.Theme:Name() == "catppuccin-frappe" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme catppuccin-latte")
check(
    "catppuccin latte light",
    ns.Theme:Name() == "catppuccin-latte" and ns.Theme:Current().bg[1] > 0.5,
    ns.Theme:Current().bg[1]
)
ns.Commands:Run("theme dracula")
check("dracula theme applied", ns.Theme:Name() == "dracula" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme gruvbox-dark")
check("gruvbox dark theme applied", ns.Theme:Name() == "gruvbox-dark" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme tokyo-night")
check("tokyo night theme applied", ns.Theme:Name() == "tokyo-night" and ns.Theme:Current().bg[1] < 0.5)
ns.Commands:Run("theme rose-pine")
check("rose pine theme applied", ns.Theme:Name() == "rose-pine" and ns.Theme:Current().bg[1] < 0.5)

for _, themeName in ipairs(NEW_THEME_NAMES) do
    ns.Commands:Run("theme " .. themeName)
    check("new theme applies " .. themeName, ns.Theme:Name() == themeName and ns.db.theme == themeName)
end
ns.Commands:Run("theme flash bang")
check(
    "flash bang display name applies",
    ns.Theme:Name() == "flash-bang" and ns.db.theme == "flash-bang",
    ns.Theme:Name()
)
check(
    "flash bang command fires gag",
    ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "flash" and ns.UI.themeEffects.flash.__shown,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
local flashPeak = ns.UI.themeGag.peak
ns.UI:OnUpdate(0.14)
check(
    "flash bang gag fades",
    ns.UI.themeGag ~= nil and ns.UI.themeEffects.flash.__color[4] < flashPeak,
    ns.UI.themeEffects.flash.__color[4]
)
ns.UI:OnUpdate(0.2)
check("flash bang gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.flash.__shown)

ns.Commands:Run("theme sap")
check(
    "sap applies with gag",
    ns.Theme:Name() == "sap" and ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "sap",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(0.2)
check(
    "sap gag drifts without hijacking status",
    ns.UI.themeGag ~= nil
        and ns.UI.themeEffects.zzz[1].__shown
        and ns.UI.messageText == "theme = sap"
        and not ns.UI.themePicker:IsShown(),
    ns.UI.messageText
)
ns.UI:OnUpdate(2)
check("sap gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.zzz[1].__shown)

ns.Commands:Run("theme murloc")
check(
    "murloc applies with bubble gag",
    ns.Theme:Name() == "murloc" and ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "murloc",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(0.35)
check(
    "murloc bubbles rise without hijacking status",
    ns.UI.themeGag ~= nil and ns.UI.themeEffects.bubbles[2].__shown and ns.UI.messageText == "theme = murloc",
    ns.UI.messageText
)
ns.UI:OnUpdate(2)
check("murloc gag clears", ns.UI.themeGag == nil and not ns.UI.themeEffects.bubbles[2].__shown)

ns.Commands:Run("theme hearthstone-inn")
check(
    "hearthstone inn is static",
    ns.Theme:Name() == "hearthstone-inn" and ns.UI.themeGag == nil and ns.UI.messageText == "theme = hearthstone-inn",
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("theme thunder bluff")
check("thunder bluff display name applies", ns.Theme:Name() == "thunder-bluff", ns.Theme:Name())
ns.Commands:Run("theme un'goro crater")
check("un'goro display name applies", ns.Theme:Name() == "ungoro", ns.Theme:Name())
ns.Commands:Run("theme solarized")
check("solarized alias applies", ns.Theme:Name() == "solarized-light", ns.Theme:Name())

ns.Commands:Run("theme midnight")
ns.Commands:Run("theme")
local flashIndex
for index, themeName in ipairs(ns.Theme:GetNames()) do
    if themeName == "flash-bang" then
        flashIndex = index
        break
    end
end
local serialBeforePreview = ns.UI.themeGagSerial
ns.UI.themePicker:Select(flashIndex)
check(
    "theme preview stays silent",
    ns.Theme:Name() == "flash-bang" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialBeforePreview,
    tostring(ns.Theme:Name()) .. "/" .. tostring(ns.UI.themeGagSerial)
)
ns.UI.themePicker:Apply()
check(
    "theme picker commit fires gag once",
    ns.UI.themeGag ~= nil and ns.UI.themeGag.kind == "flash" and ns.UI.themeGagSerial == serialBeforePreview + 1,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.UI:OnUpdate(1)

ns.Commands:Run("set gags=off")
check("gags off setting", ns.db.themeGags == false and ns.UI.messageText == "gags = off", ns.UI.messageText)
local serialWithGagsOff = ns.UI.themeGagSerial
ns.Commands:Run("theme murloc")
check(
    "gags off suppresses murloc effects",
    ns.Theme:Name() == "murloc" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialWithGagsOff,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("theme flash-bang")
check(
    "gags off suppresses effects",
    ns.Theme:Name() == "flash-bang" and ns.UI.themeGag == nil and ns.UI.themeGagSerial == serialWithGagsOff,
    ns.UI.themeGag and ns.UI.themeGag.kind
)
ns.Commands:Run("set gags=on")
check("gags on setting", ns.db.themeGags == true and ns.UI.messageText == "gags = on", ns.UI.messageText)

ns.Commands:Run("theme midnight")
check("theme restored to midnight", ns.Theme:Name() == "midnight" and ns.db.theme == "midnight")
ns.Commands:Run("theme")
check(
    "theme command opens picker",
    ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME" and ns.UI.themePicker.selected == 1,
    tostring(ns.UI.themePicker:IsShown()) .. "/" .. tostring(ns.UI.state.mode)
)
ns.UI.themePicker:Key("G")
check("theme picker G selects last", ns.UI.themePicker.selected == #ns.Theme:GetNames())
check(
    "highlighting theme switches live",
    ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light" and ns.db.theme == "solarized-light",
    ns.Theme:Name()
)
check("theme picker renders window", #ns.UI.themePicker.names == #ns.Theme:GetNames())
ns.UI.themePicker:Key("Enter")
check(
    "theme picker applies selected",
    not ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light" and ns.db.theme == "solarized-light",
    ns.Theme:Name()
)
ns.Commands:Run("theme")
ns.UI.themePicker:Key("Space")
check(
    "theme picker applies selected with Space",
    not ns.UI.themePicker:IsShown() and ns.Theme:Name() == "solarized-light",
    ns.Theme:Name()
)
ns.Commands:Run("theme")
check(
    "theme picker preselects current",
    ns.UI.themePicker:IsShown() and ns.UI.themePicker.selected == #ns.Theme:GetNames(),
    ns.UI.themePicker.selected
)
ns.UI.themePicker:Key("k")
check("theme picker k switches live", ns.UI.themePicker:IsShown() and ns.Theme:Name() == "everforest", ns.Theme:Name())
ns.UI.themePicker:Key("Esc")
check(
    "theme picker escape leaves highlighted theme",
    not ns.UI.themePicker:IsShown() and ns.UI.state.mode == "NORMAL" and ns.Theme:Name() == "everforest",
    ns.Theme:Name()
)
ns.Commands:Run("theme midnight")
check("theme restored again", ns.Theme:Name() == "midnight")

ns.Commands:Run("theme create mytheme from nord")
check(
    "custom theme created",
    ns.Theme:Name() == "mytheme"
        and ns.db.theme == "mytheme"
        and ns.db.customThemes.mytheme ~= nil
        and ns.db.customThemes.mytheme.base == "nord",
    ns.Theme:Name()
)
check("custom theme listed", ns.Theme:IsValid("mytheme") and not ns.Theme:IsBuiltin("mytheme"))
local nordBg = ns.Theme:GetPalette("nord").bg[1]
ns.Commands:Run("theme set mytheme bg #101820")
check(
    "custom theme color set",
    ns.Theme:Current().bg[1] < nordBg and ns.Theme:Current().bg[1] < 0.1,
    ns.Theme:Current().bg[1]
)
ns.Commands:Run("theme set mytheme nope #101820")
check(
    "custom theme invalid slot rejected",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Unknown color slot", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme set mytheme text notacolor")
check(
    "custom theme invalid color rejected",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Invalid color", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme delete nord")
check(
    "built-in theme cannot be deleted",
    type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cannot delete built-in", 1, true) ~= nil,
    ns.UI.messageText
)
ns.Commands:Run("theme delete mytheme")
check(
    "custom theme deleted and fallback",
    ns.db.customThemes.mytheme == nil and ns.Theme:Name() == "midnight",
    ns.Theme:Name()
)

ns.Commands:Run("theme")
ns.UI.themePicker:Key("c")
check("picker custom prompt open", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("myui")
ns.UI.prompt:Submit()
check(
    "picker created custom theme",
    ns.db.customThemes.myui ~= nil and ns.Theme:Name() == "myui" and ns.UI.themePicker:IsShown(),
    ns.Theme:Name()
)
ns.UI.themePicker:Key("e")
check(
    "picker editor opened",
    ns.UI.themePicker.view == "editor" and ns.UI.themePicker.editThemeName == "myui",
    ns.UI.themePicker.view
)
ns.UI.themePicker:Key("Space")
check("editor color prompt open from Space", ns.UI:IsPromptOpen())
ns.UI.prompt.edit:SetText("#112233")
ns.UI.prompt:Submit()
check(
    "editor changed color",
    type(ns.db.customThemes.myui.colors.bg) == "string" and ns.db.customThemes.myui.colors.bg:sub(1, 7) == "#112233",
    ns.db.customThemes.myui.colors.bg
)
ns.UI.themePicker:Key("r")
check("editor reset color", ns.db.customThemes.myui.colors.bg == nil)
for _, handler in ipairs((ns.UI.themePicker.frame.__hooks and ns.UI.themePicker.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.themePicker.frame, "MiddleButton")
end
check("middle click returns editor to themes", ns.UI.themePicker.view == "themes" and ns.UI.themePicker:IsShown())
flushTimers()
for _, handler in ipairs((ns.UI.themePicker.frame.__hooks and ns.UI.themePicker.frame.__hooks.OnMouseDown) or {}) do
    handler(ns.UI.themePicker.frame, 3)
end
check("middle click closes theme picker after editor flow", not ns.UI.themePicker:IsShown())
ns.Commands:Run("theme")
ns.UI.themePicker:Key("Delete")
check("delete custom confirm shown", ns.UI.confirm:IsShown())
ns.UI.confirm:Resolve(true)
check("picker deleted custom theme", ns.db.customThemes.myui == nil and ns.Theme:Name() == "midnight", ns.Theme:Name())
ns.UI.themePicker:Key("Esc")

ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("theme midnight")
ns.UI.prompt:Submit()
ns.UI:OpenCommand()
ns.UI.prompt:RefreshSuggestion()
check(
    "command history ghost suggestion",
    ns.UI.prompt.suggestionCandidate == "theme midnight",
    ns.UI.prompt.suggestionCandidate
)
ns.UI.prompt.edit:SetText("the")
ns.UI.prompt:RefreshSuggestion()
check(
    "command history prefix suggestion",
    ns.UI.prompt.suggestionCandidate == "theme midnight",
    ns.UI.prompt.suggestionCandidate
)
ns.UI.prompt:Complete(1)
check("command history tab accepts", ns.UI.prompt.edit:GetText() == "theme midnight", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Complete(-1)
check("command history shift-tab restores", ns.UI.prompt.edit:GetText() == "the", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()
ns.UI:OpenCommand()
ns.UI.prompt.edit:SetText("prob")
ns.UI.prompt:RefreshSuggestion()
ns.UI.prompt:Complete(1)
check("command completion fallback works", ns.UI.prompt.edit:GetText() == "probe", ns.UI.prompt.edit:GetText())
ns.UI.prompt:Close()

-- Scan lock and unlocked scan indicator.
ns.Compat.ahOpen = true
ns.UI:ShowReal({ favorites = false })
local scanListener
local scanFrame = {
    doingFullScan = false,
    InitiateScan = function(self)
        self.doingFullScan = true
    end,
}
local replicateFrame = {
    inProgress = false,
    CanInitiate = function()
        return true
    end,
    InitiateScan = function(self)
        self.inProgress = true
    end,
}
_G.Auctionator = {
    State = {
        IncrementalScanFrameRef = scanFrame,
        FullScanFrameRef = replicateFrame,
    },
    Config = {
        Options = { REPLICATE_SCAN = "replicate" },
        Get = function()
            return false
        end,
    },
    EventBus = {
        Register = function(_, listener)
            scanListener = listener
        end,
    },
}

ns.UI:OpenCommand()
check("scan test prompt opened", ns.UI:IsPromptOpen())
local scanStartOk = ns.Scan:Start("incremental")
check("scan test started", scanStartOk == true)
ns.UI:SyncScanState()
check("scan lock closes open prompt", not ns.UI:IsPromptOpen())
check("scan lock shows overlay", ns.UI.scanOverlay:IsShown())
check("scan lock shows mouse shield", ns.UI.scanShield:IsShown())
check("scan lock blocks actions", ns.UI:IsScanLocked() == true)
check(
    "scan lock title badge",
    ns.UI.titleBar.badge:GetText():find("SCANNING", 1, true) ~= nil,
    ns.UI.titleBar.badge:GetText()
)

local cursorBeforeScanKey = ns.UI.state.cursor
ns.Keymap:OnKey("j", "J")
check("scan lock blocks movement key", ns.UI.state.cursor == cursorBeforeScanKey)
ns.Keymap:OnKey("/", "/")
check("scan lock blocks search prompt", not ns.UI:IsPromptOpen())
ns.Commands:Run("more")
check(
    "scan lock blocks commands",
    tostring(ns.UI.messageText):find("Scan lock active", 1, true) ~= nil,
    ns.UI.messageText
)
local queryBeforeScanAction = ns.Auction.queryText
ns.Auction:Search("copper ore")
check("scan lock blocks service search", ns.Auction.queryText == queryBeforeScanAction)

local scanSessionBeforeDismiss = ns.Scan:GetSnapshot().session
ns.Keymap:OnKey("Esc", "ESCAPE")
check("scan Esc unlocks controls", ns.UI:IsScanLocked() == false)
check("scan Esc hides overlay", not ns.UI.scanOverlay:IsShown())
check("scan Esc hides mouse shield", not ns.UI.scanShield:IsShown())
check("scan Esc keeps scan running", ns.Scan:GetSnapshot().running == true)
check(
    "scan Esc keeps session",
    ns.Scan:GetSnapshot().session == scanSessionBeforeDismiss,
    ns.Scan:GetSnapshot().session
)
check(
    "scan unlocked message",
    tostring(ns.UI.messageText):find("continues in the background", 1, true) ~= nil,
    ns.UI.messageText
)

scanListener:ReceiveEvent("full_incremental_scan_progress", 0.5)
ns.UI:SyncScanState()
check("scan progress does not relock dismissed session", not ns.UI.scanOverlay:IsShown() and not ns.UI:IsScanLocked())
check(
    "scan unlocked indicator stays visible",
    ns.UI.titleBar.badge:GetText():find("SCANNING 50% (UNLOCKED)", 1, true) ~= nil,
    ns.UI.titleBar.badge:GetText()
)
local cursorBeforeUnlockedKey = ns.UI.state.cursor
ns.Keymap:OnKey("j", "J")
check("scan unlocked movement works", ns.UI.state.cursor ~= cursorBeforeUnlockedKey)

scanFrame.doingFullScan = false
scanListener:ReceiveEvent("full_incremental_scan_complete")
ns.UI:SyncScanState()
check("scan completion clears lock", not ns.UI:IsScanLocked() and not ns.UI.scanOverlay:IsShown())
check(
    "scan completion removes badge",
    ns.UI.titleBar.badge:GetText() == "" and not ns.UI.titleBar.badge:IsShown(),
    ns.UI.titleBar.badge:GetText()
)

check("scan second start", ns.Scan:Start("incremental") == true)
ns.UI:SyncScanState()
check("scan new session locks again", ns.UI:IsScanLocked() and ns.UI.scanOverlay:IsShown())
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:SyncScanState()
check("scan external poll completion unlocks", not ns.UI:IsScanLocked())

scanFrame.doingFullScan = true
ns.UI:SyncScanState()
check("scan detects externally started scan", ns.UI:IsScanLocked() and ns.UI.scanOverlay:IsShown())
ns.Scan:OnAuctionHouseClosed()
ns.UI:SyncScanState()
scanFrame.doingFullScan = false
check("scan AH close cleans up lock", not ns.UI:IsScanLocked() and not ns.UI.scanOverlay:IsShown())

ns.UI:ShowDemo("buy")
scanFrame.doingFullScan = true
ns.UI:SyncScanState()
check("scan demo mode has no lock", not ns.UI.scanOverlay:IsShown() and not ns.UI:IsScanLocked())
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:ShowReal({ favorites = false })
ns.UI:SyncScanState()

-- Scan lock focus, Escape propagation, and gamepad Back routing.
do
    local ui = ns.UI
    local catcher = ui.catcher
    ns.Compat.ahOpen = true
    scanFrame.doingFullScan = false
    ns.Scan:Poll()
    ui:ShowReal({ favorites = false })
    flushTimers()
    check("scan focus test starts unlocked", not ui:IsScanLocked() and ui:IsShown())

    local otherFrame = CreateFrame("EditBox", nil, UIParent)
    local function startExternalScan()
        otherFrame:SetFocus()
        scanFrame.doingFullScan = true
        ui:SyncScanState()
        flushTimers()
    end
    local function stopExternalScan()
        scanFrame.doingFullScan = false
        ns.Scan:Poll()
        ui:SyncScanState()
        flushTimers()
    end

    startExternalScan()
    check(
        "scan lock external start focuses catcher",
        ui:IsScanLocked()
            and ui.scanOverlay:IsShown()
            and ui.scanShield:IsShown()
            and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    otherFrame:SetFocus()
    otherFrame:ClearFocus()
    check("scan focus loss precondition", GetCurrentKeyBoardFocus() == nil)
    ui:SyncScanState()
    flushTimers()
    check(
        "scan lock reasserts catcher focus after focus loss",
        ui:IsScanLocked() and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    otherFrame:SetFocus()
    InputSim.simulateClick(ui.scanShield, "LeftButton")
    flushTimers()
    check(
        "scan shield mouse down restores catcher focus",
        GetCurrentKeyBoardFocus() == catcher,
        tostring(GetCurrentKeyBoardFocus() == catcher)
    )

    local calls = { close = 0, hide = 0, back = 0, goBack = 0 }
    local originalCloseAH = ui.CloseAH
    local originalHide = ui.Hide
    local originalBack = ui.Back
    local originalGoBack = ui.GoBack
    ui.CloseAH = function(self, ...)
        calls.close = calls.close + 1
        return originalCloseAH(self, ...)
    end
    ui.Hide = function(self, ...)
        calls.hide = calls.hide + 1
        return originalHide(self, ...)
    end
    ui.Back = function(self, ...)
        calls.back = calls.back + 1
        return originalBack(self, ...)
    end
    ui.GoBack = function(self, ...)
        calls.goBack = calls.goBack + 1
        return originalGoBack(self, ...)
    end

    local sessionBeforeEscape = ns.Scan:GetSnapshot().session
    InputSim.pressEscape()
    flushTimers()
    check(
        "scan Esc through catcher unlocks without closing AH",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and not ui.scanShield:IsShown()
            and ns.Scan:GetSnapshot().running == true
            and ns.Scan:GetSnapshot().session == sessionBeforeEscape
            and calls.close == 0
            and calls.hide == 0
            and calls.back == 0
            and calls.goBack == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.goBack)
    )
    check(
        "scan Esc through catcher keeps catcher focused and consumes input",
        GetCurrentKeyBoardFocus() == catcher and catcher.__propagateKeyboardInput == false,
        tostring(GetCurrentKeyBoardFocus() == catcher) .. "/" .. tostring(catcher.__propagateKeyboardInput)
    )

    stopExternalScan()
    startExternalScan()
    check(
        "scan gamepad Back test locked and focused",
        ui:IsScanLocked() and GetCurrentKeyBoardFocus() == catcher,
        tostring(ui:IsScanLocked()) .. "/" .. tostring(GetCurrentKeyBoardFocus() == catcher)
    )
    InputSim.simulateGamepadButton("PADBACK")
    flushTimers()
    check(
        "scan gamepad Back unlocks without going back or closing",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and calls.goBack == 0
            and calls.back == 0
            and calls.close == 0
            and calls.hide == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.goBack)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
    )

    stopExternalScan()
    startExternalScan()
    InputSim.simulateGamepadButton("PAD2")
    flushTimers()
    check(
        "scan gamepad B unlocks without going back or closing",
        not ui:IsScanLocked()
            and ui:IsShown()
            and ns.Compat.ahOpen == true
            and not ui.scanOverlay:IsShown()
            and calls.goBack == 0
            and calls.back == 0
            and calls.close == 0
            and calls.hide == 0,
        tostring(ui:IsScanLocked())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.goBack)
            .. "/"
            .. tostring(calls.back)
            .. "/"
            .. tostring(calls.close)
            .. "/"
            .. tostring(calls.hide)
    )

    stopExternalScan()
    ui.CloseAH = originalCloseAH
    ui.Hide = originalHide
    ui.Back = originalBack
    ui.GoBack = originalGoBack
    otherFrame:ClearFocus()
end

-- Browse response ownership, incremental append, and memory diagnostics.
ns.Auction:OnShow()
ns.UI:ShowReal({ favorites = false })
ns.UI:SetSearch("copper")
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("memory test initial browse rows", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
local firstBrowseRow = ns.Auction:GetRows()[1]
local ignoredBefore = ns.Auction.diagnostics.ignoredBrowseEvents or 0
table.insert(browseResults, {
    itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
    minPrice = 999,
    totalQuantity = 99,
    containsOwnerItem = false,
})
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
check("unsolicited scan ADDED ignored", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
check(
    "unsolicited scan ADDED counted",
    (ns.Auction.diagnostics.ignoredBrowseEvents or 0) == ignoredBefore + 1,
    ns.Auction.diagnostics.ignoredBrowseEvents
)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("unsolicited scan UPDATED ignored", #ns.Auction:GetRows() == 2, #ns.Auction:GetRows())
check(
    "unsolicited scan UPDATED counted",
    (ns.Auction.diagnostics.ignoredBrowseEvents or 0) == ignoredBefore + 2,
    ns.Auction.diagnostics.ignoredBrowseEvents
)
local oldHasFullBrowse = C_AuctionHouse.HasFullBrowseResults
C_AuctionHouse.HasFullBrowseResults = function()
    return false
end
ns.UI:RequestMore()
check("memory test requests more", ns.Auction.pending == "more", ns.Auction.pending)
ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
C_AuctionHouse.HasFullBrowseResults = oldHasFullBrowse
check("own load more appends rows", #ns.Auction:GetRows() == 3, #ns.Auction:GetRows())
check("own load more preserves existing row objects", ns.Auction:GetRows()[1] == firstBrowseRow)
table.remove(browseResults)

local heapBeforeMark = ns.Memory:Snapshot()
ns.Memory:Mark()
local memLines = ns.Memory:Format()
check("memory report has heap line", type(memLines[1]) == "string" and memLines[1]:find("Lua heap", 1, true) ~= nil)
check("memory report has browse line", type(memLines[3]) == "string" and memLines[3]:find("browse:", 1, true) ~= nil)
check("memory report has cache line", type(memLines[5]) == "string" and memLines[5]:find("caches:", 1, true) ~= nil)
check("memory snapshot has row counts", heapBeforeMark.auctionRows == 3 and heapBeforeMark.uiRows == 3)
ns.Commands:Run("mem")
ns.Memory:Mark()
;(function()
    local scheduled = 0
    local originalAfter = C_Timer.After
    C_Timer.After = function()
        scheduled = scheduled + 1
    end
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    C_Timer.After = originalAfter
    check("search GC timer is not reset by each search", scheduled == 1, scheduled)
end)()
;(function()
    local callbacks = {}
    local originalAfter = C_Timer.After
    C_Timer.After = function(_, callback)
        callbacks[#callbacks + 1] = callback
    end
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    ns.Memory:ScheduleSearchGC()
    callbacks[1]()
    local extra = 0
    C_Timer.After = function()
        extra = extra + 1
    end
    ns.Memory:ScheduleSearchGC()
    ns.Memory:CancelScheduledGC()
    C_Timer.After = originalAfter
    check("cancelled search GC cannot clear active pending timer", extra == 0, extra)
end)()

ns.Auction:PutCache("itemMeta", 999999, { name = "test" })
ns.Auction:ClearCache("itemMeta")
for index = 1, 2005 do
    ns.Auction:PutCache("itemMeta", index, true)
end
check(
    "session cache is bounded",
    ns.Auction.cacheSizes.itemMeta <= 500 and ns.Auction.cacheSizes.itemMeta > 0,
    ns.Auction.cacheSizes.itemMeta
)
ns.Auction:GetItemMeta(2770)
;(function()
    local originalInfo = C_Item.GetItemInfo
    local infoCalls = 0
    C_Item.GetItemInfo = function()
        infoCalls = infoCalls + 1
        return nil
    end
    ns.Auction:ClearCache("itemMeta")
    local firstMeta = ns.Auction:GetItemMeta(424243)
    local secondMeta = ns.Auction:GetItemMeta(424243)
    C_Item.GetItemInfo = originalInfo
    ns.Auction:ClearCache("itemMeta")
    check("negative item metadata is cached", firstMeta == nil and secondMeta == nil and infoCalls == 1, infoCalls)
end)()
ns.Auction:PutCache("keyInfo", "k", { itemName = "x" })
ns.Auction:PutCache("rowKeyCache", 2770, { itemID = 2770 })
ns.Auction:PutCache("favoriteCache", "f", true)
ns.Auction:OnClose()
check(
    "AH close clears session caches",
    ns.Auction.cacheSizes.itemMeta == 0
        and ns.Auction.cacheSizes.keyInfo == 0
        and ns.Auction.cacheSizes.rowKeyCache == 0
        and ns.Auction.cacheSizes.favoriteCache == 0
)
check("AH close clears browse request tokens", #ns.Auction.browseRequests == 0)

ns.UI:ShowReal({ favorites = false })
ns.Scan:OnAuctionHouseShow()
ns.Scan:Start("incremental")
ns.UI:SyncScanState()
local snapshotsBeforeAnim = ns.Scan:GetDiagnostics().snapshotCalls
ns.UI:SyncScanState()
check(
    "unchanged running scan reuses snapshot",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:IsScanLocked()
ns.UI:IsScanLocked()
check(
    "scan lock check reuses running snapshot",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:UpdateScanOverlay(0.1)
ns.UI:UpdateScanOverlay(0.2)
ns.UI:UpdateScanOverlay(0.3)
check(
    "scan overlay animation does not allocate snapshots",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsBeforeAnim,
    ns.Scan:GetDiagnostics().snapshotCalls
)
ns.UI:DismissScanLock()
scanFrame.doingFullScan = false
ns.Scan:Poll()
ns.UI:SyncScanState()
local snapshotsWhileStopped = ns.Scan:GetDiagnostics().snapshotCalls
ns.UI:SyncScanState()
ns.UI:SyncScanState()
check(
    "idle UI sync does not allocate scan snapshots",
    ns.Scan:GetDiagnostics().snapshotCalls == snapshotsWhileStopped,
    ns.Scan:GetDiagnostics().snapshotCalls
)

-- Addon-to-addon update notices.
check("update version compare older", ns.UpdateCheck.CompareVersions("0.8.13", "0.8.14") == -1)
check("update version compare equal", ns.UpdateCheck.CompareVersions("0.8.14", "0.8.14") == 0)
check("update version compare newer", ns.UpdateCheck.CompareVersions("0.9.0", "0.8.14") == 1)

local oldChatInfo = _G.C_ChatInfo
local oldIsInGuild = _G.IsInGuild
local oldIsInGroup = _G.IsInGroup
local oldIsInRaid = _G.IsInRaid
local oldPrint = ns.Print
local updateSends = {}
local updatePrefix
local updateMessages = {}
_G.C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix)
        updatePrefix = prefix
        return true
    end,
    SendAddonMessage = function(prefix, message, channel)
        updateSends[#updateSends + 1] = { prefix = prefix, message = message, channel = channel }
        return true
    end,
}
_G.IsInGuild = function()
    return true
end
_G.IsInGroup = function()
    return false
end
_G.IsInRaid = function()
    return false
end
ns.Print = function(_, text)
    updateMessages[#updateMessages + 1] = tostring(text)
end
ns.db.updateNotices = true
ns.UpdateCheck.notified = {}
ns.UpdateCheck.lastSent = {}
ns.UpdateCheck.highestSeen = nil
check("update notices init", ns.UpdateCheck:Init() == true)
check("update prefix registered", updatePrefix == "AHVERSION", updatePrefix)
flushTimers()
check("update broadcast sent in guild", #updateSends == 1, #updateSends)
check(
    "update broadcast payload",
    updateSends[1] and updateSends[1].prefix == "AHVERSION" and updateSends[1].message == "AHV1|" .. ns.version,
    updateSends[1] and updateSends[1].message
)
check("update broadcast channel guild", updateSends[1] and updateSends[1].channel == "GUILD")
ns.UpdateCheck:Broadcast()
check("update broadcast rate limited", #updateSends == 1, #updateSends)

local updatesBefore = #updateMessages
check(
    "update ignores same version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. ns.version, "GUILD", "Old") == false
)
check(
    "update ignores malformed version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|banana", "GUILD", "Bad") == false
)
check("update ignores wrong prefix", ns.UpdateCheck:ReceiveAddonMessage("OTHER", "AHV1|9.9.9", "GUILD", "Bad") == false)
local major, minor, patch = ns.version:match("^(%d+)%.(%d+)%.(%d+)$")
local newerVersion = string.format("%s.%s.%d", major, minor, tonumber(patch) + 1)
check(
    "update shows newer version notice",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. newerVersion, "GUILD", "Helper-Realm") == true
)
check(
    "update notice mentions CurseForge and sender",
    #updateMessages == updatesBefore + 1
        and updateMessages[#updateMessages]:find(newerVersion, 1, true) ~= nil
        and updateMessages[#updateMessages]:find("CurseForge", 1, true) ~= nil
        and updateMessages[#updateMessages]:find("Helper-Realm", 1, true) ~= nil,
    updateMessages[#updateMessages]
)
check(
    "update notice not repeated for same version",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|" .. newerVersion, "GUILD", "Helper") == false
)
check(
    "update status shows seen version",
    ns.UpdateCheck:Status():find(newerVersion, 1, true) ~= nil,
    ns.UpdateCheck:Status()
)

ns.Commands:Run("update off")
check("update off setting", ns.db.updateNotices == false and not ns.UpdateCheck:IsEnabled())
check(
    "update off ignores messages",
    ns.UpdateCheck:ReceiveAddonMessage("AHVERSION", "AHV1|1.0.0", "GUILD", "Helper") == false
)
ns.Commands:Run("update on")
check("update on setting", ns.db.updateNotices == true and ns.UpdateCheck:IsEnabled())
ns.Commands:Run("set update=off")
check("update set off", ns.db.updateNotices == false and not ns.UpdateCheck:IsEnabled())
ns.Commands:Run("update on")

_G.C_ChatInfo = oldChatInfo
_G.IsInGuild = oldIsInGuild
_G.IsInGroup = oldIsInGroup
_G.IsInRaid = oldIsInRaid
ns.Print = oldPrint

do
    local Tutorial = ns.Tutorial
    local panel = ns.UI.tutorialPanel
    local function clickButton(button)
        button.__scripts.OnClick(button)
    end
    local function press(token)
        ns.Keymap:OnKey(token, token)
        flushTimers()
    end
    check(
        "tutorial continue button is styled primary",
        panel.coachFrame.continueButton.primary == true
            and panel.coachFrame.backButton.primary ~= true
            and panel.coachFrame.skipButton.primary ~= true
    )

    ns.Compat.ahOpen = true
    ns.UI:ShowDemo("buy")
    flushTimers()
    Tutorial:Reset()
    panel:HideAll()
    ns.db.tutorial.promptSeen = false
    ns.UI:ShowReal({ favorites = false })
    flushTimers()
    ns.UI.state.mode = "NORMAL"
    check("tutorial first-run no coach before prompt", not panel:IsHubShown() and not panel.coachFrame:IsShown())
    local prompted = ns.UI:MaybeShowTutorialWelcome()
    check(
        "tutorial first run auto-starts coach",
        prompted == true and Tutorial:IsActive() and panel.coachFrame:IsShown(),
        tostring(prompted)
    )
    check("tutorial first run has no hub gate", not panel:IsHubShown())
    check("tutorial prompt marked seen immediately", ns.db.tutorial.promptSeen == true)
    check("tutorial first run starts first lesson", Tutorial:CurrentLesson().id == "core")
    check("tutorial prompt not shown again", ns.UI:MaybeShowTutorialWelcome() == false)
    check("tutorial runs in demo mode", ns.UI.state.demo == true and ns.UI.state.live == false)
    check(
        "tutorial coach first step",
        panel.coachView and panel.coachView.stepId == "move",
        panel.coachView and panel.coachView.stepId
    )
    check("tutorial reserves content space", ns.UI.tutorialInset == true)

    -- A shrunk list must recalculate visibility after layout so the cursor can reach and show the bottom row.
    Tutorial:SetPaused(true)
    local tutorialRowHeight = ns.UI.list.rowFrames[1] and ns.UI.list.rowFrames[1]:GetHeight() or ns.Fonts:Scale(18)
    local originalListHeight = ns.UI.list.frame.__height
    ns.UI.list.frame.__height = tutorialRowHeight * 8
    flushTimers()
    check("tutorial deferred refresh recalculates rows", ns.UI.state.rowsVisible == 8, ns.UI.state.rowsVisible)
    ns.UI.state:End()
    ns.UI:Refresh()
    local tutorialTotalRows = ns.UI.state:GetRowCount()
    check(
        "tutorial cursor can show bottom row",
        ns.UI.state.cursor == tutorialTotalRows and ns.UI.state.top == tutorialTotalRows - 8 + 1,
        tostring(ns.UI.state.top) .. "/" .. tostring(ns.UI.state.cursor)
    )
    ns.UI.list.frame.__height = originalListHeight
    ns.UI.state:SetCursor(1)
    ns.UI.state.top = 1
    ns.UI:Refresh()
    Tutorial:SetPaused(false)

    press("j")
    check("tutorial movement is not swallowed", ns.UI.state.cursor == 2, ns.UI.state.cursor)
    check("tutorial movement advances to mouse info", panel.coachView.stepId == "mouse", panel.coachView.stepId)
    check("tutorial mouse info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial mouse info continues to search", panel.coachView.stepId == "search", panel.coachView.stepId)
    press("k")
    check("tutorial wrong movement does not advance", panel.coachView.stepId == "search", panel.coachView.stepId)
    press("/")
    check("tutorial search prompt opens normally", ns.UI:IsPromptOpen())
    ns.UI.prompt.edit:SetText("copper")
    ns.UI.prompt:Submit()
    check("tutorial search filters demo rows", ns.UI.state.search == "copper" and ns.UI.state:GetRowCount() > 0)
    check("tutorial search advances to filter info", panel.coachView.stepId == "filters", panel.coachView.stepId)
    check("tutorial filter info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial filter info continues to buy", panel.coachView.stepId == "buy", panel.coachView.stepId)
    press("B")
    check("tutorial B opens demo confirmation", ns.UI.confirm:IsShown() and ns.UI.state.demo)
    press("y")
    check("tutorial buy advances to visual mode", panel.coachView.stepId == "visual_start", panel.coachView.stepId)
    press("v")
    check("tutorial visual selection starts", ns.UI.state.visualAnchor ~= nil)
    check("tutorial visual start advances", panel.coachView.stepId == "visual_buy", panel.coachView.stepId)
    press("j")
    press("b")
    check("tutorial visual buy opens confirmation", ns.UI.confirm:IsShown())
    press("y")
    check("tutorial visual buy advances to inspection info", panel.coachView.stepId == "inspect", panel.coachView.stepId)
    check("tutorial inspection info shows Continue", panel.coachView.info == true)
    clickButton(panel.coachFrame.continueButton)
    check("tutorial inspection info advances to sell", panel.coachView.stepId == "sell", panel.coachView.stepId)
    check("tutorial visual mode ends after demo buy", ns.UI.state.visualAnchor == nil)
    press("Tab")
    check("tutorial Tab reaches sell", ns.UI.state.tab == "sell", ns.UI.state.tab)
    press("Enter")
    check("tutorial Enter opens sell confirmation", ns.UI.confirm:IsShown())
    press("y")
    check("tutorial sell advances", panel.coachView.stepId == "owned", panel.coachView.stepId)
    press("Tab")
    press("x")
    check("tutorial x opens owned confirmation", ns.UI.confirm:IsShown())
    press("n")
    check("tutorial declined cancel advances", panel.coachView.stepId == "bids", panel.coachView.stepId)
    press("Tab")
    check("tutorial bids tab advances", panel.coachView.stepId == "help", panel.coachView.stepId)
    press("?")
    check("tutorial help opens normally", ns.UI.help:IsShown() and ns.UI.state.mode == "HELP", ns.UI.state.mode)
    press("q")
    check("tutorial closing help advances", panel.coachView.stepId == "command", panel.coachView.stepId)
    press(":")
    ns.UI.prompt.edit:SetText("version")
    ns.UI.prompt:Submit()
    check("tutorial first lesson completes through command", ns.db.tutorial.completed.core == true)
    check("tutorial next lesson starts automatically", Tutorial:CurrentLesson().id == "themes")
    check("tutorial next lesson starts at first step", panel.coachView.stepId == "preview", panel.coachView.stepId)
    check("tutorial stays active between lessons", Tutorial:IsActive() and not panel:IsHubShown())
    check("tutorial skip button is larger", panel.coachFrame.skipButton:GetWidth() > ns.Fonts:Scale(54))
    check("tutorial has contents button", panel.coachFrame.contentsButton:IsShown())

    clickButton(panel.coachFrame.contentsButton)
    flushTimers()
    check("tutorial contents opens from coach", panel:IsHubShown() and panel.hubView.mode == "toc")
    check("tutorial contents keeps lesson active", Tutorial:IsActive())
    check("tutorial contents lists every lesson", #(panel.hubView.lessons or {}) == #Tutorial:Lessons())
    check(
        "tutorial contents has table label",
        panel.hubFrame.lessonsLabel:GetText():find("TABLE OF CONTENTS", 1, true) ~= nil
    )
    check(
        "tutorial contents no optional split",
        panel.hubView.lessons[1].id == "core" and panel.hubView.lessons[4].id == "power"
    )
    check(
        "tutorial contents starts at top",
        panel.tocScroll == 1 and panel.hubFrame.rows[1].label:GetText() == "Getting around"
    )
    panel.hubFrame.__scripts.OnMouseWheel(panel.hubFrame, -1)
    check("tutorial contents scrolls with mouse wheel", panel.tocScroll == 2)
    panel.hubFrame.__scripts.OnMouseWheel(panel.hubFrame, 1)
    check("tutorial contents wheel scrolls back", panel.tocScroll == 1)
    press("j")
    check("tutorial contents scrolls with j", panel.tocScroll == 2)
    check("tutorial contents scrolled first row", panel.hubFrame.rows[1].label:GetText() == "Themes and customization")
    press("G")
    check(
        "tutorial contents shows last lesson",
        panel.tocScroll == 2 and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics"
    )
    press("g")
    check("tutorial contents scrolls back to top", panel.tocScroll == 1)
    ns.Keymap:OnKey("k", "k")
    check("tutorial contents clamps at top", panel.tocScroll == 1)
    press("Esc")
    check("tutorial contents closes back to coach", not panel:IsHubShown() and panel.coachFrame:IsShown())
    check(
        "tutorial contents close keeps current step",
        Tutorial:CurrentLesson().id == "themes" and panel.coachView.stepId == "preview"
    )

    clickButton(panel.coachFrame.skipButton)
    check(
        "tutorial skip advances to next lesson",
        Tutorial:CurrentLesson().id == "history",
        Tutorial:CurrentLesson().id
    )
    check("tutorial skip lands on next page step", panel.coachView.stepId == "favorites", panel.coachView.stepId)
    local guard = 0
    while Tutorial:IsActive() and guard < 20 do
        clickButton(panel.coachFrame.skipButton)
        guard = guard + 1
    end
    check("tutorial autoplay reaches final lesson", Tutorial:AllCompleted() == true)
    check(
        "tutorial all lessons completed",
        ns.db.tutorial.completed.themes == true and ns.db.tutorial.completed.core == true
    )
    check(
        "tutorial history and power completed",
        ns.db.tutorial.completed.history == true and ns.db.tutorial.completed.power == true
    )
    check("tutorial completion is account only", ns.charDB.tutorial == nil)
    check(
        "tutorial completion opens final hub",
        panel:IsHubShown() and panel.hubView.mode == "complete" and panel.hubView.title == "Tutorial complete",
        panel.hubView and panel.hubView.title
    )
    check(
        "tutorial completion shows final lesson",
        panel.tocScroll == 2
            and panel.hubFrame.rows[1].label:GetText() == "Themes and customization"
            and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[3].label:GetText())
    )
    check("tutorial completion hides coach inset", ns.UI.tutorialInset == false)
    check("tutorial completion does not leave live actions", ns.UI.state.demo == true)
    check("tutorial completion close label", panel.hubView.closeLabel == "Return to live", panel.hubView.closeLabel)
    clickButton(panel.hubFrame.close)
    flushTimers()
    check("tutorial completion returns to live", not panel:IsHubShown() and not Tutorial:IsSessionOpen())
    check("tutorial restores live view", ns.UI:IsShown() and ns.UI.state.demo == false and ns.UI.state.mode == "NORMAL")

    -- Exiting returns to the exact demo view; progress resumes on the same step.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    ns.UI:SetSearch("Copper")
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    flushTimers()
    local demoStart = Tutorial:Start("core", { resume = false })
    check("tutorial demo start", demoStart == true and Tutorial:IsActive())
    press("j")
    clickButton(panel.coachFrame.continueButton)
    check("tutorial demo step advanced", panel.coachView.stepId == "search")
    check(
        "tutorial saved position",
        ns.db.tutorial.position.lesson == "core" and ns.db.tutorial.position.step == "search"
    )
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check("tutorial exit hides coach", not panel.coachFrame:IsShown() and not Tutorial:IsActive())
    check(
        "tutorial exit restores demo search",
        ns.UI.state.demo and ns.UI.state.search == "Copper" and ns.UI.state.cursor == 2,
        ns.UI.state.search .. "/" .. tostring(ns.UI.state.cursor)
    )
    check("tutorial exit keeps resume position", ns.db.tutorial.position.step == "search")
    check("tutorial exit restores content inset", ns.UI.tutorialInset == false)
    local resumeOK = Tutorial:Start("core", { resume = true })
    check(
        "tutorial resumes at saved step",
        resumeOK == true and panel.coachView.stepId == "search",
        panel.coachView and panel.coachView.stepId
    )

    -- Closing ActionHouse pauses the tour without reopening or restoring anything.
    ns.UI:Hide()
    check("tutorial UI hide pauses active lesson", not Tutorial:IsActive() and not panel.coachFrame:IsShown())
    check("tutorial UI hide saves current step", ns.db.tutorial.position.step == "search")
    check("tutorial UI hide closes UI", not ns.UI:IsShown())

    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    flushTimers()
    Tutorial:Start("core", { resume = false })
    ns.UI:OnCombat(true)
    check("tutorial combat pauses coach", panel.coachView and panel.coachView.paused == true)
    local combatCursor = ns.UI.state.cursor
    press("j")
    check("tutorial combat blocks movement", ns.UI.state.cursor == combatCursor)
    check("tutorial combat blocks progress", panel.coachView.stepId == "move")
    ns.UI:OnCombat(false)
    check("tutorial combat resume clears pause", panel.coachView.paused == false)
    press("j")
    clickButton(panel.coachFrame.continueButton)
    check("tutorial resumes after combat", panel.coachView.stepId == "search", panel.coachView.stepId)
    Tutorial:Exit()
    flushTimers()

    -- :tutorial can show a backdrop hub, and a tour started outside the AH keeps the demo open on completion.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:Hide()
    ns.Commands:Run("tutorial")
    flushTimers()
    check(
        "tutorial command opens hub",
        panel:IsHubShown() and panel.hubView.mode == "hub",
        panel.hubView and panel.hubView.mode
    )
    check("tutorial command shows demo backdrop", ns.UI:IsShown() and ns.UI.state.demo == true)
    check("tutorial hub captures mode", ns.UI.state.mode == "TUTORIAL", ns.UI.state.mode)
    press("Esc")
    check(
        "tutorial hub Esc closes hub without closing ActionHouse",
        not panel:IsHubShown() and ns.UI:IsShown() and ns.UI.state.mode == "NORMAL",
        tostring(panel:IsHubShown()) .. "/" .. tostring(ns.UI:IsShown())
    )
    ns.UI:Hide()
    flushTimers()

    ns.Commands:Run("tutorial start history")
    flushTimers()
    check("tutorial command starts lesson", Tutorial:IsActive() and Tutorial:CurrentLesson().id == "history")
    check(
        "tutorial history info step shows Continue",
        panel.coachView.info == true and panel.coachView.stepId == "favorites"
    )
    clickButton(panel.coachFrame.continueButton)
    check("tutorial Continue advances info step", panel.coachView.stepId == "history", panel.coachView.stepId)
    press(":")
    ns.UI.prompt.edit:SetText("history")
    ns.UI.prompt:Submit()
    check(
        "tutorial history panel opens",
        ns.UI.historyPanel:IsShown() and ns.UI.state.mode == "HISTORY",
        ns.UI.state.mode
    )
    press("Esc")
    check("tutorial history close completes lesson", ns.db.tutorial.completed.history == true)
    check("tutorial history auto-starts next lesson", Tutorial:CurrentLesson().id == "power")
    check(
        "tutorial history next step is status",
        panel.coachView and panel.coachView.stepId == "status",
        panel.coachView and panel.coachView.stepId
    )
    local powerGuard = 0
    while Tutorial:IsActive() and powerGuard < 10 do
        clickButton(panel.coachFrame.skipButton)
        powerGuard = powerGuard + 1
    end
    check(
        "tutorial outside-AH full completion hub",
        panel:IsHubShown() and panel.hubView.mode == "complete",
        panel.hubView and panel.hubView.mode
    )
    check(
        "tutorial outside-AH completion offers demo",
        panel.hubView.stayLabel == "Keep demo open",
        panel.hubView.stayLabel
    )
    clickButton(panel.hubFrame.stay)
    flushTimers()
    check("tutorial keep demo hides hub", not panel:IsHubShown() and not Tutorial:IsSessionOpen())
    check(
        "tutorial keep demo stays in demo",
        ns.UI:IsShown() and ns.UI.state.demo == true and ns.UI.state.mode == "NORMAL"
    )
    check(
        "tutorial keep demo message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Demo mode", 1, true) ~= nil,
        ns.UI.messageText
    )

    -- The theme lesson opens :theme's picker and keeps the theme the player applies.
    local originalTheme = ns.Theme:Name()
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    Tutorial:Start("themes", { resume = false })
    press(":")
    ns.UI.prompt.edit:SetText("theme")
    ns.UI.prompt:Submit()
    check("tutorial theme command opens picker", ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME")
    check("tutorial theme picker alone does not complete", not ns.db.tutorial.completed.themes)
    press("j")
    press("Enter")
    check("tutorial theme choice completes lesson", ns.db.tutorial.completed.themes == true)
    check("tutorial theme is applied and kept", ns.Theme:Name() ~= originalTheme, ns.Theme:Name())
    check("tutorial theme auto-starts history", Tutorial:CurrentLesson().id == "history" and panel.coachFrame:IsShown())
    Tutorial:Exit()
    flushTimers()
    ns.Theme:Set(originalTheme, true, true)

    ns.Commands:Run("tutorial reset")
    check(
        "tutorial reset command clears account progress",
        next(ns.db.tutorial.completed) == nil and ns.db.tutorial.promptSeen == false
    )
    check("tutorial reset command leaves UI usable", not panel:IsHubShown() and not panel.coachFrame:IsShown())

    -- The help screen's "Take the tour" button opens the hub and closing it returns to the same demo.
    Tutorial:Reset()
    ns.db.tutorial.promptSeen = true
    ns.UI:ShowDemo("buy")
    ns.UI:ShowHelp()
    check("tutorial help still opens", ns.UI.help:IsShown())
    clickButton(ns.UI.help.tourButton)
    flushTimers()
    check("tutorial help button opens hub", panel:IsHubShown() and panel.hubView.mode == "hub")
    check("tutorial help button closes help", not ns.UI.help:IsShown())
    check("tutorial help button hub mode", ns.UI.state.mode == "TUTORIAL", ns.UI.state.mode)
    press("Esc")
    check(
        "tutorial help-button hub returns to demo",
        ns.UI:IsShown() and ns.UI.state.demo and ns.UI.state.mode == "NORMAL"
    )
    Tutorial:Reset()

    -- First login auto-starts the full tutorial even without opening the auction house.
    Tutorial:Reset()
    ns.UI:Hide()
    local loginStarted = ns.UI:AutoStartTutorialOnLogin()
    flushTimers()
    check("tutorial login auto-starts", loginStarted == true and Tutorial:IsActive() and panel.coachFrame:IsShown())
    check(
        "tutorial login starts full sequence",
        Tutorial:CurrentLesson().id == "core" and panel.coachView.stepId == "move"
    )
    check("tutorial login marks prompt seen", ns.db.tutorial.promptSeen == true)
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check("tutorial login tour closes when not opened from AH", not Tutorial:IsActive() and not ns.UI:IsShown())
    check("tutorial login auto-start only once", ns.UI:AutoStartTutorialOnLogin() == false)

    -- The auction-house open path auto-plays the full tutorial once per account.
    ns.db.tutorial.promptSeen = false
    ns.db.autoShow = true
    ns.UI:Hide()
    ns.Compat.ahOpen = true
    ns.UI:OnAuctionHouseShow()
    flushTimers()
    check(
        "tutorial AH open auto-starts tutorial",
        Tutorial:IsActive() and panel.coachFrame:IsShown() and not panel:IsHubShown()
    )
    check("tutorial AH open runs in demo", ns.UI.state.demo == true)
    check(
        "tutorial AH open starts first lesson",
        Tutorial:CurrentLesson().id == "core" and panel.coachView.stepId == "move"
    )
    check("tutorial AH open marks prompt seen", ns.db.tutorial.promptSeen == true)
    clickButton(panel.coachFrame.exitButton)
    flushTimers()
    check(
        "tutorial AH tutorial exit returns to live",
        ns.UI:IsShown() and not ns.UI.state.demo and ns.UI.state.mode == "NORMAL"
    )
    ns.UI:Hide()
    ns.UI:OnAuctionHouseShow()
    flushTimers()
    check(
        "tutorial tutorial not auto-started again",
        not panel:IsHubShown() and not panel.coachFrame:IsShown() and not Tutorial:IsActive()
    )
    ns.db.autoShow = false
    Tutorial:Reset()
    if ns.UI:IsShown() then
        ns.UI:Hide()
    end
end

do
    local panel = ns.UI.tutorialPanel
    local Tutorial = ns.Tutorial
    local function near(a, b)
        return math.abs(a - b) < 0.01
    end
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height

    ns.UI:SetTextScale(100)
    local longText = ":set changes preferences such as auto, confirm, scrolloff, buyqty, gags, and theme. "
        .. ":upgrades opens Cheap Upgrades suggestions when that addon is installed. :scan controls Auctionator scans when available."
    panel:ShowCoach({
        lessonIndex = 4,
        lessonCount = 4,
        stepIndex = 2,
        stepCount = 2,
        title = "More commands",
        text = longText,
        action = "Press : and run status.",
        info = true,
        target = "status",
    })
    check(
        "tutorial coach grows for wrapped text",
        panel.coachFrame:GetHeight() > ns.Fonts:Scale(142),
        panel.coachFrame:GetHeight()
    )
    check(
        "tutorial inset follows coach height",
        near(panel:GetContentInset(), ns.Fonts:Scale(77) + panel.coachFrame:GetHeight() + ns.Fonts:Scale(6)),
        panel:GetContentInset()
    )

    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "tutorial complete hub grows for long body",
        panel.hubFrame:GetHeight() > ns.Fonts:Scale(338) and panel.hubFrame.body:GetHeight() > ns.Fonts:Scale(50),
        tostring(panel.hubFrame:GetHeight()) .. "/" .. tostring(panel.hubFrame.body:GetHeight())
    )
    local longView = Tutorial:HubView("hub")
    longView.primaryLabel = "Resume History and favorites: Inspect price history"
    panel:ShowHub(longView)
    check(
        "tutorial primary button widens for long labels",
        panel.hubFrame.primary:GetWidth() > ns.Fonts:Scale(240),
        panel.hubFrame.primary:GetWidth()
    )

    ns.UI:SetTextScale(130)
    UIParent.__width = 760
    UIParent.__height = 520
    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "tutorial hub clamps to small parent",
        panel.hubFrame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01,
        panel.hubFrame:GetHeight()
    )
    check(
        "tutorial hub reduces visible rows when clamped",
        (panel.tocVisibleRows or 3) >= 1 and (panel.tocVisibleRows or 3) <= 3 and panel.tocVisibleRows < 3,
        panel.tocVisibleRows
    )
    check(
        "clamped completion hub keeps final lesson visible",
        panel.tocScroll == 4 and panel.hubFrame.rows[1].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[1].label:GetText())
    )

    UIParent.__width = oldWidth
    UIParent.__height = 600
    panel:ShowHub(Tutorial:HubView("complete", "themes"))
    check(
        "compressed completion rows distribute available height",
        panel.tocVisibleRows == 3
            and panel.hubFrame.rows[1]:GetHeight() < ns.Fonts:Scale(32)
            and panel.hubFrame.rows[1]:GetHeight() > 0
            and near(panel.hubFrame.rows[1]:GetHeight(), panel.hubFrame.rows[3]:GetHeight()),
        tostring(panel.tocVisibleRows)
            .. "/"
            .. tostring(panel.hubFrame.rows[1]:GetHeight())
            .. "/"
            .. tostring(panel.hubFrame.rows[3]:GetHeight())
    )
    check(
        "compressed completion hub still shows final lesson",
        panel.tocScroll == 2 and panel.hubFrame.rows[3].label:GetText() == "Settings and diagnostics",
        tostring(panel.tocScroll) .. "/" .. tostring(panel.hubFrame.rows[3].label:GetText())
    )

    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
    panel:HideAll()
    Tutorial:Reset()
    ns.UI.state.mode = "NORMAL"
end

do
    local function rowFrameFor(predicate)
        for _, frame in ipairs(ns.UI.list.rowFrames) do
            if frame.dataIndex and frame:IsShown() then
                local data = ns.UI.state.rows[frame.dataIndex]
                if data and predicate(data) then
                    return frame, data
                end
            end
        end
    end

    ns.UI:ShowDemo("buy")
    flushTimers()
    check("buy price header is BID", ns.UI.listHeader.texts[5]:GetText() == "BID", ns.UI.listHeader.texts[5]:GetText())
    ;(function()
        local firstHeader = ns.UI.listHeader
        ns.UI:SetTab("sell")
        local sellHeader = ns.UI.listHeader
        ns.UI:SetTab("buy")
        check(
            "list headers are reused across tab switches",
            ns.UI.listHeader == firstHeader
                and sellHeader ~= firstHeader
                and ns.UI.listHeader.texts[5]:GetText() == "BID",
            tostring(ns.UI.listHeader == firstHeader) .. "/" .. tostring(sellHeader ~= firstHeader)
        )
    end)()
    local commodityFrame = rowFrameFor(function(data)
        return data.kind == "commodity" and data.name == "Copper Ore" and data.price == 1200
    end)
    check("buy commodity row visible", commodityFrame ~= nil)
    check(
        "buy commodity unit price is in buyout column",
        commodityFrame and commodityFrame.texts[5]:GetText() == "" and commodityFrame.texts[6]:GetText() == "12s",
        commodityFrame and (commodityFrame.texts[5]:GetText() .. "/" .. commodityFrame.texts[6]:GetText())
    )
    local itemFrame = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check("buy item row visible", itemFrame ~= nil)
    check(
        "buy item bid and buyout stay separate",
        itemFrame and itemFrame.texts[5]:GetText() == "12g" and itemFrame.texts[6]:GetText() == "350g",
        itemFrame and (itemFrame.texts[5]:GetText() .. "/" .. itemFrame.texts[6]:GetText())
    )

    ns.UI.state:SetRows({
        {
            view = "browse",
            kind = "item",
            name = "Mooncloth Bag",
            quality = 2,
            level = 60,
            qty = 13,
            price = 489900,
            time = "",
            status = "active",
        },
        {
            view = "owned",
            kind = "commodity",
            name = "Silk Cloth",
            quality = 1,
            qty = 20,
            price = 0,
            buyout = 22000,
            time = "7h",
            status = "active",
        },
    }, true)
    ns.UI:Refresh()
    local browseFrame = rowFrameFor(function(data)
        return data.name == "Mooncloth Bag"
    end)
    check(
        "browse item min price is in buyout column",
        browseFrame and browseFrame.texts[5]:GetText() == "" and browseFrame.texts[6]:GetText() == "48g 99s",
        browseFrame and (browseFrame.texts[5]:GetText() .. "/" .. browseFrame.texts[6]:GetText())
    )
    local ownedFallbackFrame = rowFrameFor(function(data)
        return data.name == "Silk Cloth"
    end)
    check(
        "owned commodity buyout fallback renders when unit price is zero",
        ownedFallbackFrame
            and ownedFallbackFrame.texts[5]:GetText() == ""
            and ownedFallbackFrame.texts[6]:GetText() == "2g 20s",
        ownedFallbackFrame and (ownedFallbackFrame.texts[5]:GetText() .. "/" .. ownedFallbackFrame.texts[6]:GetText())
    )

    ns.UI:ShowDemo("owned")
    flushTimers()
    local ownedCommodity = rowFrameFor(function(data)
        return data.kind == "commodity" and data.name == "Copper Ore"
    end)
    check(
        "owned commodity unit price is in buyout column",
        ownedCommodity and ownedCommodity.texts[4]:GetText() == "" and ownedCommodity.texts[5]:GetText() == "11s",
        ownedCommodity and (ownedCommodity.texts[4]:GetText() .. "/" .. ownedCommodity.texts[5]:GetText())
    )
    local ownedItem = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check(
        "owned item bid and buyout stay separate",
        ownedItem and ownedItem.texts[4]:GetText() == "9g 50s" and ownedItem.texts[5]:GetText() == "320g",
        ownedItem and (ownedItem.texts[4]:GetText() .. "/" .. ownedItem.texts[5]:GetText())
    )

    ns.UI:ShowDemo("bids")
    flushTimers()
    local bidItem = rowFrameFor(function(data)
        return data.kind == "item" and data.name == "Staff of the Monkey"
    end)
    check(
        "bids item bid and buyout stay separate",
        bidItem and bidItem.texts[4]:GetText() == "11g" and bidItem.texts[5]:GetText() == "350g",
        bidItem and (bidItem.texts[4]:GetText() .. "/" .. bidItem.texts[5]:GetText())
    )

    ns.Manage.optimisticCancelled = {}
    ns.Manage:BuildOwnedRows()
    local ownedRows = ns.Manage:GetOwnedRows()
    local ownedCommodityKind = false
    for _, row in ipairs(ownedRows) do
        if row.itemID == 2770 and row.kind ~= "commodity" then
            ownedCommodityKind = false
            break
        elseif row.itemID == 2770 and row.kind == "commodity" then
            ownedCommodityKind = true
        end
    end
    check("owned rows detect commodity kind", ownedCommodityKind)

    ns.Manage:BuildBidRows()
    local bidKinds = {}
    for _, row in ipairs(ns.Manage:GetBidRows()) do
        bidKinds[row.itemID] = row.kind
    end
    check("bid rows detect commodity kind", bidKinds[2770] == "commodity", bidKinds[2770])
    check("bid rows detect item kind", bidKinds[2771] == "item", bidKinds[2771])
    ns.UI:Hide()
end

do
    local function checkZeroResultFallback(tab, query)
        ns.UI.state.search = ""
        ns.UI.state.filter = ""
        ns.UI:ShowDemo(tab)
        flushTimers()
        check(
            "fallback setup " .. tab,
            ns.UI.state.tab == tab and ns.UI.state:GetRowCount() > 0,
            ns.UI.state.tab .. " / " .. ns.UI.state:GetRowCount()
        )
        local first = ns.UI.state.rows[1].name
        ns.UI:SetSearch(first)
        check("matching " .. tab .. " search stays on tab", ns.UI.state.tab == tab, ns.UI.state.tab)
        ns.UI:SetSearch("")
        check("empty " .. tab .. " search stays on tab", ns.UI.state.tab == tab, ns.UI.state.tab)
        ns.UI:SetSearch(query)
        check(
            "zero-result " .. tab .. " search switches to buy",
            ns.UI.state.tab == "buy"
                and ns.UI.state.search == query
                and ns.UI.messageText:find("No matches on", 1, true) ~= nil,
            ns.UI.state.tab .. " / " .. tostring(ns.UI.state.search) .. " / " .. tostring(ns.UI.messageText)
        )
    end

    checkZeroResultFallback("sell", "no-such-sell-item")
    checkZeroResultFallback("owned", "no-such-owned-item")
    checkZeroResultFallback("bids", "no-such-bid-item")

    _G.CheapUpgrades = {
        results = {
            {
                link = "|cffa335ee|Hitem:12345::::::::10:::::::|h[Upgrade Test]|h|r",
                name = "Upgrade Test",
                quality = 4,
                price = 1500,
                gain = 10,
                old = 100,
            },
        },
        Engine = {},
        Scoring = {},
        lastFullEval = 1,
    }
    ns.UI:ShowReal({ favorites = false })
    calls.browse = nil
    check(
        "cheap upgrades plugin is a separate addon",
        ns.Plugins:Get("actionhouse.cheap-upgrades") == nil
    )
    ns.Commands:Run("upgrades")
    check(
        "upgrades command reports disabled or missing plugin addon",
        ns.UI.messageText:find("disabled in the AddOns list", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    local pluginNamespace = {}
    local pluginChunk, pluginErr = loadfile("ActionHouse_CheapUpgrades/ActionHouse_CheapUpgrades.lua")
    assert(pluginChunk, "ActionHouse_CheapUpgrades.lua: " .. tostring(pluginErr))
    pluginChunk("ActionHouse_CheapUpgrades", pluginNamespace)
    check(
        "standalone cheap upgrades plugin registers through ActionHouseAPI",
        ns.Plugins:Get("actionhouse.cheap-upgrades") ~= nil
    )
    ns.UI:OpenPlugins("actionhouse.cheap-upgrades")
    check(
        "cheap upgrades opens as a tools plugin",
        ns.UI.pluginsPanel:IsShown()
            and ns.UI.pluginsPanel.activeId == "actionhouse.cheap-upgrades"
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.state.tab == "buy",
        tostring(ns.UI.pluginsPanel.activeId)
            .. " / "
            .. tostring(ns.UI.state.mode)
            .. " / "
            .. tostring(ns.UI.state.tab)
    )
    local pluginData = ns.UI.pluginsPanel.pluginPages["actionhouse.cheap-upgrades"]
    check("cheap upgrades plugin page has rows", pluginData and pluginData.page and #pluginData.page.data == 1)
    check(
        "cheap upgrades page renders detail strip",
        pluginData.page.detail:GetText():find("ITEM: 12345", 1, true) ~= nil,
        pluginData.page.detail:GetText()
    )
    pluginData.page.filter = "no-such-upgrade"
    pluginData.page:ApplyFilter()
    check("cheap upgrades local filter hides non-matches", #pluginData.page.data == 0)
    pluginData.page.filter = ""
    pluginData.page:ApplyFilter()
    keyDown(catcher, "/")
    check(
        "cheap upgrades plugin opens ActionHouse filter prompt",
        ns.UI.prompt:IsShown() and pluginData.page.filter == "",
        tostring(ns.UI.prompt:IsShown())
    )
    ns.UI.prompt.edit:SetText("Upgrade Test")
    ns.UI.prompt:Submit()
    flushTimers()
    check("cheap upgrades prompt filter restores matches", #pluginData.page.data == 1)
    keyDown(catcher, "Enter")
    check(
        "plugin Enter searches Buy and closes tools",
        not ns.UI.pluginsPanel:IsShown()
            and ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Upgrade Test",
        ns.UI.state.tab .. " / " .. tostring(calls.browse and calls.browse.searchString)
    )
    _G.CheapUpgrades = nil
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:Hide()
end

do
    local panel = ns.UI.historyPanel
    local oldWidth, oldHeight = UIParent.__width, UIParent.__height
    local now = ns.History:Now()
    local samples = {}
    for index = 1, 12 do
        samples[index] = {
            t = now - (12 - index) * 3600,
            min = 1000 + index * 10,
            market = 1100 + index * 10,
            qty = index * 5,
            count = 2,
            src = index % 2 == 0 and "scan" or "view",
        }
    end
    local summary = ns.History:SummarizeSamples(samples, { windowSeconds = 0, now = now })

    ns.UI:SetTextScale(100)
    UIParent.__width = 1000
    UIParent.__height = 700
    panel:SetData("Test - price history", samples, summary, now)
    panel:Show()
    check("history panel reopens for layout checks", panel:IsShown() and panel.visibleRows == 10, panel.visibleRows)

    local aligned = #panel.columnLayout == #panel.headerFields
    for index, column in ipairs(panel.columnLayout) do
        local headerPoint = panel.headerFields[index].__points and panel.headerFields[index].__points[1]
        local rowPoint = panel.rows[1][column.key].__points and panel.rows[1][column.key].__points[1]
        if
            not headerPoint
            or not rowPoint
            or headerPoint.relativeTo ~= panel.frame
            or rowPoint.relativeTo ~= panel.frame
            or headerPoint.relativePoint ~= "TOPLEFT"
            or rowPoint.relativePoint ~= "TOPLEFT"
            or math.abs((headerPoint.x or 0) - (rowPoint.x or 0)) > 0.01
            or math.abs(panel.headerFields[index]:GetWidth() - panel.rows[1][column.key]:GetWidth()) > 0.01
        then
            aligned = false
            break
        end
    end
    check("history headers align with row columns", aligned)

    local firstRowPoint = panel.rows[1].age.__points[1]
    check(
        "history row text anchors from panel top",
        firstRowPoint.relativeTo == panel.frame
            and firstRowPoint.relativePoint == "TOPLEFT"
            and firstRowPoint.point == "LEFT"
            and firstRowPoint.y < 0,
        tostring(firstRowPoint.relativePoint) .. " " .. tostring(firstRowPoint.y)
    )
    check(
        "history chart labels stay inside panel",
        panel.chartLabelLeft + panel.chartLabelWidth <= panel.frame:GetWidth() - ns.Fonts:Scale(12) + 0.01,
        tostring(panel.chartLabelLeft + panel.chartLabelWidth) .. "/" .. tostring(panel.frame:GetWidth())
    )

    ns.UI:SetTextScale(130)
    UIParent.__width = 760
    UIParent.__height = 520
    panel:Layout()
    panel:Render()
    check(
        "history panel clamps to small parent",
        panel.frame:GetWidth() <= 760 - ns.Fonts:Scale(20) + 0.01
            and panel.frame:GetHeight() <= 520 - ns.Fonts:Scale(20) + 0.01,
        tostring(panel.frame:GetWidth()) .. "x" .. tostring(panel.frame:GetHeight())
    )
    check(
        "history panel reduces visible rows when height-clamped",
        panel.visibleRows >= 1 and panel.visibleRows < 10,
        panel.visibleRows
    )
    check(
        "history visible rows fit above footer",
        ns.Fonts:Scale(228) + panel.visibleRows * ns.Fonts:Scale(18)
            <= panel.frame:GetHeight() - ns.Fonts:Scale(34) + 0.01,
        tostring(panel.visibleRows) .. "/" .. tostring(panel.frame:GetHeight())
    )
    check(
        "history hides rows beyond visible count",
        panel.rows[panel.visibleRows].age:IsShown() and not panel.rows[panel.visibleRows + 1].age:IsShown(),
        tostring(panel.visibleRows)
    )
    panel:Key("G")
    check("history scroll clamps to visible rows", panel.scroll == #samples - panel.visibleRows, tostring(panel.scroll))
    check(
        "history chart labels stay inside narrow panel",
        panel.chartLabelLeft + panel.chartLabelWidth <= panel.frame:GetWidth() - ns.Fonts:Scale(12) + 0.01,
        tostring(panel.chartLabelLeft + panel.chartLabelWidth) .. "/" .. tostring(panel.frame:GetWidth())
    )

    panel:Key("Esc")
    UIParent.__width = oldWidth
    UIParent.__height = oldHeight
    ns.UI:SetTextScale(100)
end

-- Market actions, boards, kits, and the value lens --------------------------
do
    local oldBrowse = browseResults
    local oldCommodity = commodityResults
    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.Actions.last = nil
    ns.Actions:ClearRules()
    ns.Targets:ClearAll()
    ns.Kits:Delete("smokekit")
    ns.db.autoShow = true
    ns.db.valueLens = true
    ns.db.postRulesEnabled = true
    favoriteItemID = nil
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    check("market smoke live", ns.UI:IsShown() and not ns.UI.state.demo and ns.Auction:IsActive())

    browseResults = {
        {
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1200,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
    }
    commodityResults = {
        { auctionID = 501, quantity = 10, unitPrice = 1200, timeLeftSeconds = 3600, owners = { "Seller A" } },
        { auctionID = 502, quantity = 20, unitPrice = 1300, timeLeftSeconds = 7200, owners = { "Seller B" } },
    }

    -- Capped buy: a quote that moves above the ceiling is cancelled automatically.
    calls.startPurchase = nil
    calls.cancelPurchase = nil
    calls.confirmPurchase = nil
    ns.Commands:Run('buy 20 "Copper Ore" <= 13s')
    check("buy intent resolving", ns.Actions.job ~= nil)
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("buy intent resolved detail", ns.Auction.mode == "detail")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "buy intent requested quote",
        calls.startPurchase and calls.startPurchase.quantity == 20,
        calls.startPurchase and calls.startPurchase.quantity
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1400, 28000)
    check("over-cap quote cancelled", calls.cancelPurchase == true and not ns.UI.confirm:IsShown())
    check("over-cap quote not confirmed", calls.confirmPurchase == nil)
    check("over-cap quote clears active buy", ns.Actions.activeBuy == nil)
    check("over-cap quote not remembered", ns.Actions.last == nil)

    -- A quote within the ceiling uses the normal confirmation and is remembered.
    calls.startPurchase = nil
    calls.confirmPurchase = nil
    ns.Auction:ClearPending()
    ns.UI:SetTab("buy")
    ns.Commands:Run('buy 20 "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("buy intent quote within cap", calls.startPurchase and calls.startPurchase.quantity == 20)
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1200, 24000)
    check("within-cap quote opens confirm", ns.UI.confirm:IsShown())
    ns.Keymap:OnKey("y", "Y")
    check("buy confirm submits purchase", calls.confirmPurchase and calls.confirmPurchase.quantity == 20)
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "buy intent remembered",
        ns.Actions.last and ns.Actions.last.kind == "buy" and ns.Actions.last.maxPrice == 1500
    )
    flushTimers()
    ns.Auction:ClearPending()

    -- Targets: add through resolution, open the board, and refresh via a headless check.
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Commands:Run('want "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local targets = ns.Targets:List()
    check("want added target", #targets == 1 and targets[1].itemID == 2770 and targets[1].quantity == nil, #targets)
    ns.Commands:Run("wants")
    check("target board shown", ns.UI.board:IsShown() and ns.UI.state.mode == "BOARD")
    check("target board row built", ns.UI.board.items[1] ~= nil and ns.UI.board.items[1].type == "target")
    ns.Targets:Add(2771, "Test Item", 2000)
    ns.UI.board:Render()
    check(
        "target board relative gutter",
        ns.UI.board.rows[1].gutter:GetText() == "1"
            and ns.UI.board.rows[2].gutter:GetText() == "1"
            and not ns.UI.board.rows[3]:IsShown()
    )
    ns.Targets:Remove(ns.Targets:KeyFor(2771))
    ns.UI.board:Render()
    ns.UI.board:Key("r")
    check("target board checking", ns.UI.board.busy and ns.Actions.observe ~= nil)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("target board refresh finished", not ns.UI.board.busy and ns.Actions.observe == nil)
    local target = ns.Targets:List()[1]
    check(
        "target observation recorded",
        target.obs and target.obs.best == 1200 and target.obs.available == 30,
        target.obs and target.obs.available
    )
    check(
        "target board status ready",
        ns.UI.board.items[1] and ns.UI.board.items[1].status == "ready",
        ns.UI.board.items[1] and ns.UI.board.items[1].status
    )
    ns.UI.board:Key("e")
    check(
        "target board edit opens prompt above board",
        ns.UI:IsPromptOpen() and ns.UI.prompt.frame:GetFrameLevel() > ns.UI.board.frame:GetFrameLevel()
    )
    check("target edit prompt contains only price", ns.UI.prompt.edit:GetText() == "15s", ns.UI.prompt.edit:GetText())
    ns.UI.prompt.edit:SetText("12s")
    ns.UI.prompt:Submit()
    target = ns.Targets:List()[1]
    check(
        "target board edit saves cap",
        target and target.maxPrice == 1200 and target.quantity == nil,
        target and target.maxPrice
    )
    ns.UI.board:Key("Enter")
    check(
        "target Enter prompts for buy quantity",
        ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "30",
        ns.UI.prompt.edit:GetText()
    )
    ns.UI.prompt:Close()
    ns.UI.board:Key("Space")
    check(
        "target Space prompts for buy quantity",
        ns.UI:IsPromptOpen() and ns.UI.prompt.edit:GetText() == "30",
        ns.UI.prompt.edit:GetText()
    )
    ns.UI.prompt:Close()
    ns.UI.board:Key("d")
    check("target board delete asks to confirm", ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM")
    ns.Keymap:OnKey("y", "Y")
    check("target board delete removes target", #ns.Targets:List() == 0)
    check("target board returns after confirm", ns.UI.board:IsShown() and ns.UI.state.mode == "BOARD", ns.UI.state.mode)
    ns.UI.board:Key("Esc")
    check("target board closed", not ns.UI.board:IsShown() and ns.UI.state.mode == "NORMAL", ns.UI.state.mode)

    -- Kits: add a component, preflight, and walk a confirmed run.
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.Auction:ClearPending()
    ns.UI:SetTab("buy")
    ns.Commands:Run('kit add smokekit 5 "Copper Ore" <= 15s')
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local kit = ns.Kits:Get("smokekit")
    check("kit component added by command", kit and #kit.components == 1 and kit.components[1].itemID == 2770)
    ns.Kits:SetUseBags("smokekit", false)
    calls.startPurchase = nil
    calls.confirmPurchase = nil
    ns.Commands:Run("kit run smokekit")
    check("kit preflight started", ns.UI.board:IsShown() and ns.UI.board.busy and ns.Actions.observe ~= nil)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("kit run active after preflight", ns.Actions.kitRun ~= nil and ns.Actions.kitRun.index == 1)
    check(
        "kit first step querying lots",
        ns.Actions.job ~= nil and ns.Actions.job.kind == "kitbuy",
        ns.Actions.job and ns.Actions.job.kind
    )
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "kit first step requested quote",
        calls.startPurchase and calls.startPurchase.quantity == 5,
        calls.startPurchase and calls.startPurchase.quantity
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1200, 6000)
    check("kit quote waits for confirmation", ns.UI.confirm:IsShown())
    ns.Keymap:OnKey("y", "Y")
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "kit step spend recorded",
        ns.Actions.kitRun and ns.Actions.kitRun.spent == 6000,
        ns.Actions.kitRun and ns.Actions.kitRun.spent
    )
    flushTimers()
    check(
        "kit run completed",
        ns.Actions.kitRun == nil and ns.UI.board:IsShown() and ns.UI.board.kind == "kit",
        ns.UI.board.kind
    )
    for _, handler in ipairs((ns.UI.board.frame.__hooks and ns.UI.board.frame.__hooks.OnMouseDown) or {}) do
        handler(ns.UI.board.frame, "MiddleButton")
    end
    check(
        "middle click returns kit board to kits",
        ns.UI.board:IsShown() and ns.UI.board.kind == "kits" and ns.UI.state.mode == "BOARD",
        tostring(ns.UI.board.kind) .. "/" .. tostring(ns.UI.state.mode)
    )
    ns.UI.board:Key("Esc")
    ns.Auction:ClearPending()
    do
        ns.UI:OpenBoard("kit", { kit = "smokekit" })
        local planCalls = 0
        local originalPlan = ns.Kits.Plan
        ns.Kits.Plan = function(...)
            planCalls = planCalls + 1
            return originalPlan(...)
        end
        ns.UI.board:Move(1)
        ns.Kits.Plan = originalPlan
        check("kit board cursor move avoids replanning", planCalls == 0, planCalls)
        ns.UI.board:Key("Esc")
    end

    -- A quote that drifts above the remaining kit budget is cancelled and pauses the run.
    ns.Kits:SetBudget("smokekit", 6100)
    calls.startPurchase = nil
    calls.cancelPurchase = nil
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Commands:Run("kit run smokekit")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("budget test requested quote", calls.startPurchase and calls.startPurchase.quantity == 5)
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1300, 6500)
    check("kit budget breach cancels quote", calls.cancelPurchase == true and not ns.UI.confirm:IsShown())
    check(
        "kit budget breach pauses run",
        ns.Actions.kitRun ~= nil and ns.Actions.kitRun.paused == true and ns.Actions.kitRun.spent == 0
    )
    ns.Commands:Run("kit stop smokekit")
    check("paused kit can be stopped", ns.Actions.kitRun == nil)
    ns.Kits:SetBudget("smokekit", 0)
    ns.Auction:ClearPending()

    -- Value lens: like-for-like lowest price against history, sort, and toggle.
    local now = ns.History:Now()
    local itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local historyKey = ns.History:KeyFor(2770, itemKey)
    ns.History:ClearKey(historyKey)
    for index = 3, 0, -1 do
        ns.History:Record(2770, {
            min = 900,
            market = 1000,
            qty = 30,
            t = now - index * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    (function()
        local summaryRow = { itemID = 2770, itemKey = itemKey }
        local firstSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        local cachedSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        check("history row summary is cached", firstSummary ~= "" and cachedSummary == firstSummary, firstSummary)
        ns.History:Record(2770, {
            min = 900,
            market = 1000,
            qty = 30,
            t = now,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
        local updatedSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        check(
            "history row summary cache invalidates on record",
            updatedSummary ~= firstSummary and updatedSummary:find("(5)", 1, true) ~= nil,
            updatedSummary
        )
        local savedClock = ns.History.clock
        ns.History.clock = function()
            return now + 31 * 86400
        end
        local expiredSummary = ns.UI.HistoryPanel.SummaryForRow(summaryRow)
        ns.History.clock = savedClock
        check("history row summary cache expires with rolling window", expiredSummary == "", expiredSummary)
    end)()
    ns.Value:ClearCache()
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    browseResults = {
        {
            itemKey = itemKey,
            minPrice = 720,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
        {
            itemKey = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 2000,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    local bronze
    for _, row in ipairs(ns.UI.state.rows) do
        if row.itemID == 2770 then
            bronze = row
            break
        end
    end
    check("value lens annotates browse row", bronze and bronze.valueText == "-20%", bronze and bronze.valueText)
    check("value lens leaves unknown row blank", ns.UI.state.rows[2] and ns.UI.state.rows[2].valueText == nil)
    local bronzeFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and ns.UI.state.rows[frame.dataIndex] == bronze then
            bronzeFrame = frame
            break
        end
    end
    check(
        "value lens shown in row name",
        bronzeFrame and bronzeFrame.texts[2]:GetText():find("-20%", 1, true) ~= nil,
        bronzeFrame and bronzeFrame.texts[2]:GetText()
    )
    ns.Commands:Run("sort value")
    check("value sort selected", ns.UI.state.sort.field == "value")
    check(
        "value sort puts discount first",
        ns.UI.state.rows[1] and ns.UI.state.rows[1].itemID == 2770,
        ns.UI.state.rows[1] and ns.UI.state.rows[1].itemID
    )
    ns.Commands:Run("set lens=off")
    check("value lens off removes annotation", ns.UI.state.rows[1] and ns.UI.state.rows[1].valueText == nil)
    ns.Commands:Run("set lens=on")

    -- Lists show Vim-style relative line numbers in the left gutter.
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI.state:SetCursor(3)
    ns.UI:Refresh()
    local numbered = {}
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            numbered[frame.dataIndex] = frame.texts[1]:GetText()
        end
    end
    check(
        "list relative line numbers",
        numbered[1] == "2" and numbered[2] == "1" and numbered[3] == "3" and numbered[4] == "1",
        tostring(numbered[1])
            .. "/"
            .. tostring(numbered[2])
            .. "/"
            .. tostring(numbered[3])
            .. "/"
            .. tostring(numbered[4])
    )

    browseResults = oldBrowse
    commodityResults = oldCommodity
    ns.Auction:ClearPending()
    ns.UI:Hide()
end

function RunDealFinderTests()
    local function contains(list, value)
        for _, item in ipairs(list or {}) do
            if item == value then
                return true
            end
        end
        return false
    end

    local function columnKeys(spec)
        local keys = {}
        for _, column in ipairs(spec or {}) do
            keys[column.key] = true
        end
        return keys
    end

    local function mainTabsCompact()
        local expectedWidth = ns.Fonts:Scale(56)
        local expectedHeight = ns.Fonts:Scale(18)
        for _, tab in ipairs(ns.UI:GetTabs()) do
            local button = ns.UI.tabButtons[tab]
            if
                not button
                or math.abs(button:GetWidth() - expectedWidth) > 0.01
                or math.abs(button:GetHeight() - expectedHeight) > 0.01
            then
                return false,
                    tostring(tab)
                        .. ":"
                        .. tostring(button and button:GetWidth())
                        .. "x"
                        .. tostring(button and button:GetHeight())
            end
        end
        return true
    end

    local savedBrowse = browseResults
    local savedGetItemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(itemID)
        if itemID == 2770 or itemID == 2771 then
            local name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon =
                savedGetItemInfo(itemID)
            return name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon,
                itemID == 2770 and 700 or 1500
        elseif itemID == 99001 then
            return "Glowing Armor", nil, 3, 35, 30, "Armor", "Mail", 1, "INVTYPE_CHEST", nil, 5000, 4, 3
        elseif itemID == 11137 then
            return "Vision Dust", nil, 1, 1, 1, "Trade Goods", "Reagent", 20, "", nil, 0, 7, 0
        elseif itemID == 11134 then
            return "Lesser Mystic Essence", nil, 1, 1, 1, "Trade Goods", "Reagent", 20, "", nil, 0, 7, 0
        end
        return savedGetItemInfo(itemID)
    end
    ns.Auction:ClearCache("itemMeta")
    local savedDB = _G.ActionHouseDealFinderDB
    local savedDisabled = ns.db.disabledPlugins and ns.db.disabledPlugins["actionhouse.deal-finder"]
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedTop = ns.UI.state.top
    local savedTab = ns.UI.state.tab
    _G.ActionHouseDealFinderDB = nil

    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.db.autoShow = false
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")

    local now = ns.History:Now()
    local itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    ns.History:ClearKey(ns.History:KeyFor(2770, itemKey))
    for index = 3, 0, -1 do
        ns.History:Record(2770, {
            min = 1000,
            market = 1000,
            qty = 30,
            t = now - index * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    ns.Value:ClearCache()

    browseResults = {
        {
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 500,
            totalQuantity = 30,
            containsOwnerItem = false,
        },
        {
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1200,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    local rowsRevisionBefore = ns.Auction:RowsRevision()
    local originalGetItemMeta = ns.Auction.GetItemMeta
    local recordedMetaCalls = 0
    ns.Auction.GetItemMeta = function(self, itemID)
        recordedMetaCalls = recordedMetaCalls + 1
        return originalGetItemMeta(self, itemID)
    end
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check("auction rows revision advances on new Buy results", ns.Auction:RowsRevision() > rowsRevisionBefore)
    local snapshotCopy = ns.UI:GetBuyRowsSnapshot()
    local metaCallsAfterBuy = recordedMetaCalls
    local repeatedBuySnapshot = ns.UI:GetBuyRowsSnapshot()
    check(
        "plugin Buy snapshot cache reuses metadata for unchanged revisions",
        recordedMetaCalls == metaCallsAfterBuy
            and #repeatedBuySnapshot == #snapshotCopy
            and repeatedBuySnapshot[1].name == "Copper Ore"
    )
    snapshotCopy[1].name = "Mutated Snapshot"
    snapshotCopy[1].itemKey.itemID = 999
    check(
        "plugin Buy snapshot is isolated from live rows",
        ns.Auction:GetRows()[1].name == "Copper Ore" and ns.Auction:GetRows()[1].itemKey.itemID == 2770
    )
    local universeSnapshot = ns.UI:GetDealUniverseSnapshot()
    local metaCallsAfterUniverse = recordedMetaCalls
    local universeSample
    for _, entry in ipairs(universeSnapshot) do
        if entry.itemID == 2770 then
            universeSample = entry
            break
        end
    end
    universeSample.quote.price = 1
    universeSample.itemKey.itemID = 1
    if universeSample.history and universeSample.history.recent then
        universeSample.history.recent.median = 1
    end
    local freshUniverse = ns.UI:GetDealUniverseSnapshot()
    check(
        "plugin deal universe snapshot cache reuses metadata for unchanged revisions",
        recordedMetaCalls == metaCallsAfterUniverse
    )
    local universeView = ns.UI:GetDealUniverseView()
    local repeatedUniverseView = ns.UI:GetDealUniverseView()
    local copiedUniverse = ns.UI:GetDealUniverseSnapshot()
    check(
        "plugin deal universe read-only view reuses one canonical table",
        universeView == repeatedUniverseView and copiedUniverse ~= universeView
    )
    local freshSample
    for _, entry in ipairs(freshUniverse) do
        if entry.itemID == 2770 then
            freshSample = entry
            break
        end
    end
    check(
        "plugin deal universe snapshot is isolated",
        freshSample
            and freshSample.quote.price == 500
            and freshSample.itemKey.itemID == 2770
            and (not freshSample.history or not freshSample.history.recent or freshSample.history.recent.median == 1000)
    )
    local currentGetItemInfo = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(itemID, ...)
        if itemID == 2771 then
            local name, link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack, equipLoc, icon =
                currentGetItemInfo(itemID, ...)
            return "Renamed Test Item", link, quality, itemLevel, requiredLevel, itemType, itemSubType, maxStack,
                equipLoc, icon, 2500
        end
        return currentGetItemInfo(itemID, ...)
    end
    local metaRevisionBefore = ns.Auction:ItemMetaRevision()
    ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2771)
    local updatedUniverse = ns.UI:GetDealUniverseSnapshot()
    local updatedSample
    for _, entry in ipairs(updatedUniverse) do
        if entry.itemID == 2771 then
            updatedSample = entry
            break
        end
    end
    check(
        "plugin deal universe refresh picks up item metadata arrival",
        ns.Auction:ItemMetaRevision() > metaRevisionBefore
            and updatedSample ~= nil
            and updatedSample.name == "Renamed Test Item"
            and updatedSample.vendorPrice == 2500
    )
    C_Item.GetItemInfo = currentGetItemInfo
    ns.Auction:OnEvent("GET_ITEM_INFO_RECEIVED", 2771)
    flushTimers()
    ns.Auction.GetItemMeta = originalGetItemMeta

    local pluginNamespace = {}
    local dealsChunk = assert(loadfile("ActionHouse_DealFinder/Deals.lua"))
    dealsChunk("ActionHouse_DealFinder", pluginNamespace)
    local disenchantChunk = assert(loadfile("ActionHouse_DealFinder/Disenchant.lua"))
    disenchantChunk("ActionHouse_DealFinder", pluginNamespace)
    local mainChunk = assert(loadfile("ActionHouse_DealFinder/ActionHouse_DealFinder.lua"))
    mainChunk("ActionHouse_DealFinder", pluginNamespace)
    check(
        "deal finder plugin registers Flip/Vendor/Disenchant tabs to the right of core tabs",
        ns.Plugins:Get("actionhouse.deal-finder") ~= nil
            and table.concat(ns.UI:GetTabs(), ",") == "buy,sell,owned,bids,flip,vendor,disenchant",
        table.concat(ns.UI:GetTabs(), ",")
    )
    local compactOk, compactDetail = mainTabsCompact()
    check(
        "deal finder tabs keep compact main-tab dimensions",
        compactOk,
        compactDetail
    )
    check(
        "deal finder commands appear in completion and open tabs",
        contains(ns.Commands:Complete("fl"), "flip")
            and contains(ns.Commands:Complete("ven"), "vendor")
            and contains(ns.Commands:Complete("dis"), "disenchant")
            and contains(ns.Commands:Complete("tab "), "tab flip")
            and contains(ns.Commands:Complete("tab "), "tab vendor")
            and contains(ns.Commands:Complete("tab "), "tab disenchant")
    )

    ns.Commands:Run("flip")
    flushTimers()
    check(
        "flip command opens Flip tab with conservative recent candidate",
        ns.UI.state.tab == "flip"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].buy == 500
            and ns.UI.state.rows[1].typical == 1000
            and ns.UI.state.rows[1].net == 449
            and ns.UI.state.rows[1].profit == 8980
            and ns.UI.state.rows[1].qty == 30
            and ns.UI.state.rows[1].estimateQty == 20
            and ns.UI.state.rows[1].pct == -50
            and ns.UI.state.rows[1].source == "Buy",
        tostring(#ns.UI.state.rows)
    )
    local flipColumns = columnKeys(ns.UI.list.columns)
    check(
        "flip tab uses source and conservative deal columns",
        flipColumns.index
            and flipColumns.name
            and flipColumns.buy
            and flipColumns.typical
            and flipColumns.pct
            and flipColumns.net
            and flipColumns.profit
            and flipColumns.source
    )
    check(
        "flip row detail explains undercut and post-cut profit",
        tostring(ns.UI.detail:GetText()):find("after 1c undercut + 5% cut", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )
    check(
        "deal finder settings tab is registered",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.deal-finder") ~= nil
    )

    ns.Commands:Run("set flipdiscount=60")
    check(
        "flipdiscount setting raises threshold and empties Flip tab once",
        _G.ActionHouseDealFinderDB.flipdiscount == 60
            and #ns.UI.state.rows == 0
            and tostring(ns.UI.detail:GetText()):find("No Flip candidates", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("No Flip candidates", 1, true) == nil,
        tostring(#ns.UI.state.rows) .. " / " .. tostring(ns.UI.detail:GetText()) .. " / " .. tostring(ns.UI.messageText)
    )
    ns.Commands:Run("set flipdiscount=30")
    check("flipdiscount setting restores Flip candidates", #ns.UI.state.rows == 1)
    ns.Commands:Run("set flipqty=5")
    check(
        "flipqty setting caps Flip estimated quantity",
        _G.ActionHouseDealFinderDB.flipqty == 5
            and ns.UI.state.rows[1].estimateQty == 5
            and ns.UI.state.rows[1].profit == 2245
    )
    ns.Commands:Run("set flipqty=20")
    ns.Commands:Run("set flipmaxage=1")
    check("flipmaxage setting stores the freshness limit", _G.ActionHouseDealFinderDB.flipmaxage == 1)
    ns.Commands:Run("set flipmaxage=7")

    ns.Commands:Run("vendor")
    check(
        "vendor command opens Vendor tab with vendor candidates sorted by profit",
        ns.UI.state.tab == "vendor"
            and #ns.UI.state.rows == 2
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].vendor == 700
            and ns.UI.state.rows[1].profit == 6000
            and ns.UI.state.rows[1].source == "Buy"
            and ns.UI.state.rows[2].name == "Test Item"
            and ns.UI.state.rows[2].buy == 1200
            and ns.UI.state.rows[2].vendor == 1500
            and ns.UI.state.rows[2].profit == 3000,
        tostring(#ns.UI.state.rows)
    )
    local vendorColumns = columnKeys(ns.UI.list.columns)
    check(
        "vendor tab uses vendor profit and source columns",
        vendorColumns.index
            and vendorColumns.name
            and vendorColumns.buy
            and vendorColumns.vendor
            and vendorColumns.profit
            and vendorColumns.source
    )
    check(
        "vendor row detail explains vendor profit",
        tostring(ns.UI.detail:GetText()):find("est vendor profit", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )

    local filtersPanel = ns.UI.filtersPanel
    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    check(
        "F opens the full Vendor Filters panel and stages changes",
        filtersPanel:IsShown()
            and ns.UI.state.mode == "FILTERS"
            and filtersPanel.title:GetText() == "Vendor Filters"
            and not ns.UI.prompt:IsShown()
    )
    local function filterIndex(predicate)
        for index, item in ipairs(filtersPanel.items or {}) do
            if predicate(item) then
                return index
            end
        end
        return nil
    end
    local materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    filtersPanel:Render()
    check(
        "filter panel toggle is staged until Apply",
        pluginNamespace.Deals:GetFilter("vendor").categories.materials == true
            and filtersPanel:IsShown()
            and ns.UI.state.mode == "FILTERS"
    )
    shiftDown = true
    InputSim.pressKey("A")
    shiftDown = false
    flushTimers()
    check(
        "A applies staged category filter and refreshes Vendor tab",
        not filtersPanel:IsShown()
            and pluginNamespace.Deals:GetFilter("vendor").categories.materials == false
            and #ns.UI.state.rows == 0
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    filtersPanel:Render()
    local profitIndex = filterIndex(function(item)
        return item.field == "minProfit"
    end)
    filtersPanel.cursor = profitIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("numeric filter opens the panel editor", filtersPanel:IsEditingText())
    filtersPanel.editorBox:SetText("50s")
    InputSim.pressKey("Enter")
    flushTimers()
    shiftDown = true
    InputSim.pressKey("A")
    shiftDown = false
    flushTimers()
    local appliedVendorFilter = pluginNamespace.Deals:GetFilter("vendor")
    check(
        "panel money filter applies through the shared editor",
        appliedVendorFilter.categories.materials == true
            and appliedVendorFilter.minProfit == 5000
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore",
        tostring(appliedVendorFilter.minProfit) .. " / " .. tostring(#ns.UI.state.rows)
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    materialsIndex = filterIndex(function(item)
        return item.kind == "multi" and item.group == "categories" and item.key == "materials"
    end)
    filtersPanel.cursor = materialsIndex
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    InputSim.pressKey("Esc")
    flushTimers()
    check(
        "Esc discards staged panel changes without applying",
        not filtersPanel:IsShown()
            and pluginNamespace.Deals:GetFilter("vendor").categories.materials == true
            and pluginNamespace.Deals:GetFilter("vendor").minProfit == 5000
            and #ns.UI.state.rows == 1
    )

    shiftDown = true
    InputSim.pressKey("F")
    shiftDown = false
    flushTimers()
    shiftDown = true
    InputSim.pressKey("C")
    shiftDown = false
    flushTimers()
    local clearedVendorFilter = pluginNamespace.Deals:GetFilter("vendor")
    check(
        "C clears the panel filter and restores rows",
        not filtersPanel:IsShown()
            and clearedVendorFilter.minProfit == 0
            and clearedVendorFilter.categories.materials == true
            and #ns.UI.state.rows == 2
    )

    ns.Commands:Run("filter cat=armor")
    check(
        "filter command uses the active plugin tab structured filter",
        #ns.UI.state.rows == 0 and pluginNamespace.Deals:GetFilter("vendor").categories.armor == true
    )
    ns.Commands:Run("filter cat=materials")
    check("filter command replaces previous expression filter", #ns.UI.state.rows == 2)
    ns.Commands:Run("filter")
    check(
        "empty filter command clears the active tab filter",
        #ns.UI.state.rows == 2 and pluginNamespace.Deals:DescribeFilter(pluginNamespace.Deals:GetFilter("vendor")) == "all candidates"
    )

    ns.UI.state.cursor = 1
    InputSim.pressKey("j")
    check("plugin main tab j moves down", ns.UI.state.cursor == 2, tostring(ns.UI.state.cursor))
    InputSim.pressKey("k")
    check("plugin main tab k moves up", ns.UI.state.cursor == 1)
    InputSim.pressKey("s")
    check("plugin main tab s moves down through the panel alias", ns.UI.state.cursor == 2)
    InputSim.pressKey("w")
    check("plugin main tab w moves up through the panel alias", ns.UI.state.cursor == 1)
    InputSim.pressKey("Down")
    check("plugin main tab Down moves down", ns.UI.state.cursor == 2)
    InputSim.pressKey("Up")
    check("plugin main tab Up moves up", ns.UI.state.cursor == 1)
    shiftDown = true
    InputSim.pressKey("G")
    shiftDown = false
    check("plugin main tab G jumps to the last row", ns.UI.state.cursor == 2)
    InputSim.pressKey("g")
    InputSim.pressKey("g")
    check("plugin main tab gg jumps to the first row", ns.UI.state.cursor == 1)
    local firstVendorFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex == 2 then
            firstVendorFrame = frame
            break
        end
    end
    InputSim.simulateClick(firstVendorFrame, 1)
    check("left click selects a plugin main-tab row", ns.UI.state.cursor == 2)

    ns.UI:SetTab("bids")
    flushTimers()
    InputSim.pressKey("l")
    check("main tab cycle moves from core Bids into plugin tabs", ns.UI.state.tab == "flip")
    InputSim.pressKey("l")
    check("main tab cycle moves from Flip to Vendor", ns.UI.state.tab == "vendor")
    InputSim.pressKey("l")
    check("main tab cycle moves from Vendor to Disenchant", ns.UI.state.tab == "disenchant")
    InputSim.pressKey("l")
    check("main tab cycle wraps from last plugin tab to Buy", ns.UI.state.tab == "buy")
    ns.UI:SetTab("vendor")
    flushTimers()
    InputSim.pressKey("h")
    check("main tab cycle moves from Vendor back to Flip", ns.UI.state.tab == "flip")

    calls.browse = nil
    ns.Auction:ResetBrowseRequests()
    InputSim.pressKey("Enter")
    flushTimers()
    check(
        "Enter on Flip row hands off to Buy search",
        ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Copper Ore",
        tostring(calls.browse and calls.browse.searchString)
    )
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

    ns.Commands:Run("vendor")
    flushTimers()
    calls.browse = nil
    local vendorRowFrame
    for _, frame in ipairs(ns.UI.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex == 1 then
            vendorRowFrame = frame
            break
        end
    end
    check("vendor row frame is visible for right click", vendorRowFrame ~= nil)
    InputSim.simulateClick(vendorRowFrame, "RightButton")
    flushTimers()
    check(
        "right click on Vendor row hands off to Buy search",
        ns.UI.state.tab == "buy" and calls.browse ~= nil and calls.browse.searchString == "Copper Ore",
        tostring(calls.browse and calls.browse.searchString)
    )
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:SetTab("buy")
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

    ns.Commands:Run("vendor")
    flushTimers()
    InputSim.pressKey("r")
    check("r refreshes the plugin tab in place", ns.UI.state.tab == "vendor" and #ns.UI.state.rows == 2)

    browseResults = {
        {
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 1000,
            totalQuantity = 10,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.Auction:Search("copper", true)
    ns.UI:SetTab("vendor")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check(
        "Vendor tab refreshes when Buy results change",
        #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Test Item"
            and ns.UI.state.rows[1].profit == 5000,
        tostring(#ns.UI.state.rows)
    )
    ns.UI:SetTab("buy")
    browseResults = {}
    ns.Auction:SetBrowseResults({}, false)
    ns.Auction:Changed(true)
    ns.History:ClearKey(ns.History:KeyFor(2770, itemKey))
    local historySamples = {
        { days = 6, price = 1000 },
        { days = 4, price = 1000 },
        { days = 2, price = 1000 },
        { days = 1, price = 1000 },
        { days = 0, price = 600 },
    }
    for _, sample in ipairs(historySamples) do
        ns.History:Record(2770, {
            min = sample.price,
            market = sample.price,
            qty = sample.days == 0 and 25 or 100,
            t = now - sample.days * 86400,
            src = "scan",
        }, { coalesce = 0, itemKey = itemKey, name = "Copper Ore" })
    end
    ns.Value:ClearCache()
    ns.Commands:Run("set flipfalling=on")
    ns.Commands:Run("flip")
    check(
        "Flip discovers history candidate without live Buy results",
        ns.UI.state.tab == "flip"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Copper Ore"
            and ns.UI.state.rows[1].buy == 600
            and ns.UI.state.rows[1].typical == 1000
            and ns.UI.state.rows[1].net == 349
            and ns.UI.state.rows[1].qty == 25
            and ns.UI.state.rows[1].estimateQty == 20
            and ns.UI.state.rows[1].profit == 6980
            and ns.UI.state.rows[1].source == "History now",
        tostring(#ns.UI.state.rows)
            .. " / "
            .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].source)
            .. " / "
            .. tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].profit)
    )
    ns.Commands:Run("vendor")
    local broadVendorRow
    for _, row in ipairs(ns.UI.state.rows) do
        if row.name == "Copper Ore" then
            broadVendorRow = row
            break
        end
    end
    check(
        "Vendor discovers history candidate without live Buy results",
        ns.UI.state.tab == "vendor"
            and #ns.UI.state.rows >= 1
            and broadVendorRow ~= nil
            and broadVendorRow.buy == 600
            and broadVendorRow.vendor == 700
            and broadVendorRow.qty == 1
            and broadVendorRow.profit == 100
            and broadVendorRow.source == "History now",
        tostring(#ns.UI.state.rows)
            .. " / "
            .. tostring(broadVendorRow and broadVendorRow.source)
    )
    ns.Commands:Run("set flipfalling=off")

    browseResults = {
        {
            itemKey = { itemID = 99001, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            minPrice = 300,
            totalQuantity = 5,
            containsOwnerItem = false,
        },
    }
    ns.UI:SetTab("buy")
    ns.Auction:SetBrowseResults(browseResults, false)
    ns.Auction:Changed(true)
    ns.History:ClearKey(ns.History:KeyFor(11137, nil))
    ns.History:ClearKey(ns.History:KeyFor(11134, nil))
    ns.History:Record(11137, {
        min = 100,
        market = 100,
        qty = 100,
        t = now,
        src = "scan",
    }, { coalesce = 0, name = "Vision Dust" })
    ns.History:Record(11134, {
        min = 200,
        market = 200,
        qty = 100,
        t = now,
        src = "scan",
    }, { coalesce = 0, name = "Lesser Mystic Essence" })
    ns.Commands:Run("disenchant")
    check(
        "Disenchant tab finds eligible armor using material history prices",
        ns.UI.state.tab == "disenchant"
            and #ns.UI.state.rows == 1
            and ns.UI.state.rows[1].name == "Glowing Armor"
            and ns.UI.state.rows[1].buy == 300
            and ns.UI.state.rows[1].typical == 380
            and ns.UI.state.rows[1].net == 80
            and ns.UI.state.rows[1].profit == 400
            and ns.UI.state.rows[1].source == "Buy"
            and ns.UI.state.rows[1].category == "armor",
        string.format(
            "%d / %s / buy=%s typical=%s net=%s profit=%s source=%s cat=%s",
            #ns.UI.state.rows,
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].name),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].buy),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].typical),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].net),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].profit),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].source),
            tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].category)
        )
    )
    local disenchantColumns = columnKeys(ns.UI.list.columns)
    check(
        "Disenchant tab uses value, level, profit, and source columns",
        disenchantColumns.level
            and disenchantColumns.buy
            and disenchantColumns.typical
            and disenchantColumns.profit
            and disenchantColumns.source
    )
    check(
        "Disenchant detail includes material breakdown",
        tostring(ns.UI.detail:GetText()):find("Vision Dust", 1, true) ~= nil
            and tostring(ns.UI.detail:GetText()):find("Glowing Armor", 1, true) ~= nil,
        tostring(ns.UI.detail:GetText())
    )
    ns.Commands:Run("filter cat=armor")
    check("Disenchant category filter keeps armor candidates", #ns.UI.state.rows == 1)
    ns.Commands:Run("filter cat=weapons")
    check("Disenchant category filter hides armor candidates", #ns.UI.state.rows == 0)
    ns.Commands:Run("filter")

    ns.Commands:Run("journal")
    check(
        "unknown journal command stays removed after revert",
        ns.UI.messageText:find("Unknown command", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    local originalGetDealUniverseSnapshot = ns.UI.GetDealUniverseSnapshot
    local originalGetDealUniverseView = ns.UI.GetDealUniverseView
    local universeSnapshotCalls = 0
    local universeViewCalls = 0
    ns.UI.GetDealUniverseSnapshot = function(self)
        universeSnapshotCalls = universeSnapshotCalls + 1
        return originalGetDealUniverseSnapshot(self)
    end
    ns.UI.GetDealUniverseView = function(self)
        universeViewCalls = universeViewCalls + 1
        return originalGetDealUniverseView(self)
    end
    ns.Commands:Run("flip")
    ns.UI:SetTab("vendor")
    ns.UI:SetTab("disenchant")
    ns.UI:SetTab("flip")
    local cachedCycleStart = universeViewCalls
    local cachedSnapshotStart = universeSnapshotCalls
    ns.UI:SetTab("vendor")
    ns.UI:SetTab("disenchant")
    ns.UI:SetTab("flip")
    check(
        "revisiting cached Deal Finder tabs reuses the read-only universe view",
        universeViewCalls == cachedCycleStart and universeSnapshotCalls == cachedSnapshotStart
    )

    ns.Commands:Run("plugins disable actionhouse.deal-finder")
    local disabledCompactOk, disabledCompactDetail = mainTabsCompact()
    check(
        "disabling Deal Finder removes its main tabs and falls back to Buy",
        not contains(ns.UI:GetTabs(), "flip")
            and not contains(ns.UI:GetTabs(), "vendor")
            and not contains(ns.UI:GetTabs(), "disenchant")
            and ns.UI.state.tab == "buy"
            and ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.deal-finder") == nil
            and disabledCompactOk,
        disabledCompactDetail
    )
    check(
        "disabled Deal Finder removes command completion",
        not contains(ns.Commands:Complete("fl"), "flip")
            and not contains(ns.Commands:Complete("ven"), "vendor")
            and not contains(ns.Commands:Complete("dis"), "disenchant")
    )
    local openOk, openMessage = _G.ActionHouseAPI.OpenMainTab("flip")
    check(
        "disabled Deal Finder cannot open a main tab through the API",
        openOk == false and tostring(openMessage):find("disabled", 1, true) ~= nil,
        tostring(openMessage)
    )
    ns.Commands:Run("flip")
    check(
        "disabled Deal Finder command reports disabled state",
        tostring(ns.UI.messageText):find("Plugin Deal Finder is disabled.", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    ns.Commands:Run("plugins enable actionhouse.deal-finder")
    local restoredCompactOk, restoredCompactDetail = mainTabsCompact()
    check(
        "re-enabling Deal Finder restores compact main tabs",
        contains(ns.UI:GetTabs(), "flip")
            and contains(ns.UI:GetTabs(), "vendor")
            and contains(ns.UI:GetTabs(), "disenchant")
            and restoredCompactOk,
        restoredCompactDetail
    )
    local beforeReenableRefresh = universeViewCalls
    local beforeReenableSnapshots = universeSnapshotCalls
    ns.Commands:Run("flip")
    check(
        "re-enabling Deal Finder rebuilds rows through read-only universe view",
        universeViewCalls == beforeReenableRefresh + 1
            and universeSnapshotCalls == beforeReenableSnapshots
            and ns.UI.state.tab == "flip",
        string.format(
            "views=%d->%d snapshots=%d->%d tab=%s rows=%d",
            beforeReenableRefresh,
            universeViewCalls,
            beforeReenableSnapshots,
            universeSnapshotCalls,
            tostring(ns.UI.state.tab),
            #ns.UI.state.rows
        )
    )
    ns.UI:SetTab("buy")
    ns.UI.GetDealUniverseSnapshot = originalGetDealUniverseSnapshot
    ns.UI.GetDealUniverseView = originalGetDealUniverseView

    local tempHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.main-tab-validation",
        name = "Main Tab Validation",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
    })
    local reservedOk = tempHandle:AddMainTab({
        id = "buy",
        name = "Bad",
        columns = { { key = "name", label = "Item", width = 1, align = "LEFT" } },
        getRows = function()
            return {}
        end,
    })
    local duplicateOk = tempHandle:AddMainTab({
        id = "flip",
        name = "Bad Duplicate",
        columns = { { key = "name", label = "Item", width = 1, align = "LEFT" } },
        getRows = function()
            return {}
        end,
    })
    check(
        "plugin main tabs reject reserved and duplicate ids",
        reservedOk == false and duplicateOk == false
    )
    tempHandle.Unregister()

    local status = table.concat(_G.ActionHouseAPI.GetStatusLines(), "\n")
    check(
        "deal finder contributes probe status lines",
        status:find("flip threshold: 30%", 1, true) ~= nil
            and status:find("vendor rows:", 1, true) ~= nil,
        status
    )

    do
        local savedInfo = C_Item.GetItemInfo
        local savedRequestLoad = C_Item.RequestLoadItemDataByID
        local requested = {}
        C_Item.GetItemInfo = function(itemID, ...)
            if itemID == 2772 then
                return nil
            end
            return savedInfo(itemID, ...)
        end
        C_Item.RequestLoadItemDataByID = function(itemID)
            requested[itemID] = (requested[itemID] or 0) + 1
        end
        local historyKey = ns.History:KeyFor(2772, nil)
        ns.History:ClearKey(historyKey)
        local metaNow = ns.History:Now()
        for index = 4, 0, -1 do
            ns.History:Record(2772, {
                min = index == 0 and 500 or 1000,
                market = index == 0 and 500 or 1000,
                qty = 10,
                t = metaNow - index * 86400,
                src = "scan",
            }, { coalesce = 0 })
        end
        ns.Auction:RemoveCache("itemMeta", 2772)
        ns.Commands:Run("set flipfalling=on")
        ns.UI:SetTab("flip")
        local placeholderRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                placeholderRow = row
                break
            end
        end
        check(
            "deal finder shows placeholder item until metadata arrives",
            placeholderRow ~= nil
                and placeholderRow.name == "Item 2772"
                and (requested[2772] or 0) >= 1,
            tostring(placeholderRow and placeholderRow.name) .. "/" .. tostring(requested[2772])
        )
        local beforeRetry = requested[2772] or 0
        flushTimers(0.5)
        check(
            "missing item data requests retry while pending",
            (requested[2772] or 0) > beforeRetry,
            tostring(beforeRetry) .. "->" .. tostring(requested[2772])
        )
        local beforeFailedEvent = requested[2772] or 0
        ns.Auction:OnEvent("ITEM_DATA_LOAD_RESULT", 2772, false)
        flushTimers(1.0)
        local failedRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                failedRow = row
                break
            end
        end
        check(
            "failed item data load stops retries and leaves the placeholder unchanged",
            failedRow ~= nil
                and failedRow.name == "Item 2772"
                and (requested[2772] or 0) == beforeFailedEvent,
            tostring(failedRow and failedRow.name) .. "/" .. tostring(requested[2772])
        )
        C_Item.GetItemInfo = function(itemID, ...)
            if itemID == 2772 then
                return "Copper Claymore", nil, 2, 30, 20, "Weapon", "Sword", 1, "INVTYPE_WEAPON", nil, 1500, 2, 8
            end
            return savedInfo(itemID, ...)
        end
        ns.Auction:OnEvent("ITEM_DATA_LOAD_RESULT", 2772, true)
        local stillPlaceholder = true
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 and row.name ~= "Item 2772" then
                stillPlaceholder = false
                break
            end
        end
        flushTimers(0)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 and row.name ~= "Item 2772" then
                stillPlaceholder = false
                break
            end
        end
        check(
            "deal finder waits briefly before refreshing arrived metadata",
            stillPlaceholder
        )
        flushTimers(0.25)
        local refreshedRow
        for _, row in ipairs(ns.UI.state.rows) do
            if row.itemID == 2772 then
                refreshedRow = row
                break
            end
        end
        check(
            "deal finder refreshes item metadata on active plugin tab",
            refreshedRow ~= nil
                and refreshedRow.name == "Copper Claymore"
                and refreshedRow.quality == 2
                and refreshedRow.level == 30,
            tostring(refreshedRow and refreshedRow.name)
                .. "/"
                .. tostring(refreshedRow and refreshedRow.quality)
                .. "/"
                .. tostring(refreshedRow and refreshedRow.level)
        )
        C_Item.GetItemInfo = savedInfo
        C_Item.RequestLoadItemDataByID = savedRequestLoad
        ns.History:ClearKey(historyKey)
        ns.Commands:Run("set flipfalling=off")
        ns.UI:SetTab("buy")
    end

    _G.ActionHouseAPI.UnregisterPlugin("actionhouse.deal-finder")
    C_Item.GetItemInfo = savedGetItemInfo
    ns.Auction:ClearCache("itemMeta")
    _G.ActionHouseDealFinderDB = savedDB
    if savedDisabled ~= nil then
        ns.db.disabledPlugins = ns.db.disabledPlugins or {}
        ns.db.disabledPlugins["actionhouse.deal-finder"] = savedDisabled
    elseif ns.db.disabledPlugins then
        ns.db.disabledPlugins["actionhouse.deal-finder"] = nil
    end
    browseResults = savedBrowse
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.top = savedTop
    ns.UI.state.tab = savedTab
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    ns.UI:Hide()
end
RunDealFinderTests()

-- Plugin visual bulk buying -------------------------------------------------
;(function()
    local function copyRow(row)
        local copy = {}
        for key, value in pairs(row) do
            copy[key] = value
        end
        return copy
    end

    local savedBrowse = browseResults
    local savedCommodity = commodityResults
    local savedItemResults = {}
    for index, row in ipairs(itemResults) do
        savedItemResults[index] = row
    end
    local savedRows = ns.UI.state.rows
    local savedCursor = ns.UI.state.cursor
    local savedTop = ns.UI.state.top
    local savedTab = ns.UI.state.tab
    local savedMode = ns.UI.state.mode
    local savedConfirm = ns.db.confirm
    ns.db.confirm = "always"

    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.db.autoShow = false
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")

    local probeRows = {}
    local probeHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.plugin-buy-queue",
        name = "Queue Probe",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
    })
    probeHandle:AddMainTab({
        id = "queueprobe",
        name = "Queue Probe",
        defaultSort = { field = "buy", asc = true },
        columns = {
            { key = "index", label = "#", width = 0.1, align = "RIGHT" },
            { key = "name", label = "ITEM", width = 0.45, align = "LEFT" },
            { key = "qty", label = "QTY", width = 0.15, align = "RIGHT" },
            { key = "buy", label = "BUY", width = 0.3, align = "RIGHT" },
        },
        getRows = function()
            return probeRows
        end,
    })

    local key1 = { itemID = 2771, itemLevel = 32, itemSuffix = 0, battlePetSpeciesID = 0 }
    local key2 = { itemID = 2772, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local key0 = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    local function probeRow(name, itemID, itemKey, buy)
        return {
            view = "plugin",
            name = name,
            itemID = itemID,
            itemKey = itemKey,
            buy = buy,
            qty = 1,
            source = "Buy",
            sourceType = "buy",
        }
    end
    local function resetCalls()
        calls.browse = nil
        calls.search = nil
        calls.placeBid = nil
        calls.placeBids = {}
        calls.startPurchase = nil
        calls.confirmPurchase = nil
        calls.cancelPurchase = nil
    end
    local function selectAllProbeRows()
        ns.UI:SetTab("queueprobe")
        ns.UI.state:SetCursor(1)
        ns.UI.state:StartVisual()
        ns.UI.state:SetCursor(#ns.UI.state.rows)
        ns.UI:Refresh()
    end
    local function itemResult(auctionID, itemKey, buyoutAmount)
        return {
            auctionID = auctionID,
            itemKey = itemKey,
            itemLink = "item:" .. tostring(itemKey.itemID),
            quantity = 1,
            bidAmount = math.max(1, buyoutAmount - 1000),
            buyoutAmount = buyoutAmount,
            timeLeft = 2,
            owners = { "Seller" },
            containsOwnerItem = false,
        }
    end

    probeRows = {
        probeRow("Test Item", 2771, key1, 300000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    check(
        "plugin visual B opens bulk buy summary without purchasing",
        ns.UI.confirm:IsShown()
            and ns.UI.state.mode == "CONFIRM"
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
            and #(calls.placeBids or {}) == 0
            and not ns.Actions.buyQueue,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("n")
    check(
        "plugin bulk buy summary cancel starts nothing",
        not ns.UI.confirm:IsShown() and not ns.Actions.buyQueue and #(calls.placeBids or {}) == 0
    )
    selectAllProbeRows()
    InputSim.pressKey("Enter")
    check(
        "plugin visual Enter opens bulk buy summary",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
    )
    InputSim.pressKey("n")
    probeRows = {
        probeRow("Test Item", 2771, key1, 300000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    local probeFrame = rowFrameFor(2)
    InputSim.simulateClick(probeFrame, 2)
    check(
        "plugin visual right click opens bulk buy summary",
        probeFrame ~= nil
            and ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Buy 2 selected items", 1, true) ~= nil
    )
    InputSim.pressKey("n")

    -- Buy the first selected item, then cancel the second Blizzard popup.
    probeRows = {
        probeRow("Copper Claymore", 2772, key2, 150000),
        probeRow("Test Item", 2771, key1, 300000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    check(
        "plugin bulk buy starts with the first selected search",
        ns.UI.state.tab == "buy"
            and calls.browse ~= nil
            and calls.browse.searchString == "Copper Claymore"
            and not ns.UI.confirm:IsShown(),
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key2,
            minPrice = 100000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    check(
        "plugin bulk buy opens the matched item detail",
        ns.Auction.mode == "detail" and calls.search ~= nil and calls.search.itemKey.itemID == 2772
    )
    setItemResults({ itemResult(602, key2, 100000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key2)
    check(
        "plugin bulk buy goes straight to Blizzard popup without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 602
            and __securePopups.BUYOUT_AUCTION.data.buyout == 100000
            and #(calls.placeBids or {}) == 0,
        tostring(ns.UI.confirm:IsShown())
            .. "/"
            .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick("BUYOUT_AUCTION")
    check(
        "plugin bulk buy Blizzard popup places the first buyout",
        #(calls.placeBids or {}) == 1
            and calls.placeBids[1].auctionID == 602
            and calls.placeBids[1].amount == 100000,
        calls.placeBids and calls.placeBids[1] and calls.placeBids[1].amount
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 602)
    check(
        "plugin bulk buy advances after first purchase settles",
        calls.browse ~= nil
            and calls.browse.searchString == "Test Item"
            and #(calls.placeBids or {}) == 1
            and not ns.UI.confirm:IsShown()
            and ns.Actions.buyQueue ~= nil,
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key1,
            minPrice = 200000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    setItemResults({ itemResult(601, key1, 250000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    check(
        "plugin bulk buy opens Blizzard popup for the second item without addon confirmation",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION ~= nil
            and __securePopups.BUYOUT_AUCTION.data.auctionID == 601
            and __securePopups.BUYOUT_AUCTION.data.buyout == 250000
            and #(calls.placeBids or {}) == 1,
        tostring(ns.UI.confirm:IsShown())
            .. "/"
            .. tostring(__securePopups.BUYOUT_AUCTION and __securePopups.BUYOUT_AUCTION.data.auctionID)
    )
    InputSim.pressKey("n")
    check(
        "plugin bulk buy cancel stops remaining purchases",
        not ns.UI.confirm:IsShown()
            and __securePopups.BUYOUT_AUCTION == nil
            and not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 1
            and tostring(ns.UI.messageText):find("cancelled", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("Bought 1 of 2", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Price-cap and missing-listing failures skip rows without buying.
    probeRows = {
        probeRow("Test Item", 2771, key1, 100000),
        probeRow("Copper Claymore", 2772, key2, 150000),
    }
    selectAllProbeRows()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    browseResults = {
        {
            itemKey = key1,
            minPrice = 250000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    setItemResults({ itemResult(611, key1, 250000) })
    ns.Auction:OnEvent("ITEM_SEARCH_RESULTS_UPDATED", key1)
    flushTimers(0)
    check(
        "plugin bulk buy skips rows above the listed price cap",
        calls.browse ~= nil
            and calls.browse.searchString == "Copper Claymore"
            and #(calls.placeBids or {}) == 0
            and not ns.UI.confirm:IsShown(),
        tostring(calls.browse and calls.browse.searchString)
    )
    browseResults = {
        {
            itemKey = key1,
            minPrice = 250000,
            totalQuantity = 1,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers(0)
    check(
        "plugin bulk buy skips missing live listings and finishes",
        not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 0
            and tostring(ns.UI.messageText):find("skipped 2", 1, true) ~= nil
            and tostring(ns.UI.messageText):find("bought 0", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Commodity rows use the existing quote and hardware-confirm flow.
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
    probeRows = { probeRow("Copper Ore", 2770, key0, 1200) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    browseResults = {
        {
            itemKey = key0,
            minPrice = 1150,
            totalQuantity = 60,
            containsOwnerItem = false,
        },
    }
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "plugin bulk buy confirms commodity rows before requesting a quote",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Copper Ore", 1, true) ~= nil
            and calls.startPurchase == nil
            and #(calls.placeBids or {}) == 0,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("y")
    check(
        "plugin bulk buy hardware confirm starts commodity purchase",
        calls.startPurchase ~= nil and calls.startPurchase.itemID == 2770 and calls.startPurchase.quantity == 1
    )
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1150, 1150)
    check(
        "plugin bulk buy shows commodity quote confirmation",
        ns.UI.confirm:IsShown()
            and tostring(ns.UI.confirm.text:GetText()):find("Copper Ore", 1, true) ~= nil
            and calls.confirmPurchase == nil,
        tostring(ns.UI.confirm.text and ns.UI.confirm.text:GetText())
    )
    InputSim.pressKey("y")
    check(
        "plugin bulk buy hardware confirm confirms commodity quote",
        calls.confirmPurchase ~= nil
            and calls.confirmPurchase.itemID == 2770
            and calls.confirmPurchase.quantity == 1
    )
    ns.Auction:OnEvent("COMMODITY_PURCHASE_SUCCEEDED")
    check(
        "plugin bulk buy completes after commodity purchase",
        not ns.Actions.buyQueue
            and tostring(ns.UI.messageText):find("Bulk buy complete: bought 1 item", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    flushTimers(1)

    -- A quote above the cap skips the item instead of confirming it.
    commodityResults = {
        {
            auctionID = 101,
            quantity = 20,
            unitPrice = 1000,
            timeLeftSeconds = 3600,
            owners = { "Seller A" },
            containsOwnerItem = false,
        },
    }
    probeRows = { probeRow("Copper Ore", 2770, key0, 1100) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    InputSim.pressKey("y")
    ns.Auction:OnEvent("COMMODITY_PRICE_UPDATED", 1500, 1500)
    flushTimers(0)
    check(
        "plugin bulk buy rejects an over-cap commodity quote without confirming",
        calls.confirmPurchase == nil
            and calls.cancelPurchase == true
            and not ns.UI.confirm:IsShown()
            and not ns.Actions.buyQueue
            and tostring(ns.UI.messageText):find("skipped 1", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    -- Esc aborts a pending plugin bulk search without placing any bid.
    probeRows = { probeRow("Test Item", 2771, key1, 300000) }
    ns.UI:SetTab("queueprobe")
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    resetCalls()
    InputSim.pressKey("B")
    InputSim.pressKey("y")
    InputSim.pressKey("Esc")
    check(
        "plugin bulk buy Esc cancels a pending search",
        not ns.Actions.buyQueue
            and #(calls.placeBids or {}) == 0
            and tostring(ns.UI.messageText):find("Bulk buy cancelled", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )

    probeHandle:Unregister()
    browseResults = savedBrowse
    commodityResults = savedCommodity
    setItemResults(savedItemResults)
    ns.db.confirm = savedConfirm
    if ns.Actions.buyQueue then
        ns.Actions:AbortPluginBuyQueue("test cleanup", false, true)
    end
    if ns.Actions and ns.Actions.OnUIHidden then
        ns.Actions:OnUIHidden()
    end
    ns.UI.state.rows = savedRows
    ns.UI.state.cursor = savedCursor
    ns.UI.state.top = savedTop
    ns.UI.state.tab = savedTab
    ns.UI.state.mode = savedMode
    ns.UI.confirm:Close()
    ns.Auction:ClearPending()
    ns.Auction:ResetBrowseRequests()
    flushTimers()
    ns.UI:Hide()
end)()

-- Command posting, rules, and repeat -----------------------------------------
do
    local oldBrowse = browseResults
    local oldCommodity = commodityResults
    ns.UI:Hide()
    ns.Actions:OnUIHidden()
    ns.Actions.last = nil
    ns.Actions:ClearRules()
    ns.db.autoShow = true
    ns.db.postRulesEnabled = true
    ns.db.confirm = "always"
    favoriteItemID = nil
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.Auction.mode = "browse"
    ns.Auction.detail = nil
    ns.UI:SetTab("buy")
    ns.Sell:RefreshBags()
    commodityResults = {
        { auctionID = 601, quantity = 10, unitPrice = 1200, timeLeftSeconds = 3600, owners = { "Seller A" } },
        { auctionID = 602, quantity = 20, unitPrice = 1300, timeLeftSeconds = 7200, owners = { "Seller B" } },
    }
    calls.postItem = nil

    ns.Commands:Run('post 5 "Copper Ore" under 1c 24h')
    local form = ns.Sell:GetForm()
    check("post command opened form", ns.UI.sellForm:IsShown() and form ~= nil)
    check(
        "post command quantity",
        form and ns.Sell:GetField(form, "quantity").value == 5,
        form and ns.Sell:GetField(form, "quantity").value
    )
    check("post command duration", form and ns.Sell:GetField(form, "duration").value == 3)
    check(
        "forever duration label 24h",
        form and ns.Sell:FieldDisplay(ns.Sell:GetField(form, "duration")) == "24h",
        form and ns.Sell:FieldDisplay(ns.Sell:GetField(form, "duration"))
    )
    check("post command did not submit", calls.postItem == nil)
    ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check(
        "post rule undercuts lowest",
        form and ns.Sell:GetField(form, "unitPrice").value == 1199,
        form and ns.Sell:GetField(form, "unitPrice").value
    )
    check(
        "post rule source shown",
        form and ns.Sell:GetPriceLabel(form) == "lowest -1c",
        form and ns.Sell:GetPriceLabel(form)
    )
    check("ruled post submits through sell form", ns.Sell:PostForm(form, true) == true)
    ns.Sell:HandlePostSuccess()
    local rule = ns.Actions:GetRule(2770)
    check("successful ruled post saved rule", rule and rule.pricing.mode == "under" and rule.pricing.amount == 1)
    check("successful ruled post remembered", ns.Actions.last and ns.Actions.last.kind == "post")
    ns.UI:HideSellForm()
    check("post form closed after test", ns.Sell:GetForm() == nil)

    -- A ruled post without an explicit duration remembers the duration actually used.
    ns.Actions:ClearRules()
    ns.charDB.sellDuration = 3
    ns.Commands:Run('post 5 "Copper Ore" under 1c')
    form = ns.Sell:GetForm()
    check(
        "post command uses saved 24h default",
        form and ns.Sell:GetField(form, "duration").value == 3,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.Sell:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    check("ruled post without duration submits", ns.Sell:PostForm(form, true) == true)
    ns.Sell:HandlePostSuccess()
    rule = ns.Actions:GetRule(2770)
    check("rule remembers actual form duration", rule and rule.duration == 3, rule and rule.duration)
    ns.UI:HideSellForm()
    ns.charDB.sellDuration = nil

    check(
        "forever duration labels and indices",
        ns.Sell:DurationLabel(1) == "2h"
            and ns.Sell:DurationLabel(2) == "8h"
            and ns.Sell:DurationLabel(3) == "24h"
            and ns.Sell:DurationIndexFromHours(2) == 1
            and ns.Sell:DurationIndexFromHours(8) == 2
            and ns.Sell:DurationIndexFromHours(24) == 3
            and ns.Sell:DurationIndexFromHours(12) == nil
            and ns.Sell:DurationIndexFromHours(48) == nil
    )
    check(
        "forever duration normalization",
        ns.Sell:NormalizeDuration(2) == 2
            and ns.Sell:NormalizeDuration(8) == 2
            and ns.Sell:NormalizeDuration(24) == 3
            and ns.Sell:NormalizeDuration(7) == 3
    )
    check("invalid duration displays normalized label", ns.Sell:DurationLabel(7) == "24h", ns.Sell:DurationLabel(7))
    ns.Commands:Run('post 5 "Copper Ore" under 1c 2h')
    form = ns.Sell:GetForm()
    check(
        "post command maps 2h to index 1",
        form and ns.Sell:GetField(form, "duration").value == 1,
        form and ns.Sell:GetField(form, "duration").value
    )
    check("duration text parser maps forever hours", form and ns.Sell:SetFieldFromText(form, "duration", "8h") == true)
    check(
        "sell field parser maps 8h to index 2",
        form and ns.Sell:GetField(form, "duration").value == 2,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.UI:HideSellForm()
    ns.Commands:Run('post 5 "Copper Ore" under 1c 8h')
    form = ns.Sell:GetForm()
    check(
        "post command maps 8h to index 2",
        form and ns.Sell:GetField(form, "duration").value == 2,
        form and ns.Sell:GetField(form, "duration").value
    )
    ns.UI:HideSellForm()

    -- Dot repeats the relative posting rule on the current Sell row.
    ns.UI:SetTab("sell")
    ns.UI:LoadRows(true)
    local sellIndex
    for index, row in ipairs(ns.UI.state.rows) do
        if row.itemID == 2770 and row.kind == "commodity" then
            sellIndex = index
            break
        end
    end
    check("sell bag row available for repeat", sellIndex ~= nil)
    ns.UI.state:SetCursor(sellIndex or 1)
    ns.Keymap:OnKey(".", ".")
    form = ns.Sell:GetForm()
    check(
        "dot repeats post quantity",
        form ~= nil and ns.Sell:GetField(form, "quantity").value == 5,
        form and ns.Sell:GetField(form, "quantity").value
    )
    check("dot reuses relative rule", form and form.pricingRule and form.pricingRule.mode == "under")
    ns.UI:HideSellForm()

    ns.Actions.last = nil
    ns.Actions:ClearRules()
    browseResults = oldBrowse
    commodityResults = oldCommodity
    ns.UI:Hide()
end

-- Owned cancel reconciliation, optimistic suppression, cursor stability -------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ownedResults = {
        {
            auctionID = 701,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 702,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 703,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check("reconciliation fixture rows", ns.UI.state:GetRowCount() == 3, ns.UI.state:GetRowCount())
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    local recRow = ns.UI.state:GetSelected()
    check("reconciliation selected row", recRow and recRow.auctionID == 702, recRow and recRow.auctionID)
    local recCursor = ns.UI.state.cursor
    check("reconciliation cancel accepted", ns.Manage:CancelOwned(recRow) == true)
    SimulateSecurePopupClick()
    calls.queryOwned = nil
    calls.ownedInfoCalls = 0
    ns.Manage:OnEvent("AUCTION_CANCELED", 702)
    flushTimers()
    check(
        "canceled row hidden optimistically despite stale api data",
        ns.UI.state:GetRowCount() == 2 and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == true,
        ns.UI.state:GetRowCount()
    )
    check("optimistic cancel keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)
    check("optimistic cancel avoids owned rescan", calls.ownedInfoCalls == 0, calls.ownedInfoCalls)
    check("cancel schedules owned auction resync", calls.queryOwned ~= nil)

    calls.ownedInfoCalls = 0
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale owned update does not restore canceled row",
        ns.UI.state:GetRowCount() == 2 and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == true,
        ns.UI.state:GetRowCount()
    )
    check("stale owned update keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)

    for index, info in ipairs(ownedResults) do
        if info.auctionID == 702 then
            table.remove(ownedResults, index)
            break
        end
    end
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "fresh owned response clears optimistic cancellation",
        (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[702] == true) == false and ns.UI.state:GetRowCount() == 2,
        ns.UI.state:GetRowCount()
    )
    check("fresh owned response keeps cursor", ns.UI.state.cursor == recCursor, ns.UI.state.cursor)
    ns.UI:Hide()
end

-- Bulk cancel selection, sequential queue, and skipped rows -------------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ownedResults = {
        {
            auctionID = 811,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 4000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 812,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 813,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 0,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 814,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 4000,
            buyoutAmount = 8000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check("bulk fixture rows", ns.UI.state:GetRowCount() == 4, ns.UI.state:GetRowCount())
    calls.cancelAuctions = {}
    ns.UI.state:SetCursor(1)
    ns.UI.state:StartVisual()
    ns.UI.state:SetCursor(4)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("cancel")
    check(
        "bulk cancel opens Blizzard popup for first eligible listing with key hint",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 814
            and calls.cancelAuctions ~= nil
            and #calls.cancelAuctions == 0
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Confirm cancelling 3 auctions", 1, true) ~= nil
            and ns.UI.messageText:find("1 skipped", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
    )
    check(
        "bulk cancel waits for keyboard or Blizzard confirmation",
        #(calls.cancelAuctions or {}) == 0 and ns.Manage:IsCancelJobActive() == true
    )
    ns.Keymap:OnKey("y", "Y")
    check(
        "keyboard y confirms the Blizzard cancel popup",
        #(calls.cancelAuctions or {}) == 1
            and calls.cancelAuctions[1] == 814
            and __securePopups.CANCEL_AUCTION == nil
            and not ns.UI.confirm:IsShown()
            and ns.Manage:IsCancelJobActive() == true,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk progress message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cancelling 1 of 3", 1, true) ~= nil,
        ns.UI.messageText
    )
    local bulkCursor = ns.UI.state.cursor
    ns.Manage:OnEvent("AUCTION_CANCELED", 814)
    check(
        "bulk cancel opens next Blizzard popup after previous cancel event",
        #(calls.cancelAuctions or {}) == 1
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 812
            and ns.Manage:IsCancelJobActive() == true,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    local seen814 = false
    for _, row in ipairs(ns.UI.state.rows) do
        if row.auctionID == 814 then
            seen814 = true
        end
    end
    check("bulk cancel removes first row optimistically", not seen814 and ns.UI.state:GetRowCount() == 3)
    check(
        "bulk cancel preserves cursor within new length",
        ns.UI.state.cursor == math.min(bulkCursor, ns.UI.state:GetRowCount()),
        ns.UI.state.cursor
    )
    ns.ProtectedActions:HandleCancelKey("y", true)
    check(
        "held y repeat does not confirm bulk cancel popup",
        #(calls.cancelAuctions or {}) == 1 and __securePopups.CANCEL_AUCTION ~= nil
    )
    SimulateSecurePopupClick()
    check(
        "mouse click on Blizzard accept sends second cancellation",
        #(calls.cancelAuctions or {}) == 2
            and calls.cancelAuctions[2] == 812
            and __securePopups.CANCEL_AUCTION == nil,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk cancel waits for event before opening third popup",
        __securePopups.CANCEL_AUCTION == nil
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 812)
    check(
        "bulk cancel opens popup for third listing",
        #(calls.cancelAuctions or {}) == 2
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 811
            and ns.Manage:IsCancelJobActive() == true,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick()
    check(
        "third bulk confirmation sends final cancellation from one click",
        #(calls.cancelAuctions or {}) == 3 and calls.cancelAuctions[3] == 811,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "bulk cancel closes Blizzard popup after final confirmation",
        __securePopups.CANCEL_AUCTION == nil and not ns.UI.confirm:IsShown()
    )
    calls.queryOwned = nil
    ns.Manage:OnEvent("AUCTION_CANCELED", 811)
    flushTimers()
    check("bulk cancel job completes", ns.Manage:IsCancelJobActive() == false)
    check(
        "bulk cancel summary message",
        type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Cancelled 3 of 3 auctions", 1, true) ~= nil,
        ns.UI.messageText
    )
    check("bulk cancel leaves skipped expired row", ns.UI.state:GetRowCount() == 1 and ns.UI.state.rows[1].auctionID == 813)
    check("bulk cancel requests one final owned resync", calls.queryOwned ~= nil)

    -- Count prefix selects rows from the cursor.
    ns.Manage.optimisticCancelled = {}
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ownedResults = {
        {
            auctionID = 821,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 822,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 823,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("cancel", 2)
    check(
        "count prefix opens Blizzard cancel popup",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 823,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    ns.Keymap:OnKey("Esc", "ESCAPE")
    check(
        "keyboard Esc cancels bulk cancel popup and stops job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage:IsCancelJobActive() == false
            and #(calls.cancelAuctions or {}) == 3
            and ns.UI.state:GetRowCount() == 3
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("stopped", 1, true) ~= nil,
        ns.UI.messageText
    )

    -- Cancelling the follow-up popup stops the remaining queue.
    ns.UI:PrimaryAction("cancel", 2)
    check(
        "count prefix bulk reopens Blizzard popup",
        __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 823
    )
    ns.Keymap:OnKey("y", "Y")
    check(
        "count prefix bulk starts first cancel via y",
        #(calls.cancelAuctions or {}) == 4 and calls.cancelAuctions[4] == 823,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 823)
    check(
        "follow-up popup opens for final cancel",
        #(calls.cancelAuctions or {}) == 4
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 822
    )
    SimulatePopupCancel()
    check(
        "declining follow-up stops bulk cancel",
        ns.Manage:IsCancelJobActive() == false
            and #(calls.cancelAuctions or {}) == 4
            and __securePopups.CANCEL_AUCTION == nil
            and ns.UI.state:GetRowCount() == 2
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Cancelled 1 of 2 auctions; stopped.", 1, true) ~= nil,
        ns.UI.messageText
    )
    ns.UI:Hide()
end

-- Owned sale notifications update rows locally and survive stale refreshes -----
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 901,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 902,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(2)
    ns.UI:Refresh()
    local notifyCursor = ns.UI.state.cursor
    local function ownedRowByID(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end

    calls.queryOwned = nil
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        902
    )
    ns.Manage:OnEvent("AUCTION_HOUSE_SHOW_NOTIFICATION", Enum.AuctionHouseNotification.AuctionSold)
    local immediateSold = ownedRowByID(902)
    check(
        "sale notification marks row sold before refresh",
        immediateSold and immediateSold.status == "sold",
        immediateSold and immediateSold.status
    )
    check("sale notification does not wait for query", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)
    check("immediate sale notification keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)
    flushTimers()
    check("sale notification sends one owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    check("sale notification waits for owned response", ns.Manage.pendingKind == "owned", ns.Manage.pendingKind)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local staleSold = ownedRowByID(902)
    check(
        "stale active refresh keeps row sold",
        staleSold and staleSold.status == "sold",
        staleSold and staleSold.status
    )
    check("sale notification keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)

    table.remove(ownedResults, 2)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local retainedSold = ownedRowByID(902)
    check(
        "dropped sold row stays visible",
        retainedSold and retainedSold.status == "sold" and ns.UI.state:GetRowCount() == 2,
        retainedSold and retainedSold.status
    )
    check("dropped sold row keeps cursor", ns.UI.state.cursor == notifyCursor, ns.UI.state.cursor)
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Owned status notices defer behind pending queries and cover expiry ------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 911,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 912,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 2000,
            buyoutAmount = 4000,
            timeLeftSeconds = 2000,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 913,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 3000,
            buyoutAmount = 6000,
            timeLeftSeconds = 1500,
            status = 0,
            bidder = nil,
        },
        {
            auctionID = 914,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 4000,
            buyoutAmount = 8000,
            timeLeftSeconds = 1200,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    local pendingCursor = ns.UI.state.cursor
    local function ownedRowByID(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end

    -- A status notice during another owned query updates locally and defers the follow-up query.
    calls.queryOwnedCalls = 0
    ns.Manage:RefreshOwned(true)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        911
    )
    local pendingRow = ownedRowByID(911)
    check(
        "pending query sale still updates row immediately",
        pendingRow and pendingRow.status == "sold",
        pendingRow and pendingRow.status
    )
    flushTimers(0.5)
    check("pending owned query still pending during notice", ns.Manage.pendingKind == "owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers(0)
    check("deferred status refresh waits for response", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    flushTimers()
    check("deferred status refresh sends owned query after response", calls.queryOwnedCalls == 2, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()

    -- Notices while another tab is open skip queries but apply when returning to Owned.
    ns.UI:SetTab("sell")
    flushTimers()
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        912
    )
    flushTimers()
    check("off-tab sale notification skips owned query", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local offTabSold = ownedRowByID(912)
    check(
        "off-tab sale notification applied on return",
        offTabSold and offTabSold.status == "sold",
        offTabSold and offTabSold.status
    )
    check("pending sale keeps cursor", ns.UI.state.cursor == pendingCursor, ns.UI.state.cursor)

    -- Expiry notification without an auction id falls back to the owned refresh.
    ownedResults[3].timeLeftSeconds = 0
    ownedResults[3].bidder = nil
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent("AUCTION_HOUSE_SHOW_NOTIFICATION", Enum.AuctionHouseNotification.AuctionExpired)
    flushTimers()
    check("expiry notification sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local expiredRow = ownedRowByID(913)
    check(
        "expiry notification marks row expired",
        expiredRow and expiredRow.status == "expired",
        expiredRow and expiredRow.status
    )

    -- Expiry event with an auction id updates the row immediately and refreshes.
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent("AUCTION_HOUSE_AUCTIONS_EXPIRED", 914)
    local expiryEventRow = ownedRowByID(914)
    check(
        "expiry event marks row expired before refresh",
        expiryEventRow and expiryEventRow.status == "expired",
        expiryEventRow and expiryEventRow.status
    )
    flushTimers()
    check("expiry event sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Click focus retention and single cancel via confirmation button -------------
do
    ns.UI:ShowDemo("buy")
    flushTimers()
    local function fireHook(frame, script, ...)
        local hooks = frame and frame.__hooks and frame.__hooks[script]
        if hooks then
            for _, handler in ipairs(hooks) do
                handler(frame, ...)
            end
        end
    end

    check(
        "focus binding covers root and panels",
        rawget(ns.UI.blocker, "__ahKeyFocusBound") == true
            and rawget(ns.UI.scanShield, "__ahKeyFocusBound") == true
            and rawget(ns.UI.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.confirm.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.prompt.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.help.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.themePicker.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.historyPanel.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.board.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.filtersPanel.frame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.tutorialPanel.coachFrame, "__ahKeyFocusBound") == true
            and rawget(ns.UI.tutorialPanel.hubFrame, "__ahKeyFocusBound") == true
    )
    check(
        "focus binding covers buttons and dynamic list rows",
        rawget(ns.UI.confirm.confirmButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.confirm.cancelButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.postButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.sellForm.cancelButton, "__ahKeyFocusBound") == true
            and rawget(ns.UI.help.tourButton, "__ahKeyFocusBound") == true
            and rowFrameFor(1)
            and rawget(rowFrameFor(1), "__ahKeyFocusBound") == true
    )
    check(
        "bound controls hook mouse and click events",
        ns.UI.confirm.confirmButton.__hooks
            and ns.UI.confirm.confirmButton.__hooks.OnMouseDown
            and #ns.UI.confirm.confirmButton.__hooks.OnMouseDown > 0
            and ns.UI.confirm.confirmButton.__hooks.OnMouseUp
            and #ns.UI.confirm.confirmButton.__hooks.OnMouseUp > 0
            and ns.UI.confirm.confirmButton.__hooks.OnClick
            and #ns.UI.confirm.confirmButton.__hooks.OnClick > 0,
        tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnMouseDown)
            .. "/"
            .. tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnMouseUp)
            .. "/"
            .. tostring(ns.UI.confirm.confirmButton.__hooks and ns.UI.confirm.confirmButton.__hooks.OnClick)
    )

    keyboardFocus = nil
    fireHook(rowFrameFor(1), "OnMouseDown", "LeftButton")
    check("clicking a list row restores catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))

    ns.UI:OpenConfirm("Focus test?", function() end, function() end)
    keyboardFocus = nil
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "LeftButton")
    check("clicking confirm keeps catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "MiddleButton")
    check(
        "middle click does not dismiss confirm dialog",
        ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM",
        ns.UI.state.mode
    )
    ns.UI.confirm:Resolve(false)

    keyboardFocus = nil
    ns.UI:OpenConfirm("Blocked focus?", function() end, nil, nil, {
        canResolve = function()
            return false
        end,
    })
    fireHook(ns.UI.confirm.confirmButton, "OnMouseDown", "LeftButton")
    ns.UI.frame:ProtectedClick("confirm")
    check(
        "blocked confirm click still keeps catcher focus",
        ns.UI.confirm:IsShown() and keyboardFocus == ns.UI.catcher,
        tostring(keyboardFocus)
    )
    ns.UI.confirm.cancelButton.__scripts.OnClick(ns.UI.confirm.cancelButton, "LeftButton")

    ns.UI:OpenCommand()
    flushTimers()
    check("command prompt initially focused", ns.UI.prompt.edit:HasFocus())
    keyboardFocus = nil
    fireHook(ns.UI.prompt.frame, "OnMouseDown", "LeftButton")
    flushTimers(0)
    check("clicking with prompt open restores prompt focus", ns.UI.prompt.edit:HasFocus(), tostring(keyboardFocus))
    fireHook(ns.UI.prompt.frame, "OnMouseDown", "MiddleButton")
    check(
        "middle click with prompt open closes prompt and restores catcher focus",
        not ns.UI:IsPromptOpen() and keyboardFocus == ns.UI.catcher,
        tostring(keyboardFocus)
    )
    flushTimers()
    check("closing prompt restores catcher focus", keyboardFocus == ns.UI.catcher, tostring(keyboardFocus))

    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ownedResults = {
        {
            auctionID = 951,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.cancelAuctions = {}
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check(
        "right click owned opens Blizzard cancel popup with key hint",
        not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 951
            and ns.Manage:IsCancelJobActive() == true
            and #(calls.cancelAuctions or {}) == 0
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("Cancel this auction?", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cff7cfc00y / Enter / Space|r confirm", 1, true) ~= nil
            and __securePopups.CANCEL_AUCTION.Text:GetText():find("|cffff6060n / Esc|r cancel", 1, true) ~= nil,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.Text:GetText())
    )
    check("opening the cancel popup keeps catcher focus", ns.UI.state.mode == "CONFIRM")
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    check(
        "cancel popup is raised above the ActionHouse frame",
        __testCancelPopup.__strata == "FULLSCREEN_DIALOG"
            and __testCancelPopup.__level > ns.UI.frame:GetFrameLevel()
            and __testCancelPopup.__level > ns.UI.blocker:GetFrameLevel(),
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    check(
        "cancel popup resizes after adding the key hint",
        __testCancelPopup.__resizeCalls == 2,
        __testCancelPopup.__resizeCalls
    )
    ns.Keymap:OnKey("n", "N")
    check(
        "keyboard n dismisses Blizzard cancel popup and clears job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and #(calls.cancelAuctions or {}) == 0
            and ns.UI.state.mode == "NORMAL",
        ns.UI.state.mode
    )
    check(
        "declined cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    rowMouseDown(1, "RightButton")
    check("cancel popup opens before external hide", __securePopups.CANCEL_AUCTION ~= nil)
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    StaticPopup_Hide("CANCEL_AUCTION")
    flushTimers()
    check(
        "externally hidden Blizzard cancel popup clears job",
        __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and #(calls.cancelAuctions or {}) == 0
            and ns.UI.state.mode == "NORMAL",
        ns.UI.state.mode
    )
    check(
        "externally hidden cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    rowMouseDown(1, "RightButton")
    check("cancel popup reopens after decline", __securePopups.CANCEL_AUCTION ~= nil)
    __testCancelPopup = __securePopups.CANCEL_AUCTION
    ns.Keymap:OnKey("y", "Y")
    check(
        "keyboard y confirms single owned cancel from key event",
        #(calls.cancelAuctions or {}) == 1
            and calls.cancelAuctions[1] == 951
            and __securePopups.CANCEL_AUCTION == nil
            and ns.Manage.cancelJob ~= nil
            and ns.UI.state.mode == "NORMAL",
        calls.cancelAuctions and #calls.cancelAuctions
    )
    check(
        "confirmed cancel popup restores Blizzard frame settings",
        __testCancelPopup.__strata == "DIALOG" and __testCancelPopup.__level == 20,
        tostring(__testCancelPopup.__strata) .. "/" .. tostring(__testCancelPopup.__level)
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 951)
    flushTimers()
    check("single keyboard cancel completes job", ns.Manage.cancelJob == nil)

    ownedResults = {
        {
            auctionID = 952,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        },
    }
    ns.Manage.optimisticCancelled = {}
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.cancelAuctions = {}
    local savedPopupShow = StaticPopup_Show
    StaticPopup_Show = function()
        return nil
    end
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    rowMouseDown(1, "RightButton")
    check(
        "unavailable Blizzard cancel popup aborts cleanly",
        ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and not ns.UI.confirm:IsShown()
            and __securePopups.CANCEL_AUCTION == nil
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Cancel failed", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    StaticPopup_Show = savedPopupShow
    rowMouseDown(1, "RightButton")
    check(
        "cancel can be retried after missing popup",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == 952
    )
    ns.Keymap:OnKey("Space", "SPACE")
    check(
        "retry after failed cancel sends normally from Space",
        #(calls.cancelAuctions or {}) == 1 and calls.cancelAuctions[1] == 952,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("ADDON_ACTION_BLOCKED", "ActionHouse", "CancelAuction")
    check(
        "blocked action event aborts the active cancel job and closes prompt",
        ns.Manage.cancelJob == nil
            and not ns.Manage:IsCancelJobActive()
            and __securePopups.CANCEL_AUCTION == nil
            and type(ns.UI.messageText) == "string"
            and ns.UI.messageText:find("Protected auction action was blocked", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    rowMouseDown(1, "RightButton")
    check(
        "cancel can be retried after a blocked event",
        __securePopups.CANCEL_AUCTION ~= nil and __securePopups.CANCEL_AUCTION.data.auctionID == 952
    )
    ns.Keymap:OnKey("Enter", "ENTER")
    check(
        "retry after blocked event sends normally from Enter",
        #(calls.cancelAuctions or {}) == 2 and calls.cancelAuctions[2] == 952,
        calls.cancelAuctions and #calls.cancelAuctions
    )
    ns.Manage:OnEvent("AUCTION_CANCELED", 952)
    flushTimers()
    ns.UI:Hide()
end

-- Partially sold commodity listings stay active and cancellable -------------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function commodityInfo(auctionID, quantity, status)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2770",
            quantity = quantity,
            bidAmount = 7800,
            buyoutAmount = 7800,
            timeLeftSeconds = 3600,
            status = status,
            bidder = nil,
        }
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        commodityInfo(3001, 500, 0),
        commodityInfo(3002, 100, 0),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "partial sale fixture commodity row",
        ownedRow(3001) and ownedRow(3001).kind == "commodity" and ownedRow(3001).status == "active",
        ownedRow(3001) and ownedRow(3001).status
    )
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Copper Ore",
        3001
    )
    check(
        "partial commodity sale notice keeps row active",
        ownedRow(3001) and ownedRow(3001).status == "active"
            and ns.Manage.ownedTerminal["a:3001"] ~= nil
            and ns.Manage.ownedTerminal["a:3001"].status == "sold",
        ownedRow(3001) and ownedRow(3001).status
    )
    flushTimers()
    check("partial commodity notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ownedResults[1].quantity = 208
    ownedResults[1].timeLeftSeconds = 3000
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "refreshed partial commodity row stays active with remaining quantity",
        ownedRow(3001) and ownedRow(3001).status == "active" and ownedRow(3001).qty == 208,
        tostring(ownedRow(3001) and ownedRow(3001).status) .. "/" .. tostring(ownedRow(3001) and ownedRow(3001).qty)
    )
    local partialRow = ownedRow(3001)
    check(
        "partially sold commodity can be cancelled",
        partialRow and ns.Manage:CancelOwned(partialRow) == true
            and __securePopups.CANCEL_AUCTION ~= nil
            and __securePopups.CANCEL_AUCTION.data.auctionID == 3001,
        tostring(__securePopups.CANCEL_AUCTION and __securePopups.CANCEL_AUCTION.data.auctionID)
    )
    SimulateSecurePopupClick()
    table.remove(ownedResults, 1)
    ns.Manage:OnEvent("AUCTION_CANCELED", 3001)
    flushTimers()
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "cancelled partial commodity clears terminal state and stays gone",
        ownedRow(3001) == nil
            and ns.Manage.ownedTerminal["a:3001"] == nil
            and ns.Manage.ownedSnapshots["a:3001"] == nil,
        tostring(ownedRow(3001) and ownedRow(3001).status)
    )

    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Copper Ore",
        3002
    )
    check(
        "full commodity sale notice waits for refresh",
        ownedRow(3002) and ownedRow(3002).status == "active",
        ownedRow(3002) and ownedRow(3002).status
    )
    ownedResults[1].status = 1
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "server-confirmed full commodity sale shows sold",
        ownedRow(3002) and ownedRow(3002).status == "sold",
        ownedRow(3002) and ownedRow(3002).status
    )
    table.remove(ownedResults, 1)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "dropped full commodity sale remains visible as sold",
        ownedRow(3002) and ownedRow(3002).status == "sold",
        ownedRow(3002) and ownedRow(3002).status
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Sold and active rows sharing an auction ID reconcile independently ---------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function sharedInfo(auctionID, quantity, buyout, status, timeLeftSeconds)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2770, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2770",
            quantity = quantity,
            bidAmount = buyout,
            buyoutAmount = buyout,
            timeLeftSeconds = timeLeftSeconds or 3000,
            status = status,
            bidder = nil,
        }
    end
    local function visibleRow(predicate)
        for _, row in ipairs(ns.UI.state.rows) do
            if predicate(row) then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        sharedInfo(4001, 12, 936, 1),
        sharedInfo(4001, 31, 2294, 1),
        sharedInfo(4001, 208, 78, 0, 60),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "owned sold rows pin above sooner active rows",
        ns.UI.state.rows[1]
            and ns.UI.state.rows[1].status == "sold"
            and ns.UI.state.rows[2]
            and ns.UI.state.rows[2].status == "sold"
            and ns.UI.state.rows[3]
            and ns.UI.state.rows[3].qty == 208,
        tostring(ns.UI.state.rows[1] and ns.UI.state.rows[1].status)
            .. "/"
            .. tostring(ns.UI.state.rows[3] and ns.UI.state.rows[3].qty)
    )
    check(
        "shared auction id renders sold and active rows separately",
        ns.UI.state:GetRowCount() == 3
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 208 and row.status == "active"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount())
    )
    local activeRow = visibleRow(function(row)
        return row.qty == 208 and row.status == "active"
    end)
    check("shared auction id active row can cancel", activeRow and ns.Manage:CancelOwned(activeRow) == true)
    SimulateSecurePopupClick()
    ns.Manage:OnEvent("AUCTION_CANCELED", 4001)
    flushTimers()
    check(
        "cancelling active row keeps sold rows sharing its id",
        ns.UI.state:GetRowCount() == 2
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 208
            end) == nil,
        tostring(ns.UI.state:GetRowCount())
    )
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale active row stays hidden while sold rows remain",
        ns.UI.state:GetRowCount() == 2
            and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true) == true
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount())
    )
    table.remove(ownedResults, 3)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "fresh response leaves sold rows intact and clears optimistic cancel",
        ns.UI.state:GetRowCount() == 2
            and (ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true) == false
            and visibleRow(function(row)
                return row.qty == 12 and row.status == "sold"
            end) ~= nil
            and visibleRow(function(row)
                return row.qty == 31 and row.status == "sold"
            end) ~= nil,
        tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring((ns.Manage.optimisticCancelled ~= nil and ns.Manage.optimisticCancelled[4001] == true))
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- API-reported terminal owned rows survive refreshes that drop them ----------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedInfo(auctionID, status, timeLeftSeconds)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 10,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = timeLeftSeconds,
            status = status,
            bidder = nil,
        }
    end
    local function removeOwned(auctionID)
        for index, info in ipairs(ownedResults) do
            if info.auctionID == auctionID then
                table.remove(ownedResults, index)
                return
            end
        end
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = {
        ownedInfo(291, 0, 3000),
        ownedInfo(292, 0, 2000),
        ownedInfo(293, 0, 0),
        ownedInfo(294, 1, 0),
    }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "server terminal rows report expired and sold",
        ns.UI.state:GetRowCount() == 4
            and ownedRow(293)
            and ownedRow(293).status == "expired"
            and ownedRow(294)
            and ownedRow(294).status == "sold",
        tostring(ownedRow(293) and ownedRow(293).status) .. "/" .. tostring(ownedRow(294) and ownedRow(294).status)
    )
    removeOwned(293)
    removeOwned(294)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "dropped server terminal rows remain visible after refresh",
        ns.UI.state:GetRowCount() == 4
            and ownedRow(293)
            and ownedRow(293).status == "expired"
            and ownedRow(294)
            and ownedRow(294).status == "sold",
        tostring(ns.UI.state:GetRowCount())
            .. "/"
            .. tostring(ownedRow(293) and ownedRow(293).status)
            .. "/"
            .. tostring(ownedRow(294) and ownedRow(294).status)
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Pending name-only owned notices expire instead of leaking to new rows ------
do
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedInfo(auctionID)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        }
    end
    local function ownedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    ownedResults = { ownedInfo(971), ownedInfo(972) }
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionExpired,
        "Test Item",
        nil
    )
    check(
        "ambiguous name notice queues pending resolution",
        ns.Manage.ownedPendingByName["test item"] ~= nil
            and ownedRow(971).status == "active"
            and ownedRow(972).status == "active",
        tostring(ns.Manage.ownedPendingByName["test item"])
    )
    advanceTime(20)
    table.remove(ownedResults, 2)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "stale pending name notice expires before marking rows",
        ns.Manage.ownedPendingByName["test item"] == nil
            and ns.UI.state:GetRowCount() == 1
            and ownedRow(971)
            and ownedRow(971).status == "active",
        tostring(ns.UI.state:GetRowCount()) .. "/" .. tostring(ownedRow(971) and ownedRow(971).status)
    )
    ownedResults[#ownedResults + 1] = ownedInfo(973)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "new listing is not marked by expired pending notice",
        ownedRow(973) and ownedRow(973).status == "active",
        ownedRow(973) and ownedRow(973).status
    )
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
end

-- Owned notices normalize links, capture hidden notices, and use chat fallback -
do
    local function run()
    ns.UI:Hide()
    ns.Manage.optimisticCancelled = {}
    ns.Manage.cancelJob = nil
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.db.autoShow = true
    ns.db.confirm = "always"
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local function ownedFixture(auctionID)
        return {
            auctionID = auctionID,
            itemKey = { itemID = 2771, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 },
            itemLink = "item:2771",
            quantity = 1,
            bidAmount = 1000,
            buyoutAmount = 2000,
            timeLeftSeconds = 3000,
            status = 0,
            bidder = nil,
        }
    end
    local function openOwned(ids)
        ns.Manage.ownedTerminal = {}
        ns.Manage.ownedSnapshots = {}
        ns.Manage.ownedPendingByName = {}
        ns.Manage.ownedNotices = {}
        ownedResults = {}
        for _, id in ipairs(ids) do
            ownedResults[#ownedResults + 1] = ownedFixture(id)
        end
        ns.UI:SetTab("owned")
        ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
        flushTimers()
    end
    local function liveOwnedRow(auctionID)
        for _, row in ipairs(ns.UI.state.rows) do
            if row.auctionID == auctionID then
                return row
            end
        end
        return nil
    end
    local function removeOwned(auctionID)
        for index, info in ipairs(ownedResults) do
            if info.auctionID == auctionID then
                table.remove(ownedResults, index)
                return
            end
        end
    end
    local linkText = "|cff1eff00|Hitem:2771::::::::32:::::::|h[Test Item]|h|r"

    openOwned({ 961, 962, 963, 964, 965 })
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        linkText,
        nil
    )
    local linkRow = liveOwnedRow(961)
    local sameNameRow = liveOwnedRow(962)
    check(
        "formatted link notice defers ambiguous same-name row",
        linkRow and linkRow.status == "active" and sameNameRow and sameNameRow.status == "active",
        tostring(linkRow and linkRow.status) .. "/" .. tostring(sameNameRow and sameNameRow.status)
    )
    flushTimers()
    check("link notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    removeOwned(961)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "link notice resolves against dropped row",
        liveOwnedRow(961) and liveOwnedRow(961).status == "sold" and liveOwnedRow(962).status == "active",
        tostring(liveOwnedRow(961) and liveOwnedRow(961).status) .. "/" .. tostring(liveOwnedRow(962).status)
    )

    advanceTime(3)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        "0"
    )
    check(
        "zero auction id defers ambiguous name match",
        liveOwnedRow(962).status == "active" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(962).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )
    flushTimers()
    removeOwned(962)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "zero auction id resolves against dropped row",
        liveOwnedRow(962).status == "sold" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(962).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )

    advanceTime(3)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        nil,
        "964"
    )
    check(
        "string auction id matches exact row",
        liveOwnedRow(964).status == "sold" and liveOwnedRow(963).status == "active",
        tostring(liveOwnedRow(964).status) .. "/" .. tostring(liveOwnedRow(963).status)
    )
    flushTimers()
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()

    -- Notice arrives while ActionHouse is hidden; retained snapshot survives reopen.
    advanceTime(3)
    local queriesBeforeHidden = calls.queryOwnedCalls
    ns.UI:Hide()
    flushTimers()
    removeOwned(965)
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        965
    )
    check("hidden-window sale records terminal status", ns.Manage.ownedTerminal["a:965"] ~= nil)
    check(
        "hidden-window sale skips queries",
        calls.queryOwnedCalls == queriesBeforeHidden,
        tostring(calls.queryOwnedCalls) .. "/" .. tostring(queriesBeforeHidden)
    )
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    local hiddenRow = liveOwnedRow(965)
    check(
        "hidden-window sale appears after reopen despite dropped API row",
        hiddenRow and hiddenRow.status == "sold",
        hiddenRow and hiddenRow.status
    )

    -- Name-only notice before the owned list loads is applied on first build.
    advanceTime(3)
    ns.UI:Hide()
    flushTimers()
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ownedResults = { ownedFixture(966) }
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        nil
    )
    check(
        "unloaded name notice is queued",
        ns.Manage.ownedPendingByName["test item"] ~= nil,
        tostring(ns.Manage.ownedPendingByName["test item"])
    )
    ns.UI:SetTab("owned")
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "queued name notice marks first built row sold",
        liveOwnedRow(966) and liveOwnedRow(966).status == "sold",
        liveOwnedRow(966) and liveOwnedRow(966).status
    )

    -- Chat fallback catches notices without CHAT_MSG_SYSTEM and dedupes notifications.
    advanceTime(3)
    ns.UI:Hide()
    flushTimers()
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Auction:ClearPending()
    ns.UI.state.search = ""
    ns.UI.state.filter = ""
    local oldSoldFormat = rawget(_G, "ERR_AUCTION_SOLD_S")
    local oldExpiredFormat = rawget(_G, "ERR_AUCTION_EXPIRED_S")
    _G.ERR_AUCTION_SOLD_S = "A buyer has been found for your auction of %s."
    _G.ERR_AUCTION_EXPIRED_S = "Your auction of %s has expired."
    openOwned({ 967, 968, 969 })
    local chatStatus, chatName = ns.Manage:MatchChatNotice(
        "|cffffffffA buyer has been found for your auction of " .. linkText .. ".|r"
    )
    check(
        "chat notice parser extracts linked item",
        chatStatus == "sold" and chatName == "Test Item",
        tostring(chatStatus) .. "/" .. tostring(chatName)
    )
    local expireStatus, expireName = ns.Manage:MatchChatNotice("Your auction of [Test Item] has expired.")
    check(
        "chat notice parser handles expiry",
        expireStatus == "expired" and expireName == "Test Item",
        tostring(expireStatus) .. "/" .. tostring(expireName)
    )

    calls.queryOwnedCalls = 0
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    check("chat notice waits briefly before applying", liveOwnedRow(967).status == "active")
    flushTimers(0.1)
    check(
        "chat notice defers ambiguous same-name row",
        liveOwnedRow(967).status == "active" and liveOwnedRow(968).status == "active",
        tostring(liveOwnedRow(967).status) .. "/" .. tostring(liveOwnedRow(968).status)
    )
    flushTimers()
    check("chat notice sends owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    removeOwned(967)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    check(
        "chat notice resolves against dropped row",
        liveOwnedRow(967).status == "sold" and liveOwnedRow(968).status == "active",
        tostring(liveOwnedRow(967).status) .. "/" .. tostring(liveOwnedRow(968).status)
    )

    advanceTime(3)
    calls.queryOwnedCalls = 0
    ns.Manage:OnEvent(
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        Enum.AuctionHouseNotification.AuctionSold,
        "Test Item",
        968
    )
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers()
    check(
        "duplicate chat notice does not mark another stack",
        liveOwnedRow(968).status == "sold" and liveOwnedRow(969).status == "active",
        tostring(liveOwnedRow(968).status) .. "/" .. tostring(liveOwnedRow(969).status)
    )
    check("duplicate notice sends one owned query", calls.queryOwnedCalls == 1, calls.queryOwnedCalls)
    ns.Manage:OnEvent("OWNED_AUCTIONS_UPDATED")
    flushTimers()
    calls.queryOwnedCalls = 0
    ns.Manage.active = false
    ns.Manage:OnChatLine("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers()
    ns.Manage.active = true
    check("inactive chat notice is ignored", calls.queryOwnedCalls == 0, calls.queryOwnedCalls)

    -- ChatFrame hook invokes the fallback parser for visible notices.
    advanceTime(3)
    local oldHook = rawget(_G, "hooksecurefunc")
    local oldChat1 = rawget(_G, "ChatFrame1")
    local oldChatCount = rawget(_G, "NUM_CHAT_WINDOWS")
    _G.hooksecurefunc = function(target, name, callback)
        local original = target[name]
        target[name] = function(self, ...)
            original(self, ...)
            callback(self, ...)
        end
    end
    _G.NUM_CHAT_WINDOWS = 1
    _G.ChatFrame1 = {
        AddMessage = function() end,
    }
    ns.Manage.chatHooked = false
    ns.Manage:HookChat()
    check("chat frame hook installs", ns.Manage.chatHooked == true)
    _G.ChatFrame1:AddMessage("A buyer has been found for your auction of " .. linkText .. ".")
    flushTimers(0.1)
    check(
        "chat frame hook updates owned row",
        liveOwnedRow(969).status == "sold",
        liveOwnedRow(969).status
    )
    _G.hooksecurefunc = oldHook
    _G.ChatFrame1 = oldChat1
    _G.NUM_CHAT_WINDOWS = oldChatCount
    _G.ERR_AUCTION_SOLD_S = oldSoldFormat
    _G.ERR_AUCTION_EXPIRED_S = oldExpiredFormat
    ns.Manage.ownedTerminal = {}
    ns.Manage.ownedSnapshots = {}
    ns.Manage.ownedPendingByName = {}
    ns.Manage.ownedNotices = {}
    ns.UI:Hide()
    end
    run()
end

-- Auctionator integration: navigation, lists, price fallback, and autoscan ----
do
    local mock = {
        calls = {},
        price = 2500,
        age = 2,
        listNames = { "Ore" },
        days = {
            { rawDay = 1, minSeen = 2000, maxSeen = 2200, available = 10 },
            { rawDay = 2, minSeen = 1800, maxSeen = 2000, available = 12 },
        },
        incrementalCalls = 0,
    }
    local v1 = {}
    v1.GetAuctionPriceByItemID = function(callerID, itemID)
        if callerID == "ActionHouse" and (itemID == 2770 or itemID == 2771) then
            return mock.price
        end
        return nil
    end
    v1.GetAuctionAgeByItemID = function(callerID)
        if callerID == "ActionHouse" then
            return mock.age
        end
        return nil
    end
    v1.GetShoppingListItems = function(callerID, name)
        if callerID == "ActionHouse" and name == "Ore" then
            return { '"Copper Ore";;;;;;;;;;;2;;2' }
        end
        return nil
    end
    v1.ConvertFromSearchString = function(callerID, text)
        if callerID == "ActionHouse" then
            return { searchString = "Copper Ore", quantity = 2, maxPrice = 1500 }
        end
        return nil
    end
    v1.ConvertToSearchString = function(callerID, term)
        if callerID == "ActionHouse" then
            return string.format('"%s"|q=%d|max=%s', term.searchString, term.quantity or 1, tostring(term.maxPrice or 0))
        end
        return nil
    end
    v1.CreateShoppingList = function(callerID, name, items)
        mock.calls.created = mock.calls.created or {}
        mock.calls.created[#mock.calls.created + 1] = { callerID = callerID, name = name, items = items }
        local found = false
        for _, existing in ipairs(mock.listNames) do
            if existing == name then
                found = true
            end
        end
        if not found then
            mock.listNames[#mock.listNames + 1] = name
        end
    end
    v1.MultiSearchExact = function(callerID, terms)
        mock.calls.search = { callerID = callerID, terms = terms }
    end
    v1.RegisterForDBUpdate = function(callerID, callback)
        mock.calls.listenerCaller = callerID
        mock.dbListener = callback
    end
    local manager = {}
    function manager:GetCount()
        return #mock.listNames
    end
    function manager:GetByIndex(index)
        local name = mock.listNames[index]
        if not name then
            return nil
        end
        local list = { name = name, isTemporary = false }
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
            ["2770"] = { l = { ["1"] = 2000 }, h = { ["1"] = 2200 }, a = { ["1"] = 10 }, m = 2000 },
        },
    }
    function database:GetPriceHistory(historyKey)
        if historyKey == "2770" then
            return mock.days
        end
        return {}
    end
    local scanFrame = {
        doingFullScan = false,
        InitiateScan = function(self)
            mock.incrementalCalls = mock.incrementalCalls + 1
            self.doingFullScan = true
        end,
    }
    local replicateFrame = {
        inProgress = false,
        CanInitiate = function()
            return true
        end,
        InitiateScan = function(self)
            self.inProgress = true
        end,
    }
    local scanListener
    _G.Auctionator = {
        API = { v1 = v1 },
        Shopping = { ListManager = manager },
        Database = database,
        Constants = { SCAN_DAY_0 = time() - 6 * 86400 },
        State = {
            IncrementalScanFrameRef = scanFrame,
            FullScanFrameRef = replicateFrame,
        },
        Config = {
            Options = { REPLICATE_SCAN = "replicate" },
            Get = function()
                return false
            end,
        },
        EventBus = {
            Register = function(_, listener)
                scanListener = listener
            end,
        },
    }
    ns.Market:Provider().listenerRegistered = false
    ns.Market:Invalidate()
    ns.Market:Init()
    check("auctionator init uses caller id", mock.calls.listenerCaller == "ActionHouse", mock.calls.listenerCaller)
    _G.ActionHouseAuctionatorDB.auctionatorPrices = true
    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    ns.db.confirm = "always"
    ns.db.autoShow = true
    ns.Compat.ahOpen = true
    ns.Kits:Delete("AuctionatorImport")
    ns.Kits:Delete("SmokeAuctionatorKit")

    -- A opens the selected row in Auctionator and hides ActionHouse.
    favoriteItemID = nil
    ns.UI:Hide()
    ns.UI:ShowReal({ favorites = false })
    ns.UI:SetSearch("copper")
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    local selectedRow = ns.UI.state:GetSelected()
    check("auctionator nav selected row", selectedRow ~= nil and selectedRow.name ~= nil)
    ns.Keymap:OnKey("A", "A")
    check(
        "A opens exact search in Auctionator",
        mock.calls.search
            and mock.calls.search.callerID == "ActionHouse"
            and mock.calls.search.terms
            and mock.calls.search.terms[1] == selectedRow.name,
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1]
    )
    check("A hides ActionHouse", not ns.UI:IsShown())
    check("A keeps auction house open", ns.Compat.ahOpen == true)

    -- Board A key sends a target's item to Auctionator.
    mock.calls.search = nil
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.Targets:ClearAll()
    ns.Targets:Add(2770, "Copper Ore", 3000)
    ns.UI:OpenBoard("targets")
    ns.UI.board:Key("A")
    check(
        "board A opens target in Auctionator",
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1] == "Copper Ore",
        mock.calls.search and mock.calls.search.terms and mock.calls.search.terms[1]
    )
    check("board A hides ActionHouse", not ns.UI:IsShown())

    -- Sell price falls back to Auctionator when the live query has no listing.
    ns.UI:OnAuctionHouseShow()
    ns.UI:ShowReal({ favorites = false })
    ns.UI:SetTab("sell")
    ns.Auction:ClearPending()
    ns.UI.state:SetCursor(1)
    ns.UI:Refresh()
    ns.UI:PrimaryAction("post")
    local form = ns.Sell:GetForm()
    check("sell fallback form open", form ~= nil and form.itemID == 2770)
    local savedCommodity = {}
    for index, row in ipairs(commodityResults) do
        savedCommodity[index] = row
    end
    for index = #commodityResults, 1, -1 do
        commodityResults[index] = nil
    end
    ns.Sell:HandleCommodityPrice(2770)
    check(
        "sell fallback uses Auctionator price",
        form and form.priceSource == "auctionator" and ns.Sell:GetField(form, "unitPrice").value == 2499,
        form and form.priceSource .. " / " .. tostring(ns.Sell:GetField(form, "unitPrice").value)
    )
    local priceLabel = ns.Sell:GetPriceLabel(form)
    check(
        "sell fallback label names Auctionator and age",
        type(priceLabel) == "string"
            and priceLabel:find("Auctionator", 1, true) ~= nil
            and priceLabel:find("2d ago", 1, true) ~= nil,
        priceLabel
    )
    ns.Sell:SetField(form, "unitPrice", 1234)
    check("sell manual price blocks fallback", ns.Sell:ApplyAuctionatorFallback(form) == false)
    check("sell manual price preserved", ns.Sell:GetField(form, "unitPrice").value == 1234)
    for index = #commodityResults, 1, -1 do
        commodityResults[index] = nil
    end
    for index, row in ipairs(savedCommodity) do
        commodityResults[index] = row
    end
    ns.Sell:CloseForm()
    ns.UI.sellForm:Hide()
    ns.Auction:ClearPending()

    -- Import an Auctionator list into a kit, then export the kit to Auctionator.
    ns.UI:SetTab("buy")
    ns.Commands:Run("auctionator import Ore as AuctionatorImport")
    check(
        "auctionator import starts market job",
        ns.Actions.job ~= nil and ns.Actions.job.kind == "kitimport",
        ns.Actions.job and ns.Actions.job.kind
    )
    ns.Auction:OnEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    local importedKit = ns.Kits:Get("AuctionatorImport")
    check(
        "auctionator import creates kit component",
        importedKit ~= nil
            and #importedKit.components == 1
            and importedKit.components[1].itemID == 2770
            and importedKit.components[1].quantity == 2,
        importedKit and #importedKit.components
    )
    check(
        "auctionator import uses list ceiling",
        importedKit and importedKit.components[1].maxPrice == 1500,
        importedKit and importedKit.components[1].maxPrice
    )
    check("auctionator import finishes job", ns.Actions.job == nil)
    mock.calls.created = nil
    ns.Commands:Run("auctionator export AuctionatorImport")
    check(
        "auctionator export creates list",
        mock.calls.created
            and #mock.calls.created == 1
            and mock.calls.created[1].name == "ActionHouse - AuctionatorImport"
            and mock.calls.created[1].callerID == "ActionHouse",
        mock.calls.created and mock.calls.created[1] and mock.calls.created[1].name
    )
    check(
        "auctionator export includes quantity and ceiling",
        mock.calls.created
            and mock.calls.created[1].items
            and mock.calls.created[1].items[1] == '"Copper Ore"|q=2|max=1500',
        mock.calls.created and mock.calls.created[1] and mock.calls.created[1].items and mock.calls.created[1].items[1]
    )
    ns.Commands:Run("auctionator export AuctionatorImport")
    check("auctionator export asks before replacing list", ns.UI.confirm:IsShown() and ns.UI.state.mode == "CONFIRM")
    ns.UI.confirm:Resolve(true)
    check("auctionator export replaces after confirm", mock.calls.created and #mock.calls.created == 2, mock.calls.created and #mock.calls.created)

    local statusBefore = ns.UI.messageText
    ns.Commands:Run("auctionator status")
    check("auctionator status command reports", type(ns.UI.messageText) == "string" and ns.UI.messageText:find("Auctionator", 1, true) ~= nil)
    check("auctionator status prints to chat", statusBefore ~= nil)

    -- History import from the bridge feeds the existing history command/panel.
    ns.History:ClearAll()
    ns.History.clock = function()
        return time()
    end
    ns.Commands:Run("auctionator history 2770")
    check("auctionator history imports samples", ns.History:Count() > 0, ns.History:Count())
    check("auctionator history opens panel", ns.UI.historyPanel:IsShown())
    check(
        "auctionator history panel labels source",
        ns.History:GetRecord(2770, nil) ~= nil
            and ns.History:GetRecord(2770, nil).samples[1].src == "auctionator"
    )
    ns.UI.historyPanel:Key("Esc")

    -- Settings and autoscan.
    ns.Commands:Run("set ator=off")
    check("set ator off", _G.ActionHouseAuctionatorDB.auctionatorPrices == false)
    check("ator off disables fallback", ns.Market:Price(2770) == nil)
    ns.Commands:Run("set ator=on")
    check("set ator on", _G.ActionHouseAuctionatorDB.auctionatorPrices == true)
    ns.Commands:Run("set autoscan=off")
    check("set autoscan off", _G.ActionHouseAuctionatorDB.auctionatorAutoScan == false)
    check("autoscan off does not schedule", ns.Scan:ScheduleAutoStart() == false)
    ns.Commands:Run("set autoscan=on")
    check("set autoscan on", _G.ActionHouseAuctionatorDB.auctionatorAutoScan == true)
    ns.Actions:OnUIHidden()
    ns.Scan:OnAuctionHouseShow()
    check("autoscan schedules when enabled", ns.Scan:ScheduleAutoStart() == true)
    flushTimers(1.1)
    check("autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    check("autoscan reports scan running", (ns.Scan:IsScanning()) == true)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    check("autoscan cleanup clears running state", (ns.Scan:IsScanning()) == false)
    check("completed scan records timestamp", (tonumber(_G.ActionHouseAuctionatorDB.auctionatorLastScanAt) or 0) > 0)

    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    _G.ActionHouseAuctionatorDB.auctionatorScanAfterAction = true
    mock.incrementalCalls = 0
    check("action autoscan schedules when enabled", ns.Scan:NotifyAuctionAction() == true)
    flushTimers(2.1)
    check("action autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    _G.ActionHouseAuctionatorDB.auctionatorScanAfterAction = false

    _G.ActionHouseAuctionatorDB.auctionatorPeriodicScan = true
    _G.ActionHouseAuctionatorDB.auctionatorScanInterval = 5
    _G.ActionHouseAuctionatorDB.auctionatorLastScanAt = 0
    mock.incrementalCalls = 0
    check("periodic scan becomes due when stale", ns.Scan:CheckPeriodic() == true)
    flushTimers(1.1)
    check("periodic autoscan starts incremental scan", mock.incrementalCalls == 1, mock.incrementalCalls)
    scanFrame.doingFullScan = false
    if scanListener then
        scanListener:ReceiveEvent("full_incremental_scan_complete")
    end
    ns.Scan:Poll()
    _G.ActionHouseAuctionatorDB.auctionatorLastScanAt = time()
    check("recent scan suppresses periodic reschedule", ns.Scan:CheckPeriodic() == false)
    _G.ActionHouseAuctionatorDB.auctionatorPeriodicScan = false
    _G.ActionHouseAuctionatorDB.auctionatorScanInterval = 60

    ns.UI.settingsPanel:RefreshTabs()
    check(
        "auctionator plugin contributes settings tab",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.auctionator") ~= nil
    )
    ns.Commands:Run("plugins disable actionhouse.auctionator")
    ns.UI.settingsPanel:RefreshTabs()
    check(
        "disabling auctionator plugin hides settings tab and disables provider",
        ns.UI.settingsPanel:FindTab("plugin-settings:actionhouse.auctionator") == nil
            and ns.Market:Available() == false
    )
    ns.Commands:Run("auctionator status")
    check(
        "auctionator command reports disabled plugin addon",
        tostring(ns.UI.messageText):find("plugin addon is not enabled", 1, true) ~= nil,
        ns.UI.messageText
    )
    check(
        "scan status reports disabled auctionator plugin addon",
        ns.Scan:Status():find("not enabled", 1, true) ~= nil,
        ns.Scan:Status()
    )
    ns.Commands:Run("plugins enable actionhouse.auctionator")
    check("re-enabling auctionator plugin restores provider", ns.Market:Available() == true)

    _G.ActionHouseAuctionatorDB.auctionatorAutoScan = false
    ns.db.auctionatorOwnedScan = true
    ns.History.clock = nil
    ns.Kits:Delete("AuctionatorImport")
    ns.Targets:ClearAll()
    _G.Auctionator = nil
    ns.Market:Provider().listenerRegistered = false
    ns.Market:Invalidate()
    ns.UI:Hide()
end

function RunCategorySheetTests()
    ns.UI:ShowDemo("buy")
    flushTimers()
    local savedAuctionCategory = ns.Auction.category
    local savedDemo = ns.UI.state.demo
    local savedLive = ns.UI.state.live
    local savedTab = ns.UI.state.tab
    local savedQueryText = ns.Auction.queryText
    local savedQueryRaw = ns.Auction.queryRaw
    ns.UI.state.demo = false
    ns.UI.state.live = true
    ns.UI.state.tab = "buy"
    ns.Auction.category = nil
    ns.Auction.queryText = ""
    ns.Auction.queryRaw = ""
    local savedCategories = rawget(_G, "AuctionCategories")
    local mailChildren = {
        { name = "Feet", filters = { { classID = 4, subClassID = 3, inventoryType = 7 } } },
    }
    for index = 1, 40 do
        mailChildren[#mailChildren + 1] = {
            name = string.format("Slot %02d", index),
            filters = { { classID = 4, subClassID = 3, inventoryType = 100 + index } },
        }
    end
    _G.AuctionCategories = {
        {
            name = "Armor",
            filters = { { classID = 4 } },
            subCategories = {
                {
                    name = "Mail",
                    filters = { { classID = 4, subClassID = 3 } },
                    subCategories = mailChildren,
                },
            },
        },
    }
    local sheet = ns.UI.categorySheet
    check("search hint hidden initially", not sheet.searchFrame:IsShown())

    ns.UI:OpenSearch()
    check("search hint opens with search prompt", ns.UI:IsPromptOpen() and sheet.searchFrame:IsShown())
    check(
        "search hint starts at top categories",
        sheet.searchPool[1]:GetText() == "Categories"
            and sheet.searchPool[2]:GetText() == "@"
            and sheet.searchPool[3]:GetText() == "Armor",
        sheet.searchPool[3]:GetText()
    )
    local searchEdit = ns.UI.prompt.edit
    local function setSearchHintText(text)
        searchEdit:SetText(text)
        searchEdit.__scripts.OnTextChanged(searchEdit, true)
    end
    setSearchHintText("@armor")
    check(
        "search hint shows armor children",
        sheet.searchPool[1]:GetText() == "Armor"
            and sheet.searchPool[2]:GetText() == "@armor"
            and sheet.searchPool[3]:GetText() == "Mail",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail")
    check(
        "search hint expands down to mail slots",
        sheet.searchPool[1]:GetText() == "Armor > Mail"
            and sheet.searchPool[2]:GetText() == "@armor/mail",
        sheet.searchPool[1]:GetText()
    )
    local mailChildrenText = {}
    for index = 3, #sheet.searchPool do
        local line = sheet.searchPool[index]
        if line:IsShown() then
            mailChildrenText[#mailChildrenText + 1] = line:GetText()
        end
    end
    check(
        "search hint lists mail slot names",
        table.concat(mailChildrenText, " "):find("Feet", 1, true) ~= nil,
        table.concat(mailChildrenText, " ")
    )
    setSearchHintText("@armor/mail/f")
    check(
        "search hint filters partial slot",
        sheet.searchPool[2]:GetText() == "@armor/mail/f" and sheet.searchPool[3]:GetText() == "Feet",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail/b")
    check(
        "search hint filters partial boots alias",
        sheet.searchPool[3]:GetText() == "Feet",
        sheet.searchPool[3]:GetText()
    )
    setSearchHintText("@armor/mail/feet")
    check(
        "search hint shows selected leaf path",
        sheet.searchPool[1]:GetText() == "Armor > Mail > Feet"
            and sheet.searchPool[2]:GetText() == "@armor/mail/feet"
            and sheet.searchPool[3]:GetText() == "(leaf category)",
        sheet.searchPool[2]:GetText()
    )
    setSearchHintText("@armor/mail/feet boots")
    local remainderShown = false
    for _, line in ipairs(sheet.searchPool) do
        if line:IsShown() and line:GetText():find('text: "boots"', 1, true) then
            remainderShown = true
            break
        end
    end
    check("search hint shows trailing search text", remainderShown)
    setSearchHintText("@armor/nope/x")
    local errorShown = false
    for _, line in ipairs(sheet.searchPool) do
        if line:IsShown() and line:GetText():find("Unknown category 'nope'", 1, true) then
            errorShown = true
            break
        end
    end
    check("search hint shows invalid path error", errorShown)
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides when prompt closes", not sheet.searchFrame:IsShown())

    ns.ItemIndex:Observe(424242, "Zirconium Widget")
    ns.Auction.category = nil
    ns.UI:OpenSearch()
    local itemEdit = ns.UI.prompt.edit
    itemEdit:SetText("zirc")
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "search hint switches to matching items",
        sheet.searchFrame:IsShown() and sheet.searchPool[1]:GetText() == "Items (1 match)",
        sheet.searchPool[1]:GetText()
    )
    check(
        "search hint lists matching item name",
        sheet.searchPool[2]:GetText() == "Zirconium Widget",
        sheet.searchPool[2]:GetText()
    )
    check(
        "item autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == "Zirconium Widget",
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Complete(1)
    check(
        "item autocomplete Tab accepts suggestion",
        itemEdit:GetText() == "Zirconium Widget",
        itemEdit:GetText()
    )
    itemEdit:SetText('"zirc')
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "quoted item autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == '"Zirconium Widget"',
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Complete(1)
    check(
        "quoted item autocomplete Tab accepts quoted suggestion",
        itemEdit:GetText() == '"Zirconium Widget"',
        itemEdit:GetText()
    )
    itemEdit:SetText("@armor/mail/f")
    itemEdit.__scripts.OnTextChanged(itemEdit, true)
    check(
        "tree autocomplete ghost suggestion",
        ns.UI.prompt.suggestionCandidate == "@armor/mail/feet",
        ns.UI.prompt.suggestionCandidate
    )
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides after item prompt", not sheet.searchFrame:IsShown())

    ns.Auction.category = ns.Categories.Resolve("@armor/mail")
    ns.UI:OpenSearch()
    check(
        "search hint starts at active category",
        sheet.searchFrame:IsShown()
            and sheet.searchPool[1]:GetText() == "Armor > Mail"
            and sheet.searchPool[2]:GetText() == "@armor/mail",
        sheet.searchPool[1]:GetText()
    )
    ns.UI.prompt:Close(false)
    flushTimers()
    check("search hint hides after active category prompt", not sheet.searchFrame:IsShown())

    ns.UI.state.demo = savedDemo
    ns.UI.state.live = savedLive
    ns.UI.state.tab = savedTab
    ns.Auction.queryText = savedQueryText
    ns.Auction.queryRaw = savedQueryRaw
    ns.Auction.category = savedAuctionCategory
    _G.AuctionCategories = savedCategories
    ns.UI:Hide()
end


local function RunSettingsAndPluginsTests()
    ns.UI:ShowDemo("buy")
    flushTimers()
    local primaryTabs = ns.UI:GetTabs()
    local hasToolsTab = false
    for _, tab in ipairs(primaryTabs) do
        if tab == "settings" or tab == "plugins" or tab == "upgrades" then
            hasToolsTab = true
        end
    end
    check("settings and plugins stay out of primary tabs", #primaryTabs == 4 and not hasToolsTab)
    ns.UI:SetTab("buy")
    for _ = 1, 8 do
        ns.UI:NextTab(1)
        check(
            "primary cycling never reaches settings or plugins",
            ns.UI.state.tab == "buy"
                or ns.UI.state.tab == "sell"
                or ns.UI.state.tab == "owned"
                or ns.UI.state.tab == "bids",
            ns.UI.state.tab
        )
    end
    ns.UI:SetTab("buy")
    check(
        "settings and plugins have separate buttons",
        ns.UI.settingsButton ~= nil
            and ns.UI.pluginsButton ~= nil
            and ns.UI.settingsButton ~= ns.UI.pluginsButton
            and ns.UI.settingsButton.text:GetText() == "Settings"
            and ns.UI.pluginsButton.text:GetText() == "Plugins",
        tostring(ns.UI.settingsButton and ns.UI.settingsButton.text:GetText())
    )

    local function press(key)
        catcher.__heldKeys = {}
        keyDown(catcher, key)
    end
    local function itemIndexFor(page, id)
        for index, item in ipairs(page.items) do
            if type(item.definition) == "table" and item.definition.id == id then
                return index
            end
        end
        return nil
    end

    ns.UI:OpenSettings()
    local settingsPanel = ns.UI.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    check(
        "settings panel opens without changing primary tab",
        settingsPanel:IsShown()
            and not ns.UI.pluginsPanel:IsShown()
            and settingsPanel.activeId == "actionhouse"
            and corePage ~= nil
            and corePage:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and ns.UI.state.tab == "buy",
        tostring(settingsPanel.activeId) .. " / " .. tostring(ns.UI.state.mode) .. " / " .. tostring(ns.UI.state.tab)
    )
    press("l")
    press("h")
    check(
        "h and l do not leave settings or switch primary tabs",
        settingsPanel:IsShown() and ns.UI.state.mode == "SETTINGS" and ns.UI.state.tab == "buy",
        ns.UI.state.mode .. " / " .. ns.UI.state.tab
    )

    local autoIndex = itemIndexFor(corePage, "auto")
    corePage.cursor = autoIndex
    corePage:Render()
    local autoBefore = ns.db.autoShow
    press("Enter")
    check("settings switch toggles with Enter", ns.db.autoShow == not autoBefore, tostring(ns.db.autoShow))
    press("Enter")
    check("settings switch toggles back", ns.db.autoShow == autoBefore)

    ns.Settings:Set("confirm", "always")
    corePage.cursor = itemIndexFor(corePage, "confirm")
    corePage:Render()
    press("Right")
    check("settings choice steps with Right", ns.db.confirm == "off", tostring(ns.db.confirm))
    press("Left")
    check("settings choice steps with Left", ns.db.confirm == "always", tostring(ns.db.confirm))

    ns.Settings:Set("scrolloff", "3")
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("Right")
    check("settings number increments", ns.db.scrolloff == 4 and ns.UI.state.scrolloff == 4, tostring(ns.db.scrolloff))
    press("Left")
    check("settings number decrements", ns.db.scrolloff == 3 and ns.UI.state.scrolloff == 3, tostring(ns.db.scrolloff))
    local scrollRow
    for _, row in ipairs(corePage.rows) do
        if type(row.definition) == "table" and row.definition.id == "scrolloff" then
            scrollRow = row
            break
        end
    end
    check(
        "settings numeric row renders mouse controls",
        scrollRow ~= nil and scrollRow.plus:IsShown() and scrollRow.minus:IsShown()
    )
    scrollRow.plus.__scripts.OnClick(scrollRow.plus)
    check("settings numeric plus click increments", ns.db.scrolloff == 4, tostring(ns.db.scrolloff))
    scrollRow.minus.__scripts.OnClick(scrollRow.minus)
    check("settings numeric minus click decrements", ns.db.scrolloff == 3, tostring(ns.db.scrolloff))
    local scaleBeforeSettingsWheel = ns.db.textScale
    local scrollCalls = 0
    local originalScroll = corePage.Scroll
    corePage.Scroll = function(pageSelf, delta)
        scrollCalls = scrollCalls + 1
        return originalScroll(pageSelf, delta)
    end
    InputSim.simulateWheel(scrollRow, 1)
    check(
        "settings wheel over numeric row scrolls once instead of adjusting",
        ns.db.scrolloff == 3
            and ns.db.textScale == scaleBeforeSettingsWheel
            and scrollCalls == 1,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    scrollCalls = 0
    InputSim.simulateWheel(scrollRow.valueHit, 1)
    check(
        "settings wheel over value box adjusts numeric row without scrolling",
        ns.db.scrolloff == 4 and ns.db.textScale == scaleBeforeSettingsWheel and scrollCalls == 0,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    InputSim.simulateWheel(scrollRow.valueHit, -1)
    check(
        "settings wheel over value box reverses numeric row",
        ns.db.scrolloff == 3 and scrollCalls == 0,
        tostring(ns.db.scrolloff) .. " / " .. tostring(scrollCalls)
    )
    corePage.Scroll = originalScroll
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("=")
    check("settings = increases numeric row", ns.db.scrolloff == 4)
    press("-")
    check("settings - decreases numeric row", ns.db.scrolloff == 3)

    corePage.cursor = itemIndexFor(corePage, "auto")
    corePage:Render()
    local autoRow
    for _, row in ipairs(corePage.rows) do
        if type(row.definition) == "table" and row.definition.id == "auto" then
            autoRow = row
            break
        end
    end
    local autoBeforeLeft = ns.db.autoShow
    InputSim.simulateClick(autoRow, 1)
    check(
        "settings left click selects without toggling",
        ns.db.autoShow == autoBeforeLeft and corePage.cursor == itemIndexFor(corePage, "auto")
    )
    InputSim.simulateClick(autoRow, "RightButton")
    check("settings right click on row toggles switch once", ns.db.autoShow == not autoBeforeLeft)
    InputSim.simulatePointer(autoRow.valueHit)
    InputSim.simulateClick(autoRow.valueHit, 2)
    check("settings right click on value box toggles switch once", ns.db.autoShow == autoBeforeLeft)
    InputSim.simulateClick(autoRow.valueHit, "RightButton")
    check(
        "settings right click bubbling from value box does not toggle twice",
        ns.db.autoShow == not autoBeforeLeft
    )

    InputSim.simulatePointer(scrollRow.valueHit)
    press("i")
    check("i over hovered settings value opens numeric editor", corePage:IsEditingText())
    press("Esc")
    flushTimers()
    InputSim.pressKey("6")
    check(
        "number over hovered settings value defers editor focus",
        corePage:IsEditingText()
            and corePage.editorBox:GetText() == "6"
            and keyboardFocus ~= corePage.editorBox,
        tostring(corePage.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == corePage.editorBox)
    )
    flushTimers()
    check(
        "number over hovered settings value opens editor with one digit",
        corePage:IsEditingText()
            and corePage.editorBox:GetText() == "6"
            and keyboardFocus == corePage.editorBox,
        tostring(corePage.editorBox:GetText()) .. " / " .. tostring(keyboardFocus == corePage.editorBox)
    )
    press("Esc")
    flushTimers()
    InputSim.simulateClick(scrollRow.valueHit, "RightButton")
    check("right click on settings number opens editor", corePage:IsEditingText())
    press("Esc")
    InputSim.simulatePointer(nil)
    corePage.hoveredValueRow = nil
    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("e")
    check("e edits Vim cursor numeric setting without hover", corePage:IsEditingText())
    press("Esc")
    check(
        "settings uses sidebar navigation",
        settingsPanel.sidebar ~= nil
            and settingsPanel.tabButtons.actionhouse ~= nil
            and settingsPanel.tabButtons.actionhouse:IsShown()
    )
    check("settings find selects matching row", settingsPanel:FindSetting("Text size") == true)
    check(
        "settings find selected Text size",
        corePage.cursor == itemIndexFor(corePage, "text")
            and settingsPanel.activeId == "actionhouse"
    )
    corePage.cursor = itemIndexFor(corePage, "auto")
    corePage:Render()
    corePage:JumpSection(1)
    check(
        "settings section jump moves to next section setting",
        corePage.items[corePage.cursor].definition ~= nil
            and corePage.items[corePage.cursor].definition.group ~= "General"
    )

    corePage.cursor = itemIndexFor(corePage, "scrolloff")
    corePage:Render()
    press("Enter")
    check(
        "settings number opens filter-style exact editor",
        corePage:IsEditingText()
            and not ns.UI.prompt:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS",
        tostring(corePage:IsEditingText()) .. " / " .. tostring(ns.UI.state.mode)
    )
    press("l")
    check(
        "letters in settings numeric editor do not switch tabs",
        settingsPanel:IsShown()
            and settingsPanel.activeId == "actionhouse"
            and corePage:IsEditingText()
    )
    corePage.editorBox:SetText("7")
    press("Enter")
    flushTimers()
    check(
        "settings exact number entry applies and returns to settings",
        ns.db.scrolloff == 7
            and not corePage:IsEditingText()
            and not ns.UI.prompt:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and corePage.cursor == itemIndexFor(corePage, "scrolloff"),
        tostring(ns.db.scrolloff) .. " / " .. tostring(ns.UI.state.mode)
    )
    ns.Settings:Set("scrolloff", "10")

    corePage.cursor = itemIndexFor(corePage, "theme")
    corePage:Render()
    press("Enter")
    check(
        "settings theme row opens existing theme picker",
        ns.UI.themePicker:IsShown() and ns.UI.state.mode == "THEME",
        tostring(ns.UI.state.mode)
    )
    ns.UI.themePicker:Hide()
    check(
        "theme picker returns to settings",
        settingsPanel:IsShown()
            and corePage:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and corePage.cursor == itemIndexFor(corePage, "theme"),
        tostring(ns.UI.state.mode) .. " / " .. tostring(corePage.cursor)
    )

    press("Esc")
    check(
        "closing settings restores primary tab and normal mode",
        not settingsPanel:IsShown()
            and ns.UI.state.mode == "NORMAL"
            and ns.UI.state.tab == "buy",
        tostring(ns.UI.state.mode) .. " / " .. tostring(ns.UI.state.tab)
    )

    ns.UI:OpenPlugins()
    check(
        "plugins panel opens separately with empty state",
        ns.UI.pluginsPanel:IsShown()
            and not settingsPanel:IsShown()
            and ns.UI.pluginsPanel.activeId == nil
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.pluginsPanel.footer:GetText() == "No enabled plugin pages are currently available.",
        tostring(ns.UI.pluginsPanel.activeId) .. " / " .. tostring(ns.UI.pluginsPanel.footer:GetText())
    )
    press("Esc")

    local pluginStore = { enabled = true, mode = "a", level = 4, getCalls = 0 }
    local enabledCallbacks = {}
    local settingsOnly = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.settings-only",
        name = "Settings Only",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        onEnabledChanged = function(enabled)
            enabledCallbacks[#enabledCallbacks + 1] = enabled
        end,
        settings = {
            title = "Settings Only",
            items = {
                {
                    id = "enabled",
                    label = "Enabled",
                    description = "Test switch from a plugin.",
                    kind = "switch",
                    get = function()
                        pluginStore.getCalls = pluginStore.getCalls + 1
                        return pluginStore.enabled
                    end,
                    set = function(value)
                        pluginStore.enabled = value
                    end,
                },
                {
                    id = "mode",
                    label = "Mode",
                    description = "Test choice from a plugin.",
                    kind = "choice",
                    choices = {
                        { value = "a", label = "Alpha" },
                        { value = "b", label = "Beta" },
                    },
                    get = function()
                        return pluginStore.mode
                    end,
                    set = function(value)
                        pluginStore.mode = value
                    end,
                },
                {
                    id = "level",
                    label = "Level",
                    description = "Test number from a plugin.",
                    kind = "number",
                    min = 1,
                    max = 9,
                    step = 1,
                    suffix = " pts",
                    get = function()
                        return pluginStore.level
                    end,
                    set = function(value)
                        pluginStore.level = value
                    end,
                },
                {
                    id = "rejected",
                    label = "Rejected",
                    kind = "switch",
                    get = function()
                        return false
                    end,
                    set = function()
                        return false, "blocked by test"
                    end,
                },
                {
                    id = "broken",
                    label = "Broken",
                    kind = "switch",
                    get = function()
                        error("read failed")
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("settings-only plugin registers without a page", settingsOnly ~= nil)

    ns.UI:OpenPlugins()
    check("settings-only plugin has no plugins page tab", ns.UI.pluginsPanel:FindTab("test.settings-only") == nil)
    ns.UI:OpenSettings()
    local pluginTabId = "plugin-settings:test.settings-only"
    check(
        "plugin settings appear as their own settings tab",
        settingsPanel:FindTab(pluginTabId) ~= nil and settingsPanel.activeId == "actionhouse",
        tostring(settingsPanel:FindTab(pluginTabId) and settingsPanel:FindTab(pluginTabId).name)
    )
    check(
        "settings includes plugin management tab",
        settingsPanel:FindTab("plugin-manager") ~= nil
            and settingsPanel:FindTab("plugin-manager").name == "Plugins"
    )
    press("l")
    check(
        "l reaches the Plugins management page in Settings",
        settingsPanel.activeId == "plugin-manager",
        tostring(settingsPanel.activeId)
    )
    press("h")
    check(
        "h returns to ActionHouse settings",
        settingsPanel.activeId == "actionhouse",
        tostring(settingsPanel.activeId)
    )
    press("l")
    local managerPage = settingsPanel:GetManagerPage()
    local managerIndex
    for index, entry in ipairs(managerPage.entries) do
        if entry.id == "test.settings-only" then
            managerIndex = index
            break
        end
    end
    check(
        "plugin manager lists available plugins with enabled state",
        settingsPanel.activeId == "plugin-manager"
            and managerPage:IsShown()
            and managerIndex ~= nil
            and ns.Plugins:IsEnabled("test.settings-only")
            and _G.ActionHouseAPI.IsPluginEnabled("test.settings-only") == true,
        tostring(managerIndex)
    )
    managerPage.cursor = managerIndex
    managerPage:Render()
    press("Enter")
    check(
        "disabling plugin from manager removes settings tab and notifies plugin",
        ns.db.disabledPlugins["test.settings-only"] == true
            and settingsPanel:FindTab(pluginTabId) == nil
            and settingsPanel:IsShown()
            and settingsPanel.activeId == "plugin-manager"
            and enabledCallbacks[1] == false
            and _G.ActionHouseAPI.IsPluginEnabled("test.settings-only") == false,
        tostring(settingsPanel.activeId) .. " / " .. tostring(enabledCallbacks[1])
    )
    local disabledGetCalls = pluginStore.getCalls
    ns.UI:Refresh()
    ns.UI.themePicker:ApplyTheme()
    check(
        "disabled plugin settings receive no getter callbacks",
        pluginStore.getCalls == disabledGetCalls,
        tostring(pluginStore.getCalls) .. " / " .. tostring(disabledGetCalls)
    )
    press("Enter")
    check(
        "re-enabling plugin restores settings tab and notifies plugin",
        ns.db.disabledPlugins["test.settings-only"] == nil
            and settingsPanel:FindTab(pluginTabId) ~= nil
            and enabledCallbacks[2] == true
            and settingsPanel.activeId == "plugin-manager",
        tostring(settingsPanel.activeId) .. " / " .. tostring(enabledCallbacks[2])
    )
    press("]")
    local pluginPage = settingsPanel.settingsPages[pluginTabId]
    check(
        "secondary tabs reach plugin settings without changing main tab",
        settingsPanel.activeId == pluginTabId
            and pluginPage ~= nil
            and pluginPage:IsShown()
            and settingsPanel:IsShown()
            and ns.UI.state.mode == "SETTINGS"
            and ns.UI.state.tab == "buy",
        tostring(settingsPanel.activeId) .. " / " .. tostring(ns.UI.state.tab)
    )

    pluginPage.cursor = itemIndexFor(pluginPage, "enabled")
    pluginPage:Render()
    press("Enter")
    check("plugin switch writes through plugin setter", pluginStore.enabled == false, tostring(pluginStore.enabled))
    press("Enter")
    check("plugin switch restores through plugin setter", pluginStore.enabled == true, tostring(pluginStore.enabled))

    pluginPage.cursor = itemIndexFor(pluginPage, "mode")
    pluginPage:Render()
    press("Right")
    check("plugin choice writes through plugin setter", pluginStore.mode == "b", tostring(pluginStore.mode))

    pluginPage.cursor = itemIndexFor(pluginPage, "level")
    pluginPage:Render()
    press("Right")
    check("plugin number writes through plugin setter", pluginStore.level == 5, tostring(pluginStore.level))
    press("Left")
    check("plugin number decrements through plugin setter", pluginStore.level == 4, tostring(pluginStore.level))

    pluginPage.cursor = itemIndexFor(pluginPage, "rejected")
    pluginPage:Render()
    press("Enter")
    check(
        "plugin set rejection is contained and shown",
        settingsPanel:IsShown()
            and settingsPanel.messageIsError
            and settingsPanel.messageText:find("Plugin rejected Rejected", 1, true) ~= nil,
        tostring(settingsPanel.messageText)
    )
    pluginPage.cursor = itemIndexFor(pluginPage, "broken")
    pluginPage:Render()
    local brokenRow
    for _, row in ipairs(pluginPage.rows) do
        if type(row.definition) == "table" and row.definition.id == "broken" then
            brokenRow = row
            break
        end
    end
    check(
        "plugin read errors are contained and shown",
        pluginPage.provider:ErrorFor("broken") ~= nil
            and pluginPage.provider:Display("broken") == "Error"
            and brokenRow ~= nil
            and brokenRow.value:GetText() == "Error",
        tostring(pluginPage.provider:ErrorFor("broken")) .. " / " .. tostring(brokenRow and brokenRow.value:GetText())
    )

    local pluginStore2 = { enabled = false }
    local settingsOnly2 = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.settings-two",
        name = "Second Settings",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            items = {
                {
                    id = "enabled",
                    label = "Enabled",
                    kind = "switch",
                    get = function()
                        return pluginStore2.enabled
                    end,
                    set = function(value)
                        pluginStore2.enabled = value
                    end,
                },
            },
        },
    })
    check("second settings plugin registers", settingsOnly2 ~= nil)
    settingsPanel:RefreshTabs()
    check(
        "plugin settings share local ids without colliding",
        settingsPanel:FindTab("plugin-settings:test.settings-two") ~= nil
            and settingsPanel:FindTab(pluginTabId) ~= nil
    )

    local pageKeys = 0
    local pageShown = 0
    local pageHidden = 0
    local pageHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.page-only",
        name = "Page Only",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {
                Show = function()
                    pageShown = pageShown + 1
                end,
                Hide = function()
                    pageHidden = pageHidden + 1
                end,
                Key = function(_, token)
                    pageKeys = pageKeys + 1
                    if token == "x" then
                        error("plugin key failed")
                    end
                end,
                Render = function() end,
                Layout = function() end,
            }
        end,
    })
    check("page-only plugin registers", pageHandle ~= nil)
    ns.UI:OpenPlugins("test.page-only")
    local pluginsPanel = ns.UI.pluginsPanel
    local pluginPageData = pluginsPanel.pluginPages["test.page-only"]
    check(
        "plugins panel opens plugin page and closes settings",
        pluginsPanel:IsShown()
            and not settingsPanel:IsShown()
            and pluginsPanel.activeId == "test.page-only"
            and pluginPageData ~= nil
            and pluginPageData.page ~= nil
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.state.tab == "buy"
            and pageShown == 1,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(ns.UI.state.mode) .. " / " .. tostring(pageShown)
    )
    check("page-only plugin has no settings tab", settingsPanel:FindTab("plugin-settings:test.page-only") == nil)
    press("m")
    check(
        "plugin receives non-reserved key without switching primary tabs",
        pageKeys == 1 and ns.UI.state.tab == "buy" and ns.UI.state.mode == "PLUGINS",
        tostring(pageKeys) .. " / " .. tostring(ns.UI.state.tab)
    )
    press("x")
    check(
        "plugin key errors are contained",
        pluginsPanel:IsShown()
            and ns.UI.state.mode == "PLUGINS"
            and ns.UI.messageText:find("plugin key failed", 1, true) ~= nil,
        tostring(ns.UI.messageText)
    )
    local hiddenBeforeDisable = pageHidden
    local keysBeforeDisable = pageKeys
    ns.Commands:Run("plugins disable test.page-only")
    check(
        "disabling active plugin page hides it and removes its tab",
        ns.db.disabledPlugins["test.page-only"] == true
            and pluginsPanel:FindTab("test.page-only") == nil
            and pluginsPanel.activeId == nil
            and pageHidden == hiddenBeforeDisable + 1,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(pageHidden - hiddenBeforeDisable)
    )
    press("l")
    press("x")
    check(
        "disabled plugin receives no key callbacks",
        pageKeys == keysBeforeDisable and pluginsPanel:IsShown(),
        tostring(pageKeys) .. " / " .. tostring(keysBeforeDisable)
    )
    ns.Commands:Run("plugins test.page-only")
    check(
        "direct page command reports disabled plugin",
        pluginsPanel.messageText:find("is disabled", 1, true) ~= nil and pluginsPanel.activeId == nil,
        tostring(pluginsPanel.messageText)
    )
    ns.Commands:Run("plugins enable test.page-only")
    check(
        "enabling plugin restores its page tab without reload",
        ns.db.disabledPlugins["test.page-only"] == nil
            and pluginsPanel:FindTab("test.page-only") ~= nil
            and pluginsPanel.activeId == "test.page-only"
            and pageShown == 2,
        tostring(pluginsPanel.activeId) .. " / " .. tostring(pageShown)
    )

    local combinedHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.combined",
        name = "Combined",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {}
        end,
        settings = {
            title = "Combined Settings",
            items = {
                {
                    id = "value",
                    label = "Value",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    settingsPanel:RefreshTabs()
    pluginsPanel:RefreshTabs()
    check(
        "combined plugin appears in both panels separately",
        combinedHandle ~= nil
            and settingsPanel:FindTab("plugin-settings:test.combined") ~= nil
            and pluginsPanel:FindTab("test.combined") ~= nil
    )

    pageHandle.Unregister()
    check(
        "unregistering active plugin page removes its tab and hides page",
        pluginsPanel:FindTab("test.page-only") == nil
            and pluginsPanel.pluginPages["test.page-only"] == nil
            and pageHidden >= 1,
        tostring(pageHidden)
    )
    pluginStore2 = { enabled = false }
    settingsOnly2.Unregister()
    combinedHandle.Unregister()
    settingsOnly.Unregister()
    check(
        "unregistering settings plugin removes its settings tab",
        settingsPanel:FindTab(pluginTabId) == nil and settingsPanel:FindTab("plugin-settings:test.combined") == nil
    )

    ns.UI:OpenSettings()
    ns.Commands:Run("set scrolloff=5")
    check(
        "set command updates settings footer and applies while open",
        ns.db.scrolloff == 5 and settingsPanel.messageText == "scrolloff = 5",
        tostring(ns.db.scrolloff) .. " / " .. tostring(settingsPanel.messageText)
    )
    ns.Settings:Set("scrolloff", "10")
    settingsPanel:RefreshTabs()
    check("core settings remain after plugins unregister", settingsPanel.activeId == "actionhouse")
    press("Esc")
    ns.UI:OpenPlugins()
    ns.Commands:Run("plugins disable actionhouse.cheap-upgrades")
    check(
        "separate Cheap Upgrades plugin can be disabled in ActionHouse",
        ns.db.disabledPlugins["actionhouse.cheap-upgrades"] == true
            and not ns.Plugins:IsEnabled("actionhouse.cheap-upgrades")
    )
    ns.Commands:Run("upgrades")
    check(
        "upgrades command reports disabled Cheap Upgrades plugin",
        ns.UI.pluginsPanel.messageText:find("is disabled", 1, true) ~= nil,
        tostring(ns.UI.pluginsPanel.messageText)
    )
    ns.Commands:Run("plugins enable actionhouse.cheap-upgrades")
    check(
        "separate Cheap Upgrades plugin can be re-enabled",
        ns.db.disabledPlugins["actionhouse.cheap-upgrades"] == nil
            and ns.Plugins:IsEnabled("actionhouse.cheap-upgrades")
    )
    ns.Commands:Run("plugins missing")
    check(
        "unknown plugin command reports error in plugins panel",
        pluginsPanel:IsShown()
            and pluginsPanel.messageIsError
            and pluginsPanel.messageText:find("Unknown plugin", 1, true) ~= nil,
        tostring(pluginsPanel.messageText)
    )
    press("Esc")
    ns.UI:SetTab("buy")
    ns.UI:Hide()

    do
        local commandCalls = {}
        local tabEvents = {}
        local contextRef
        local apiHandle, apiErr = _G.ActionHouseAPI.RegisterPlugin({
            id = "test.api-page",
            name = "API Page",
            version = "2.0.0",
            apiVersion = _G.ActionHouseAPI.APIVersion,
            create = function(context)
                contextRef = context
                return {
                    ApplyTheme = function() end,
                    Layout = function() end,
                    Render = function() end,
                    Show = function() end,
                    Hide = function() end,
                    Key = function() end,
                }
            end,
        })
        check("v2 plugin registers handle with page", apiHandle ~= nil and apiErr == nil and apiHandle.apiVersion == 2)
        local commandOk, commandErr = apiHandle:AddCommand({
            name = "apiprobe",
            aliases = { "ap" },
            usage = "apiprobe <value>",
            desc = "API probe command",
            complete = function()
                return { "alpha", "beta" }
            end,
            run = function(rest)
                commandCalls[#commandCalls + 1] = rest
            end,
        })
        check("v2 plugin command registers", commandOk == true and commandErr == nil)
        check(
            "plugin command is offered in command completion",
            table.concat(ns.Commands:Complete("apip"), "|"):find("apiprobe", 1, true) ~= nil,
            table.concat(ns.Commands:Complete("apip"), "|")
        )
        check(
            "plugin command argument completion runs",
            table.concat(ns.Commands:Complete("apiprobe a"), "|"):find("apiprobe alpha", 1, true) ~= nil,
            table.concat(ns.Commands:Complete("apiprobe a"), "|")
        )
        local coreConflict = apiHandle:AddCommand({
            name = "help",
            run = function() end,
        })
        check("plugin command cannot override a core command", coreConflict == false)
        ns.Commands:Run("apiprobe one")
        check("plugin command runs through ActionHouse", #commandCalls == 1 and commandCalls[1] == "one")
        apiHandle:AddCommand({
            name = "apifail",
            run = function()
                error("probe failure")
            end,
        })
        ns.Commands:Run("apifail")
        check(
            "plugin command errors are attributed to the plugin",
            tostring(ns.UI.messageText):find("Plugin API Page command failed", 1, true) ~= nil
                and tostring(ns.UI.messageText):find("probe failure", 1, true) ~= nil,
            tostring(ns.UI.messageText)
        )
        apiHandle:On("tab_changed", function(payload)
            tabEvents[#tabEvents + 1] = payload.tab
        end)
        ns.UI:ShowDemo("buy")
        flushTimers()
        ns.UI.state:SetCursor(1)
        ns.UI:OpenPlugins("test.api-page")
        flushTimers()
        local context = contextRef
        check(
            "plugin page receives read-only context snapshots",
            context ~= nil
                and context.apiVersion == 2
                and context.getTab() == "buy"
                and context.getMode() == "PLUGINS"
                and type(context.getAuctionHouseState()) == "table"
                and context.getAuctionHouseState().demo == true
                and context.formatMoney(12345) == "1g 23s"
                and context.isPluginEnabled("test.api-page") == true
                and context.isPluginEnabled("test.missing") == false,
            tostring(context and context.getTab()) .. "/" .. tostring(context and context.getMode())
        )
        local selected = context.getSelection()
        local liveSelected = ns.UI.state:GetSelected()
        check(
            "plugin selection snapshot copies the selected row",
            selected ~= nil and liveSelected ~= nil and selected.name == liveSelected.name and selected ~= liveSelected
        )
        if selected then
            selected.name = "Mutated copy"
            check("plugin selection mutation does not change ActionHouse row", liveSelected.name ~= "Mutated copy")
        end
        ns.UI.pluginsPanel:Hide()
        ns.UI:SetTab("sell")
        check(
            "plugin receives tab_changed events while enabled",
            #tabEvents == 1 and tabEvents[1] == "sell",
            tostring(#tabEvents) .. "/" .. tostring(tabEvents[1])
        )
        ns.UI:SetTab("buy")
        ns.Plugins:SetEnabled("test.api-page", false)
        ns.Commands:Run("apiprobe blocked")
        check(
            "disabled plugin command reports disabled state",
            #commandCalls == 1 and tostring(ns.UI.messageText):find("Plugin API Page is disabled", 1, true) ~= nil,
            tostring(ns.UI.messageText)
        )
        check(
            "disabled plugin is removed from command completion",
            table.concat(ns.Commands:Complete("apip"), "|"):find("apiprobe", 1, true) == nil
        )
        ns.Plugins:SetEnabled("test.api-page", true)
        ns.UI:SetTab("sell")
        ns.UI:SetTab("buy")
        check("re-enabled plugin receives events again", #tabEvents == 4 and tabEvents[3] == "sell")
        check("plugin receives tab events for buy changes", tabEvents[2] == "buy" and tabEvents[4] == "buy")
        apiHandle.Unregister()
        ns.UI:SetTab("sell")
        check("unregistered plugin receives no events", #tabEvents == 4)
        ns.UI:SetTab("buy")
        check("unregistered plugin removes its command", ns.Plugins:FindCommand("apiprobe") == nil)
    end
end
RunSettingsAndPluginsTests()

RunCategorySheetTests()

local function RunPromptKeyboardPropagationTests()
    local ui = ns.UI
    local prompt = ui.prompt
    local promptEdit = prompt.edit
    local sheet = ui.categorySheet
    local filtersPanel = ui.filtersPanel
    local filtersEdit = filtersPanel.editorBox

    ui:ShowDemo("buy")
    flushTimers()
    local savedDemo = ui.state.demo
    local savedLive = ui.state.live
    local savedTab = ui.state.tab
    local savedAuctionCategory = ns.Auction.category
    local savedQueryText = ns.Auction.queryText
    local savedQueryRaw = ns.Auction.queryRaw
    ui.state.demo = false
    ui.state.live = true
    ui.state.tab = "buy"
    ns.Auction.category = nil
    ns.Auction.queryText = ""
    ns.Auction.queryRaw = ""

    local function checkConsumed(edit, label)
        local calls = edit.__propagateKeyboardInputCalls or {}
        check(
            label,
            #calls > 0 and calls[#calls] == false and edit.__propagateKeyboardInput == false,
            tostring(#calls) .. "/" .. tostring(calls[#calls]) .. "/" .. tostring(edit.__propagateKeyboardInput)
        )
    end

    local function keyForChar(char)
        if char == "/" then
            return "SLASH"
        elseif char == "@" then
            return "2"
        end
        return char:upper()
    end

    local function typeText(edit, text)
        local allConsumed = true
        for index = 1, #text do
            local char = text:sub(index, index)
            local key = keyForChar(char)
            edit.__propagateKeyboardInputCalls = {}
            InputSim.fire(edit, "OnKeyDown", key)
            local calls = edit.__propagateKeyboardInputCalls or {}
            if #calls == 0 or calls[#calls] ~= false or edit.__propagateKeyboardInput ~= false then
                allConsumed = false
            end
            InputSim.fire(edit, "OnChar", char)
            edit:SetText(edit:GetText() .. char)
            InputSim.fire(edit, "OnTextChanged", true)
        end
        return allConsumed
    end

    ui:OpenSearch()
    flushTimers()
    check("prompt propagation: search prompt open and focused", prompt:IsShown() and promptEdit:HasFocus())

    for _, key in ipairs({ "SLASH", "/" }) do
        promptEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(promptEdit, "OnKeyDown", key)
        checkConsumed(promptEdit, "prompt propagation: " .. key .. " key is consumed")
        check(
            "prompt propagation: " .. key .. " keeps prompt shown and focused",
            ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
            tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
        )
    end

    local pathText = "@container/ammopouch"
    local pathConsumed = typeText(promptEdit, pathText)
    check("prompt propagation: every typed path key is consumed", pathConsumed)
    check(
        "prompt propagation: full category path goes into prompt",
        ui:IsPromptOpen()
            and promptEdit:GetText() == pathText
            and promptEdit:HasFocus()
            and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit:GetText())
            .. "/"
            .. tostring(keyboardFocus == promptEdit)
    )
    check(
        "prompt propagation: category hint keeps path parsing and stays open",
        sheet.searchFrame:IsShown()
            and sheet.searchHintText == pathText
            and sheet.searchPool[2]:GetText() == pathText,
        tostring(sheet.searchFrame:IsShown()) .. "/" .. tostring(sheet.searchPool[2]:GetText())
    )

    keyboardFocus = nil
    sheet:UpdateSearchHint(promptEdit:GetText())
    flushTimers()
    check(
        "prompt propagation: category hint update re-asserts prompt focus",
        ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
    )
    keyboardFocus = nil
    InputSim.fire(promptEdit, "OnTextChanged", true)
    flushTimers()
    check(
        "prompt propagation: typing re-asserts prompt focus",
        ui:IsPromptOpen() and promptEdit:HasFocus() and keyboardFocus == promptEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == promptEdit)
    )

    local submittedText = nil
    prompt.onSubmit = function(text)
        submittedText = text
    end
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEnterPressed")
    local enterCalls = promptEdit.__propagateKeyboardInputCalls or {}
    flushTimers()
    check(
        "prompt propagation: Enter consumes, submits path, and restores catcher focus",
        enterCalls[1] == false
            and submittedText == pathText
            and not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(enterCalls[1])
            .. "/"
            .. tostring(submittedText)
            .. "/"
            .. tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    ui:OpenSearch()
    flushTimers()
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    local escapeCalls = promptEdit.__propagateKeyboardInputCalls or {}
    flushTimers()
    check(
        "prompt propagation: Escape consumes, closes, and restores catcher focus",
        escapeCalls[1] == false
            and not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(escapeCalls[1])
            .. "/"
            .. tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    filtersPanel:Show()
    filtersPanel.cursor = 1
    filtersPanel:Render()
    ns.Keymap:OnKey("Enter", "ENTER")
    flushTimers()
    check("filters propagation: editor open", filtersPanel:IsEditingText(), tostring(filtersPanel:IsEditingText()))
    for _, key in ipairs({ "SLASH", "/" }) do
        filtersEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(filtersEdit, "OnKeyDown", key)
        checkConsumed(filtersEdit, "filters propagation: " .. key .. " key is consumed")
    end
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEscapePressed")
    flushTimers()
    check(
        "filters propagation: Escape consumes, cancels, and restores catcher focus",
        filtersEdit.__propagateKeyboardInputCalls[1] == false
            and not filtersPanel:IsEditingText()
            and filtersEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(filtersEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    filtersPanel.cursor = 1
    filtersPanel:Render()
    ns.Keymap:OnKey("Enter", "ENTER")
    flushTimers()
    filtersEdit:SetText("12")
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEnterPressed")
    flushTimers()
    check(
        "filters propagation: Enter consumes, commits, and restores catcher focus",
        filtersEdit.__propagateKeyboardInputCalls[1] == false
            and not filtersPanel:IsEditingText()
            and filtersPanel.draft.minLevel == 12
            and filtersEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(filtersEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersPanel.draft.minLevel)
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    filtersPanel:Hide()
    flushTimers()

    ui:OpenSettings("actionhouse")
    flushTimers()
    local settingsPanel = ui.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    local settingsEdit = corePage.editorBox
    local editIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            editIndex = index
            break
        end
    end
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("settings propagation: editor open", corePage:IsEditingText(), tostring(corePage:IsEditingText()))
    for _, key in ipairs({ "SLASH", "/" }) do
        settingsEdit.__propagateKeyboardInputCalls = {}
        InputSim.fire(settingsEdit, "OnKeyDown", key)
        checkConsumed(settingsEdit, "settings propagation: " .. key .. " key is consumed")
    end
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEscapePressed")
    flushTimers()
    check(
        "settings propagation: Escape consumes, cancels, and restores catcher focus",
        settingsEdit.__propagateKeyboardInputCalls[1] == false
            and not corePage:IsEditingText()
            and settingsEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(settingsEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    local scrolloffBefore = ns.db.scrolloff
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEnterPressed")
    flushTimers()
    check(
        "settings propagation: Enter consumes, commits, and restores catcher focus",
        settingsEdit.__propagateKeyboardInputCalls[1] == false
            and not corePage:IsEditingText()
            and ns.db.scrolloff == scrolloffBefore
            and settingsEdit.__propagateKeyboardInput == true
            and keyboardFocus == ui.catcher,
        tostring(settingsEdit.__propagateKeyboardInputCalls[1])
            .. "/"
            .. tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(ns.db.scrolloff)
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    settingsPanel:Hide()
    flushTimers()

    ui.state.demo = savedDemo
    ui.state.live = savedLive
    ui.state.tab = savedTab
    ns.Auction.category = savedAuctionCategory
    ns.Auction.queryText = savedQueryText
    ns.Auction.queryRaw = savedQueryRaw
    ui:Hide()
    flushTimers()
end
RunPromptKeyboardPropagationTests()


function InputSim.runGamepadContractTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    ui:ShowDemo()
    ui:SetTab("buy")
    flushTimers()

    gamepad:SetActive(false)
    local accepted = 0
    local cancelled = 0
    ui.confirm:Open("Pad confirm", function()
        accepted = accepted + 1
    end, function()
        cancelled = cancelled + 1
    end, "NORMAL")
    check(
        "gamepad: keyboard hint remains the default",
        ui.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil
            and ui.confirm.hint:GetText():find("Cross", 1, true) == nil,
        ui.confirm.hint:GetText()
    )
    InputSim.simulateGamepadButton("PAD2")
    check(
        "gamepad: B cancels a normal confirmation and activates controller hints",
        cancelled == 1 and not ui.confirm:IsShown() and gamepad:IsActive(),
        tostring(cancelled) .. "/" .. tostring(ui.confirm:IsShown()) .. "/" .. tostring(gamepad:IsActive())
    )
    ui.confirm:Open("Pad confirm", function()
        accepted = accepted + 1
    end, function()
        cancelled = cancelled + 1
    end, "NORMAL")
    check(
        "gamepad: confirmation advertises controller buttons",
        ui.confirm.hint:GetText():find("A / Cross", 1, true) ~= nil
            and ui.confirm.hint:GetText():find("B / Circle", 1, true) ~= nil,
        ui.confirm.hint:GetText()
    )
    InputSim.pressKey("k")
    check(
        "gamepad: keyboard activity switches an open confirmation hint back",
        not gamepad:IsActive()
            and ui.confirm.hint:GetText():find("Enter / Space", 1, true) ~= nil
            and ui.confirm:IsShown(),
        ui.confirm.hint:GetText()
    )
    InputSim.simulateGamepadButton("PAD1")
    check(
        "gamepad: A accepts a normal confirmation",
        accepted == 1 and not ui.confirm:IsShown() and gamepad:IsActive(),
        tostring(accepted) .. "/" .. tostring(ui.confirm:IsShown())
    )

    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButton("PADDDOWN")
    check("gamepad: D-pad down moves one row", ui.state.cursor == 2, tostring(ui.state.cursor))
    InputSim.simulateGamepadButton("PADDUP")
    check("gamepad: D-pad up moves one row", ui.state.cursor == 1, tostring(ui.state.cursor))
    local rows = ui.state:GetRowCount()
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButton("PADDDOWN", catcher, { 0.4, 0.12 })
    local expected = math.min(rows, 4)
    check(
        "gamepad: held D-pad repeats and release stops it",
        ui.state.cursor == expected,
        tostring(ui.state.cursor) .. "/" .. tostring(expected)
    )
    InputSim.fire(ns.Gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad: released D-pad does not keep moving",
        ui.state.cursor == expected,
        tostring(ui.state.cursor) .. "/" .. tostring(expected)
    )

    InputSim.simulateGamepadButton("PADDRIGHT")
    check("gamepad: D-pad right advances tabs", ui.state.tab ~= "buy", tostring(ui.state.tab))
    InputSim.simulateGamepadButton("PADDLEFT")
    check("gamepad: D-pad left returns to the previous tab", ui.state.tab == "buy", tostring(ui.state.tab))
    InputSim.simulateGamepadButton("PAD3")
    check("gamepad: X toggles visual mode", ui.state.mode == "VISUAL", tostring(ui.state.mode))
    InputSim.simulateGamepadButton("PAD2")
    check(
        "gamepad: B goes back from visual mode without exiting",
        ui.state.mode == "NORMAL" and ui:IsShown(),
        tostring(ui.state.mode) .. "/" .. tostring(ui:IsShown())
    )
    InputSim.simulateGamepadButton("PAD3")
    check("gamepad: X enters visual mode again", ui.state.mode == "VISUAL", tostring(ui.state.mode))
    InputSim.simulateGamepadButton("PADBACK")
    check(
        "gamepad: View/Back also leaves visual mode without exiting",
        ui.state.mode == "NORMAL" and ui:IsShown(),
        tostring(ui.state.mode) .. "/" .. tostring(ui:IsShown())
    )

    local quantity = nil
    ui.prompt:Open("qty", "1", "qty", function(text)
        quantity = text
    end)
    flushTimers()
    local promptEdit = ui.prompt.edit
    InputSim.simulateGamepadButton("PADDRIGHT", promptEdit)
    InputSim.simulateGamepadButton("PADDRIGHT", promptEdit)
    check(
        "gamepad: quantity prompt increments without typing",
        promptEdit:GetText() == "3",
        tostring(promptEdit:GetText())
    )
    InputSim.simulateGamepadButton("PADDLEFT", promptEdit)
    check(
        "gamepad: quantity prompt decrements without typing",
        promptEdit:GetText() == "2",
        tostring(promptEdit:GetText())
    )
    InputSim.simulateGamepadButton("PAD1", promptEdit)
    flushTimers()
    check(
        "gamepad: A submits the quantity prompt",
        quantity == "2" and not ui.prompt:IsShown(),
        tostring(quantity) .. "/" .. tostring(ui.prompt:IsShown())
    )

    local submitted = false
    ui.prompt:Open("qty", "4", "qty", function()
        submitted = true
    end)
    flushTimers()
    InputSim.simulateGamepadButton("PAD2", ui.prompt.edit)
    flushTimers()
    check(
        "gamepad: B closes a prompt without submitting",
        not submitted and not ui.prompt:IsShown(),
        tostring(submitted) .. "/" .. tostring(ui.prompt:IsShown())
    )

    local cancelCalls = #(calls.cancelAuctions or {})
    local protectedAccepted = false
    local promptShown = ns.ProtectedActions:ShowCancelPrompt(777, {
        onAccepted = function()
            protectedAccepted = true
        end,
    }, "NORMAL")
    flushTimers()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad: A confirms a protected cancellation once",
        promptShown and protectedAccepted
            and not ns.ProtectedActions:HasCancelPrompt()
            and #(calls.cancelAuctions or {}) == cancelCalls + 1,
        tostring(promptShown) .. "/" .. tostring(protectedAccepted) .. "/" .. tostring(ns.ProtectedActions:HasCancelPrompt()) .. "/" .. tostring(#(calls.cancelAuctions or {}))
    )

    local protectedCancelled = false
    promptShown = ns.ProtectedActions:ShowCancelPrompt(778, {
        onCancelled = function()
            protectedCancelled = true
        end,
    }, "NORMAL")
    flushTimers()
    InputSim.simulateGamepadButton("PAD2")
    flushTimers()
    check(
        "gamepad: B cancels a protected cancellation prompt",
        promptShown and protectedCancelled and not ns.ProtectedActions:HasCancelPrompt(),
        tostring(promptShown) .. "/" .. tostring(protectedCancelled) .. "/" .. tostring(ns.ProtectedActions:HasCancelPrompt())
    )

    ui:ShowHelp()
    flushTimers()
    InputSim.simulateGamepadButton("PADBACK")
    check(
        "gamepad: View/Back closes the active panel without exiting",
        not ui.help:IsShown() and ui:IsShown(),
        tostring(ui.help:IsShown()) .. "/" .. tostring(ui:IsShown())
    )

    ui:ShowHelp()
    flushTimers()
    InputSim.simulateClick(ui.backButton, "LeftButton")
    check(
        "UI: Back button closes the active panel without exiting",
        not ui.help:IsShown() and ui:IsShown(),
        tostring(ui.help:IsShown()) .. "/" .. tostring(ui:IsShown())
    )

    InputSim.simulateClick(ui.exitButton, "LeftButton")
    check("UI: Exit button closes ActionHouse", not ui:IsShown(), tostring(ui:IsShown()))

    ui:ShowDemo()
    flushTimers()
    InputSim.simulateGamepadButton("PADFORWARD")
    check("gamepad: Start/Menu exits ActionHouse", not ui:IsShown(), tostring(ui:IsShown()))

    gamepad:SetActive(false)
    ui.state:StopVisual()
    ui:SetTab("buy")
    ui:Hide()
    flushTimers()
end
InputSim.runGamepadContractTests()

function InputSim.runGamepadReleaseTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    local promptEdit = ui.prompt.edit
    local filtersEdit = ui.filtersPanel.editorBox
    local corePage = ui.settingsPanel and ui.settingsPanel.settingsPages and ui.settingsPanel.settingsPages.actionhouse
    local settingsEdit = corePage and corePage.editorBox

    check(
        "gamepad release: catcher and editor frames are attached",
        catcher.__ahGamepadAttached
            and promptEdit.__ahGamepadAttached
            and filtersEdit.__ahGamepadAttached
            and settingsEdit
            and settingsEdit.__ahGamepadAttached,
        tostring(catcher.__ahGamepadAttached)
            .. "/"
            .. tostring(promptEdit.__ahGamepadAttached)
            .. "/"
            .. tostring(filtersEdit.__ahGamepadAttached)
            .. "/"
            .. tostring(settingsEdit and settingsEdit.__ahGamepadAttached)
    )

    ui:ShowDemo("buy")
    flushTimers()
    check(
        "gamepad release: catcher capture enabled while UI shown and consumes keyboard input",
        catcher.__gamepadButtonEnabled == true and catcher.__propagateKeyboardInput == false,
        tostring(catcher.__gamepadButtonEnabled) .. "/" .. tostring(catcher.__propagateKeyboardInput)
    )

    local cursorBefore = ui.state.cursor
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: controller input works while shown",
        ui.state.cursor ~= cursorBefore and gamepad:IsActive(),
        tostring(cursorBefore) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad:IsActive())
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    check(
        "gamepad release: prompt editor capture enabled while open",
        promptEdit.__gamepadButtonEnabled == true and keyboardFocus == promptEdit,
        tostring(promptEdit.__gamepadButtonEnabled) .. "/" .. tostring(keyboardFocus == promptEdit)
    )
    promptEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", promptEdit)
    flushTimers()
    check(
        "gamepad release: prompt close releases capture and restores propagation",
        not ui.prompt:IsShown()
            and promptEdit.__gamepadButtonEnabled == false
            and promptEdit.__propagateKeyboardInput == true
            and not promptEdit:HasFocus()
            and catcher.__gamepadButtonEnabled == true
            and keyboardFocus == catcher,
        tostring(promptEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )

    ui.filtersPanel:Show()
    flushTimers()
    ui.filtersPanel.cursor = 1
    ui.filtersPanel:Render()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad release: filter editor capture enabled while open",
        ui.filtersPanel:IsEditingText() and filtersEdit.__gamepadButtonEnabled == true,
        tostring(ui.filtersPanel:IsEditingText()) .. "/" .. tostring(filtersEdit.__gamepadButtonEnabled)
    )
    filtersEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", filtersEdit)
    flushTimers()
    check(
        "gamepad release: filter editor close releases capture and restores propagation",
        not ui.filtersPanel:IsEditingText()
            and filtersEdit.__gamepadButtonEnabled == false
            and filtersEdit.__propagateKeyboardInput == true
            and not filtersEdit:HasFocus()
            and keyboardFocus == catcher,
        tostring(filtersEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(filtersEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    ui.filtersPanel:Hide()
    flushTimers()

    ui:OpenSettings("actionhouse")
    flushTimers()
    local editIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            editIndex = index
            break
        end
    end
    corePage.cursor = editIndex
    corePage:Render()
    InputSim.simulateGamepadButton("PAD1")
    flushTimers()
    check(
        "gamepad release: settings editor capture enabled while open",
        corePage:IsEditingText() and settingsEdit.__gamepadButtonEnabled == true,
        tostring(corePage:IsEditingText()) .. "/" .. tostring(settingsEdit.__gamepadButtonEnabled)
    )
    settingsEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PAD2", settingsEdit)
    flushTimers()
    check(
        "gamepad release: settings editor close releases capture and restores propagation",
        not corePage:IsEditingText()
            and settingsEdit.__gamepadButtonEnabled == false
            and settingsEdit.__propagateKeyboardInput == true
            and not settingsEdit:HasFocus()
            and keyboardFocus == catcher,
        tostring(settingsEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(settingsEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    ui.settingsPanel:Hide()
    flushTimers()

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    catcher:SetPropagateKeyboardInput(false)
    promptEdit:SetPropagateKeyboardInput(false)
    InputSim.simulateGamepadButton("PADDDOWN", promptEdit)
    check(
        "gamepad release: controller active before hide",
        gamepad:IsActive(),
        tostring(gamepad:IsActive())
    )

    local cursorHidden = ui.state.cursor
    local tabHidden = ui.state.tab
    local modeHidden = ui.state.mode
    ui:CloseAH()
    flushTimers()
    local allDisabled = true
    local allPropagating = true
    local anyFocused = false
    for _, frame in ipairs(gamepad.frames) do
        if frame.__gamepadButtonEnabled ~= false then
            allDisabled = false
        end
        if frame.__propagateKeyboardInput ~= true then
            allPropagating = false
        end
        if frame.HasFocus and frame:HasFocus() then
            anyFocused = true
        end
    end
    check(
        "gamepad release: CloseAH disables capture and restores propagation on all frames",
        not ui:IsShown()
            and allDisabled
            and allPropagating
            and not anyFocused
            and keyboardFocus == nil
            and catcher.__gamepadButtonEnabled == false
            and promptEdit.__gamepadButtonEnabled == false
            and filtersEdit.__gamepadButtonEnabled == false
            and settingsEdit.__gamepadButtonEnabled == false,
        tostring(allDisabled)
            .. "/"
            .. tostring(allPropagating)
            .. "/"
            .. tostring(anyFocused)
            .. "/"
            .. tostring(keyboardFocus)
    )
    check(
        "gamepad release: CloseAH resets gamepad active state and repeat",
        not gamepad:IsActive() and gamepad.repeatButton == nil,
        tostring(gamepad:IsActive()) .. "/" .. tostring(gamepad.repeatButton)
    )

    local hiddenHandled = InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: hidden catcher ignores gamepad button events",
        hiddenHandled == false
            and ui.state.cursor == cursorHidden
            and ui.state.tab == tabHidden
            and ui.state.mode == modeHidden
            and not gamepad:IsActive()
            and catcher.__gamepadButtonEnabled == false,
        tostring(hiddenHandled)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.state.tab)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(gamepad:IsActive())
    )

    ui.frame:Show()
    InputSim.fire(ui.frame, "OnShow")
    flushTimers()
    check(
        "gamepad release: OnShow re-enables catcher capture and consumes keyboard input",
        catcher.__gamepadButtonEnabled == true
            and catcher.__propagateKeyboardInput == false
            and keyboardFocus == catcher,
        tostring(catcher.__gamepadButtonEnabled)
            .. "/"
            .. tostring(catcher.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    local cursorShown = ui.state.cursor
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "gamepad release: controller input resumes after OnShow",
        ui.state.cursor ~= cursorShown and gamepad:IsActive(),
        tostring(cursorShown) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad:IsActive())
    )

    InputSim.fire(gamepad.driver, "OnEvent", "GAME_PAD_DISCONNECTED")
    check(
        "gamepad release: disconnect stops input state cleanly",
        not gamepad:IsActive() and gamepad.repeatButton == nil,
        tostring(gamepad:IsActive()) .. "/" .. tostring(gamepad.repeatButton)
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui:Hide()
    ui:Hide()
    flushTimers()
    check(
        "gamepad release: repeated Hide stays released",
        not ui:IsShown()
            and catcher.__gamepadButtonEnabled == false
            and promptEdit.__gamepadButtonEnabled == false
            and keyboardFocus == nil
            and not gamepad:IsActive(),
        tostring(ui:IsShown())
            .. "/"
            .. tostring(catcher.__gamepadButtonEnabled)
            .. "/"
            .. tostring(promptEdit.__gamepadButtonEnabled)
            .. "/"
            .. tostring(gamepad:IsActive())
    )
end
InputSim.runGamepadReleaseTests()

function InputSim.runGamepadRepeatLifecycleTests()
    local ui = ns.UI
    local gamepad = ns.Gamepad
    local savedGamePad = rawget(_G, "C_GamePad")
    local savedIsKeyDown = rawget(_G, "IsKeyDown")
    local buttonIndex = {
        PADDDOWN = 2,
        PADDUP = 3,
        PADLTRIGGER = 4,
        PADRTRIGGER = 5,
    }
    local mappedState = { buttons = { false, false, false, false, false, false, false, false } }
    local mappedStateMode = "ok"
    local function setHeld(button, down)
        local index = buttonIndex[button]
        mappedState.buttons[index + 1] = down == true
    end
    _G.C_GamePad = {
        ButtonBindingToIndex = function(button)
            if mappedStateMode == "badIndex" then
                return nil
            end
            return buttonIndex[button]
        end,
        GetActiveDeviceID = function()
            if mappedStateMode == "unknownDevice" then
                return nil
            end
            return 1
        end,
        GetDeviceMappedState = function()
            if mappedStateMode == "error" then
                error("controller state unavailable")
            elseif mappedStateMode == "nilState" or mappedStateMode == "unknownDevice" then
                return nil
            elseif mappedStateMode == "noButtons" then
                return {}
            elseif mappedStateMode == "missingSlot" then
                return { buttons = {} }
            end
            return mappedState
        end,
    }

    ui:ShowDemo("buy")
    flushTimers()
    ui:SetTab("buy")
    ui.state:StopVisual()
    gamepad:SetActive(false)
    gamepad:StopRepeat()
    local rows = ui.state:GetRowCount()

    -- Down without Up, but the mapped physical state says the button is released.
    setHeld("PADDDOWN", false)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: Down starts repeat",
        gamepad.repeatButton == "PADDDOWN" and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
    check(
        "gamepad repeat: released mapped state stops within one tick",
        gamepad.repeatButton == nil and ui.state.cursor == 2 and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: stopped repeat does not scroll endlessly",
        ui.state.cursor == 2,
        tostring(ui.state.cursor)
    )

    -- Unreadable mapped state must not be treated as a released button.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    local unavailableModes = { "nilState", "error", "noButtons", "missingSlot", "unknownDevice", "badIndex" }
    for _, mode in ipairs(unavailableModes) do
        mappedStateMode = mode
        InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
        check(
            "gamepad repeat: unavailable state keeps repeat (" .. mode .. ")",
            gamepad.repeatButton == "PADDDOWN"
                and gamepad.held["PADDDOWN"] == true
                and ui.state.cursor == 2,
            tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"]) .. "/" .. tostring(ui.state.cursor)
        )
    end
    mappedStateMode = "nilState"
    InputSim.fire(gamepad.driver, "OnUpdate", (gamepad.MAX_REPEAT_HOLD or 5) + 1)
    check(
        "gamepad repeat: unavailable state does not hit the no-API hold cap",
        gamepad.repeatButton == "PADDDOWN" and gamepad.held["PADDDOWN"] == true,
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    mappedStateMode = "ok"
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check(
        "gamepad repeat: unavailable state still stops on Up",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )

    -- Up delivered to a different attached ActionHouse gamepad frame.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    check(
        "gamepad repeat: mapped held state repeats once after delay",
        gamepad.repeatButton == "PADDDOWN" and ui.state.cursor == 3,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    local promptEdit = ui.prompt.edit
    InputSim.simulateGamepadButtonUp("PADDDOWN", promptEdit)
    check(
        "gamepad repeat: Up on another attached frame stops repeat",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: no scroll after cross-frame Up",
        ui.state.cursor == 3,
        tostring(ui.state.cursor)
    )

    -- Capture disable and disconnect stop repeat.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    gamepad:SetFrameEnabled(catcher, false)
    check(
        "gamepad repeat: disabling capture stops repeat and clears held",
        gamepad.repeatButton == nil
            and not gamepad.held["PADDDOWN"]
            and catcher.__gamepadButtonEnabled == false,
        tostring(gamepad.repeatButton) .. "/" .. tostring(catcher.__gamepadButtonEnabled)
    )
    gamepad:SetFrameEnabled(catcher, true)
    ui:FocusKeys()
    flushTimers()
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: re-enabled capture can start repeat",
        gamepad.repeatButton == "PADDDOWN",
        tostring(gamepad.repeatButton)
    )
    InputSim.fire(gamepad.driver, "OnEvent", "GAME_PAD_DISCONNECTED")
    check(
        "gamepad repeat: disconnect stops repeat and clears held",
        gamepad.repeatButton == nil and not gamepad:IsActive() and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad:IsActive())
    )
    gamepad:SetFrameEnabled(catcher, true)

    -- Keyboard input and prompt opening stop repeat.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.pressKey("j")
    check(
        "gamepad repeat: keyboard input stops repeat",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton) .. "/" .. tostring(gamepad.held["PADDDOWN"])
    )
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    local promptStarted = gamepad.repeatButton == "PADDDOWN"
    ui.prompt:Open(":", "", "cmd", function() end)
    check(
        "gamepad repeat: opening prompt stops repeat",
        promptStarted and gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(promptStarted) .. "/" .. tostring(gamepad.repeatButton)
    )
    ui.prompt:Close(false)
    ui:FocusKeys()
    flushTimers()

    -- Repeated Down for the same held button is idempotent.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.3)
    local repeatElapsed = gamepad.repeatElapsed
    local cursorHeld = ui.state.cursor
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check(
        "gamepad repeat: repeated Down does not double-scroll or reset delay",
        ui.state.cursor == cursorHeld
            and gamepad.repeatButton == "PADDDOWN"
            and math.abs(gamepad.repeatElapsed - repeatElapsed) < 0.000001,
        tostring(ui.state.cursor)
            .. "/"
            .. tostring(gamepad.repeatButton)
            .. "/"
            .. tostring(gamepad.repeatElapsed)
            .. "/"
            .. tostring(repeatElapsed)
    )
    InputSim.fire(gamepad.driver, "OnUpdate", 0.1)
    local expectedNext = math.min(rows, cursorHeld + 1)
    check(
        "gamepad repeat: original delay completes once",
        ui.state.cursor == expectedNext,
        tostring(ui.state.cursor) .. "/" .. tostring(expectedNext)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check(
        "gamepad repeat: release stops repeated Down",
        gamepad.repeatButton == nil and not gamepad.held["PADDDOWN"],
        tostring(gamepad.repeatButton)
    )

    -- A different repeatable Down switches target and direction cleanly.
    setHeld("PADDUP", true)
    ui.state:SetCursor(2)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.simulateGamepadButtonDown("PADDUP")
    check(
        "gamepad repeat: different repeatable Down switches target",
        gamepad.repeatButton == "PADDUP" and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDUP")
    check(
        "gamepad repeat: switching target release stops repeat",
        gamepad.repeatButton == nil,
        tostring(gamepad.repeatButton)
    )

    -- Normal hold repeats at delay/interval and release stops it.
    setHeld("PADDDOWN", true)
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    check("gamepad repeat: hold starts with one move", ui.state.cursor == 2, tostring(ui.state.cursor))
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    check("gamepad repeat: hold repeats after delay", ui.state.cursor == 3, tostring(ui.state.cursor))
    InputSim.fire(gamepad.driver, "OnUpdate", 0.12)
    check(
        "gamepad repeat: hold repeats at interval",
        ui.state.cursor == math.min(rows, 4),
        tostring(ui.state.cursor)
    )
    local cursorHolding = ui.state.cursor
    InputSim.simulateGamepadButtonUp("PADDDOWN")
    check("gamepad repeat: release clears repeat", gamepad.repeatButton == nil, tostring(gamepad.repeatButton))
    InputSim.fire(gamepad.driver, "OnUpdate", 1)
    check(
        "gamepad repeat: release stops hold scrolling",
        ui.state.cursor == cursorHolding,
        tostring(ui.state.cursor) .. "/" .. tostring(cursorHolding)
    )

    -- Without C_GamePad or IsKeyDown, bound the fallback hold duration.
    _G.C_GamePad = nil
    _G.IsKeyDown = nil
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.4)
    local boundedCursor = ui.state.cursor
    check("gamepad repeat: fallback hold still repeats", boundedCursor == 3, tostring(boundedCursor))
    InputSim.fire(gamepad.driver, "OnUpdate", (gamepad.MAX_REPEAT_HOLD or 5) + 0.1)
    check(
        "gamepad repeat: fallback hold auto-stops at a bounded duration",
        gamepad.repeatButton == nil and ui.state.cursor == boundedCursor,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")

    -- IsKeyDown fallback catches a released button when C_GamePad is absent.
    _G.IsKeyDown = function()
        return false
    end
    ui.state:SetCursor(1)
    InputSim.simulateGamepadButtonDown("PADDDOWN")
    InputSim.fire(gamepad.driver, "OnUpdate", 0.01)
    check(
        "gamepad repeat: IsKeyDown fallback stops released button",
        gamepad.repeatButton == nil and ui.state.cursor == 2,
        tostring(gamepad.repeatButton) .. "/" .. tostring(ui.state.cursor)
    )
    InputSim.simulateGamepadButtonUp("PADDDOWN")

    gamepad:StopRepeat()
    gamepad:SetActive(false)
    _G.C_GamePad = savedGamePad
    _G.IsKeyDown = savedIsKeyDown
    ui.prompt:Close(false)
    ui.state:StopVisual()
    ui:SetTab("buy")
    ui:Hide()
    flushTimers()
end
InputSim.runGamepadRepeatLifecycleTests()

function InputSim.runContractTests()
    local function send(token)
        if token == "Tab" then
            shiftDown = false
            tabPressed(catcher)
        elseif token == "S-Tab" then
            shiftDown = true
            tabPressed(catcher)
            shiftDown = false
        else
            InputSim.pressKey(token)
        end
        flushTimers()
    end

    InputSim.simulatePointer(nil)
    local constantHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-movement",
        name = "Contract Movement",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            title = "Contract Movement",
            items = {
                {
                    id = "flag",
                    label = "Flag",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("contract fixture plugin registers", constantHandle ~= nil)
    local constantHandle2 = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-movement-2",
        name = "Contract Movement 2",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        settings = {
            title = "Contract Movement 2",
            items = {
                {
                    id = "flag",
                    label = "Flag",
                    kind = "switch",
                    get = function()
                        return true
                    end,
                    set = function() end,
                },
            },
        },
    })
    check("contract fixture second plugin registers", constantHandle2 ~= nil)

    -- Static guardrails: keep the shared input helpers as the only route.
    local tocFiles = {}
    for line in io.lines("ActionHouse.toc") do
        local path = line:match("^([%w_/%.%-]+%.lua)%s*$")
        if path then
            tocFiles[#tocFiles + 1] = path
        end
    end
    local navigationFiles = {
        ["Keymap.lua"] = true,
        ["UI/Settings.lua"] = true,
        ["UI/Filters.lua"] = true,
        ["UI/Panel.lua"] = true,
        ["UI/PluginManager.lua"] = true,
        ["UI/Board.lua"] = true,
        ["UI/History.lua"] = true,
        ["UI/ThemePicker.lua"] = true,
        ["UI/SellFormInput.lua"] = true,
    }
    for _, path in ipairs(tocFiles) do
        local handle = assert(io.open(path, "rb"))
        local source = handle:read("*a")
        handle:close()
        if path ~= "Util/Keys.lua" then
            check(
                "input guard: no raw mouse button checks in " .. path,
                not source:find("button%s*[~=]=%s*[123]")
                    and not source:find('button%s*==%s*"RightButton"')
                    and not source:find('button%s*==%s*"LeftButton"')
                    and not source:find('button%s*==%s*"MiddleButton"'),
                path
            )
        end
        check(
            "input guard: no timestamp debounce in " .. path,
            not source:find("ConsumeValueWheel", 1, true)
                and not source:find("_valueWheelAt", 1, true)
                and not source:find("_rightClickAt", 1, true)
                and not source:find("_rightClickRow", 1, true),
            path
        )
        if navigationFiles[path] then
            check("input guard: navigation helper used in " .. path, source:find("Keys.Navigation", 1, true) ~= nil)
        end
        if path == "UI/Settings.lua" or path == "UI/FiltersEdit.lua" then
            check("input guard: shared editor focus in " .. path, source:find("DeferEditorFocus", 1, true) ~= nil)
            check("input guard: no direct editor focus in " .. path, source:find("editorBox:SetFocus", 1, true) == nil)
        end
    end
    local inputHandle = assert(io.open("INPUT.md", "rb"))
    local inputDoc = inputHandle:read("*a")
    inputHandle:close()
    check(
        "input guard: contract document covers aliases and ownership",
        inputDoc:find("Canonical navigation keys", 1, true) ~= nil
            and inputDoc:find("ns.Keys.Navigation", 1, true) ~= nil
            and inputDoc:find("DeferEditorFocus", 1, true) ~= nil
    )

    -- Main list movement and tab contract.
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:SetTab("buy")
    for _, token in ipairs({ "j", "s", "Down" }) do
        ns.UI.state:SetCursor(3)
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list down alias " .. token,
            ns.UI.state.cursor == 4,
            tostring(ns.UI.state.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        ns.UI.state:SetCursor(3)
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list up alias " .. token,
            ns.UI.state.cursor == 2,
            tostring(ns.UI.state.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "l", "d", "Tab" }) do
        ns.UI:SetTab("buy")
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list next tab alias " .. token,
            ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        ns.UI:SetTab("buy")
        ns.UI:Refresh()
        send(token)
        check(
            "contract: main list previous tab alias " .. token,
            ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    ns.UI:SetTab("buy")
    ns.UI:Refresh()

    -- Settings row movement and sidebar aliases.
    ns.UI:OpenSettings()
    flushTimers()
    local settingsPanel = ns.UI.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    local definitionIndices = {}
    for index, item in ipairs(corePage.items) do
        if item.definition then
            definitionIndices[#definitionIndices + 1] = index
            if #definitionIndices == 2 then
                break
            end
        end
    end
    local firstDefinition, secondDefinition = definitionIndices[1], definitionIndices[2]
    for _, token in ipairs({ "j", "s", "Down" }) do
        corePage.cursor = firstDefinition
        corePage:Render()
        send(token)
        check(
            "contract: settings down alias " .. token,
            corePage.cursor == secondDefinition,
            tostring(corePage.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        corePage.cursor = secondDefinition
        corePage:Render()
        send(token)
        check(
            "contract: settings up alias " .. token,
            corePage.cursor == firstDefinition,
            tostring(corePage.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "l", "d", "Tab" }) do
        settingsPanel:SwitchTab("actionhouse")
        send(token)
        check(
            "contract: settings sidebar next alias " .. token,
            settingsPanel.activeId ~= "actionhouse",
            tostring(settingsPanel.activeId) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        settingsPanel:SwitchTab("actionhouse")
        send(token)
        check(
            "contract: settings sidebar previous alias " .. token,
            settingsPanel.activeId ~= "actionhouse",
            tostring(settingsPanel.activeId) .. " for " .. token
        )
    end

    -- Plugin manager row movement aliases.
    check("contract: plugin manager tab exists", settingsPanel:FindTab("plugin-manager") ~= nil)
    settingsPanel:SwitchTab("plugin-manager")
    flushTimers()
    local manager = settingsPanel:GetManagerPage()
    manager:Render()
    check("contract: plugin manager has multiple entries", #manager.entries >= 2, tostring(#manager.entries))
    for _, token in ipairs({ "j", "s", "Down" }) do
        manager.cursor = 1
        manager:Render()
        send(token)
        check(
            "contract: plugin manager down alias " .. token,
            manager.cursor == 1 + 1,
            tostring(manager.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        manager.cursor = 2
        manager:Render()
        send(token)
        check(
            "contract: plugin manager up alias " .. token,
            manager.cursor == 1,
            tostring(manager.cursor) .. " for " .. token
        )
    end
    settingsPanel:SwitchTab("actionhouse")
    settingsPanel:Hide()
    flushTimers()

    -- Filters row movement, mouse button forms, and value-box wheel ownership.
    ns.UI:ShowDemo("buy")
    flushTimers()
    local filtersPanel = ns.UI.filtersPanel
    check("contract: filters panel opens", filtersPanel:Show() == true and filtersPanel:IsShown())
    flushTimers()
    for _, token in ipairs({ "j", "s", "Down" }) do
        filtersPanel.cursor = 1
        filtersPanel:Render()
        send(token)
        check(
            "contract: filters down alias " .. token,
            filtersPanel.cursor == 2,
            tostring(filtersPanel.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        filtersPanel.cursor = 3
        filtersPanel:Render()
        send(token)
        check(
            "contract: filters up alias " .. token,
            filtersPanel.cursor == 2,
            tostring(filtersPanel.cursor) .. " for " .. token
        )
    end
    filtersPanel.cursor = 1
    filtersPanel.draft.minLevel = 5
    filtersPanel.itemsDirty = true
    filtersPanel:Render()
    local filterScaleBefore = ns.db.textScale
    local filterMinBefore = filtersPanel.draft.minLevel or 0
    InputSim.simulateWheel(filtersPanel.rows[1].valueHit, 1)
    check(
        "contract: filter value wheel changes one level and not zoom",
        filtersPanel.draft.minLevel == filterMinBefore + 1
            and ns.db.textScale == filterScaleBefore
            and filtersPanel.cursor == 1,
        tostring(filtersPanel.draft.minLevel) .. " / " .. tostring(filtersPanel.cursor)
    )
    InputSim.simulateWheel(filtersPanel.rows[1].valueHit, -1)
    check(
        "contract: filter value wheel reverses level once",
        (filtersPanel.draft.minLevel or 0) == filterMinBefore,
        tostring(filtersPanel.draft.minLevel) .. " / expected " .. tostring(filterMinBefore)
    )
    filtersPanel.cursor = 3
    filtersPanel:Render()
    local filterUncollected = filtersPanel.draft.uncollected
    InputSim.simulateClick(filtersPanel.rows[3], "RightButton")
    check(
        "contract: filter right click toggles once with name button",
        filtersPanel.draft.uncollected == not filterUncollected and filtersPanel.cursor == 3,
        tostring(filtersPanel.draft.uncollected)
    )
    InputSim.simulateClick(filtersPanel.rows[3], 2)
    check(
        "contract: filter right click toggles once with numeric button",
        filtersPanel.draft.uncollected == filterUncollected and filtersPanel.cursor == 3,
        tostring(filtersPanel.draft.uncollected)
    )
    for _, token in ipairs({ "l", "d", "Tab" }) do
        filtersPanel:Hide(true)
        ns.UI:SetTab("buy")
        filtersPanel:Show()
        flushTimers()
        send(token)
        check(
            "contract: filter next tab alias " .. token,
            not filtersPanel:IsShown() and ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    for _, token in ipairs({ "h", "a", "S-Tab" }) do
        filtersPanel:Hide(true)
        ns.UI:SetTab("buy")
        filtersPanel:Show()
        flushTimers()
        send(token)
        check(
            "contract: filter previous tab alias " .. token,
            not filtersPanel:IsShown() and ns.UI.state.tab ~= "buy",
            tostring(ns.UI.state.tab) .. " for " .. token
        )
    end
    filtersPanel:Hide()
    ns.UI:SetTab("buy")
    InputSim.simulatePointer(nil)
    flushTimers()

    -- Plugin page movement: Panel translates w/s to canonical Up/Down.
    local pageState = { cursor = 2, tokens = {} }
    local pageHandle = _G.ActionHouseAPI.RegisterPlugin({
        id = "test.contract-page",
        name = "Contract Page",
        version = "1",
        apiVersion = _G.ActionHouseAPI.APIVersion,
        create = function()
            return {
                ApplyTheme = function() end,
                Layout = function() end,
                Render = function() end,
                Show = function() end,
                Hide = function() end,
                Key = function(_, token, isRepeat)
                    if isRepeat then
                        return
                    end
                    pageState.tokens[#pageState.tokens + 1] = token
                    if token == "Down" or token == "j" then
                        pageState.cursor = pageState.cursor + 1
                    elseif token == "Up" or token == "k" then
                        pageState.cursor = pageState.cursor - 1
                    end
                end,
            }
        end,
    })
    check("contract fixture page plugin registers", pageHandle ~= nil)
    ns.UI:OpenPlugins("test.contract-page")
    flushTimers()
    local pluginPanel = ns.UI.pluginsPanel
    check(
        "contract: contract plugin page opens",
        pluginPanel:IsShown() and pluginPanel.activeId == "test.contract-page"
    )
    for _, token in ipairs({ "j", "s", "Down" }) do
        pageState.cursor = 2
        pageState.tokens = {}
        send(token)
        check(
            "contract: plugin page down alias " .. token,
            pageState.cursor == 3,
            tostring(pageState.cursor) .. " for " .. token
        )
        if token == "s" then
            check(
                "contract: plugin page receives canonical Down for s",
                pageState.tokens[1] == "Down",
                tostring(pageState.tokens[1])
            )
        end
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        pageState.cursor = 2
        pageState.tokens = {}
        send(token)
        check(
            "contract: plugin page up alias " .. token,
            pageState.cursor == 1,
            tostring(pageState.cursor) .. " for " .. token
        )
        if token == "w" then
            check(
                "contract: plugin page receives canonical Up for w",
                pageState.tokens[1] == "Up",
                tostring(pageState.tokens[1])
            )
        end
    end
    pluginPanel:Hide()
    pageHandle.Unregister()
    flushTimers()

    -- Board movement aliases.
    local savedTargets = {}
    for _, target in ipairs(ns.Targets:List()) do
        savedTargets[#savedTargets + 1] = { itemID = target.itemID, name = target.name, maxPrice = target.maxPrice }
    end
    ns.Targets:ClearAll()
    ns.Targets:Add(2770, "Contract A", 1000)
    ns.Targets:Add(2771, "Contract B", 2000)
    ns.Targets:Add(2772, "Contract C", 3000)
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:OpenBoard("targets", { refresh = false })
    flushTimers()
    local board = ns.UI.board
    check("contract: board has rows", board and board:IsShown() and #board.items >= 3)
    for _, token in ipairs({ "j", "s", "Down" }) do
        board.cursor = 1
        board:Render(true)
        send(token)
        check(
            "contract: board down alias " .. token,
            board.cursor == 2,
            tostring(board.cursor) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        board.cursor = 2
        board:Render(true)
        send(token)
        check(
            "contract: board up alias " .. token,
            board.cursor == 1,
            tostring(board.cursor) .. " for " .. token
        )
    end
    board:Hide()
    ns.Targets:ClearAll()
    for _, target in ipairs(savedTargets) do
        ns.Targets:Add(target.itemID, target.name, target.maxPrice)
    end
    flushTimers()

    -- History movement aliases.
    local historyPanel = ns.UI.historyPanel
    local savedSamples = historyPanel.samples
    local savedScroll = historyPanel.scroll
    local savedVisibleRows = historyPanel.visibleRows
    local savedMode = ns.UI.state.mode
    historyPanel.samples = ns.Demo.GetHistory({ itemID = 2770 })
    historyPanel.visibleRows = 3
    historyPanel.scroll = 2
    historyPanel.frame:Show()
    ns.UI.state.mode = "HISTORY"
    historyPanel:Render()
    for _, token in ipairs({ "j", "s", "Down" }) do
        historyPanel.scroll = 2
        historyPanel:Render()
        send(token)
        check(
            "contract: history down alias " .. token,
            historyPanel.scroll == 3,
            tostring(historyPanel.scroll) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        historyPanel.scroll = 2
        historyPanel:Render()
        send(token)
        check(
            "contract: history up alias " .. token,
            historyPanel.scroll == 1,
            tostring(historyPanel.scroll) .. " for " .. token
        )
    end
    historyPanel.frame:Hide()
    historyPanel.samples = savedSamples
    historyPanel.scroll = savedScroll
    historyPanel.visibleRows = savedVisibleRows
    ns.UI.state.mode = savedMode

    -- Theme picker movement aliases.
    local savedTheme = ns.Theme:Name()
    local savedDbTheme = ns.db.theme
    ns.UI:ShowDemo("buy")
    flushTimers()
    ns.UI:OpenThemePicker()
    flushTimers()
    local themePicker = ns.UI.themePicker
    for _, token in ipairs({ "j", "s", "Down" }) do
        themePicker.selected = 1
        send(token)
        check(
            "contract: theme down alias " .. token,
            themePicker.selected == 2,
            tostring(themePicker.selected) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        themePicker.selected = 3
        send(token)
        check(
            "contract: theme up alias " .. token,
            themePicker.selected == 2,
            tostring(themePicker.selected) .. " for " .. token
        )
    end
    themePicker:Hide()
    ns.Theme:Set(savedTheme, false, false)
    ns.db.theme = savedDbTheme
    flushTimers()

    -- Sell form movement aliases (render stubbed to isolate key routing).
    local sellForm = ns.UI.sellForm
    local savedSellRender = sellForm.Render
    local savedSellForm = sellForm.form
    local savedSellMode = ns.UI.state.mode
    sellForm.Render = function() end
    sellForm.form = {
        fields = {
            { kind = "quantity", value = 1 },
            { kind = "duration", value = 1 },
            { kind = "money", value = 0 },
        },
        selected = 2,
    }
    ns.UI.state.mode = "SELLFORM"
    for _, token in ipairs({ "j", "s", "Down" }) do
        sellForm.form.selected = 2
        send(token)
        check(
            "contract: sell form down alias " .. token,
            sellForm.form.selected == 3,
            tostring(sellForm.form.selected) .. " for " .. token
        )
    end
    for _, token in ipairs({ "k", "w", "Up" }) do
        sellForm.form.selected = 2
        send(token)
        check(
            "contract: sell form up alias " .. token,
            sellForm.form.selected == 1,
            tostring(sellForm.form.selected) .. " for " .. token
        )
    end
    sellForm.Render = savedSellRender
    sellForm.form = savedSellForm
    ns.UI.state.mode = savedSellMode

    constantHandle.Unregister()
    constantHandle2.Unregister()
    ns.UI:SetTab("buy")
    ns.UI:Hide()
    flushTimers()
end
-- Blizzard auction house stays open; ActionHouse blocks input with the blocker
(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldMarketAvailable = ns.Market.Available
    local oldMarketMultiSearch = ns.Market.MultiSearch
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldCloseAuctionHouse = calls.closeAuctionHouse
    local oldCloseAuctionHouseCount = calls.closeAuctionHouseCount
    local ahWidgets = ahFrame.__testWidgets
    local staticPopup = rawget(_G, "StaticPopup")
    local staticPopupButton = staticPopup and staticPopup.__testButton
    local function blizzardMouseFlags()
        return table.concat({
            tostring(ahFrame:IsMouseEnabled()),
            tostring(ahFrame:IsMouseWheelEnabled()),
            tostring(ahWidgets.button:IsMouseEnabled()),
            tostring(ahWidgets.button:IsMouseWheelEnabled()),
            tostring(ahWidgets.row:IsMouseEnabled()),
            tostring(ahWidgets.row:IsMouseWheelEnabled()),
            tostring(ahWidgets.scroll:IsMouseEnabled()),
            tostring(ahWidgets.scroll:IsMouseWheelEnabled()),
            tostring(ahWidgets.scrollChild:IsMouseEnabled()),
            tostring(ahWidgets.scrollChild:IsMouseWheelEnabled()),
            tostring(staticPopupButton:IsMouseEnabled()),
            tostring(staticPopupButton:IsMouseWheelEnabled()),
        }, "/")
    end
    local function checkBlizzardMouseDisabled(label)
        check(
            label,
            not ahFrame:IsMouseEnabled()
                and not ahFrame:IsMouseWheelEnabled()
                and not ahWidgets.button:IsMouseEnabled()
                and not ahWidgets.button:IsMouseWheelEnabled()
                and not ahWidgets.row:IsMouseEnabled()
                and not ahWidgets.row:IsMouseWheelEnabled()
                and not ahWidgets.scroll:IsMouseEnabled()
                and not ahWidgets.scroll:IsMouseWheelEnabled()
                and not ahWidgets.scrollChild:IsMouseEnabled()
                and not ahWidgets.scrollChild:IsMouseWheelEnabled()
                and staticPopupButton:IsMouseEnabled()
                and staticPopupButton:IsMouseWheelEnabled(),
            blizzardMouseFlags()
        )
    end
    local function checkBlizzardMouseRestored(label)
        -- Restore re-enables every recorded widget because prior mouse/wheel
        -- flags cannot be read safely from secret booleans on Forever.
        check(
            label,
            ahFrame:IsMouseEnabled()
                and ahFrame:IsMouseWheelEnabled()
                and ahWidgets.button:IsMouseEnabled()
                and ahWidgets.button:IsMouseWheelEnabled()
                and ahWidgets.row:IsMouseEnabled()
                and ahWidgets.row:IsMouseWheelEnabled()
                and ahWidgets.scroll:IsMouseEnabled()
                and ahWidgets.scroll:IsMouseWheelEnabled()
                and ahWidgets.scrollChild:IsMouseEnabled()
                and ahWidgets.scrollChild:IsMouseWheelEnabled()
                and staticPopupButton:IsMouseEnabled()
                and staticPopupButton:IsMouseWheelEnabled(),
            blizzardMouseFlags()
        )
    end
    local function checkBlockerLayering(label)
        check(
            label,
            ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
                and ui.blocker:GetFrameLevel() == 999
                and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
                and ui.frame:GetFrameLevel() == 1000
                and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel(),
            tostring(ui.blocker:GetFrameStrata())
                .. "/"
                .. tostring(ui.blocker:GetFrameLevel())
                .. "/"
                .. tostring(ui.frame:GetFrameStrata())
                .. "/"
                .. tostring(ui.frame:GetFrameLevel())
        )
    end
    local blockerWheelTrueCalls = 0
    local originalBlockerEnableMouseWheel = ui.blocker.EnableMouseWheel
    ui.blocker.EnableMouseWheel = function(blockerSelf, enabled)
        if enabled == true then
            blockerWheelTrueCalls = blockerWheelTrueCalls + 1
        end
        return originalBlockerEnableMouseWheel(blockerSelf, enabled)
    end
    local function actionHouseWheelFlags()
        local row = ui.list.rowFrames[1]
        return table.concat({
            tostring(ui.frame:IsMouseWheelEnabled()),
            tostring(ui.list.frame:IsMouseWheelEnabled()),
            tostring(ui.blocker:IsMouseWheelEnabled()),
            tostring(blockerWheelTrueCalls),
            tostring(ui.frame:GetScript("OnMouseWheel") ~= nil),
            tostring(ui.list.frame:GetScript("OnMouseWheel") ~= nil),
            tostring(ui.blocker:GetScript("OnMouseWheel") ~= nil),
            tostring(row and row:IsMouseEnabled() or nil),
        }, "/")
    end
    local function checkActionHouseWheelIntact(label)
        local row = ui.list.rowFrames[1]
        check(
            label,
            ui.frame:IsMouseWheelEnabled()
                and ui.list.frame:IsMouseWheelEnabled()
                and not ui.blocker:IsMouseWheelEnabled()
                and blockerWheelTrueCalls == 0
                and ui.frame:GetScript("OnMouseWheel") ~= nil
                and ui.list.frame:GetScript("OnMouseWheel") ~= nil
                and ui.blocker:GetScript("OnMouseWheel") == nil
                and (row == nil or row:IsMouseEnabled()),
            actionHouseWheelFlags()
        )
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ui:Hide()
    ahFrame.__shown = true
    local hidesBeforeShowReal = ahFrame.__hideCount
    local closesBeforeShowReal = calls.closeAuctionHouseCount or 0
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowReal live keeps Blizzard AuctionHouseFrame shown",
        ahFrame:IsShown(),
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled(
        "AH stay open: ShowReal live makes Blizzard AH frame and descendants mouse-inert"
    )
    checkActionHouseWheelIntact(
        "AH stay open: ShowReal live keeps ActionHouse and list wheel enabled without blocker wheel capture"
    )
    local suppressRecordCount = ui.blizzardMouseRecords and #ui.blizzardMouseRecords or 0
    ui:SuppressBlizzardAuctionHouse()
    check(
        "AH stay open: repeated suppression does not duplicate records or disable ActionHouse wheel",
        suppressRecordCount > 0
            and ui.blizzardMouseRecords ~= nil
            and #ui.blizzardMouseRecords == suppressRecordCount
            and ui.frame:IsMouseWheelEnabled()
            and ui.list.frame:IsMouseWheelEnabled()
            and not ui.blocker:IsMouseWheelEnabled()
            and blockerWheelTrueCalls == 0,
        tostring(suppressRecordCount)
            .. "/"
            .. tostring(ui.blizzardMouseRecords and #ui.blizzardMouseRecords or -1)
            .. "/"
            .. actionHouseWheelFlags()
    )
    checkBlockerLayering("AH stay open: blocker and ActionHouse frame keep their original strata/levels")
    check(
        "AH stay open: ShowReal live never calls AuctionHouseFrame:Hide",
        ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    check(
        "AH stay open: ShowReal live produces no AUCTION_HOUSE_CLOSED close",
        ns.Compat.ahOpen == true
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat:IsAuctionHouseOpen() == true,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring((calls.closeAuctionHouseCount or 0) - closesBeforeShowReal)
            .. "/"
            .. tostring(ns.Compat:IsAuctionHouseOpen())
    )
    ahFrame:Show()
    ahFrame:SetShown(true)
    check(
        "AH stay open: external Show/SetShown(true) stay shown without re-hide hooks",
        ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    check(
        "AH stay open: no hide/re-hide hooks installed on Blizzard AH Show or mouse scripts",
        ahFrame.__hooks.OnShow == nil
            and ahFrame.__hooks.OnHide == nil
            and ahFrame.__hooks.OnMouseDown == nil
            and ahFrame.__hooks.OnMouseUp == nil
            and ahFrame.__hooks.OnMouseWheel == nil
            and rawget(ahFrame, "__secureMethodHooks") == nil,
        tostring(ahFrame.__hooks.OnShow)
    )

    ui:Hide()
    check(
        "AH stay open: hiding ActionHouse keeps Blizzard AH shown and session open",
        not ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true
            and ns.Compat:IsAuctionHouseOpen() == true,
        tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: hiding ActionHouse restores Blizzard AH mouse flags")
    checkActionHouseWheelIntact("AH stay open: hiding ActionHouse keeps ActionHouse wheel handling intact")
    ui:Hide()
    checkBlizzardMouseRestored("AH stay open: repeated hide keeps Blizzard AH mouse flags restored")
    ui:ShowReal({ favorites = false })
    checkBlizzardMouseDisabled("AH stay open: second live show disables Blizzard AH widgets again")
    ui:Hide()
    checkBlizzardMouseRestored("AH stay open: second hide restores Blizzard AH mouse flags")

    local function secretBooleanError()
        error("attempt to compare local 'shown' (a secret boolean value, while execution tainted by 'ActionHouse')", 0)
    end
    local secretWidgets = {
        ahFrame,
        ahWidgets.button,
        ahWidgets.row,
        ahWidgets.scroll,
        ahWidgets.scrollChild,
    }
    local function installThrowingBoolGetters()
        for _, widget in ipairs(secretWidgets) do
            rawset(widget, "IsShown", secretBooleanError)
            rawset(widget, "IsMouseEnabled", secretBooleanError)
            rawset(widget, "IsMouseWheelEnabled", secretBooleanError)
        end
    end
    local function restoreBoolGetters()
        for _, widget in ipairs(secretWidgets) do
            rawset(widget, "IsShown", nil)
            rawset(widget, "IsMouseEnabled", nil)
            rawset(widget, "IsMouseWheelEnabled", nil)
        end
    end
    local function blizzardSubtreeRawFlags(expectedMouse, expectedWheel)
        for _, widget in ipairs(secretWidgets) do
            if rawget(widget, "__mouseEnabled") ~= expectedMouse or rawget(widget, "__mouseWheel") ~= expectedWheel then
                return false
            end
        end
        return true
    end
    local syncScanCalls = 0
    local originalSyncScanState = ui.SyncScanState
    ui.SyncScanState = function(uiSelf, ...)
        syncScanCalls = syncScanCalls + 1
        return originalSyncScanState(uiSelf, ...)
    end
    installThrowingBoolGetters()
    local secretShowOk, secretShowErr = pcall(function()
        ui:ShowReal({ favorites = false })
    end)
    local disabledWithSecret = blizzardSubtreeRawFlags(false, false)
    local secretSuppressOk = pcall(ui.SuppressBlizzardAuctionHouse, ui)
    local stillDisabledWithSecret = blizzardSubtreeRawFlags(false, false)
    local secretOnShowOk = pcall(InputSim.fire, ui.frame, "OnShow")
    local syncScanAfterOnShow = syncScanCalls
    local secretHideOk = pcall(function()
        ui:Hide()
    end)
    local restoredWithSecret = blizzardSubtreeRawFlags(true, true)
    restoreBoolGetters()
    ui.SyncScanState = originalSyncScanState
    check(
        "AH stay open: secret boolean getters never crash suppression/restore or abort OnShow",
        secretShowOk
            and secretSuppressOk
            and secretOnShowOk
            and secretHideOk
            and disabledWithSecret
            and stillDisabledWithSecret
            and restoredWithSecret
            and syncScanAfterOnShow > 0
            and not ui:IsShown(),
        tostring(secretShowOk)
            .. "/"
            .. tostring(secretShowErr)
            .. "/"
            .. tostring(secretSuppressOk)
            .. "/"
            .. tostring(secretOnShowOk)
            .. "/"
            .. tostring(secretHideOk)
            .. "/"
            .. tostring(disabledWithSecret)
            .. "/"
            .. tostring(restoredWithSecret)
            .. "/"
            .. tostring(syncScanAfterOnShow)
    )
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: show/hide/show cycle never hides or closes Blizzard AH",
        ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
            .. "/"
            .. tostring((calls.closeAuctionHouseCount or 0) - closesBeforeShowReal)
    )
    checkBlizzardMouseDisabled("AH stay open: show/hide/show cycle leaves Blizzard AH mouse-inert while displayed")

    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(600)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: high realistic Blizzard AH level stays untouched below the ActionHouse blocker",
        ui.blocker:IsShown()
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:IsShown()
            and ahFrame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ahFrame:GetFrameLevel() == 600
            and ahFrame:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameStrata())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
    )
    checkBlizzardMouseDisabled("AH stay open: high-level Blizzard AH remains mouse-inert")
    check(
        "AH stay open: outside-window hit testing at high Blizzard level lands on the blocker",
        InputSim.hitTest({ ahFrame, ui.blocker }) == ui.blocker,
        tostring(InputSim.hitTest({ ahFrame, ui.blocker }) and InputSim.hitTest({ ahFrame, ui.blocker }).__name)
    )

    ahFrame:SetFrameStrata("TOOLTIP")
    ahFrame:SetFrameLevel(40)
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: Blizzard stratum changes are never mutated and leave ActionHouse layering intact",
        ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:GetFrameStrata() == "TOOLTIP"
            and ahFrame:GetFrameLevel() == 40,
        tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameStrata())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
    )
    checkBlockerLayering("AH stay open: higher Blizzard strata keeps blocker and frame layering")

    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ui:ShowReal({ favorites = false })
    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local rowCountBefore = ui.state:GetRowCount()
    InputSim.simulateGamepadButton("PADDDOWN")
    check(
        "AH stay open: gamepad D-pad row navigation works while Blizzard AH is mouse-inert",
        rowCountBefore > 1 and ui.state.cursor == 2,
        tostring(rowCountBefore) .. "/" .. tostring(ui.state.cursor)
    )
    check(
        "AH stay open: blocker sits above default Blizzard AH and below ActionHouse frame",
        ui.blocker:GetFrameLevel() == 999
            and ui.blocker:GetFrameLevel() > ahFrame:GetFrameLevel()
            and ui.frame:GetFrameLevel() == 1000,
        tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ahFrame:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
    )
    local row = ui.list.rowFrames[1]
    local targetIndex = row and row.dataIndex
    ui.state:SetCursor(math.min(ui.state:GetRowCount(), 3))
    ui:Refresh()
    local hit = InputSim.hitTest({ ahFrame, ui.blocker, ui.frame })
    check(
        "AH stay open: ActionHouse row is topmost at its points under gamepad cursor hit testing",
        row ~= nil and row:IsShown() and row:IsMouseEnabled() and hit == row,
        tostring(hit and (hit.__name or hit.index)) .. "/" .. tostring(row and row.index)
    )
    local cursorBeforeClick = ui.state.cursor
    InputSim.simulatePointer(hit or row)
    InputSim.simulateClick(hit or row, "LeftButton")
    check(
        "AH stay open: gamepad cursor click on ActionHouse row selects it",
        hit == row
            and targetIndex ~= nil
            and cursorBeforeClick ~= targetIndex
            and ui.state.cursor == targetIndex
            and ui:IsShown(),
        tostring(hit == row)
            .. "/"
            .. tostring(cursorBeforeClick)
            .. "/"
            .. tostring(targetIndex)
            .. "/"
            .. tostring(ui.state.cursor)
    )

    ns.Gamepad.repeatButton = "PADDDOWN"
    ns.Gamepad.repeatElapsed = 0.4
    ns.Gamepad.repeatWait = 0.12
    ns.Gamepad.held = { PADDDOWN = true }
    local clickHandled = InputSim.simulateClick(ui.blocker, "LeftButton")
    check(
        "AH stay open: blocker swallows clicks and stops gamepad repeat",
        clickHandled == true
            and ns.Gamepad.repeatButton == nil
            and next(ns.Gamepad.held) == nil
            and ui.blocker:IsShown()
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.frame:GetFrameLevel() == 1000
            and ui.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(clickHandled)
            .. "/"
            .. tostring(ns.Gamepad.repeatButton)
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
    )
    check(
        "AH stay open: blocker mousedown suppression leaves blocker wheel-free",
        not ui.blocker:IsMouseWheelEnabled()
            and blockerWheelTrueCalls == 0
            and ui.blocker:GetScript("OnMouseWheel") == nil,
        actionHouseWheelFlags() .. "/" .. tostring(ui.blocker:GetScript("OnMouseWheel"))
    )
    ns.Gamepad.repeatButton = "PADDRIGHT"
    ns.Gamepad.repeatElapsed = 0.4
    ns.Gamepad.repeatWait = 0.12
    ns.Gamepad.held = { PADDRIGHT = true }
    local wheelOnBlocker = InputSim.simulateWheel(ui.blocker, 1)
    check(
        "AH stay open: blocker does not swallow wheel while wheel still stops gamepad repeat",
        wheelOnBlocker == false
            and ns.Gamepad.repeatButton == nil
            and next(ns.Gamepad.held) == nil
            and ui.blocker:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(wheelOnBlocker)
            .. "/"
            .. tostring(ns.Gamepad.repeatButton)
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )

    ui:OnCombat(true)
    ui:OnCombat(false)
    checkActionHouseWheelIntact(
        "AH stay open: combat end suppression leaves blocker wheel-free and ActionHouse wheel intact"
    )

    local totalRows = ui.state:GetRowCount()
    ui.state:SetCursor(1)
    ui:Refresh()
    local wheelRow = ui.list.rowFrames[1]
    local rowWheelHandledDown = InputSim.simulateWheel(wheelRow, -1)
    local cursorAfterRowDown = ui.state.cursor
    local rowWheelHandledUp = InputSim.simulateWheel(wheelRow, 1)
    check(
        "AH stay open: wheel over a list row scrolls the main list down/up by 3",
        wheelRow ~= nil
            and totalRows > 1
            and rowWheelHandledDown ~= true
            and rowWheelHandledUp ~= true
            and cursorAfterRowDown == math.min(totalRows, 4)
            and ui.state.cursor == math.max(1, math.min(totalRows, 4) - 3),
        tostring(wheelRow ~= nil)
            .. "/"
            .. tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterRowDown)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local listRefreshCalls = 0
    local originalListRefresh = ui.list.Refresh
    ui.list.Refresh = function(listSelf, ...)
        listRefreshCalls = listRefreshCalls + 1
        return originalListRefresh(listSelf, ...)
    end
    InputSim.simulateWheel(wheelRow, -1)
    local cursorAfterDownWheel = ui.state.cursor
    InputSim.simulateWheel(wheelRow, 1)
    local cursorAfterUpWheel = ui.state.cursor
    ui.list.Refresh = originalListRefresh
    check(
        "AH stay open: simulated wheel moves by 3 per notch and calls List:Refresh",
        totalRows > 1
            and cursorAfterDownWheel == math.min(totalRows, 4)
            and cursorAfterUpWheel == math.max(1, math.min(totalRows, 4) - 3)
            and listRefreshCalls >= 2,
        tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterDownWheel)
            .. "/"
            .. tostring(cursorAfterUpWheel)
            .. "/"
            .. tostring(listRefreshCalls)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local savedScale = ns.Fonts:GetPercent()
    ui:SetTextScale(100)
    ctrlDown = true
    local zoomCursorBefore = ui.state.cursor
    InputSim.simulateWheel(ui.frame, 1)
    local zoomedInScale = ns.Fonts:GetPercent()
    InputSim.simulateWheel(ui.frame, -1)
    local zoomedOutScale = ns.Fonts:GetPercent()
    ctrlDown = false
    ui:SetTextScale(savedScale)
    ui:Refresh()
    check(
        "AH stay open: ctrl+wheel over ActionHouse still adjusts text scale without scrolling",
        zoomedInScale == 100 + ns.Fonts.STEP
            and zoomedOutScale == 100
            and ui.state.cursor == zoomCursorBefore,
        tostring(zoomedInScale)
            .. "/"
            .. tostring(zoomedOutScale)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(zoomCursorBefore)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    local wheelChild = wheelRow and wheelRow.nameBox
    local childWheelHandledDown = InputSim.simulateWheel(wheelChild, -1)
    local cursorAfterChildDown = ui.state.cursor
    local childWheelHandledUp = InputSim.simulateWheel(wheelChild, 1)
    check(
        "AH stay open: wheel over a row child forwards to list scroll once",
        wheelChild ~= nil
            and totalRows > 1
            and childWheelHandledDown ~= true
            and childWheelHandledUp ~= true
            and cursorAfterChildDown == math.min(totalRows, 4)
            and ui.state.cursor == math.max(1, math.min(totalRows, 4) - 3),
        tostring(wheelChild ~= nil)
            .. "/"
            .. tostring(totalRows)
            .. "/"
            .. tostring(cursorAfterChildDown)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    ui.state:SetCursor(1)
    ui:Refresh()
    ui:SetTextScale(100)
    ctrlDown = true
    local rowZoomCursorBefore = ui.state.cursor
    InputSim.simulateWheel(wheelRow, 1)
    local rowZoomedIn = ns.Fonts:GetPercent()
    InputSim.simulateWheel(wheelRow, -1)
    local rowZoomedOut = ns.Fonts:GetPercent()
    ctrlDown = false
    ui:SetTextScale(savedScale)
    ui:Refresh()
    check(
        "AH stay open: ctrl+wheel over a list row zooms text without scrolling",
        rowZoomedIn == 100 + ns.Fonts.STEP
            and rowZoomedOut == 100
            and ui.state.cursor == rowZoomCursorBefore,
        tostring(rowZoomedIn)
            .. "/"
            .. tostring(rowZoomedOut)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(rowZoomCursorBefore)
    )

    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    InputSim.pressEscape()
    check(
        "AH stay open: Esc closes qty prompt with catcher focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.prompt.edit:SetFocus()
    InputSim.fire(ui.prompt.edit, "OnEscapePressed")
    check(
        "AH stay open: Esc closes qty prompt with EditBox focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.prompt.edit:SetFocus()
    InputSim.simulateClick(ui.prompt.edit, "MiddleButton")
    check(
        "AH stay open: middle click on qty prompt EditBox closes prompt without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    InputSim.simulateClick(ui.prompt.frame, "MiddleButton")
    check(
        "AH stay open: middle click on qty prompt closes prompt with catcher focus without closing AH",
        not ui:IsPromptOpen()
            and ui:IsShown()
            and ahFrame:IsShown()
            and ns.Compat:IsAuctionHouseOpen() == true
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )

    ui:ShowBlizzard()
    check(
        "AH stay open: :blizzard restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal
            and ns.Compat.ahOpen == true,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: :blizzard restores Blizzard AH mouse flags")
    ui:ShowBlizzard()
    checkBlizzardMouseRestored("AH stay open: repeated :blizzard leaves Blizzard AH mouse flags restored")

    ns.Market.Available = function()
        return true
    end
    ns.Market.MultiSearch = function()
        return true
    end
    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowAuctionator precondition keeps Blizzard AH open",
        ahFrame:IsShown() and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled("AH stay open: ShowAuctionator precondition disables Blizzard AH mouse")
    check("AH stay open: ShowAuctionator switches", ui:ShowAuctionator() == true)
    check(
        "AH stay open: ShowAuctionator restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: ShowAuctionator restores Blizzard AH mouse flags")

    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    check(
        "AH stay open: ShowAuctionatorSearch precondition keeps Blizzard AH open",
        ahFrame:IsShown() and ahFrame.__hideCount == hidesBeforeShowReal,
        tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseDisabled("AH stay open: ShowAuctionatorSearch precondition disables Blizzard AH mouse")
    check("AH stay open: ShowAuctionatorSearch switches", ui:ShowAuctionatorSearch("copper", true) == true)
    check(
        "AH stay open: ShowAuctionatorSearch restores normal Blizzard UI without hiding its frame",
        ahFrame:IsShown()
            and not ui:IsShown()
            and ahFrame.__hideCount == hidesBeforeShowReal
            and (calls.closeAuctionHouseCount or 0) == closesBeforeShowReal,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeShowReal)
    )
    checkBlizzardMouseRestored("AH stay open: ShowAuctionatorSearch restores Blizzard AH mouse flags")
    ns.Market.Available = oldMarketAvailable
    ns.Market.MultiSearch = oldMarketMultiSearch

    ahFrame.__shown = true
    ns.Compat.ahOpen = true
    ui:ShowReal({ favorites = false })
    checkBlizzardMouseDisabled("AH stay open: CloseAH precondition disables Blizzard AH mouse")
    local hidesBeforeClose = ahFrame.__hideCount
    calls.closeAuctionHouse = nil
    ui:CloseAH()
    check(
        "AH stay open: CloseAH closes the session explicitly without our code hiding Blizzard AH",
        ahFrame:IsShown()
            and not ui:IsShown()
            and calls.closeAuctionHouse == true
            and ahFrame.__hideCount == hidesBeforeClose,
        tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(calls.closeAuctionHouse)
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeClose)
    )
    checkBlizzardMouseRestored("AH stay open: CloseAH restores Blizzard AH mouse flags")

    ui:Hide()
    ahFrame.__shown = true
    ns.Compat.ahOpen = false
    local hidesBeforeEvents = ahFrame.__hideCount
    local closesBeforeEvents = calls.closeAuctionHouseCount or 0
    ns.db.autoShow = true
    check(
        "AH stay open: AUCTION_HOUSE_SHOW event dispatched",
        InputSim.dispatchEvent("AUCTION_HOUSE_SHOW") > 0
    )
    check(
        "AH stay open: AUCTION_HOUSE_SHOW tracks open and auto-shows ActionHouse without hiding Blizzard AH",
        ns.Compat.ahOpen == true
            and ns.Compat:IsAuctionHouseOpen() == true
            and ui:IsShown()
            and not ui.state.demo
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeEvents
            and (calls.closeAuctionHouseCount or 0) == closesBeforeEvents,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
            .. "/"
            .. tostring(ahFrame.__hideCount - hidesBeforeEvents)
    )
    checkBlizzardMouseDisabled("AH stay open: AUCTION_HOUSE_SHOW re-applies Blizzard AH mouse suppression")
    ns.db.autoShow = false
    check(
        "AH stay open: AUCTION_HOUSE_CLOSED event dispatched",
        InputSim.dispatchEvent("AUCTION_HOUSE_CLOSED") > 0
    )
    check(
        "AH stay open: AUCTION_HOUSE_CLOSED tracks closed and hides ActionHouse without touching Blizzard AH",
        ns.Compat.ahOpen == false
            and ns.Compat:IsAuctionHouseOpen() == false
            and not ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == hidesBeforeEvents
            and (calls.closeAuctionHouseCount or 0) == closesBeforeEvents,
        tostring(ns.Compat.ahOpen)
            .. "/"
            .. tostring(ns.Compat:IsAuctionHouseOpen())
            .. "/"
            .. tostring(ui:IsShown())
            .. "/"
            .. tostring(ahFrame:IsShown())
    )
    checkBlizzardMouseRestored("AH stay open: AUCTION_HOUSE_CLOSED restores Blizzard AH mouse flags")
    checkBlizzardMouseRestored("AH stay open: AUCTION_HOUSE_CLOSED leaves Blizzard AH mouse flags restored")
    flushTimers()

    ui.blocker.EnableMouseWheel = originalBlockerEnableMouseWheel
    ns.Gamepad:StopRepeat()
    ui:Hide()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    calls.closeAuctionHouse = oldCloseAuctionHouse
    calls.closeAuctionHouseCount = oldCloseAuctionHouseCount
    flushTimers()
end)()

-- ActionHouse stays permanently above Blizzard's auction house by frame level;
-- suppression is a minimal show-time fallback and never runs on click/refresh.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local ahWidgets = ahFrame.__testWidgets
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()

    local function findRow(dataIndex)
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex == dataIndex then
                return frame
            end
        end
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    ui:Hide()
    flushTimers()

    local suppressCalls = 0
    local originalSuppress = ui.SuppressBlizzardAuctionHouse
    ui.SuppressBlizzardAuctionHouse = function(self, ...)
        suppressCalls = suppressCalls + 1
        return originalSuppress(self, ...)
    end

    local lateChild = CreateFrame("Button", "AuctionHouseLateChild", ahFrame)
    lateChild:EnableMouse(true)
    lateChild:EnableMouseWheel(true)
    lateChild:SetFrameLevel(900)
    ahWidgets.button:SetFrameLevel(600)
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)

    ui:ShowReal({ favorites = false })
    ui:StartPeriodicSync()
    flushTimers()
    check(
        "frame shield: ShowReal runs one minimal best-effort suppression pass",
        suppressCalls == 1 and ahFrame:IsShown(),
        tostring(suppressCalls) .. "/" .. tostring(ahFrame:IsShown())
    )

    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local shieldRow = findRow(1)
    check(
        "frame shield: root is high FULLSCREEN_DIALOG and blocker is root level - 1",
        ui.frame:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.frame:GetFrameLevel() == 1000
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ui.blocker:GetFrameLevel() == 999
            and ui.blocker:GetFrameLevel() == ui.frame:GetFrameLevel() - 1,
        tostring(ui.frame:GetFrameStrata())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameStrata())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    check(
        "frame shield: rows and row children sit above the blocker and realistic Blizzard AH levels",
        shieldRow ~= nil
            and shieldRow:GetFrameLevel() > ui.frame:GetFrameLevel()
            and shieldRow:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and shieldRow:GetFrameLevel() > 900
            and shieldRow.nameBox ~= nil
            and shieldRow.nameBox:GetFrameLevel() > ui.frame:GetFrameLevel()
            and ahFrame:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and ahWidgets.button:GetFrameLevel() < ui.blocker:GetFrameLevel()
            and lateChild:GetFrameLevel() < ui.blocker:GetFrameLevel(),
        tostring(shieldRow and shieldRow:GetFrameLevel())
            .. "/"
            .. tostring(shieldRow and shieldRow.nameBox and shieldRow.nameBox:GetFrameLevel())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(ahWidgets.button:GetFrameLevel())
            .. "/"
            .. tostring(lateChild:GetFrameLevel())
    )
    local hitRow = InputSim.hitTest({ ahFrame, ui.blocker, ui.frame })
    check(
        "frame shield: ActionHouse row is topmost over a high realistic Blizzard AH child",
        hitRow == shieldRow and hitRow ~= ui.blocker and hitRow ~= ahFrame,
        tostring(hitRow == shieldRow) .. "/" .. tostring(hitRow and hitRow.__name)
    )
    local hitOutside = InputSim.hitTest({ ahFrame, ui.blocker })
    check(
        "frame shield: blocker swallows outside clicks above Blizzard AH",
        hitOutside == ui.blocker,
        tostring(hitOutside and hitOutside.__name)
    )

    -- Re-enable Blizzard widgets; refresh and mouse paths must not walk or
    -- mutate Blizzard's widget tree. The frame-level shield still wins.
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)
    ahWidgets.button:SetFrameLevel(600)
    lateChild:EnableMouse(true)
    lateChild:EnableMouseWheel(true)
    lateChild:SetFrameLevel(900)
    local blizzardSetterCalls = 0
    local originalButtonEnableMouse = ahWidgets.button.EnableMouse
    local originalButtonEnableWheel = ahWidgets.button.EnableMouseWheel
    local originalButtonSetLevel = ahWidgets.button.SetFrameLevel
    local function countSetter(original)
        return function(widget, ...)
            blizzardSetterCalls = blizzardSetterCalls + 1
            return original(widget, ...)
        end
    end
    ahWidgets.button.EnableMouse = countSetter(originalButtonEnableMouse)
    ahWidgets.button.EnableMouseWheel = countSetter(originalButtonEnableWheel)
    ahWidgets.button.SetFrameLevel = countSetter(originalButtonSetLevel)
    suppressCalls = 0

    ui:Refresh()
    check(
        "no click-path suppression: Refresh never walks or mutates Blizzard AH widgets",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:GetFrameLevel() == 600,
        tostring(suppressCalls) .. "/" .. tostring(blizzardSetterCalls) .. "/" .. tostring(ahWidgets.button:GetFrameLevel())
    )

    ui.state:StopVisual()
    ui.state:SetCursor(1)
    ui:Refresh()
    local clickRow = findRow(2)
    local clickIndex = clickRow and clickRow.dataIndex
    InputSim.simulateClick(clickRow, "LeftButton")
    check(
        "no click-path suppression: row OnMouseDown selects and never walks Blizzard AH",
        clickRow ~= nil
            and clickIndex ~= nil
            and ui.state.cursor == clickIndex
            and suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:GetFrameLevel() == 600,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(clickIndex)
    )

    InputSim.simulateClick(ui.blocker, "LeftButton")
    InputSim.fire(ui.catcher, "OnEditFocusGained")
    check(
        "no click-path suppression: blocker and focus handlers never walk Blizzard AH",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and lateChild:IsMouseEnabled()
            and lateChild:GetFrameLevel() == 900,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(lateChild:IsMouseEnabled())
    )

    advanceTime(0.5)
    for _ = 1, 6 do
        flushTimers()
    end
    InputSim.dispatchEvent("AUCTION_ITEM_LIST_UPDATE")
    check(
        "no periodic suppression: ticks and AH events never walk or mutate Blizzard AH widgets",
        suppressCalls == 0
            and blizzardSetterCalls == 0
            and ahWidgets.button:IsMouseEnabled()
            and lateChild:IsMouseEnabled()
            and lateChild:GetFrameLevel() == 900,
        tostring(suppressCalls)
            .. "/"
            .. tostring(blizzardSetterCalls)
            .. "/"
            .. tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(lateChild:IsMouseEnabled())
    )

    ahWidgets.button.EnableMouse = originalButtonEnableMouse
    ahWidgets.button.EnableMouseWheel = originalButtonEnableWheel
    ahWidgets.button.SetFrameLevel = originalButtonSetLevel

    -- StaticPopup/confirm interactions remain above the blocker and reachable.
    if ui.confirm:IsShown() then
        ui.confirm:Close()
    end
    local confirmCancelled = 0
    ui:OpenConfirm("Reachability test", function() end, function()
        confirmCancelled = confirmCancelled + 1
    end)
    flushTimers()
    local hitConfirm = InputSim.hitTest({ ui.blocker, ui.frame })
    check(
        "frame shield: ActionHouse Confirm frame and buttons sit above blocker and hit test reaches them",
        ui.confirm:IsShown()
            and ui.confirm.frame:GetFrameLevel() > ui.frame:GetFrameLevel()
            and ui.confirm.frame:GetFrameLevel() > ui.blocker:GetFrameLevel()
            and (hitConfirm == ui.confirm.confirmButton or hitConfirm == ui.confirm.cancelButton)
            and hitConfirm ~= ui.blocker,
        tostring(ui.confirm.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
            .. "/"
            .. tostring(hitConfirm and (hitConfirm == ui.confirm.confirmButton and "confirm" or "cancel"))
    )
    InputSim.simulateClick(ui.confirm.cancelButton, "LeftButton")
    check(
        "frame shield: clicking Confirm cancel remains reachable above blocker",
        not ui.confirm:IsShown() and confirmCancelled == 1,
        tostring(ui.confirm:IsShown()) .. "/" .. tostring(confirmCancelled)
    )

    if ns.ProtectedActions.HasBuyoutPrompt and ns.ProtectedActions:HasBuyoutPrompt() then
        ns.ProtectedActions:ClearBuyout()
    end
    local buyoutShown = ns.ProtectedActions:ShowBuyoutPrompt(999001, 4321, {}, "NORMAL")
    local buyoutPopup = __securePopups.BUYOUT_AUCTION
    check(
        "frame shield: Blizzard StaticPopup buyout dialog stays above ActionHouse and its blocker",
        buyoutShown
            and buyoutPopup ~= nil
            and buyoutPopup.__strata == "FULLSCREEN_DIALOG"
            and buyoutPopup.__level > ui.frame:GetFrameLevel()
            and buyoutPopup.__level > ui.blocker:GetFrameLevel(),
        tostring(buyoutShown)
            .. "/"
            .. tostring(buyoutPopup and buyoutPopup.__strata)
            .. "/"
            .. tostring(buyoutPopup and buyoutPopup.__level)
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    ns.Keymap:OnKey("n", "N")
    flushTimers()
    check(
        "frame shield: StaticPopup buyout dialog cancels cleanly from key handling",
        not ns.ProtectedActions:HasBuyoutPrompt() and __securePopups.BUYOUT_AUCTION == nil,
        tostring(ns.ProtectedActions:HasBuyoutPrompt())
    )

    for index = #ahFrame.__children, 1, -1 do
        if ahFrame.__children[index] == lateChild then
            table.remove(ahFrame.__children, index)
        end
    end
    ui.SuppressBlizzardAuctionHouse = originalSuppress
    ui:Hide()
    flushTimers()
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()

-- Live Sell tab row clicks select the row and open the posting form.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local ahWidgets = ahFrame.__testWidgets
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    if ui:IsShown() then
        ui:Hide()
    end
    flushTimers()
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui:ShowReal({ favorites = false })
    ui:StartPeriodicSync()
    flushTimers()
    ui:SetTab("sell")
    flushTimers()
    check(
        "sell click: live sell tab has bag rows",
        ui.state.tab == "sell" and not ui.state.demo and ui.state:GetRowCount() >= 2,
        tostring(ui.state.tab) .. "/" .. tostring(ui.state:GetRowCount())
    )
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local firstRow, secondRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            if frame.dataIndex == 1 then
                firstRow = frame
            elseif frame.dataIndex == 2 then
                secondRow = frame
            end
        end
    end
    check(
        "sell click: sell rows are rendered and mouse-enabled",
        firstRow ~= nil
            and secondRow ~= nil
            and firstRow:IsMouseEnabled()
            and secondRow:IsMouseEnabled(),
        tostring(firstRow ~= nil) .. "/" .. tostring(secondRow ~= nil)
    )
    local secondData = ui.state.rows[2]
    InputSim.simulatePointer(firstRow)
    InputSim.simulateClick(secondRow, "LeftButton")
    check(
        "sell click: left-click selects the clicked sell row",
        ui.state.cursor == 2
            and secondRow.dataIndex == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == secondData
            and type(ui.detailText) == "string",
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode)
    )
    local nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    check("sell click: commodity name overlay is rendered", nameBoxRow ~= nil)
    if nameBoxRow then
        ui.state:SetCursor(1)
        ui:Refresh()
        InputSim.simulateClick(nameBoxRow.nameBox, "LeftButton")
        check(
            "sell click: left-click on commodity name overlay selects its row",
            ui.state.cursor == nameBoxRow.dataIndex and ui.state.mode == "NORMAL",
            tostring(ui.state.cursor) .. "/" .. tostring(nameBoxRow.dataIndex)
        )
    end
    local firstData = ui.state.rows[1]
    InputSim.simulatePointer(secondRow)
    InputSim.simulateClick(firstRow, "RightButton")
    local form = ns.Sell:GetForm()
    check(
        "sell click: right-click opens the sell form for the clicked row",
        ui.sellForm:IsShown()
            and ui.state.mode == "SELLFORM"
            and ui.state.cursor == 1
            and form ~= nil
            and form.row == firstData,
        tostring(ui.sellForm:IsShown())
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(form ~= nil)
    )
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui.state.mode = "NORMAL"
    ui:SetTab("sell")
    flushTimers()
    ahWidgets.button:EnableMouse(true)
    ahWidgets.button:EnableMouseWheel(true)
    advanceTime(0.5)
    for _ = 1, 3 do
        flushTimers()
    end
    check(
        "sell click: periodic sync no longer walks Blizzard AH widgets and frame shielding stays above",
        ahWidgets.button:IsMouseEnabled()
            and ahWidgets.button:IsMouseWheelEnabled()
            and ui.frame:GetFrameLevel() == 1000
            and ui.blocker:GetFrameLevel() == ui.frame:GetFrameLevel() - 1
            and ui.blocker:GetFrameStrata() == "FULLSCREEN_DIALOG"
            and ahWidgets.button:GetFrameLevel() < ui.blocker:GetFrameLevel(),
        tostring(ahWidgets.button:IsMouseEnabled())
            .. "/"
            .. tostring(ahWidgets.button:IsMouseWheelEnabled())
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(ui.blocker:GetFrameLevel())
    )
    ui:Hide()
    flushTimers()
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
end)()

-- Mouse buttons stay consistent across main-list rows and their children:
-- left selects immediately, right drills/opens context, and middle goes back
-- once even when GetMouseFocus is unavailable, without any click-path Blizzard
-- tree walk or suppression.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local ahWidgets = ahFrame.__testWidgets
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()

    local function findRow(dataIndex)
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex == dataIndex then
                return frame
            end
        end
    end
    local function findFirstRow()
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex then
                return frame
            end
        end
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    if ui:IsShown() then
        ui:Hide()
    end
    flushTimers()
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui:ShowReal({ favorites = false })
    ui:StartPeriodicSync()
    flushTimers()
    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui:Refresh()

    -- Buy tab: left click selects immediately without leaving drag state.
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local buyRow2 = findRow(2)
    local buyRow2Data = buyRow2 and ui.state.rows[buyRow2.dataIndex]
    InputSim.simulateClick(buyRow2, "LeftButton")
    check(
        "mouse consistency: left-click selects a live buy row immediately with no drag left",
        buyRow2 ~= nil
            and buyRow2Data ~= nil
            and ui.state.cursor == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == buyRow2Data
            and ui.list.mouseDrag == nil
            and ui.list.frame:GetScript("OnUpdate") == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )

    -- Buy tab: right click drills into the detail view for the clicked row.
    local buyRow1 = findRow(1)
    local buyRow1Data = buyRow1 and ui.state.rows[buyRow1.dataIndex]
    InputSim.simulateClick(buyRow1, "RightButton")
    check(
        "mouse consistency: right-click on a live buy row drills into item detail",
        buyRow1 ~= nil
            and buyRow1Data ~= nil
            and ns.Auction.mode == "detail"
            and ns.Auction.detail ~= nil
            and ns.Auction.detail.itemID == buyRow1Data.itemKey.itemID,
        tostring(ns.Auction.mode) .. "/" .. tostring(ns.Auction.detail and ns.Auction.detail.itemID)
    )

    -- Use commodity detail rows so the row nameBox overlay is rendered.
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    flushTimers()
    ui:Refresh()

    -- Middle click over a detail row and over its nameBox child each triggers
    -- Backspace/back exactly once (no hover gating, no hook double-fire).
    local originalOnKey = ns.Keymap.OnKey
    local originalGetMouseFocus = rawget(_G, "GetMouseFocus")
    rawset(_G, "GetMouseFocus", function()
        return nil
    end)
    local middleBackCount = 0
    ns.Keymap.OnKey = function(keymap, token, raw, isRepeat)
        if token == "Backspace" and raw == "MIDDLE" then
            middleBackCount = middleBackCount + 1
        end
        return originalOnKey(keymap, token, raw, isRepeat)
    end
    local detailRow, nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            detailRow = detailRow or frame
            if frame.nameBox and frame.nameBox:IsShown() then
                nameBoxRow = frame
            end
        end
    end
    check(
        "mouse consistency: detail row child nameBox is click-transparent",
        nameBoxRow ~= nil and not nameBoxRow.nameBox:IsMouseEnabled() and detailRow ~= nil,
        tostring(nameBoxRow ~= nil) .. "/" .. tostring(nameBoxRow and nameBoxRow.nameBox:IsMouseEnabled())
    )
    middleBackCount = 0
    InputSim.simulateClick(detailRow, "MiddleButton")
    check(
        "mouse consistency: middle-click over a row goes back exactly once with GetMouseFocus nil",
        middleBackCount == 1 and ns.Auction.mode == "browse",
        tostring(middleBackCount) .. "/" .. tostring(ns.Auction.mode)
    )

    -- Re-enter detail and middle-click on the row child nameBox.
    local rowAgain = findRow(1)
    InputSim.simulateClick(rowAgain, "RightButton")
    ns.Auction:OnEvent("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
    flushTimers()
    ui:Refresh()
    nameBoxRow = nil
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    middleBackCount = 0
    InputSim.simulateClick(nameBoxRow and nameBoxRow.nameBox, 3)
    check(
        "mouse consistency: middle-click over a row child nameBox goes back exactly once with GetMouseFocus nil",
        nameBoxRow ~= nil
            and nameBoxRow.nameBox ~= nil
            and middleBackCount == 1
            and ns.Auction.mode == "browse",
        tostring(nameBoxRow ~= nil)
            .. "/"
            .. tostring(middleBackCount)
            .. "/"
            .. tostring(ns.Auction.mode)
    )

    -- Both a BindKeyFocus hook and Prompt's direct OnMouseUp middle handler
    -- exist; closing must happen exactly once.
    local originalPromptClose = ui.prompt.Close
    local promptCloseCount = 0
    ui.prompt.Close = function(promptSelf, ...)
        promptCloseCount = promptCloseCount + 1
        return originalPromptClose(promptSelf, ...)
    end
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    ui.catcher:SetFocus()
    middleBackCount = 0
    promptCloseCount = 0
    InputSim.simulateClick(ui.prompt.frame, "MiddleButton")
    check(
        "mouse consistency: middle-click prompt frame closes once despite hook and direct handler",
        not ui:IsPromptOpen()
            and promptCloseCount == 1
            and middleBackCount == 1
            and keyboardFocus == ui.catcher,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(promptCloseCount)
            .. "/"
            .. tostring(middleBackCount)
            .. "/"
            .. tostring(keyboardFocus == ui.catcher)
    )
    ui.prompt.Close = originalPromptClose
    ns.Keymap.OnKey = originalOnKey
    rawset(_G, "GetMouseFocus", originalGetMouseFocus)

    -- Sell tab: left click selects, right click opens the posting form.
    ui:SetTab("sell")
    flushTimers()
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local sellRow1 = findRow(1)
    local sellRow2 = findRow(2)
    local sellRow2Data = sellRow2 and ui.state.rows[sellRow2.dataIndex]
    InputSim.simulateClick(sellRow2, "LeftButton")
    check(
        "mouse consistency: left-click selects a live sell row immediately with no drag left",
        sellRow2 ~= nil
            and sellRow2Data ~= nil
            and ui.state.cursor == 2
            and ui.state.mode == "NORMAL"
            and ui.state:GetSelected() == sellRow2Data
            and ui.list.mouseDrag == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )
    local sellRow1Data = sellRow1 and ui.state.rows[sellRow1.dataIndex]
    InputSim.simulateClick(sellRow1, "RightButton")
    local sellFormData = ns.Sell:GetForm()
    check(
        "mouse consistency: right-click on a live sell row opens its posting form",
        ui.sellForm:IsShown()
            and ui.state.mode == "SELLFORM"
            and ui.state.cursor == 1
            and sellRow1Data ~= nil
            and sellFormData ~= nil
            and sellFormData.row == sellRow1Data,
        tostring(ui.sellForm:IsShown())
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(sellFormData ~= nil)
    )
    if ui.sellForm:IsShown() then
        ui.sellForm:Hide()
    end
    if ns.Sell.form then
        ns.Sell:CloseForm()
    end
    ui.state.mode = "NORMAL"
    ui:SetTab("buy")
    ui:SetSearch("copper")
    InputSim.dispatchEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    flushTimers()
    ui:Refresh()

    check(
        "mouse consistency: click-time cached suppression helper is gone (no click-path suppression)",
        ui.SuppressBlizzardAuctionHouseNow == nil and ui.RequestBlizzardSuppression == nil,
        tostring(ui.SuppressBlizzardAuctionHouseNow) .. "/" .. tostring(ui.RequestBlizzardSuppression)
    )

    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()

-- Esc never closes ActionHouse; only q/Q and the :q (or /q) command quit.
-- Every state backs out at most the topmost prompt/panel and keeps focus.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local catcher = ui.catcher
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    ahFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    ahFrame:SetFrameLevel(100)
    if ns.Tutorial then
        ns.Tutorial:Reset()
        ns.db.tutorial.promptSeen = true
    end
    ui:Hide()
    flushTimers()
    ui:ShowReal({ favorites = false })
    flushTimers()

    local counts = { closeAH = 0, hide = 0, requestClose = 0, directEscClose = 0 }
    local originalCloseAH = ui.CloseAH
    local originalHide = ui.Hide
    local originalRequestClose = ui.RequestClose
    local counting = true
    ui.CloseAH = function(self, ...)
        if counting then
            counts.closeAH = counts.closeAH + 1
        end
        return originalCloseAH(self, ...)
    end
    ui.Hide = function(self, ...)
        if counting then
            counts.hide = counts.hide + 1
        end
        return originalHide(self, ...)
    end
    ui.RequestClose = function(self, ...)
        if counting then
            counts.requestClose = counts.requestClose + 1
        end
        return originalRequestClose(self, ...)
    end
    local baseAhHide = ahFrame.__hideCount
    local baseAhClose = calls.closeAuctionHouseCount or 0

    local function openNoClose(label, extra)
        flushTimers()
        check(
            label,
            ui:IsShown()
                and ahFrame:IsShown()
                and ns.Compat:IsAuctionHouseOpen() == true
                and ahFrame.__hideCount == baseAhHide
                and (calls.closeAuctionHouseCount or 0) == baseAhClose
                and counts.closeAH == 0
                and counts.hide == 0
                and counts.requestClose == 0
                and keyboardFocus == catcher
                and catcher.__propagateKeyboardInput == false
                and (extra == nil or extra),
            tostring(ui:IsShown())
                .. "/"
                .. tostring(ahFrame:IsShown())
                .. "/"
                .. tostring(counts.closeAH)
                .. "/"
                .. tostring(counts.hide)
                .. "/"
                .. tostring(counts.requestClose)
                .. "/"
                .. tostring(keyboardFocus == catcher)
                .. "/"
                .. tostring(catcher.__propagateKeyboardInput)
        )
    end

    -- Normal browsing: Esc does nothing when there is nothing to back out of.
    ui:SetMessage("Esc normal no-op probe")
    local normalCursor = ui.state.cursor
    InputSim.pressEscape()
    check(
        "Esc normal browsing is a no-op and keeps ActionHouse open",
        ui:IsShown()
            and ui.messageText == "Esc normal no-op probe"
            and ui.state.cursor == normalCursor
            and catcher.__propagateKeyboardInput == false,
        tostring(ui.messageText) .. "/" .. tostring(ui.state.cursor)
    )
    openNoClose("Esc normal browsing never closes or hides ActionHouse")

    -- Pending keys/visual are backed out without closing the window.
    InputSim.pressKey("g")
    InputSim.pressEscape()
    check("Esc clears pending key sequence", ui.state.pending == "")
    openNoClose("Esc backing out pending keys keeps ActionHouse open")
    InputSim.pressKey("v")
    InputSim.pressEscape()
    check("Esc leaves visual mode", ui.state.mode == "NORMAL" and ui.state.visualAnchor == nil)
    openNoClose("Esc backing out visual mode keeps ActionHouse open")

    -- Quantity prompt via focused EditBox (real in-game path).
    ui.prompt:Open("qty", "1", "qty", function() end)
    flushTimers()
    local promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    local qtyEditConsumed = promptEdit.__propagateKeyboardInputCalls[1] == false
        and promptEdit.__propagateKeyboardInput == false
    check(
        "Esc in qty prompt EditBox closes prompt, consumes key, focuses catcher, keeps AH open",
        not ui:IsPromptOpen()
            and qtyEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false
            and ui:IsShown()
            and ahFrame:IsShown()
            and ahFrame.__hideCount == baseAhHide
            and (calls.closeAuctionHouseCount or 0) == baseAhClose,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(qtyEditConsumed)
            .. "/"
            .. tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc in qty prompt EditBox never closes AH")
    check(
        "qty prompt EditBox restores propagation after the Esc event, catcher stays consuming",
        promptEdit.__propagateKeyboardInput == true
            and catcher.__propagateKeyboardInput == false
            and keyboardFocus == catcher,
        tostring(promptEdit.__propagateKeyboardInput)
            .. "/"
            .. tostring(catcher.__propagateKeyboardInput)
    )

    -- Quantity prompt via catcher key path (Keymap IsPromptOpen branch).
    ui.prompt:Open("qty", "2", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    catcher:SetPropagateKeyboardInput(false)
    InputSim.pressEscape()
    check("Esc closes qty prompt with catcher focus", not ui:IsPromptOpen())
    openNoClose("Esc qty prompt through key catcher keeps AH open")

    -- Search and command prompts.
    ui:OpenSearch()
    flushTimers()
    promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    check(
        "Esc in search prompt consumes and closes only the prompt",
        not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInputCalls[1] == false
            and promptEdit.__propagateKeyboardInput == false
            and keyboardFocus == catcher
    )
    openNoClose("Esc search prompt keeps AH open")
    ui:OpenCommand()
    flushTimers()
    promptEdit = ui.prompt.edit
    promptEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(promptEdit, "OnEscapePressed")
    check(
        "Esc in command prompt consumes and closes only the prompt",
        not ui:IsPromptOpen()
            and promptEdit.__propagateKeyboardInputCalls[1] == false
            and promptEdit.__propagateKeyboardInput == false
            and keyboardFocus == catcher
    )
    openNoClose("Esc command prompt keeps AH open")

    -- Buy quantity prompt: double Backspace within the window closes only the
    -- prompt; a single or slow Backspace keeps it open for normal editing.
    local qtyEdit = ui.prompt.edit
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt single Backspace in EditBox keeps prompt open and focused",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit and ui:IsShown() and ahFrame:IsShown(),
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    advanceTime(0.2)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt double Backspace in EditBox closes prompt and restores catcher focus",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("double Backspace in qty prompt EditBox keeps AH open")

    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(1)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt slow second Backspace in EditBox keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    advanceTime(0.1)
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt Backspace after timeout starts a fresh double-tap window",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("qty prompt slow Backspace reset keeps AH open")

    ui.prompt:Open("qty", "7", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    catcher:SetPropagateKeyboardInput(false)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt single Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    advanceTime(0.2)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt double Backspace through catcher closes prompt",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("double Backspace through catcher keeps AH open")

    ui.prompt:Open("qty", "7", "qty", function() end)
    flushTimers()
    catcher:SetFocus()
    InputSim.pressKey("BACKSPACE")
    advanceTime(1)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt slow second Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui.prompt:Open("qty", "9", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    catcher:SetFocus()
    advanceTime(0.1)
    InputSim.pressKey("BACKSPACE")
    check(
        "qty prompt double Backspace is shared across EditBox and catcher focus",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("mixed-focus double Backspace keeps AH open")

    -- Real client fallback: EditBox OnKeyDown is not delivered for Backspace,
    -- but each deletion still fires OnTextChanged(userInput=true).
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt single OnTextChanged deletion keeps prompt open and shows hint",
        ui:IsPromptOpen()
            and keyboardFocus == qtyEdit
            and ui.messageText == "Press Backspace again to cancel quantity.",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit) .. "/" .. tostring(ui.messageText)
    )
    advanceTime(0.2)
    qtyEdit:SetText("")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt double OnTextChanged deletion closes prompt and clears hint",
        not ui:IsPromptOpen()
            and keyboardFocus == catcher
            and ui.messageText == "",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher) .. "/" .. tostring(ui.messageText)
    )
    openNoClose("double OnTextChanged deletion keeps AH open")

    -- One physical keypress delivering both OnKeyDown and OnTextChanged must
    -- count once, not as an instant double press.
    ui.prompt:Open("qty", "12", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt keydown plus text change for one press counts once",
        ui:IsPromptOpen()
            and keyboardFocus == qtyEdit
            and qtyEdit:GetText() == "1"
            and ui.messageText == "Press Backspace again to cancel quantity.",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit) .. "/" .. tostring(ui.messageText)
    )
    advanceTime(0.2)
    qtyEdit:SetText("")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt second press after keydown dedupe still closes prompt",
        not ui:IsPromptOpen() and keyboardFocus == catcher,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == catcher)
    )
    openNoClose("keydown plus text change single press keeps AH open")

    -- Single Backspace still edits the quantity text normally.
    local qtySubmitted = nil
    ui.prompt:Open("qty", "12", "qty", function(text)
        qtySubmitted = text
    end)
    flushTimers()
    qtyEdit:SetFocus()
    qtyEdit:SetText("1")
    InputSim.fire(qtyEdit, "OnTextChanged", true)
    check(
        "qty prompt single deletion edits text and keeps prompt open",
        ui:IsPromptOpen() and qtyEdit:GetText() == "1" and qtySubmitted == nil,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(qtyEdit:GetText())
    )
    advanceTime(1)
    InputSim.fire(qtyEdit, "OnEnterPressed")
    flushTimers()
    check(
        "qty prompt submitting clears the double-Backspace hint",
        not ui:IsPromptOpen() and qtySubmitted == "1" and ui.messageText == "",
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(qtySubmitted) .. "/" .. tostring(ui.messageText)
    )

    ui.prompt:Open("qty", "3", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    ui.prompt:Close(true)
    flushTimers()
    ui.prompt:Open("qty", "4", "qty", function() end)
    flushTimers()
    qtyEdit:SetFocus()
    InputSim.fire(qtyEdit, "OnKeyDown", "BACKSPACE")
    check(
        "qty prompt Backspace double-tap state resets when prompt reopens",
        ui:IsPromptOpen() and keyboardFocus == qtyEdit,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(keyboardFocus == qtyEdit)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui:OpenSearch()
    flushTimers()
    local searchEdit = ui.prompt.edit
    searchEdit:SetText("copper")
    searchEdit:SetFocus()
    InputSim.fire(searchEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(0.1)
    InputSim.fire(searchEdit, "OnKeyDown", "BACKSPACE")
    check(
        "search prompt double Backspace in EditBox keeps prompt open and unaffected",
        ui:IsPromptOpen()
            and keyboardFocus == searchEdit
            and searchEdit:GetText() == "copper"
            and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(keyboardFocus == searchEdit)
            .. "/"
            .. tostring(ui.prompt.qtyBackspaceAt)
    )
    catcher:SetFocus()
    InputSim.pressKey("BACKSPACE")
    advanceTime(0.1)
    InputSim.pressKey("BACKSPACE")
    check(
        "search prompt double Backspace through catcher keeps prompt open",
        ui:IsPromptOpen() and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen()) .. "/" .. tostring(ui.prompt.qtyBackspaceAt)
    )
    ui.prompt:Close(true)
    flushTimers()

    ui:OpenCommand()
    flushTimers()
    local commandEdit = ui.prompt.edit
    commandEdit:SetFocus()
    InputSim.fire(commandEdit, "OnKeyDown", "BACKSPACE")
    advanceTime(0.1)
    InputSim.fire(commandEdit, "OnKeyDown", "BACKSPACE")
    check(
        "command prompt double Backspace keeps prompt open and unaffected",
        ui:IsPromptOpen() and keyboardFocus == commandEdit and ui.prompt.qtyBackspaceAt == nil,
        tostring(ui:IsPromptOpen())
            .. "/"
            .. tostring(keyboardFocus == commandEdit)
            .. "/"
            .. tostring(ui.prompt.qtyBackspaceAt)
    )
    ui.prompt:Close(true)
    flushTimers()

    -- Filters panel and filter numeric editor.
    ui:SetTab("buy")
    ui:OpenFilters()
    flushTimers()
    check("Esc test: filters panel open", ui.filtersPanel:IsShown() and ui.state.mode == "FILTERS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Filters panel without closing AH",
        not ui.filtersPanel:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:OpenFilters()
    flushTimers()
    local filtersPanel = ui.filtersPanel
    filtersPanel.cursor = 1
    filtersPanel:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("Esc test: filter editor open", filtersPanel:IsEditingText())
    local filtersEdit = filtersPanel.editorBox
    filtersEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(filtersEdit, "OnEscapePressed")
    local filtersEditConsumed = filtersEdit.__propagateKeyboardInputCalls[1] == false
        and filtersEdit.__propagateKeyboardInput == false
    check(
        "Esc in filter editor cancels only the edit, consumes key, focuses catcher, keeps Filters open",
        not filtersPanel:IsEditingText()
            and filtersPanel:IsShown()
            and filtersEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false,
        tostring(filtersPanel:IsEditingText())
            .. "/"
            .. tostring(filtersPanel:IsShown())
            .. "/"
            .. tostring(filtersEditConsumed)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc filter editor never closes AH")
    InputSim.pressEscape()
    openNoClose(
        "Esc after filter editor back-out closes only the Filters panel",
        not filtersPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Settings panel and settings numeric editor.
    ui:OpenSettings("actionhouse")
    flushTimers()
    local settingsPanel = ui.settingsPanel
    local corePage = settingsPanel.settingsPages.actionhouse
    check("Esc test: settings panel open", settingsPanel:IsShown() and ui.state.mode == "SETTINGS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Settings panel without closing AH",
        not settingsPanel:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:OpenSettings("actionhouse")
    flushTimers()
    local scrolloffIndex
    for index, item in ipairs(corePage.items) do
        if type(item.definition) == "table" and item.definition.id == "scrolloff" then
            scrolloffIndex = index
            break
        end
    end
    corePage.cursor = scrolloffIndex
    corePage:Render()
    InputSim.pressKey("Enter")
    flushTimers()
    check("Esc test: settings editor open", corePage:IsEditingText())
    local settingsEdit = corePage.editorBox
    settingsEdit.__propagateKeyboardInputCalls = {}
    InputSim.fire(settingsEdit, "OnEscapePressed")
    local settingsEditConsumed = settingsEdit.__propagateKeyboardInputCalls[1] == false
        and settingsEdit.__propagateKeyboardInput == false
    check(
        "Esc in settings editor cancels only the edit, consumes key, focuses catcher, keeps Settings open",
        not corePage:IsEditingText()
            and settingsPanel:IsShown()
            and settingsEditConsumed
            and keyboardFocus == catcher
            and catcher.__propagateKeyboardInput == false,
        tostring(corePage:IsEditingText())
            .. "/"
            .. tostring(settingsPanel:IsShown())
            .. "/"
            .. tostring(settingsEditConsumed)
            .. "/"
            .. tostring(keyboardFocus == catcher)
    )
    openNoClose("Esc settings editor never closes AH")
    InputSim.pressEscape()
    openNoClose(
        "Esc after settings editor back-out closes only the Settings panel",
        not settingsPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Plugins panel.
    ui:OpenPlugins()
    flushTimers()
    check("Esc test: plugins panel open", ui.pluginsPanel:IsShown() and ui.state.mode == "PLUGINS")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes Plugins panel without closing AH",
        not ui.pluginsPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Sell form.
    ui:SetTab("sell")
    ui.state:SetCursor(1)
    ui:Refresh()
    ui:PrimaryAction("post")
    flushTimers()
    check(
        "Esc test: sell form open",
        ui.sellForm:IsShown() and ui.state.mode == "SELLFORM",
        tostring(ui.sellForm:IsShown()) .. "/" .. tostring(ui.state.mode)
    )
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the Sell form and keeps AH open",
        not ui.sellForm:IsShown() and ui.state.mode == "NORMAL"
    )
    ui:SetTab("buy")

    -- Help.
    ui:ShowHelp()
    flushTimers()
    check("Esc test: help open", ui.help:IsShown() and ui.state.mode == "HELP")
    InputSim.pressEscape()
    openNoClose("Esc closes only Help and keeps AH open", not ui.help:IsShown() and ui.state.mode == "NORMAL")

    -- Confirmation dialog.
    local confirmCancelled = 0
    ui:OpenConfirm("Esc confirm test", function() end, function()
        confirmCancelled = confirmCancelled + 1
    end)
    flushTimers()
    InputSim.pressEscape()
    openNoClose(
        "Esc cancels confirmation without closing AH",
        not ui.confirm:IsShown() and confirmCancelled == 1 and ui.state.mode == "NORMAL"
    )

    -- Theme picker.
    local savedTheme = ns.Theme:Name()
    local savedDbTheme = ns.db.theme
    ui:OpenThemePicker()
    flushTimers()
    check("Esc test: theme picker open", ui.themePicker:IsShown() and ui.state.mode == "THEME")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the theme picker and keeps AH open",
        not ui.themePicker:IsShown() and ui.state.mode == "NORMAL"
    )
    ns.Theme:Set(savedTheme, false, false)
    ns.db.theme = savedDbTheme

    -- History panel.
    ui:OpenHistory(2770)
    flushTimers()
    check(
        "Esc test: history panel open",
        ui.historyPanel:IsShown() and ui.state.mode == "HISTORY",
        tostring(ui.historyPanel:IsShown()) .. "/" .. tostring(ui.state.mode)
    )
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only History and keeps AH open",
        not ui.historyPanel:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Board (targets/kits).
    ui:OpenBoard("targets", { refresh = false })
    flushTimers()
    check("Esc test: board open", ui.board:IsShown() and ui.state.mode == "BOARD")
    InputSim.pressEscape()
    openNoClose(
        "Esc closes only the Board and keeps AH open",
        not ui.board:IsShown() and ui.state.mode == "NORMAL"
    )

    -- Tutorial hub opened over live ActionHouse.
    if ns.Tutorial then
        ns.Tutorial:Reset()
        ns.db.tutorial.promptSeen = true
        ns.Tutorial:OpenHub()
        flushTimers()
        check(
            "Esc test: tutorial hub open",
            ui.tutorialPanel:IsHubShown() and ui.state.mode == "TUTORIAL"
        )
        InputSim.pressEscape()
        openNoClose(
            "Esc closes only the tutorial hub and keeps AH open",
            not ui.tutorialPanel:IsHubShown() and ui.state.mode == "NORMAL"
        )
    end

    -- Protected Blizzard popup flow.
    ns.ProtectedActions:ShowCancelPrompt(424242, {})
    flushTimers()
    check("Esc test: protected popup open", ns.ProtectedActions:HasCancelPrompt())
    InputSim.pressEscape()
    flushTimers()
    openNoClose(
        "Esc cancels protected popup without closing AH",
        not ns.ProtectedActions:HasCancelPrompt() and ui.state.mode == "NORMAL"
    )

    -- q, Q, :q and /q still close the auction house explicitly.
    counting = false
    ui.CloseAH = originalCloseAH
    ui.Hide = originalHide
    ui.RequestClose = originalRequestClose

    local function reopenLive()
        ns.Compat.ahOpen = true
        ahFrame.__shown = true
        ui:ShowReal({ favorites = false })
        flushTimers()
    end

    local closeBeforeQ = calls.closeAuctionHouseCount or 0
    InputSim.pressKey("q")
    flushTimers()
    check(
        "q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeQ)
    )

    reopenLive()
    local closeBeforeUpperQ = calls.closeAuctionHouseCount or 0
    InputSim.pressKey("Q")
    flushTimers()
    check(
        "Q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeUpperQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeUpperQ)
    )

    reopenLive()
    local closeBeforeCommandQ = calls.closeAuctionHouseCount or 0
    ui:OpenCommand()
    flushTimers()
    ui.prompt.edit:SetText("q")
    ui.prompt:Submit()
    flushTimers()
    check(
        ":q closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeCommandQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeCommandQ)
    )

    reopenLive()
    local closeBeforeSlashQ = calls.closeAuctionHouseCount or 0
    ns.Commands:Run("/q")
    flushTimers()
    check(
        "/q command spelling closes ActionHouse and the auction house",
        not ui:IsShown() and (calls.closeAuctionHouseCount or 0) == closeBeforeSlashQ + 1,
        tostring(ui:IsShown()) .. "/" .. tostring((calls.closeAuctionHouseCount or 0) - closeBeforeSlashQ)
    )

    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()
-- Rapid row clicks remain reliable: the scan lock never gates plain row
-- selection, stale drag state self-heals, row overlays stay click-through, and
-- every interactive ActionHouse widget stays above the blocker level.
;(function()
    local ui = ns.UI
    local ahFrame = _G.AuctionHouseFrame
    local oldAutoShow = ns.db.autoShow
    local oldAhOpen = ns.Compat.ahOpen
    local oldFrameLevel = ui.frame:GetFrameLevel()
    local oldFrameStrata = ui.frame:GetFrameStrata()
    local oldBlockerLevel = ui.blocker:GetFrameLevel()
    local oldBlockerStrata = ui.blocker:GetFrameStrata()
    local oldBlizzardLevel = ahFrame:GetFrameLevel()
    local oldBlizzardStrata = ahFrame:GetFrameStrata()
    local oldAuctionator = rawget(_G, "Auctionator")
    local scanProbeFrame = { doingFullScan = false }
    _G.Auctionator = {
        State = {
            IncrementalScanFrameRef = scanProbeFrame,
        },
    }

    local function findRow(dataIndex)
        for _, frame in ipairs(ui.list.rowFrames) do
            if frame:IsShown() and frame.dataIndex == dataIndex then
                return frame
            end
        end
    end
    local function modalCleanup()
        if ui.confirm and ui.confirm:IsShown() then
            ui.confirm:Resolve(false)
        end
        if ui.sellForm and ui.sellForm:IsShown() then
            ui.sellForm:Hide()
        end
        if ns.Sell and ns.Sell.form then
            ns.Sell:CloseForm()
        end
        if ui:IsPromptOpen() then
            ui.prompt:Close()
        end
    end
    local function mouseEnabledDescendant(frame)
        local children = frame.GetChildren and frame:GetChildren() or {}
        for _, child in ipairs(children) do
            if child.IsMouseEnabled and child:IsMouseEnabled() then
                return child
            end
            local nested = mouseEnabledDescendant(child)
            if nested then
                return nested
            end
        end
    end
    local function badInteractiveLevel(frame, blockerLevel)
        if frame ~= ui.blocker and frame.IsMouseEnabled and frame:IsMouseEnabled() and frame.GetFrameLevel then
            if frame:GetFrameLevel() <= blockerLevel then
                return frame
            end
        end
        local children = frame.GetChildren and frame:GetChildren() or {}
        for _, child in ipairs(children) do
            local bad = badInteractiveLevel(child, blockerLevel)
            if bad then
                return bad
            end
        end
    end

    ns.db.autoShow = false
    ns.Compat.ahOpen = true
    ahFrame.__shown = true
    if ui:IsShown() then
        ui:Hide()
    end
    flushTimers()
    modalCleanup()
    ui:ShowReal({ favorites = false })
    flushTimers()
    scanProbeFrame.doingFullScan = false
    ns.Scan:Poll()
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()
    ui:SetTab("buy")
    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    local sourceRows = ns.Demo.GetRows("buy")
    local rows = {}
    for index = 1, 14 do
        local source = sourceRows[((index - 1) % #sourceRows) + 1]
        local copy = {}
        for key, value in pairs(source) do
            copy[key] = value
        end
        copy.id = index
        copy.name = (source.name or "Item") .. " " .. index
        rows[index] = copy
    end
    ui.state:SetRows(rows, true)
    ui.state:SetCursor(1)
    ui:Refresh()
    flushTimers()

    local overlayBad
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex then
            if frame.nameBox and frame.nameBox:IsMouseEnabled() then
                overlayBad = frame.nameBox
            end
            local childBad = mouseEnabledDescendant(frame)
            if childBad then
                overlayBad = childBad
            end
        end
    end
    check(
        "rapid clicks: row children and commodity name overlay stay click-transparent",
        overlayBad == nil,
        tostring(overlayBad)
    )

    local nameBoxRow
    for _, frame in ipairs(ui.list.rowFrames) do
        if frame:IsShown() and frame.dataIndex and frame.nameBox and frame.nameBox:IsShown() then
            nameBoxRow = frame
            break
        end
    end
    ui.state:SetCursor(5)
    ui:Refresh()
    local nameBoxClickRow = nameBoxRow and findRow(nameBoxRow.dataIndex)
    if nameBoxClickRow then
        InputSim.simulateClick(nameBoxClickRow.nameBox, "LeftButton")
    end
    check(
        "rapid clicks: left click over a commodity name overlay selects its row",
        nameBoxClickRow ~= nil
            and ui.state.cursor == nameBoxClickRow.dataIndex
            and ui.state.mode == "NORMAL"
            and ui.list.mouseDrag == nil,
        tostring(nameBoxClickRow and nameBoxClickRow.dataIndex)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.list.mouseDrag)
    )

    local rapidTargets = { 2, 4, 6, 3, 5, 7, 9, 1, 8, 10 }
    local rapidOk = true
    local rapidDetail = ""
    for _, target in ipairs(rapidTargets) do
        local row = findRow(target)
        if not row then
            rapidOk = false
            rapidDetail = "missing:" .. tostring(target)
            break
        end
        InputSim.simulateClick(row, "LeftButton")
        if
            ui.state.cursor ~= target
            or ui.state.mode ~= "NORMAL"
            or ui.list.mouseDrag ~= nil
            or ui.list.frame:GetScript("OnUpdate") ~= nil
        then
            rapidOk = false
            rapidDetail = tostring(target)
                .. "/"
                .. tostring(ui.state.cursor)
                .. "/"
                .. tostring(ui.state.mode)
                .. "/"
                .. tostring(ui.list.mouseDrag)
            break
        end
    end
    check(
        "rapid clicks: ten consecutive left clicks select each clicked row immediately",
        rapidOk,
        rapidDetail
    )

    local originalContext = ui.MouseContextAction
    local contextCount = 0
    ui.MouseContextAction = function()
        contextCount = contextCount + 1
    end
    local originalOnKey = ns.Keymap.OnKey
    local middleCount = 0
    ns.Keymap.OnKey = function(keymap, token, raw, isRepeat)
        if token == "Backspace" and raw == "MIDDLE" then
            middleCount = middleCount + 1
            return true
        end
        return originalOnKey(keymap, token, raw, isRepeat)
    end
    local interleaveTargets = { 3, 6, 9, 2, 7 }
    local interleaveOk = true
    local interleaveDetail = ""
    for index, target in ipairs(interleaveTargets) do
        local row = findRow(target)
        InputSim.simulateClick(row, "RightButton")
        local midTarget = (target % 14) + 1
        local midRow = findRow(midTarget)
        InputSim.simulateClick(midRow, "MiddleButton")
        if
            not row
            or not midRow
            or ui.state.cursor ~= target
            or ui.state.mode ~= "NORMAL"
            or contextCount ~= index
            or middleCount ~= index
            or ui.list.mouseDrag ~= nil
        then
            interleaveOk = false
            interleaveDetail = tostring(target)
                .. "/"
                .. tostring(ui.state.cursor)
                .. "/"
                .. tostring(contextCount)
                .. "/"
                .. tostring(middleCount)
                .. "/"
                .. tostring(ui.list.mouseDrag)
            break
        end
    end
    ui.MouseContextAction = originalContext
    ns.Keymap.OnKey = originalOnKey
    check(
        "rapid clicks: interspersed right and middle clicks all register once",
        interleaveOk,
        interleaveDetail
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    local dragRow1 = findRow(1)
    local dragRow2 = findRow(2)
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    local preLostUp = ui.list.mouseDrag ~= nil
    mouseLeftDown = false
    InputSim.simulatePointer(dragRow2)
    check(
        "rapid clicks: drag state self-heals after a lost mouse-up on row enter",
        preLostUp
            and ui.list.mouseDrag == nil
            and ui.state.mode == "NORMAL"
            and ui.state.visualAnchor == nil
            and ui.state.cursor == 1,
        tostring(preLostUp)
            .. "/"
            .. tostring(ui.list.mouseDrag)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.state.cursor)
    )
    InputSim.simulateClick(dragRow2, "LeftButton")
    check(
        "rapid clicks: next left click selects normally after lost mouse-up",
        ui.state.cursor == 2 and ui.state.mode == "NORMAL" and ui.list.mouseDrag == nil,
        tostring(ui.state.cursor) .. "/" .. tostring(ui.state.mode) .. "/" .. tostring(ui.list.mouseDrag)
    )
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    mouseLeftDown = false
    ui:Refresh()
    check(
        "rapid clicks: refresh clears a stale drag when the left button is released",
        ui.list.mouseDrag == nil and ui.list.frame:GetScript("OnUpdate") == nil,
        tostring(ui.list.mouseDrag)
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    dragRow1 = findRow(1)
    ui:Refresh()
    dragRow1 = findRow(1)
    InputSim.simulatePointer(dragRow1)
    mouseLeftDown = true
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    mouseLeftDown = false
    local staleBeforePress = ui.list.mouseDrag ~= nil
    InputSim.simulateMouseDown(dragRow1, "LeftButton")
    local freshDrag = ui.list.mouseDrag
    InputSim.simulateMouseUp(dragRow1, "LeftButton")
    check(
        "rapid clicks: new mousedown replaces a stale drag and plain click ends clean",
        staleBeforePress
            and freshDrag ~= nil
            and ui.list.mouseDrag == nil
            and ui.state.mode == "NORMAL"
            and ui.state.cursor == 1,
        tostring(staleBeforePress)
            .. "/"
            .. tostring(freshDrag ~= nil)
            .. "/"
            .. tostring(ui.list.mouseDrag)
            .. "/"
            .. tostring(ui.state.mode)
    )

    ui.state:StopVisual()
    ui.state.mode = "NORMAL"
    ui.state:SetCursor(1)
    ui:Refresh()
    scanProbeFrame.doingFullScan = true
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()
    local lockedForClick = ui:IsScanLocked()
    local scanRow = findRow(4)
    InputSim.simulateClick(scanRow, "LeftButton")
    check(
        "rapid clicks: row selection still works while scan lock state is active",
        lockedForClick
            and scanRow ~= nil
            and ui.state.cursor == 4
            and ui.state.mode == "NORMAL"
            and ui.list.mouseDrag == nil,
        tostring(lockedForClick)
            .. "/"
            .. tostring(ui.state.cursor)
            .. "/"
            .. tostring(ui.state.mode)
            .. "/"
            .. tostring(ui.list.mouseDrag)
    )
    scanProbeFrame.doingFullScan = false
    ns.Scan:Poll()
    ui:SyncScanState()
    flushTimers()

    local blockerLevel = ui.blocker:GetFrameLevel()
    local badWidget = badInteractiveLevel(ui.frame, blockerLevel)
    local shieldBad = ui.scanShield
        and ui.scanShield:IsMouseEnabled()
        and ui.scanShield:GetFrameLevel() <= blockerLevel
        and ui.scanShield
    local levelRow = findRow(1)
    check(
        "rapid clicks: every interactive ActionHouse widget sits above the blocker",
        badWidget == nil
            and not shieldBad
            and blockerLevel == 999
            and ui.frame:GetFrameLevel() == 1000
            and levelRow ~= nil
            and levelRow:GetFrameLevel() > blockerLevel
            and levelRow.nameBox:GetFrameLevel() > blockerLevel,
        tostring(badWidget)
            .. "/"
            .. tostring(shieldBad)
            .. "/"
            .. tostring(blockerLevel)
            .. "/"
            .. tostring(ui.frame:GetFrameLevel())
            .. "/"
            .. tostring(levelRow and levelRow:GetFrameLevel())
            .. "/"
            .. tostring(levelRow and levelRow.nameBox and levelRow.nameBox:GetFrameLevel())
    )

    mouseLeftDown = false
    modalCleanup()
    ui:Hide()
    flushTimers()
    ahFrame.__shown = false
    ahFrame:SetFrameStrata(oldBlizzardStrata)
    ahFrame:SetFrameLevel(oldBlizzardLevel)
    ui.blocker:SetFrameStrata(oldBlockerStrata)
    ui.blocker:SetFrameLevel(oldBlockerLevel)
    ui.frame:SetFrameStrata(oldFrameStrata)
    ui.frame:SetFrameLevel(oldFrameLevel)
    rawset(_G, "Auctionator", oldAuctionator)
    ns.db.autoShow = oldAutoShow
    ns.Compat.ahOpen = oldAhOpen
    flushTimers()
end)()

InputSim.runContractTests()
InputSim.runGamepadContractTests()

io.write("smoke_ui: ", count, " checks passed\n")
