-- Sekcja Interface -> Action Bars w kartach (z fixem clearRightBar3 -> resetAction(9) i potwierdzeniami).

local M = {}

local confirmBox = nil

local function askConfirm(title, message, onYes)
  if confirmBox and not confirmBox:isDestroyed() then
    confirmBox:destroy()
    confirmBox = nil
  end
  if type(displayGeneralBox) == 'function' then
    confirmBox = displayGeneralBox(title, message, {
      { text = 'Yes', callback = function()
        if confirmBox then confirmBox:destroy(); confirmBox = nil end
        if type(onYes) == 'function' then pcall(onYes) end
      end },
      { text = 'No', callback = function()
        if confirmBox then confirmBox:destroy(); confirmBox = nil end
      end },
      anchor = AnchorHorizontalCenter,
    })
  elseif type(onYes) == 'function' then
    pcall(onYes)
  end
end

local function buildClearRow(parent, labelText, startIndex)
  local row = g_ui.createWidget('Panel', parent)
  row:setHeight(24)

  local lbl = g_ui.createWidget('Label', row)
  lbl:setText(labelText)
  lbl:setColor('#dfdfdf')
  lbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  lbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  lbl:setMarginLeft(2)

  local prevBtn = nil
  for i = 3, 1, -1 do
    local barId = startIndex + (i - 1)
    local btn = g_ui.createWidget('QtButton', row)
    btn:setText('Bar ' .. i)
    btn:setSize({ width = 56, height = 20 })
    btn:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    if not prevBtn then
      btn:addAnchor(AnchorRight, 'parent', AnchorRight)
      btn:setMarginRight(2)
    else
      btn:addAnchor(AnchorRight, prevBtn:getId(), AnchorLeft)
      btn:setMarginRight(6)
    end
    btn:setId('clearBarBtn_' .. barId)
    btn.onClick = function()
      askConfirm('Clear Action Bar', string.format('Clear all assignments from %s Bar %d?', labelText, i), function()
        if modules.game_actionbar and modules.game_actionbar.resetAction then
          modules.game_actionbar.resetAction(barId)
        end
      end)
    end
    prevBtn = btn
  end

  return row
end

function M.register(registry)
  if not registry then return end

  registry.registerSubcategory({
    id = 'interface_actionbars',
    owner = 'barbel_options',
    categoryId = 'interface',
    label = 'Action Bars',
    order = 40,
  })

  -- Karta 1: Import XXXOTS
  registry.registerGroup({
    id = 'ab_import',
    owner = 'barbel_options',
    targetId = 'interface_actionbars',
    title = 'Legacy Client Import',
    order = 10,
  })
  registry.registerOption({
    id = 'xxxImportActionBarsBtn',
    owner = 'barbel_options',
    groupId = 'ab_import',
    type = 'button',
    label = 'Import action bars and hotkeys from old client',
    buttonText = 'Import',
    immediate = true,
    order = 10,
    onClick = function()
      if modules.game_actionbar and modules.game_actionbar.XxxImport and modules.game_actionbar.XxxImport.open then
        modules.game_actionbar.XxxImport.open()
      end
    end,
  })

  -- Karta 2: Widocznosc paskow
  registry.registerGroup({
    id = 'ab_visibility',
    owner = 'barbel_options',
    targetId = 'interface_actionbars',
    title = 'Action Bars Visibility',
    order = 20,
  })
  local visOpts = {
    { subheader = 'Bottom Action Bars' },
    { id = 'allActionBar13',       label = 'Enable Bottom Action Bars (1-3)' },
    { id = 'actionBarShowBottom1', label = 'Bottom Bar 1', dependsOn = { key = 'allActionBar13', equals = true } },
    { id = 'actionBarShowBottom2', label = 'Bottom Bar 2', dependsOn = { key = 'allActionBar13', equals = true } },
    { id = 'actionBarShowBottom3', label = 'Bottom Bar 3', dependsOn = { key = 'allActionBar13', equals = true } },
    { subheader = 'Left Action Bars' },
    { id = 'allActionBar46',       label = 'Enable Left Action Bars (1-3)' },
    { id = 'actionBarShowLeft1',   label = 'Left Bar 1',   dependsOn = { key = 'allActionBar46', equals = true } },
    { id = 'actionBarShowLeft2',   label = 'Left Bar 2',   dependsOn = { key = 'allActionBar46', equals = true } },
    { id = 'actionBarShowLeft3',   label = 'Left Bar 3',   dependsOn = { key = 'allActionBar46', equals = true } },
    { subheader = 'Right Action Bars' },
    { id = 'allActionBar79',       label = 'Enable Right Action Bars (1-3)' },
    { id = 'actionBarShowRight1',  label = 'Right Bar 1',  dependsOn = { key = 'allActionBar79', equals = true } },
    { id = 'actionBarShowRight2',  label = 'Right Bar 2',  dependsOn = { key = 'allActionBar79', equals = true } },
    { id = 'actionBarShowRight3',  label = 'Right Bar 3',  dependsOn = { key = 'allActionBar79', equals = true } },
  }
  for i = 1, #visOpts do
    local o = visOpts[i]
    if o.subheader then
      registry.registerOption({
        id = 'ab_vis_sub_' .. i,
        owner = 'barbel_options',
        groupId = 'ab_visibility',
        type = 'subheader',
        label = o.subheader,
        order = i * 10,
      })
    else
      registry.registerOption({
        id = o.id,
        owner = 'barbel_options',
        groupId = 'ab_visibility',
        type = 'checkbox',
        label = o.label,
        dependsOn = o.dependsOn,
        order = i * 10,
      })
    end
  end

  -- Karta 3: Elementy przyciskow akcji
  registry.registerGroup({
    id = 'ab_display',
    owner = 'barbel_options',
    targetId = 'interface_actionbars',
    title = 'Action Button Display',
    order = 30,
  })
  local dispOpts = {
    { id = 'showAssignedHKButton', label = 'Show assigned hotkey on action button' },
    { id = 'showHKObjectsBars',    label = 'Show amount of assigned objects' },
    { id = 'showSpellParameters',  label = 'Show spell parameters' },
    { id = 'graphicalCooldown',    label = 'Show graphical cooldown' },
    { id = 'cooldownSecond',       label = 'Show cooldown in seconds' },
    { id = 'actionTooltip',        label = 'Show action button tooltip' },
  }
  for i = 1, #dispOpts do
    registry.registerOption({
      id = dispOpts[i].id,
      owner = 'barbel_options',
      groupId = 'ab_display',
      type = 'checkbox',
      label = dispOpts[i].label,
      order = i * 10,
    })
  end

  -- Karta 4: Czyszczenie paskow (naprawiony Right Bar 3 -> resetAction(9))
  registry.registerGroup({
    id = 'ab_clear',
    owner = 'barbel_options',
    targetId = 'interface_actionbars',
    title = 'Clear Action Bars',
    order = 40,
  })
  registry.registerOption({
    id = 'ab_clear_bottom',
    owner = 'barbel_options',
    groupId = 'ab_clear',
    type = 'custom',
    order = 10,
    build = function(parent) return buildClearRow(parent, 'Bottom', 1) end,
  })
  registry.registerOption({
    id = 'ab_clear_left',
    owner = 'barbel_options',
    groupId = 'ab_clear',
    type = 'custom',
    order = 20,
    build = function(parent) return buildClearRow(parent, 'Left', 4) end,
  })
  registry.registerOption({
    id = 'ab_clear_right',
    owner = 'barbel_options',
    groupId = 'ab_clear',
    type = 'custom',
    order = 30,
    build = function(parent) return buildClearRow(parent, 'Right', 7) end,
  })
  registry.registerOption({
    id = 'ab_reset_all',
    owner = 'barbel_options',
    groupId = 'ab_clear',
    type = 'button',
    label = 'Clear all 9 action bars',
    buttonText = 'Reset All Bars',
    immediate = true,
    order = 40,
    onClick = function()
      askConfirm('Reset All Action Bars', 'Are you sure you want to clear ALL 9 action bars?', function()
        if modules.game_actionbar and modules.game_actionbar.resetActionBars then
          modules.game_actionbar.resetActionBars()
        end
      end)
    end,
  })
end

function M.terminate()
  if confirmBox and not confirmBox:isDestroyed() then
    confirmBox:destroy()
  end
  confirmBox = nil
end

return M
