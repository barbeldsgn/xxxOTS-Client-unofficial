-- Okno Create Mark / Edit Mark z podgladem wycinka mapy, siatka 35 ikon oraz drag & drop dla 5 slotow Quick Menu

local M = {}

local dialogWindow = nil
local markStyle = nil
local selectedIcon = 0
local workingQuickIcons = { 0, 1, 2, 3, 4 }
local typeTiles = {}
local quickSlots = {}
local centerMarkWidget = nil

local function cloneQuickList(src)
  local out = {}
  for i = 1, 5 do
    out[i] = tonumber(src and src[i]) or (i - 1)
  end
  return out
end

local function updateSelectedHighlights()
  for i = 0, 34 do
    local tile = typeTiles[i]
    if tile and not tile:isDestroyed() then
      tile:setOn(i == selectedIcon)
    end
  end
  for i = 1, 5 do
    local slot = quickSlots[i]
    if slot and not slot:isDestroyed() then
      slot:setOn(workingQuickIcons[i] == selectedIcon)
    end
  end
  if centerMarkWidget and not centerMarkWidget:isDestroyed() and markStyle then
    markStyle.applyToWidget(centerMarkWidget, selectedIcon)
  end
end

local function refreshQuickSlotPreviews()
  for i = 1, 5 do
    local slot = quickSlots[i]
    if slot and not slot:isDestroyed() then
      local prev = slot:getChildById('markPreview')
      if prev and markStyle then
        markStyle.applyToWidget(prev, workingQuickIcons[i])
      end
      slot:setOn(workingQuickIcons[i] == selectedIcon)
    end
  end
end

local function buildTypeGrid(gridPanel)
  typeTiles = {}
  if not gridPanel then
    return
  end

  for iconId = 0, 34 do
    local tile = g_ui.createWidget('BarbelMarkTypeTile', gridPanel)
    tile.dragSourceType = 'palette'
    tile.markIconId = iconId

    local prev = tile:getChildById('markPreview')
    if prev and markStyle then
      markStyle.applyToWidget(prev, iconId, {
        fixedStyle = { color = 'normal', border = 'none', animation = 'none' },
      })
    end

    tile.onClick = function()
      selectedIcon = iconId
      updateSelectedHighlights()
    end

    tile.onDragEnter = function(self)
      self:setBorderColor('#FDD700')
      return true
    end

    tile.onDragLeave = function(self)
      self:setBorderColor(self:isOn() and '#f4f4f4' or '#3c3c3c')
      return true
    end

    typeTiles[iconId] = tile
  end
end

local function buildQuickSlots(rowPanel)
  quickSlots = {}
  if not rowPanel then
    return
  end

  for slotIdx = 1, 5 do
    local slot = g_ui.createWidget('BarbelQuickSlotTile', rowPanel)
    slot.dragSourceType = 'quickSlot'
    slot.slotIndex = slotIdx

    slot.onClick = function()
      selectedIcon = workingQuickIcons[slotIdx]
      updateSelectedHighlights()
    end

    slot.onDragEnter = function(self)
      self:setBorderColor('#FDD700')
      return true
    end

    slot.onDragLeave = function(self)
      self:setBorderColor(self:isOn() and '#f4f4f4' or '#424242')
      return true
    end

    slot.onDrop = function(self, draggedWidget)
      if not draggedWidget then
        return false
      end
      if draggedWidget.dragSourceType == 'palette' and draggedWidget.markIconId ~= nil then
        workingQuickIcons[slotIdx] = draggedWidget.markIconId
        refreshQuickSlotPreviews()
        return true
      elseif draggedWidget.dragSourceType == 'quickSlot' and draggedWidget.slotIndex ~= nil then
        local otherIdx = draggedWidget.slotIndex
        if otherIdx ~= slotIdx then
          local tmp = workingQuickIcons[slotIdx]
          workingQuickIcons[slotIdx] = workingQuickIcons[otherIdx]
          workingQuickIcons[otherIdx] = tmp
          refreshQuickSlotPreviews()
        end
        return true
      end
      return false
    end

    quickSlots[slotIdx] = slot
  end

  refreshQuickSlotPreviews()
end

function M.close()
  if dialogWindow and not dialogWindow:isDestroyed() then
    if markStyle and centerMarkWidget then
      markStyle.unregisterWidget(centerMarkWidget)
    end
    for i = 1, 5 do
      local s = quickSlots[i]
      if s and not s:isDestroyed() and markStyle then
        local p = s:getChildById('markPreview')
        if p then markStyle.unregisterWidget(p) end
      end
    end
    for i = 0, 34 do
      local t = typeTiles[i]
      if t and not t:isDestroyed() and markStyle then
        local p = t:getChildById('markPreview')
        if p then markStyle.unregisterWidget(p) end
      end
    end
    dialogWindow:destroy()
  end
  dialogWindow = nil
  centerMarkWidget = nil
  typeTiles = {}
  quickSlots = {}
end

function M.open(opts)
  if not opts or not opts.pos then
    return
  end

  M.close()

  markStyle = opts.markStyle
  selectedIcon = tonumber(opts.initialIcon) or 0
  workingQuickIcons = cloneQuickList(opts.quickMenuIcons)

  dialogWindow = g_ui.loadUI('/mods/barbel_mods/barbel_minimap/ui/mark_dialog', rootWidget)
  if not dialogWindow then
    g_logger.error('[BarbelMinimap] Nie udalo sie zaladowac ui/mark_dialog.otui')
    return
  end

  local isEdit = opts.mode == 'edit'
  dialogWindow:setText(isEdit and tr('Edit Mark') or tr('Create Mark'))

  local descInput = dialogWindow:recursiveGetChildById('descriptionInput')
  local coordsLabel = dialogWindow:recursiveGetChildById('coordsLabel')
  local locMinimap = dialogWindow:recursiveGetChildById('locationMinimap')
  centerMarkWidget = dialogWindow:recursiveGetChildById('locationCenterMark')
  local typeGrid = dialogWindow:recursiveGetChildById('typeGrid')
  local quickSlotsRow = dialogWindow:recursiveGetChildById('quickSlotsRow')
  local okBtn = dialogWindow:recursiveGetChildById('okButton')
  local cancelBtn = dialogWindow:recursiveGetChildById('cancelButton')

  if descInput then
    descInput:setText(tostring(opts.initialDescription or ''))
    descInput:focus()
  end

  if coordsLabel then
    coordsLabel:setText(string.format('%d, %d, %d', opts.pos.x, opts.pos.y, opts.pos.z))
  end

  if locMinimap then
    locMinimap:disableAutoWalk()
    local builtIns = { 'floorUpButton', 'floorDownButton', 'zoomInButton', 'zoomOutButton', 'resetButton' }
    for i = 1, #builtIns do
      local child = locMinimap:getChildById(builtIns[i])
      if child then child:hide() end
    end
    locMinimap:setCameraPosition(opts.pos)
    locMinimap:setZoom(0)
  end

  buildTypeGrid(typeGrid)
  buildQuickSlots(quickSlotsRow)
  updateSelectedHighlights()

  local function onConfirm()
    local desc = descInput and descInput:getText() or ''
    if #desc > 100 then
      desc = string.sub(desc, 1, 100)
    end
    local chosenIcon = selectedIcon
    local updatedQuick = cloneQuickList(workingQuickIcons)
    local cb = opts.onConfirm
    M.close()
    if cb then
      cb({
        pos = opts.pos,
        icon = chosenIcon,
        description = desc,
        quickMenuIcons = updatedQuick,
      })
    end
  end

  local function onCancel()
    M.close()
  end

  if okBtn then okBtn.onClick = onConfirm end
  if cancelBtn then cancelBtn.onClick = onCancel end
  dialogWindow.onEnter = onConfirm
  dialogWindow.onEscape = onCancel

  dialogWindow:raise()
  dialogWindow:focus()
end

function M.terminate()
  M.close()
  markStyle = nil
end

return M
