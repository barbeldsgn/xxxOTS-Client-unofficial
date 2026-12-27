-- Defensywny hook na zdarzenia kontenerow (game_containers) rysujacy badge'e Delivery i Imbuement.
-- Wylacznie sprawdzenia O(1), wykluczenie Tier > 0, pelne sprzatanie w uninstall().

local M = {}

local installed = false
local dataProvider = nil
local badgesMod = nil
local pendingContainers = {}
local pendingSlots = {}
local handlers = nil

local function safeRun(label, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    g_logger.error('[BarbelStash.ContainerBadges] Blad (' .. label .. '):\n' .. tostring(err))
  end
end

local function refreshSingleSlot(container, slot)
  if not installed or not container or not container.itemsPanel or container.itemsPanel:isDestroyed() then
    return
  end
  local itemWidget = container.itemsPanel:getChildById('item' .. tostring(slot))
  if not itemWidget or itemWidget:isDestroyed() then
    return
  end
  local item = container:getItem(slot)
  badgesMod.applyContainerSlotBadges(itemWidget, item, dataProvider)
end

local function refreshContainer(container)
  if not installed or not container or not container.itemsPanel or container.itemsPanel:isDestroyed() then
    return
  end
  local cap = container:getCapacity() or 0
  for slot = 0, cap - 1 do
    local itemWidget = container.itemsPanel:getChildById('item' .. tostring(slot))
    if itemWidget and not itemWidget:isDestroyed() then
      badgesMod.applyContainerSlotBadges(itemWidget, container:getItem(slot), dataProvider)
    end
  end
end

local function scheduleContainerRefresh(container)
  if not installed or not container then
    return
  end
  local cid = container:getId()
  if pendingContainers[cid] then
    return
  end
  pendingContainers[cid] = true
  addEvent(function()
    pendingContainers[cid] = nil
    if not installed then
      return
    end
    safeRun('refreshContainer', function()
      local live = g_game.getContainer and g_game.getContainer(cid) or container
      if live then
        refreshContainer(live)
      end
    end)
  end)
end

local function scheduleSlotRefresh(container, slot)
  if not installed or not container or slot == nil then
    return
  end
  local cid = container:getId()
  local key = tostring(cid) .. ':' .. tostring(slot)
  if pendingSlots[key] then
    return
  end
  pendingSlots[key] = true
  addEvent(function()
    pendingSlots[key] = nil
    if not installed then
      return
    end
    safeRun('refreshSlot', function()
      local live = g_game.getContainer and g_game.getContainer(cid) or container
      if live then
        refreshSingleSlot(live, slot)
      end
    end)
  end)
end

function M.refreshAllOpenContainers()
  if not installed or not g_game or type(g_game.getContainers) ~= 'function' then
    return
  end
  safeRun('refreshAllOpenContainers', function()
    for _, container in pairs(g_game.getContainers()) do
      refreshContainer(container)
    end
  end)
end

function M.install(dp, badges)
  if installed then
    M.refreshAllOpenContainers()
    return
  end
  if not Container or not dp or not badges then
    g_logger.warning('[BarbelStash.ContainerBadges] Pominieto instalacje hooka (brak Container/zaleznosci).')
    return
  end

  dataProvider = dp
  badgesMod = badges
  dataProvider.ensureWikiIndexes()

  handlers = {
    onOpen = function(container)
      scheduleContainerRefresh(container)
    end,
    onSizeChange = function(container)
      scheduleContainerRefresh(container)
    end,
    onAddItem = function(container)
      scheduleContainerRefresh(container)
    end,
    onRemoveItem = function(container)
      scheduleContainerRefresh(container)
    end,
    onUpdateItem = function(container, slot)
      scheduleSlotRefresh(container, slot)
    end,
  }

  local ok, err = xpcall(function()
    connect(Container, handlers)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelStash.ContainerBadges] Nie udalo sie podpiac hooka Container:\n' .. tostring(err))
    handlers = nil
    return
  end

  installed = true
  if BarbelLib then
    BarbelLib.refreshContainerBadges = M.refreshAllOpenContainers
  end
  M.refreshAllOpenContainers()
end

function M.uninstall()
  if BarbelLib and BarbelLib.refreshContainerBadges == M.refreshAllOpenContainers then
    BarbelLib.refreshContainerBadges = nil
  end
  if handlers and Container then
    pcall(function()
      disconnect(Container, handlers)
    end)
  end
  handlers = nil
  installed = false
  pendingContainers = {}
  pendingSlots = {}

  if badgesMod and g_game and type(g_game.getContainers) == 'function' then
    safeRun('cleanupOpenContainers', function()
      for _, container in pairs(g_game.getContainers()) do
        if container and container.itemsPanel and not container.itemsPanel:isDestroyed() then
          local cap = container:getCapacity() or 0
          for slot = 0, cap - 1 do
            local itemWidget = container.itemsPanel:getChildById('item' .. tostring(slot))
            if itemWidget then
              badgesMod.removeContainerSlotBadges(itemWidget)
            end
          end
        end
      end
    end)
  end

  dataProvider = nil
  badgesMod = nil
end

return M
