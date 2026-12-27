-- Defensywne hooki na modules.game_quickloot.QuickLoot (globalna synchronizacja Loot Listy)

local M = {}

local REQUIRED_METHODS = {
  'load',
  'save',
  'addLootList',
  'removeLootList',
  'clearFilterItems',
  'filter',
}

local state = {
  installed = false,
  loaded = false,
  inStart = false,
  cachedGlobal = nil,
  target = nil,
  originals = {},
  wrappers = {},
  store = nil,
  migrator = nil,
}

local function getServerFilterValue(filter)
  if filter == 2 then
    return 1
  end
  return 0
end

local function hasValidQuickLootData(ql)
  if type(ql) ~= 'table' or type(ql.data) ~= 'table' then
    return false
  end
  local loots = ql.data.loots
  if type(loots) ~= 'table' then
    return false
  end
  return type(loots[1]) == 'table' and type(loots[2]) == 'table'
end

local function loadIntoQuickLoot(ql, forceDiskRead)
  if not state.store or not state.migrator then
    return false
  end

  local globalData = state.cachedGlobal
  if forceDiskRead or not globalData then
    local loaded, err = state.migrator.loadOrMigrate(state.store)
    if loaded then
      globalData = loaded
    elseif not globalData then
      g_logger.error('[BarbelQuickLoot] Nie udalo sie wczytac globalnej listy: ' .. tostring(err))
      return false
    end
  end

  state.cachedGlobal = globalData
  ql.data = state.store.toQuickLootData(globalData)
  state.loaded = true
  return true
end

local function ensureLoaded(ql)
  if state.loaded and hasValidQuickLootData(ql) then
    return true
  end
  return loadIntoQuickLoot(ql, true)
end

local function persistFromQuickLoot(ql)
  if not state.store then
    return false
  end
  if not state.loaded or not hasValidQuickLootData(ql) then
    g_logger.warning('[BarbelQuickLoot] Pominieto zapis przed wczytaniem globalnej listy.')
    return false
  end

  local updated = state.store.fromQuickLootData(ql.data, state.cachedGlobal)
  local ok, err = state.store.save(updated)
  if not ok then
    g_logger.error('[BarbelQuickLoot] Blad zapisu global_loot_list.json: ' .. tostring(err))
    return false
  end

  state.cachedGlobal = updated
  return true
end

local function installWrapper(ql, name, wrapperFn)
  state.originals[name] = ql[name]
  state.wrappers[name] = wrapperFn
  ql[name] = wrapperFn
end

-- Synchronizuje biezacy stan globalnej listy z serwerem i otwartym oknem Manage Containers.
function M.syncToGame()
  if not state.installed or not state.target then
    return
  end

  local ql = state.target
  if not ensureLoaded(ql) then
    return
  end

  if not g_game or not g_game.isOnline() then
    return
  end
  if not g_game.getFeature(GameThingQuickLoot) then
    return
  end

  local activeFilter = state.store.normalizeFilter(ql.data.filter)
  local activeList = ql.data.loots[activeFilter] or {}
  pcall(g_game.requestQuickLootBlackWhiteList, getServerFilterValue(activeFilter), #activeList, activeList)

  local mod = modules and modules.game_quickloot
  local ctrl = mod and mod.quickLootController
  if ctrl and ctrl.ui and ctrl.ui:isVisible() and type(ql.loadFilterItems) == 'function' then
    pcall(ql.loadFilterItems)
  end
end

function M.install(store, migrator)
  if state.installed then
    return true
  end

  local mod = modules and modules.game_quickloot
  local ql = mod and mod.QuickLoot
  if type(ql) ~= 'table' then
    g_logger.warning('[BarbelQuickLoot] Brak celu hooka: modules.game_quickloot.QuickLoot')
    return false
  end

  for i = 1, #REQUIRED_METHODS do
    local name = REQUIRED_METHODS[i]
    if type(ql[name]) ~= 'function' then
      g_logger.warning('[BarbelQuickLoot] Brak metody celu hooka: QuickLoot.' .. name)
      return false
    end
  end

  state.store = store
  state.migrator = migrator
  state.target = ql
  state.originals = {}
  state.wrappers = {}
  state.loaded = false
  state.inStart = false
  state.cachedGlobal = nil

  -- Wczytaj globalna liste od razu przy instalacji hooka, zanim przyjdzie onQuickLootContainers.
  loadIntoQuickLoot(ql, true)

  local origLoad = ql.load
  installWrapper(ql, 'load', function()
    local ok, err = xpcall(function()
      loadIntoQuickLoot(ql, true)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.load:\n' .. tostring(err))
      return origLoad()
    end
  end)

  local origSave = ql.save
  installWrapper(ql, 'save', function()
    local ok, err = xpcall(function()
      persistFromQuickLoot(ql)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.save:\n' .. tostring(err))
      return origSave()
    end
  end)

  local origAdd = ql.addLootList
  installWrapper(ql, 'addLootList', function(itemId, filter)
    local ok, res = xpcall(function()
      ensureLoaded(ql)
      local ret = origAdd(itemId, filter)
      persistFromQuickLoot(ql)
      return ret
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.addLootList:\n' .. tostring(res))
      return origAdd(itemId, filter)
    end
    return res
  end)

  local origRemove = ql.removeLootList
  installWrapper(ql, 'removeLootList', function(itemId, filter)
    local ok, res = xpcall(function()
      ensureLoaded(ql)
      local ret = origRemove(itemId, filter)
      persistFromQuickLoot(ql)
      return ret
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.removeLootList:\n' .. tostring(res))
      return origRemove(itemId, filter)
    end
    return res
  end)

  local origClear = ql.clearFilterItems
  installWrapper(ql, 'clearFilterItems', function()
    local ok, res = xpcall(function()
      ensureLoaded(ql)
      local ret = origClear()
      persistFromQuickLoot(ql)
      return ret
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.clearFilterItems:\n' .. tostring(res))
      return origClear()
    end
    return res
  end)

  local origFilter = ql.filter
  installWrapper(ql, 'filter', function(widget, isChecked)
    local ok, res = xpcall(function()
      ensureLoaded(ql)
      local prevFilter = state.cachedGlobal and state.cachedGlobal.filter or nil
      local ret = origFilter(widget, isChecked)
      local newFilter = ql.data and state.store.normalizeFilter(ql.data.filter) or nil
      if not state.inStart and newFilter and newFilter ~= prevFilter then
        persistFromQuickLoot(ql)
      end
      return ret
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.filter:\n' .. tostring(res))
      return origFilter(widget, isChecked)
    end
    return res
  end)

  if type(ql.start) == 'function' then
    local origStart = ql.start
    installWrapper(ql, 'start', function(quickLootFallbackToMainContainer, lootContainers)
      local ok, res = xpcall(function()
        ensureLoaded(ql)
        state.inStart = true
        local startOk, startRes = xpcall(function()
          return origStart(quickLootFallbackToMainContainer, lootContainers)
        end, debug.traceback)
        state.inStart = false
        if not startOk then
          error(startRes)
        end
        return startRes
      end, debug.traceback)
      if not ok then
        state.inStart = false
        g_logger.error('[BarbelQuickLoot] Blad w hooku QuickLoot.start:\n' .. tostring(res))
        return origStart(quickLootFallbackToMainContainer, lootContainers)
      end
      return res
    end)
  end

  state.installed = true
  return true
end

function M.uninstall()
  if not state.installed then
    return
  end

  local ql = state.target
  if type(ql) == 'table' then
    for name, origFn in pairs(state.originals) do
      if ql[name] == state.wrappers[name] then
        ql[name] = origFn
      end
    end
  end

  state.installed = false
  state.loaded = false
  state.inStart = false
  state.cachedGlobal = nil
  state.target = nil
  state.originals = {}
  state.wrappers = {}
  state.store = nil
  state.migrator = nil
end

function M.isInstalled()
  return state.installed
end

return M
