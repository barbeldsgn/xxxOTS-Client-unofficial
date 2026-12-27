-- Odswiezony uklad Controls -> General Hotkeys (2 karty, wlasny dropdown presetow z Copy/Rename/Remove).

local M = {}

local styled = false
local createdWidgets = {}
local popupWindow = nil
local lastClosedAt = 0
local presetBtnLabel = nil

local function closePopup()
  if popupWindow and not popupWindow:isDestroyed() then
    popupWindow:destroy()
    lastClosedAt = g_clock.millis()
  end
  popupWindow = nil
end

local function hideReversedPanelBorders(panel)
  if not panel or panel:isDestroyed() then return end
  local children = panel:getChildren()
  for i = 1, #children do
    local ch = children[i]
    if ch and not ch:isDestroyed() then
      local id = ch:getId()
      if not id or id == '' or id:match('^widget%d+$') then
        ch:setVisible(false)
      end
    end
  end
end

local function syncPresetLabel()
  if presetBtnLabel and not presetBtnLabel:isDestroyed() and Keybind then
    presetBtnLabel:setText(Keybind.currentPreset or '')
  end
end

local function selectPresetNative(kb, name)
  if not kb or kb:isDestroyed() or not name or name == '' then return end
  if Keybind and Keybind.selectPreset and Keybind.currentPreset ~= name then
    Keybind.selectPreset(name)
    g_settings.setValue('controls-preset-current', name)
    g_settings.save()
  end
  local presets = kb:getChildById('presets')
  local list = presets and presets:getChildById('list') or nil
  if list and not list:isDestroyed() then
    pcall(function() list:setCurrentOption(name, true) end)
  end
  if modules.game_actionbar and modules.game_actionbar.selectHotkeySet then
    pcall(modules.game_actionbar.selectHotkeySet, name)
  end
  if modules.client_options and modules.client_options.updateKeybinds then
    pcall(modules.client_options.updateKeybinds)
  end
  syncPresetLabel()
end

local function openPresetPopup(kb, anchorBtn)
  if popupWindow and not popupWindow:isDestroyed() then
    closePopup()
    return
  end
  if (g_clock.millis() - lastClosedAt) < 180 then
    return
  end
  if not Keybind or type(Keybind.presets) ~= 'table' or #Keybind.presets == 0 then
    return
  end

  local presets = kb:getChildById('presets')
  local copyBtn = presets and presets:getChildById('copy') or nil
  local renameBtn = presets and presets:getChildById('rename') or nil
  local removeBtn = presets and presets:getChildById('remove') or nil

  local count = #Keybind.presets
  local rowH = 22
  local popupH = count * rowH + 6

  popupWindow = g_ui.createWidget('UIWidget', rootWidget)
  popupWindow:setId('barbelPresetPopup')
  popupWindow:setImageSource('/images/ui/1pixel_down_frame')
  popupWindow:setImageBorder(2)
  popupWindow:setBackgroundColor('#1b1b1b')
  popupWindow:setPadding(3)
  popupWindow:setWidth(anchorBtn:getWidth())
  popupWindow:setHeight(popupH)
  popupWindow:setPosition({ x = anchorBtn:getX(), y = anchorBtn:getY() + anchorBtn:getHeight() + 1 })
  popupWindow:raise()
  popupWindow:focus()

  popupWindow.onFocusChange = function(_, focused)
    if not focused then
      scheduleEvent(function()
        if popupWindow and not popupWindow:isDestroyed() and not popupWindow:isFocused() then
          closePopup()
        end
      end, 40)
    end
  end

  local prevRowId = nil
  for i = 1, count do
    local name = Keybind.presets[i]
    local isCurrent = (name == Keybind.currentPreset)

    local row = g_ui.createWidget('UIWidget', popupWindow)
    local rowId = 'presetRow_' .. i
    row:setId(rowId)
    row:setHeight(rowH)
    row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    row:addAnchor(AnchorRight, 'parent', AnchorRight)
    if not prevRowId then
      row:addAnchor(AnchorTop, 'parent', AnchorTop)
    else
      row:addAnchor(AnchorTop, prevRowId, AnchorBottom)
    end
    prevRowId = rowId
    row:setBackgroundColor(isCurrent and '#2e2e2e' or (i % 2 == 0 and '#1a1a1a' or '#202020'))

    -- Akcje po prawej: Copy | Rename | Remove
    local btnRem = g_ui.createWidget('QtButton', row)
    btnRem:setId('rem_' .. i)
    btnRem:setText('-')
    btnRem:setColor('#f75f5f')
    btnRem:setSize({ width = 18, height = 18 })
    btnRem:setTooltip('Remove preset')
    btnRem:addAnchor(AnchorRight, 'parent', AnchorRight)
    btnRem:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    btnRem:setMarginRight(2)
    btnRem:setEnabled(count > 1)
    btnRem.onClick = function()
      closePopup()
      selectPresetNative(kb, name)
      if removeBtn and removeBtn.onClick then pcall(removeBtn.onClick) end
    end

    local btnRen = g_ui.createWidget('QtButton', row)
    btnRen:setId('ren_' .. i)
    btnRen:setIcon('/images/ui/icon-edit')
    btnRen:setSize({ width = 18, height = 18 })
    btnRen:setTooltip('Rename preset')
    btnRen:addAnchor(AnchorRight, btnRem:getId(), AnchorLeft)
    btnRen:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    btnRen:setMarginRight(2)
    btnRen.onClick = function()
      closePopup()
      selectPresetNative(kb, name)
      if renameBtn and renameBtn.onClick then pcall(renameBtn.onClick) end
    end

    local btnCopy = g_ui.createWidget('QtButton', row)
    btnCopy:setId('cpy_' .. i)
    btnCopy:setText('C')
    btnCopy:setColor('#dfdfdf')
    btnCopy:setSize({ width = 18, height = 18 })
    btnCopy:setTooltip('Copy preset')
    btnCopy:addAnchor(AnchorRight, btnRen:getId(), AnchorLeft)
    btnCopy:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    btnCopy:setMarginRight(2)
    btnCopy.onClick = function()
      closePopup()
      selectPresetNative(kb, name)
      if copyBtn and copyBtn.onClick then pcall(copyBtn.onClick) end
    end

    local lbl = g_ui.createWidget('Label', row)
    lbl:setText(name)
    lbl:setColor(isCurrent and '#FDD700' or '#dfdfdf')
    lbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    lbl:addAnchor(AnchorRight, btnCopy:getId(), AnchorLeft)
    lbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    lbl:setMarginLeft(6)
    lbl:setMarginRight(4)
    lbl:setPhantom(true)

    row.onClick = function()
      closePopup()
      selectPresetNative(kb, name)
    end
  end
end

local function createBackdropCard(parent, id, titleText)
  local card = g_ui.createWidget('BarbelOptionsCard', parent)
  card:setId(id)
  card:setPhantom(true)
  local titleLbl = card:getChildById('cardTitle')
  if titleLbl then titleLbl:setText(titleText) end
  local body = card:getChildById('cardBody')
  if body then body:setVisible(false) end
  createdWidgets[#createdWidgets + 1] = card
  return card
end

function M.apply()
  local panels = modules.client_options and modules.client_options.panels or nil
  local kb = panels and panels.keybindsPanel or nil
  if not kb or kb:isDestroyed() then return end

  if styled then
    syncPresetLabel()
    return
  end
  styled = true

  -- 1. Dwie karty-ramki w tle
  local topCard = createBackdropCard(kb, 'barbelKbTopCard', 'Hotkey Preset & Chat Mode')
  topCard:addAnchor(AnchorTop, 'parent', AnchorTop)
  topCard:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  topCard:addAnchor(AnchorRight, 'parent', AnchorRight)
  topCard:setHeight(80)

  local bottomCard = createBackdropCard(kb, 'barbelKbBottomCard', 'Keybindings')
  bottomCard:addAnchor(AnchorTop, 'barbelKbTopCard', AnchorBottom)
  bottomCard:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  bottomCard:addAnchor(AnchorRight, 'parent', AnchorRight)
  bottomCard:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  bottomCard:setMarginTop(8)

  pcall(function()
    kb:moveChildToIndex(topCard, 1)
    kb:moveChildToIndex(bottomCard, 2)
  end)

  local presets = kb:getChildById('presets')
  local autoSw = kb:recursiveGetChildById('autoSwitchPreset')
  local autoSwPanel = autoSw and autoSw:getParent() or nil
  local chatPanel = kb:getChildById('panel')
  local search = kb:getChildById('search')
  local tablePanel = kb:getChildById('tablePanel')
  local buttons = kb:getChildById('buttons')

  if presets and not presets:isDestroyed() then
    presets:setVisible(false)
    presets:setHeight(0)
  end
  if autoSwPanel and not autoSwPanel:isDestroyed() then
    hideReversedPanelBorders(autoSwPanel)
  end

  -- 2. Wiersz 1: [Dropdown presetu (wycentrowany + kreska + strzalka)] [+]  [x] Auto-Switch (i)
  local topRow = g_ui.createWidget('Panel', kb)
  topRow:setId('barbelKbTopRow')
  topRow:addAnchor(AnchorTop, 'barbelKbTopCard', AnchorTop)
  topRow:addAnchor(AnchorLeft, 'barbelKbTopCard', AnchorLeft)
  topRow:addAnchor(AnchorRight, 'barbelKbTopCard', AnchorRight)
  topRow:setMarginTop(24)
  topRow:setMarginLeft(10)
  topRow:setMarginRight(10)
  topRow:setHeight(22)
  createdWidgets[#createdWidgets + 1] = topRow

  local dropBtn = g_ui.createWidget('QtButton', topRow)
  dropBtn:setId('barbelPresetDropBtn')
  dropBtn:setSize({ width = 212, height = 20 })
  dropBtn:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  dropBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)

  presetBtnLabel = g_ui.createWidget('Label', dropBtn)
  presetBtnLabel:setColor('#dfdfdf')
  presetBtnLabel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  presetBtnLabel:addAnchor(AnchorRight, 'parent', AnchorRight)
  presetBtnLabel:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  presetBtnLabel:setMarginLeft(4)
  presetBtnLabel:setMarginRight(4)
  presetBtnLabel:setTextAlign(AlignCenter)
  presetBtnLabel:setPhantom(true)

  local dropArrowBtn = g_ui.createWidget('QtButton', topRow)
  dropArrowBtn:setId('barbelPresetArrowBtn')
  dropArrowBtn:setSize({ width = 20, height = 20 })
  dropArrowBtn:addAnchor(AnchorLeft, 'barbelPresetDropBtn', AnchorRight)
  dropArrowBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  dropArrowBtn:setMarginLeft(-1)

  local dropArrow = g_ui.createWidget('UIWidget', dropArrowBtn)
  dropArrow:setSize({ width = 7, height = 7 })
  dropArrow:setImageSource('/images/ui/icon-arrow7x7-down')
  dropArrow:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
  dropArrow:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  dropArrow:setPhantom(true)

  local function togglePresetMenu()
    openPresetPopup(kb, dropBtn)
  end
  dropBtn.onClick = togglePresetMenu
  dropArrowBtn.onClick = togglePresetMenu

  local addBtn = g_ui.createWidget('QtButton', topRow)
  addBtn:setId('barbelPresetAddBtn')
  addBtn:setText('+')
  addBtn:setSize({ width = 22, height = 20 })
  addBtn:setTooltip('Add new hotkey preset')
  addBtn:addAnchor(AnchorLeft, 'barbelPresetArrowBtn', AnchorRight)
  addBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  addBtn:setMarginLeft(4)
  addBtn.onClick = function()
    closePopup()
    local origAdd = presets and presets:getChildById('add') or nil
    if origAdd and origAdd.onClick then pcall(origAdd.onClick) end
  end

  -- Auto-Switch dokladnie w jednej linii z przyciskiem presetow, wyrownany do prawej
  if autoSwPanel and not autoSwPanel:isDestroyed() then
    pcall(function()
      autoSwPanel:breakAnchors()
      autoSwPanel:addAnchor(AnchorRight, 'barbelKbTopRow', AnchorRight)
      autoSwPanel:addAnchor(AnchorVerticalCenter, 'barbelKbTopRow', AnchorVerticalCenter)
      autoSwPanel:setWidth(218)
      autoSwPanel:setHeight(20)
      autoSwPanel:setMarginTop(0)
      autoSwPanel:setMarginRight(0)
      autoSwPanel:raise()
    end)
  end
  if autoSw and not autoSw:isDestroyed() then
    pcall(function()
      autoSw:setHeight(16)
      autoSw:setTextOffset({ x = 18, y = -1 })
      autoSw:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    end)
  end

  -- 3. Wiersz 2: Chat Mode On / Off symetrycznie bez ramki
  if chatPanel and not chatPanel:isDestroyed() then
    hideReversedPanelBorders(chatPanel)
    pcall(function()
      chatPanel:breakAnchors()
      chatPanel:addAnchor(AnchorTop, 'barbelKbTopRow', AnchorBottom)
      chatPanel:addAnchor(AnchorLeft, 'barbelKbTopCard', AnchorLeft)
      chatPanel:addAnchor(AnchorRight, 'barbelKbTopCard', AnchorRight)
      chatPanel:setMarginTop(6)
      chatPanel:setMarginLeft(10)
      chatPanel:setMarginRight(10)
      chatPanel:setHeight(20)
    end)
    local chatTitle = g_ui.createWidget('Label', chatPanel)
    chatTitle:setId('barbelChatModeLabel')
    chatTitle:setText('Chat mode:')
    chatTitle:setColor('#909090')
    chatTitle:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    chatTitle:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    chatTitle:setMarginLeft(2)
    chatTitle:setPhantom(true)
    createdWidgets[#createdWidgets + 1] = chatTitle
    local chatMode = chatPanel:getChildById('chatMode')
    if chatMode and not chatMode:isDestroyed() then
      pcall(function()
        local gap = 56
        chatMode:breakAnchors()
        chatMode:setMarginLeft(0)
        chatMode:setMarginRight(0)
        chatMode:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        chatMode:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        chatMode:setHeight(18)
        local layout = chatMode:getLayout()
        if layout and layout.setSpacing then
          layout:setSpacing(gap)
        end
        local onBtn = chatMode:getChildById('on')
        local offBtn = chatMode:getChildById('off')
        for _, rb in ipairs({ onBtn, offBtn }) do
          if rb and not rb:isDestroyed() then
            rb:setMarginLeft(0)
            rb:setMarginRight(0)
            rb:setMarginBottom(0)
            rb:setTextOffset({ x = 18, y = -1 })
          end
        end
        local wOn = onBtn and onBtn:getWidth() or 94
        local wOff = offBtn and offBtn:getWidth() or 94
        chatMode:setWidth(wOn + gap + wOff)
      end)
    end
  end

  -- 4. Wyszukiwarka + widoczny przycisk X rowny z prawa krawedzia tabeli
  if search and not search:isDestroyed() then
    pcall(function()
      search:breakAnchors()
      search:addAnchor(AnchorTop, 'barbelKbBottomCard', AnchorTop)
      search:addAnchor(AnchorLeft, 'barbelKbBottomCard', AnchorLeft)
      search:addAnchor(AnchorRight, 'barbelKbBottomCard', AnchorRight)
      search:setMarginTop(24)
      search:setMarginLeft(10)
      search:setMarginRight(10)
      search:setHeight(20)
      local field = search:getChildById('field')
      if field and not field:isDestroyed() then
        field:setWidth(322)
      end
    end)
  end

  -- 5. Przycisk Reset na dole karty + rozciagnieta tabela
  if buttons and not buttons:isDestroyed() and tablePanel and not tablePanel:isDestroyed() then
    pcall(function()
      buttons:breakAnchors()
      buttons:addAnchor(AnchorLeft, 'barbelKbBottomCard', AnchorLeft)
      buttons:addAnchor(AnchorRight, 'barbelKbBottomCard', AnchorRight)
      buttons:addAnchor(AnchorBottom, 'barbelKbBottomCard', AnchorBottom)
      buttons:setHeight(22)
      buttons:setMarginLeft(10)
      buttons:setMarginRight(10)
      buttons:setMarginBottom(8)

      local resetBtn = buttons:getChildById('reset')
      if resetBtn and not resetBtn:isDestroyed() then
        resetBtn:setMarginTop(0)
        resetBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      end

      tablePanel:breakAnchors()
      tablePanel:addAnchor(AnchorTop, 'search', AnchorBottom)
      tablePanel:addAnchor(AnchorLeft, 'barbelKbBottomCard', AnchorLeft)
      tablePanel:addAnchor(AnchorRight, 'barbelKbBottomCard', AnchorRight)
      tablePanel:addAnchor(AnchorBottom, 'buttons', AnchorTop)
      tablePanel:setMarginTop(6)
      tablePanel:setMarginLeft(10)
      tablePanel:setMarginRight(10)
      tablePanel:setMarginBottom(6)
    end)
  end

  syncPresetLabel()
end

function M.terminate()
  closePopup()
  styled = false
  presetBtnLabel = nil
  for i = #createdWidgets, 1, -1 do
    local w = createdWidgets[i]
    if w and not w:isDestroyed() then
      w:destroy()
    end
  end
  createdWidgets = {}
end

return M
