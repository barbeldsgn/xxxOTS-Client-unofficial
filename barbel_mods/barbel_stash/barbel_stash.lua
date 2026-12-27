-- Modul: barbel_stash (przebudowane okno Supply Stash z filtrami, kategoriami, cenami i badge'ami)
-- Podpliki:
--   core/settings.lua       - zapis/odczyt ustawien i pinnedItems per postac (JSON + .bak)
--   core/data_provider.lua  - indeksy BarbelWiki (Lolek, God Narox, wagi, Delivery, EQ) + cache metadanych
--   core/filter_engine.lua  - filtrowanie, 12 sortowan, liczniki zakladek i podsumowanie
--   ui/grid_renderer.lua    - siatka przedmiotow (ObjectPool, batch scroll, tooltip, menu PPM)
--   ui/categories_panel.lua - lewy dokowany panel Categories + kontekstowy Equipable Filter (+ .otui)
--   ui/filters_panel.lua    - prawy dokowany panel Filters (Trader, Sort By, checkboxy, Save/Clear) (+ .otui)
--   ui/price_slider.lua     - dwuuchwytowy dynamiczny suwak ceny (0%..99% krzywa potegowa, 100% bez limitu)
--   ui/badges.lua           - znaczniki 10x10 px (Pinned, Delivery, Imbuement, NPC z wykluczeniem)
--   ui/withdraw_modal.lua   - modal wyboru ilosci przy wyplacie ze Stasha (+ ui/withdraw_modal.otui)
--   hooks/container_badges.lua - defensywny hook na game_containers (Delivery/Imbuement, bez Tier > 0)

local function safeDofile(relPath)
  local ok, res = xpcall(function() return dofile(relPath) end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelStash] Blad ladowania ' .. tostring(relPath) .. ':\n' .. tostring(res))
    return nil
  end
  return res
end

local Settings = safeDofile('core/settings.lua')
local DataProvider = safeDofile('core/data_provider.lua')
local FilterEngine = safeDofile('core/filter_engine.lua')
local GridRenderer = safeDofile('ui/grid_renderer.lua')
local CategoriesPanel = safeDofile('ui/categories_panel.lua')
local FiltersPanel = safeDofile('ui/filters_panel.lua')
local PriceSlider = safeDofile('ui/price_slider.lua')
local Badges = safeDofile('ui/badges.lua')
local WithdrawModal = safeDofile('ui/withdraw_modal.lua')
local ContainerBadges = safeDofile('hooks/container_badges.lua')

local controller = Controller:new()

local SUMMARY_ICON_MAP = {
  { id = 'iconStacks', custom = '/mods/barbel_mods/barbel_stash/images/summary/icon_stacks.png', fallback = '/images/icons/icon-lootanalyser-widget' },
  { id = 'iconWeight', custom = '/mods/barbel_mods/barbel_stash/images/summary/icon_weight.png', fallback = '/modules/game_itemtooltip/images/st_weight' },
  { id = 'iconMarket', custom = '/mods/barbel_mods/barbel_stash/images/summary/icon_market.png', fallback = '/images/game/prey/prey_gold' },
  { id = 'iconNpc',    custom = '/mods/barbel_mods/barbel_stash/images/summary/icon_npc.png',    fallback = '/images/game/battle/icon-battlelist-npc' },
}

local W = {
  window = nil,
  searchEdit = nil,
  clearSearchBtn = nil,
  categoriesToggleBtn = nil,
  filtersToggleBtn = nil,
  tabs = {},
  summary = {},
}

local state = {
  playerName = nil,
  settings = nil,
  pinnedLookup = {},
  stashEntries = {},
  stashList = {},
  filteredList = {},
  activeTab = 'all',
  categoryFilter = 'all',
  isEquipableCategory = false,
  searchText = '',
  walkKeysUnbound = false,
  openPos = nil,
  suspended = false,
  suspendedCatOpen = false,
  suspendedFltOpen = false,
}

local searchDebounce = nil
local resumeWatchEvent = nil
local clampingLayout = false
local escapeBound = false
local refreshView = nil
local prepareWithdraw = nil
local suspendForExternal = nil

local escapeHandler = function()
  local inputMod = g_modules and g_modules.getModule('barbel_input')
  if inputMod and inputMod:isLoaded() then
    return
  end
  if onStashEscape then
    onStashEscape()
  end
end

local function bindStashEscape()
  if escapeBound then return end
  escapeBound = true
  g_keyboard.bindKeyDown('Escape', escapeHandler)
  local gameRoot = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  if gameRoot then
    g_keyboard.bindKeyDown('Escape', escapeHandler, gameRoot)
  end
end

local function unbindStashEscape()
  if not escapeBound then return end
  escapeBound = false
  g_keyboard.unbindKeyDown('Escape', escapeHandler)
  local gameRoot = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  if gameRoot then
    g_keyboard.unbindKeyDown('Escape', escapeHandler, gameRoot)
  end
end

local function unbindWalkKeys()
  if state.walkKeysUnbound then
    return
  end
  local gameWalk = modules and modules.game_walk
  if not gameWalk then
    return
  end
  state.walkKeysUnbound = true
  gameWalk.unbindWalkKey('W')
  gameWalk.unbindWalkKey('D')
  gameWalk.unbindWalkKey('S')
  gameWalk.unbindWalkKey('A')
  gameWalk.unbindWalkKey('E')
  gameWalk.unbindWalkKey('Q')
  gameWalk.unbindWalkKey('C')
  gameWalk.unbindWalkKey('Z')
  gameWalk.unbindTurnKey('Control+W')
  gameWalk.unbindTurnKey('Control+D')
  gameWalk.unbindTurnKey('Control+S')
  gameWalk.unbindTurnKey('Control+A')
end

local function bindWalkKeys()
  if not state.walkKeysUnbound then
    return
  end
  state.walkKeysUnbound = false
  local gameWalk = modules and modules.game_walk
  if not gameWalk then
    return
  end
  gameWalk.bindWalkKey('W', North)
  gameWalk.bindWalkKey('D', East)
  gameWalk.bindWalkKey('S', South)
  gameWalk.bindWalkKey('A', West)
  gameWalk.bindWalkKey('E', NorthEast)
  gameWalk.bindWalkKey('Q', NorthWest)
  gameWalk.bindWalkKey('C', SouthEast)
  gameWalk.bindWalkKey('Z', SouthWest)
  gameWalk.bindTurnKey('Control+W', North)
  gameWalk.bindTurnKey('Control+D', East)
  gameWalk.bindTurnKey('Control+S', South)
  gameWalk.bindTurnKey('Control+A', West)
end

local function getCurrentPlayerName()
  local player = g_game and g_game.getLocalPlayer and g_game.getLocalPlayer()
  if player and player.getName then
    local name = player:getName()
    if type(name) == 'string' and name ~= '' then
      return name
    end
  end
  return nil
end

local function loadPlayerSettings()
  local name = getCurrentPlayerName()
  state.playerName = name
  if not Settings then
    return
  end
  local loaded = Settings.loadForPlayer(name)
  state.settings = loaded
  state.pinnedLookup = Settings.buildPinnedLookup(loaded)
end

local function savePlayerSettings()
  if not Settings or not state.settings then
    return
  end
  local ok, err = Settings.saveForPlayer(state.playerName or getCurrentPlayerName(), state.settings)
  if not ok then
    g_logger.warning('[BarbelStash] Blad zapisu ustawien: ' .. tostring(err))
  end
end

local function cancelSearchDebounce()
  if searchDebounce then
    removeEvent(searchDebounce)
    searchDebounce = nil
  end
end

local function cancelResumeWatch()
  if resumeWatchEvent then
    removeEvent(resumeWatchEvent)
    resumeWatchEvent = nil
  end
  state.suspended = false
end

local function updateTabButtons()
  if not W.window or not FilterEngine then
    return
  end
  local counts = FilterEngine.computeTabCounts(state.stashList, state.pinnedLookup)
  local fmt = FilterEngine.formatNumber
  if W.tabs.all then
    W.tabs.all:setText('All Items (' .. fmt(counts.all) .. ')')
    W.tabs.all:setChecked(state.activeTab == 'all')
  end
  if W.tabs.pinned then
    W.tabs.pinned:setText('Favourites (' .. fmt(counts.pinned) .. ')')
    W.tabs.pinned:setChecked(state.activeTab == 'pinned')
  end
  if W.tabs.delivery then
    W.tabs.delivery:setText('Delivery (' .. fmt(counts.delivery) .. ')')
    W.tabs.delivery:setChecked(state.activeTab == 'delivery')
  end
  if W.tabs.imbuements then
    W.tabs.imbuements:setText('Imbuements (' .. fmt(counts.imbuements) .. ')')
    W.tabs.imbuements:setChecked(state.activeTab == 'imbuements')
  end
end

local function updateSummaryBar()
  if not W.window or not FilterEngine or not DataProvider then
    return
  end
  local filters = state.settings and state.settings.filters or {}
  local traderKey = DataProvider.normalizeTraderKey(filters.trader)
  local s = FilterEngine.computeSummary(state.filteredList, DataProvider, traderKey)
  local fmt = FilterEngine.formatNumber

  if W.summary.stacks then W.summary.stacks:setText(fmt(s.stacks) .. ' Stacks') end
  if W.summary.items then W.summary.items:setText(fmt(s.items) .. ' Items') end
  if W.summary.weight then W.summary.weight:setText(FilterEngine.formatWeight(s.weightOz)) end
  if W.summary.market then W.summary.market:setText('Market: ' .. fmt(s.marketValue) .. ' gp') end
  if W.summary.npc then W.summary.npc:setText('NPC: ' .. fmt(s.npcValue) .. ' gp') end

  -- Wycentruj blok podsumowania w nastepnym ticku (po przeliczeniu text-auto-resize)
  addEvent(function()
    if not W.window or W.window:isDestroyed() then
      return
    end
    local content = W.window:recursiveGetChildById('summaryContent')
    if not content or content:isDestroyed() then
      return
    end
    local totalW = 0
    local children = content:getChildren()
    for i = 1, #children do
      local ch = children[i]
      totalW = totalW + ch:getWidth() + ch:getMarginLeft() + ch:getMarginRight()
    end
    local maxW = math.max(100, (W.window:getWidth() or 789) - 24)
    content:setWidth(math.min(maxW, math.max(200, totalW + 6)))
  end)
end

local function updateSideToggleLabels()
  local panels = state.settings and state.settings.panels
  local catOpen = panels and panels.categoriesOpen == true
  local fltOpen = panels and panels.filtersOpen == true
  if W.categoriesToggleBtn then
    W.categoriesToggleBtn:setText(catOpen and '> Categories' or '< Categories')
  end
  if W.filtersToggleBtn then
    W.filtersToggleBtn:setText(fltOpen and 'Filters <' or 'Filters >')
  end
end

refreshView = function()
  if not g_game.isOnline() or not W.window or not FilterEngine or not DataProvider then
    return
  end
  local filters = state.settings and state.settings.filters or {}
  state.filteredList = FilterEngine.filterAndSort(state.stashList, {
    dataProvider = DataProvider,
    activeTab = state.activeTab,
    searchLower = (state.searchText or ''):lower(),
    pinnedLookup = state.pinnedLookup,
    filters = filters,
    categoryFilter = state.categoryFilter,
    isEquipableCategory = state.isEquipableCategory,
  })
  updateTabButtons()
  updateSummaryBar()
  if GridRenderer then
    GridRenderer.render(state.filteredList)
  end
end

local function applySummaryIcons()
  for i = 1, #SUMMARY_ICON_MAP do
    local spec = SUMMARY_ICON_MAP[i]
    local iconWidget = W.window:recursiveGetChildById(spec.id)
    if iconWidget then
      local src = g_resources.fileExists(spec.custom) and spec.custom or spec.fallback
      iconWidget:setImageSource(src)
    end
  end
  local itemsIcon = W.window:recursiveGetChildById('iconItems')
  if itemsIcon and itemsIcon.setItemId then
    itemsIcon:setItemId(3502) -- grafika Lockera
  end
end

local function destroyWindow()
  cancelSearchDebounce()
  cancelResumeWatch()
  unbindStashEscape()
  bindWalkKeys()
  if CategoriesPanel then
    CategoriesPanel.destroy()
  end
  if FiltersPanel then
    FiltersPanel.destroy()
  end
  if GridRenderer then
    GridRenderer.detach()
  end
  if W.window then
    if not W.window:isDestroyed() then
      W.window.onGeometryChange = nil
      W.window.onFocusChange = nil
      pcall(function() W.window:unlock() end)
      W.window:destroy()
    end
    W.window = nil
  end
  W.searchEdit = nil
  W.clearSearchBtn = nil
  W.categoriesToggleBtn = nil
  W.filtersToggleBtn = nil
  W.tabs = {}
  W.summary = {}
end

local function defocusWidget(widget)
  if not widget or widget:isDestroyed() then
    return
  end
  if widget.clearFocus then
    widget:clearFocus()
  elseif widget.setFocused then
    widget:setFocused(false)
  end
  addEvent(function()
    if W.window and not W.window:isDestroyed() and W.window:isVisible() then
      W.window:raise()
      W.window:focus()
    end
  end)
end

local function bindSearchInput()
  local edit = W.searchEdit
  if not edit then
    return
  end
  edit.onTextChange = function(_, text)
    state.searchText = text or ''
    cancelSearchDebounce()
    searchDebounce = scheduleEvent(function()
      searchDebounce = nil
      refreshView()
    end, 150)
  end
  edit.onFocusChange = function(_, focused)
    if focused then unbindWalkKeys() else bindWalkKeys() end
  end
  local origKeyPress = edit.onKeyPress
  edit.onKeyPress = function(widget, keyCode, modifiers)
    if keyCode == KeyEscape then
      defocusWidget(widget)
      bindWalkKeys()
      return true
    end
    unbindWalkKeys()
    if origKeyPress then
      return origKeyPress(widget, keyCode, modifiers)
    end
    return false
  end
  if W.clearSearchBtn then
    W.clearSearchBtn.onClick = function()
      edit:clearText()
      state.searchText = ''
      cancelSearchDebounce()
      refreshView()
      return true
    end
  end
end

local function refreshDynamicMaxPrice()
  if not FiltersPanel or not FilterEngine or not DataProvider then
    return
  end
  local filters = state.settings and state.settings.filters or {}
  local traderKey = DataProvider.normalizeTraderKey(filters.trader)
  local dynMax = FilterEngine.computeDynamicMaxPrice(
    state.stashList,
    DataProvider,
    traderKey,
    filters.priceSource or 'market',
    filters.valueMode or 'total'
  )
  FiltersPanel.updateDynamicMax(dynMax, FilterEngine.formatShortGp(dynMax))
end

local function raiseSidePanels()
  if CategoriesPanel and CategoriesPanel.raise then
    CategoriesPanel.raise()
  end
  if FiltersPanel and FiltersPanel.raise then
    FiltersPanel.raise()
  end
end

-- Pilnuje, aby cale 3-panelowe okno (Categories + Stash + Filters) miescilo sie w obszarze klienta
local function clampLayoutToScreen()
  if clampingLayout or not W.window or W.window:isDestroyed() or not rootWidget then
    return
  end
  clampingLayout = true
  local rootW = rootWidget:getWidth() or 0
  local rootH = rootWidget:getHeight() or 0
  local mainW = W.window:getWidth() or 789
  local mainH = W.window:getHeight() or 608
  local panels = state.settings and state.settings.panels
  local leftW = (panels and panels.categoriesOpen and CategoriesPanel and CategoriesPanel.getWidth()) or 0
  local rightW = (panels and panels.filtersOpen and FiltersPanel and FiltersPanel.getWidth()) or 0

  if rootW > 0 and rootH > 0 then
    local curX = W.window:getX()
    local curY = W.window:getY()
    local minX = leftW + 4
    local maxX = math.max(minX, rootW - mainW - rightW - 4)
    local newX = math.max(minX, math.min(maxX, curX))
    local maxY = math.max(4, rootH - mainH - 4)
    local newY = math.max(4, math.min(maxY, curY))
    if newX ~= curX or newY ~= curY then
      W.window:breakAnchors()
      W.window:setPosition({ x = newX, y = newY })
    end
  end

  if CategoriesPanel and CategoriesPanel.isVisible() then
    CategoriesPanel.syncPosition(W.window)
  end
  if FiltersPanel and FiltersPanel.isVisible() then
    FiltersPanel.syncPosition(W.window)
  end
  clampingLayout = false
end

local function ensureWindow()
  if W.window and not W.window:isDestroyed() then
    return true
  end
  W.window = g_ui.createWidget('BarbelStashWindow', rootWidget)
  if not W.window then
    return false
  end
  W.window:setFocusable(true)
  W.window.onEscape = function() onStashEscape() end
  local manageBtn = W.window:recursiveGetChildById('manageButton')
  if manageBtn then
    manageBtn.onClick = function() openManageContainers() end
  end
  local closeBtn = W.window:recursiveGetChildById('closeButton')
  if closeBtn then
    closeBtn.onClick = function() onSupplyStashClose() end
  end

  local itemsPanel = W.window:recursiveGetChildById('itemsPanel')
  local scrollbar = W.window:recursiveGetChildById('itemsPanelListScrollBar')
  W.searchEdit = W.window:recursiveGetChildById('searchEdit')
  if W.searchEdit then
    local controlsBar = W.searchEdit:getParent()
    if controlsBar and type(controlsBar.setFocusable) == 'function' then
      controlsBar:setFocusable(true)
    end
  end
  W.clearSearchBtn = W.window:recursiveGetChildById('clearSearchButton')
  W.categoriesToggleBtn = W.window:recursiveGetChildById('categoriesToggleBtn')
  W.filtersToggleBtn = W.window:recursiveGetChildById('filtersToggleBtn')
  W.tabs = {
    all = W.window:recursiveGetChildById('tabAll'),
    pinned = W.window:recursiveGetChildById('tabPinned'),
    delivery = W.window:recursiveGetChildById('tabDelivery'),
    imbuements = W.window:recursiveGetChildById('tabImbuements'),
  }
  W.summary = {
    stacks = W.window:recursiveGetChildById('labelStacks'),
    items = W.window:recursiveGetChildById('labelItems'),
    weight = W.window:recursiveGetChildById('labelWeight'),
    market = W.window:recursiveGetChildById('labelMarket'),
    npc = W.window:recursiveGetChildById('labelNpc'),
  }

  W.window:hide()

  if GridRenderer then
    GridRenderer.attach(W.window, itemsPanel, scrollbar, {
      controller = controller,
      DataProvider = DataProvider,
      FilterEngine = FilterEngine,
      getFilters = function() return state.settings and state.settings.filters or {} end,
      isPinned = function(itemId) return state.pinnedLookup[itemId] == true end,
      togglePinned = function(itemId)
        if Settings and state.settings then
          local nowPinned = not (state.pinnedLookup[itemId] == true)
          Settings.setPinned(state.settings, state.pinnedLookup, itemId, nowPinned)
          savePlayerSettings()
          refreshView()
        end
      end,
      prepareWithdraw = prepareWithdraw,
      closeStash = onSupplyStashClose,
      suspendForMarket = function()
        suspendForExternal(function()
          local xmMod = modules.game_xxxmarket
          local xm = (xmMod and xmMod.XxxMarket) or xmMod
          if xm and xm._state then
            local st = xm._state()
            if st and st.win and not st.win:isDestroyed() and st.win:isVisible() then
              return true
            end
          end
          local mk = modules.game_market
          if mk and mk.marketWindow and not mk.marketWindow:isDestroyed() and mk.marketWindow:isVisible() then
            return true
          end
          return false
        end)
      end,
      refreshView = refreshView,
      onRenderItemBox = function(itemBox, entry)
        if Badges then
          local filters = state.settings and state.settings.filters or {}
          local traderKey = DataProvider and DataProvider.normalizeTraderKey(filters.trader) or nil
          Badges.applyStashBadges(itemBox, entry, state.activeTab, state.pinnedLookup[entry.itemId] == true, DataProvider, traderKey)
        end
      end,
      onResetItemBox = function(itemBox)
        if Badges then
          Badges.clearStashBadges(itemBox)
        end
      end,
    })
  end

  for tabKey, btn in pairs(W.tabs) do
    if btn then
      btn.onClick = function()
        state.activeTab = tabKey
        refreshView()
      end
    end
  end

  local function setCategoriesOpen(open)
    if state.settings and state.settings.panels then
      state.settings.panels.categoriesOpen = open == true
      savePlayerSettings()
    end
    updateSideToggleLabels()
    if CategoriesPanel then
      if open then
        clampLayoutToScreen()
        CategoriesPanel.show(W.window)
      else
        CategoriesPanel.hide()
      end
    end
  end

  if CategoriesPanel then
    CategoriesPanel.ensureCreated({
      getFilters = function() return state.settings and state.settings.filters or {} end,
      unbindWalkKeys = unbindWalkKeys,
      bindWalkKeys = bindWalkKeys,
      focusMain = function()
        if W.window and not W.window:isDestroyed() then W.window:focus() end
      end,
      onCategoryChange = function(catId, isEquipable)
        state.categoryFilter = catId
        state.isEquipableCategory = isEquipable == true
        refreshView()
      end,
      onEquipableFilterChange = function()
        refreshView()
      end,
      onCollapseClick = function()
        setCategoriesOpen(false)
      end,
      onEscape = function() onStashEscape() end,
    })
  end

  local function setFiltersOpen(open)
    if state.settings and state.settings.panels then
      state.settings.panels.filtersOpen = open == true
      savePlayerSettings()
    end
    updateSideToggleLabels()
    if FiltersPanel then
      if open then
        refreshDynamicMaxPrice()
        clampLayoutToScreen()
        FiltersPanel.show(W.window)
      else
        FiltersPanel.hide()
      end
    end
  end

  if FiltersPanel then
    FiltersPanel.ensureCreated({
      DataProvider = DataProvider,
      FilterEngine = FilterEngine,
      PriceSlider = PriceSlider,
      getFilters = function() return state.settings and state.settings.filters or {} end,
      unbindWalkKeys = unbindWalkKeys,
      bindWalkKeys = bindWalkKeys,
      focusMain = function()
        if W.window and not W.window:isDestroyed() then W.window:focus() end
      end,
      onFilterChange = function(recomputeSliderMax)
        if recomputeSliderMax then
          refreshDynamicMaxPrice()
        end
        refreshView()
      end,
      onSaveFilters = function()
        savePlayerSettings()
      end,
      onClearFilters = function()
        if Settings and state.settings then
          Settings.clearFiltersForPlayer(state.playerName or getCurrentPlayerName(), state.settings)
        end
        state.categoryFilter = 'all'
        state.isEquipableCategory = false
        if CategoriesPanel then
          CategoriesPanel.resetSelection()
          if state.settings and state.settings.filters then
            CategoriesPanel.syncFromFilters(state.settings.filters)
          end
        end
        if FiltersPanel and state.settings and state.settings.filters then
          FiltersPanel.syncFromFilters(state.settings.filters)
        end
        refreshDynamicMaxPrice()
        refreshView()
      end,
      onCollapseClick = function()
        setFiltersOpen(false)
      end,
      onEscape = function() onStashEscape() end,
    })
  end

  W.window.onGeometryChange = function()
    if clampingLayout then
      return
    end
    if CategoriesPanel and CategoriesPanel.isVisible() then
      CategoriesPanel.syncPosition(W.window)
    end
    if FiltersPanel and FiltersPanel.isVisible() then
      FiltersPanel.syncPosition(W.window)
    end
  end

  W.window.onFocusChange = function(_, focused)
    if focused then
      raiseSidePanels()
    end
  end

  if W.categoriesToggleBtn then
    W.categoriesToggleBtn.onClick = function()
      local isOpen = CategoriesPanel and CategoriesPanel.isVisible() or false
      setCategoriesOpen(not isOpen)
    end
  end
  if W.filtersToggleBtn then
    W.filtersToggleBtn.onClick = function()
      local isOpen = FiltersPanel and FiltersPanel.isVisible() or false
      setFiltersOpen(not isOpen)
    end
  end

  applySummaryIcons()
  bindSearchInput()
  updateSideToggleLabels()
  return true
end

local function onSupplyStashEnter(payload)
  if not DataProvider then
    return
  end
  if not state.settings or state.playerName ~= getCurrentPlayerName() then
    loadPlayerSettings()
  end
  if not ensureWindow() then
    return
  end

  local newEntries = {}
  local newList = {}
  if type(payload) == 'table' then
    for i = 1, #payload do
      local row = payload[i]
      local itemId = row and row[1]
      local amount = row and row[2]
      if itemId and amount and amount > 0 then
        local entry = {
          itemId = itemId,
          amount = amount,
          meta = DataProvider.getItemMeta(itemId),
        }
        newEntries[itemId] = entry
        newList[#newList + 1] = entry
      end
    end
  end

  state.stashEntries = newEntries
  state.stashList = newList
  local player = g_game and g_game.getLocalPlayer and g_game.getLocalPlayer()
  state.openPos = (player and player.getPosition and player:getPosition()) or nil
  updateSideToggleLabels()
  refreshView()

  if W.window and W.window:isHidden() then
    W.window:show()
    W.window:raise()
    W.window:focus()
  end
  bindStashEscape()
  clampLayoutToScreen()
  if CategoriesPanel then
    if state.settings and state.settings.filters then
      CategoriesPanel.syncFromFilters(state.settings.filters)
    end
    if state.settings and state.settings.panels and state.settings.panels.categoriesOpen then
      CategoriesPanel.show(W.window)
    else
      CategoriesPanel.hide()
    end
  end
  if FiltersPanel then
    if state.settings and state.settings.filters then
      FiltersPanel.syncFromFilters(state.settings.filters)
    end
    refreshDynamicMaxPrice()
    if state.settings and state.settings.panels and state.settings.panels.filtersOpen then
      FiltersPanel.show(W.window)
    else
      FiltersPanel.hide()
    end
  end
  addEvent(function()
    if W.window and not W.window:isDestroyed() and W.window:isVisible() then
      W.window:raise()
      W.window:focus()
      if W.searchEdit and not W.searchEdit:isDestroyed() and W.searchEdit:isVisible() then
        local parent = W.searchEdit:getParent()
        if parent and type(W.window.focusChild) == 'function' then
          pcall(W.window.focusChild, W.window, parent, ActiveFocusReason)
        end
        if parent and type(parent.focusChild) == 'function' then
          pcall(parent.focusChild, parent, W.searchEdit, ActiveFocusReason)
        end
        W.searchEdit:focus()
      end
    end
  end)
end

local function restoreFromSuspend()
  cancelResumeWatch()
  if not W.window or W.window:isDestroyed() or not g_game.isOnline() then
    return
  end
  W.window:show()
  W.window:raise()
  W.window:focus()
  bindStashEscape()
  if CategoriesPanel and state.suspendedCatOpen then
    CategoriesPanel.show(W.window)
  end
  if FiltersPanel and state.suspendedFltOpen then
    FiltersPanel.show(W.window)
  end
  refreshView()
  addEvent(function()
    if W.window and not W.window:isDestroyed() and W.window:isVisible()
      and W.searchEdit and not W.searchEdit:isDestroyed() and W.searchEdit:isVisible()
    then
      local parent = W.searchEdit:getParent()
      if parent and type(parent.focusChild) == 'function' then
        pcall(parent.focusChild, parent, W.searchEdit, ActiveFocusReason)
      end
      W.searchEdit:focus()
    end
  end)
end

suspendForExternal = function(isExternalVisibleFn)
  if not W.window or W.window:isDestroyed() then
    return
  end
  cancelResumeWatch()
  if WithdrawModal then
    WithdrawModal.close()
  end
  state.suspended = true
  state.suspendedCatOpen = CategoriesPanel and CategoriesPanel.isVisible() or false
  state.suspendedFltOpen = FiltersPanel and FiltersPanel.isVisible() or false
  if CategoriesPanel then CategoriesPanel.hide() end
  if FiltersPanel then FiltersPanel.hide() end
  unbindStashEscape()
  W.window:hide()

  local startedAt = g_clock.millis()
  local sawVisible = false
  resumeWatchEvent = cycleEvent(function()
    if not state.suspended or not W.window or W.window:isDestroyed() or not g_game.isOnline() then
      cancelResumeWatch()
      return
    end
    local ok, visible = pcall(isExternalVisibleFn)
    if ok and visible then
      sawVisible = true
      return
    end
    local elapsed = g_clock.millis() - startedAt
    if sawVisible or elapsed >= 800 then
      restoreFromSuspend()
    end
  end, 120)
end

local function onPlayerPositionChange(_, newPos)
  if not W.window or W.window:isDestroyed() then
    return
  end
  if not W.window:isVisible() and not state.suspended then
    return
  end
  local origin = state.openPos
  if not origin or not newPos then
    return
  end
  if newPos.z ~= origin.z or newPos.x ~= origin.x or newPos.y ~= origin.y then
    onSupplyStashClose()
  end
end

function onStashEscape()
  local inputMod = modules and modules.barbel_input
  if inputMod and type(inputMod.isEscapeSuppressed) == 'function' and inputMod.isEscapeSuppressed() then
    return
  end
  if not W.window or W.window:isDestroyed() or not W.window:isVisible() then
    return
  end
  if WithdrawModal and WithdrawModal.isOpen and WithdrawModal.isOpen() then
    WithdrawModal.close()
    return
  end
  onSupplyStashClose()
end

function onSupplyStashClose()
  if not W.window then
    return
  end
  if WithdrawModal then
    WithdrawModal.close()
  end
  state.stashEntries = {}
  state.stashList = {}
  state.filteredList = {}
  state.searchText = ''
  state.openPos = nil
  destroyWindow()
  if modules.game_interface and modules.game_interface.getRootPanel then
    modules.game_interface.getRootPanel():focus()
  end
end

function openManageContainers()
  suspendForExternal(function()
    local ql = modules.game_quickloot
    local ui = ql and ql.quickLootController and ql.quickLootController.ui
    return ui ~= nil and not ui:isDestroyed() and ui:isVisible()
  end)
  if modules.game_quickloot and modules.game_quickloot.QuickLoot and modules.game_quickloot.QuickLoot.toggle then
    modules.game_quickloot.QuickLoot.toggle()
  end
end

prepareWithdraw = function(itemId, amount)
  if WithdrawModal then
    WithdrawModal.open(itemId, amount)
  end
end

function controller:onInit()
  g_ui.importStyle('ui/withdraw_modal')
  g_ui.importStyle('ui/categories_panel')
  g_ui.importStyle('ui/filters_panel')
  g_ui.importStyle('barbel_stash')
end

function controller:onGameStart()
  local version = g_game.getClientVersion()
  if version < 1180 then
    return
  end
  loadPlayerSettings()
  if DataProvider then
    DataProvider.ensureWikiIndexes()
  end
  local evt = controller:registerEvents(g_game, {
    onSupplyStashEnter = onSupplyStashEnter,
  })
  if evt and evt.connect then
    evt:connect()
  end
  local posEvt = controller:registerEvents(LocalPlayer, {
    onPositionChange = onPlayerPositionChange,
  })
  if posEvt and posEvt.connect then
    posEvt:connect()
  end
  if ContainerBadges and DataProvider and Badges then
    ContainerBadges.install(DataProvider, Badges)
  end
end

function controller:onGameEnd()
  if ContainerBadges then
    ContainerBadges.uninstall()
  end
  onSupplyStashClose()
  if DataProvider then
    DataProvider.clearItemCache()
  end
  state.playerName = nil
  state.settings = nil
  state.pinnedLookup = {}
end

function controller:onTerminate()
  if ContainerBadges then
    ContainerBadges.uninstall()
  end
  if Badges then
    Badges.resetPathsCache()
  end
  onSupplyStashClose()
  if DataProvider then
    DataProvider.resetAll()
  end
  state.playerName = nil
  state.settings = nil
  state.pinnedLookup = {}
end

function init()
  controller:init()
end

function terminate()
  controller:terminate()
end
