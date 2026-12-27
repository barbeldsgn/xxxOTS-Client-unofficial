-- Guard aktywnych pol tekstowych: blokuje chodzenie (WASD/strzalki), hotkeye i przypadkowy Enter

local M = {}

local focusInspector = nil

local state = {
  hotkeyHookInstalled = false,
  origCanPerform = nil,
  wrapperCanPerform = nil,
  consoleEditRef = nil,
  origConsoleShiftNav = nil,
}

local function buildKeySet(keys)
  local set = {}
  for i = 1, #keys do
    local k = keys[i]
    if k ~= nil then
      set[k] = true
    end
  end
  return set
end

local ARROW_KEYS = buildKeySet({
  KeyUp, KeyDown, KeyLeft, KeyRight,
})

local NAV_KEYS = buildKeySet({
  KeyUp, KeyDown, KeyLeft, KeyRight,
  KeyHome, KeyEnd, KeyPageUp, KeyPageDown,
})

local FUNCTION_KEYS = buildKeySet({
  KeyF1, KeyF2, KeyF3, KeyF4, KeyF5, KeyF6,
  KeyF7, KeyF8, KeyF9, KeyF10, KeyF11, KeyF12,
})

local TEXT_EDIT_CTRL_KEYS = buildKeySet({
  KeyA, KeyC, KeyV, KeyX, KeyZ, KeyY,
  KeyW, KeyS, KeyD, KeyE,
  KeyBackspace, KeyDelete,
  KeyUp, KeyDown, KeyLeft, KeyRight,
  KeyHome, KeyEnd,
})

local BLOCKED_TEXT_EDIT_COMBOS = {
  ['Ctrl+A'] = true, ['Ctrl+C'] = true, ['Ctrl+V'] = true, ['Ctrl+X'] = true, ['Ctrl+Z'] = true, ['Ctrl+Y'] = true,
  ['Cmd+A'] = true,  ['Cmd+C'] = true,  ['Cmd+V'] = true,  ['Cmd+X'] = true,  ['Cmd+Z'] = true,  ['Cmd+Y'] = true,
  ['Ctrl+W'] = true, ['Ctrl+S'] = true, ['Ctrl+D'] = true, ['Ctrl+E'] = true,
  ['Control+W'] = true, ['Control+A'] = true, ['Control+S'] = true, ['Control+D'] = true,
}

local function hasModifier(modifiers, flag)
  if not modifiers or not flag then
    return false
  end
  return bit.band(modifiers, flag) ~= 0
end

local function hasCtrlOrMeta(modifiers)
  return hasModifier(modifiers, KeyboardCtrlModifier)
    or hasModifier(modifiers, KeyboardMetaModifier)
    or hasModifier(modifiers, KeyboardPrimaryModifier)
end

local function hasAlt(modifiers)
  return hasModifier(modifiers, KeyboardAltModifier)
end

local function isFunctionKeyCombo(combo)
  if type(combo) ~= 'string' or combo == '' then
    return false
  end
  return combo:match('^F%d+$') ~= nil or combo:match('%+F%d+$') ~= nil
end

local function ensureNumericConstraint(edit)
  if not edit or edit._barbelNumericApplied then
    return
  end
  if focusInspector and focusInspector.isNumericOnlyEdit(edit) then
    if type(edit.setValidCharacters) == 'function' then
      pcall(edit.setValidCharacters, edit, '0123456789')
      edit._barbelNumericApplied = true
    end
  end
end

-- Obsluga onKeyDown / onKeyPress po zababelkowaniu z UITextEdit do gameRootPanel / rootWidget.
function M.handleKeyEvent(keyCode, keyboardModifiers)
  if not focusInspector then
    return false
  end
  if keyCode == KeyEscape then
    return false
  end

  local edit, isConsole = focusInspector.getActiveTextEdit()
  if not edit then
    return false
  end

  -- Tryb Chat On (consoleTextEdit): blokujemy tylko strzalki przed chodzeniem postaci.
  -- Left/Right juz przesunely kursor w UITextEdit, a Shift+Up/Down juz przewinely historie na consolePanel.
  if isConsole then
    if ARROW_KEYS[keyCode] then
      return true
    end
    return false
  end

  ensureNumericConstraint(edit)

  -- Klawisze funkcyjne F1-F12 pozostaja aktywne (np. leczenie podczas szukania w Stashu).
  if FUNCTION_KEYS[keyCode] then
    return false
  end

  local modifiers = keyboardModifiers or KeyboardNoModifier

  -- Alt/Option + strzalki (skok po slowach na macOS) blokujemy przed gra; inne Alt+klawisz przepuszczamy.
  if hasAlt(modifiers) then
    if NAV_KEYS[keyCode] then
      return true
    end
    return false
  end

  -- Ctrl / Cmd: skroty edycji tekstu i Ctrl+WASD blokujemy przed gra; reszte (np. Ctrl+T) przepuszczamy.
  if hasCtrlOrMeta(modifiers) then
    if TEXT_EDIT_CTRL_KEYS[keyCode] then
      return true
    end
    return false
  end

  -- Pozostale klawisze bez Ctrl/Alt/Cmd (litery, cyfry, spacja, strzalki, Enter, Backspace, Delete):
  -- sam UITextEdit i jego okno juz je obsluzyly — zatrzymujemy propagacje do game_walk / game_console.
  return true
end

local function applyConsoleShiftNavigation(enable)
  local consoleMod = modules and modules.game_console
  local consoleEdit = consoleMod and type(consoleMod.getConsoleTextEdit) == 'function'
    and consoleMod.getConsoleTextEdit() or nil
  if not consoleEdit or type(consoleEdit.setShiftNavigation) ~= 'function' then
    return
  end

  if enable then
    if state.consoleEditRef ~= consoleEdit then
      state.consoleEditRef = consoleEdit
      if type(consoleEdit.isShiftNavigation) == 'function' then
        local ok, val = pcall(consoleEdit.isShiftNavigation, consoleEdit)
        state.origConsoleShiftNav = ok and val or true
      else
        state.origConsoleShiftNav = true
      end
    end
    pcall(consoleEdit.setShiftNavigation, consoleEdit, false)
  elseif state.consoleEditRef and state.origConsoleShiftNav ~= nil then
    if type(state.consoleEditRef.isDestroyed) ~= 'function' or not state.consoleEditRef:isDestroyed() then
      pcall(state.consoleEditRef.setShiftNavigation, state.consoleEditRef, state.origConsoleShiftNav)
    end
    state.consoleEditRef = nil
    state.origConsoleShiftNav = nil
  end
end

function M.install(inspector)
  focusInspector = inspector
  applyConsoleShiftNavigation(true)

  if state.hotkeyHookInstalled then
    return true
  end

  local hotkeysMod = modules and modules.game_hotkeys
  if not hotkeysMod or type(hotkeysMod.canPerformKeyCombo) ~= 'function' then
    g_logger.warning('[BarbelInput] Brak celu hooka: modules.game_hotkeys.canPerformKeyCombo')
    return false
  end

  local origFn = hotkeysMod.canPerformKeyCombo
  local wrapperFn = function(keyCombo)
    local ok, res = xpcall(function()
      if focusInspector and focusInspector.isNonChatTextInputActive() then
        if BLOCKED_TEXT_EDIT_COMBOS[keyCombo] then
          return false
        end
        if type(keyCombo) ~= 'string' then
          return false
        end
        if isFunctionKeyCombo(keyCombo)
          or keyCombo:find('Alt+', 1, true)
          or keyCombo:find('Option+', 1, true)
          or keyCombo:find('Ctrl+', 1, true)
          or keyCombo:find('Cmd+', 1, true)
        then
          return origFn(keyCombo)
        end
        return false
      end
      return origFn(keyCombo)
    end, debug.traceback)

    if not ok then
      g_logger.error('[BarbelInput] Blad w hooku canPerformKeyCombo:\n' .. tostring(res))
      return origFn(keyCombo)
    end
    return res
  end

  state.origCanPerform = origFn
  state.wrapperCanPerform = wrapperFn
  hotkeysMod.canPerformKeyCombo = wrapperFn
  state.hotkeyHookInstalled = true
  return true
end

function M.uninstall()
  applyConsoleShiftNavigation(false)
  if state.hotkeyHookInstalled then
    local hotkeysMod = modules and modules.game_hotkeys
    if hotkeysMod and hotkeysMod.canPerformKeyCombo == state.wrapperCanPerform then
      hotkeysMod.canPerformKeyCombo = state.origCanPerform
    end
  end

  state.hotkeyHookInstalled = false
  state.origCanPerform = nil
  state.wrapperCanPerform = nil
  focusInspector = nil
end

return M
