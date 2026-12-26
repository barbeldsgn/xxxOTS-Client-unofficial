-- Wizualizacja sciezki auto-walka (tylko klikniecie w minimape, trasy > 10 kratek) z pula kropek i pinezka celu

local M = {}

local MIN_PATH_STEPS = 11
local CLICK_WINDOW_MS = 700
local MAX_DOT_POOL = 180
local REPATH_TOLERANCE = 4
local CANCEL_CHECK_DELAY_MS = 180

local minimapWidget = nil
local dotPool = {}
local pinWidget = nil

local activePath = nil -- { [0..n] = { x, y, z } }
local activeLen = 0
local activeIdx = 0
local activeFloor = nil
local activeTarget = nil
local cameraFloor = 7

local pendingClickAt = 0
local pendingClickPos = nil
local cancelCheckEvent = nil

local function samePos(a, b)
  return a ~= nil and b ~= nil and a.x == b.x and a.y == b.y and a.z == b.z
end

local function copyPos(p)
  return { x = p.x, y = p.y, z = p.z }
end

local function stopCancelCheck()
  if cancelCheckEvent then
    removeEvent(cancelCheckEvent)
    cancelCheckEvent = nil
  end
end

local function hideAllWidgets()
  for i = 1, #dotPool do
    local d = dotPool[i]
    if d and not d:isDestroyed() then
      d:hide()
    end
  end
  if pinWidget and not pinWidget:isDestroyed() then
    pinWidget:hide()
  end
end

local function getDotStepForZoom()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return 1
  end
  local zoom = minimapWidget:getZoom()
  if zoom <= -3 then
    return 4
  elseif zoom == -2 then
    return 3
  elseif zoom == -1 then
    return 2
  end
  return 1
end

local function getOrCreateDot(poolIndex)
  local dot = dotPool[poolIndex]
  if dot and not dot:isDestroyed() then
    return dot
  end
  if not minimapWidget or minimapWidget:isDestroyed() then
    return nil
  end
  dot = g_ui.createWidget('BarbelMinimapPathDot', minimapWidget)
  dotPool[poolIndex] = dot
  return dot
end

local function getOrCreatePin()
  if pinWidget and not pinWidget:isDestroyed() then
    return pinWidget
  end
  if not minimapWidget or minimapWidget:isDestroyed() then
    return nil
  end
  pinWidget = g_ui.createWidget('BarbelMinimapTargetPin', minimapWidget)
  return pinWidget
end

local function renderPath()
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end

  if not activePath or activeLen < 1 or activeIdx >= activeLen then
    hideAllWidgets()
    return
  end

  -- Bezpiecznik: ukryj kropki i pinezke, gdy kamera oglada inne pietro niz trasa
  if activeFloor ~= nil and cameraFloor ~= activeFloor then
    hideAllWidgets()
    return
  end

  local step = getDotStepForZoom()
  local remaining = activeLen - activeIdx
  if remaining > MAX_DOT_POOL * step then
    step = math.max(step, math.ceil(remaining / MAX_DOT_POOL))
  end

  local used = 0
  for i = activeIdx + 1, activeLen - 1, step do
    used = used + 1
    if used > MAX_DOT_POOL then
      break
    end
    local dot = getOrCreateDot(used)
    if dot then
      minimapWidget:centerInPosition(dot, activePath[i])
      dot:show()
    end
  end

  for i = used + 1, #dotPool do
    local dot = dotPool[i]
    if dot and not dot:isDestroyed() then
      dot:hide()
    end
  end

  local pin = getOrCreatePin()
  if pin then
    minimapWidget:centerInPosition(pin, activePath[activeLen])
    pin:show()
    pin:raise()
  end
end

function M.clear()
  stopCancelCheck()
  activePath = nil
  activeLen = 0
  activeIdx = 0
  activeFloor = nil
  activeTarget = nil
  hideAllWidgets()
end

function M.notifyMinimapClick(targetPos)
  pendingClickAt = g_clock.millis()
  pendingClickPos = targetPos and copyPos(targetPos) or nil
end

function M.onAutoWalk(player, dirs)
  if not minimapWidget or minimapWidget:isDestroyed() then
    return
  end
  if not player or type(dirs) ~= 'table' then
    return
  end

  local count = #dirs
  if count < 1 then
    return
  end

  local startPos = player:getPosition()
  if not startPos then
    return
  end

  local path = {}
  path[0] = copyPos(startPos)
  for i = 1, count do
    path[i] = Position.translatedToDirection(path[i - 1], dirs[i])
  end
  local newTarget = path[count]

  local now = g_clock.millis()
  local isFromMinimap = (now - pendingClickAt) <= CLICK_WINDOW_MS

  if isFromMinimap then
    pendingClickAt = 0
    pendingClickPos = nil
    if count < MIN_PATH_STEPS then
      M.clear()
      return
    end
  else
    -- Pozwol na automatyczne przeliczenie/objazd tej samej trasy (np. xxx_autowalk.lua lub kolejny segment)
    local isSameDestination = activePath ~= nil
      and activeTarget ~= nil
      and newTarget.z == activeTarget.z
      and Position.distance(newTarget, activeTarget) <= REPATH_TOLERANCE

    if not isSameDestination then
      if activePath then
        M.clear()
      end
      return
    end
  end

  stopCancelCheck()
  activePath = path
  activeLen = count
  activeIdx = 0
  activeFloor = startPos.z
  activeTarget = copyPos(newTarget)

  local camPos = minimapWidget:getCameraPosition()
  cameraFloor = camPos and camPos.z or startPos.z

  renderPath()
end

function M.onPositionChange(player, newPos)
  if not activePath or not newPos then
    return
  end

  -- Zmiana pietra postaci -> natychmiastowe czyszczenie
  if newPos.z ~= activeFloor then
    M.clear()
    return
  end

  -- Szukaj nowej pozycji postaci w przod po trasie
  local matchedIdx = nil
  local searchEnd = math.min(activeLen, activeIdx + 8)
  for i = activeIdx, searchEnd do
    if samePos(activePath[i], newPos) then
      matchedIdx = i
      break
    end
  end

  if matchedIdx == nil then
    if not player or not player:isAutoWalking() then
      M.clear()
      return
    end
    for i = searchEnd + 1, activeLen do
      if samePos(activePath[i], newPos) then
        matchedIdx = i
        break
      end
    end
    if matchedIdx == nil then
      return
    end
  end

  activeIdx = matchedIdx
  if activeIdx >= activeLen then
    M.clear()
    return
  end

  renderPath()
end

function M.onWalk()
  if not activePath then
    return
  end
  -- Kasuj tylko przy recznym kroku (WASD/strzalki), nie podczas aktywnego auto-walka
  local player = g_game.getLocalPlayer()
  if not player or not player:isAutoWalking() then
    M.clear()
  end
end

function M.onCancelWalk()
  if not activePath then
    return
  end
  -- Krotkie opoznione sprawdzenie: xxx_autowalk.lua potrafi od razu wyslac objazd po odrzuconym kroku
  stopCancelCheck()
  cancelCheckEvent = scheduleEvent(function()
    cancelCheckEvent = nil
    local player = g_game.getLocalPlayer()
    if not player or not player:isAutoWalking() then
      M.clear()
    end
  end, CANCEL_CHECK_DELAY_MS)
end

function M.onCameraFloorChanged(newCamFloor)
  cameraFloor = newCamFloor
  if activePath then
    renderPath()
  end
end

function M.onZoomChanged()
  if activePath then
    renderPath()
  end
end

function M.init(mm)
  minimapWidget = mm
  M.clear()
  pendingClickAt = 0
  pendingClickPos = nil
end

function M.terminate()
  M.clear()
  for i = 1, #dotPool do
    local dot = dotPool[i]
    if dot and not dot:isDestroyed() then
      dot:destroy()
    end
  end
  dotPool = {}
  if pinWidget and not pinWidget:isDestroyed() then
    pinWidget:destroy()
  end
  pinWidget = nil
  minimapWidget = nil
  pendingClickAt = 0
  pendingClickPos = nil
end

return M
