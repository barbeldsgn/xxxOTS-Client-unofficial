-- Dodaje do Options -> Interface -> HUD dwa przełączniki:
--   1. Ukryj pasek statusow przy ekwipunku (panel icons w game_inventory)
--   2. Ukryj pasek HP i Many przy ekwipunku (mainhealthmanapanel w game_healthinfo)
-- Ustawienia zapisywane sa jako JSON w /barbel_settings/barbel_qol/global.json (z kopia .bak).

local M = {}

local SETTINGS_DIR = '/barbel_settings/barbel_qol'
local SETTINGS_FILE = SETTINGS_DIR .. '/global.json'
local SETTINGS_BAK = SETTINGS_FILE .. '.bak'

local settings = {
  hideInventoryStatusBar = false,
  hideInventoryHpMana = false,
  hideHudStatusTooltips = false,
  showDeliveryIconOnItem = true,
  showImbuIconOnItem = true,
  lockGameChatSplitter = false,
  lockedSplitterMargin = nil,
}

local tooltipFixRef = nil
local statusRow = nil
local hpManaRow = nil
local hudTooltipRow = nil
local deliveryIconRow = nil
local imbuIconRow = nil
local lockSplitterRow = nil
local lockSplitterCheckbox = nil
local applyEvent = nil

local hookedSplitter = nil
local origSplitterCanUpdate = nil
local wrappedSplitterCanUpdate = nil
local splitterEventsConnected = false

local origHpManaHeight = nil
local origInvOnHeight = nil
local origInvOffHeight = nil

function M.setTooltipFix(ref)
  tooltipFixRef = ref
end

local function cancelApplyEvent()
  if applyEvent then
    removeEvent(applyEvent)
    applyEvent = nil
  end
end

local function loadSettings()
  if not g_resources or not g_resources.fileExists(SETTINGS_FILE) then
    return
  end
  local okRead, content = pcall(g_resources.readFileContents, SETTINGS_FILE)
  if not okRead or type(content) ~= 'string' or content == '' then
    return
  end
  local okDecode, data = pcall(json.decode, content)
  if okDecode and type(data) == 'table' then
    settings.hideInventoryStatusBar = (data.hideInventoryStatusBar == true)
    settings.hideInventoryHpMana = (data.hideInventoryHpMana == true)
    settings.hideHudStatusTooltips = (data.hideHudStatusTooltips == true)
    settings.showDeliveryIconOnItem = (data.showDeliveryIconOnItem ~= false)
    settings.showImbuIconOnItem = (data.showImbuIconOnItem ~= false)
    settings.lockGameChatSplitter = (data.lockGameChatSplitter == true)
    if type(data.lockedSplitterMargin) == 'number' then
      settings.lockedSplitterMargin = data.lockedSplitterMargin
    else
      settings.lockedSplitterMargin = nil
    end
  end
end

local function saveSettings()
  if not g_resources then
    return nil, 'brak g_resources'
  end
  pcall(g_resources.makeDir, '/barbel_settings')
  pcall(g_resources.makeDir, SETTINGS_DIR)

  if g_resources.fileExists(SETTINGS_FILE) then
    local okPrev, prev = pcall(g_resources.readFileContents, SETTINGS_FILE)
    if okPrev and type(prev) == 'string' and prev ~= '' then
      pcall(g_resources.writeFileContents, SETTINGS_BAK, prev)
    end
  end

  local okEnc, encoded = pcall(json.encode, settings)
  if not okEnc or type(encoded) ~= 'string' then
    g_logger.error('[BarbelQoL/InvBars] Blad serializacji JSON: ' .. tostring(encoded))
    return nil, encoded
  end

  local okWrite, err = pcall(g_resources.writeFileContents, SETTINGS_FILE, encoded)
  if not okWrite then
    g_logger.error('[BarbelQoL/InvBars] Blad zapisu ustawien: ' .. tostring(err))
    return nil, err
  end
  return true
end

local function reloadMainPanel()
  if modules and modules.game_mainpanel and type(modules.game_mainpanel.reloadMainPanelSizes) == 'function' then
    modules.game_mainpanel.reloadMainPanelSizes()
  end
end

local function getHealthManaPanel()
  local hm = modules and modules.game_healthinfo
  if hm and hm.healthManaController and hm.healthManaController.ui and not hm.healthManaController.ui:isDestroyed() then
    return hm.healthManaController.ui
  end
  local gi = modules and modules.game_interface
  if gi and type(gi.getMainRightPanel) == 'function' then
    local rp = gi.getMainRightPanel()
    if rp and not rp:isDestroyed() then
      return rp:recursiveGetChildById('mainhealthmanapanel')
    end
  end
  return nil
end

local function getInventoryPanel()
  local inv = modules and modules.game_inventory
  if inv and inv.inventoryController and inv.inventoryController.ui and not inv.inventoryController.ui:isDestroyed() then
    return inv.inventoryController.ui
  end
  local gi = modules and modules.game_interface
  if gi and type(gi.getMainRightPanel) == 'function' then
    local rp = gi.getMainRightPanel()
    if rp and not rp:isDestroyed() then
      return rp:recursiveGetChildById('maininventorypanel')
    end
  end
  return nil
end

local function applyHpManaVisibility()
  local panel = getHealthManaPanel()
  if not panel then
    return
  end

  if origHpManaHeight == nil then
    origHpManaHeight = panel.panelHeight or panel:getHeight() or 32
  end

  if settings.hideInventoryHpMana then
    panel.panelHeight = 0
    panel:setHeight(0)
    panel:hide()
  else
    panel.panelHeight = origHpManaHeight
    panel:setHeight(origHpManaHeight)
    panel:show()
  end
end

local function applyStatusBarVisibility()
  local invPanel = getInventoryPanel()
  if not invPanel then
    return
  end

  local onPanel = invPanel:getChildById('onPanel')
  local offPanel = invPanel:getChildById('offPanel')
  local iconsOn = onPanel and onPanel:getChildById('icons') or nil
  local iconsOff = offPanel and offPanel:getChildById('icons') or nil

  if origInvOnHeight == nil then
    origInvOnHeight = 162
  end
  if origInvOffHeight == nil then
    origInvOffHeight = 62
  end

  local isOn = invPanel:isOn()
  if settings.hideInventoryStatusBar then
    if iconsOn then iconsOn:hide() end
    if iconsOff then iconsOff:hide() end
    local targetH = isOn and (origInvOnHeight - 14) or (origInvOffHeight - 16)
    invPanel.panelHeight = targetH
    invPanel:setHeight(targetH)
  else
    if iconsOn then iconsOn:show() end
    if iconsOff then iconsOff:show() end
    local targetH = isOn and origInvOnHeight or origInvOffHeight
    invPanel.panelHeight = targetH
    invPanel:setHeight(targetH)
  end
end

local function syncStashContainerBadges()
  if BarbelLib then
    BarbelLib.containerBadgeOptions = {
      showDelivery = (settings.showDeliveryIconOnItem ~= false),
      showImbu = (settings.showImbuIconOnItem ~= false),
    }
    if type(BarbelLib.refreshContainerBadges) == 'function' then
      pcall(BarbelLib.refreshContainerBadges)
    end
  end
end

local function getBottomSplitter()
  local gi = modules and modules.game_interface
  if gi and type(gi.getBottomSplitter) == 'function' then
    local sp = gi.getBottomSplitter()
    if sp and not sp:isDestroyed() then
      return sp
    end
  end
  return nil
end

local function applySplitterLock()
  local sp = getBottomSplitter()
  if not sp then
    return
  end
  if settings.lockGameChatSplitter then
    if type(settings.lockedSplitterMargin) ~= 'number' then
      settings.lockedSplitterMargin = sp:getMarginBottom()
    end
    sp:setMarginBottom(settings.lockedSplitterMargin)
  end
end

local function setSplitterLockEnabled(enabled)
  local sp = getBottomSplitter()
  settings.lockGameChatSplitter = (enabled == true)
  if settings.lockGameChatSplitter and sp then
    settings.lockedSplitterMargin = sp:getMarginBottom()
  end
  if lockSplitterCheckbox and not lockSplitterCheckbox:isDestroyed() then
    if lockSplitterCheckbox:isChecked() ~= settings.lockGameChatSplitter then
      lockSplitterCheckbox:setChecked(settings.lockGameChatSplitter)
    end
  end
  saveSettings()
  applySplitterLock()
end

local function showSplitterContextMenu(mousePos)
  local menu = g_ui.createWidget('PopupMenu')
  menu:setGameMenu(true)
  if settings.lockGameChatSplitter then
    menu:addOption('Odblokuj rozmiar okna gry i czatu', function()
      setSplitterLockEnabled(false)
    end)
  else
    menu:addOption('Zablokuj rozmiar okna gry i czatu', function()
      setSplitterLockEnabled(true)
    end)
  end
  menu:display(mousePos)
end

local function onSplitterMousePress(_, mousePos, mouseButton)
  if mouseButton == MouseRightButton then
    local ok, err = xpcall(function()
      showSplitterContextMenu(mousePos)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/InvBars] Blad menu PPM splittera:\n' .. tostring(err))
    end
    return true
  end
  return false
end

local function attachSplitterHook()
  local sp = getBottomSplitter()
  if not sp or hookedSplitter == sp then
    return
  end

  hookedSplitter = sp
  origSplitterCanUpdate = sp.canUpdateMargin
  wrappedSplitterCanUpdate = function(self, newMargin)
    if settings.lockGameChatSplitter then
      if type(settings.lockedSplitterMargin) == 'number' then
        return settings.lockedSplitterMargin
      end
      return self:getMarginBottom()
    end
    if type(origSplitterCanUpdate) == 'function' then
      return origSplitterCanUpdate(self, newMargin)
    end
    return newMargin
  end
  sp.canUpdateMargin = wrappedSplitterCanUpdate

  connect(sp, { onMousePress = onSplitterMousePress })
  splitterEventsConnected = true
end

local function detachSplitterHook()
  if hookedSplitter and not hookedSplitter:isDestroyed() then
    if hookedSplitter.canUpdateMargin == wrappedSplitterCanUpdate then
      hookedSplitter.canUpdateMargin = origSplitterCanUpdate
    end
    if splitterEventsConnected then
      disconnect(hookedSplitter, { onMousePress = onSplitterMousePress })
    end
  end
  hookedSplitter = nil
  origSplitterCanUpdate = nil
  wrappedSplitterCanUpdate = nil
  splitterEventsConnected = false
end

local function applyAll()
  applyHpManaVisibility()
  applyStatusBarVisibility()
  applySplitterLock()
  if tooltipFixRef and type(tooltipFixRef.setHideHudStatusTooltips) == 'function' then
    tooltipFixRef.setHideHudStatusTooltips(settings.hideHudStatusTooltips)
  end
  syncStashContainerBadges()
  reloadMainPanel()
end

local function createOptionRow(parent, rowId, checkId, labelText, initialChecked, onToggle)
  local existing = parent:getChildById(rowId)
  if existing then
    existing:destroy()
  end

  local row = g_ui.createWidget('SmallReversedQtPanel', parent)
  row:setId(rowId)
  row:setHeight(22)
  row:addAnchor(AnchorLeft, 'parent', AnchorLeft)
  row:addAnchor(AnchorRight, 'parent', AnchorRight)
  row:addAnchor(AnchorTop, 'prev', AnchorBottom)
  row:setMarginTop(7)

  local cb = g_ui.createWidget('OptionCheckBox', row)
  cb:setId(checkId)
  cb:setText(labelText)
  cb:setChecked(initialChecked == true)
  cb.onCheckChange = function(_, checked)
    local ok, err = xpcall(function()
      onToggle(checked == true)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/InvBars] Blad przelacznika ' .. checkId .. ':\n' .. tostring(err))
    end
  end

  return row
end

local function attachOptionsUi()
  if _G.BarbelOptions and type(_G.BarbelOptions.registerGroup) == 'function' and type(_G.BarbelOptions.registerOption) == 'function' then
    _G.BarbelOptions.registerGroup({
      id = 'qol_hud_options',
      owner = 'barbel_qol',
      targetId = 'interface_hud',
      title = 'QoL & Panel Visibility',
      order = 25,
    })

    _G.BarbelOptions.registerOption({
      id = 'qol_sub_panel',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'subheader',
      label = 'Side Panel & HUD',
      order = 10,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelHideInventoryStatusBar',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Hide status bar in inventory panel',
      tooltip = 'Hides the status icons bar inside the inventory panel.',
      order = 20,
      get = function() return settings.hideInventoryStatusBar == true end,
      set = function(checked)
        settings.hideInventoryStatusBar = (checked == true)
        saveSettings()
        applyAll()
      end,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelHideInventoryHpMana',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Hide HP/Mana bar in inventory panel',
      tooltip = 'Hides the HP and Mana bars panel above the inventory.',
      order = 30,
      get = function() return settings.hideInventoryHpMana == true end,
      set = function(checked)
        settings.hideInventoryHpMana = (checked == true)
        saveSettings()
        applyAll()
      end,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelHideHudStatusTooltips',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Hide Special Conditions tooltips in HUD',
      tooltip = 'Disables hover tooltips on Special Conditions icons displayed on the HUD.',
      order = 40,
      get = function() return settings.hideHudStatusTooltips == true end,
      set = function(checked)
        settings.hideHudStatusTooltips = (checked == true)
        saveSettings()
        applyAll()
      end,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelLockGameChatSplitter',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Lock game window and chat splitter',
      tooltip = 'Locks the splitter between the game window and the chat console at its current height.',
      order = 50,
      get = function() return settings.lockGameChatSplitter == true end,
      set = function(checked)
        setSplitterLockEnabled(checked == true)
      end,
    })

    _G.BarbelOptions.registerOption({
      id = 'qol_sub_items',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'subheader',
      label = 'Item Badges',
      order = 60,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelShowDeliveryIconOnItem',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Show delivery icon on item',
      order = 70,
      get = function() return settings.showDeliveryIconOnItem == true end,
      set = function(checked)
        settings.showDeliveryIconOnItem = (checked == true)
        saveSettings()
        applyAll()
      end,
    })

    _G.BarbelOptions.registerOption({
      id = 'barbelShowImbuIconOnItem',
      groupId = 'qol_hud_options',
      owner = 'barbel_qol',
      type = 'checkbox',
      label = 'Show imbu icon on item',
      order = 80,
      get = function() return settings.showImbuIconOnItem == true end,
      set = function(checked)
        settings.showImbuIconOnItem = (checked == true)
        saveSettings()
        applyAll()
      end,
    })
    return
  end

  if not rootWidget or rootWidget:isDestroyed() then
    return
  end
  local hudScroll = rootWidget:recursiveGetChildById('hudScrollArea')
  if not hudScroll or hudScroll:isDestroyed() then
    g_logger.warning('[BarbelQoL/InvBars] Nie znaleziono hudScrollArea w client_options')
    return
  end

  statusRow = createOptionRow(
    hudScroll,
    'barbelHideInvStatusRow',
    'barbelHideInventoryStatusBar',
    'Ukryj pasek statusow przy ekwipunku',
    settings.hideInventoryStatusBar,
    function(checked)
      settings.hideInventoryStatusBar = checked
      saveSettings()
      applyAll()
    end
  )

  hpManaRow = createOptionRow(
    hudScroll,
    'barbelHideInvHpManaRow',
    'barbelHideInventoryHpMana',
    'Ukryj pasek HP i Many przy ekwipunku',
    settings.hideInventoryHpMana,
    function(checked)
      settings.hideInventoryHpMana = checked
      saveSettings()
      applyAll()
    end
  )

  hudTooltipRow = createOptionRow(
    hudScroll,
    'barbelHideHudStatusTooltipsRow',
    'barbelHideHudStatusTooltips',
    'Ukryj tooltipy statusow na HUD',
    settings.hideHudStatusTooltips,
    function(checked)
      settings.hideHudStatusTooltips = checked
      saveSettings()
      applyAll()
    end
  )

  deliveryIconRow = createOptionRow(
    hudScroll,
    'barbelShowDeliveryIconRow',
    'barbelShowDeliveryIconOnItem',
    'Show delivery icon on item',
    settings.showDeliveryIconOnItem,
    function(checked)
      settings.showDeliveryIconOnItem = checked
      saveSettings()
      applyAll()
    end
  )

  imbuIconRow = createOptionRow(
    hudScroll,
    'barbelShowImbuIconRow',
    'barbelShowImbuIconOnItem',
    'Show imbu icon on item',
    settings.showImbuIconOnItem,
    function(checked)
      settings.showImbuIconOnItem = checked
      saveSettings()
      applyAll()
    end
  )

  lockSplitterRow = createOptionRow(
    hudScroll,
    'barbelLockSplitterRow',
    'barbelLockGameChatSplitter',
    'Zablokuj rozmiar okna gry i czatu',
    settings.lockGameChatSplitter,
    function(checked)
      setSplitterLockEnabled(checked)
    end
  )
  lockSplitterCheckbox = lockSplitterRow and lockSplitterRow:getChildById('barbelLockGameChatSplitter') or nil
end

local function detachOptionsUi()
  if _G.BarbelOptions and type(_G.BarbelOptions.unregisterOwner) == 'function' then
    _G.BarbelOptions.unregisterOwner('barbel_qol')
  end

  if statusRow and not statusRow:isDestroyed() then
    statusRow:destroy()
  end
  statusRow = nil

  if hpManaRow and not hpManaRow:isDestroyed() then
    hpManaRow:destroy()
  end
  hpManaRow = nil

  if hudTooltipRow and not hudTooltipRow:isDestroyed() then
    hudTooltipRow:destroy()
  end
  hudTooltipRow = nil

  if deliveryIconRow and not deliveryIconRow:isDestroyed() then
    deliveryIconRow:destroy()
  end
  deliveryIconRow = nil

  if imbuIconRow and not imbuIconRow:isDestroyed() then
    imbuIconRow:destroy()
  end
  imbuIconRow = nil

  if lockSplitterRow and not lockSplitterRow:isDestroyed() then
    lockSplitterRow:destroy()
  end
  lockSplitterRow = nil
  lockSplitterCheckbox = nil
end

function M.init()
  loadSettings()
  attachOptionsUi()
  attachSplitterHook()

  if g_game and type(g_game.isOnline) == 'function' and g_game.isOnline() then
    applyAll()
  end
end

function M.onGameStart()
  cancelApplyEvent()
  attachSplitterHook()
  applyAll()
  applyEvent = scheduleEvent(function()
    applyEvent = nil
    attachSplitterHook()
    applyAll()
  end, 120)
end

function M.onGameEnd()
  cancelApplyEvent()
end

function M.terminate()
  cancelApplyEvent()
  detachOptionsUi()
  detachSplitterHook()

  -- Przywrocenie oryginalnej widocznosci przy wyladowaniu modulu
  local prevStatus = settings.hideInventoryStatusBar
  local prevHpMana = settings.hideInventoryHpMana
  local prevHudTip = settings.hideHudStatusTooltips
  local prevDeliv = settings.showDeliveryIconOnItem
  local prevImbu = settings.showImbuIconOnItem

  settings.hideInventoryStatusBar = false
  settings.hideInventoryHpMana = false
  settings.hideHudStatusTooltips = false
  settings.showDeliveryIconOnItem = true
  settings.showImbuIconOnItem = true
  applyAll()

  settings.hideInventoryStatusBar = prevStatus
  settings.hideInventoryHpMana = prevHpMana
  settings.hideHudStatusTooltips = prevHudTip
  settings.showDeliveryIconOnItem = prevDeliv
  settings.showImbuIconOnItem = prevImbu

  origHpManaHeight = nil
  origInvOnHeight = nil
  origInvOffHeight = nil
  tooltipFixRef = nil
end

return M
