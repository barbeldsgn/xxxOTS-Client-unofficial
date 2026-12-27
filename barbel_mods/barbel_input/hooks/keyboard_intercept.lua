-- Bezpieczne podpinanie i odpinanie pre-handlerow klawiatury na gameRootPanel i rootWidget

local M = {}

local state = {
  installed = false,
  bindings = {},
}

local function attachToWidget(widget, sourceName, handlers)
  if not widget then
    return
  end

  local slots = {}

  if type(handlers.onKeyDown) == 'function' then
    slots.onKeyDown = function(w, keyCode, keyboardModifiers)
      local ok, res = xpcall(function()
        return handlers.onKeyDown(w, keyCode, keyboardModifiers, sourceName)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelInput] Blad w onKeyDown (' .. sourceName .. '):\n' .. tostring(res))
        return false
      end
      return res == true
    end
  end

  if type(handlers.onKeyPress) == 'function' then
    slots.onKeyPress = function(w, keyCode, keyboardModifiers, autoRepeatTicks)
      local ok, res = xpcall(function()
        return handlers.onKeyPress(w, keyCode, keyboardModifiers, autoRepeatTicks, sourceName)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelInput] Blad w onKeyPress (' .. sourceName .. '):\n' .. tostring(res))
        return false
      end
      return res == true
    end
  end

  if type(handlers.onKeyUp) == 'function' then
    slots.onKeyUp = function(w, keyCode, keyboardModifiers)
      local ok, res = xpcall(function()
        return handlers.onKeyUp(w, keyCode, keyboardModifiers, sourceName)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelInput] Blad w onKeyUp (' .. sourceName .. '):\n' .. tostring(res))
        return false
      end
      return res == true
    end
  end

  -- pushFront = true gwarantuje wywolanie przed onWidgetKeyDown/onWidgetKeyPress i xxxRescueWalkKey
  connect(widget, slots, true)
  state.bindings[#state.bindings + 1] = {
    widget = widget,
    slots = slots,
  }
end

function M.install(handlers)
  if state.installed then
    M.uninstall()
  end
  if type(handlers) ~= 'table' then
    return false
  end

  local gameInterface = modules and modules.game_interface
  local gameRootPanel = gameInterface and type(gameInterface.getRootPanel) == 'function'
    and gameInterface.getRootPanel() or nil

  if gameRootPanel then
    attachToWidget(gameRootPanel, 'gameRootPanel', handlers)
  else
    g_logger.warning('[BarbelInput] Brak gameRootPanel podczas instalacji keyboard_intercept.')
  end

  if rootWidget then
    attachToWidget(rootWidget, 'rootWidget', handlers)
  else
    g_logger.warning('[BarbelInput] Brak rootWidget podczas instalacji keyboard_intercept.')
  end

  state.installed = #state.bindings > 0
  return state.installed
end

function M.uninstall()
  for i = #state.bindings, 1, -1 do
    local entry = state.bindings[i]
    if entry.widget and entry.slots then
      pcall(disconnect, entry.widget, entry.slots)
    end
  end
  state.bindings = {}
  state.installed = false
end

function M.isInstalled()
  return state.installed
end

return M
