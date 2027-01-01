local ADDON_NAME, ns = ...
ns.UI = ns.UI or {}
local SellForm = ns.UI.SellForm or {}
ns.UI.SellForm = SellForm

local internal = SellForm.internal or {}
SellForm.internal = internal

local PRICE_PARTS = internal.PRICE_PARTS
local moneyParts = internal.moneyParts
local firstPricePart = internal.firstPricePart
local pricePartValue = internal.pricePartValue

function SellForm:Select(delta)
    local form = self.form
    if not form or not form.fields or #form.fields == 0 then
        return
    end
    form.selected = form.selected + (delta or 0)
    while form.selected < 1 do
        form.selected = form.selected + #form.fields
    end
    while form.selected > #form.fields do
        form.selected = form.selected - #form.fields
    end
    self.ensureSelected = true
    local field = form.fields[form.selected]
    if field and field.kind == "money" then
        self.priceFocus = firstPricePart(field.value)
        self.priceFocusManual = false
    end
    self:Render()
end

function SellForm:Tab(delta)
    self:Select(delta)
end

function SellForm:SetDuration(value)
    local form = self.form
    if not form then
        return false
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return false
    end
    local ok, err = ns.Sell:SetField(form, "duration", value)
    if not ok then
        if err then
            ns.UI:SetMessage(err, true)
        end
        return false
    end
    self:Render()
    return true
end

function SellForm:StepDuration(delta)
    local form = self.form
    if not form then
        return false
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return false
    end
    local field = form.fields and form.fields[2]
    if not field or field.kind ~= "duration" then
        return false
    end
    local maximum = #ns.Sell:DurationLabels()
    local value = math.max(1, math.min(maximum, (tonumber(field.value) or 1) + (tonumber(delta) or 0)))
    if value == field.value then
        return false
    end
    return self:SetDuration(value)
end

function SellForm:AdjustRow(index, delta)
    local form = self.form
    if not form then
        return false
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return false
    end
    local field = form.fields and form.fields[index]
    if not field then
        return false
    end
    delta = tonumber(delta) or 0
    if delta == 0 then
        return false
    end
    if field.kind == "duration" then
        return self:StepDuration(delta)
    end
    local value
    if field.kind == "quantity" then
        local maximum = math.max(1, tonumber(field.max) or 1)
        value = math.max(1, math.min(maximum, (tonumber(field.value) or 1) + delta))
    elseif field.kind == "money" then
        value = math.max(0, (tonumber(field.value) or 0) + delta)
    else
        return false
    end
    if value == field.value then
        return false
    end
    local ok, err = ns.Sell:SetField(form, field.key, value)
    if not ok and err then
        ns.UI:SetMessage(err, true)
    end
    self:Render()
    return ok
end

function SellForm:AdjustPart(index, partKey, delta)
    local form = self.form
    if not form then
        return false
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return false
    end
    local field = form.fields and form.fields[index]
    if not field or field.kind ~= "money" then
        return false
    end
    local definition
    for _, entry in ipairs(PRICE_PARTS) do
        if entry.key == partKey then
            definition = entry
            break
        end
    end
    delta = tonumber(delta) or 0
    if not definition or delta == 0 then
        return false
    end
    local value = math.max(0, (tonumber(field.value) or 0) + (delta * definition.copper))
    if value == field.value then
        return false
    end
    local ok, err = ns.Sell:SetField(form, field.key, value)
    if not ok and err then
        ns.UI:SetMessage(err, true)
    end
    self:Render()
    return ok
end

function SellForm:MovePriceFocus(delta)
    local form = self.form
    if not form then
        return
    end
    local field = form.fields and form.fields[form.selected]
    if not field then
        return
    end
    if field.kind == "duration" then
        self:StepDuration(delta)
        return
    end
    if field.kind ~= "money" then
        return
    end
    local current = 1
    for index, definition in ipairs(PRICE_PARTS) do
        if definition.key == (self.priceFocus or "copper") then
            current = index
            break
        end
    end
    local target = math.max(1, math.min(#PRICE_PARTS, current + (delta or 0)))
    if target == current then
        return
    end
    self.priceFocus = PRICE_PARTS[target].key
    self.priceFocusManual = true
    self:Render()
end

function SellForm:BeginInput(index, partKey)
    local form = self.form
    if not form or not form.fields or not form.fields[index] then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    local field = form.fields[index]
    if field.kind ~= "money" then
        return
    end
    if self.input then
        self:ApplyInput()
    end
    local values = moneyParts(field.value)
    self.input = {
        row = index,
        part = partKey,
        text = tostring(values[partKey] or 0),
        replace = true,
    }
    form.selected = index
    self.priceFocus = partKey
    self.priceFocusManual = true
    self.ensureSelected = true
    self:Render()
end

function SellForm:ApplyInput()
    if not self.input then
        return true
    end
    local form = self.form
    if not form or not form.fields or not form.fields[self.input.row] then
        return false
    end
    local field = form.fields[self.input.row]
    if field.kind ~= "money" then
        return false
    end
    local values = moneyParts(field.value)
    values[self.input.part] = pricePartValue(self.input.part, self.input.text)
    local total = (values.gold * 10000) + (values.silver * 100) + values.copper
    if total == field.value then
        return true
    end
    local ok, err = ns.Sell:SetField(form, field.key, total)
    if not ok and err then
        ns.UI:SetMessage(err, true)
    end
    return ok
end

function SellForm:MoveInput(delta)
    local input = self.input
    if not input then
        return
    end
    local current = 1
    for index, definition in ipairs(PRICE_PARTS) do
        if definition.key == input.part then
            current = index
            break
        end
    end
    local targetIndex = ((current - 1 + (delta or 1)) % #PRICE_PARTS) + 1
    if not self:ApplyInput() then
        return
    end
    local form = self.form
    local field = form and form.fields and form.fields[input.row]
    if not field then
        self.input = nil
        self:Render()
        return
    end
    local target = PRICE_PARTS[targetIndex]
    local values = moneyParts(field.value)
    self.input = {
        row = input.row,
        part = target.key,
        text = tostring(values[target.key] or 0),
        replace = true,
    }
    self.priceFocus = target.key
    self:Render()
end

function SellForm:EndInput(save)
    if not self.input then
        return
    end
    if save then
        self:ApplyInput()
    end
    self.input = nil
    self:Render()
end

function SellForm:InputDigit(digit)
    local input = self.input
    if not input then
        return
    end
    local maximum = input.part == "gold" and 9 or 2
    if input.replace then
        input.text = digit
        input.replace = false
    elseif #input.text < maximum then
        input.text = input.text .. digit
    end
    self:Render()
end

function SellForm:DeleteInputDigit()
    local input = self.input
    if not input then
        return
    end
    if input.replace then
        input.text = ""
        input.replace = false
    elseif #input.text > 0 then
        input.text = input.text:sub(1, -2)
    end
    self:Render()
end

function SellForm:AdjustInput(delta)
    local input = self.input
    if not input then
        return
    end
    local current = pricePartValue(input.part, input.text)
    input.text = tostring(pricePartValue(input.part, tostring(current + (delta or 0))))
    input.replace = false
    self:Render()
end

function SellForm:EditSelected()
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    if self.hoveredPart then
        local hoveredField = form.fields and form.fields[self.hoveredPart.row]
        if hoveredField and hoveredField.kind == "money" then
            self:BeginInput(self.hoveredPart.row, self.hoveredPart.part)
            return
        end
    end
    local field = form.fields and form.fields[form.selected]
    if not field or field.kind == "duration" then
        return
    end
    if field.kind == "money" then
        local partKey = self.priceFocus
        if not partKey then
            partKey = firstPricePart(field.value)
        end
        self:BeginInput(form.selected, partKey)
        return
    end

    local label = field.label
    local initial = tostring(field.value)
    ns.UI.prompt:Open(label:sub(1, 3), initial, "sellfield", function(text)
        local ok, err = ns.Sell:SetFieldFromText(form, field.key, text)
        if not ok then
            ns.UI:SetMessage(err or "Invalid value.", true)
        end
        self:Render()
    end)
end

function SellForm:Adjust(delta)
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    local field = form.fields and form.fields[form.selected]
    if not field then
        return
    end
    if field.kind == "duration" then
        self:StepDuration(delta)
        return
    end
    if field.kind == "money" then
        self:AdjustPart(form.selected, self.priceFocus or "copper", delta)
        return
    end
    local ok, err = ns.Sell:AdjustField(form, field.key, delta)
    if not ok and err then
        ns.UI:SetMessage(err, true)
    end
    self:Render()
end

function SellForm:Post()
    local form = self.form
    if not form then
        return
    end
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        return
    end
    if ns.Sell:IsPriceQueryPending() and not form.priceTouched then
        ns.UI:SetMessage("Looking up the auction price; wait a moment.", true)
        return
    end
    local err = ns.Sell:Validate(form)
    if err then
        ns.UI:SetMessage(err, true)
        return
    end

    ns.Sell:PostForm(form)
    if self.form then
        self:Render()
    end
end

function SellForm:Key(token)
    if ns.Sell and ns.Sell.IsPosting and ns.Sell:IsPosting() then
        if token == "Esc" then
            ns.Sell:CancelPendingPost()
        end
        return true
    end
    if self.input then
        if token == "Tab" then
            self:MoveInput(1)
        elseif token == "S-Tab" then
            self:MoveInput(-1)
        elseif token == "Enter" then
            self:EndInput(true)
        elseif token == "Esc" then
            self:EndInput(false)
        elseif token == "Backspace" then
            self:DeleteInputDigit()
        elseif token == "+" or token == "=" then
            self:AdjustInput(1)
        elseif token == "-" then
            self:AdjustInput(-1)
        elseif #token == 1 and token:match("^%d$") then
            self:InputDigit(token)
        end
        return true
    end
    local navigation = ns.Keys.Navigation(token)
    if token == "Esc" or token == "q" or token == "Backspace" then
        self:Hide()
    elseif token == "Tab" then
        self:Tab(1)
    elseif token == "S-Tab" then
        self:Tab(-1)
    elseif navigation == "Down" then
        self:Select(1)
    elseif navigation == "Up" then
        self:Select(-1)
    elseif token == "h" or token == "a" then
        self:MovePriceFocus(-1)
    elseif token == "l" or token == "d" then
        self:MovePriceFocus(1)
    elseif token == "i" or token == "e" then
        self:EditSelected()
    elseif token == "+" or token == "=" then
        self:Adjust(1)
    elseif token == "-" then
        self:Adjust(-1)
    elseif token == "Enter" or token == "Space" or token == "p" or token == "P" then
        self:Post()
    elseif token == "?" then
        ns.UI:ShowHelp()
    elseif token == ":" then
        ns.UI:OpenCommand()
    elseif token == "Q" then
        ns.UI:CloseAH()
    end
    return true
end
