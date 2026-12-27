-- Modal wyboru ilosci wyplacanego przedmiotu ze Stasha

local M = {}

local modalWidget = nil

function M.isOpen()
  return modalWidget ~= nil and not modalWidget:isDestroyed() and modalWidget:isVisible()
end

function M.close()
  if modalWidget then
    if not modalWidget:isDestroyed() then
      pcall(function() modalWidget:unlock() end)
      modalWidget:destroy()
    end
    modalWidget = nil
  end
end

function M.open(itemId, itemAmount)
  M.close()
  if not itemId or not itemAmount or itemAmount <= 0 then
    return
  end

  modalWidget = g_ui.createWidget('BarbelStashSelectAmount', rootWidget)
  if not modalWidget then
    return
  end

  modalWidget:raise()
  modalWidget:focus()

  local itemBox = modalWidget:getChildById('item')
  local scrollbar = modalWidget:getChildById('countScrollBar')
  local countEdit = modalWidget:getChildById('countEdit')
  local okBtn = modalWidget:getChildById('buttonOk')
  local cancelBtn = modalWidget:getChildById('buttonCancel')

  if itemBox then
    itemBox:setItemId(itemId)
    itemBox:setDisplayCount(itemAmount)
  end

  if scrollbar then
    scrollbar:setMaximum(itemAmount)
    scrollbar:setMinimum(1)
    scrollbar:setValue(itemAmount)
  end

  local sync = false
  if scrollbar then
    scrollbar.onValueChange = function(_, value)
      if itemBox then
        itemBox:setDisplayCount(value)
      end
      if countEdit and not sync and tonumber(countEdit:getText()) ~= value then
        sync = true
        countEdit:setText(tostring(value))
        sync = false
      end
    end
  end

  if countEdit then
    if type(countEdit.setValidCharacters) == 'function' then
      pcall(countEdit.setValidCharacters, countEdit, '0123456789')
    end
    local lastDigits = tostring(itemAmount)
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
        lastDigits = tostring(scrollbar and scrollbar:getValue() or lastDigits)
        countEdit:setText(lastDigits)
        pcall(function() countEdit:selectAll() end)
        sync = false
        return
      end
      local v = tonumber(digits)
      if v then
        v = math.max(1, math.min(itemAmount, v))
        digits = tostring(v)
        lastDigits = digits
      end
      if digits ~= text then
        sync = true
        countEdit:setText(digits)
        sync = false
      end
      if v and scrollbar and scrollbar:getValue() ~= v then
        sync = true
        scrollbar:setValue(v)
        sync = false
      end
    end
    countEdit:focus()
    pcall(function() countEdit:selectAll() end)
  end

  if scrollbar then
    g_keyboard.bindKeyPress('Up', function() scrollbar:setValue(scrollbar:getValue() + 10) end, modalWidget)
    g_keyboard.bindKeyPress('Down', function() scrollbar:setValue(scrollbar:getValue() - 10) end, modalWidget)
    g_keyboard.bindKeyPress('Right', function() scrollbar:onIncrement() end, modalWidget)
    g_keyboard.bindKeyPress('Left', function() scrollbar:onDecrement() end, modalWidget)
    g_keyboard.bindKeyPress('PageUp', function() scrollbar:setValue(scrollbar:getMaximum()) end, modalWidget)
    g_keyboard.bindKeyPress('PageDown', function() scrollbar:setValue(scrollbar:getMinimum()) end, modalWidget)
  end

  local function withdraw()
    local val = scrollbar and scrollbar:getValue() or itemAmount
    g_game.stashWithdraw(itemId, val, 1)
    M.close()
  end

  local function cancel()
    M.close()
  end

  modalWidget.onEnter = withdraw
  modalWidget.onEscape = cancel
  if okBtn then okBtn.onClick = withdraw end
  if cancelBtn then cancelBtn.onClick = cancel end
end

return M
