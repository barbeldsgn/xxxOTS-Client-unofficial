-- Interakcje myszy na minimapie: tlumienie scrolla, LPM drag vs mapclick, rozszerzone menu PPM z Quick Menu (5 ikon)

local M = {}

local SCROLL_COOLDOWN_MS = 110
local DRAG_THRESHOLD_PX = 4

local minimapWidget = nil
local markStyle = nil
local callbacks = nil
local lastScrollAt = 0
local dragMovedEnough = false
local hoverPreviewWidget = nil

local function copyPositionToClipboard(pos)
  if not pos or not g_window or type(g_window.setClipboardText) ~= 'function' then
    return
  end
  local text = string.format('[%d, %d, %d]', pos.x, pos.y, pos.z)
  g_window.setClipboardText(text)
  if modules and modules.game_textmessage and modules.game_textmessage.displayStatusMessage then
    modules.game_textmessage.displayStatusMessage('Skopiowano pozycje: ' .. text)
  end
end

function M.clearHoverPreview()
  if hoverPreviewWidget then
    if markStyle then
      markStyle.unregisterWidget(hoverPreviewWidget)
    end
    if not hoverPreviewWidget:isDestroyed() then
      hoverPreviewWidget:destroy()
    end
    hoverPreviewWidget = nil
  end
end

local function showHoverPreview(mapPos, iconId)
  if not minimapWidget or minimapWidget:isDestroyed() or not mapPos or not markStyle then
    return
  end
  if not hoverPreviewWidget or hoverPreviewWidget:isDestroyed() then
    hoverPreviewWidget = g_ui.createWidget('BarbelMapMark', minimapWidget)
    hoverPreviewWidget:setPhantom(true)
  end
  markStyle.applyToWidget(hoverPreviewWidget, iconId)
  minimapWidget:centerInPosition(hoverPreviewWidget, mapPos)
  hoverPreviewWidget:show()
  hoverPreviewWidget:raise()
end

-- Buduje wiersz 5 szybkich ikon na gorze menu PPM (zarowno dla pustej kratki, jak i istniejacego znacznika)
local function addQuickMenuRow(menu, opts)
  if not callbacks or not callbacks.getQuickIcons or not markStyle then
    return false
  end
  local icons = callbacks.getQuickIcons()
  if type(icons) ~= 'table' or #icons == 0 then
    return false
  end

  local row = g_ui.createWidget('BarbelQuickMarksRow', menu)
  local registeredPreviews = {}
  local selectedClicked = false

  for i = 1, 5 do
    local iconId = tonumber(icons[i]) or (i - 1)
    local btn = g_ui.createWidget('BarbelQuickMarkButton', row)
    btn:setBorderColor('alpha')

    local prev = btn:getChildById('markPreview')
    if prev then
      markStyle.applyToWidget(prev, iconId)
      registeredPreviews[#registeredPreviews + 1] = prev
    end

    btn.onHoverChange = function(self, hovered)
      if hovered then
        self:setBorderColor('#FDD700')
        if opts.onHoverIcon then
          opts.onHoverIcon(iconId)
        end
      else
        self:setBorderColor('alpha')
        if not selectedClicked and opts.onUnhoverIcon then
          opts.onUnhoverIcon()
        end
      end
    end

    btn.onClick = function()
      selectedClicked = true
      M.clearHoverPreview()
      menu:destroy()
      if opts.onSelectIcon then
        opts.onSelectIcon(iconId)
      end
    end
  end

  row.onDestroy = function()
    if markStyle then
      for i = 1, #registeredPreviews do
        markStyle.unregisterWidget(registeredPreviews[i])
      end
    end
    if not selectedClicked and opts.onCleanup then
      opts.onCleanup()
    end
  end

  -- Bezpiecznik szerokosci: 5 przyciskow x 32px + 4 odstepy x 4px + marginesy = 196px
  menu:setWidth(math.max(196, menu:getWidth()))
  menu:addSeparator()
  return true
end

local function attachFlagMenu(mm, flagWidget)
  if not flagWidget or flagWidget:isDestroyed() then
    return
  end

  flagWidget.onMousePress = function(widget, mousePos, button)
    if button == MouseLeftButton or button == MouseRightButton then
      return true
    end
    return false
  end

  flagWidget.onMouseRelease = function(widget, mousePos, button)
    if button == MouseLeftButton then
      local player = g_game.getLocalPlayer()
      if not player or not widget.pos then
        return false
      end
      if Position.distance(player:getPosition(), widget.pos) > 250 then
        modules.game_textmessage.displayStatusMessage(tr('Destination is out of range.'))
        return false
      end
      if mm.autowalk ~= false then
        if callbacks and callbacks.onMinimapClick then
          callbacks.onMinimapClick(widget.pos)
        end
        player:autoWalk(widget.pos)
      end
      return true

    elseif button == MouseRightButton then
      local menu = g_ui.createWidget('PopupMenu')
      menu:setGameMenu(true)

      local isEditableMark = (not widget.temporary) and (widget.markId ~= nil)
      if isEditableMark then
        local origIconId = widget.markId
        addQuickMenuRow(menu, {
          onHoverIcon = function(iconId)
            if not widget:isDestroyed() and markStyle then
              markStyle.applyToWidget(widget, iconId)
            end
          end,
          onUnhoverIcon = function()
            if not widget:isDestroyed() and markStyle then
              markStyle.applyToWidget(widget, origIconId)
            end
          end,
          onCleanup = function()
            if not widget:isDestroyed() and markStyle then
              markStyle.applyToWidget(widget, origIconId)
            end
          end,
          onSelectIcon = function(iconId)
            if not widget:isDestroyed() and markStyle then
              widget.markId = iconId
              widget.icon = markStyle.getCyclopediaIconValue(iconId)
              markStyle.applyToWidget(widget, iconId)
              if callbacks and callbacks.onMarkUpdated then
                callbacks.onMarkUpdated(widget.pos, iconId, widget.description)
              elseif callbacks and callbacks.onMarksChanged then
                callbacks.onMarksChanged()
              end
            end
          end,
        })

        menu:addOption(tr('Edit mark...'), function()
          if callbacks and callbacks.onRequestEditMark then
            callbacks.onRequestEditMark(widget)
          end
        end)
      end

      menu:addOption(tr('Delete mark'), function()
        if not widget:isDestroyed() then
          local wasTemp = widget.temporary == true
          local deletedPos = widget.pos
          widget:destroy()
          if not wasTemp and callbacks then
            if callbacks.onMarkDeleted and deletedPos then
              callbacks.onMarkDeleted(deletedPos)
            elseif callbacks.onMarksChanged then
              callbacks.onMarksChanged()
            end
          end
        end
      end)

      if widget.pos then
        menu:addOption(string.format('Copy [%d, %d, %d]', widget.pos.x, widget.pos.y, widget.pos.z), function()
          copyPositionToClipboard(widget.pos)
        end)
      end

      menu:addSeparator()
      menu:addOption(tr('Mark settings...'), function()
        if callbacks and callbacks.onRequestMarkSettings then
          callbacks.onRequestMarkSettings()
        end
      end)
      menu:display(mousePos)
      return true
    end
    return false
  end
end

function M.refreshFlagMenus()
  if not minimapWidget or not minimapWidget.flags then
    return
  end
  for i = 1, #minimapWidget.flags do
    attachFlagMenu(minimapWidget, minimapWidget.flags[i])
  end
end

function M.init(mm, styleMod, cbTable)
  minimapWidget = mm
  markStyle = styleMod
  callbacks = cbTable or {}
  lastScrollAt = 0
  dragMovedEnough = false
  M.clearHoverPreview()

  -- Nadpisanie addFlag na tej instancji:
  -- - temporary == true (np. game_xxxkuznia) idzie przez oryginalne baseAddFlag
  -- - trwale znaczniki gracza (0..34) renderujemy 2-warstwowo przez BarbelMapMark + markStyle
  local baseAddFlag = minimapWidget.addFlag
  minimapWidget.addFlag = function(self, pos, icon, description, temporary)
    if not pos or icon == nil then
      return
    end

    local numericId = tonumber(icon)
    if temporary or numericId == nil or numericId < 0 or numericId > 34 or not markStyle then
      local beforeCount = self.flags and #self.flags or 0
      baseAddFlag(self, pos, icon, description, temporary)
      local afterCount = self.flags and #self.flags or 0
      if afterCount > beforeCount then
        attachFlagMenu(self, self.flags[afterCount])
      end
      return
    end

    local existing = self:getFlag(pos)
    if existing then
      return
    end

    local iconId = math.floor(numericId)
    local desc = tostring(description or '')

    local flag = g_ui.createWidget('BarbelMapMark')
    self:insertChild(1, flag)
    flag.pos = { x = pos.x, y = pos.y, z = pos.z }
    flag.description = desc
    flag.markId = iconId
    flag.icon = markStyle.getCyclopediaIconValue(iconId)
    flag.temporary = false
    if desc ~= '' then
      flag:setTooltip(desc)
    end

    markStyle.applyToWidget(flag, iconId)
    attachFlagMenu(self, flag)

    flag.onDestroy = function()
      if markStyle then
        markStyle.unregisterWidget(flag)
      end
      if self.flags then
        table.removevalue(self.flags, flag)
      end
    end

    table.insert(self.flags, flag)
    self:centerInPosition(flag, flag.pos)
  end

  -- Tlumienie scrolla (macOS / plynne kolko myszy)
  minimapWidget.onMouseWheel = function(self, mousePos, direction)
    local now = g_clock.millis()
    if (now - lastScrollAt) < SCROLL_COOLDOWN_MS then
      return true
    end
    lastScrollAt = now

    local keyboardModifiers = g_keyboard.getModifiers()
    if direction == MouseWheelUp and keyboardModifiers == KeyboardNoModifier then
      self:zoomIn()
      if callbacks.onZoomChanged then callbacks.onZoomChanged(self:getZoom()) end
    elseif direction == MouseWheelDown and keyboardModifiers == KeyboardNoModifier then
      self:zoomOut()
      if callbacks.onZoomChanged then callbacks.onZoomChanged(self:getZoom()) end
    elseif direction == MouseWheelDown and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) then
      if callbacks.onFloorStep then callbacks.onFloorStep(-1) else self:floorUp(1) end
    elseif direction == MouseWheelUp and g_keyboard.isPrimaryModifierOnly(keyboardModifiers) then
      if callbacks.onFloorStep then callbacks.onFloorStep(1) else self:floorDown(1) end
    end
    return true
  end

  minimapWidget.onMousePress = function(self, pos, button)
    if button == MouseLeftButton and not self:isDragging() then
      self.allowNextRelease = true
      dragMovedEnough = false
    elseif button == MouseRightButton then
      self.allowNextRelease = true
      dragMovedEnough = false
    end
  end

  minimapWidget.onDragEnter = function(self, pos)
    self.dragReference = pos
    self.dragCameraReference = self:getCameraPosition()
    dragMovedEnough = false
    return true
  end

  minimapWidget.onDragMove = function(self, pos, moved)
    if not self.dragReference or not self.dragCameraReference then
      return false
    end
    local dxPx = self.dragReference.x - pos.x
    local dyPx = self.dragReference.y - pos.y
    if not dragMovedEnough and (math.abs(dxPx) >= DRAG_THRESHOLD_PX or math.abs(dyPx) >= DRAG_THRESHOLD_PX) then
      dragMovedEnough = true
      self.allowNextRelease = false
    end
    local scale = self:getScale()
    local nextPos = {
      x = self.dragCameraReference.x + (dxPx / scale),
      y = self.dragCameraReference.y + (dyPx / scale),
      z = self.dragCameraReference.z,
    }
    self:setCameraPosition(nextPos)
    return true
  end

  minimapWidget.onDragLeave = function(self, widget, pos)
    return true
  end

  minimapWidget.onMouseRelease = function(self, pos, button)
    if dragMovedEnough then
      dragMovedEnough = false
      self.allowNextRelease = false
      return true
    end
    if not self.allowNextRelease then
      return true
    end
    self.allowNextRelease = false

    local mapPos = self:getTilePosition(pos)
    if not mapPos then
      return false
    end

    if button == MouseLeftButton then
      local player = g_game.getLocalPlayer()
      if not player then
        return false
      end
      if g_game.getClientVersion() > 1288 and g_keyboard.isCtrlPressed() and g_keyboard.isShiftPressed() then
        return g_game.sendGmTeleport(mapPos)
      end
      if Position.distance(player:getPosition(), mapPos) > 250 then
        modules.game_textmessage.displayStatusMessage(tr('Destination is out of range.'))
        return false
      end
      if self.autowalk then
        if callbacks.onMinimapClick then
          callbacks.onMinimapClick(mapPos)
        end
        player:autoWalk(mapPos)
      end
      return true

    elseif button == MouseRightButton then
      local menu = g_ui.createWidget('PopupMenu')
      menu:setGameMenu(true)
      addQuickMenuRow(menu, {
        onHoverIcon = function(iconId)
          showHoverPreview(mapPos, iconId)
        end,
        onUnhoverIcon = function()
          M.clearHoverPreview()
        end,
        onCleanup = function()
          M.clearHoverPreview()
        end,
        onSelectIcon = function(iconId)
          if callbacks.onQuickAddMark then
            callbacks.onQuickAddMark(mapPos, iconId)
          end
        end,
      })
      menu:addOption(tr('Create mark...'), function()
        if callbacks.onRequestCreateMark then
          callbacks.onRequestCreateMark(mapPos)
        end
      end)
      menu:addOption(string.format('Copy [%d, %d, %d]', mapPos.x, mapPos.y, mapPos.z), function()
        copyPositionToClipboard(mapPos)
      end)
      menu:addSeparator()
      menu:addOption(tr('Mark settings...'), function()
        if callbacks.onRequestMarkSettings then
          callbacks.onRequestMarkSettings()
        end
      end)
      menu:display(pos)
      return true
    end

    return false
  end
end

function M.terminate()
  M.clearHoverPreview()
  minimapWidget = nil
  markStyle = nil
  callbacks = nil
  dragMovedEnough = false
end

return M
