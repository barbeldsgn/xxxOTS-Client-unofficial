-- Okno Mark Settings: podglad na zywo (Preview), wybor Color (4), Border (5) i Animation (7)

local M = {}

local dialogWindow = nil
local markStyle = nil
local draft = nil
local colorTiles = {}
local borderTiles = {}
local animTiles = {}
local sampleMarks = {}

local SAMPLE_ICONS = { 0, 1, 2, 3, 4 }

local function updateHighlights()
  for id, tile in pairs(colorTiles) do
    if tile and not tile:isDestroyed() then
      tile:setOn(draft and draft.color == id)
    end
  end
  for id, tile in pairs(borderTiles) do
    if tile and not tile:isDestroyed() then
      tile:setOn(draft and draft.border == id)
    end
  end
  for id, tile in pairs(animTiles) do
    if tile and not tile:isDestroyed() then
      tile:setOn(draft and draft.animation == id)
    end
  end
end

local function pushPreview()
  if markStyle and draft then
    markStyle.setPreviewOverride(draft)
  end
  updateHighlights()
end

local function unregisterAllDialogMarks()
  if not markStyle then
    return
  end
  for i = 1, #sampleMarks do
    markStyle.unregisterWidget(sampleMarks[i])
  end
  for _, tile in pairs(colorTiles) do
    if tile and not tile:isDestroyed() then
      local p = tile:getChildById('markPreview')
      if p then markStyle.unregisterWidget(p) end
    end
  end
  for _, tile in pairs(borderTiles) do
    if tile and not tile:isDestroyed() then
      local p = tile:getChildById('markPreview')
      if p then markStyle.unregisterWidget(p) end
    end
  end
  for _, tile in pairs(animTiles) do
    if tile and not tile:isDestroyed() then
      local p = tile:getChildById('markPreview')
      if p then markStyle.unregisterWidget(p) end
    end
  end
end

function M.close()
  unregisterAllDialogMarks()
  if markStyle then
    -- Wygasza tymczasowy podglad (i zatrzymuje timer animacji, jesli globalnie jest None)
    markStyle.setPreviewOverride(nil)
  end
  if dialogWindow and not dialogWindow:isDestroyed() then
    dialogWindow:destroy()
  end
  dialogWindow = nil
  draft = nil
  colorTiles = {}
  borderTiles = {}
  animTiles = {}
  sampleMarks = {}
end

function M.open(opts)
  if not opts or not opts.markStyle then
    return
  end

  M.close()

  markStyle = opts.markStyle
  local cur = markStyle.getGlobalStyle()
  draft = {
    color = cur.color,
    border = cur.border,
    animation = cur.animation,
  }

  dialogWindow = g_ui.loadUI('/mods/barbel_mods/barbel_minimap/ui/mark_settings_dialog', rootWidget)
  if not dialogWindow then
    g_logger.error('[BarbelMinimap] Nie udalo sie zaladowac ui/mark_settings_dialog.otui')
    return
  end

  local previewMap = dialogWindow:recursiveGetChildById('previewMinimap')
  if previewMap then
    previewMap:disableAutoWalk()
    local builtIns = { 'floorUpButton', 'floorDownButton', 'zoomInButton', 'zoomOutButton', 'resetButton' }
    for i = 1, #builtIns do
      local child = previewMap:getChildById(builtIns[i])
      if child then child:hide() end
    end
    local pos = opts.centerPos
    if not pos then
      local player = g_game.getLocalPlayer()
      pos = player and player:getPosition() or { x = 32369, y = 32241, z = 7 }
    end
    previewMap:setCameraPosition(pos)
    previewMap:setZoom(0)
  end

  sampleMarks = {}
  for i = 1, 5 do
    local sm = dialogWindow:recursiveGetChildById('sampleMark' .. i)
    if sm then
      sampleMarks[#sampleMarks + 1] = sm
      markStyle.applyToWidget(sm, SAMPLE_ICONS[i], { isPreview = true })
    end
  end

  -- Grupa Color (4)
  local colorRow = dialogWindow:recursiveGetChildById('colorRow')
  if colorRow then
    for i = 1, #markStyle.COLORS do
      local def = markStyle.COLORS[i]
      local tile = g_ui.createWidget('BarbelSettingTile', colorRow)
      tile:setTooltip(def.label)
      local prev = tile:getChildById('markPreview')
      if prev then
        markStyle.applyToWidget(prev, 0, {
          fixedStyle = { color = def.id, border = 'none', animation = 'none' },
        })
      end
      tile.onClick = function()
        draft.color = def.id
        pushPreview()
      end
      colorTiles[def.id] = tile
    end
  end

  -- Grupa Border (5)
  local borderRow = dialogWindow:recursiveGetChildById('borderRow')
  if borderRow then
    for i = 1, #markStyle.BORDERS do
      local def = markStyle.BORDERS[i]
      local tile = g_ui.createWidget('BarbelSettingTile', borderRow)
      tile:setTooltip(def.label)
      local prev = tile:getChildById('markPreview')
      if prev then
        markStyle.applyToWidget(prev, 0, {
          fixedStyle = { color = 'normal', border = def.id, animation = 'none' },
        })
      end
      tile.onClick = function()
        draft.border = def.id
        pushPreview()
      end
      borderTiles[def.id] = tile
    end
  end

  -- Grupa Animation (7)
  local animRow = dialogWindow:recursiveGetChildById('animationRow')
  if animRow then
    for i = 1, #markStyle.ANIMATIONS do
      local def = markStyle.ANIMATIONS[i]
      local tile = g_ui.createWidget('BarbelSettingTile', animRow)
      tile:setTooltip(def.label)
      local prev = tile:getChildById('markPreview')
      if prev then
        -- Podglad samej ikony z delikatnym wizualnym podpowiedzeniem animacji
        local previewAnim = (def.id == 'none') and 'none' or def.id
        markStyle.applyToWidget(prev, 0, {
          fixedStyle = { color = 'normal', border = 'black', animation = previewAnim },
        })
      end
      tile.onClick = function()
        draft.animation = def.id
        pushPreview()
      end
      animTiles[def.id] = tile
    end
  end

  pushPreview()

  local okBtn = dialogWindow:recursiveGetChildById('okButton')
  local cancelBtn = dialogWindow:recursiveGetChildById('cancelButton')

  local function onConfirm()
    local chosen = {
      color = draft.color,
      border = draft.border,
      animation = draft.animation,
    }
    local cb = opts.onConfirm
    M.close()
    if cb then
      cb(chosen)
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
