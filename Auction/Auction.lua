local ADDON_NAME, ns = ...
local Auction = ns.Auction or {}

ns.Auction = Auction

function Auction:Init()
    if self.frame then
        return
    end

    self.active = false
    self.mode = "browse"
    self.queryText = ""
    self.hasQueried = false
    self.rowsRevision = self.rowsRevision or 0
    self.itemMetaRevision = self.itemMetaRevision or 0
    self.rows = {}
    self:MarkRowsChanged()
    self.browseSnapshot = {}
    self.detail = nil
    self.pending = nil
    self.pendingToken = nil
    self.pendingDetailReason = nil
    self.detailRefreshSeq = 0
    self.lastError = nil
    self.quote = nil
    self.purchase = nil
    self.quoteGuard = nil
    self.itemBuyout = nil
    self.lastItemBuyoutPlan = nil
    self.suppressHistory = false
    self.actionPending = false
    self.actionAuctionID = nil
    self.actionKind = nil
    self.actionAwaitingConfirm = false
    self.actionWaitingForSent = nil
    self.maxQuantity = nil
    self.itemMeta = {}
    self.keyInfo = {}
    self.keyWaiters = {}
    self.sortField = "price"
    self.sortAsc = true
    self.throttleDownFor = 0
    self.throttleStuck = false
    self.browseRequests = {}
    self.pendingBrowseToken = nil
    self.timeoutWaitingForSent = nil
    self.favoritesQuery = false
    self.exactSearch = false
    self.queryRaw = ""
    self.category = nil
    self.filters = ns.Filters and ns.Filters.Default() or nil
    self.favoriteCache = {}
    self.rowKeyCache = {}
    self.cacheSizes = {
        itemMeta = 0,
        keyInfo = 0,
        rowKeyCache = 0,
        favoriteCache = 0,
    }
    self.browseResultCount = 0
    self.browseNeedsInfoRebuild = false
    self.diagnostics = {
        buildRowsCalls = 0,
        browseUpdates = 0,
        browseBuildsDuringScan = 0,
        ignoredBrowseEvents = 0,
        maxBrowseRows = 0,
    }

    if ns.Throttle then
        ns.Throttle:Init()
        ns.Throttle:Register("auction", function(kind)
            self:OnThrottleEvent(kind)
        end)
    end

    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...)
        self:OnEvent(event, ...)
    end)

    local events = {
        "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
        "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
        "AUCTION_HOUSE_BROWSE_FAILURE",
        "COMMODITY_SEARCH_RESULTS_UPDATED",
        "COMMODITY_SEARCH_RESULTS_ADDED",
        "ITEM_SEARCH_RESULTS_UPDATED",
        "ITEM_SEARCH_RESULTS_ADDED",
        "COMMODITY_PRICE_UPDATED",
        "COMMODITY_PRICE_UNAVAILABLE",
        "COMMODITY_PURCHASE_SUCCEEDED",
        "COMMODITY_PURCHASE_FAILED",
        "ITEM_KEY_ITEM_INFO_RECEIVED",
        "GET_ITEM_INFO_RECEIVED",
        "ITEM_DATA_LOAD_RESULT",
        "BIDS_UPDATED",
        "AUCTION_HOUSE_PURCHASE_COMPLETED",
        "AUCTION_HOUSE_SHOW_ERROR",
        "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION",
        "AUCTION_CANCELED",
        "UI_ERROR_MESSAGE",
        "CHAT_MSG_SYSTEM",
        "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
        "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT",
        "AUCTION_HOUSE_NEW_BID_RECEIVED",
        "ADDON_ACTION_BLOCKED",
        "ADDON_ACTION_FORBIDDEN",
    }

    for _, event in ipairs(events) do
        pcall(self.frame.RegisterEvent, self.frame, event)
    end
end
