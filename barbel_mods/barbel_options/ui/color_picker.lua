-- Wspoldzielony popup wyboru koloru (24 presety + pole HEX) dla barbel_options i barbel_mods.

local M = {}

local PRESETS = {
  '#FFFFFF', '#DFDFDF', '#AAAAAA', '#787878', '#FFD700', '#F5A623', '#FF8C42', '#FF6B6B',
  '#F55E5E', '#FF4D8D', '#F472B6', '#C084FC', '#A855F7', '#818CF8', '#55A2FF', '#38BDF8',
  '#5FF7F7', '#2DD4BF', '#55E080', '#00EB00', '#5EE066', '#A3E635', '#FDE047', '#9CDCFE',
}

local popup = nil
local presetButtons = {}
local hexInputRef = nil
local previewBoxRef = nil
local errorLabelRef = nil
local currentCallback = nil
local syncingInput = false

function M.normalizeHex(value)
  if type(value) ~= 'string' then
    return nil
  end
  local trimmed = value:match('^%s*(.-)%s*$')
  if not trimmed or trimmed == '' then
    return nil
  end
  if trimmed:sub(1, 1) == '#' then
    trimmed = trimmed:sub(2)
  end
  if #trimmed == 6 and trimmed:match('^[0-9a-fA-F]+$') then
    return '#' .. trimmed:upper()
  end
  if #trimmed == 8 and trimmed:match('^[0-9a-fA-F]+$') then
    return '#' .. trimmed:sub(1, 6):upper()
  end
  return nil
end

function M.applySwatch(swatchWidget, hexColor)
  if not swatchWidget or swatchWidget:isDestroyed() then
    return
  end
  local normalized = M.normalizeHex(hexColor) or '#FFFFFF'
  swatchWidget:setBackgroundColor(normalized)
  swatchWidget:setTooltip('Color: ' .. normalized .. ' (click to pick)')
end

local function updatePresetSelection(normalizedHex)
  for i = 1, #presetButtons do
    local entry = presetButtons[i]
    if entry.btn and not entry.btn:isDestroyed() then
      entry.btn:setChecked(normalizedHex ~= nil and entry.hex == normalizedHex)
    end
  end
end

local function updatePreview(rawText)
  local norm = M.normalizeHex(rawText)
  if norm then
    if previewBoxRef and not previewBoxRef:isDestroyed() then
      previewBoxRef:setBackgroundColor(norm)
    end
    if errorLabelRef and not errorLabelRef:isDestroyed() then
      errorLabelRef:setText('')
    end
    updatePresetSelection(norm)
    return norm
  else
    if errorLabelRef and not errorLabelRef:isDestroyed() then
      errorLabelRef:setText('Invalid HEX (use #RRGGBB)')
    end
    updatePresetSelection(nil)
    return nil
  end
end

local function commitSelection()
  if not hexInputRef or hexInputRef:isDestroyed() then
    M.close()
    return
  end
  local norm = updatePreview(hexInputRef:getText())
  if not norm then
    return
  end
  local cb = currentCallback
  M.close()
  if type(cb) == 'function' then
    local ok, err = xpcall(function() cb(norm) end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelOptions][ColorPicker] Blad callbacku:\n' .. tostring(err))
    end
  end
end

local function ensurePopup()
  if popup and not popup:isDestroyed() then
    return popup
  end

  popup = g_ui.createWidget('BarbelColorPickerPopup', rootWidget)
  if not popup then
    g_logger.error('[BarbelOptions][ColorPicker] Nie udalo sie utworzyc BarbelColorPickerPopup')
    return nil
  end

  local grid = popup:recursiveGetChildById('presetGrid')
  hexInputRef = popup:recursiveGetChildById('hexInput')
  previewBoxRef = popup:recursiveGetChildById('previewBox')
  errorLabelRef = popup:recursiveGetChildById('errorLabel')
  local useBtn = popup:recursiveGetChildById('useButton')
  local cancelBtn = popup:recursiveGetChildById('cancelButton')

  presetButtons = {}
  if grid then
    for i = 1, #PRESETS do
      local hex = PRESETS[i]
      local btn = g_ui.createWidget('BarbelColorPresetCell', grid)
      if btn then
        btn:setBackgroundColor(hex)
        btn:setTooltip(hex)
        btn.onClick = function()
          if hexInputRef and not hexInputRef:isDestroyed() then
            syncingInput = true
            hexInputRef:setText(hex)
            syncingInput = false
          end
          updatePreview(hex)
        end
        btn.onDoubleClick = function()
          if hexInputRef and not hexInputRef:isDestroyed() then
            syncingInput = true
            hexInputRef:setText(hex)
            syncingInput = false
          end
          commitSelection()
        end
        presetButtons[#presetButtons + 1] = { hex = hex, btn = btn }
      end
    end
  end

  if hexInputRef then
    hexInputRef.onTextChange = function(_, text)
      if syncingInput then return end
      updatePreview(text)
    end
  end

  if useBtn then
    useBtn.onClick = commitSelection
  end
  if cancelBtn then
    cancelBtn.onClick = function()
      M.close()
    end
  end

  popup.onEnter = commitSelection
  popup.onEscape = function()
    M.close()
  end

  return popup
end

local function positionNearWidget(anchorWidget)
  if not popup or popup:isDestroyed() or not rootWidget then
    return
  end
  local rootSize = rootWidget:getSize()
  local popSize = popup:getSize()
  local x = math.floor((rootSize.width - popSize.width) / 2)
  local y = math.floor((rootSize.height - popSize.height) / 2)

  if anchorWidget and not anchorWidget:isDestroyed() then
    local pos = anchorWidget:getPosition()
    local sz = anchorWidget:getSize()
    if pos and sz then
      x = pos.x + sz.width - popSize.width
      y = pos.y + sz.height + 4
      if y + popSize.height > rootSize.height - 8 then
        y = pos.y - popSize.height - 4
      end
    end
  end

  x = math.max(8, math.min(x, rootSize.width - popSize.width - 8))
  y = math.max(8, math.min(y, rootSize.height - popSize.height - 8))
  popup:setPosition({ x = x, y = y })
end

function M.open(anchorWidget, initialHex, onPick)
  local win = ensurePopup()
  if not win then
    return
  end

  currentCallback = onPick
  local norm = M.normalizeHex(initialHex) or '#FFFFFF'
  if hexInputRef and not hexInputRef:isDestroyed() then
    syncingInput = true
    hexInputRef:setText(norm)
    syncingInput = false
  end
  updatePreview(norm)
  positionNearWidget(anchorWidget)

  win:show()
  win:raise()
  win:focus()
end

function M.close()
  currentCallback = nil
  if popup and not popup:isDestroyed() then
    popup:hide()
  end
end

function M.terminate()
  currentCallback = nil
  presetButtons = {}
  hexInputRef = nil
  previewBoxRef = nil
  errorLabelRef = nil
  if popup and not popup:isDestroyed() then
    popup:destroy()
  end
  popup = nil
end

return M
