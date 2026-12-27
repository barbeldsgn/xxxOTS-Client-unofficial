-- Defensywny hook na modules.game_interface.moveStackableItem:
-- zastepuje okno "Move Stackable Item" wersja z polem wpisania ilosci
-- wzorowana 1:1 na oknie "Stash Withdraw" z game_stash.

local M = {}

local origMoveStackableItem = nil
local wrappedMoveStackableItem = nil
local activeWindow = nil
local styleLoaded = false

local function closeWindow()
  if activeWindow then
    if not activeWindow:isDestroyed() then
      activeWindow:destroy()
    end
    activeWindow = nil
  end
end

local function openMoveStackWindow(item, toPos)
  if not item or not toPos then
    return
  end

  local count = item:getCount()
  if not count or count <= 1 then
    g_game.move(item, toPos, count or 1)
    return
  end

  if g_keyboard.isShiftPressed() then
    g_game.move(item, toPos, 1)
    return
  elseif modules.client_options and g_keyboard.isCtrlPressed() ~= modules.client_options.getOption('moveStack') then
    g_game.move(item, toPos, count)
    return
  end

  if activeWindow and not activeWindow:isDestroyed() then
    return
  end
  closeWindow()

  if not styleLoaded then
    g_ui.importStyle('move_stack_window')
    styleLoaded = true
  end

  local win = g_ui.createWidget('BarbelMoveStackWindow', rootWidget)
  if not win then
    if origMoveStackableItem then
      origMoveStackableItem(item, toPos)
    end
    return
  end

  activeWindow = win
  win:raise()
  win:focus()

  local itembox = win:getChildById('item')
  local scrollbar = win:getChildById('countScrollBar')
  local countEdit = win:getChildById('countEdit')

  itembox:setItemId(item:getId())
  itembox:setItemCount(count)
  if type(itembox.setDisplayCount) == 'function' then
    itembox:setDisplayCount(count)
  end

  scrollbar:setMaximum(count)
  scrollbar:setMinimum(1)
  scrollbar:setValue(count)

  local sync = false
  scrollbar.onValueChange = function(_, value)
    itembox:setItemCount(value)
    if type(itembox.setDisplayCount) == 'function' then
      itembox:setDisplayCount(value)
    end
    if countEdit and not sync and tonumber(countEdit:getText()) ~= value then
      sync = true
      countEdit:setText(tostring(value))
      sync = false
    end
  end

  if countEdit then
    if type(countEdit.setValidCharacters) == 'function' then
      pcall(countEdit.setValidCharacters, countEdit, '0123456789')
    end
    local lastDigits = tostring(count)
    local allowEmptyUntil = 0
    -- Zezwala na puste pole po cyfrach (nadpisanie zaznaczenia) oraz Backspace/Delete/Cut;
    -- chroni zaznaczona liczbe przed skasowaniem przez litery.
    countEdit.onKeyDown = function(_, keyCode, keyboardModifiers)
      local isDigitKey = (keyCode >= Key0 and keyCode <= Key9)
        or (KeyNumpad0 and KeyNumpad9 and keyCode >= KeyNumpad0 and keyCode <= KeyNumpad9)
      if isDigitKey or keyCode == KeyBackspace or keyCode == KeyDelete then
        allowEmptyUntil = g_clock.millis() + 200
      elseif keyCode == KeyX and keyboardModifiers and keyboardModifiers ~= KeyboardNoModifier then
        allowEmptyUntil = g_clock.millis() + 200
      end
      return false
    end
    countEdit:setText(lastDigits)
    countEdit.onTextChange = function(_, text)
      if sync then
        return
      end
      local digits = tostring(text or ''):gsub('%D', '')
      if digits == '' and g_clock.millis() > allowEmptyUntil then
        sync = true
        lastDigits = tostring(scrollbar:getValue())
        countEdit:setText(lastDigits)
        pcall(function() countEdit:selectAll() end)
        sync = false
        return
      end
      local v = tonumber(digits)
      if v then
        v = math.max(1, math.min(count, v))
        digits = tostring(v)
        lastDigits = digits
      end
      if digits ~= text then
        sync = true
        countEdit:setText(digits)
        sync = false
      end
      if v and scrollbar:getValue() ~= v then
        sync = true
        scrollbar:setValue(v)
        sync = false
      end
    end
    countEdit:focus()
    pcall(function() countEdit:selectAll() end)
  end

  g_keyboard.bindKeyPress('Up', function()
    scrollbar:setValue(scrollbar:getValue() + 10)
  end, win)
  g_keyboard.bindKeyPress('Down', function()
    scrollbar:setValue(scrollbar:getValue() - 10)
  end, win)
  g_keyboard.bindKeyPress('Right', function()
    scrollbar:onIncrement()
  end, win)
  g_keyboard.bindKeyPress('Left', function()
    scrollbar:onDecrement()
  end, win)
  g_keyboard.bindKeyPress('PageUp', function()
    scrollbar:setValue(scrollbar:getMaximum())
  end, win)
  g_keyboard.bindKeyPress('PageDown', function()
    scrollbar:setValue(scrollbar:getMinimum())
  end, win)

  local function confirmMove()
    local amount = scrollbar:getValue()
    closeWindow()
    if amount and amount > 0 then
      g_game.move(item, toPos, amount)
    end
  end

  local function cancelMove()
    closeWindow()
  end

  win.onEnter = confirmMove
  win.onEscape = cancelMove

  local okBtn = win:getChildById('buttonOk')
  if okBtn then
    okBtn.onClick = confirmMove
  end
  local cancelBtn = win:getChildById('buttonCancel')
  if cancelBtn then
    cancelBtn.onClick = cancelMove
  end
end

function M.init()
  local gameInterface = modules and modules.game_interface
  if not gameInterface or type(gameInterface.moveStackableItem) ~= 'function' then
    g_logger.warning('[BarbelQoL/MoveStack] Brak celu hooka: modules.game_interface.moveStackableItem')
    return
  end

  origMoveStackableItem = gameInterface.moveStackableItem
  wrappedMoveStackableItem = function(item, toPos)
    local ok, err = xpcall(function()
      openMoveStackWindow(item, toPos)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/MoveStack] Blad w moveStackableItem:\n' .. tostring(err))
      closeWindow()
      return origMoveStackableItem(item, toPos)
    end
  end
  gameInterface.moveStackableItem = wrappedMoveStackableItem
end

function M.onGameEnd()
  closeWindow()
end

function M.terminate()
  closeWindow()

  local gameInterface = modules and modules.game_interface
  if gameInterface and origMoveStackableItem and gameInterface.moveStackableItem == wrappedMoveStackableItem then
    gameInterface.moveStackableItem = origMoveStackableItem
  end

  origMoveStackableItem = nil
  wrappedMoveStackableItem = nil
  styleLoaded = false
end

return M
