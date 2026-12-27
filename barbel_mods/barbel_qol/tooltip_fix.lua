-- Defensywny hook na g_tooltip: przerzuca tooltip na lewo / nad kursor
-- przy krawedziach rootWidget i zawsze przycina (clamp) pozycje do okna.

local M = {}

local OFFSET_X = 12
local OFFSET_Y = 12
local EDGE_MARGIN = 6

local origDisplay = nil
local origParseColored = nil
local origDisplaySpecial = nil
local origHide = nil
local origHideSpecial = nil

local wrappedDisplay = nil
local wrappedParseColored = nil
local wrappedDisplaySpecial = nil
local wrappedHide = nil
local wrappedHideSpecial = nil

local activeSpecialLabel = nil
local mouseMoveConnected = false
local specialMoveConnected = false
local hideHudStatusTooltips = false

function M.setHideHudStatusTooltips(enabled)
  hideHudStatusTooltips = (enabled == true)
end

local function isCursorOverHudStatusIcon()
  if not hideHudStatusTooltips or not rootWidget or rootWidget:isDestroyed() then
    return false
  end
  local mousePos = g_window and g_window.getMousePosition and g_window.getMousePosition()
  if not mousePos then
    return false
  end
  local widget = rootWidget:recursiveGetChildByPos(mousePos)
  if not widget then
    return false
  end
  local cur = widget
  local insideStatus = false
  for _ = 1, 20 do
    if not cur or cur:isDestroyed() then
      break
    end
    local id = cur:getId()
    if id == 'maininventorypanel' then
      -- Nie blokuj tooltipow z paska statusow w ekwipunku, tylko na HUD przy pasku HP
      return false
    elseif id == 'icons' or id == 'manashield' or id == 'harmony' or id == 'serene'
      or id:find('^stateicon_') or id:find('statusIcon', 1, true) or id:find('healthCircle', 1, true) then
      insideStatus = true
    end
    cur = cur:getParent()
  end
  return insideStatus
end

local function getRootBounds()
  if rootWidget and not rootWidget:isDestroyed() then
    local size = rootWidget:getSize()
    if size and size.width and size.width > 0 and size.height and size.height > 0 then
      return size.width, size.height
    end
  end
  if g_window and type(g_window.getSize) == 'function' then
    local size = g_window.getSize()
    if size and size.width and size.height then
      return size.width, size.height
    end
  end
  return 0, 0
end

local function getToolTipLabel()
  if not rootWidget or rootWidget:isDestroyed() then
    return nil
  end
  return rootWidget:getChildById('toolTip')
end

local function findSpecialToolTipLabel()
  if activeSpecialLabel and not activeSpecialLabel:isDestroyed() then
    return activeSpecialLabel
  end
  if not rootWidget or rootWidget:isDestroyed() then
    return nil
  end
  local lastChild = rootWidget:getLastChild()
  if lastChild and not lastChild:isDestroyed() and lastChild:isPhantom() and lastChild:isVisible() then
    if lastChild:getId() ~= 'toolTip' then
      activeSpecialLabel = lastChild
      return activeSpecialLabel
    end
  end
  return nil
end

local function repositionLabel(label, force)
  if not label or label:isDestroyed() then
    return
  end
  if not force and (not label:isVisible() or label:getOpacity() < 0.1) then
    return
  end

  local rootW, rootH = getRootBounds()
  if rootW <= 0 or rootH <= 0 then
    return
  end

  local mousePos = g_window.getMousePosition()
  if not mousePos then
    return
  end

  local labelW = label:getWidth()
  local labelH = label:getHeight()
  if not labelW or not labelH or labelW <= 0 or labelH <= 0 then
    return
  end

  -- Domyslnie na prawo od kursora; przy prawej krawedzi przerzut na lewo
  local x = mousePos.x + OFFSET_X
  if x + labelW > rootW - EDGE_MARGIN then
    x = mousePos.x - labelW - OFFSET_X
  end

  -- Domyslnie pod kursorem; przy dolnej krawedzi przerzut nad kursor
  local y = mousePos.y + OFFSET_Y
  if y + labelH > rootH - EDGE_MARGIN then
    y = mousePos.y - labelH - OFFSET_Y
  end

  -- Koncowy clamp do wnetrza okna z marginesem
  local maxX = math.max(EDGE_MARGIN, rootW - labelW - EDGE_MARGIN)
  local maxY = math.max(EDGE_MARGIN, rootH - labelH - EDGE_MARGIN)
  x = math.max(EDGE_MARGIN, math.min(x, maxX))
  y = math.max(EDGE_MARGIN, math.min(y, maxY))

  label:setPosition({ x = math.floor(x), y = math.floor(y) })
end

local function onTooltipMouseMove()
  local ok, err = xpcall(function()
    repositionLabel(getToolTipLabel(), false)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL/Tooltip] Blad podczas onMouseMove:\n' .. tostring(err))
  end
end

local function onSpecialMouseMove()
  local ok, err = xpcall(function()
    repositionLabel(activeSpecialLabel, false)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL/Tooltip] Blad podczas onSpecialMouseMove:\n' .. tostring(err))
  end
end

local function attachTooltipMove()
  if not rootWidget or rootWidget:isDestroyed() then
    return
  end
  if mouseMoveConnected then
    disconnect(rootWidget, { onMouseMove = onTooltipMouseMove })
    mouseMoveConnected = false
  end
  -- Podpinamy po oryginale, aby nasza korekta wykonala sie po moveToolTip()
  connect(rootWidget, { onMouseMove = onTooltipMouseMove })
  mouseMoveConnected = true
end

local function detachTooltipMove()
  if mouseMoveConnected and rootWidget and not rootWidget:isDestroyed() then
    disconnect(rootWidget, { onMouseMove = onTooltipMouseMove })
  end
  mouseMoveConnected = false
end

local function attachSpecialMove()
  if not rootWidget or rootWidget:isDestroyed() then
    return
  end
  if specialMoveConnected then
    disconnect(rootWidget, { onMouseMove = onSpecialMouseMove })
    specialMoveConnected = false
  end
  connect(rootWidget, { onMouseMove = onSpecialMouseMove })
  specialMoveConnected = true
end

local function detachSpecialMove()
  if specialMoveConnected and rootWidget and not rootWidget:isDestroyed() then
    disconnect(rootWidget, { onMouseMove = onSpecialMouseMove })
  end
  specialMoveConnected = false
end

function M.init()
  if not g_tooltip or type(g_tooltip.display) ~= 'function' then
    g_logger.warning('[BarbelQoL/Tooltip] Brak celu hooka: g_tooltip.display')
    return
  end

  origDisplay = g_tooltip.display
  wrappedDisplay = function(...)
    if isCursorOverHudStatusIcon() then
      return
    end
    local res = origDisplay(...)
    local ok, err = xpcall(function()
      repositionLabel(getToolTipLabel(), true)
      attachTooltipMove()
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/Tooltip] Blad w display:\n' .. tostring(err))
    end
    return res
  end
  g_tooltip.display = wrappedDisplay

  if type(g_tooltip.parseColoreDisplay) == 'function' then
    origParseColored = g_tooltip.parseColoreDisplay
    wrappedParseColored = function(...)
      if isCursorOverHudStatusIcon() then
        return
      end
      local res = origParseColored(...)
      local ok, err = xpcall(function()
        repositionLabel(getToolTipLabel(), true)
        attachTooltipMove()
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelQoL/Tooltip] Blad w parseColoreDisplay:\n' .. tostring(err))
      end
      return res
    end
    g_tooltip.parseColoreDisplay = wrappedParseColored
  end

  if type(g_tooltip.displaySpecial) == 'function' then
    origDisplaySpecial = g_tooltip.displaySpecial
    wrappedDisplaySpecial = function(...)
      local res = origDisplaySpecial(...)
      local ok, err = xpcall(function()
        local special = findSpecialToolTipLabel()
        if special then
          repositionLabel(special, true)
          attachSpecialMove()
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelQoL/Tooltip] Blad w displaySpecial:\n' .. tostring(err))
      end
      return res
    end
    g_tooltip.displaySpecial = wrappedDisplaySpecial
  end

  if type(g_tooltip.hide) == 'function' then
    origHide = g_tooltip.hide
    wrappedHide = function(...)
      detachTooltipMove()
      return origHide(...)
    end
    g_tooltip.hide = wrappedHide
  end

  if type(g_tooltip.hideSpecial) == 'function' then
    origHideSpecial = g_tooltip.hideSpecial
    wrappedHideSpecial = function(...)
      detachSpecialMove()
      return origHideSpecial(...)
    end
    g_tooltip.hideSpecial = wrappedHideSpecial
  end
end

function M.terminate()
  detachTooltipMove()
  detachSpecialMove()
  activeSpecialLabel = nil

  if g_tooltip then
    if origDisplay and g_tooltip.display == wrappedDisplay then
      g_tooltip.display = origDisplay
    end
    if origParseColored and g_tooltip.parseColoreDisplay == wrappedParseColored then
      g_tooltip.parseColoreDisplay = origParseColored
    end
    if origDisplaySpecial and g_tooltip.displaySpecial == wrappedDisplaySpecial then
      g_tooltip.displaySpecial = origDisplaySpecial
    end
    if origHide and g_tooltip.hide == wrappedHide then
      g_tooltip.hide = origHide
    end
    if origHideSpecial and g_tooltip.hideSpecial == wrappedHideSpecial then
      g_tooltip.hideSpecial = origHideSpecial
    end
  end

  origDisplay = nil
  origParseColored = nil
  origDisplaySpecial = nil
  origHide = nil
  origHideSpecial = nil
  wrappedDisplay = nil
  wrappedParseColored = nil
  wrappedDisplaySpecial = nil
  wrappedHide = nil
  wrappedHideSpecial = nil
end

return M
