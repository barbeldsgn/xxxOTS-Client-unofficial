-- Niezawodny Inspect / Look pod LPM + PPM z mechanizmem zatrzasku (latch)
-- i krotkim oknem tolerancji. Dziala w Classic Control i bez niego, bez
-- psucia drag & drop itemow ani przesuwania minimapy.

local M = {}

local LATCH_MAX_AGE_MS = 2000
local SUPPRESS_SECOND_MS = 220

local state = {
  latched = false,
  latchMs = 0,
  lookDone = false,
  suppressButton = nil,
  suppressUntilMs = 0,
}

local origProcessMouseAction = nil
local origMapMousePress = nil
local origMapMouseRelease = nil
local origItemMousePress = nil
local origItemMouseRelease = nil

local wrappedProcessMouseAction = nil
local wrappedMapMousePress = nil
local wrappedMapMouseRelease = nil
local wrappedItemMousePress = nil
local wrappedItemMouseRelease = nil

local function resetState()
  state.latched = false
  state.latchMs = 0
  state.lookDone = false
  state.suppressButton = nil
  state.suppressUntilMs = 0
end

local function isDraggingNow(widget)
  if g_ui and type(g_ui.getDraggingWidget) == 'function' and g_ui.getDraggingWidget() ~= nil then
    return true
  end
  if widget and type(widget.isDragging) == 'function' and widget:isDragging() then
    return true
  end
  return false
end

local function isEngineButtonPressed(btn)
  if g_mouse and type(g_mouse.isPressed) == 'function' then
    return g_mouse.isPressed(btn) == true
  end
  return false
end

local function handleButtonPress(widget, mouseButton)
  if mouseButton ~= MouseLeftButton and mouseButton ~= MouseRightButton then
    return
  end

  if isDraggingNow(widget) then
    resetState()
    return
  end

  local now = g_clock.millis()

  -- Nowe wcisniecie tlumionego przycisku oznacza, ze poprzednie zwolnienie ucieklo poza widget
  if state.lookDone and state.suppressButton == mouseButton then
    state.lookDone = false
    state.suppressButton = nil
    state.suppressUntilMs = 0
  end

  local otherButton = (mouseButton == MouseLeftButton) and MouseRightButton or MouseLeftButton
  if isEngineButtonPressed(otherButton) then
    -- Oba przyciski fizycznie nalozyly sie na siebie -> zapinamy zatrzask
    state.latched = true
    state.latchMs = now
    state.lookDone = false
    state.suppressButton = nil
    state.suppressUntilMs = 0
  else
    state.latched = false
  end
end

-- Zwraca: 'looked' (wykonano Look), 'suppress' (stlumione drugie puszczenie) albo 'pass'
local function evaluateRelease(widget, mouseButton, lookThing)
  if mouseButton ~= MouseLeftButton and mouseButton ~= MouseRightButton then
    return 'pass'
  end

  if isDraggingNow(widget) then
    resetState()
    return 'pass'
  end

  local now = g_clock.millis()

  -- 1. Drugie zwolnienie po wykonanym Look — blokujemy przypadkowe Use/Walk/ContextMenu
  if state.lookDone then
    if state.suppressButton == mouseButton and now <= state.suppressUntilMs then
      resetState()
      return 'suppress'
    elseif now > state.suppressUntilMs then
      state.lookDone = false
      state.suppressButton = nil
      state.suppressUntilMs = 0
    end
  end

  -- 2. Akord LPM + PPM: tylko gdy drugi przycisk jest teraz wcisniety lub zapieto zatrzask przy realnym overlapie
  local otherButton = (mouseButton == MouseLeftButton) and MouseRightButton or MouseLeftButton
  local otherEngine = isEngineButtonPressed(otherButton)
  local latchFresh = state.latched and ((now - state.latchMs) <= LATCH_MAX_AGE_MS or otherEngine)

  if latchFresh or otherEngine then
    state.latched = false
    state.latchMs = 0
    state.lookDone = true
    state.suppressButton = otherButton
    state.suppressUntilMs = now + SUPPRESS_SECOND_MS

    if lookThing then
      g_game.look(lookThing)
    end
    return 'looked'
  end

  state.latched = false
  return 'pass'
end

function M.init()
  local gameInterface = modules and modules.game_interface
  if not gameInterface or type(gameInterface.processMouseAction) ~= 'function' then
    g_logger.warning('[BarbelQoL/ChordLook] Brak celu hooka: modules.game_interface.processMouseAction')
    return
  end

  -- 1. Hook na UIGameMap:onMousePress / onMouseRelease
  if UIGameMap then
    origMapMousePress = UIGameMap.onMousePress
    wrappedMapMousePress = function(self, mousePos, mouseButton)
      local ok, err = xpcall(function()
        handleButtonPress(self, mouseButton)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelQoL/ChordLook] Blad w UIGameMap:onMousePress:\n' .. tostring(err))
      end
      if origMapMousePress then
        return origMapMousePress(self, mousePos, mouseButton)
      end
    end
    UIGameMap.onMousePress = wrappedMapMousePress

    if type(UIGameMap.onMouseRelease) == 'function' then
      origMapMouseRelease = UIGameMap.onMouseRelease
      wrappedMapMouseRelease = function(self, mousePosition, mouseButton)
        -- Gdy UIGameMap sam zablokowal drugie zwolnienie przez allowNextRelease == false,
        -- zsynchronizuj nasz stan przyciskow, aby nie zostawic wiszacego tlumienia.
        if not self.allowNextRelease then
          local ok, err = xpcall(function()
            if state.lookDone and state.suppressButton == mouseButton then
              resetState()
            end
          end, debug.traceback)
          if not ok then
            g_logger.error('[BarbelQoL/ChordLook] Blad synchronizacji UIGameMap:onMouseRelease:\n' .. tostring(err))
          end
        end
        return origMapMouseRelease(self, mousePosition, mouseButton)
      end
      UIGameMap.onMouseRelease = wrappedMapMouseRelease
    end
  end

  -- 2. Hook na UIItem:onMousePress / onMouseRelease
  if UIItem then
    origItemMousePress = UIItem.onMousePress
    wrappedItemMousePress = function(self, mousePos, mouseButton)
      local ok, err = xpcall(function()
        if not self:isVirtual() then
          handleButtonPress(self, mouseButton)
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelQoL/ChordLook] Blad w UIItem:onMousePress:\n' .. tostring(err))
      end
      if origItemMousePress then
        return origItemMousePress(self, mousePos, mouseButton)
      end
    end
    UIItem.onMousePress = wrappedItemMousePress

    if type(UIItem.onMouseRelease) == 'function' then
      origItemMouseRelease = UIItem.onMouseRelease
      wrappedItemMouseRelease = function(self, mousePosition, mouseButton)
        local handled = false
        local ok, err = xpcall(function()
          if self:isVirtual() then
            return
          end
          local item = self:getItem()
          if not item or not self:containsPoint(mousePosition) then
            return
          end
          local action = evaluateRelease(self, mouseButton, item)
          if action == 'looked' or action == 'suppress' then
            self.cancelNextRelease = false
            handled = true
          end
        end, debug.traceback)
        if not ok then
          g_logger.error('[BarbelQoL/ChordLook] Blad w UIItem:onMouseRelease:\n' .. tostring(err))
        elseif handled then
          return true
        end
        return origItemMouseRelease(self, mousePosition, mouseButton)
      end
      UIItem.onMouseRelease = wrappedItemMouseRelease
    end
  end

  -- 3. Hook na modules.game_interface.processMouseAction (mapa i inne zrodla)
  origProcessMouseAction = gameInterface.processMouseAction
  wrappedProcessMouseAction = function(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
    local handled = false
    local ok, err = xpcall(function()
      local action = evaluateRelease(nil, mouseButton, lookThing)
      if action == 'looked' or action == 'suppress' then
        handled = true
      end
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/ChordLook] Blad w processMouseAction:\n' .. tostring(err))
    elseif handled then
      return true
    end
    return origProcessMouseAction(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
  end
  gameInterface.processMouseAction = wrappedProcessMouseAction
end

function M.onGameStart()
  resetState()
end

function M.onGameEnd()
  resetState()
end

function M.terminate()
  resetState()

  local gameInterface = modules and modules.game_interface
  if gameInterface and origProcessMouseAction and gameInterface.processMouseAction == wrappedProcessMouseAction then
    gameInterface.processMouseAction = origProcessMouseAction
  end

  if UIGameMap then
    if UIGameMap.onMousePress == wrappedMapMousePress then
      UIGameMap.onMousePress = origMapMousePress
    end
    if origMapMouseRelease and UIGameMap.onMouseRelease == wrappedMapMouseRelease then
      UIGameMap.onMouseRelease = origMapMouseRelease
    end
  end

  if UIItem then
    if UIItem.onMousePress == wrappedItemMousePress then
      UIItem.onMousePress = origItemMousePress
    end
    if origItemMouseRelease and UIItem.onMouseRelease == wrappedItemMouseRelease then
      UIItem.onMouseRelease = origItemMouseRelease
    end
  end

  origProcessMouseAction = nil
  origMapMousePress = nil
  origMapMouseRelease = nil
  origItemMousePress = nil
  origItemMouseRelease = nil
  wrappedProcessMouseAction = nil
  wrappedMapMousePress = nil
  wrappedMapMouseRelease = nil
  wrappedItemMousePress = nil
  wrappedItemMouseRelease = nil
end

return M
