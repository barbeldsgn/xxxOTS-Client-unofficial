-- Modul: barbel_minimap (rozsuwana minimapa z nazwami stref, sciezka auto-walka i systemem 35 znacznikow)
-- Podpliki:
--   core/settings.lua            - odczyt/zapis /barbel_settings/barbel_minimap/global.json (+ .bak)
--   core/marks_store.lua         - natychmiastowy zapis/odczyt /barbel_settings/barbel_minimap/marks.json (+ .bak)
--   core/mark_style.lua          - 35 ikon, 4 Color, 5 Border, 7 Animation + 1 wspolny timer animacji
--   core/areas.lua               - rozpoznawanie stref z barbel_wiki/custom/minimap-areas-info.lua
--   core/layout_dock.lua         - dokowanie nad 1-3 kolumnami, margin-top i resize w pionie
--   core/path_tracker.lua        - sciezka auto-walka po kliknieciu w minimape (>10 kratek) + pinezka
--   ui/minimap_interactions.lua  - tlumienie scrolla, LPM drag vs mapclick, rozszerzone menu PPM (Quick Menu)
--   ui/overlay_controls.lua      - kompas, dzien/noc, pietra, zoom, Cyclopedia/Fullscreen
--   ui/mark_dialog.lua/.otui     - okno Create Mark / Edit Mark (Location, Type 5x7, Right-click Menu drag & drop)
--   ui/mark_settings_dialog.*    - okno Mark Settings (Preview na zywo, Color, Border, Animation)

local function safeDofile(relPath)
  local ok, res = xpcall(function() return dofile(relPath) end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelMinimap] Blad ladowania ' .. tostring(relPath) .. ':\n' .. tostring(res))
    return nil
  end
  return res
end

local Settings = safeDofile('core/settings.lua')
local MarksStore = safeDofile('core/marks_store.lua')
local MarkStyle = safeDofile('core/mark_style.lua')
local Areas = safeDofile('core/areas.lua')
local LayoutDock = safeDofile('core/layout_dock.lua')
local PathTracker = safeDofile('core/path_tracker.lua')
local Interactions = safeDofile('ui/minimap_interactions.lua')
local Overlay = safeDofile('ui/overlay_controls.lua')
local MarkDialog = safeDofile('ui/mark_dialog.lua')
local MarkSettingsDialog = safeDofile('ui/mark_settings_dialog.lua')

local controller = Controller:new()
local uiPanel = nil
local minimapWidget = nil
local cfg = nil
local iconTopMenu = nil
local otmm = true

local prevGameMinimapModule = nil
local bridgeTable = nil
local mapLoaded = false
local allMarks = {}
local marksByFloor = {}
local renderedFloor = nil
local lastSyncX, lastSyncY = nil, nil

local VIEWPORT_RADIUS = 220
local RESYNC_MOVE_DIST = 64

local MENU_HOOK_CATEGORY = 'barbel_minimap'
local MENU_HOOK_NAME = 'Create marker'
local KEYBIND_CATEGORY = 'Minimap'
local KEYBIND_ACTION = 'Create marker'

local function saveSettings()
  if not cfg or not Settings then
    return
  end
  if minimapWidget and not minimapWidget:isDestroyed() then
    cfg.zoom = minimapWidget.zoomMinimap or minimapWidget:getZoom() or cfg.zoom
    cfg.zoomFull = minimapWidget.zoomFullmap or cfg.zoomFull
  end
  Settings.save(cfg)
end

local function saveMarksNow()
  if MarksStore then
    MarksStore.save(allMarks)
  end
end

local function rebuildFloorIndex()
  marksByFloor = {}
  for i = 1, #allMarks do
    local m = allMarks[i]
    local list = marksByFloor[m.z]
    if not list then
      list = {}
      marksByFloor[m.z] = list
    end
    list[#list + 1] = m
  end
end

local function upsertMarkInMemory(pos, iconId, desc)
  if not pos then return end
  for i = 1, #allMarks do
    local m = allMarks[i]
    if m.x == pos.x and m.y == pos.y and m.z == pos.z then
      m.icon = iconId
      m.description = tostring(desc or '')
      saveMarksNow()
      return
    end
  end
  local entry = {
    x = pos.x,
    y = pos.y,
    z = pos.z,
    icon = iconId,
    description = tostring(desc or ''),
  }
  allMarks[#allMarks + 1] = entry
  local list = marksByFloor[entry.z]
  if not list then
    list = {}
    marksByFloor[entry.z] = list
  end
  list[#list + 1] = entry
  saveMarksNow()
end

local function removeMarkFromMemory(pos)
  if not pos then return end
  for i = #allMarks, 1, -1 do
    local m = allMarks[i]
    if m.x == pos.x and m.y == pos.y and m.z == pos.z then
      table.remove(allMarks, i)
    end
  end
  local list = marksByFloor[pos.z]
  if list then
    for i = #list, 1, -1 do
      local m = list[i]
      if m.x == pos.x and m.y == pos.y then
        table.remove(list, i)
      end
    end
  end
  saveMarksNow()
end

local function clearPermanentFlags()
  if not minimapWidget or minimapWidget:isDestroyed() or not minimapWidget.flags then
    return
  end
  for i = #minimapWidget.flags, 1, -1 do
    local f = minimapWidget.flags[i]
    if f and not f:isDestroyed() and not f.temporary then
      f:destroy()
    end
  end
end

-- Renderuje tylko znaczniki w widocznym promieniu kamery (eliminuje lag przy TP na pietrach z >1000 markerami)
local function syncMarksForCamera(camPos, force)
  if not minimapWidget or minimapWidget:isDestroyed() or not camPos or camPos.z == nil then
    return
  end
  local cx = math.floor(camPos.x or 0)
  local cy = math.floor(camPos.y or 0)
  local cz = camPos.z

  if not force and renderedFloor == cz and lastSyncX ~= nil and lastSyncY ~= nil then
    if math.abs(cx - lastSyncX) < RESYNC_MOVE_DIST and math.abs(cy - lastSyncY) < RESYNC_MOVE_DIST then
      return
    end
  end

  renderedFloor = cz
  lastSyncX = cx
  lastSyncY = cy
  clearPermanentFlags()

  local list = marksByFloor[cz]
  if not list then
    return
  end

  local minX, maxX = cx - VIEWPORT_RADIUS, cx + VIEWPORT_RADIUS
  local minY, maxY = cy - VIEWPORT_RADIUS, cy + VIEWPORT_RADIUS
  for i = 1, #list do
    local m = list[i]
    if m.x >= minX and m.x <= maxX and m.y >= minY and m.y <= maxY then
      minimapWidget:addFlag({ x = m.x, y = m.y, z = m.z }, m.icon, m.description, false)
    end
  end
end

local function getThingMapPosition(lookThing, useThing, creatureThing)
  local thing = lookThing or useThing or creatureThing
  if not thing or type(thing.getPosition) ~= 'function' then
    return nil
  end
  local pos = thing:getPosition()
  if not pos or not pos.x or pos.x <= 0 or pos.x >= 65535 then
    return nil
  end
  return pos
end

local function openCreateMarkDialog(pos)
  if not pos or not minimapWidget or minimapWidget:isDestroyed() or not MarkDialog or not MarkStyle then
    return
  end
  MarkDialog.open({
    mode = 'create',
    pos = { x = pos.x, y = pos.y, z = pos.z },
    initialIcon = cfg and cfg.quickMenuIcons and cfg.quickMenuIcons[1] or 0,
    initialDescription = '',
    quickMenuIcons = cfg and cfg.quickMenuIcons or { 0, 1, 2, 3, 4 },
    markStyle = MarkStyle,
    onConfirm = function(result)
      if cfg and result.quickMenuIcons then
        cfg.quickMenuIcons = result.quickMenuIcons
        saveSettings()
      end
      if minimapWidget and not minimapWidget:isDestroyed() then
        -- Jesli w tym punkcie jest juz nietymczasowy znacznik, zastap go
        local existing = minimapWidget:getFlag(result.pos)
        if existing and not existing.temporary then
          existing:destroy()
        end
        upsertMarkInMemory(result.pos, result.icon, result.description)
        if renderedFloor == result.pos.z then
          minimapWidget:addFlag(result.pos, result.icon, result.description, false)
        end
      end
    end,
  })
end

local function openEditMarkDialog(flagWidget)
  if not flagWidget or flagWidget:isDestroyed() or not flagWidget.pos or not MarkDialog or not MarkStyle then
    return
  end
  MarkDialog.open({
    mode = 'edit',
    pos = { x = flagWidget.pos.x, y = flagWidget.pos.y, z = flagWidget.pos.z },
    initialIcon = flagWidget.markId or 0,
    initialDescription = flagWidget.description or '',
    quickMenuIcons = cfg and cfg.quickMenuIcons or { 0, 1, 2, 3, 4 },
    markStyle = MarkStyle,
    onConfirm = function(result)
      if cfg and result.quickMenuIcons then
        cfg.quickMenuIcons = result.quickMenuIcons
        saveSettings()
      end
      if flagWidget and not flagWidget:isDestroyed() then
        flagWidget.markId = result.icon
        flagWidget.icon = MarkStyle.getCyclopediaIconValue(result.icon)
        flagWidget.description = result.description
        flagWidget:setTooltip(result.description)
        MarkStyle.applyToWidget(flagWidget, result.icon)
        upsertMarkInMemory(flagWidget.pos, result.icon, result.description)
      end
    end,
  })
end

local function openMarkSettingsDialog()
  if not MarkSettingsDialog or not MarkStyle then
    return
  end
  local centerPos = nil
  if minimapWidget and not minimapWidget:isDestroyed() then
    centerPos = minimapWidget:getCameraPosition()
  end
  MarkSettingsDialog.open({
    markStyle = MarkStyle,
    centerPos = centerPos,
    onConfirm = function(chosen)
      if cfg then
        cfg.markColor = chosen.color
        cfg.markBorder = chosen.border
        cfg.markAnimation = chosen.animation
        saveSettings()
      end
      MarkStyle.setGlobalStyle(chosen.color, chosen.border, chosen.animation)
    end,
  })
end

local function openCreateMarkerAtPlayer()
  if not g_game or not g_game.isOnline() then
    return
  end
  local player = g_game.getLocalPlayer()
  if not player then
    return
  end
  local pos = player:getPosition()
  if pos and pos.x and pos.x > 0 and pos.x < 65535 then
    openCreateMarkDialog(pos)
  end
end

local function updateTitleForPosition(pos)
  if not uiPanel or uiPanel:isDestroyed() or not Areas then
    return
  end
  local titleLabel = uiPanel:recursiveGetChildById('titleLabel')
  local titleBar = uiPanel:recursiveGetChildById('titleBar')
  local name = Areas.getAreaName(pos)
  if titleLabel then
    titleLabel:setText(name)
  end
  if titleBar then
    if pos and pos.x and pos.y and pos.z then
      titleBar:setTooltip(string.format('%s\nPozycja: %d, %d, %d', name, pos.x, pos.y, pos.z))
    else
      titleBar:setTooltip(name)
    end
  end
end

local function onPositionChange(player, newPos)
  local p = player or g_game.getLocalPlayer()
  if not p then
    return
  end
  local pos = newPos or p:getPosition()
  if not pos then
    return
  end

  updateTitleForPosition(pos)

  if PathTracker then
    PathTracker.onPositionChange(p, pos)
  end

  if not minimapWidget or minimapWidget:isDestroyed() or minimapWidget:isDragging() then
    return
  end

  if not minimapWidget.fullMapView then
    minimapWidget:setCameraPosition(pos)
  end
  minimapWidget:setCrossPosition(pos)

  if Overlay then
    Overlay.refreshFloorIndicator()
  end
end

local function loadWorldMinimapData()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end

  g_minimap.clean()

  local minimapFile = '/minimap'
  local loadFnc = nil
  if otmm then
    minimapFile = minimapFile .. '.otmm'
    loadFnc = g_minimap.loadOtmm
  else
    minimapFile = minimapFile .. '_' .. g_game.getClientVersion() .. '.otcm'
    loadFnc = g_map.loadOtcm
  end

  if g_resources.fileExists(minimapFile) then
    loadFnc(minimapFile)
  end

  local fullMap = '/data/minimap/xxxots.otmm'
  if otmm and g_resources.fileExists(fullMap) then
    g_minimap.loadOtmm(fullMap)
  end

  -- Jedynym zrodlem trwalych znacznikow gracza jest globalny marks.json (indeks per pietro + viewport culling)
  allMarks = MarksStore and MarksStore.load() or {}
  rebuildFloorIndex()
  renderedFloor = nil
  lastSyncX, lastSyncY = nil, nil
  local camPos = minimapWidget:getCameraPosition()
  local player = g_game.getLocalPlayer()
  local startPos = (camPos and camPos.x and camPos) or (player and player:getPosition()) or { x = 32369, y = 32241, z = 7 }
  syncMarksForCamera(startPos, true)

  if cfg then
    minimapWidget.zoomMinimap = cfg.zoom
    minimapWidget.zoomFullmap = cfg.zoomFull
    minimapWidget:setZoom(cfg.zoom)
  end

  if Interactions then
    Interactions.refreshFlagMenus()
  end

  mapLoaded = true
end

local function saveWorldMinimapData()
  if not mapLoaded or not minimapWidget or minimapWidget:isDestroyed() then
    return
  end

  if otmm then
    g_minimap.saveOtmm('/minimap.otmm')
  else
    g_map.saveOtcm('/minimap_' .. g_game.getClientVersion() .. '.otcm')
  end

  saveSettings()
end

-- Publiczne API kompatybilne z oryginalnym modules.game_minimap
function getMiniMapUi()
  return minimapWidget
end

function toggle()
  if not iconTopMenu or not LayoutDock then
    return
  end
  if iconTopMenu:isOn() then
    LayoutDock.setHiddenByToggle(true)
    iconTopMenu:setOn(false)
  else
    LayoutDock.setHiddenByToggle(false)
    iconTopMenu:setOn(true)
  end
end

function extendedView(enabled)
  if enabled then
    if not iconTopMenu and modules.client_topmenu and modules.client_topmenu.addTopRightToggleButton then
      iconTopMenu = modules.client_topmenu.addTopRightToggleButton(
        'miniMap',
        tr('Show miniMap'),
        '/images/topbuttons/minimap',
        toggle
      )
      iconTopMenu:setOn(LayoutDock and LayoutDock.isVisible() or true)
    end
  else
    if iconTopMenu then
      iconTopMenu:destroy()
      iconTopMenu = nil
    end
  end

  if LayoutDock then
    LayoutDock.setExtendedView(enabled)
  end
end

function fullscreen()
  if Overlay then Overlay.toggleFullscreen() end
end

function openCyclopediaMap()
  if Overlay then Overlay.openCyclopediaMap() end
end

function zoomIn()
  if Overlay then Overlay.zoomIn() end
end

function zoomOut()
  if Overlay then Overlay.zoomOut() end
end

function upLayer()
  if Overlay then Overlay.upLayer() end
end

function downLayer()
  if Overlay then Overlay.downLayer() end
end

function resetMap()
  if Overlay then Overlay.resetMap() end
end

local function installCompatibilityBridge()
  if not modules then
    return
  end
  prevGameMinimapModule = modules.game_minimap
  bridgeTable = {
    getMiniMapUi = getMiniMapUi,
    extendedView = extendedView,
    toggle = toggle,
    fullscreen = fullscreen,
    openCyclopediaMap = openCyclopediaMap,
    zoomIn = zoomIn,
    zoomOut = zoomOut,
    upLayer = upLayer,
    downLayer = downLayer,
    resetMap = resetMap,
  }
  modules.game_minimap = bridgeTable
end

local function removeCompatibilityBridge()
  if not modules then
    return
  end
  if modules.game_minimap == bridgeTable then
    modules.game_minimap = prevGameMinimapModule
  end
  bridgeTable = nil
  prevGameMinimapModule = nil
end

function controller:onInit()
  if not Settings or not MarksStore or not MarkStyle or not Areas or not LayoutDock
    or not PathTracker or not Interactions or not Overlay or not MarkDialog or not MarkSettingsDialog then
    g_logger.error('[BarbelMinimap] Nie udalo sie zaladowac wszystkich podplikow modulu.')
    return
  end

  cfg = Settings.load()
  MarkStyle.setGlobalStyle(cfg.markColor, cfg.markBorder, cfg.markAnimation)

  local rootPanel = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  if not rootPanel then
    g_logger.error('[BarbelMinimap] Brak gameRootPanel — przerywam inicjalizacje.')
    return
  end

  local existing = rootPanel:getChildById('barbelMinimapPanel')
  if existing then
    existing:destroy()
  end

  uiPanel = g_ui.loadUI('barbel_minimap', rootPanel)
  if not uiPanel then
    g_logger.error('[BarbelMinimap] Nie udalo sie zaladowac barbel_minimap.otui.')
    return
  end

  minimapWidget = uiPanel:recursiveGetChildById('minimap')
  if not minimapWidget then
    g_logger.error('[BarbelMinimap] Brak widgetu minimap w barbel_minimap.otui.')
    return
  end

  LayoutDock.init(uiPanel, cfg, saveSettings)
  PathTracker.init(minimapWidget)

  Overlay.init(uiPanel, minimapWidget, controller, cfg, LayoutDock, {
    onSave = saveSettings,
    onZoomChanged = function()
      if PathTracker then PathTracker.onZoomChanged() end
      saveSettings()
    end,
    onCameraFloorChanged = function(camFloor)
      if minimapWidget and not minimapWidget:isDestroyed() then
        syncMarksForCamera(minimapWidget:getCameraPosition(), false)
      end
      if PathTracker then PathTracker.onCameraFloorChanged(camFloor) end
    end,
  })

  Interactions.init(minimapWidget, MarkStyle, {
    onMinimapClick = function(targetPos)
      if PathTracker then PathTracker.notifyMinimapClick(targetPos) end
    end,
    onZoomChanged = function()
      if PathTracker then PathTracker.onZoomChanged() end
      saveSettings()
    end,
    onFloorStep = function(delta)
      if delta < 0 then
        Overlay.upLayer()
      else
        Overlay.downLayer()
      end
    end,
    getQuickIcons = function()
      return cfg and cfg.quickMenuIcons or { 0, 1, 2, 3, 4 }
    end,
    onQuickAddMark = function(pos, iconId)
      if minimapWidget and not minimapWidget:isDestroyed() then
        local existingFlag = minimapWidget:getFlag(pos)
        if existingFlag and not existingFlag.temporary then
          existingFlag:destroy()
        end
        upsertMarkInMemory(pos, iconId, '')
        if renderedFloor == pos.z then
          minimapWidget:addFlag(pos, iconId, '', false)
        end
      end
    end,
    onRequestCreateMark = openCreateMarkDialog,
    onRequestEditMark = openEditMarkDialog,
    onRequestMarkSettings = openMarkSettingsDialog,
    onMarkUpdated = function(pos, iconId, desc)
      upsertMarkInMemory(pos, iconId, desc)
    end,
    onMarkDeleted = function(pos)
      removeMarkFromMemory(pos)
    end,
    onMarksChanged = saveMarksNow,
  })

  local origCameraChange = minimapWidget.onCameraPositionChange
  minimapWidget.onCameraPositionChange = function(self, cameraPos)
    if origCameraChange then
      origCameraChange(self, cameraPos)
    end
    if Overlay then
      Overlay.refreshFloorIndicator()
    end
  end

  installCompatibilityBridge()
  updateTitleForPosition(nil)

  if modules.game_interface and type(modules.game_interface.addMenuHook) == 'function' then
    modules.game_interface.addMenuHook(
      MENU_HOOK_CATEGORY,
      tr(MENU_HOOK_NAME),
      function(menuPosition, lookThing, useThing, creatureThing)
        local pos = getThingMapPosition(lookThing, useThing, creatureThing)
        if pos then
          openCreateMarkDialog(pos)
        end
      end,
      function(menuPosition, lookThing, useThing, creatureThing)
        return getThingMapPosition(lookThing, useThing, creatureThing) ~= nil
      end
    )
  end

  if Keybind and type(Keybind.new) == 'function' and type(Keybind.bind) == 'function' then
    pcall(function()
      Keybind.new(KEYBIND_CATEGORY, KEYBIND_ACTION, '', '')
      Keybind.bind(KEYBIND_CATEGORY, KEYBIND_ACTION, {
        {
          type = KEY_DOWN,
          callback = openCreateMarkerAtPlayer,
        }
      })
    end)
  end
end

function controller:onGameStart()
  if not uiPanel or not minimapWidget then
    return
  end

  mapLoaded = false
  if Areas then Areas.resetCache() end
  if PathTracker then PathTracker.clear() end

  controller:registerEvents(g_game, {
    onChangeWorldTime = function(h, m)
      if Overlay and type(h) == 'number' and type(m) == 'number' then
        Overlay.onChangeWorldTime(h, m)
      end
    end,
    onAutoWalk = function(player, dirs)
      if PathTracker then PathTracker.onAutoWalk(player, dirs) end
    end,
    onWalk = function()
      if PathTracker then PathTracker.onWalk() end
    end,
    onCancelWalk = function()
      if PathTracker then PathTracker.onCancelWalk() end
    end,
  }):execute()

  controller:registerEvents(LocalPlayer, {
    onPositionChange = onPositionChange,
    onAutoWalkFail = function()
      if PathTracker then PathTracker.onCancelWalk() end
    end,
  }):execute()

  loadWorldMinimapData()

  local player = g_game.getLocalPlayer()
  if player then
    onPositionChange(player, player:getPosition())
  end

  if LayoutDock then
    LayoutDock.applyLayout()
  end
end

function controller:onGameEnd()
  if Interactions then Interactions.clearHoverPreview() end
  if MarkDialog then MarkDialog.close() end
  if MarkSettingsDialog then MarkSettingsDialog.close() end
  if PathTracker then PathTracker.clear() end
  saveWorldMinimapData()
  mapLoaded = false
  if Areas then Areas.resetCache() end
end

function controller:onTerminate()
  if g_game and g_game.isOnline() then
    saveWorldMinimapData()
  end

  removeCompatibilityBridge()

  if modules.game_interface and type(modules.game_interface.removeMenuHook) == 'function' then
    modules.game_interface.removeMenuHook(MENU_HOOK_CATEGORY, tr(MENU_HOOK_NAME))
  end

  if Keybind and type(Keybind.delete) == 'function' then
    pcall(Keybind.delete, KEYBIND_CATEGORY, KEYBIND_ACTION)
  end

  if iconTopMenu then
    iconTopMenu:destroy()
    iconTopMenu = nil
  end

  if MarkDialog then MarkDialog.terminate() end
  if MarkSettingsDialog then MarkSettingsDialog.terminate() end
  if PathTracker then PathTracker.terminate() end
  if Interactions then Interactions.terminate() end
  if Overlay then Overlay.terminate() end
  if LayoutDock then LayoutDock.terminate() end
  if MarkStyle then MarkStyle.terminate() end

  if uiPanel and not uiPanel:isDestroyed() then
    uiPanel:destroy()
  end
  uiPanel = nil
  minimapWidget = nil
  mapLoaded = false
end

function init()
  controller:init()
end

function terminate()
  controller:terminate()
end
