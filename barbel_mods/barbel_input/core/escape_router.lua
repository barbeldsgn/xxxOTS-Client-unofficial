-- Globalny 4-stopniowy stos priorytetow klawisza Esc z tlumieniem towarzyszącego KEY_PRESS

local M = {}

local SUPPRESS_TIMEOUT_MS = 250

local POPUP_CLASSES = {
  UIPopupMenu = true,
  UIPopupScrollMenu = true,
}

local POPUP_IDS = {
  colorpickerpopup = true,
}

local CLOSABLE_WINDOW_CLASSES = {
  UIWindow = true,
  UIMessageBox = true,
  UIInputBox = true,
}

local BLACKLISTED_WINDOW_IDS = {
  gamerootpanel = true,
  topmenu = true,
  bottommenu = true,
  background = true,
  deathwindow = true,
  entergame = true,
  characterlist = true,
  waitinglist = true,
  tutorialhintwindow = true,
  consolepanel = true,
}

local INSTANT_ESCAPE_MODAL_IDS = {
  barbelmovestackwindow = true,
  barbelstashselectamount = true,
  countwindow = true,
  countstashwindow = true,
}

local CLEAR_BUTTON_IDS = {
  'clearSearchButton',
  'searchClearButton',
  'clearButton',
}

local CLOSE_BUTTON_IDS = {
  'closeButton',
  'buttonCancel',
  'cancelButton',
}

local focusInspector = nil

local state = {
  escapeSuppressed = false,
  escapeSuppressedUntil = 0,
  windowHookInstalled = false,
  origWindowKeyPress = nil,
  wrapperWindowKeyPress = nil,
}

local function safeCall(fn, ...)
  if type(fn) ~= 'function' then
    return nil
  end
  local ok, res = pcall(fn, ...)
  if not ok then
    return nil
  end
  return res
end

local function isWidgetAlive(w)
  if not w then
    return false
  end
  if type(w.isDestroyed) == 'function' and safeCall(w.isDestroyed, w) then
    return false
  end
  return true
end

local function isWidgetVisible(w)
  return isWidgetAlive(w) and safeCall(w.isVisible, w) == true
end

local function markEscapeConsumed()
  state.escapeSuppressed = true
  local now = g_clock and type(g_clock.millis) == 'function' and g_clock.millis() or 0
  state.escapeSuppressedUntil = now + SUPPRESS_TIMEOUT_MS
end

function M.isEscapeSuppressed()
  if not state.escapeSuppressed then
    return false
  end
  local now = g_clock and type(g_clock.millis) == 'function' and g_clock.millis() or 0
  if now > state.escapeSuppressedUntil then
    state.escapeSuppressed = false
    state.escapeSuppressedUntil = 0
    return false
  end
  return true
end

-- Priorytet 1: widoczne popup menu, dropdown lub Color Picker na wierzchu rootWidget.
local function closeTopPopup()
  if not isWidgetAlive(rootWidget) then
    return false
  end
  local children = safeCall(rootWidget.getChildren, rootWidget)
  if type(children) ~= 'table' then
    return false
  end

  for i = #children, 1, -1 do
    local w = children[i]
    if isWidgetVisible(w) then
      local cls = safeCall(w.getClassName, w) or ''
      local id = tostring(safeCall(w.getId, w) or ''):lower()
      local isPopup = POPUP_CLASSES[cls] or POPUP_IDS[id] or id:sub(-9) == 'popupmenu'

      if isPopup then
        if w.onEscape ~= nil then
          pcall(signalcall, w.onEscape, w)
        elseif POPUP_CLASSES[cls] and type(w.destroy) == 'function' then
          pcall(w.destroy, w)
        elseif type(w.hide) == 'function' then
          pcall(w.hide, w)
        end
        return true
      end
    end
  end

  return false
end

local function findClearButton(edit)
  for i = 1, #CLEAR_BUTTON_IDS do
    local btn = safeCall(edit.getChildById, edit, CLEAR_BUTTON_IDS[i])
    if isWidgetAlive(btn) then
      return btn
    end
  end
  local parent = safeCall(edit.getParent, edit)
  if isWidgetAlive(parent) then
    for i = 1, #CLEAR_BUTTON_IDS do
      local btn = safeCall(parent.getChildById, parent, CLEAR_BUTTON_IDS[i])
      if isWidgetAlive(btn) then
        return btn
      end
    end
  end
  return nil
end

local function isDescendantOf(widget, ancestor)
  if not isWidgetAlive(widget) or not isWidgetAlive(ancestor) then
    return false
  end
  local cur = safeCall(widget.getParent, widget)
  local depth = 0
  while isWidgetAlive(cur) and depth < 32 do
    if cur == ancestor then
      return true
    end
    cur = safeCall(cur.getParent, cur)
    depth = depth + 1
  end
  return false
end

-- Zdejmuje fokus z widgetu (w tej binarce OTClient nie ma clearFocus() — uzywamy focusChild(nil)).
local function blurWidget(edit)
  if not isWidgetAlive(edit) then
    return
  end

  local cur = safeCall(edit.getParent, edit)
  local depth = 0
  while isWidgetAlive(cur) and cur ~= rootWidget and depth < 16 do
    if type(cur.focusChild) == 'function' then
      pcall(cur.focusChild, cur, nil)
    end
    if not safeCall(edit.isFocused, edit) then
      break
    end
    cur = safeCall(cur.getParent, cur)
    depth = depth + 1
  end

  -- Dla pol wewnatrz gameRootPanel (panele boczne: Bestiary/Bosstiary Tracker, Boss Cooldowns)
  -- przywracamy fokus na gameRootPanel, aby od razu wrocilo chodzenie WASD.
  local gameInterface = modules and modules.game_interface
  local gameRootPanel = gameInterface and type(gameInterface.getRootPanel) == 'function'
    and gameInterface.getRootPanel() or nil
  if isWidgetAlive(gameRootPanel) and isDescendantOf(edit, gameRootPanel) then
    if type(gameRootPanel.focus) == 'function' then
      pcall(gameRootPanel.focus, gameRootPanel)
    end
  end
end

local function findTopLevelWindowAncestor(widget)
  local cur = safeCall(widget.getParent, widget)
  local depth = 0
  while isWidgetAlive(cur) and cur ~= rootWidget and depth < 32 do
    local parent = safeCall(cur.getParent, cur)
    if parent == rootWidget then
      return cur
    end
    cur = parent
    depth = depth + 1
  end
  return nil
end

-- Zabezpiecza onEscape okna przed wywolaniem w towarzyszacym KEY_PRESS tego samego wcisniecia Esc.
local function shieldWindowEscapeOnce(win)
  if not isWidgetAlive(win) or win.onEscape == nil or win._barbelEscapeShielded then
    return
  end
  local origEscape = win.onEscape
  win._barbelEscapeShielded = true
  win.onEscape = function(...)
    if M.isEscapeSuppressed() then
      return true
    end
    return signalcall(origEscape, ...)
  end
end

-- Priorytet 2: aktywne pole tekstowe (Opcja B: search box czysci tekst + blur, formularz tylko blur).
local function handleActiveTextEdit()
  if not focusInspector then
    return false
  end

  local edit, isConsole = focusInspector.getActiveTextEdit()
  if not edit then
    return false
  end

  if isConsole then
    local consoleMod = modules and modules.game_console
    if consoleMod and type(consoleMod.disableChatOnCall) == 'function' then
      pcall(consoleMod.disableChatOnCall)
    else
      blurWidget(edit)
    end
    return true
  end

  -- Modale ilosci (Move Item, Stash Withdraw) zamykaja sie od razu na 1. Esc (Priorytet 3).
  local ancestorWin = findTopLevelWindowAncestor(edit)
  if isWidgetAlive(ancestorWin) then
    local winId = tostring(safeCall(ancestorWin.getId, ancestorWin) or ''):lower()
    if INSTANT_ESCAPE_MODAL_IDS[winId] then
      return false
    end
    shieldWindowEscapeOnce(ancestorWin)
  end

  if focusInspector.isSearchBox(edit) then
    local currentText = safeCall(edit.getText, edit) or ''
    if currentText ~= '' then
      local clearBtn = findClearButton(edit)
      if clearBtn and clearBtn.onClick ~= nil then
        pcall(signalcall, clearBtn.onClick, clearBtn)
      end
      -- Jesli przycisk nie wyczyscil tekstu (lub go nie ma, np. Boss Cooldowns), czyscimy bezposrednio
      local afterText = safeCall(edit.getText, edit) or ''
      if afterText ~= '' then
        if type(edit.setText) == 'function' then
          pcall(edit.setText, edit, '')
        elseif type(edit.clearText) == 'function' then
          pcall(edit.clearText, edit)
        end
      end
    end
  end

  blurWidget(edit)
  return true
end

local function closeFullscreenMinimapIfActive()
  local gameInterface = modules and modules.game_interface
  local gameRootPanel = gameInterface and type(gameInterface.getRootPanel) == 'function'
    and gameInterface.getRootPanel() or nil
  if not isWidgetAlive(gameRootPanel) then
    return false
  end

  local children = safeCall(gameRootPanel.getChildren, gameRootPanel)
  if type(children) ~= 'table' then
    return false
  end

  for i = #children, 1, -1 do
    local w = children[i]
    if isWidgetVisible(w) and w.fullMapView == true then
      local mm = modules and modules.barbel_minimap
      if mm and type(mm.fullscreen) == 'function' then
        pcall(mm.fullscreen)
        return true
      end
    end
  end
  return false
end

local function isClosableFloatingWindow(w)
  if not isWidgetVisible(w) then
    return false
  end

  local cls = safeCall(w.getClassName, w) or ''
  if cls == 'UIMiniWindow' then
    return false
  end

  local id = tostring(safeCall(w.getId, w) or ''):lower()
  if BLACKLISTED_WINDOW_IDS[id] then
    return false
  end

  if CLOSABLE_WINDOW_CLASSES[cls] then
    return true
  end

  -- Akceptuj rowniez niestandardowe okna top-level z jawnym onEscape
  if w.onEscape ~= nil then
    return true
  end

  return false
end

local function closeWindowWidget(win)
  if win.onEscape ~= nil then
    pcall(signalcall, win.onEscape, win)
    return true
  end

  for i = 1, #CLOSE_BUTTON_IDS do
    local btn = safeCall(win.recursiveGetChildById, win, CLOSE_BUTTON_IDS[i])
    if isWidgetAlive(btn) and btn.onClick ~= nil then
      pcall(signalcall, btn.onClick, btn)
      return true
    end
  end

  if type(win.hide) == 'function' then
    pcall(win.hide, win)
  end
  if type(win.unlock) == 'function' then
    pcall(win.unlock, win)
  end
  return true
end

-- Priorytet 3: fullscreen minimapy lub najwyzsze zamykalne okno plywajace (nawet bez fokusu).
local function closeTopFloatingWindow()
  if closeFullscreenMinimapIfActive() then
    return true
  end

  if not isWidgetAlive(rootWidget) then
    return false
  end
  local children = safeCall(rootWidget.getChildren, rootWidget)
  if type(children) ~= 'table' then
    return false
  end

  for i = #children, 1, -1 do
    local w = children[i]
    if isClosableFloatingWindow(w) then
      return closeWindowWidget(w)
    end
  end

  return false
end

function M.handleKeyDown(keyCode, keyboardModifiers)
  if keyCode ~= KeyEscape then
    return false
  end
  if (keyboardModifiers or KeyboardNoModifier) ~= KeyboardNoModifier then
    return false
  end
  if not g_game or not g_game.isOnline() then
    return false
  end
  if M.isEscapeSuppressed() then
    return true
  end

  if closeTopPopup() then
    markEscapeConsumed()
    return true
  end

  if handleActiveTextEdit() then
    markEscapeConsumed()
    return true
  end

  if closeTopFloatingWindow() then
    markEscapeConsumed()
    return true
  end

  -- Priorytet 4: brak popupow, aktywnych pol i okien plywajacych -> przepusc do Stop All Actions.
  return false
end

function M.handleKeyPress(keyCode, keyboardModifiers)
  if keyCode ~= KeyEscape then
    return false
  end
  if (keyboardModifiers or KeyboardNoModifier) ~= KeyboardNoModifier then
    return false
  end
  if M.isEscapeSuppressed() then
    return true
  end
  return false
end

function M.handleKeyUp(keyCode)
  if keyCode == KeyEscape then
    state.escapeSuppressed = false
    state.escapeSuppressedUntil = 0
  end
  return false
end

function M.install(inspector)
  focusInspector = inspector
  state.escapeSuppressed = false
  state.escapeSuppressedUntil = 0

  if state.windowHookInstalled then
    return true
  end

  if UIWindow and type(UIWindow.onKeyPress) == 'function' then
    local origFn = UIWindow.onKeyPress
    local wrapperFn = function(self, keyCode, keyboardModifiers, autoRepeatTicks)
      local ok, res = xpcall(function()
        if keyCode == KeyEscape
          and (keyboardModifiers or KeyboardNoModifier) == KeyboardNoModifier
          and g_game and g_game.isOnline()
        then
          if M.isEscapeSuppressed() then
            return true
          end
          if focusInspector and focusInspector.getActiveTextEdit() ~= nil then
            return true
          end
        end
        return origFn(self, keyCode, keyboardModifiers, autoRepeatTicks)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelInput] Blad w hooku UIWindow.onKeyPress:\n' .. tostring(res))
        return origFn(self, keyCode, keyboardModifiers, autoRepeatTicks)
      end
      return res
    end

    state.origWindowKeyPress = origFn
    state.wrapperWindowKeyPress = wrapperFn
    UIWindow.onKeyPress = wrapperFn
    if type(invalidateEventCache) == 'function' then
      pcall(invalidateEventCache)
    end
    state.windowHookInstalled = true
  else
    g_logger.warning('[BarbelInput] Brak celu hooka: UIWindow.onKeyPress')
  end

  return true
end

function M.uninstall()
  if state.windowHookInstalled then
    if UIWindow and UIWindow.onKeyPress == state.wrapperWindowKeyPress then
      UIWindow.onKeyPress = state.origWindowKeyPress
      if type(invalidateEventCache) == 'function' then
        pcall(invalidateEventCache)
      end
    end
  end

  state.windowHookInstalled = false
  state.origWindowKeyPress = nil
  state.wrapperWindowKeyPress = nil
  state.escapeSuppressed = false
  state.escapeSuppressedUntil = 0
  focusInspector = nil
end

return M
