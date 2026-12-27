-- Podkategoria Chat -> Messages (polaczone Event Log + Server Log + Custom Tabs).
-- Kazda pozycja ma checkbox ON/OFF, wybor zakladki docelowej (Event Log / Server Log / Custom) i Color Picker.

local M = {}

local RESERVED_TABS = {
  ['local chat'] = true,
  ['server log'] = true,
  ['event log'] = true,
  ['loot'] = true,
  ['npcs'] = true,
  ['world chat'] = true,
  ['advertising'] = true,
  ['help'] = true,
}

local tabsPopup = nil
local activeCombos = {}
local customTabsSummaryRef = nil

local function closeTabsPopup()
  if tabsPopup and not tabsPopup:isDestroyed() then
    tabsPopup:destroy()
  end
  tabsPopup = nil
end

local function buildTargetChoices(settingsMod)
  local list = {
    { label = 'Event Log',  data = 'Event Log' },
    { label = 'Server Log', data = 'Server Log' },
  }
  local custom = settingsMod.get().messages.customTabs
  if type(custom) == 'table' then
    for i = 1, #custom do
      local name = custom[i]
      if type(name) == 'string' and name ~= '' then
        list[#list + 1] = { label = name, data = name }
      end
    end
  end
  return list
end

local function formatCustomTabsSummary(settingsMod)
  local custom = settingsMod.get().messages.customTabs
  if type(custom) ~= 'table' or #custom == 0 then
    return 'Custom tabs: None'
  end
  return 'Custom tabs: ' .. table.concat(custom, ', ')
end

local function refreshAllCombos(settingsMod, opts)
  if customTabsSummaryRef and not customTabsSummaryRef:isDestroyed() then
    customTabsSummaryRef:setText(formatCustomTabsSummary(settingsMod))
  end
  local choices = buildTargetChoices(settingsMod)
  for i = #activeCombos, 1, -1 do
    local entry = activeCombos[i]
    if not entry.combo or entry.combo:isDestroyed() then
      table.remove(activeCombos, i)
    else
      local curVal = type(opts.getDraftValue) == 'function' and opts.getDraftValue(entry.optId) or nil
      local curTarget = (type(curVal) == 'table' and curVal.target) or entry.defaultTarget
      entry.setSyncing(true)
      entry.combo:clearOptions()
      for c = 1, #choices do
        entry.combo:addOption(choices[c].label, choices[c].data)
      end
      entry.combo:setCurrentOptionByData(curTarget, true)
      entry.setSyncing(false)
    end
  end
end

local function rewriteRulesTarget(settingsMod, opts, rulesMod, oldName, newName)
  local lowOld = oldName:lower()
  local rules = settingsMod.get().messages.rules
  if type(rules) == 'table' then
    for ruleId, r in pairs(rules) do
      if type(r) == 'table' and type(r.target) == 'string' and r.target:lower() == lowOld then
        r.target = newName
      end
    end
  end

  if type(opts.getDraftValue) == 'function' and type(opts.setDraft) == 'function' then
    local allGroups = { rulesMod.EVENT_GROUPS, rulesMod.SERVER_GROUPS }
    for gList = 1, #allGroups do
      local groups = allGroups[gList]
      local fallbackTarget = (gList == 1) and 'Event Log' or 'Server Log'
      for g = 1, #groups do
        local items = groups[g].items
        for i = 1, #items do
          local optId = 'barbel_chat_msg_rule_' .. items[i].id
          local cur = opts.getDraftValue(optId)
          if type(cur) == 'table' and type(cur.target) == 'string' and cur.target:lower() == lowOld then
            opts.setDraft(optId, {
              enabled = cur.enabled == true,
              screen = cur.screen ~= false,
              target = newName or fallbackTarget,
              color = cur.color or '#FFFFFF',
            })
          end
        end
      end
    end
  end
end

local function openManageTabsPopup(settingsMod, opts, rulesMod, saveAndNotify)
  closeTabsPopup()

  local win = g_ui.createWidget('MainWindow', rootWidget)
  win:setId('barbelCustomTabsPopup')
  win:setText('Custom Chat Tabs')
  win:setSize({ width = 320, height = 270 })
  win:setImageSource('/images/ui/window_new')
  win:setImageBorder(4)
  win:setImageBorderTop(18)
  win:setPaddingTop(26)
  win:setPaddingLeft(12)
  win:setPaddingRight(12)
  win:setPaddingBottom(10)
  win:setDraggable(true)
  tabsPopup = win

  local hint = g_ui.createWidget('Label', win)
  hint:setId('tabsHint')
  hint:setText('Create custom tabs to route any message category into:')
  hint:setColor('#909090')
  hint:addAnchor(AnchorTop, 'parent', AnchorTop)
  hint:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  hint:addAnchor(AnchorRight, 'parent', AnchorRight)

  local listFrame = g_ui.createWidget('UIWidget', win)
  listFrame:setId('listFrame')
  listFrame:setImageSource('/images/ui/2pixel_up_frame_borderimage_dark')
  listFrame:setImageBorder(3)
  listFrame:setPadding(4)
  listFrame:addAnchor(AnchorTop, 'tabsHint', AnchorBottom)
  listFrame:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  listFrame:addAnchor(AnchorRight, 'parent', AnchorRight)
  listFrame:setMarginTop(6)
  listFrame:setHeight(112)

  local listArea = g_ui.createWidget('ScrollablePanel', listFrame)
  listArea:setId('customTabsList')
  listArea:setClipping(true)
  listArea:addAnchor(AnchorTop, 'parent', AnchorTop)
  listArea:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  listArea:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  listArea:addAnchor(AnchorRight, 'parent', AnchorRight)
  listArea:setLayout(UIVerticalLayout.create(listArea))

  local nameInput = g_ui.createWidget('TextQtEdit', win)
  nameInput:setId('tabNameInput')
  nameInput:setHeight(22)
  nameInput:setMaxLength(20)
  nameInput:setFocusable(true)
  nameInput:setEditable(true)
  nameInput:setCursorVisible(true)
  nameInput:setTooltip('Enter a new or renamed tab name')
  nameInput:addAnchor(AnchorTop, 'listFrame', AnchorBottom)
  nameInput:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  nameInput:addAnchor(AnchorRight, 'parent', AnchorRight)
  nameInput:setMarginTop(8)

  local statusLbl = g_ui.createWidget('Label', win)
  statusLbl:setId('tabsStatus')
  statusLbl:setText('')
  statusLbl:setColor('#f75f5f')
  statusLbl:setHeight(14)
  statusLbl:addAnchor(AnchorTop, 'tabNameInput', AnchorBottom)
  statusLbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  statusLbl:addAnchor(AnchorRight, 'parent', AnchorRight)
  statusLbl:setMarginTop(3)

  local selectedIdx = nil

  local addBtn = g_ui.createWidget('QtButton', win)
  addBtn:setId('addTabBtn')
  addBtn:setText('Add')
  addBtn:setSize({ width = 64, height = 20 })
  addBtn:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  addBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)

  local renameBtn = g_ui.createWidget('QtButton', win)
  renameBtn:setId('renameTabBtn')
  renameBtn:setText('Rename')
  renameBtn:setSize({ width = 68, height = 20 })
  renameBtn:addAnchor(AnchorLeft, 'addTabBtn', AnchorRight)
  renameBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  renameBtn:setMarginLeft(4)

  local removeBtn = g_ui.createWidget('QtButton', win)
  removeBtn:setId('removeTabBtn')
  removeBtn:setText('Remove')
  removeBtn:setSize({ width = 68, height = 20 })
  removeBtn:addAnchor(AnchorLeft, 'renameTabBtn', AnchorRight)
  removeBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  removeBtn:setMarginLeft(4)

  local closeBtn = g_ui.createWidget('QtButton', win)
  closeBtn:setId('closeTabsBtn')
  closeBtn:setText('Close')
  closeBtn:setSize({ width = 64, height = 20 })
  closeBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
  closeBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  closeBtn.onClick = closeTabsPopup

  local function rebuildList()
    listArea:destroyChildren()
    local custom = settingsMod.get().messages.customTabs
    if type(custom) ~= 'table' then
      custom = {}
      settingsMod.get().messages.customTabs = custom
    end
    if selectedIdx and (selectedIdx < 1 or selectedIdx > #custom) then
      selectedIdx = nil
    end

    if #custom == 0 then
      local empty = g_ui.createWidget('Label', listArea)
      empty:setText('No custom tabs yet. Type a name and click Add.')
      empty:setColor('#707070')
      empty:setHeight(20)
    else
      for idx = 1, #custom do
        local i = idx
        local name = custom[i]
        local rowBtn = g_ui.createWidget('UIButton', listArea)
        rowBtn:setHeight(20)
        rowBtn:setText('  ' .. name)
        rowBtn:setTextAlign(AlignLeft)
        rowBtn:setColor(selectedIdx == i and '#FDD700' or '#dfdfdf')
        rowBtn:setBackgroundColor(selectedIdx == i and '#2e2e2e' or ((i % 2 == 0) and '#1a1a1a' or '#1d1d1d'))
        rowBtn.onClick = function()
          selectedIdx = i
          nameInput:setText(name)
          statusLbl:setText('')
          rebuildList()
        end
      end
    end

    renameBtn:setEnabled(selectedIdx ~= nil)
    removeBtn:setEnabled(selectedIdx ~= nil)
  end

  local function validateName(rawName, ignoreIdx)
    local trimmed = type(rawName) == 'string' and rawName:match('^%s*(.-)%s*$') or ''
    if trimmed == '' then
      return nil, 'Enter a tab name.'
    end
    local low = trimmed:lower()
    if RESERVED_TABS[low] then
      return nil, 'That tab name is reserved.'
    end
    local custom = settingsMod.get().messages.customTabs or {}
    for i = 1, #custom do
      if i ~= ignoreIdx and type(custom[i]) == 'string' and custom[i]:lower() == low then
        return nil, 'A custom tab with that name already exists.'
      end
    end
    return trimmed, nil
  end

  addBtn.onClick = function()
    local name, err = validateName(nameInput:getText(), nil)
    if not name then
      statusLbl:setText(err)
      return
    end
    local custom = settingsMod.get().messages.customTabs
    custom[#custom + 1] = name
    selectedIdx = #custom
    nameInput:setText('')
    statusLbl:setText('')
    saveAndNotify()
    refreshAllCombos(settingsMod, opts)
    rebuildList()
  end

  renameBtn.onClick = function()
    if not selectedIdx then return end
    local custom = settingsMod.get().messages.customTabs
    local oldName = custom[selectedIdx]
    local newName, err = validateName(nameInput:getText(), selectedIdx)
    if not newName then
      statusLbl:setText(err)
      return
    end
    if oldName == newName then return end
    custom[selectedIdx] = newName
    rewriteRulesTarget(settingsMod, opts, rulesMod, oldName, newName)
    statusLbl:setText('')
    saveAndNotify()
    refreshAllCombos(settingsMod, opts)
    if type(opts.refreshValues) == 'function' then
      opts.refreshValues()
    end
    rebuildList()
  end

  removeBtn.onClick = function()
    if not selectedIdx then return end
    local custom = settingsMod.get().messages.customTabs
    local removed = table.remove(custom, selectedIdx)
    selectedIdx = nil
    nameInput:setText('')
    statusLbl:setText('')
    if removed then
      rewriteRulesTarget(settingsMod, opts, rulesMod, removed, nil)
    end
    saveAndNotify()
    refreshAllCombos(settingsMod, opts)
    if type(opts.refreshValues) == 'function' then
      opts.refreshValues()
    end
    rebuildList()
  end

  rebuildList()
  win.onEscape = closeTabsPopup
  win:centerIn('parent')
  win:show()
  win:raise()
  win:focus()
end

local function registerRuleGroup(opts, ownerId, groupDef, groupOrder, defaultTarget, settingsMod, saveAndNotify)
  local grpId = 'barbel_chat_msg_grp_' .. groupDef.id
  opts.registerGroup({
    id = grpId,
    owner = ownerId,
    targetId = 'chat_messages_sub',
    title = groupDef.title,
    order = groupOrder,
  })

  -- Zbiorczy naglowek kolumn (Chat / Screen / Tab / Color)
  opts.registerOption({
    id = grpId .. '_colhdr',
    groupId = grpId,
    owner = ownerId,
    type = 'custom',
    order = 1,
    build = function(parent)
      local hdr = g_ui.createWidget('Panel', parent)
      hdr:setHeight(14)
      hdr:setFocusable(false)

      local colLbl = g_ui.createWidget('Label', hdr)
      colLbl:setId('hdrColor')
      colLbl:setText('Color')
      colLbl:setColor('#888888')
      colLbl:setWidth(28)
      colLbl:setTextAlign(AlignCenter)
      colLbl:addAnchor(AnchorRight, 'parent', AnchorRight)
      colLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      colLbl:setMarginRight(20)
      colLbl:setPhantom(true)

      local tabLbl = g_ui.createWidget('Label', hdr)
      tabLbl:setId('hdrTab')
      tabLbl:setText('Tab')
      tabLbl:setColor('#888888')
      tabLbl:setWidth(104)
      tabLbl:setTextAlign(AlignCenter)
      tabLbl:addAnchor(AnchorRight, 'hdrColor', AnchorLeft)
      tabLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      tabLbl:setMarginRight(6)
      tabLbl:setPhantom(true)

      local scrLbl = g_ui.createWidget('Label', hdr)
      scrLbl:setId('hdrScreen')
      scrLbl:setText('Screen')
      scrLbl:setColor('#888888')
      scrLbl:setWidth(40)
      scrLbl:setTextAlign(AlignCenter)
      scrLbl:addAnchor(AnchorRight, 'hdrTab', AnchorLeft)
      scrLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      scrLbl:setMarginRight(6)
      scrLbl:setPhantom(true)

      local chatLbl = g_ui.createWidget('Label', hdr)
      chatLbl:setText('Message (Chat)')
      chatLbl:setColor('#888888')
      chatLbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      chatLbl:addAnchor(AnchorRight, 'hdrScreen', AnchorLeft)
      chatLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      chatLbl:setMarginLeft(2)
      chatLbl:setPhantom(true)

      return hdr
    end,
  })

  for i = 1, #groupDef.items do
    local item = groupDef.items[i]
    local ruleId = item.id
    local optId = 'barbel_chat_msg_rule_' .. ruleId

    opts.registerOption({
      id = optId,
      groupId = grpId,
      owner = ownerId,
      type = 'custom',
      order = i * 10 + 10,
      get = function()
        local r = settingsMod.get().messages.rules[ruleId]
        return {
          enabled = (r == nil) or (r.enabled == true),
          screen = (r == nil) or (r.screen ~= false),
          target = (r and r.target) or defaultTarget,
          color = (r and r.color) or '#FFFFFF',
        }
      end,
      set = function(val)
        local rules = settingsMod.get().messages.rules
        local cur = rules[ruleId] or { enabled = true, screen = true, target = defaultTarget, color = '#FFFFFF' }
        if type(val) == 'table' then
          cur.enabled = (val.enabled == true)
          cur.screen = (val.screen ~= false)
          if type(val.target) == 'string' and val.target ~= '' then
            cur.target = val.target
          end
          if type(val.color) == 'string' and val.color ~= '' then
            cur.color = val.color
          end
        end
        rules[ruleId] = cur
        saveAndNotify()
      end,
      build = function(parent)
        local row = g_ui.createWidget('Panel', parent)
        row:setHeight(24)

        local helpIcon = g_ui.createWidget('UIWidget', row)
        helpIcon:setId('helpIcon')
        helpIcon:setImageSource('/images/icons/show_gui_help_grey')
        helpIcon:setSize({ width = 12, height = 12 })
        helpIcon:addAnchor(AnchorRight, 'parent', AnchorRight)
        helpIcon:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        helpIcon:setMarginRight(2)
        if type(item.tooltip) == 'string' and item.tooltip ~= '' then
          helpIcon:setTooltip(item.tooltip)
          helpIcon:setVisible(true)
        else
          helpIcon:setVisible(false)
        end

        local swatch = g_ui.createWidget('BarbelColorSwatch', row)
        swatch:setId('ruleSwatch')
        swatch:addAnchor(AnchorRight, 'helpIcon', AnchorLeft)
        swatch:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        swatch:setMarginRight(6)

        local combo = g_ui.createWidget('QtComboBox', row)
        combo:setId('ruleTarget')
        combo:setWidth(104)
        combo:setMouseScroll(false)
        combo:addAnchor(AnchorRight, 'ruleSwatch', AnchorLeft)
        combo:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        combo:setMarginRight(6)

        local screenCb = g_ui.createWidget('QtCheckBox', row)
        screenCb:setId('ruleScreen')
        screenCb:setSize({ width = 16, height = 16 })
        screenCb:setTooltip('Show on-screen notification in game window')
        screenCb:addAnchor(AnchorRight, 'ruleTarget', AnchorLeft)
        screenCb:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        screenCb:setMarginRight(18)

        local cb = g_ui.createWidget('QtCheckBox', row)
        cb:setId('ruleCheck')
        cb:setHeight(16)
        cb:setText(item.label or ruleId)
        cb:setColor('#dfdfdf')
        cb:setTextOffset({ x = 18, y = -1 })
        cb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        cb:addAnchor(AnchorRight, 'ruleScreen', AnchorLeft)
        cb:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        cb:setMarginLeft(2)
        cb:setMarginRight(8)

        local syncingRow = false

        local function populateCombo(selectedTarget)
          combo:clearOptions()
          local choices = buildTargetChoices(settingsMod)
          for c = 1, #choices do
            combo:addOption(choices[c].label, choices[c].data)
          end
          combo:setCurrentOptionByData(selectedTarget or defaultTarget, true)
        end

        local function syncWidgets(val)
          if type(val) ~= 'table' then return end
          syncingRow = true
          local isEn = val.enabled == true
          local isScr = val.screen ~= false
          cb:setChecked(isEn)
          screenCb:setChecked(isScr)
          screenCb:setVisible(isEn)
          populateCombo(val.target)
          combo:setVisible(isEn)
          if type(opts.applyColorSwatch) == 'function' then
            opts.applyColorSwatch(swatch, val.color)
          else
            swatch:setBackgroundColor(val.color or '#FFFFFF')
          end
          swatch:setEnabled(true)
          swatch:setVisible(isEn)
          syncingRow = false
        end

        local curVal = type(opts.getDraftValue) == 'function' and opts.getDraftValue(optId) or nil
        if type(curVal) ~= 'table' then
          local r = settingsMod.get().messages.rules[ruleId]
          curVal = {
            enabled = (r == nil) or (r.enabled == true),
            screen = (r == nil) or (r.screen ~= false),
            target = (r and r.target) or defaultTarget,
            color = (r and r.color) or '#FFFFFF',
          }
        end
        syncWidgets(curVal)

        cb.onCheckChange = function(_, checked)
          if syncingRow then return end
          local latest = opts.getDraftValue(optId)
          local isEn = (checked == true)
          screenCb:setVisible(isEn)
          combo:setVisible(isEn)
          swatch:setEnabled(true)
          swatch:setVisible(isEn)
          opts.setDraft(optId, {
            enabled = isEn,
            screen = (type(latest) == 'table' and latest.screen ~= false),
            target = (type(latest) == 'table' and latest.target) or defaultTarget,
            color = (type(latest) == 'table' and latest.color) or '#FFFFFF',
          })
        end

        screenCb.onCheckChange = function(_, checked)
          if syncingRow then return end
          local latest = opts.getDraftValue(optId)
          opts.setDraft(optId, {
            enabled = (type(latest) == 'table' and latest.enabled == true) or false,
            screen = (checked == true),
            target = (type(latest) == 'table' and latest.target) or defaultTarget,
            color = (type(latest) == 'table' and latest.color) or '#FFFFFF',
          })
        end

        combo.onOptionChange = function(self)
          if syncingRow then return end
          local curOpt = self:getCurrentOption()
          if not curOpt then return end
          local latest = opts.getDraftValue(optId)
          opts.setDraft(optId, {
            enabled = (type(latest) == 'table' and latest.enabled == true) or false,
            screen = (type(latest) == 'table' and latest.screen ~= false),
            target = tostring(curOpt.data or defaultTarget),
            color = (type(latest) == 'table' and latest.color) or '#FFFFFF',
          })
        end

        swatch.onClick = function(self)
          if type(opts.openColorPicker) ~= 'function' then return end
          local latest = opts.getDraftValue(optId)
          local curHex = (type(latest) == 'table' and latest.color) or '#FFFFFF'
          opts.openColorPicker(self, curHex, function(pickedHex)
            if type(opts.applyColorSwatch) == 'function' then
              opts.applyColorSwatch(self, pickedHex)
            end
            local curLatest = opts.getDraftValue(optId)
            opts.setDraft(optId, {
              enabled = (type(curLatest) == 'table' and curLatest.enabled == true) or false,
              screen = (type(curLatest) == 'table' and curLatest.screen ~= false),
              target = (type(curLatest) == 'table' and curLatest.target) or defaultTarget,
              color = pickedHex,
            })
          end)
        end

        activeCombos[#activeCombos + 1] = {
          optId = optId,
          combo = combo,
          defaultTarget = defaultTarget,
          setSyncing = function(v) syncingRow = v end,
        }

        row._syncRule = syncWidgets
        return row
      end,
      refresh = function(row, curVal)
        if row and not row:isDestroyed() and type(row._syncRule) == 'function' then
          row._syncRule(curVal)
        end
      end,
    })
  end
end

function M.register(opts, ownerId, settingsMod, defaultsMod, rulesMod, saveAndNotify)
  if type(opts.registerSubcategory) ~= 'function' or not rulesMod then
    return
  end

  activeCombos = {}
  customTabsSummaryRef = nil

  opts.registerSubcategory({
    id = 'chat_messages_sub',
    owner = ownerId,
    categoryId = 'chat',
    label = 'Messages',
    order = 10,
  })

  -- 1. Behavior & Custom Tabs (na samej gorze)
  opts.registerGroup({
    id = 'barbel_chat_msg_behavior',
    owner = ownerId,
    targetId = 'chat_messages_sub',
    title = 'Behavior & Custom Tabs',
    order = 10,
  })

  opts.registerOption({
    id = 'barbel_chat_msg_customTabsRow',
    groupId = 'barbel_chat_msg_behavior',
    owner = ownerId,
    type = 'custom',
    order = 10,
    build = function(parent)
      local row = g_ui.createWidget('Panel', parent)
      row:setHeight(24)

      local btn = g_ui.createWidget('QtButton', row)
      btn:setId('manageTabsBtn')
      btn:setText('Manage Tabs')
      btn:setSize({ width = 110, height = 20 })
      btn:addAnchor(AnchorRight, 'parent', AnchorRight)
      btn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      btn:setMarginRight(20)

      local lbl = g_ui.createWidget('Label', row)
      lbl:setId('customTabsLbl')
      lbl:setColor('#dfdfdf')
      lbl:setText(formatCustomTabsSummary(settingsMod))
      lbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      lbl:addAnchor(AnchorRight, 'manageTabsBtn', AnchorLeft)
      lbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      lbl:setMarginLeft(2)
      lbl:setMarginRight(8)
      customTabsSummaryRef = lbl

      btn.onClick = function()
        openManageTabsPopup(settingsMod, opts, rulesMod, saveAndNotify)
      end

      return row
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_msg_openEvOnLogin',
    groupId = 'barbel_chat_msg_behavior',
    owner = ownerId,
    type = 'checkbox',
    label = 'Open Event Log tab on login',
    tooltip = 'Automatically opens the Event Log tab on login. Always enabled when Default Read-Only tab is set to Event Log.',
    order = 20,
    forceCheckedWhen = { key = 'barbel_chat_defaultReadOnlyTab', equals = 'Event Log' },
    get = function()
      return settingsMod.get().messages.openEventLogOnLogin == true
    end,
    set = function(val)
      settingsMod.get().messages.openEventLogOnLogin = (val == true)
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_msg_suppressScreen',
    groupId = 'barbel_chat_msg_behavior',
    owner = ownerId,
    type = 'checkbox',
    label = 'Hide on-screen popups for disabled event messages',
    tooltip = 'When an event subcategory is turned off, also suppress its center/top on-screen text.',
    order = 30,
    get = function()
      return settingsMod.get().messages.suppressScreenForDisabled == true
    end,
    set = function(val)
      settingsMod.get().messages.suppressScreenForDisabled = (val == true)
      saveAndNotify()
    end,
  })

  -- 2. Karty kategorii Event Log (bez glownej matki, same podkategorie z dropdownem + kolorem)
  local nextOrder = 20
  for g = 1, #rulesMod.EVENT_GROUPS do
    registerRuleGroup(opts, ownerId, rulesMod.EVENT_GROUPS[g], nextOrder, 'Event Log', settingsMod, saveAndNotify)
    nextOrder = nextOrder + 10
  end

  -- 3. Karty kategorii Server Log
  for g = 1, #rulesMod.SERVER_GROUPS do
    registerRuleGroup(opts, ownerId, rulesMod.SERVER_GROUPS[g], nextOrder, 'Server Log', settingsMod, saveAndNotify)
    nextOrder = nextOrder + 10
  end

  -- 4. Maintenance (osobny reset dla Event Log i osobny dla Server Log)
  opts.registerGroup({
    id = 'barbel_chat_msg_maint',
    owner = ownerId,
    targetId = 'chat_messages_sub',
    title = 'Maintenance',
    order = 200,
  })

  opts.registerOption({
    id = 'barbel_chat_msg_resetEvent',
    groupId = 'barbel_chat_msg_maint',
    owner = ownerId,
    type = 'button',
    label = 'Restore Event Log filters and colors',
    buttonText = 'Restore Event Log',
    immediate = true,
    order = 10,
    onClick = function()
      if not defaultsMod or type(opts.setDraft) ~= 'function' then return end
      local defMsgs = defaultsMod.DEFAULTS.messages
      opts.setDraft('barbel_chat_msg_openEvOnLogin', defMsgs.openEventLogOnLogin == true)
      opts.setDraft('barbel_chat_msg_suppressScreen', defMsgs.suppressScreenForDisabled == true)
      for g = 1, #rulesMod.EVENT_GROUPS do
        local items = rulesMod.EVENT_GROUPS[g].items
        for i = 1, #items do
          local rid = items[i].id
          local rdef = defMsgs.rules[rid]
          if rdef then
            opts.setDraft('barbel_chat_msg_rule_' .. rid, {
              enabled = rdef.enabled == true,
              screen = rdef.screen ~= false,
              target = rdef.target,
              color = rdef.color,
            })
          end
        end
      end
      if type(opts.refreshValues) == 'function' then
        opts.refreshValues()
      end
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_msg_resetServer',
    groupId = 'barbel_chat_msg_maint',
    owner = ownerId,
    type = 'button',
    label = 'Restore Server Log filters and colors',
    buttonText = 'Restore Server Log',
    immediate = true,
    order = 20,
    onClick = function()
      if not defaultsMod or type(opts.setDraft) ~= 'function' then return end
      local defMsgs = defaultsMod.DEFAULTS.messages
      for g = 1, #rulesMod.SERVER_GROUPS do
        local items = rulesMod.SERVER_GROUPS[g].items
        for i = 1, #items do
          local rid = items[i].id
          local rdef = defMsgs.rules[rid]
          if rdef then
            opts.setDraft('barbel_chat_msg_rule_' .. rid, {
              enabled = rdef.enabled == true,
              screen = rdef.screen ~= false,
              target = rdef.target,
              color = rdef.color,
            })
          end
        end
      end
      if type(opts.refreshValues) == 'function' then
        opts.refreshValues()
      end
    end,
  })
end

function M.terminate()
  closeTabsPopup()
  activeCombos = {}
  customTabsSummaryRef = nil
end

return M
