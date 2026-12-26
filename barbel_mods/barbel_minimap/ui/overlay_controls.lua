-- Kontrolki overlay: kompas + dzien/noc, pietra, zoom, Cyclopedia/Fullscreen

local M = {}

local SEA_FLOOR = 7

local ui = nil
local minimapWidget = nil
local minimapFrame = nil
local controller = nil
local state = nil
local layoutDock = nil
local callbacks = nil

local currentDayTime = { h = 12, m = 0 }
local fullscreenOldPos = nil
local isFullscreen = false

local ROSE_DIRECTIONS = {
  { id = 'roseNorth',     dx = 0,  dy = 1 },
  { id = 'roseNorthEast', dx = -1, dy = 1 },
  { id = 'roseEast',      dx = -1, dy = 0 },
  { id = 'roseSouthEast', dx = -1, dy = -1 },
  { id = 'roseSouth',     dx = 0,  dy = -1 },
  { id = 'roseSouthWest', dx = 1,  dy = -1 },
  { id = 'roseWest',      dx = 1,  dy = 0 },
  { id = 'roseNorthWest', dx = 1,  dy = 1 },
}

local function getCameraFloor()
  if minimapWidget and not minimapWidget:isDestroyed() then
    local camPos = minimapWidget:getCameraPosition()
    if camPos and camPos.z ~= nil then
      return camPos.z
    end
  end
  local player = g_game.getLocalPlayer()
  if player then
    local pos = player:getPosition()
    if pos and pos.z ~= nil then
      return pos.z
    end
  end
  return SEA_FLOOR
end

function M.refreshFloorIndicator()
  if not ui or ui:isDestroyed() then
    return
  end
  local camFloor = getCameraFloor()
  if callbacks and callbacks.onCameraFloorChanged then
    callbacks.onCameraFloorChanged(camFloor)
  end
end

function M.onChangeWorldTime(hour, minute)
  if not ui or ui:isDestroyed() or not controller then
    return
  end

  currentDayTime = {
    h = hour % 24,
    m = minute,
  }

  controller:scheduleEvent(function()
    local nextH = currentDayTime.h
    local nextM = currentDayTime.m + 12
    if nextM >= 60 then
      nextH = nextH + 1
      nextM = nextM - 60
    end
    M.onChangeWorldTime(nextH, nextM)
  end, 30000, 'barbelMinimapDayTime')

  local position = math.floor((124 / (24 * 60)) * ((currentDayTime.h * 60) + currentDayTime.m))
  local mainWidth = 31
  local secondaryWidth = 0

  if (position + 31) >= 124 then
    secondaryWidth = ((position + 31) - 124) + 1
    mainWidth = 31 - secondaryWidth
  end

  local mainWidget = ui:recursiveGetChildById('main')
  local secondaryWidget = ui:recursiveGetChildById('secondary')
  if not mainWidget or not secondaryWidget then
    return
  end

  mainWidget:setWidth(mainWidth)
  secondaryWidget:setWidth(secondaryWidth)

  if secondaryWidth <= 0 then
    secondaryWidget:hide()
  else
    secondaryWidget:setImageClip('0 0 ' .. secondaryWidth .. ' 31')
    secondaryWidget:show()
  end

  if mainWidth <= 0 then
    mainWidget:hide()
  else
    mainWidget:setImageClip(position .. ' 0 ' .. mainWidth .. ' 31')
    mainWidget:show()
  end
end

function M.upLayer()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  local camFloor = getCameraFloor()
  if camFloor <= 0 then
    return
  end
  minimapWidget:floorUp(1)
  M.refreshFloorIndicator()
end

function M.downLayer()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  local camFloor = getCameraFloor()
  if camFloor >= 15 then
    return
  end
  minimapWidget:floorDown(1)
  M.refreshFloorIndicator()
end

function M.zoomIn()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  minimapWidget:zoomIn()
  if callbacks and callbacks.onZoomChanged then
    callbacks.onZoomChanged(minimapWidget:getZoom())
  end
end

function M.zoomOut()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  minimapWidget:zoomOut()
  if callbacks and callbacks.onZoomChanged then
    callbacks.onZoomChanged(minimapWidget:getZoom())
  end
end

function M.resetMap()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  minimapWidget:reset()
  M.refreshFloorIndicator()
end

function M.openCyclopediaMap()
  if g_game.getClientVersion() >= 1310 and modules.game_cyclopedia and modules.game_cyclopedia.toggle then
    modules.game_cyclopedia.toggle('map')
  else
    M.toggleFullscreen()
  end
end

function M.toggleFullscreen()
  if not minimapWidget or minimapWidget:isDestroyed() or not minimapFrame then
    return
  end

  local zoom = 0
  if isFullscreen then
    isFullscreen = false
    minimapWidget.fullMapView = false
    g_keyboard.unbindKeyDown('Escape', M.toggleFullscreen)

    minimapWidget:setParent(minimapFrame)
    minimapWidget:fill('parent')
    minimapWidget:lower()

    if layoutDock then
      layoutDock.setFullscreen(false)
    end
    zoom = minimapWidget.zoomMinimap or (state and state.zoom) or 0
  else
    isFullscreen = true
    minimapWidget.fullMapView = true
    if layoutDock then
      layoutDock.setFullscreen(true)
    end

    local rootPanel = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
    if rootPanel then
      minimapWidget:setParent(rootPanel)
      minimapWidget:fill('parent')
      minimapWidget:raise()
    end
    g_keyboard.bindKeyDown('Escape', M.toggleFullscreen)
    zoom = minimapWidget.zoomFullmap or (state and state.zoomFull) or 0
  end

  local pos = fullscreenOldPos or minimapWidget:getCameraPosition()
  fullscreenOldPos = minimapWidget:getCameraPosition()
  minimapWidget:setZoom(zoom)
  if pos then
    minimapWidget:setCameraPosition(pos)
  end
  M.refreshFloorIndicator()
end

function M.isFullscreen()
  return isFullscreen
end

function M.init(uiPanel, mm, ctrl, cfgState, dock, cbTable)
  ui = uiPanel
  minimapWidget = mm
  minimapFrame = ui:recursiveGetChildById('minimapFrame')
  controller = ctrl
  state = cfgState
  layoutDock = dock
  callbacks = cbTable or {}
  isFullscreen = false
  fullscreenOldPos = nil

  -- Ukryj wbudowane przyciski domyslnego stylu Minimap
  local builtIns = { 'floorUpButton', 'floorDownButton', 'zoomInButton', 'zoomOutButton', 'resetButton' }
  for i = 1, #builtIns do
    local child = minimapWidget:getChildById(builtIns[i])
    if child then
      child:hide()
    end
  end

  -- Kompas: 8 kierunkow
  for i = 1, #ROSE_DIRECTIONS do
    local d = ROSE_DIRECTIONS[i]
    local btn = ui:recursiveGetChildById(d.id)
    if btn then
      btn.onClick = function()
        if minimapWidget and not minimapWidget:isDestroyed() then
          minimapWidget:move(d.dx, d.dy)
        end
      end
    end
  end

  local centerBtn = ui:recursiveGetChildById('centerButton')
  if centerBtn then
    centerBtn.onClick = function()
      M.resetMap()
    end
  end

  local mapBtn = ui:recursiveGetChildById('mapButton')
  if mapBtn then
    mapBtn.onMouseRelease = function(self, mousePos, button)
      if button == MouseRightButton then
        M.toggleFullscreen()
        return true
      end
      return false
    end
    mapBtn.onClick = function()
      M.openCyclopediaMap()
    end
  end

  local floorUpBtn = ui:recursiveGetChildById('floorUpButton')
  if floorUpBtn then
    floorUpBtn.onClick = function() M.upLayer() end
  end

  local floorDownBtn = ui:recursiveGetChildById('floorDownButton')
  if floorDownBtn then
    floorDownBtn.onClick = function() M.downLayer() end
  end

  local zoomInBtn = ui:recursiveGetChildById('zoomInButton')
  if zoomInBtn then
    zoomInBtn.onClick = function() M.zoomIn() end
  end

  local zoomOutBtn = ui:recursiveGetChildById('zoomOutButton')
  if zoomOutBtn then
    zoomOutBtn.onClick = function() M.zoomOut() end
  end

  M.refreshFloorIndicator()
end

function M.terminate()
  if isFullscreen then
    g_keyboard.unbindKeyDown('Escape', M.toggleFullscreen)
    if minimapWidget and not minimapWidget:isDestroyed() and minimapFrame and not minimapFrame:isDestroyed() then
      minimapWidget:setParent(minimapFrame)
      minimapWidget:fill('parent')
    end
    isFullscreen = false
  end

  ui = nil
  minimapWidget = nil
  minimapFrame = nil
  controller = nil
  state = nil
  layoutDock = nil
  callbacks = nil
  fullscreenOldPos = nil
end

return M
