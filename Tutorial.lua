local ADDON_NAME, ns = ...

local Tutorial = {}
ns.Tutorial = Tutorial

local SCHEMA_VERSION = 1
local TOUR_REVISION = 2
local CORE_ID = "core"

local function textHasContent(value)
    return tostring(value or ""):match("%S") ~= nil
end

local RULES = {
    move = function(event)
        return event.name == "cursor_moved" and (tonumber(event.delta) or 0) > 0
    end,
    search = function(event)
        return event.name == "search_submitted" and event.tab == "buy" and textHasContent(event.text)
    end,
    buy = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.action == "buy"
            and event.source == "demo"
    end,
    sell = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.action == "post"
            and event.source == "demo"
    end,
    decline_cancel = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == false
            and event.action == "cancel"
            and event.source == "demo"
    end,
    bids = function(event)
        return event.name == "tab_changed" and event.tab == "bids"
    end,
    help = function(event)
        return event.name == "help_closed"
    end,
    command = function(event)
        return event.name == "command_ran" and event.command == "version" and event.ok == true
    end,
    visual = function(event)
        return event.name == "confirm_resolved"
            and event.accepted == true
            and event.visual == true
            and event.action == "buy"
            and (tonumber(event.lots) or 0) >= 2
            and event.source == "demo"
    end,
    theme = function(event)
        return event.name == "theme_applied" and textHasContent(event.theme)
    end,
    history = function(event)
        return event.name == "history_closed"
    end,
    status = function(event)
        return event.name == "command_ran" and event.command == "status" and event.ok == true
    end,
}

local LESSONS = {
    {
        id = CORE_ID,
        title = "Getting around",
        shortTitle = "Basics",
        summary = "Navigation, mouse controls, search, filters, buying, visual mode, selling, owned auctions, and commands.",
        tab = "buy",
        steps = {
            {
                id = "move",
                title = "Move around",
                text = "The list is driven from the keyboard. Use j and k to move down and up. Counts work too: 3j moves three rows. You can also left-click a row to select it.",
                action = "Press j to move down at least one row.",
                hint = "With the list focused, press j (or Down).",
                target = "list",
                rule = RULES.move,
            },
            {
                id = "mouse",
                title = "Mouse and back",
                text = "Left-click selects a row and right-click runs the row's main action. Press v (or V) for visual mode, or drag across rows with the mouse. Middle-click goes back like Backspace. Buttons and Sell form fields are clickable too.",
                info = true,
                target = "list",
            },
            {
                id = "search",
                title = "Find an item",
                text = "Press / to search. Type copper and press Enter to filter the demo items. In live Buy, / also accepts @class or @class/subclass searches, quoted names or item IDs, and @clear.",
                action = "Open / and submit a non-empty search.",
                hint = "Press /, type copper, then press Enter.",
                target = "search",
                rule = RULES.search,
            },
            {
                id = "filters",
                title = "Filter live searches",
                text = "In live Buy, try @weapon/sword copper to combine a category with text, or run F (or :filters) for level, Uncollected, Usable, and rarity filters. In Filters, a applies, c clears, and Esc cancels; active filters appear in the search bar.",
                info = true,
                target = "search",
            },
            {
                id = "buy",
                title = "Buy and confirm",
                text = "B buys the selected row and opens a live quantity prompt. Commodity buys purchase the requested quantity from the market; item buyouts buy from the selected price one auction at a time, each with its own y confirmation. Use b to bid and Enter, o, or Space for the primary action; right-click also runs it. Live purchases are always confirmed.",
                action = "Press B, then press y in the confirmation. This is a simulated demo purchase.",
                hint = "Select Copper Ore, press B, then y.",
                target = "list",
                rule = RULES.buy,
            },
            {
                id = "visual_start",
                title = "Start a visual selection",
                text = "Visual mode selects a range of rows. Press v or V, or drag across rows with the mouse. The cursor gets an accent bar and every selected row is tinted.",
                action = "Press v to start visual mode.",
                hint = "Press v.",
                target = "list",
                rule = function(event)
                    return event.name == "visual_started"
                end,
            },
            {
                id = "visual_buy",
                title = "Extend and buy selected lots",
                text = "j and k extend the selection. With Buy rows selected, b, B, Enter, o, or Space buys all selected price lots, cheapest first. Normal item buys stay in one price bucket; visual item buys skip the quantity prompt and take every available item in the selected rows, but each auction still gets its own y confirmation. In Sell, p or Enter posts selected stacks together.",
                action = "Press j to select at least two rows, then press b and confirm with y.",
                hint = "Press j, then b, then y.",
                target = "list",
                rule = RULES.visual,
            },
            {
                id = "inspect",
                title = "Inspect and compare",
                text = "Hold Shift to show Blizzard's item comparison for the cursor row, not the hovered row. In live Buy, the VAL column compares each item with its 30-day typical lowest price when available; :sort value puts the biggest discounts first, and :set lens=off hides the column.",
                info = true,
                target = "list",
            },
            {
                id = "sell",
                title = "Sell from your bags",
                text = "Sell lists auctionable bag items. Enter, o, p, or Space opens the posting form; in visual mode, p or Enter posts selected stacks together. Click fields or duration choices, or use j/k, i/e, and h/l; durations are 2h, 8h, and 24h.",
                action = "Press Tab to reach Sell, select a bag stack, press Enter (or o, p, or Space), then y.",
                hint = "Press Tab, then Enter/p on a bag stack, then y.",
                target = "tabs:sell",
                rule = RULES.sell,
            },
            {
                id = "owned",
                title = "Owned auctions",
                text = "Owned shows your active, sold, and expired auctions. The MARKET column checks live buckets against your own listings, with a compact market-scan progress strip in the status bar that pauses while the auction house is busy: competitive when another seller matches your price, undercut when another seller is cheaper, or best deals anywhere when nobody is at or below you; row details show the compared price and check age. Enter, Space, x, Delete, or right-click cancels; in visual mode, Enter, Space, or x cancels the selected range one listing at a time, and a count such as 3x cancels three. Live cancels use Blizzard's CANCEL_AUCTION popup: y/Y confirms and n/N/Esc declines. In this demo, ActionHouse's confirmation stands in for that popup. Sold and expired items are collected at the mailbox.",
                action = "Press Tab to reach Owned, press x, then press n to decline the cancellation.",
                hint = "Press Tab to Owned, select an active auction, press x, then n.",
                target = "tabs:owned",
                rule = RULES.decline_cancel,
            },
            {
                id = "bids",
                title = "Bids",
                text = "Bids lists auctions you have bid on. Enter, b, o, or Space raises a bid; B buys out when the auction has a buyout.",
                action = "Press Tab to open the Bids tab.",
                hint = "Press Tab until Bids is active.",
                target = "tabs:bids",
                rule = RULES.bids,
            },
            {
                id = "help",
                title = "Help is always one key away",
                text = "The ? key opens the full keymap and command reference from any normal screen, including the Take the tour button.",
                action = "Press ?, then close help with q or Esc.",
                hint = "Press ?, then q (or Esc).",
                target = "tabs",
                rule = RULES.help,
            },
            {
                id = "command",
                title = "Commands cover the rest",
                text = "Press : to open the command line. Commands have completion and history, just like search.",
                action = "Press :, type version, and press Enter.",
                hint = "Press :, type version, then press Enter.",
                target = "status",
                rule = RULES.command,
            },
        },
        completeText = "You know the essentials. Press ? at any time for the full keymap, and run :tutorial to replay any lesson.",
    },
    {
        id = "themes",
        title = "Themes and customization",
        shortTitle = "Themes",
        summary = "Open the theme picker with :theme and apply a theme of your choice.",
        tab = "buy",
        steps = {
            {
                id = "preview",
                title = "Choose a theme",
                text = "ActionHouse ships with many themes. :theme opens the theme picker, where j/k previews a palette and Enter applies it. :theme <name> switches directly, and :theme create makes your own.",
                action = "Press :, run theme, then choose a theme with j/k and press Enter to apply it.",
                hint = "Press :, type theme, press Enter; choose with j/k, then press Enter.",
                target = "status",
                rule = RULES.theme,
            },
        },
        completeText = "Your selected theme is now applied. Run :theme to change it again, :theme create <name> to make a custom theme, or :theme slots to see editable colors.",
    },
    {
        id = "history",
        title = "Favorites and price history",
        shortTitle = "History and favorites",
        summary = "Mark items you watch and inspect recorded price samples.",
        tab = "buy",
        steps = {
            {
                id = "favorites",
                title = "Favorites",
                text = "Press f on a Buy or Upgrades item to toggle its favorite star. :favorites searches your favorite items. Favorites belong to the live auction house, so they are read-only in the demo.",
                info = true,
                target = "list",
            },
            {
                id = "history",
                title = "Inspect price history",
                text = "ActionHouse records prices when you view lots and after Auctionator scans, and can import Auctionator's daily history. :history opens the selected item's chart and trend summary; :auctionator history imports one item.",
                action = "Press : and run history. Close the panel with Esc or q.",
                hint = "Press :, run history, then press Esc.",
                target = "list",
                rule = RULES.history,
            },
        },
        completeText = "Use :history [itemID|name] to open any tracked item, and :history clear to remove samples.",
    },
    {
        id = "power",
        title = "Settings and diagnostics",
        shortTitle = "Settings and diagnostics",
        summary = "Tune preferences and check the client when something looks wrong.",
        tab = "buy",
        steps = {
            {
                id = "status",
                title = "Check status",
                text = ":status prints the addon version, auction state, throttle state, and UI mode. It is the first thing to run when something looks wrong.",
                action = "Press : and run status.",
                hint = "Press :, type status, then press Enter.",
                target = "status",
                rule = RULES.status,
            },
            {
                id = "more",
                title = "More commands",
                text = "Settings and Plugins are separate buttons and panels; :settings opens ActionHouse, plugin management, and plugin settings, while :plugins opens plugin pages. Disable or enable plugins from Settings > Plugins or with :plugins disable/enable. :want <item> <= <price> and :wants track targets; :kit plans a shopping list and :kit run guides checkout; :rules lists posting rules and . repeats the last buy or post. Cheap Upgrades is a Plugins page when the ActionHouse: Cheap Upgrades plugin addon, Cheap Upgrades, and ActionHouse are enabled. The ActionHouse: Deal Finder plugin addon adds Flip, Vendor, and Disenchant main tabs using live Buy, Auctionator scan, and price-history quotes; open them with :flip, :vendor, or :disenchant, press F on a deal tab for its persistent filter panel (same A/C/Esc controls as Buy Filters; :filter expressions also work, for example cat=materials profit>=1g), and tune Flip with :set flipdiscount=5-90, :set flipmaxage=1-30, :set flipqty=1-1000, and :set flipfalling=on|off. :scan controls Auctionator scans when the ActionHouse: Auctionator addon is enabled, and :auctionator opens Auctionator, shares shopping lists, and imports price history.",
                info = true,
                target = "status",
            },
        },
        completeText = "Run :help for the full command list, or /ahv status from chat for diagnostics.",
    },
}

local LESSON_BY_ID = {}
for index, lesson in ipairs(LESSONS) do
    lesson.index = index
    LESSON_BY_ID[lesson.id] = lesson
end

local function copyEvent(event)
    local copy = {}
    for key, value in pairs(event or {}) do
        copy[key] = value
    end
    return copy
end

function Tutorial:Lessons()
    return LESSONS
end

function Tutorial:GetLesson(id)
    return LESSON_BY_ID[id or CORE_ID]
end

function Tutorial:GetDB()
    local account = ns.db
    if type(account) ~= "table" then
        return nil
    end
    if type(account.tutorial) ~= "table" then
        account.tutorial = {}
    end
    local db = account.tutorial
    if type(db.completed) ~= "table" then
        db.completed = {}
    end
    if db.promptSeen == nil then
        db.promptSeen = false
    end
    if type(db.version) ~= "number" then
        db.version = SCHEMA_VERSION
    end
    return db
end

function Tutorial:IsActive()
    return self.active == true
end

function Tutorial:IsSettingUp()
    return self.settingUp == true
end

function Tutorial:IsSessionOpen()
    return self.session == true
end

function Tutorial:CurrentLesson()
    return self.active and self.lessonId and self:GetLesson(self.lessonId) or nil
end

function Tutorial:CurrentStep()
    local lesson = self:CurrentLesson()
    if not lesson then
        return nil
    end
    return lesson.steps[self.stepIndex]
end

function Tutorial:GetStepIndex(lesson, stepId)
    for index, step in ipairs(lesson.steps or {}) do
        if step.id == stepId then
            return index
        end
    end
    return nil
end

function Tutorial:Position()
    local db = self:GetDB()
    local position = db and db.position
    if type(position) ~= "table" then
        return nil
    end
    local lesson = self:GetLesson(position.lesson)
    if not lesson or not self:GetStepIndex(lesson, position.step) then
        return nil
    end
    return { lesson = lesson.id, step = position.step }
end

function Tutorial:ShouldPrompt()
    local db = self:GetDB()
    return db ~= nil and db.promptSeen ~= true and not self.active and not self.session
end

function Tutorial:ShowUpdateNotice()
    local db = self:GetDB()
    if not db or db.promptSeen ~= true or self.active or self.session then
        return false
    end
    local revision = tonumber(db.revision) or 1
    if revision >= TOUR_REVISION then
        return false
    end
    db.revision = TOUR_REVISION
    ns:Print(
        "the tutorial has been updated with current controls, buying, filters, and cancellation. Run |cffffff00:tutorial|r to take another look."
    )
    return true
end

function Tutorial:SavePosition()
    local db = self:GetDB()
    local lesson = self:CurrentLesson()
    local step = self:CurrentStep()
    if not db then
        return
    end
    if lesson and step then
        db.position = { lesson = lesson.id, step = step.id }
    end
    db.version = SCHEMA_VERSION
end

function Tutorial:CurrentTheme()
    local db = self:GetDB()
    if ns.Theme and type(ns.Theme.Name) == "function" then
        local ok, name = pcall(ns.Theme.Name, ns.Theme)
        if ok and type(name) == "string" then
            return name
        end
    end
    return db and db.theme or nil
end

function Tutorial:RestoreTheme()
    local name = self.themeBefore
    self.themeBefore = nil
    if not name or not ns.Theme or type(ns.Theme.Set) ~= "function" then
        return
    end
    pcall(ns.Theme.Set, ns.Theme, name, true, true)
end

function Tutorial:SuspendActive()
    if not self.active then
        return
    end
    self:SavePosition()
    self:RestoreTheme()
    self.active = false
    self.attempts = 0
    self.paused = false
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
end

function Tutorial:ShowHub(view)
    self.hubMode = view.mode or "hub"
    if self.ui and self.ui.ShowTutorialHub then
        self.ui:ShowTutorialHub(view)
    end
end

function Tutorial:FirstIncompleteLesson()
    local db = self:GetDB()
    if not db then
        return LESSONS[1]
    end
    for _, lesson in ipairs(LESSONS) do
        if not db.completed[lesson.id] then
            return lesson
        end
    end
    return nil
end

function Tutorial:AllCompleted()
    return self:FirstIncompleteLesson() == nil
end

function Tutorial:HubView(mode, lessonId)
    local db = self:GetDB() or { completed = {}, promptSeen = false }
    local position = self:Position()
    local primaryLesson
    local positionLesson = position and self:GetLesson(position.lesson) or nil
    local positionStep = positionLesson and positionLesson.steps[self:GetStepIndex(positionLesson, position.step)]
        or nil
    local firstIncomplete = self:FirstIncompleteLesson()
    if mode == "toc" and self.active then
        primaryLesson = "Back to current step"
    elseif positionStep then
        primaryLesson =
            string.format("Resume %s: %s", positionLesson.shortTitle or positionLesson.title, positionStep.title)
    elseif not firstIncomplete then
        primaryLesson = "Replay tutorial"
    elseif firstIncomplete.id == CORE_ID then
        primaryLesson = "Start tutorial"
    else
        primaryLesson = "Continue tutorial: " .. firstIncomplete.title
    end

    local lessons = {}
    for _, lesson in ipairs(LESSONS) do
        lessons[#lessons + 1] = {
            id = lesson.id,
            title = lesson.title,
            summary = lesson.summary,
            completed = db.completed[lesson.id] == true,
            current = self.active and self.lessonId == lesson.id,
        }
    end

    local origin = self.origin or self.pendingOrigin
    local closeLabel = "Close"
    local stayLabel
    if mode == "toc" and self.active then
        closeLabel = "Back to lesson"
    elseif self.session and origin and origin.shown then
        if origin.live then
            closeLabel = (ns.Compat:IsAuctionHouseOpen()) and "Return to live" or "Close"
        elseif origin.demo then
            closeLabel = "Return to demo"
        end
    end
    if mode == "complete" and self.session and origin and not origin.shown then
        stayLabel = "Keep demo open"
    end

    if mode == "complete" then
        local lesson = self:GetLesson(lessonId or LESSONS[#LESSONS].id) or LESSONS[#LESSONS]
        return {
            mode = "complete",
            lessonId = lesson.id,
            title = "Tutorial complete",
            body = "You finished every lesson in the tour. "
                .. (lesson.completeText or "")
                .. " Progress is saved for this account across all characters.",
            primaryLabel = "Replay tutorial",
            closeLabel = closeLabel,
            stayLabel = stayLabel,
            showLessons = true,
            lessons = lessons,
            completed = true,
        }
    end

    local body
    if mode == "toc" then
        body =
            "Jump to any lesson from the table of contents. Lessons play in order from there, and your current step is saved."
    else
        body =
            "Every lesson plays in order, from navigation through settings. Use the table of contents to jump to any lesson. Progress is saved for this account."
    end
    return {
        mode = mode == "toc" and "toc" or "hub",
        title = mode == "toc" and "Tutorial contents" or "ActionHouse tutorial",
        body = body,
        primaryLabel = primaryLesson,
        closeLabel = closeLabel,
        stayLabel = stayLabel,
        showLessons = true,
        lessons = lessons,
        completed = self:AllCompleted(),
    }
end

function Tutorial:PresentWelcome()
    if not self:ShouldPrompt() then
        return false
    end
    local db = self:GetDB()
    if not db then
        return false
    end
    db.promptSeen = true
    if self.ui and self.ui.CaptureTutorialOrigin then
        self.pendingOrigin = self.ui:CaptureTutorialOrigin()
    end
    self.session = false
    self.origin = nil
    return self:Start(CORE_ID, { resume = false }) == true
end

function Tutorial:OpenHub()
    local ui = self.ui
    if not ui then
        return
    end
    if self.active then
        self:SuspendActive()
    end

    if not self:IsSessionOpen() then
        if ui.IsShown and not ui:IsShown() then
            if ui.CaptureTutorialOrigin then
                self.pendingOrigin = ui:CaptureTutorialOrigin()
            else
                self.pendingOrigin = { shown = false }
            end
            ui:ShowDemo("buy")
        elseif ui.CaptureTutorialOrigin then
            self.pendingOrigin = ui:CaptureTutorialOrigin()
        end
    end
    self:ShowHub(self:HubView("hub"))
end

function Tutorial:OpenContents()
    if not self.active then
        self:OpenHub()
        return
    end
    self:SavePosition()
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    self:ShowHub(self:HubView("toc"))
end

function Tutorial:ShowCompletion(lesson)
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    self:ShowHub(self:HubView("complete", lesson.id))
end

function Tutorial:CompleteLesson()
    local lesson = self:CurrentLesson()
    if not lesson then
        self.active = false
        return
    end
    local db = self:GetDB()
    if db then
        db.completed[lesson.id] = true
        if db.position and db.position.lesson == lesson.id then
            db.position = nil
        end
        db.version = SCHEMA_VERSION
    end
    self:RestoreTheme()
    local nextLesson = LESSONS[lesson.index + 1]
    if nextLesson then
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        local ok = self:Start(nextLesson.id, { resume = false })
        if ok then
            return
        end
    end
    self:ShowCompletion(lesson)
end

function Tutorial:RenderCoach()
    local lesson = self:CurrentLesson()
    local step = self:CurrentStep()
    if not lesson or not step or not self.ui or not self.ui.ShowTutorialCoach then
        return
    end
    self.ui:ShowTutorialCoach({
        lessonId = lesson.id,
        lessonTitle = lesson.title,
        lessonIndex = lesson.index,
        lessonCount = #LESSONS,
        stepId = step.id,
        stepIndex = self.stepIndex,
        stepCount = #(lesson.steps or {}),
        title = step.title,
        text = step.text,
        action = step.action,
        hint = step.hint,
        info = step.info == true,
        target = step.target,
        paused = self.paused == true,
        feedback = self.feedbackText,
    })
end

function Tutorial:EnterLesson(lessonId, opts)
    opts = opts or {}
    local lesson = self:GetLesson(lessonId)
    if not lesson then
        return false, "Unknown tutorial lesson: " .. tostring(lessonId)
    end
    local ui = self.ui or ns.UI
    if not ui then
        return false, "Tutorial UI is unavailable."
    end
    if ui.CanUse and not ui:CanUse() then
        return false
    end

    local hadSession = self.session == true
    if self.active then
        self:SuspendActive()
    end
    if not self.session then
        if self.pendingOrigin then
            self.origin = self.pendingOrigin
        elseif ui.CaptureTutorialOrigin then
            self.origin = ui:CaptureTutorialOrigin()
        end
        self.pendingOrigin = nil
        self.session = true
    end

    local index = 1
    if opts.resume ~= false then
        local position = self:Position()
        if position and position.lesson == lesson.id then
            index = self:GetStepIndex(lesson, position.step) or 1
        end
    end

    self.themeBefore = nil
    self.active = true
    self.lessonId = lesson.id
    self.stepIndex = index
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if lesson.restoreTheme then
        self.themeBefore = self:CurrentTheme()
    end

    if ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    self.settingUp = true
    local ok, err = true, nil
    if ui.EnterTutorialDemo then
        ok, err = ui:EnterTutorialDemo(lesson.tab or "buy")
    elseif ui.ShowDemo then
        ui:ShowDemo(lesson.tab or "buy")
    end
    self.settingUp = false
    if ok == false then
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        self.paused = false
        self:RestoreTheme()
        if not hadSession then
            self.pendingOrigin = self.origin
            self.origin = nil
            self.session = false
        end
        if ui.ShowTutorialHub then
            self:ShowHub(self:HubView("hub"))
        end
        return false, err or "Could not start the tutorial."
    end

    local db = self:GetDB()
    if db then
        db.revision = TOUR_REVISION
    end
    self:SavePosition()
    self.feedbackText = nil
    self:RenderCoach()
    return true
end

function Tutorial:Start(lessonId, opts)
    opts = opts or {}
    local id = lessonId or CORE_ID
    local ok, err = self:EnterLesson(id, opts)
    if not ok then
        if ns.Print then
            ns:Print(err or "Could not start the tutorial.")
        end
        return false, err
    end
    return true
end

function Tutorial:HubPrimary()
    if self.hubMode == "toc" and self.active then
        self:CloseHub()
        return true
    elseif self.hubMode == "complete" then
        return self:Start(CORE_ID, { resume = false })
    end
    local position = self:Position()
    if position then
        return self:Start(position.lesson, { resume = true })
    end
    local nextLesson = self:FirstIncompleteLesson()
    if nextLesson then
        return self:Start(nextLesson.id, { resume = false })
    end
    return self:Start(CORE_ID, { resume = false })
end

function Tutorial:CloseHub(keepWindow)
    local ui = self.ui
    if self.hubMode == "toc" and self.active then
        if ui and ui.HideTutorialHub then
            ui:HideTutorialHub()
        end
        self:RenderCoach()
        return
    end
    local hadSession = self.session
    local backdropOnly = not self.session and self.pendingOrigin ~= nil and self.pendingOrigin.shown == false
    local origin = self.origin
    if ui and ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    if keepWindow and hadSession and origin and not origin.shown then
        -- Esc closes the tutorial hub without closing ActionHouse. Leave the
        -- current demo view open instead of restoring a hidden origin.
        self.active = false
        self.lessonId = nil
        self.stepIndex = nil
        self.attempts = 0
        self.paused = false
        self.feedbackText = nil
        self.session = false
        self.origin = nil
        self.pendingOrigin = nil
        self:RestoreTheme()
        if ui and ui.SetTutorialInset then
            ui:SetTutorialInset(false)
        end
        if ui and ui.SetMessage then
            ui:SetMessage("Tutorial closed. ActionHouse stays open; press q or :q to quit.")
        end
        if ui and ui.FocusKeys then
            ui:FocusKeys()
        end
        return
    end
    if hadSession then
        self:RestoreOrigin()
    elseif backdropOnly then
        self.pendingOrigin = nil
        if ui and ui.SetTutorialInset then
            ui:SetTutorialInset(false)
        end
        if not keepWindow and ui and ui.Hide then
            ui:Hide()
        elseif keepWindow and ui and ui.FocusKeys then
            ui:FocusKeys()
        end
    else
        self.pendingOrigin = nil
    end
end

function Tutorial:KeepDemo()
    local ui = self.ui
    if ui and ui.HideTutorialHub then
        ui:HideTutorialHub()
    end
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    self.active = false
    if ui and ui.SetTutorialInset then
        ui:SetTutorialInset(false)
    end
    if ui and ui.SetMessage then
        ui:SetMessage("Tutorial complete. Demo mode is open for practice; use :tutorial or :live when you are ready.")
    end
    if ui and ui.FocusKeys then
        ui:FocusKeys()
    end
end

function Tutorial:RestoreOrigin()
    local origin = self.origin
    self.origin = nil
    self.pendingOrigin = nil
    self.session = false
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    if not origin then
        return
    end
    if self.ui and self.ui.RestoreTutorialOrigin then
        self.ui:RestoreTutorialOrigin(origin)
    end
end

function Tutorial:Exit()
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    local origin = self.origin
    self:RestoreOrigin()
    local ui = self.ui
    if ui and ui.SetMessage then
        if self:Position() then
            ui:SetMessage("Tutorial paused. Run :tutorial to resume where you left off.")
        elseif origin and origin.shown then
            ui:SetMessage("Tutorial closed. Run :tutorial to take a lesson.")
        end
    end
end

function Tutorial:Stop(_, opts)
    opts = opts or {}
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    if self.ui and self.ui.HideTutorialCoach then
        self.ui:HideTutorialCoach()
    end
    if opts.restore then
        self:RestoreOrigin()
    end
    if opts.message and self.ui and self.ui.SetMessage then
        self.ui:SetMessage(opts.message)
    end
end

function Tutorial:OnUIHidden()
    local hadActive = self.active
    if hadActive then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
end

function Tutorial:OnExternalDemo()
    if not self.active and not self.session then
        return
    end
    if self.active then
        self:SavePosition()
        self:RestoreTheme()
    end
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
end

function Tutorial:SetPaused(paused)
    if not self.active then
        return
    end
    self.paused = paused and true or false
    self:RenderCoach()
end

function Tutorial:OnCombat(disabled)
    self:SetPaused(disabled)
end

function Tutorial:Advance()
    local lesson = self:CurrentLesson()
    if not lesson then
        return
    end
    local nextIndex = self.stepIndex + 1
    if nextIndex > #(lesson.steps or {}) then
        self:CompleteLesson()
        return
    end
    self.stepIndex = nextIndex
    self.attempts = 0
    self.feedbackText = nil
    self:SavePosition()
    self:RenderCoach()
end

function Tutorial:Continue()
    local step = self:CurrentStep()
    if not step or not step.info then
        return false
    end
    self:Advance()
    return true
end

function Tutorial:Skip()
    if not self:IsActive() then
        return false
    end
    self:Advance()
    return true
end

function Tutorial:Back()
    if not self:IsActive() or self.stepIndex <= 1 then
        return false
    end
    self.stepIndex = self.stepIndex - 1
    self.attempts = 0
    self.feedbackText = nil
    self:SavePosition()
    self:RenderCoach()
    return true
end

function Tutorial:Notify(name, data)
    if not self.active or self.settingUp or self.paused then
        return false
    end
    local step = self:CurrentStep()
    if not step or step.info or type(step.rule) ~= "function" then
        return false
    end
    local event = copyEvent(data)
    event.name = name
    local ok, matched = pcall(step.rule, event)
    if not ok then
        matched = false
    end
    if matched then
        self:Advance()
        return true
    end
    self.attempts = self.attempts + 1
    if self.attempts >= 2 then
        self.feedbackText = step.hint or "Try the action described above."
        self:RenderCoach()
    end
    return false
end

function Tutorial:Reset()
    local db = self:GetDB()
    if not db then
        return false
    end
    if self.active then
        self:RestoreTheme()
    end
    self.themeBefore = nil
    self.active = false
    self.lessonId = nil
    self.stepIndex = nil
    self.attempts = 0
    self.paused = false
    self.feedbackText = nil
    self.session = false
    self.origin = nil
    self.pendingOrigin = nil
    db.promptSeen = false
    db.completed = {}
    db.position = nil
    db.revision = TOUR_REVISION
    db.version = SCHEMA_VERSION
    if self.ui and self.ui.HideTutorialAll then
        self.ui:HideTutorialAll()
    end
    return true
end

function Tutorial:StatusLines()
    local db = self:GetDB() or { completed = {}, promptSeen = false }
    local lines = {}
    local position = self:Position()
    local current
    if self.active then
        local lesson = self:CurrentLesson()
        current = string.format("%s (%d/%d)", lesson.title, self.stepIndex, #(lesson.steps or {}))
    elseif position then
        current = string.format("%s: %s", self:GetLesson(position.lesson).title, position.step)
    end
    lines[#lines + 1] = string.format(
        "account promptSeen=%s revision=%s active=%s current=%s",
        tostring(db.promptSeen == true),
        tostring(db.revision or "unset"),
        tostring(self.active == true),
        tostring(current or "none")
    )
    local completed = {}
    for _, lesson in ipairs(LESSONS) do
        if db.completed[lesson.id] then
            completed[#completed + 1] = lesson.id
        end
    end
    lines[#lines + 1] = "completed=" .. (#completed > 0 and table.concat(completed, ",") or "none")
    return lines
end

function Tutorial:CompletionCount()
    local db = self:GetDB()
    local count = 0
    if db then
        for _, lesson in ipairs(LESSONS) do
            if db.completed[lesson.id] then
                count = count + 1
            end
        end
    end
    return count
end
