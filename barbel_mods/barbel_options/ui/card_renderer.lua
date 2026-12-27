-- Renderer kart-ramek w prawym panelu z auto-ukrywaniem scrollbara i hostowaniem paneli zewnetrznych.

local RowFactory = dofile('row_factory.lua')

local M = {}

local cardsScrollArea = nil
local contentScrollBar = nil
local customPanelHost = nil
local optionDefs = nil
local registry = nil
local valueReader = nil
local valueWriter = nil
local colorPicker = nil
local rowRegistry = {}
local cardEntries = {}
local hostedExternalPanel = nil
local hostedExternalOrigParent = nil
local syncing = false
local scrollCheckEvent = nil

-- padding karty window_new: padding-top (22) + padding-bottom (8) = 30
local CARD_CHROME_H = 30
local ROW_SPACING = 4
local CARD_SPACING = 8

local function getVal(opt)
  if valueReader then
    return valueReader(opt)
  end
  if type(opt.get) == 'function' then
    return opt.get()
  end
  if optionDefs then
    return optionDefs.readValue(opt.id)
  end
  return nil
end

local function setVal(opt, val)
  if syncing then return end
  if valueWriter then
    valueWriter(opt, val)
    return
  end
  if type(opt.set) == 'function' then
    opt.set(val)
    return
  end
  if optionDefs then
    optionDefs.writeValue(opt.id, val)
  end
end

local function computeTotalCardsHeight()
  local total = 0
  local visibleCards = 0
  for i = 1, #cardEntries do
    local ce = cardEntries[i]
    if ce.card and not ce.card:isDestroyed() then
      local bodyH = 0
      local visibleRows = 0
      for r = 1, #ce.rows do
        local re = ce.rows[r]
        if re.row and not re.row:isDestroyed() and re.row:isVisible() then
          bodyH = bodyH + (re.baseHeight or 20)
          visibleRows = visibleRows + 1
        end
      end
      if visibleRows > 1 then
        bodyH = bodyH + (visibleRows - 1) * ROW_SPACING
      end
      if ce.body and not ce.body:isDestroyed() then
        ce.body:setHeight(bodyH)
      end
      local cardH = CARD_CHROME_H + bodyH
      ce.card:setHeight(cardH)
      total = total + cardH
      visibleCards = visibleCards + 1
    end
  end
  if visibleCards > 1 then
    total = total + (visibleCards - 1) * CARD_SPACING
  end
  return total
end

local function updateRightScrollVisibility()
  if not cardsScrollArea or cardsScrollArea:isDestroyed() or not contentScrollBar or contentScrollBar:isDestroyed() then
    return
  end

  if not cardsScrollArea:isVisible() then
    contentScrollBar:setVisible(false)
    return
  end

  local totalH = computeTotalCardsHeight()
  local viewH = cardsScrollArea:getHeight()
  local needsScroll = (viewH > 0) and (totalH > viewH)

  contentScrollBar:setVisible(needsScroll)
  if needsScroll then
    cardsScrollArea:addAnchor(AnchorRight, 'contentScrollBar', AnchorLeft)
    cardsScrollArea:setMarginRight(6)
  else
    cardsScrollArea:addAnchor(AnchorRight, 'parent', AnchorRight)
    cardsScrollArea:setMarginRight(0)
  end
end

local function scheduleScrollUpdate()
  if scrollCheckEvent then
    removeEvent(scrollCheckEvent)
    scrollCheckEvent = nil
  end
  scrollCheckEvent = scheduleEvent(function()
    scrollCheckEvent = nil
    updateRightScrollVisibility()
  end, 15)
end

local function updateRowDependencies()
  for _, entry in pairs(rowRegistry) do
    local opt = entry.opt
    local row = entry.row
    if row and not row:isDestroyed() then
      if opt.forceCheckedWhen then
        local depVal = getVal(opt.forceCheckedWhen.key)
        local forced = (depVal == opt.forceCheckedWhen.equals)
        row:setEnabled(not forced)
        if entry.control and not entry.control:isDestroyed() and opt.type == 'checkbox' then
          local prevSync = syncing
          syncing = true
          entry.control:setChecked(forced or (getVal(opt) == true))
          syncing = prevSync
        end
      elseif opt.dependsOn then
        local depVal = getVal(opt.dependsOn.key)
        if opt.dependsOn.field and type(depVal) == 'table' then
          depVal = depVal[opt.dependsOn.field]
        end
        row:setEnabled(depVal == opt.dependsOn.equals)
      end
      if opt.visibleWhen then
        local depVal = getVal(opt.visibleWhen.key)
        local vis = (depVal == opt.visibleWhen.equals)
        row:setVisible(vis)
        row:setHeight(vis and entry.baseHeight or 0)
      end
    end
  end
  updateRightScrollVisibility()
end

function M.releaseHostedPanel()
  if hostedExternalPanel and not hostedExternalPanel:isDestroyed() then
    hostedExternalPanel:hide()
    if hostedExternalOrigParent and not hostedExternalOrigParent:isDestroyed() then
      pcall(function()
        hostedExternalPanel:setParent(hostedExternalOrigParent)
      end)
    end
  end
  hostedExternalPanel = nil
  hostedExternalOrigParent = nil
end

function M.init(cardsArea, scrollBar, customHost, defsModule, registryModule, reader, writer, colorPickerModule)
  cardsScrollArea = cardsArea
  contentScrollBar = scrollBar
  customPanelHost = customHost
  optionDefs = defsModule
  registry = registryModule
  valueReader = reader
  valueWriter = writer
  colorPicker = colorPickerModule
  rowRegistry = {}
  cardEntries = {}

  if cardsScrollArea then
    cardsScrollArea.onGeometryChange = function()
      updateRightScrollVisibility()
    end
  end
end

function M.renderTarget(target, nativePanels)
  if not cardsScrollArea or cardsScrollArea:isDestroyed() then
    return
  end

  if colorPicker then
    colorPicker.close()
  end
  M.releaseHostedPanel()
  cardsScrollArea:destroyChildren()
  if customPanelHost and not customPanelHost:isDestroyed() then
    customPanelHost:destroyChildren()
    customPanelHost:hide()
  end
  rowRegistry = {}
  cardEntries = {}

  if not target then return end

  local extPanel = target.externalPanel
  if not extPanel and target.nativePanelKey and nativePanels then
    extPanel = nativePanels[target.nativePanelKey]
  end

  if extPanel and not extPanel:isDestroyed() and customPanelHost then
    cardsScrollArea:hide()
    if contentScrollBar and not contentScrollBar:isDestroyed() then
      contentScrollBar:setVisible(false)
    end
    hostedExternalPanel = extPanel
    hostedExternalOrigParent = extPanel:getParent()
    pcall(function()
      extPanel:setParent(customPanelHost)
      extPanel:breakAnchors()
      extPanel:fill('parent')
      extPanel:setVisible(true)
      extPanel:show()
      extPanel:raise()
    end)
    customPanelHost:setVisible(true)
    customPanelHost:show()
    if type(target.onShow) == 'function' then
      pcall(target.onShow)
    end
    return
  end

  if type(target.customBuilder) == 'function' and customPanelHost then
    cardsScrollArea:hide()
    if contentScrollBar and not contentScrollBar:isDestroyed() then
      contentScrollBar:setVisible(false)
    end
    customPanelHost:setVisible(true)
    customPanelHost:show()
    local ok, err = xpcall(function() target.customBuilder(customPanelHost) end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelOptions] Blad customBuilder dla ' .. tostring(target.id) .. ':\n' .. tostring(err))
    end
    return
  end

  cardsScrollArea:show()
  local rowCtx = {
    getVal = getVal,
    setVal = setVal,
    setSyncing = function(v) syncing = v end,
    rowRegistry = rowRegistry,
    updateDependencies = updateRowDependencies,
    colorPicker = colorPicker,
  }

  local groups = registry.getSortedGroups(target)
  for g = 1, #groups do
    local grp = groups[g]
    local opts = registry.getSortedOptions(grp)
    if #opts > 0 then
      local card = g_ui.createWidget('BarbelOptionsCard', cardsScrollArea)
      card:setId('card_' .. grp.id)
      local titleLbl = card:getChildById('cardTitle')
      local body = card:getChildById('cardBody')
      if titleLbl then
        titleLbl:setText(grp.title)
      end

      local rows = {}
      if body then
        for o = 1, #opts do
          local rWidget, rowH = RowFactory.buildRow(body, opts[o], rowCtx)
          if rWidget then
            rows[#rows + 1] = { row = rWidget, baseHeight = rowH or 20 }
          end
        end
      end
      cardEntries[#cardEntries + 1] = { card = card, body = body, rows = rows }
    end
  end

  updateRowDependencies()
  scheduleScrollUpdate()
end

M.renderSubcategory = M.renderTarget

function M.refreshValues()
  syncing = true
  for _, entry in pairs(rowRegistry) do
    local opt = entry.opt
    local ctrl = entry.control
    local cur = getVal(opt)
    if ctrl and not ctrl:isDestroyed() then
      if opt.type == 'checkbox' then
        ctrl:setChecked(cur == true)
      elseif opt.type == 'combobox' and cur ~= nil then
        ctrl:setCurrentOptionByData(cur, true)
      elseif opt.type == 'slider' and cur ~= nil then
        ctrl:setValue(tonumber(cur) or (opt.min or 0))
        if entry.label and not entry.label:isDestroyed() then
          local txt = type(opt.format) == 'function' and opt.format(cur) or string.format('%s: %d', opt.label or opt.id, cur)
          entry.label:setText(txt)
        end
      elseif opt.type == 'color' and colorPicker then
        colorPicker.applySwatch(ctrl, cur)
      elseif opt.type == 'color_toggle' then
        local isEn = type(cur) == 'table' and (cur.enabled == true) or false
        local hex = type(cur) == 'table' and cur.color or '#FFFFFF'
        ctrl:setChecked(isEn)
        if entry.swatch and not entry.swatch:isDestroyed() then
          if colorPicker then
            colorPicker.applySwatch(entry.swatch, hex)
          end
          entry.swatch:setEnabled(isEn)
        end
      end
    end
    if opt.type == 'custom' and type(opt.refresh) == 'function' then
      pcall(opt.refresh, entry.row, cur)
    end
  end
  syncing = false
  updateRowDependencies()
end

function M.terminate()
  if colorPicker then
    colorPicker.close()
  end
  if scrollCheckEvent then
    removeEvent(scrollCheckEvent)
    scrollCheckEvent = nil
  end
  M.releaseHostedPanel()
  if cardsScrollArea and not cardsScrollArea:isDestroyed() then
    cardsScrollArea.onGeometryChange = nil
    cardsScrollArea:destroyChildren()
  end
  if customPanelHost and not customPanelHost:isDestroyed() then
    customPanelHost:destroyChildren()
  end
  cardsScrollArea = nil
  contentScrollBar = nil
  customPanelHost = nil
  optionDefs = nil
  registry = nil
  valueReader = nil
  valueWriter = nil
  colorPicker = nil
  rowRegistry = {}
  cardEntries = {}
end

return M
