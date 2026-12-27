-- Karta Special Conditions w Interface -> HUD (integracja z game_healthcircle.ConditionsHUD).

local M = {}

local function getConditionsApi()
  local mod = modules and modules.game_healthcircle
  local hud = (mod and mod.ConditionsHUD) or _G.ConditionsHUD
  local bar = (mod and mod.StatusIconBar) or _G.StatusIconBar
  return hud, bar
end

local function applyRowIcon(widget, condition)
  if not widget or not widget.icon then return end
  if condition.path then
    local path = condition.path
    if path:sub(1, 1) ~= '/' then
      path = '/game_healthcircle/' .. path
    end
    widget.icon:setImageSource(path)
  else
    widget.icon:setImageSource('/images/game/states/player-state-flags')
    local clipIndex = condition.clip or 1
    local clipX = (clipIndex - 1) * 9
    widget.icon:setImageClip(clipX .. ' 0 9 9')
  end
end

local function buildSpecialConditionsWidget(parent)
  local container = g_ui.createWidget('UIWidget', parent)
  container:setId('barbelSpecialConditionsContainer')
  container:setHeight(138)
  container:setFocusable(false)

  local ConditionsHUD, StatusIconBar = getConditionsApi()
  if not ConditionsHUD or type(ConditionsHUD.getOrderedConditions) ~= 'function' then
    container:setHeight(24)
    local msg = g_ui.createWidget('Label', container)
    msg:setText('Special Conditions module is not available.')
    msg:setColor('#909090')
    msg:setFont('verdana-11px-antialised')
    msg:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    msg:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
    return container
  end

  -- Naglowek z przelacznikami master: Show in HUD / Show in Bar
  local header = g_ui.createWidget('UIWidget', container)
  header:setId('specialCondHeader')
  header:setHeight(20)
  header:setFocusable(false)
  header:addAnchor(AnchorTop, 'parent', AnchorTop)
  header:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  header:addAnchor(AnchorRight, 'parent', AnchorRight)

  local titleLbl = g_ui.createWidget('Label', header)
  titleLbl:setId('specialConditionLabel')
  titleLbl:setText(tr('Condition'))
  titleLbl:setFont('Verdana Bold-11px')
  titleLbl:setColor('#dfdfdf')
  titleLbl:setTextAutoResize(true)
  titleLbl:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  titleLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  titleLbl:setMarginLeft(4)

  local hudMaster = g_ui.createWidget('CheckBox', header)
  hudMaster:setId('hudMasterCheckBox')
  hudMaster:setSize({ width = 12, height = 12 })
  hudMaster:setImageSource('/images/ui/checkbox')
  hudMaster:setImageClip('0 0 12 12')
  hudMaster:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  hudMaster:addAnchor(AnchorRight, 'parent', AnchorRight)
  hudMaster:setMarginRight(138)

  local hudLbl = g_ui.createWidget('Label', header)
  hudLbl:setId('showInHudLabel')
  hudLbl:setText(tr('Show in HUD'))
  hudLbl:setFont('verdana-11px-antialised')
  hudLbl:setColor('#dfdfdf')
  hudLbl:setTextAutoResize(true)
  hudLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  hudLbl:addAnchor(AnchorRight, 'hudMasterCheckBox', AnchorLeft)
  hudLbl:setMarginRight(6)

  local barMaster = g_ui.createWidget('CheckBox', header)
  barMaster:setId('barMasterCheckBox')
  barMaster:setSize({ width = 12, height = 12 })
  barMaster:setImageSource('/images/ui/checkbox')
  barMaster:setImageClip('0 0 12 12')
  barMaster:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  barMaster:addAnchor(AnchorRight, 'parent', AnchorRight)
  barMaster:setMarginRight(34)

  local barLbl = g_ui.createWidget('Label', header)
  barLbl:setId('showInBarLabel')
  barLbl:setText(tr('Show in Bar'))
  barLbl:setFont('verdana-11px-antialised')
  barLbl:setColor('#dfdfdf')
  barLbl:setTextAutoResize(true)
  barLbl:addAnchor(AnchorVerticalCenter, 'parent', AnchorVerticalCenter)
  barLbl:addAnchor(AnchorRight, 'barMasterCheckBox', AnchorLeft)
  barLbl:setMarginRight(6)

  -- Przyciski przesuwania gora/dol po prawej
  local upBtn = g_ui.createWidget('UIButton', container)
  upBtn:setId('upButton')
  upBtn:setSize({ width = 20, height = 20 })
  upBtn:addAnchor(AnchorTop, 'specialCondHeader', AnchorBottom)
  upBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
  upBtn:setMarginTop(4)
  upBtn:setTooltip('Click to move the selected condition up.')
  upBtn:setImageSource('/images/ui/buttons/automap-button-moveup-up')

  local downBtn = g_ui.createWidget('UIButton', container)
  downBtn:setId('downButton')
  downBtn:setSize({ width = 20, height = 20 })
  downBtn:addAnchor(AnchorTop, 'upButton', AnchorBottom)
  downBtn:addAnchor(AnchorRight, 'parent', AnchorRight)
  downBtn:setMarginTop(5)
  downBtn:setTooltip('Click to move the selected condition down.')
  downBtn:setImageSource('/images/ui/buttons/automap-button-movedown-up')

  -- Lista warunkow + scrollbar
  local listWidget = g_ui.createWidget('TextList', container)
  listWidget:setId('conditionsList')
  listWidget:setClipping(true)
  listWidget:addAnchor(AnchorTop, 'specialCondHeader', AnchorBottom)
  listWidget:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  listWidget:addAnchor(AnchorRight, 'upButton', AnchorLeft)
  listWidget:addAnchor(AnchorBottom, 'parent', AnchorBottom)
  listWidget:setMarginTop(4)
  listWidget:setMarginRight(6)

  local scrollBar = g_ui.createWidget('VerticalScrollBar', container)
  scrollBar:setId('conditionsListScrollBar')
  scrollBar:addAnchor(AnchorTop, 'conditionsList', AnchorTop)
  scrollBar:addAnchor(AnchorRight, 'conditionsList', AnchorRight)
  scrollBar:addAnchor(AnchorBottom, 'conditionsList', AnchorBottom)
  scrollBar:setMarginTop(1)
  scrollBar:setMarginBottom(1)
  scrollBar:setMarginRight(1)
  scrollBar:setStep(16)
  scrollBar.pixelsScroll = true
  listWidget:setVerticalScrollBar(scrollBar)

  -- Podpiecie logiki ConditionsHUD
  ConditionsHUD.listWidget = listWidget
  ConditionsHUD.upButton = upBtn
  ConditionsHUD.downButton = downBtn
  ConditionsHUD.selectedWidget = nil

  local orderedConditions = ConditionsHUD.getOrderedConditions()
  for i = 1, #orderedConditions do
    local condition = orderedConditions[i]
    local row = g_ui.createWidget('SpecialConditionLabelSettings', listWidget)
    if row then
      row:setId(condition.id)
      row:setFocusable(true)
      if row.label then
        row.label:setText(condition.name or condition.id)
      end
      row:setTooltip(condition.tooltip or '')
      applyRowIcon(row, condition)

      if row.showInHudCheckBox then
        row.showInHudCheckBox:setChecked(ConditionsHUD.isConditionVisible(condition.id, 'hud'))
        row.showInHudCheckBox.onCheckChange = function(_, checked)
          ConditionsHUD.changeVisibilityInHud(condition.id, checked)
        end
      end
      if row.showInBarCheckBox then
        row.showInBarCheckBox:setChecked(ConditionsHUD.isConditionVisible(condition.id, 'bar'))
        row.showInBarCheckBox.onCheckChange = function(_, checked)
          ConditionsHUD.changeVisibilityInBar(condition.id, checked)
        end
      end

      row.onClick = function(self)
        if ConditionsHUD.listWidget and not ConditionsHUD.listWidget:isDestroyed() then
          ConditionsHUD.listWidget:focusChild(self, MouseFocusReason)
        end
      end
      row.onFocusChange = function(self, focused)
        if type(ConditionsHUD.onFocusChanged) == 'function' then
          ConditionsHUD.onFocusChanged(self, focused)
        end
      end
    end
  end

  listWidget.onChildFocusChange = function(_, focusedChild, oldFocused)
    if oldFocused and type(ConditionsHUD.onFocusChanged) == 'function' then
      ConditionsHUD.onFocusChanged(oldFocused, false)
    end
    if focusedChild and type(ConditionsHUD.onFocusChanged) == 'function' then
      ConditionsHUD.onFocusChanged(focusedChild, true)
    end
  end

  upBtn.onClick = function()
    if type(ConditionsHUD.moveSelected) == 'function' then
      ConditionsHUD.moveSelected(-1)
    end
  end
  downBtn.onClick = function()
    if type(ConditionsHUD.moveSelected) == 'function' then
      ConditionsHUD.moveSelected(1)
    end
  end

  hudMaster:setChecked(ConditionsHUD.settings and ConditionsHUD.settings.showInHud == true)
  hudMaster.onCheckChange = function(_, checked)
    if ConditionsHUD.settings then
      ConditionsHUD.settings.showInHud = checked
      if type(ConditionsHUD.saveSettings) == 'function' then
        ConditionsHUD.saveSettings()
      end
      if type(ConditionsHUD.updateRowCheckboxesState) == 'function' then
        ConditionsHUD.updateRowCheckboxesState()
      end
      if StatusIconBar and type(StatusIconBar.refreshIcons) == 'function' then
        StatusIconBar.refreshIcons()
      end
    end
  end

  barMaster:setChecked(ConditionsHUD.settings and ConditionsHUD.settings.showInBar == true)
  barMaster.onCheckChange = function(_, checked)
    if ConditionsHUD.settings then
      ConditionsHUD.settings.showInBar = checked
      if type(ConditionsHUD.saveSettings) == 'function' then
        ConditionsHUD.saveSettings()
      end
      if type(ConditionsHUD.updateRowCheckboxesState) == 'function' then
        ConditionsHUD.updateRowCheckboxesState()
      end
    end
  end

  if type(ConditionsHUD.refreshRowStyles) == 'function' then
    ConditionsHUD.refreshRowStyles()
  end

  local firstChild = listWidget:getChildByIndex(1)
  if firstChild then
    listWidget:focusChild(firstChild, ActiveFocusReason)
    ConditionsHUD.selectedWidget = firstChild
    if type(ConditionsHUD.refreshRowStyles) == 'function' then
      ConditionsHUD.refreshRowStyles()
    end
  end

  if type(ConditionsHUD.updateRowCheckboxesState) == 'function' then
    ConditionsHUD.updateRowCheckboxesState()
  end
  if type(ConditionsHUD.updateMoveButtons) == 'function' then
    ConditionsHUD.updateMoveButtons()
  end

  return container
end

function M.register(Registry)
  if not Registry then return end

  Registry.registerGroup({
    id = 'hud_special_conditions',
    owner = 'barbel_options',
    targetId = 'interface_hud',
    title = 'Special Conditions',
    order = 15,
  })

  Registry.registerOption({
    id = 'specialConditionsWidget',
    groupId = 'hud_special_conditions',
    owner = 'barbel_options',
    type = 'custom',
    order = 10,
    build = buildSpecialConditionsWidget,
  })
end

function M.terminate()
  -- Przy wyladowaniu barbel_options przywroc referencje w oryginalnym HUD.otui jesli istnieje
  local ConditionsHUD = getConditionsApi()
  if ConditionsHUD and type(ConditionsHUD.setupHudList) == 'function' then
    pcall(ConditionsHUD.setupHudList)
  end
end

return M
