-- Defensywne hooki na modules.game_console i consoleTabBar:
-- PM w nowej zakladce, stala zakladka Event Log, auto Read-Only po zalogowaniu i brak duplikatu na lewym pasku.

local M = {}

local LOOT_CHANNEL_ID = 0xFFF0
local LEGACY_FILTER_KEYS = {
  'showInfoMessagesInConsole',
  'showEventMessagesInConsole',
  'showStatusMessagesInConsole',
  'showOthersStatusMessagesInConsole',
}

local installed = false
local uninstalling = false
local settingsMod = nil
local defaultsMod = nil

local origFns = {}
local wrappedFns = {}
local origTabBarGetTab = nil
local wrappedTabBarGetTab = nil
local origTabBarSelectTab = nil
local wrappedTabBarSelectTab = nil
local origTabBarOnTabChange = nil
local wrappedTabBarOnTabChange = nil

local eventLogTab = nil
local customTabs = {}
local parkedTab = nil
local parkedIndex = nil
local activeReadOnlyName = nil

local pendingReadOnlyTarget = nil
local loginReadOnlyEvent = nil
local pendingTimeoutEvent = nil
local channelRoEvent = nil
local tabOrderEvent = nil
local loginOrderDeadlineMs = 0
local lastGuildSender = nil
local guildColorIndex = 0

local DEFAULT_TAB_RANK = {
  ['local chat']  = 10,
  ['server log']  = 20,
  ['event log']   = 30,
  ['loot']        = 40,
  ['npcs']        = 50,
  ['world chat']  = 70,
  ['advertising'] = 80,
  ['help']        = 90,
}

local function getConsole()
  return modules and modules.game_console or nil
end

local function cancelTimers()
  if loginReadOnlyEvent then
    removeEvent(loginReadOnlyEvent)
    loginReadOnlyEvent = nil
  end
  if pendingTimeoutEvent then
    removeEvent(pendingTimeoutEvent)
    pendingTimeoutEvent = nil
  end
  if channelRoEvent then
    removeEvent(channelRoEvent)
    channelRoEvent = nil
  end
  if tabOrderEvent then
    removeEvent(tabOrderEvent)
    tabOrderEvent = nil
  end
end

local function getTabRank(tab, savedRankMap)
  local name = tab and not tab:isDestroyed() and tab:getText() or ''
  local low = name:lower()
  if savedRankMap and savedRankMap[low] then
    return savedRankMap[low]
  end
  local base = DEFAULT_TAB_RANK[low]
  if base then
    return 1000 + base
  end
  if tab and tab.channelId == 0 and low ~= 'npcs' then
    return 1060 -- Guild Chat
  end
  return 2000
end

local function applyTabOrder(gc)
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return
  end
  local tabBar = gc.consoleTabBar
  if type(tabBar.tabs) ~= 'table' or #tabBar.tabs <= 1 then
    return
  end

  local cfg = settingsMod and settingsMod.get() or nil
  local saved = cfg and cfg.general and cfg.general.savedTabOrder or nil
  local savedRankMap = nil
  if type(saved) == 'table' and #saved > 0 then
    savedRankMap = {}
    for i = 1, #saved do
      if type(saved[i]) == 'string' then
        savedRankMap[saved[i]:lower()] = i * 10
      end
    end
  end

  local indexed = {}
  for i = 1, #tabBar.tabs do
    local t = tabBar.tabs[i]
    indexed[i] = { tab = t, rank = getTabRank(t, savedRankMap), origIdx = i }
  end
  table.sort(indexed, function(a, b)
    if a.rank ~= b.rank then
      return a.rank < b.rank
    end
    return a.origIdx < b.origIdx
  end)

  for i = 1, #indexed do
    tabBar.tabs[i] = indexed[i].tab
  end
  if type(tabBar.onGeometryChange) == 'function' then
    pcall(tabBar.onGeometryChange, tabBar)
  end
end

local function saveCurrentTabOrder(gc)
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() or not settingsMod then
    return
  end
  local tabBar = gc.consoleTabBar
  local order = {}
  local seen = {}
  local lists = { tabBar.preTabs, tabBar.tabs, tabBar.postTabs }
  for l = 1, #lists do
    local arr = lists[l]
    if type(arr) == 'table' then
      for i = 1, #arr do
        local t = arr[i]
        if t and not t:isDestroyed() then
          local name = t:getText()
          if type(name) == 'string' and name ~= '' and not seen[name:lower()] then
            seen[name:lower()] = true
            order[#order + 1] = name
          end
        end
      end
    end
  end
  if #order > 0 then
    settingsMod.get().general.savedTabOrder = order
    settingsMod.save()
  end
end

local function isReadOnlyVisible(gc)
  if not gc or not gc.consolePanel or gc.consolePanel:isDestroyed() then
    return false
  end
  local roPanel = gc.consolePanel:getChildById('readOnlyPanel')
  return roPanel ~= nil and not roPanel:isDestroyed() and roPanel:isVisible()
end

local function trimReadOnlyBuffer(gc)
  if not gc or not gc.consolePanel or gc.consolePanel:isDestroyed() then
    return
  end
  local roPanel = gc.consolePanel:getChildById('readOnlyPanel')
  if not roPanel or roPanel:isDestroyed() or not roPanel:isVisible() then
    return
  end
  local roBuffer = roPanel:getChildById('panel')
  if not roBuffer or roBuffer:isDestroyed() then
    return
  end
  local maxLines = tonumber(gc.MAX_LINES) or 100
  while roBuffer:getChildCount() > maxLines do
    local first = roBuffer:getFirstChild()
    if not first then break end
    first:destroy()
  end
end

local function removeFromArray(arr, item)
  if type(arr) ~= 'table' then return nil end
  for i = 1, #arr do
    if arr[i] == item then
      table.remove(arr, i)
      return i
    end
  end
  return nil
end

local function countAvailableTabs(tabBar)
  local n = 0
  if type(tabBar.tabs) == 'table' then n = n + #tabBar.tabs end
  if type(tabBar.preTabs) == 'table' then n = n + #tabBar.preTabs end
  if type(tabBar.postTabs) == 'table' then n = n + #tabBar.postTabs end
  return n
end

local function unparkTab(gc)
  if not parkedTab then
    return
  end
  local tab = parkedTab
  local idx = parkedIndex
  parkedTab = nil
  parkedIndex = nil

  if tab:isDestroyed() then
    return
  end

  local tabBar = gc and gc.consoleTabBar or nil
  if not tabBar or tabBar:isDestroyed() then
    return
  end

  if type(tabBar.tabs) == 'table' then
    local alreadyPresent = false
    for i = 1, #tabBar.tabs do
      if tabBar.tabs[i] == tab then
        alreadyPresent = true
        break
      end
    end
    if not alreadyPresent then
      local insertAt = math.max(1, math.min(idx or (#tabBar.tabs + 1), #tabBar.tabs + 1))
      table.insert(tabBar.tabs, insertAt, tab)
    end
  end

  tab:setEnabled(true)
  tab:setVisible(true)

  if type(tabBar.onGeometryChange) == 'function' then
    pcall(tabBar.onGeometryChange, tabBar)
  end
end

local function parkTab(gc, tab)
  if not tab or tab:isDestroyed() then
    return
  end
  local tabBar = gc and gc.consoleTabBar or nil
  if not tabBar or tabBar:isDestroyed() then
    return
  end
  if parkedTab == tab then
    return
  end
  if parkedTab then
    unparkTab(gc)
  end

  -- Nie ukrywamy ostatniej widocznej zakladki na lewym pasku
  if countAvailableTabs(tabBar) <= 1 then
    return
  end

  local idx = removeFromArray(tabBar.tabs, tab)
  if not idx then
    if removeFromArray(tabBar.preTabs, tab) then
      idx = 1
    elseif removeFromArray(tabBar.postTabs, tab) then
      idx = (type(tabBar.tabs) == 'table' and #tabBar.tabs or 0) + 1
    else
      return
    end
  end

  if tabBar:getCurrentTab() == tab then
    local fallback = (gc.defaultTab and gc.defaultTab ~= tab and not gc.defaultTab:isDestroyed()) and gc.defaultTab or nil
    if not fallback and type(tabBar.tabs) == 'table' and #tabBar.tabs > 0 then
      fallback = tabBar.tabs[1]
    end
    if fallback then
      tabBar:selectTab(fallback)
    end
  end

  tab:setChecked(false)
  tab:setVisible(false)
  tab:setEnabled(false)

  parkedTab = tab
  parkedIndex = idx

  if type(tabBar.onGeometryChange) == 'function' then
    pcall(tabBar.onGeometryChange, tabBar)
  end
end

function M.ensureLegacyConsoleFiltersEnabled()
  local co = modules and modules.client_options or nil
  if not co or type(co.getOption) ~= 'function' or type(co.setOption) ~= 'function' then
    return
  end
  for i = 1, #LEGACY_FILTER_KEYS do
    local key = LEGACY_FILTER_KEYS[i]
    local ok, val = pcall(co.getOption, key)
    if ok and val == false then
      pcall(co.setOption, key, true)
    end
  end
end

local function isProtectedBarbelTab(tab)
  if not tab or tab:isDestroyed() then
    return false
  end
  return tab == eventLogTab
end

local function isCustomBarbelTab(tab)
  if not tab or tab:isDestroyed() then
    return false
  end
  for _, ctab in pairs(customTabs) do
    if ctab == tab then
      return true
    end
  end
  return false
end

function M.syncCustomTabs()
  local gc = getConsole()
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return
  end
  local cfg = settingsMod and settingsMod.get() or nil
  local desiredList = (cfg and cfg.messages and type(cfg.messages.customTabs) == 'table') and cfg.messages.customTabs or {}

  local desiredSet = {}
  for i = 1, #desiredList do
    local name = desiredList[i]
    if type(name) == 'string' and name ~= '' then
      desiredSet[name:lower()] = name
    end
  end

  -- Usuwamy zakladki usuniete z listy customTabs
  for lowKey, ctab in pairs(customTabs) do
    if not desiredSet[lowKey] then
      customTabs[lowKey] = nil
      if ctab and not ctab:isDestroyed() then
        if parkedTab == ctab then
          unparkTab(gc)
        end
        if activeReadOnlyName and activeReadOnlyName:lower() == lowKey and isReadOnlyVisible(gc) then
          pcall(gc.clearReadOnlyTab)
          pcall(gc.toggleReadOnlyMode)
          activeReadOnlyName = nil
        end
        if gc.consoleTabBar:getCurrentTab() == ctab and gc.defaultTab and not gc.defaultTab:isDestroyed() then
          gc.consoleTabBar:selectTab(gc.defaultTab)
        end
        pcall(function() gc.consoleTabBar:removeTab(ctab) end)
      end
    end
  end

  -- Tworzymy brakujace customowe zakladki bez kradziezy fokusu
  local prevTab = gc.getCurrentTab and gc.getCurrentTab() or nil
  for i = 1, #desiredList do
    local name = desiredList[i]
    if type(name) == 'string' and name ~= '' then
      local low = name:lower()
      local existing = customTabs[low]
      if not existing or existing:isDestroyed() then
        local found = gc.getTab and gc.getTab(name) or nil
        if found and not found:isDestroyed() then
          found.isBarbelCustomTab = true
          customTabs[low] = found
        elseif type(gc.addTab) == 'function' then
          local created = gc.addTab(name, false)
          if created then
            created.isBarbelCustomTab = true
            customTabs[low] = created
          end
        end
      end
    end
  end

  if prevTab and not prevTab:isDestroyed() and prevTab ~= parkedTab then
    gc.consoleTabBar:selectTab(prevTab)
  end
end

function M.ensureEventLogTab(forceOpen)
  local gc = getConsole()
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return nil
  end
  local cfg = settingsMod and settingsMod.get() or nil
  local tabName = defaultsMod and defaultsMod.EVENT_LOG_TAB or 'Event Log'
  local openEv = cfg and cfg.messages and cfg.messages.openEventLogOnLogin == true
  local shouldOpen = forceOpen == true
    or openEv
    or (cfg and cfg.general and cfg.general.defaultReadOnlyTab == tabName)

  if eventLogTab and not eventLogTab:isDestroyed() then
    return eventLogTab
  end
  local existing = gc.getTab and gc.getTab(tabName) or nil
  if existing and not existing:isDestroyed() then
    eventLogTab = existing
    eventLogTab.isBarbelEventLog = true
    return eventLogTab
  end
  if not shouldOpen then
    return nil
  end
  if type(gc.addTab) == 'function' then
    local prevTab = gc.getCurrentTab and gc.getCurrentTab() or nil
    eventLogTab = gc.addTab(tabName, false)
    if eventLogTab then
      eventLogTab.isBarbelEventLog = true
    end
    if prevTab and not prevTab:isDestroyed() and prevTab ~= parkedTab then
      gc.consoleTabBar:selectTab(prevTab)
    end
  end
  return eventLogTab
end

function M.getEventLogTab()
  if eventLogTab and not eventLogTab:isDestroyed() then
    return eventLogTab
  end
  return M.ensureEventLogTab()
end

function M.ensureLootTabOpen()
  local gc = getConsole()
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return nil
  end
  local cfg = settingsMod and settingsMod.get() or nil
  local shouldOpen = cfg and cfg.general and (cfg.general.keepLootTabOpen or cfg.general.defaultReadOnlyTab == 'Loot')
  if not shouldOpen then
    return gc.getTab and gc.getTab('Loot') or nil
  end

  local existing = gc.getTab and gc.getTab('Loot') or nil
  if existing and not existing:isDestroyed() then
    return existing
  end
  if type(gc.addChannel) == 'function' then
    local prevTab = gc.getCurrentTab and gc.getCurrentTab() or nil
    local lootTab = gc.addChannel('Loot', LOOT_CHANNEL_ID)
    if prevTab and not prevTab:isDestroyed() and prevTab ~= parkedTab then
      gc.consoleTabBar:selectTab(prevTab)
    end
    return lootTab
  end
  return nil
end

local tryActivatePendingReadOnly

function M.applySettingsLive()
  M.ensureLegacyConsoleFiltersEnabled()
  local gc = getConsole()
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return
  end
  local cfg = settingsMod and settingsMod.get() or nil
  local hideActive = cfg and cfg.general and cfg.general.hideActiveReadOnlyFromMainBar == true
  local target = cfg and cfg.general and cfg.general.defaultReadOnlyTab or 'none'

  if g_game and g_game.isOnline and g_game.isOnline() then
    M.ensureEventLogTab(false)
    M.syncCustomTabs()
  end

  if isReadOnlyVisible(gc) and activeReadOnlyName and activeReadOnlyName ~= '' then
    if hideActive then
      local tab = gc.getTab and gc.getTab(activeReadOnlyName) or nil
      if tab and not tab:isDestroyed() then
        parkTab(gc, tab)
      end
    else
      unparkTab(gc)
    end
  else
    unparkTab(gc)
    if g_game and g_game.isOnline and g_game.isOnline() and target and target ~= 'none' and target ~= '' then
      M.ensureEventLogTab()
      M.ensureLootTabOpen()
      cancelTimers()
      pendingReadOnlyTarget = target
      tryActivatePendingReadOnly(gc)
    end
  end
end

tryActivatePendingReadOnly = function(gc)
  if not pendingReadOnlyTarget or pendingReadOnlyTarget == 'none' then
    return
  end
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    return
  end

  local target = pendingReadOnlyTarget
  local channelIds = defaultsMod and defaultsMod.READ_ONLY_CHANNEL_IDS or {}
  local channelId = channelIds[target]

  if channelId ~= nil then
    local existing = gc.getChannelTab and gc.getChannelTab(channelId) or nil
    if existing and not existing:isDestroyed() then
      pendingReadOnlyTarget = nil
      cancelTimers()
      gc.activateReadOnlyMode(existing:getText())
      return
    end
    -- Wysylamy jednorazowe joinChannel; jesli postac nie ma gildii (ID 0), serwer nie otworzy kanalu i timeout wyczysci stan
    if g_game and g_game.isOnline and g_game.isOnline() and type(g_game.joinChannel) == 'function' then
      pcall(g_game.joinChannel, channelId)
    end
    pendingTimeoutEvent = scheduleEvent(function()
      pendingTimeoutEvent = nil
      pendingReadOnlyTarget = nil
    end, 8000)
    return
  end

  local tab = gc.getTab and gc.getTab(target) or nil
  if tab and not tab:isDestroyed() then
    pendingReadOnlyTarget = nil
    cancelTimers()
    gc.activateReadOnlyMode(tab:getText())
  else
    pendingReadOnlyTarget = nil
  end
end

function M.onGameStart()
  cancelTimers()
  pendingReadOnlyTarget = nil
  M.ensureLegacyConsoleFiltersEnabled()
  M.ensureEventLogTab()
  M.syncCustomTabs()
  M.ensureLootTabOpen()

  local cfg = settingsMod and settingsMod.get() or nil
  loginOrderDeadlineMs = (g_clock and g_clock.millis and g_clock.millis() or 0) + 3500
  tabOrderEvent = scheduleEvent(function()
    tabOrderEvent = nil
    local gc = getConsole()
    if gc then
      applyTabOrder(gc)
    end
  end, 450)

  local target = cfg and cfg.general and cfg.general.defaultReadOnlyTab or 'none'
  if target and target ~= 'none' and target ~= '' then
    pendingReadOnlyTarget = target
    loginReadOnlyEvent = scheduleEvent(function()
      loginReadOnlyEvent = nil
      local gc = getConsole()
      if gc then
        tryActivatePendingReadOnly(gc)
      end
    end, 180)
  end
end

function M.onChannelList()
  local gc = getConsole()
  if not gc or not gc.channelsWindow or gc.channelsWindow:isDestroyed() then
    return
  end
  local listPanel = gc.channelsWindow:getChildById('channelList')
  if not listPanel or listPanel:isDestroyed() then
    return
  end

  local cfg = settingsMod and settingsMod.get() or nil
  local customList = (cfg and cfg.messages and type(cfg.messages.customTabs) == 'table') and cfg.messages.customTabs or {}
  if #customList == 0 then
    return
  end

  local count = listPanel:getChildCount()
  for i = 1, #customList do
    local name = customList[i]
    if type(name) == 'string' and name ~= '' then
      local label = g_ui.createWidget('ChannelListLabel', listPanel)
      if label then
        label.isBarbelCustomChannel = true
        label.barbelTabName = name
        label:setText(name)
        local bg = (count % 2 == 0) and '#1d1d1d' or '#1a1a1a'
        label.baseBackground = bg
        label:setBackgroundColor(bg)
        label:setPhantom(false)
        label.onDoubleClick = function()
          if type(gc.doChannelListSubmit) == 'function' then
            gc.doChannelListSubmit()
          end
        end
        count = count + 1
      end
    end
  end
end

function M.onOpenChannel(channelId, channelName)
  if g_clock and g_clock.millis and g_clock.millis() <= loginOrderDeadlineMs then
    if tabOrderEvent then
      removeEvent(tabOrderEvent)
    end
    tabOrderEvent = scheduleEvent(function()
      tabOrderEvent = nil
      local gc = getConsole()
      if gc then
        applyTabOrder(gc)
      end
    end, 120)
  end

  if not pendingReadOnlyTarget or pendingReadOnlyTarget == 'none' then
    return
  end
  local channelIds = defaultsMod and defaultsMod.READ_ONLY_CHANNEL_IDS or {}
  local expectedId = channelIds[pendingReadOnlyTarget]
  local matches = false
  if expectedId ~= nil and channelId == expectedId then
    if not (channelId == 0 and channelName == 'NPCs') then
      matches = true
    end
  elseif type(channelName) == 'string' and channelName:lower() == pendingReadOnlyTarget:lower() then
    matches = true
  end

  if not matches then
    return
  end

  pendingReadOnlyTarget = nil
  if pendingTimeoutEvent then
    removeEvent(pendingTimeoutEvent)
    pendingTimeoutEvent = nil
  end

  local targetName = channelName
  if channelRoEvent then
    removeEvent(channelRoEvent)
  end
  channelRoEvent = scheduleEvent(function()
    channelRoEvent = nil
    local gc = getConsole()
    if gc and type(gc.activateReadOnlyMode) == 'function' and gc.getTab and gc.getTab(targetName) then
      gc.activateReadOnlyMode(targetName)
    end
  end, 50)
end

function M.onCloseChannel(channelId)
  local gc = getConsole()
  if not gc then return end
  if parkedTab and not parkedTab:isDestroyed() and parkedTab.channelId == channelId then
    unparkTab(gc)
    if isReadOnlyVisible(gc) then
      pcall(gc.clearReadOnlyTab)
      pcall(gc.toggleReadOnlyMode)
    end
    activeReadOnlyName = nil
  end
end

function M.onGameEnd()
  cancelTimers()
  pendingReadOnlyTarget = nil
  lastGuildSender = nil
  guildColorIndex = 0
  local gc = getConsole()
  if gc then
    unparkTab(gc)
  end
  activeReadOnlyName = nil
end

local function hookConsoleFn(gc, fnName, builder)
  if type(gc[fnName]) ~= 'function' then
    g_logger.warning('[BarbelChat] Brak funkcji docelowej: game_console.' .. tostring(fnName))
    return
  end
  local orig = gc[fnName]
  local wrapper = builder(orig)
  origFns[fnName] = orig
  wrappedFns[fnName] = wrapper
  gc[fnName] = wrapper
end

function M.install(settingsModule, defaultsModule)
  if installed then
    return
  end
  local gc = getConsole()
  if not gc or not gc.consoleTabBar or gc.consoleTabBar:isDestroyed() then
    g_logger.warning('[BarbelChat] Brak modules.game_console lub consoleTabBar — pominieto hooki konsoli.')
    return
  end

  settingsMod = settingsModule
  defaultsMod = defaultsModule
  installed = true
  uninstalling = false

  local tabBar = gc.consoleTabBar

  -- Instancyjne hooki na consoleTabBar (getTab, selectTab, onTabChange)
  origTabBarGetTab = tabBar.getTab
  wrappedTabBarGetTab = function(self, name)
    local ok, res = xpcall(function()
      local found = origTabBarGetTab(self, name)
      if found then
        return found
      end
      if parkedTab and not parkedTab:isDestroyed() and type(name) == 'string' then
        if parkedTab:getText():lower() == name:lower() then
          return parkedTab
        end
      end
      return nil
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelChat] Blad tabBar.getTab:\n' .. tostring(res))
      return origTabBarGetTab(self, name)
    end
    return res
  end
  tabBar.getTab = wrappedTabBarGetTab

  origTabBarSelectTab = tabBar.selectTab
  wrappedTabBarSelectTab = function(self, tab)
    if tab and tab == parkedTab then
      return
    end
    return origTabBarSelectTab(self, tab)
  end
  tabBar.selectTab = wrappedTabBarSelectTab

  origTabBarOnTabChange = tabBar.onTabChange
  if type(origTabBarOnTabChange) == 'function' then
    wrappedTabBarOnTabChange = function(self, tab)
      local ok, err = xpcall(function()
        origTabBarOnTabChange(self, tab)
        if isProtectedBarbelTab(tab) and gc.consolePanel and not gc.consolePanel:isDestroyed() then
          local closeBtn = gc.consolePanel:getChildById('closeChannelButton')
          if closeBtn and not closeBtn:isDestroyed() then
            closeBtn:disable()
          end
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad onTabChange:\n' .. tostring(err))
        return origTabBarOnTabChange(self, tab)
      end
    end
    tabBar.onTabChange = wrappedTabBarOnTabChange
  end

  -- Hooki na funkcjach modules.game_console
  hookConsoleFn(gc, 'addPrivateText', function(orig)
    return function(text, speaktype, name, isPrivateCommand, creatureName)
      local ok, err = xpcall(function()
        local cfg = settingsMod and settingsMod.get() or nil
        local openNew = cfg and cfg.general and cfg.general.openPrivateInNewTab == true
        if openNew and speaktype and not speaktype.npcChat and not isPrivateCommand and type(name) == 'string' and name ~= '' then
          local privateTab = gc.getTab(name)
          if privateTab == nil then
            privateTab = gc.addTab(name, false)
            if gc.channels then
              gc.channels[name] = name
            end
            if privateTab then
              privateTab.npcChat = speaktype.npcChat
              gc.addTabText(text, speaktype, privateTab, creatureName)
              return
            end
          end
        end
        orig(text, speaktype, name, isPrivateCommand, creatureName)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad addPrivateText:\n' .. tostring(err))
        return orig(text, speaktype, name, isPrivateCommand, creatureName)
      end
    end
  end)

  hookConsoleFn(gc, 'removeTab', function(orig)
    return function(tab)
      local ok, err = xpcall(function()
        local targetTab = tab
        if type(targetTab) == 'string' then
          targetTab = gc.getTab(targetTab)
        end
        if not uninstalling and isProtectedBarbelTab(targetTab) then
          return
        end
        if targetTab and isCustomBarbelTab(targetTab) then
          local low = targetTab:getText():lower()
          customTabs[low] = nil
        end
        if targetTab and targetTab == parkedTab then
          unparkTab(gc)
          if isReadOnlyVisible(gc) then
            pcall(gc.clearReadOnlyTab)
            pcall(gc.toggleReadOnlyMode)
          end
          activeReadOnlyName = nil
        end
        orig(tab)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad removeTab:\n' .. tostring(err))
        return orig(tab)
      end
    end
  end)

  hookConsoleFn(gc, 'sendMessage', function(orig)
    return function(message, tab)
      local current = tab or (gc.getCurrentTab and gc.getCurrentTab() or nil)
      if (isProtectedBarbelTab(current) or isCustomBarbelTab(current)) and gc.defaultTab then
        return orig(message, gc.defaultTab)
      end
      return orig(message, tab)
    end
  end)

  hookConsoleFn(gc, 'doChannelListSubmit', function(orig)
    return function(...)
      local args = { ... }
      local n = select('#', ...)
      local ok, err = xpcall(function()
        if gc.channelsWindow and not gc.channelsWindow:isDestroyed() then
          local openPriv = gc.channelsWindow:getChildById('openPrivateChannelWith')
          local privText = openPriv and openPriv:getText() or ''
          if privText == '' then
            local listPanel = gc.channelsWindow:getChildById('channelList')
            local sel = listPanel and listPanel:getFocusedChild() or nil
            if sel and sel.isBarbelCustomChannel and type(sel.barbelTabName) == 'string' then
              local name = sel.barbelTabName
              local tab = gc.getTab(name) or gc.addTab(name, true)
              if tab then
                tab.isBarbelCustomTab = true
                customTabs[name:lower()] = tab
                if gc.consoleTabBar and tab ~= parkedTab then
                  gc.consoleTabBar:selectTab(tab)
                end
              end
              gc.channelsWindow:destroy()
              return
            end
          end
        end
        orig(unpack(args, 1, n))
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad doChannelListSubmit:\n' .. tostring(err))
        return orig(unpack(args, 1, n))
      end
    end
  end)

  hookConsoleFn(gc, 'activateReadOnlyMode', function(orig)
    return function(channelName)
      local ok, err = xpcall(function()
        if parkedTab and (not parkedTab:isDestroyed()) and type(channelName) == 'string' then
          if parkedTab:getText():lower() ~= channelName:lower() then
            unparkTab(gc)
          end
        end
        orig(channelName)
        activeReadOnlyName = channelName
        trimReadOnlyBuffer(gc)

        local cfg = settingsMod and settingsMod.get() or nil
        if cfg and cfg.general and cfg.general.hideActiveReadOnlyFromMainBar == true then
          local tab = gc.getTab and gc.getTab(channelName) or nil
          if tab and not tab:isDestroyed() then
            parkTab(gc, tab)
          end
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad activateReadOnlyMode:\n' .. tostring(err))
        return orig(channelName)
      end
    end
  end)

  hookConsoleFn(gc, 'clearReadOnlyTab', function(orig)
    return function(...)
      local args = { ... }
      local n = select('#', ...)
      local ok, err = xpcall(function()
        orig(unpack(args, 1, n))
        activeReadOnlyName = nil
        unparkTab(gc)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad clearReadOnlyTab:\n' .. tostring(err))
        return orig(unpack(args, 1, n))
      end
    end
  end)

  hookConsoleFn(gc, 'toggleReadOnlyMode', function(orig)
    return function(...)
      local args = { ... }
      local n = select('#', ...)
      local ok, err = xpcall(function()
        orig(unpack(args, 1, n))
        if not isReadOnlyVisible(gc) then
          activeReadOnlyName = nil
          unparkTab(gc)
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad toggleReadOnlyMode:\n' .. tostring(err))
        return orig(unpack(args, 1, n))
      end
    end
  end)

  hookConsoleFn(gc, 'addTabText', function(orig)
    return function(text, speaktype, tab, creatureName)
      local finalSpeak = speaktype
      local cfg = settingsMod and settingsMod.get() or nil
      if cfg and cfg.general and cfg.general.guildAlternateColors == true
        and tab and not tab:isDestroyed() and tab.channelId == 0 and tab:getText() ~= 'NPCs'
        and type(creatureName) == 'string' and creatureName ~= ''
        and type(speaktype) == 'table' and not speaktype.colored then
        local senderLow = creatureName:lower()
        if senderLow ~= lastGuildSender then
          guildColorIndex = (guildColorIndex == 1) and 2 or 1
          lastGuildSender = senderLow
        end
        local copy = {}
        for k, v in pairs(speaktype) do
          copy[k] = v
        end
        copy.color = (guildColorIndex == 1) and (cfg.general.guildColorA or '#FFE066') or (cfg.general.guildColorB or '#9CDCFE')
        finalSpeak = copy
      end
      local res = orig(text, finalSpeak, tab, creatureName)
      pcall(trimReadOnlyBuffer, gc)
      return res
    end
  end)

  hookConsoleFn(gc, 'clear', function(orig)
    return function(...)
      local args = { ... }
      local n = select('#', ...)
      local ok, err = xpcall(function()
        unparkTab(gc)
        saveCurrentTabOrder(gc)
        activeReadOnlyName = nil
        lastGuildSender = nil
        guildColorIndex = 0
        orig(unpack(args, 1, n))
        if eventLogTab and not eventLogTab:isDestroyed() and eventLogTab.tabPanel then
          local buf = eventLogTab.tabPanel:getChildById('consoleBuffer')
          if buf and not buf:isDestroyed() then
            buf:destroyChildren()
          end
        end
        for _, ctab in pairs(customTabs) do
          if ctab and not ctab:isDestroyed() and ctab.tabPanel then
            local buf = ctab.tabPanel:getChildById('consoleBuffer')
            if buf and not buf:isDestroyed() then
              buf:destroyChildren()
            end
          end
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelChat] Blad clear:\n' .. tostring(err))
        return orig(unpack(args, 1, n))
      end
    end
  end)

  M.ensureLegacyConsoleFiltersEnabled()
  M.ensureEventLogTab()
  M.syncCustomTabs()
  if g_game and g_game.isOnline and g_game.isOnline() then
    M.ensureLootTabOpen()
  end
end

function M.uninstall()
  if not installed then
    return
  end
  uninstalling = true
  cancelTimers()
  pendingReadOnlyTarget = nil

  local gc = getConsole()
  if gc then
    unparkTab(gc)

    for lowKey, ctab in pairs(customTabs) do
      if ctab and not ctab:isDestroyed() then
        if activeReadOnlyName and activeReadOnlyName:lower() == lowKey and isReadOnlyVisible(gc) then
          pcall(gc.clearReadOnlyTab)
          pcall(gc.toggleReadOnlyMode)
        end
        if gc.consoleTabBar and not gc.consoleTabBar:isDestroyed() then
          if gc.consoleTabBar:getCurrentTab() == ctab and gc.defaultTab and not gc.defaultTab:isDestroyed() then
            gc.consoleTabBar:selectTab(gc.defaultTab)
          end
          pcall(function() gc.consoleTabBar:removeTab(ctab) end)
        end
      end
    end
    customTabs = {}

    local tabName = defaultsMod and defaultsMod.EVENT_LOG_TAB or 'Event Log'
    if eventLogTab and not eventLogTab:isDestroyed() then
      if activeReadOnlyName and activeReadOnlyName:lower() == tabName:lower() and isReadOnlyVisible(gc) then
        pcall(gc.clearReadOnlyTab)
        pcall(gc.toggleReadOnlyMode)
      end
      if gc.consoleTabBar and not gc.consoleTabBar:isDestroyed() then
        if gc.consoleTabBar:getCurrentTab() == eventLogTab and gc.defaultTab and not gc.defaultTab:isDestroyed() then
          gc.consoleTabBar:selectTab(gc.defaultTab)
        end
        pcall(function() gc.consoleTabBar:removeTab(eventLogTab) end)
      end
    end
    eventLogTab = nil
    activeReadOnlyName = nil

    local tabBar = gc.consoleTabBar
    if tabBar and not tabBar:isDestroyed() then
      if tabBar.getTab == wrappedTabBarGetTab then
        tabBar.getTab = origTabBarGetTab
      end
      if tabBar.selectTab == wrappedTabBarSelectTab then
        tabBar.selectTab = origTabBarSelectTab
      end
      if wrappedTabBarOnTabChange and tabBar.onTabChange == wrappedTabBarOnTabChange then
        tabBar.onTabChange = origTabBarOnTabChange
      end
    end

    for fnName, orig in pairs(origFns) do
      if gc[fnName] == wrappedFns[fnName] then
        gc[fnName] = orig
      end
    end
  end

  origFns = {}
  wrappedFns = {}
  origTabBarGetTab = nil
  wrappedTabBarGetTab = nil
  origTabBarSelectTab = nil
  wrappedTabBarSelectTab = nil
  origTabBarOnTabChange = nil
  wrappedTabBarOnTabChange = nil
  settingsMod = nil
  defaultsMod = nil
  installed = false
  uninstalling = false
end

return M
