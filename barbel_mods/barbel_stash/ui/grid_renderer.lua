-- Renderowanie siatki przedmiotow Stasha (ObjectPool + batch scroll + tooltip + menu PPM).

local M = {}

local CELL_SIZE = 36

local ctx = nil
local itemsPanel = nil
local scrollbar = nil
local poolBin = nil
local itemBoxPool = nil
local batchSize = 260
local scrollThreshold = CELL_SIZE * 3
local loadedCount = 0
local selectedBox = nil
local currentEntries = {}

local function buildItemTooltip(entry)
  local meta = entry.meta
  local name = (meta and #meta.name > 0) and meta.name or 'Loading...'
  local fmt = ctx.FilterEngine.formatNumber
  local filters = ctx.getFilters()
  local traderKey = ctx.DataProvider.normalizeTraderKey(filters.trader)
  local npcUnit = ctx.DataProvider.getNpcPriceForTrader(meta, traderKey)
  local marketUnit = (meta and meta.marketPrice) or 0
  local totalWeight = (meta and meta.weightOz or 0) * entry.amount

  local lines = {
    'Name: ' .. name,
    'Count: ' .. fmt(entry.amount),
  }
  if totalWeight > 0 then
    lines[#lines + 1] = 'Weight: ' .. ctx.FilterEngine.formatWeight(totalWeight)
  end
  if marketUnit > 0 then
    lines[#lines + 1] = string.format('Market: %s gp (%s gp each)', fmt(marketUnit * entry.amount), fmt(marketUnit))
  else
    lines[#lines + 1] = 'Market: 0 gp'
  end
  if npcUnit > 0 then
    lines[#lines + 1] = string.format('NPC: %s gp (%s gp each)', fmt(npcUnit * entry.amount), fmt(npcUnit))
  else
    lines[#lines + 1] = 'NPC: 0 gp'
  end
  if meta and meta.isDeliveryPool then
    local activeDeliv = ctx.DataProvider.getActiveDeliveryInfo(entry.itemId)
    if activeDeliv then
      lines[#lines + 1] = string.format('Active Weekly Delivery: %d / %d%s',
        tonumber(activeDeliv.owned) or 0,
        tonumber(activeDeliv.amount) or 0,
        activeDeliv.claimed and ' (Claimed)' or '')
    else
      lines[#lines + 1] = 'Delivery Pool Item'
    end
  end
  return table.concat(lines, '\n')
end

local function openInMarket(itemId, thingType)
  local xmMod = modules.game_xxxmarket
  local xxxMarket = (xmMod and xmMod.XxxMarket) or xmMod
  if xxxMarket and xxxMarket.isActive and xxxMarket.isActive() and xxxMarket.showItem then
    if ctx.suspendForMarket then
      ctx.suspendForMarket()
    else
      ctx.closeStash()
    end
    xxxMarket.showItem(itemId)
    return
  end
  local market = modules.game_market
  if not market or not market.onShowRedirect or not thingType then
    return
  end
  if ctx.suspendForMarket then
    ctx.suspendForMarket()
  else
    ctx.closeStash()
  end
  market.onMarketEnter({}, 0, 0, 0)
  ctx.controller:scheduleEvent(function()
    market.onShowRedirect(thingType)
  end, 100, 'barbelStashShowMarket')
end

local function onStashItemBoxMousePress(itemBox, _, mouseButton)
  if mouseButton ~= MouseLeftButton or not itemBox.itemId then
    return false
  end
  if g_keyboard.isCtrlPressed() then
    return false
  end
  if selectedBox and selectedBox ~= itemBox then
    selectedBox:setChecked(false)
  end
  selectedBox = itemBox
  itemBox:setChecked(true)
  ctx.prepareWithdraw(itemBox.itemId, itemBox.amount)
  return true
end

local function onStashItemMouseRelease(itemWidget, mousePos, mouseButton)
  if mouseButton ~= MouseRightButton and not (mouseButton == MouseLeftButton and g_keyboard.isCtrlPressed()) then
    return false
  end
  local itemBox = itemWidget.itemBox
  if not itemBox or not itemBox.itemId then
    return false
  end

  local itemId = itemBox.itemId
  local amount = itemBox.amount
  local name = itemBox.name
  local thingType = itemBox.thingType
  local isPinned = ctx.isPinned(itemId)

  local menu = g_ui.createWidget('PopupMenu')
  menu:setGameMenu(true)
  menu:addOption(tr('Retrieve'), function()
    ctx.prepareWithdraw(itemId, amount)
  end)
  menu:addSeparator()
  menu:addOption(isPinned and tr('Remove from Favourites') or tr('Add to Favourites'), function()
    ctx.togglePinned(itemId)
  end)
  menu:addSeparator()
  menu:addOption(tr('Cyclopedia'), function()
    local cyc = modules.game_cyclopedia
    if not cyc then
      return
    end
    if cyc.controllerCyclopedia and cyc.controllerCyclopedia.ui and cyc.controllerCyclopedia.ui:isVisible() then
      cyc.SelectWindow('items', false)
    else
      cyc.show('items')
    end
    ctx.closeStash()
    ctx.controller:scheduleEvent(function()
      if cyc.Cyclopedia and cyc.Cyclopedia.ItemSearch then
        cyc.Cyclopedia.ItemSearch(name, false)
      end
    end, 100, 'barbelStashShowCyclopedia')
  end)
  if thingType and thingType:isMarketable() then
    menu:addSeparator()
    menu:addOption(tr('Show in Market'), function()
      openInMarket(itemId, thingType)
    end)
  end
  local moduleQuickLoot = modules.game_quickloot
  if moduleQuickLoot and moduleQuickLoot.QuickLoot then
    menu:addSeparator()
    if not moduleQuickLoot.QuickLoot.lootExists(itemId) then
      menu:addOption(tr('Add to Loot List'), function()
        moduleQuickLoot.QuickLoot.addLootList(itemId)
        ctx.refreshView()
      end)
    else
      menu:addOption(tr('Remove from Loot List'), function()
        moduleQuickLoot.QuickLoot.removeLootList(itemId)
        ctx.refreshView()
      end)
    end
  end
  menu:display(mousePos)
  return true
end

local function createPooledItemBox()
  local itemBox = g_ui.createWidget('BarbelStashItemBox', poolBin)
  local itemWidget = itemBox:getChildById('item')
  itemBox.itemWidget = itemWidget
  itemWidget.itemBox = itemBox
  itemBox.onMousePress = onStashItemBoxMousePress
  itemWidget.onMouseRelease = onStashItemMouseRelease
  return itemBox
end

local function createItemBox(entry)
  local itemBox = itemBoxPool:get()
  itemBox:setParent(itemsPanel)
  local meta = entry.meta
  local itemWidget = itemBox.itemWidget or itemBox:getChildById('item')
  itemBox.itemId = entry.itemId
  itemBox.amount = entry.amount
  itemBox.name = meta.name
  itemBox.thingType = meta.thingType
  itemWidget:setItemId(entry.itemId)
  itemWidget:setDisplayCount(entry.amount)
  if ItemsDatabase and ItemsDatabase.setRarityItem then
    ItemsDatabase.setRarityItem(itemWidget, entry.itemId)
  end
  itemBox:setTooltip(buildItemTooltip(entry))
  if ctx.onRenderItemBox then
    ctx.onRenderItemBox(itemBox, entry)
  end
end

local function loadNextBatch()
  local total = #currentEntries
  if loadedCount >= total then
    return
  end
  local limit = math.min(total, loadedCount + batchSize)
  for i = loadedCount + 1, limit do
    createItemBox(currentEntries[i])
  end
  loadedCount = limit
end

local function onItemsPanelScroll(_, offset)
  if loadedCount >= #currentEntries or not scrollbar then
    return
  end
  local maxScroll = scrollbar:getMaximum()
  if offset.y >= maxScroll - scrollThreshold then
    loadNextBatch()
  end
end

function M.attach(window, panel, sb, callbacks)
  ctx = callbacks
  itemsPanel = panel
  scrollbar = sb
  loadedCount = 0
  selectedBox = nil
  currentEntries = {}

  poolBin = g_ui.createWidget('UIWidget', window)
  poolBin:hide()
  poolBin:setWidth(0)
  poolBin:setHeight(0)

  itemBoxPool = ObjectPool.new(createPooledItemBox, function(itemBox)
    itemBox:setChecked(false)
    itemBox:setTooltip('')
    itemBox.itemId = nil
    itemBox.amount = nil
    itemBox.name = nil
    itemBox.thingType = nil
    if ctx and ctx.onResetItemBox then
      ctx.onResetItemBox(itemBox)
    end
    itemBox:setParent(poolBin)
  end)

  if itemsPanel then
    itemsPanel.onScrollChange = onItemsPanelScroll
    local cols = math.max(1, math.floor(itemsPanel:getWidth() / CELL_SIZE))
    local rows = math.max(1, math.floor(itemsPanel:getHeight() / CELL_SIZE))
    batchSize = cols * (rows + 1)
    scrollThreshold = CELL_SIZE * 3
  end
end

function M.render(entries)
  currentEntries = entries or {}
  if itemsPanel and itemBoxPool then
    while itemsPanel:getChildCount() > 0 do
      itemBoxPool:release(itemsPanel:getChildByIndex(1))
    end
  end
  selectedBox = nil
  loadedCount = 0
  loadNextBatch()
  if scrollbar then
    scrollbar:setValue(0)
  end
end

function M.detach()
  itemBoxPool = nil
  poolBin = nil
  itemsPanel = nil
  scrollbar = nil
  selectedBox = nil
  loadedCount = 0
  currentEntries = {}
  ctx = nil
end

return M
