-- Podkategoria Chat -> Loot Log w barbel_options (boss highlight, zrodlo cen, 5 progow gp z Color Pickerem).

local M = {}

local PRICE_SOURCES = {
  cyclopedia = 'Cyclopedia Custom Price',
  market     = 'Market (Average Price)',
  npc        = 'NPC (Lolek & God Narox)',
}

local ALL_SOURCE_IDS = { 'cyclopedia', 'market', 'npc' }

local PRICE_MODE_CHOICES = {
  { label = 'Total stack value (qty x price)', data = 'total' },
  { label = 'Per single item',                 data = 'unit' },
}

local priorityPopup = nil

local function closePriorityPopup()
  if priorityPopup and not priorityPopup:isDestroyed() then
    priorityPopup:destroy()
  end
  priorityPopup = nil
end

local function formatPrioritySummary(list)
  if type(list) ~= 'table' or #list == 0 then
    return 'None'
  end
  local names = {}
  local shortMap = { cyclopedia = 'Cyclopedia', market = 'Market', npc = 'NPC' }
  for i = 1, #list do
    local s = shortMap[list[i]]
    if s then
      names[#names + 1] = s
    end
  end
  return #names > 0 and table.concat(names, ' > ') or 'None'
end

local function openPriorityPopup(currentList, onSave)
  closePriorityPopup()

  -- Budujemy robocza liste wszystkich 3 zrodel w aktualnej kolejnosci + stan enabled
  local items = {}
  local seen = {}
  if type(currentList) == 'table' then
    for i = 1, #currentList do
      local id = currentList[i]
      if PRICE_SOURCES[id] and not seen[id] then
        seen[id] = true
        items[#items + 1] = { id = id, enabled = true }
      end
    end
  end
  for i = 1, #ALL_SOURCE_IDS do
    local id = ALL_SOURCE_IDS[i]
    if not seen[id] then
      items[#items + 1] = { id = id, enabled = false }
    end
  end

  local win = g_ui.createWidget('MainWindow', rootWidget)
  win:setId('barbelPricePriorityPopup')
  win:setText('Price Source Priority')
  win:setSize({ width = 300, height = 188 })
  win:setImageSource('/images/ui/window_new')
  win:setImageBorder(4)
  win:setImageBorderTop(18)
  win:setPaddingTop(26)
  win:setPaddingLeft(12)
  win:setPaddingRight(12)
  win:setPaddingBottom(10)
  win:setDraggable(true)
  priorityPopup = win

  local hint = g_ui.createWidget('Label', win)
  hint:setText('Higher in the list = higher priority')
  hint:setColor('#909090')
  hint:addAnchor(AnchorTop, 'parent', AnchorTop)
  hint:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  hint:addAnchor(AnchorRight, 'parent', AnchorRight)

  local listPanel = g_ui.createWidget('Panel', win)
  listPanel:addAnchor(AnchorTop, 'prev', AnchorBottom)
  listPanel:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  listPanel:addAnchor(AnchorRight, 'parent', AnchorRight)
  listPanel:setMarginTop(8)
  listPanel:setHeight(82)
  listPanel:setLayout(UIVerticalLayout.create(listPanel))

  local function rebuildRows()
    listPanel:destroyChildren()
    for idx = 1, #items do
      local i = idx
      local entry = items[i]
      local row = g_ui.createWidget('SmallReversedQtPanel', listPanel)
      row:setHeight(24)
      row:setMarginBottom(3)

      local downBtn = g_ui.createWidget('QtButton', row)
      downBtn:setId('downBtn')
      downBtn:setText('v')
      downBtn:setSize({ width = 20, height = 18 })
      downBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
      downBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      downBtn:setMarginRight(2)
      downBtn:setEnabled(i < #items)
      downBtn.onClick = function()
        if i < #items then
          items[i], items[i + 1] = items[i + 1], items[i]
          rebuildRows()
        end
      end

      local upBtn = g_ui.createWidget('QtButton', row)
      upBtn:setId('upBtn')
      upBtn:setText('^')
      upBtn:setSize({ width = 20, height = 18 })
      upBtn:addAnchor(AnchorRight, 'downBtn', AnchorLeft)
      upBtn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      upBtn:setMarginRight(3)
      upBtn:setEnabled(i > 1)
      upBtn.onClick = function()
        if i > 1 then
          items[i], items[i - 1] = items[i - 1], items[i]
          rebuildRows()
        end
      end

      local cb = g_ui.createWidget('QtCheckBox', row)
      cb:setHeight(16)
      cb:setText(PRICE_SOURCES[entry.id] or entry.id)
      cb:setColor('#dfdfdf')
      cb:setTextOffset({ x = 18, y = -1 })
      cb:setChecked(entry.enabled == true)
      cb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      cb:addAnchor(AnchorRight, 'upBtn', AnchorLeft)
      cb:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      cb:setMarginLeft(4)
      cb:setMarginRight(6)
      cb.onCheckChange = function(_, checked)
        entry.enabled = (checked == true)
      end
    end
  end

  rebuildRows()

  local cancelBtn = g_ui.createWidget('QtButton', win)
  cancelBtn:setId('cancelBtn')
  cancelBtn:setText('Cancel')
  cancelBtn:setSize({ width = 60, height = 20 })
  cancelBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
  cancelBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  cancelBtn.onClick = closePriorityPopup

  local useBtn = g_ui.createWidget('QtButton', win)
  useBtn:setId('useBtn')
  useBtn:setText('Use')
  useBtn:setSize({ width = 60, height = 20 })
  useBtn:addAnchor(AnchorRight, 'cancelBtn', AnchorLeft)
  useBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  useBtn:setMarginRight(6)
  useBtn.onClick = function()
    local result = {}
    for i = 1, #items do
      if items[i].enabled then
        result[#result + 1] = items[i].id
      end
    end
    closePriorityPopup()
    if type(onSave) == 'function' then
      onSave(result)
    end
  end

  win.onEscape = closePriorityPopup
  win:centerIn('parent')
  win:show()
  win:raise()
  win:focus()
end

local function parseGpInput(str)
  if type(str) == 'number' then
    return math.max(0, math.floor(str))
  end
  if type(str) ~= 'string' then
    return nil
  end
  local s = str:lower():gsub('[%s,_]+', '')
  if s == '' then
    return nil
  end
  local mult = 1
  if s:sub(-2) == 'kk' then
    mult = 1000000
    s = s:sub(1, -3)
  elseif s:sub(-1) == 'm' then
    mult = 1000000
    s = s:sub(1, -2)
  elseif s:sub(-1) == 'k' then
    mult = 1000
    s = s:sub(1, -2)
  end
  local num = tonumber(s)
  if not num or num < 0 then
    return nil
  end
  return math.floor(num * mult)
end

local function formatGpShort(num)
  local n = tonumber(num) or 0
  if n >= 1000000 and (n % 1000000 == 0) then
    return string.format('%dm', math.floor(n / 1000000))
  elseif n >= 1000 and (n % 1000 == 0) then
    return string.format('%dk', math.floor(n / 1000))
  end
  return tostring(math.floor(n))
end

local function formatGpTooltip(num)
  local s = tostring(math.floor(tonumber(num) or 0))
  local out = s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^%s+', '')
  return 'Minimum value: ' .. out .. ' gp (supports k / m / kk shortcuts)'
end

local function getTierByIndex(settingsMod, idx)
  local tiers = settingsMod.get().lootLog.tiers
  if type(tiers) == 'table' and type(tiers[idx]) == 'table' then
    return tiers[idx]
  end
  return { id = 't' .. idx, label = 'Tier ' .. idx, enabled = true, minValue = 0, color = '#FFFFFF' }
end

function M.register(opts, ownerId, settingsMod, defaultsMod, saveAndNotify)
  if type(opts.registerSubcategory) ~= 'function' then
    return
  end

  opts.registerSubcategory({
    id = 'chat_loot_log',
    owner = ownerId,
    categoryId = 'chat',
    label = 'Loot Log',
    order = 20,
  })

  -- 1. Loot Display & Boss Highlight
  opts.registerGroup({
    id = 'barbel_chat_loot_display',
    owner = ownerId,
    targetId = 'chat_loot_log',
    title = 'Loot Display & Boss Highlight',
    order = 10,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_bossHighlight',
    groupId = 'barbel_chat_loot_display',
    owner = ownerId,
    type = 'color_toggle',
    label = 'Highlight boss names in loot',
    tooltip = 'Highlights boss names (including custom XXXOTS bosses and Reward Chest bosses) in Loot messages.',
    order = 10,
    get = function()
      local l = settingsMod.get().lootLog
      return { enabled = l.highlightBossName == true, color = l.bossNameColor or '#FFD700' }
    end,
    set = function(val)
      local l = settingsMod.get().lootLog
      if type(val) == 'table' then
        l.highlightBossName = (val.enabled == true)
        if type(val.color) == 'string' and val.color ~= '' then
          l.bossNameColor = val.color
        end
      end
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_baseColor',
    groupId = 'barbel_chat_loot_display',
    owner = ownerId,
    type = 'color',
    label = 'Default loot text color',
    tooltip = 'Base color for loot header text and items below the lowest enabled threshold.',
    order = 20,
    get = function()
      return settingsMod.get().lootLog.baseTextColor or '#FFFFFF'
    end,
    set = function(val)
      if type(val) == 'string' and val ~= '' then
        settingsMod.get().lootLog.baseTextColor = val
        saveAndNotify()
      end
    end,
  })

  -- 2. Item Value Coloring
  opts.registerGroup({
    id = 'barbel_chat_loot_coloring',
    owner = ownerId,
    targetId = 'chat_loot_log',
    title = 'Item Value Coloring',
    order = 20,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_colorByValue',
    groupId = 'barbel_chat_loot_coloring',
    owner = ownerId,
    type = 'checkbox',
    label = 'Color loot items by value',
    tooltip = 'Colors each dropped item according to the highest matching gp threshold below.',
    order = 10,
    get = function()
      return settingsMod.get().lootLog.colorItemsByValue == true
    end,
    set = function(val)
      settingsMod.get().lootLog.colorItemsByValue = (val == true)
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_priority',
    groupId = 'barbel_chat_loot_coloring',
    owner = ownerId,
    type = 'custom',
    order = 20,
    dependsOn = { key = 'barbel_chat_loot_colorByValue', equals = true },
    get = function()
      local prio = settingsMod.get().lootLog.pricePriority
      if type(prio) == 'table' then
        return prio
      end
      return { 'cyclopedia', 'market', 'npc' }
    end,
    set = function(val)
      if type(val) == 'table' then
        settingsMod.get().lootLog.pricePriority = val
        saveAndNotify()
      end
    end,
    build = function(parent)
      local row = g_ui.createWidget('Panel', parent)
      row:setHeight(24)

      local btn = g_ui.createWidget('QtButton', row)
      btn:setId('setPrioBtn')
      btn:setText('Set Priority')
      btn:setSize({ width = 110, height = 20 })
      btn:addAnchor(AnchorRight, 'parent', AnchorRight)
      btn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      btn:setMarginRight(20)

      local lbl = g_ui.createWidget('Label', row)
      lbl:setId('prioLbl')
      lbl:setText('Price priority')
      lbl:setColor('#dfdfdf')
      lbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      lbl:addAnchor(AnchorRight, 'setPrioBtn', AnchorLeft)
      lbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      lbl:setMarginLeft(2)
      lbl:setMarginRight(8)

      local function syncLabel(list)
        lbl:setTooltip('Current order: ' .. formatPrioritySummary(list))
      end

      local cur = type(opts.getDraftValue) == 'function' and opts.getDraftValue('barbel_chat_loot_priority') or settingsMod.get().lootLog.pricePriority
      syncLabel(cur)

      btn.onClick = function()
        local latest = opts.getDraftValue('barbel_chat_loot_priority')
        openPriorityPopup(latest, function(newList)
          syncLabel(newList)
          opts.setDraft('barbel_chat_loot_priority', newList)
        end)
      end

      row._syncPrio = syncLabel
      return row
    end,
    refresh = function(row, curVal)
      if row and not row:isDestroyed() and type(row._syncPrio) == 'function' then
        row._syncPrio(curVal)
      end
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_priceMode',
    groupId = 'barbel_chat_loot_coloring',
    owner = ownerId,
    type = 'combobox',
    label = 'Valuation basis',
    tooltip = 'Evaluate stackable drops by total stack value (e.g. 25 platinum coins = 2500 gp) or per single item.',
    order = 40,
    choices = PRICE_MODE_CHOICES,
    dependsOn = { key = 'barbel_chat_loot_colorByValue', equals = true },
    get = function()
      return settingsMod.get().lootLog.priceMode or 'total'
    end,
    set = function(val)
      settingsMod.get().lootLog.priceMode = tostring(val or 'total')
      saveAndNotify()
    end,
  })

  -- 3. Value Thresholds (gp) - 5 kompaktowych wierszy custom zintegrowanych z DraftManager
  opts.registerGroup({
    id = 'barbel_chat_loot_tiers',
    owner = ownerId,
    targetId = 'chat_loot_log',
    title = 'Value Thresholds (gp)',
    order = 30,
  })

  local defaultTiers = defaultsMod and defaultsMod.DEFAULTS.lootLog.tiers or {}
  for idx = 1, #defaultTiers do
    local tierIdx = idx
    local tierDef = defaultTiers[idx]
    local optId = 'barbel_chat_loot_tier_' .. tierIdx

    opts.registerOption({
      id = optId,
      groupId = 'barbel_chat_loot_tiers',
      owner = ownerId,
      type = 'custom',
      order = tierIdx * 10,
      dependsOn = { key = 'barbel_chat_loot_colorByValue', equals = true },
      get = function()
        local t = getTierByIndex(settingsMod, tierIdx)
        return {
          enabled = t.enabled == true,
          minValue = tonumber(t.minValue) or 0,
          color = t.color or '#FFFFFF',
        }
      end,
      set = function(val)
        local t = getTierByIndex(settingsMod, tierIdx)
        if type(val) == 'table' then
          t.enabled = (val.enabled == true)
          t.minValue = math.max(0, math.floor(tonumber(val.minValue) or 0))
          if type(val.color) == 'string' and val.color ~= '' then
            t.color = val.color
          end
        end
        saveAndNotify()
      end,
      build = function(parent)
        local row = g_ui.createWidget('Panel', parent)
        row:setHeight(24)

        local cb = g_ui.createWidget('QtCheckBox', row)
        cb:setId('tierCheck')
        cb:setHeight(16)
        cb:setWidth(145)
        cb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        cb:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        cb:setMarginLeft(2)
        cb:setTextOffset({ x = 18, y = -1 })
        cb:setColor('#dfdfdf')
        cb:setText(tierDef.label or ('Tier ' .. tierIdx))

        local swatch = g_ui.createWidget('BarbelColorSwatch', row)
        swatch:setId('tierSwatch')
        swatch:addAnchor(AnchorRight, 'parent', AnchorRight)
        swatch:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        swatch:setMarginRight(20)

        local gpLbl = g_ui.createWidget('Label', row)
        gpLbl:setId('tierGpLbl')
        gpLbl:setText('gp+')
        gpLbl:setWidth(26)
        gpLbl:setColor('#909090')
        gpLbl:setPhantom(true)
        gpLbl:addAnchor(AnchorRight, 'tierSwatch', AnchorLeft)
        gpLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        gpLbl:setMarginRight(8)

        local input = g_ui.createWidget('TextQtEdit', row)
        input:setId('tierInput')
        input:setWidth(78)
        input:setHeight(22)
        input:setFocusable(true)
        input:setEditable(true)
        input:setCursorVisible(true)
        input:setMaxLength(12)
        input:addAnchor(AnchorRight, 'tierGpLbl', AnchorLeft)
        input:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
        input:setMarginRight(4)

        local syncingRow = false

        local function syncWidgets(val)
          if type(val) ~= 'table' then return end
          syncingRow = true
          local isEn = val.enabled == true
          cb:setChecked(isEn)
          input:setText(formatGpShort(val.minValue))
          input:setTooltip(formatGpTooltip(val.minValue))
          input:setEnabled(isEn)
          if type(opts.applyColorSwatch) == 'function' then
            opts.applyColorSwatch(swatch, val.color)
          else
            swatch:setBackgroundColor(val.color or '#FFFFFF')
          end
          swatch:setEnabled(isEn)
          syncingRow = false
        end

        local curVal = type(opts.getDraftValue) == 'function' and opts.getDraftValue(optId) or nil
        if type(curVal) ~= 'table' then
          local t = getTierByIndex(settingsMod, tierIdx)
          curVal = { enabled = t.enabled == true, minValue = tonumber(t.minValue) or 0, color = t.color or '#FFFFFF' }
        end
        syncWidgets(curVal)

        cb.onCheckChange = function(_, checked)
          if syncingRow then return end
          local latest = opts.getDraftValue(optId)
          local nextVal = {
            enabled = checked == true,
            minValue = type(latest) == 'table' and latest.minValue or 0,
            color = type(latest) == 'table' and latest.color or '#FFFFFF',
          }
          input:setEnabled(checked == true)
          swatch:setEnabled(checked == true)
          opts.setDraft(optId, nextVal)
        end

        input.onTextChange = function(_, text)
          if syncingRow then return end
          local parsed = parseGpInput(text)
          if not parsed then return end
          input:setTooltip(formatGpTooltip(parsed))
          local latest = opts.getDraftValue(optId)
          opts.setDraft(optId, {
            enabled = type(latest) == 'table' and (latest.enabled == true) or false,
            minValue = parsed,
            color = type(latest) == 'table' and latest.color or '#FFFFFF',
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
              enabled = type(curLatest) == 'table' and (curLatest.enabled == true) or false,
              minValue = type(curLatest) == 'table' and curLatest.minValue or 0,
              color = pickedHex,
            })
          end)
        end

        row._syncTier = syncWidgets
        return row
      end,
      refresh = function(row, curVal)
        if row and not row:isDestroyed() and type(row._syncTier) == 'function' then
          row._syncTier(curVal)
        end
      end,
    })
  end

  -- 4. Value Summary
  opts.registerGroup({
    id = 'barbel_chat_loot_summary',
    owner = ownerId,
    targetId = 'chat_loot_log',
    title = 'Value Summary',
    order = 35,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_valSummary',
    groupId = 'barbel_chat_loot_summary',
    owner = ownerId,
    type = 'color_toggle',
    label = 'Show total loot value summary',
    tooltip = 'Appends total gold value of all dropped items (e.g. [12 450 gp]) at the end of each loot line.',
    order = 10,
    get = function()
      local l = settingsMod.get().lootLog
      return { enabled = l.showValueSummary == true, color = l.valueSummaryColor or '#F5A623' }
    end,
    set = function(val)
      local l = settingsMod.get().lootLog
      if type(val) == 'table' then
        l.showValueSummary = (val.enabled == true)
        if type(val.color) == 'string' and val.color ~= '' then
          l.valueSummaryColor = val.color
        end
      end
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_valSummaryPriority',
    groupId = 'barbel_chat_loot_summary',
    owner = ownerId,
    type = 'custom',
    order = 20,
    dependsOn = { key = 'barbel_chat_loot_valSummary', field = 'enabled', equals = true },
    get = function()
      local prio = settingsMod.get().lootLog.valueSummaryPriority
      if type(prio) == 'table' then
        return prio
      end
      return { 'cyclopedia', 'market', 'npc' }
    end,
    set = function(val)
      if type(val) == 'table' then
        settingsMod.get().lootLog.valueSummaryPriority = val
        saveAndNotify()
      end
    end,
    build = function(parent)
      local row = g_ui.createWidget('Panel', parent)
      row:setHeight(24)

      local btn = g_ui.createWidget('QtButton', row)
      btn:setId('setSumPrioBtn')
      btn:setText('Set Priority')
      btn:setSize({ width = 110, height = 20 })
      btn:addAnchor(AnchorRight, 'parent', AnchorRight)
      btn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      btn:setMarginRight(20)

      local lbl = g_ui.createWidget('Label', row)
      lbl:setId('sumPrioLbl')
      lbl:setText('Price priority')
      lbl:setColor('#dfdfdf')
      lbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      lbl:addAnchor(AnchorRight, 'setSumPrioBtn', AnchorLeft)
      lbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
      lbl:setMarginLeft(2)
      lbl:setMarginRight(8)

      local function syncLabel(list)
        lbl:setTooltip('Current order: ' .. formatPrioritySummary(list))
      end

      local cur = type(opts.getDraftValue) == 'function' and opts.getDraftValue('barbel_chat_loot_valSummaryPriority') or settingsMod.get().lootLog.valueSummaryPriority
      syncLabel(cur)

      btn.onClick = function()
        local latest = opts.getDraftValue('barbel_chat_loot_valSummaryPriority')
        openPriorityPopup(latest, function(newList)
          syncLabel(newList)
          opts.setDraft('barbel_chat_loot_valSummaryPriority', newList)
        end)
      end

      row._syncSumPrio = syncLabel
      return row
    end,
    refresh = function(row, curVal)
      if row and not row:isDestroyed() and type(row._syncSumPrio) == 'function' then
        row._syncSumPrio(curVal)
      end
    end,
  })

  -- 5. Maintenance
  opts.registerGroup({
    id = 'barbel_chat_loot_maint',
    owner = ownerId,
    targetId = 'chat_loot_log',
    title = 'Maintenance',
    order = 40,
  })

  opts.registerOption({
    id = 'barbel_chat_loot_reset',
    groupId = 'barbel_chat_loot_maint',
    owner = ownerId,
    type = 'button',
    label = 'Restore default Loot Log colors and thresholds',
    buttonText = 'Reset to Defaults',
    immediate = true,
    order = 10,
    onClick = function()
      if not defaultsMod or type(opts.setDraft) ~= 'function' then return end
      local ldef = defaultsMod.DEFAULTS.lootLog
      opts.setDraft('barbel_chat_loot_bossHighlight', { enabled = ldef.highlightBossName == true, color = ldef.bossNameColor })
      opts.setDraft('barbel_chat_loot_baseColor', ldef.baseTextColor)
      opts.setDraft('barbel_chat_loot_colorByValue', ldef.colorItemsByValue == true)
      local defPrio = ldef.pricePriority or { 'cyclopedia', 'market', 'npc' }
      opts.setDraft('barbel_chat_loot_priority', { defPrio[1], defPrio[2], defPrio[3] })
      opts.setDraft('barbel_chat_loot_priceMode', ldef.priceMode)
      opts.setDraft('barbel_chat_loot_valSummary', { enabled = ldef.showValueSummary == true, color = ldef.valueSummaryColor or '#F5A623' })
      local defSumPrio = ldef.valueSummaryPriority or { 'cyclopedia', 'market', 'npc' }
      opts.setDraft('barbel_chat_loot_valSummaryPriority', { defSumPrio[1], defSumPrio[2], defSumPrio[3] })
      for i = 1, #ldef.tiers do
        local td = ldef.tiers[i]
        opts.setDraft('barbel_chat_loot_tier_' .. i, {
          enabled = td.enabled == true,
          minValue = td.minValue,
          color = td.color,
        })
      end
      if type(opts.refreshValues) == 'function' then
        opts.refreshValues()
      end
    end,
  })
end

function M.terminate()
  closePriorityPopup()
end

return M
