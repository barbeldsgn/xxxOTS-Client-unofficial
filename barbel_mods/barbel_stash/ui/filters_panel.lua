-- Prawy dokowany panel Filters (Trader, Sort By, Price/Value, dynamiczny dual-slider, checkboxy, Save/Clear).

local M = {}

local CHECKBOX_FIELDS = {
  { id = 'hidePinnedCheck',    field = 'hidePinned' },
  { id = 'hideImbuementCheck', field = 'hideImbuement' },
  { id = 'hideDeliveryCheck',  field = 'hideDelivery' },
  { id = 'marketableCheck',    field = 'marketableOnly' },
  { id = 'stackableCheck',     field = 'stackableOnly' },
  { id = 'lootListCheck',      field = 'lootListOnly' },
  { id = 'equipableCheck',     field = 'equipableOnly' },
}

local ctx = nil
local panel = nil
local traderCombo = nil
local sortCombo = nil
local priceMarketBtn = nil
local priceNpcBtn = nil
local valueTotalBtn = nil
local valueSingleBtn = nil
local minPriceEdit = nil
local maxPriceEdit = nil
local checkWidgets = {}
local suppressSync = false
local priceDebounce = nil

local function cancelPriceDebounce()
  if priceDebounce then
    removeEvent(priceDebounce)
    priceDebounce = nil
  end
end

-- Parsuje kwote (np. "500", "50k", "1.5m", "1,200") lub nil dla pustego tekstu
local function parsePriceInput(text)
  local s = tostring(text or ''):lower():gsub('[%s,]', '')
  if s == '' then
    return nil
  end
  local mult = 1
  local last = s:sub(-1)
  if last == 'k' then
    mult = 1000
    s = s:sub(1, -2)
  elseif last == 'm' then
    mult = 1000000
    s = s:sub(1, -2)
  end
  local num = tonumber(s)
  if not num or num < 0 then
    return nil
  end
  return math.floor(num * mult + 0.5)
end

local function formatEditPrice(val)
  local n = math.floor(tonumber(val) or 0)
  return tostring(n)
end

local function attachWideScrollPopup(combo)
  if not combo then
    return
  end
  combo.onMousePress = function(self)
    if not self.options or #self.options == 0 then
      return true
    end
    local menu = g_ui.createWidget('BarbelStashComboPopupScrollMenu')
    if not menu then
      return false
    end
    menu:setId(self:getId() .. 'PopupMenu')
    menu:setHeight(self.menuHeight or 260)
    if self.menuScrollStep and self.menuScrollStep > 0 and menu.setScrollbarStep then
      menu:setScrollbarStep(self.menuScrollStep)
    end

    local maxLen = 0
    for i = 1, #self.options do
      local opt = self.options[i]
      if #opt.text > maxLen then
        maxLen = #opt.text
      end
      menu:addOption(opt.text, function()
        self:setCurrentOption(opt.text)
      end)
    end

    -- Szerokosc dopasowana do najdluzszego napisu + margines i scrollbar, rozwijana w lewo
    local neededWidth = math.floor(maxLen * 6.4) + 32
    local menuWidth = math.max(self:getWidth(), neededWidth)
    local rightEdge = self:getX() + self:getWidth()
    local menuX = math.max(4, rightEdge - menuWidth)

    menu:setWidth(menuWidth)
    menu:display({
      x = menuX,
      y = self:getY() + self:getHeight(),
    })
    connect(menu, {
      onDestroy = function()
        if self and not self:isDestroyed() then
          self:setOn(false)
        end
      end,
    })
    self:setOn(true)
    return true
  end
end

local function updateSegmentButtons(filters)
  local ps = (filters and filters.priceSource) or 'market'
  local vm = (filters and filters.valueMode) or 'total'
  if priceMarketBtn then priceMarketBtn:setChecked(ps == 'market') end
  if priceNpcBtn then priceNpcBtn:setChecked(ps == 'npc') end
  if valueTotalBtn then valueTotalBtn:setChecked(vm == 'total') end
  if valueSingleBtn then valueSingleBtn:setChecked(vm == 'single') end
end

local function defocusEdit(edit)
  if not edit or edit:isDestroyed() then
    return
  end
  if edit.clearFocus then
    edit:clearFocus()
  elseif edit.setFocused then
    edit:setFocused(false)
  end
  if ctx and ctx.focusMain then
    ctx.focusMain()
  end
end

local function bindPriceEdit(edit, isMax)
  if not edit then
    return
  end
  edit.onTextChange = function(_, text)
    if suppressSync then
      return
    end
    local filters = ctx and ctx.getFilters and ctx.getFilters()
    if not filters then
      return
    end
    local parsed = parsePriceInput(text)
    if isMax then
      if parsed == nil then
        filters.maxUnlimited = true
      else
        filters.maxUnlimited = false
        filters.maxPrice = parsed
      end
    else
      filters.minPrice = parsed or 0
    end
    if ctx and ctx.PriceSlider then
      ctx.PriceSlider.setValues(filters.minPrice, filters.maxPrice, filters.maxUnlimited ~= false)
    end
    cancelPriceDebounce()
    priceDebounce = scheduleEvent(function()
      priceDebounce = nil
      if ctx and ctx.onFilterChange then
        ctx.onFilterChange(false)
      end
    end, 150)
  end
  edit.onFocusChange = function(_, focused)
    if not ctx then return end
    if focused then ctx.unbindWalkKeys() else ctx.bindWalkKeys() end
  end
  local origKeyPress = edit.onKeyPress
  edit.onKeyPress = function(widget, keyCode, modifiers)
    if keyCode == KeyEscape then
      defocusEdit(widget)
      if ctx then ctx.bindWalkKeys() end
      return true
    end
    if ctx then ctx.unbindWalkKeys() end
    if origKeyPress then
      return origKeyPress(widget, keyCode, modifiers)
    end
    return false
  end
end

function M.syncFromFilters(filters)
  if not panel or panel:isDestroyed() or not filters then
    return
  end
  suppressSync = true
  if traderCombo then
    traderCombo:setCurrentOption(filters.trader or 'No Trader Selected', true)
  end
  if sortCombo then
    sortCombo:setCurrentOption(filters.sortBy or 'Name (A-Z)', true)
  end
  updateSegmentButtons(filters)
  if minPriceEdit then
    minPriceEdit:setText(formatEditPrice(filters.minPrice or 0))
  end
  if maxPriceEdit then
    if filters.maxUnlimited ~= false then
      maxPriceEdit:setText('')
    else
      maxPriceEdit:setText(formatEditPrice(filters.maxPrice or 0))
    end
  end
  for i = 1, #CHECKBOX_FIELDS do
    local spec = CHECKBOX_FIELDS[i]
    local cb = checkWidgets[spec.field]
    if cb then
      cb:setChecked(filters[spec.field] == true)
    end
  end
  if ctx and ctx.PriceSlider then
    ctx.PriceSlider.setValues(filters.minPrice or 0, filters.maxPrice, filters.maxUnlimited ~= false)
  end
  suppressSync = false
end

function M.updateDynamicMax(dynamicMax, formattedLabel)
  if ctx and ctx.PriceSlider then
    ctx.PriceSlider.setDynamicMax(dynamicMax, formattedLabel)
  end
end

function M.getWidth()
  if panel and not panel:isDestroyed() then
    return panel:getWidth()
  end
  return 204
end

function M.syncPosition(mainWindow)
  if not panel or panel:isDestroyed() or not mainWindow or mainWindow:isDestroyed() then
    return
  end
  panel:breakAnchors()
  local h = mainWindow:getHeight()
  if h and h > 0 then
    panel:setHeight(h)
  end
  local rootW = (rootWidget and rootWidget:getWidth()) or 1920
  local desiredX = mainWindow:getX() + mainWindow:getWidth()
  local maxX = math.max(0, rootW - panel:getWidth())
  panel:setPosition({ x = math.min(desiredX, maxX), y = mainWindow:getY() })
end

function M.ensureCreated(callbacks)
  ctx = callbacks
  if panel and not panel:isDestroyed() then
    return panel
  end

  panel = g_ui.createWidget('BarbelStashFiltersWindow', rootWidget)
  if not panel then
    return nil
  end
  panel.onEscape = function()
    if ctx and ctx.onEscape then ctx.onEscape() end
  end

  traderCombo = panel:recursiveGetChildById('traderCombo')
  sortCombo = panel:recursiveGetChildById('sortCombo')
  priceMarketBtn = panel:recursiveGetChildById('priceMarketBtn')
  priceNpcBtn = panel:recursiveGetChildById('priceNpcBtn')
  valueTotalBtn = panel:recursiveGetChildById('valueTotalBtn')
  valueSingleBtn = panel:recursiveGetChildById('valueSingleBtn')
  minPriceEdit = panel:recursiveGetChildById('minPriceEdit')
  maxPriceEdit = panel:recursiveGetChildById('maxPriceEdit')

  local collapseBtn = panel:getChildById('collapseBtn')
  if collapseBtn then
    collapseBtn.onClick = function()
      if ctx and ctx.onCollapseClick then ctx.onCollapseClick() end
    end
  end

  if traderCombo and ctx.DataProvider then
    local sellers = ctx.DataProvider.SELLERS
    for i = 1, #sellers do
      traderCombo:addOption(sellers[i])
    end
    traderCombo.onOptionChange = function(_, text)
      if suppressSync then return end
      local filters = ctx.getFilters()
      if filters then filters.trader = text end
      ctx.onFilterChange(true)
    end
    attachWideScrollPopup(traderCombo)
  end

  if sortCombo and ctx.FilterEngine then
    local order = ctx.FilterEngine.SORT_ORDER
    for i = 1, #order do
      sortCombo:addOption(order[i])
    end
    sortCombo.onOptionChange = function(_, text)
      if suppressSync then return end
      local filters = ctx.getFilters()
      if filters then filters.sortBy = text end
      ctx.onFilterChange(false)
    end
    attachWideScrollPopup(sortCombo)
  end

  local function setPriceSource(src)
    local filters = ctx.getFilters()
    if not filters or filters.priceSource == src then
      updateSegmentButtons(filters)
      return
    end
    filters.priceSource = src
    updateSegmentButtons(filters)
    ctx.onFilterChange(true)
  end

  local function setValueMode(mode)
    local filters = ctx.getFilters()
    if not filters or filters.valueMode == mode then
      updateSegmentButtons(filters)
      return
    end
    filters.valueMode = mode
    updateSegmentButtons(filters)
    ctx.onFilterChange(true)
  end

  if priceMarketBtn then priceMarketBtn.onClick = function() setPriceSource('market') end end
  if priceNpcBtn then priceNpcBtn.onClick = function() setPriceSource('npc') end end
  if valueTotalBtn then valueTotalBtn.onClick = function() setValueMode('total') end end
  if valueSingleBtn then valueSingleBtn.onClick = function() setValueMode('single') end end

  bindPriceEdit(minPriceEdit, false)
  bindPriceEdit(maxPriceEdit, true)

  if ctx.PriceSlider then
    ctx.PriceSlider.attach({
      track = panel:recursiveGetChildById('sliderTrack'),
      fill = panel:recursiveGetChildById('sliderFill'),
      minThumb = panel:recursiveGetChildById('minThumb'),
      maxThumb = panel:recursiveGetChildById('maxThumb'),
      maxLabel = panel:recursiveGetChildById('sliderMaxLabel'),
    }, {
      onPreview = function(minVal, maxVal, isUnlimited)
        local filters = ctx.getFilters()
        if filters then
          filters.minPrice = minVal
          filters.maxUnlimited = isUnlimited
          if not isUnlimited then
            filters.maxPrice = maxVal
          end
        end
        suppressSync = true
        if minPriceEdit then minPriceEdit:setText(formatEditPrice(minVal)) end
        if maxPriceEdit then
          maxPriceEdit:setText(isUnlimited and '' or formatEditPrice(maxVal))
        end
        suppressSync = false
      end,
      onCommit = function()
        ctx.onFilterChange(false)
      end,
    })
  end

  checkWidgets = {}
  for i = 1, #CHECKBOX_FIELDS do
    local spec = CHECKBOX_FIELDS[i]
    local cb = panel:recursiveGetChildById(spec.id)
    if cb then
      checkWidgets[spec.field] = cb
      cb.onCheckChange = function(_, checked)
        if suppressSync then return end
        local filters = ctx.getFilters()
        if filters then filters[spec.field] = checked == true end
        ctx.onFilterChange(false)
      end
    end
  end

  local saveBtn = panel:recursiveGetChildById('saveFiltersBtn')
  if saveBtn then
    saveBtn.onClick = function()
      if ctx and ctx.onSaveFilters then ctx.onSaveFilters() end
    end
  end
  local clearBtn = panel:recursiveGetChildById('clearFiltersBtn')
  if clearBtn then
    clearBtn.onClick = function()
      if ctx and ctx.onClearFilters then ctx.onClearFilters() end
    end
  end

  if ctx.getFilters then
    M.syncFromFilters(ctx.getFilters())
  end
  panel:hide()
  return panel
end

function M.show(mainWindow)
  if not panel or panel:isDestroyed() then return end
  M.syncPosition(mainWindow)
  panel:show()
  panel:raise()
end

function M.raise()
  if panel and not panel:isDestroyed() and panel:isVisible() then
    panel:raise()
  end
end

function M.hide()
  cancelPriceDebounce()
  if minPriceEdit and not minPriceEdit:isDestroyed() and minPriceEdit:isFocused() then defocusEdit(minPriceEdit) end
  if maxPriceEdit and not maxPriceEdit:isDestroyed() and maxPriceEdit:isFocused() then defocusEdit(maxPriceEdit) end
  if panel and not panel:isDestroyed() then
    panel:hide()
  end
end

function M.isVisible()
  return panel ~= nil and not panel:isDestroyed() and panel:isVisible()
end

function M.hasFocusedInput()
  return (minPriceEdit and not minPriceEdit:isDestroyed() and minPriceEdit:isFocused())
      or (maxPriceEdit and not maxPriceEdit:isDestroyed() and maxPriceEdit:isFocused())
      or false
end

function M.clearFocusedInput()
  if minPriceEdit and not minPriceEdit:isDestroyed() and minPriceEdit:isFocused() then
    defocusEdit(minPriceEdit)
  end
  if maxPriceEdit and not maxPriceEdit:isDestroyed() and maxPriceEdit:isFocused() then
    defocusEdit(maxPriceEdit)
  end
end

function M.destroy()
  cancelPriceDebounce()
  if ctx and ctx.PriceSlider then
    ctx.PriceSlider.detach()
  end
  if panel and not panel:isDestroyed() then
    panel:destroy()
  end
  panel = nil
  traderCombo = nil
  sortCombo = nil
  priceMarketBtn = nil
  priceNpcBtn = nil
  valueTotalBtn = nil
  valueSingleBtn = nil
  minPriceEdit = nil
  maxPriceEdit = nil
  checkWidgets = {}
  ctx = nil
end

return M
