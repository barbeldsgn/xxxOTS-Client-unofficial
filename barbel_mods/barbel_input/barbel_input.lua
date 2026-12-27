-- Modul barbel_input: globalny guard pol tekstowych oraz 4-stopniowy menedzer klawisza Esc.
-- Podpliki:
--   core/focus_inspector.lua       - inspekcja fokusu, UITextEdit, search boxow i pol liczbowych
--   core/escape_router.lua         - 4-stopniowy stos priorytetow Esc + tlumienie KEY_PRESS
--   hooks/keyboard_intercept.lua   - podpinanie/odpinanie pre-handlerow na gameRootPanel i rootWidget
--   hooks/text_input_guard.lua     - blokada chodzenia, hotkeyow i Enter w aktywnych polach tekstowych

local FocusInspector = nil
local EscapeRouter = nil
local KeyboardIntercept = nil
local TextInputGuard = nil

local function safeDofile(relPath)
  local ok, res = xpcall(function()
    return dofile(relPath)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelInput] Blad ladowania ' .. relPath .. ':\n' .. tostring(res))
    return nil
  end
  return res
end

local function onKeyDown(_, keyCode, keyboardModifiers)
  if EscapeRouter and EscapeRouter.handleKeyDown(keyCode, keyboardModifiers) then
    return true
  end
  if TextInputGuard and TextInputGuard.handleKeyEvent(keyCode, keyboardModifiers) then
    return true
  end
  return false
end

local function onKeyPress(_, keyCode, keyboardModifiers)
  if EscapeRouter and EscapeRouter.handleKeyPress(keyCode, keyboardModifiers) then
    return true
  end
  if TextInputGuard and TextInputGuard.handleKeyEvent(keyCode, keyboardModifiers) then
    return true
  end
  return false
end

local function onKeyUp(_, keyCode)
  if EscapeRouter then
    EscapeRouter.handleKeyUp(keyCode)
  end
  return false
end

function isEscapeSuppressed()
  return EscapeRouter ~= nil and EscapeRouter.isEscapeSuppressed()
end

function init()
  FocusInspector = safeDofile('core/focus_inspector.lua')
  EscapeRouter = safeDofile('core/escape_router.lua')
  KeyboardIntercept = safeDofile('hooks/keyboard_intercept.lua')
  TextInputGuard = safeDofile('hooks/text_input_guard.lua')

  if not FocusInspector or not EscapeRouter or not KeyboardIntercept or not TextInputGuard then
    g_logger.error('[BarbelInput] Przerwano inicjalizacje - brak wymaganych podplikow.')
    return
  end

  EscapeRouter.install(FocusInspector)
  TextInputGuard.install(FocusInspector)
  KeyboardIntercept.install({
    onKeyDown = onKeyDown,
    onKeyPress = onKeyPress,
    onKeyUp = onKeyUp,
  })
end

function terminate()
  if KeyboardIntercept and type(KeyboardIntercept.uninstall) == 'function' then
    pcall(KeyboardIntercept.uninstall)
  end
  if TextInputGuard and type(TextInputGuard.uninstall) == 'function' then
    pcall(TextInputGuard.uninstall)
  end
  if EscapeRouter and type(EscapeRouter.uninstall) == 'function' then
    pcall(EscapeRouter.uninstall)
  end

  TextInputGuard = nil
  KeyboardIntercept = nil
  EscapeRouter = nil
  FocusInspector = nil
end
