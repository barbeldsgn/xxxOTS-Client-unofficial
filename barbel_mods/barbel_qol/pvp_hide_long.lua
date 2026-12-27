-- Ukrywa przycisk PvP (dlon) oraz 4 ikony trybow Expert PvP w game_inventory
-- wylacznie na swiecie XXXOTS Long (na XXXOTS ULTRA pozostaja widoczne).
-- Podsuwa przycisk Stop bezposrednio pod defense, aby nie zostawala pusta luka.

local M = {}

local EXPERT_BOX_IDS = { 'whiteDoveBox', 'whiteHandBox', 'yellowHandBox', 'redFistBox' }

local isApplied = false
local applyEvent = nil
local lateApplyEvent = nil
local savedState = nil

local origExpertMode = nil
local wrappedExpertMode = nil
local origUnjustifiedToggle = nil
local wrappedUnjustifiedToggle = nil
local origUnjustifiedOpen = nil
local wrappedUnjustifiedOpen = nil
local origUpdateDisplayedList = nil
local wrappedUpdateDisplayedList = nil
local origUpdateAvailableList = nil
local wrappedUpdateAvailableList = nil
local hookedExpertBtn = nil

local function cancelApplyEvent()
  if applyEvent then
    removeEvent(applyEvent)
    applyEvent = nil
  end
  if lateApplyEvent then
    removeEvent(lateApplyEvent)
    lateApplyEvent = nil
  end
end

local function isXxxotsLongWorld()
  if BarbelLib and type(BarbelLib.isLong) == 'function' then
    return BarbelLib.isLong()
  end

  -- Fallback, gdy modul zostal przeladowany przed zaladowaniem barbel_lib
  if not g_game or type(g_game.isOnline) ~= 'function' or not g_game.isOnline() then
    return false
  end
  if type(g_game.getWorldName) ~= 'function' then
    return false
  end
  local ok, worldName = pcall(g_game.getWorldName)
  if not ok or type(worldName) ~= 'string' or worldName == '' then
    return false
  end
  local upper = worldName:upper()
  if upper == 'XXXOTS' then
    return true
  end
  if upper:find('ULTRA', 1, true) then
    return false
  end
  return upper:find('LONG', 1, true) ~= nil
end

local function getInventoryRoot()
  local invMod = modules and modules.game_inventory
  if invMod and invMod.inventoryController and invMod.inventoryController.ui then
    local ui = invMod.inventoryController.ui
    if not ui:isDestroyed() then
      return ui
    end
  end
  local gi = modules and modules.game_interface
  if gi and type(gi.getMainRightPanel) == 'function' then
    local rightPanel = gi.getMainRightPanel()
    if rightPanel and not rightPanel:isDestroyed() then
      return rightPanel:recursiveGetChildById('maininventorypanel')
    end
  end
  return nil
end

local function getUnjustifiedWidgets()
  local upMod = modules and modules.game_unjustifiedpoints
  if not upMod then
    return nil, nil
  end
  local btn = upMod.unjustifiedPointsButton
  if btn and btn:isDestroyed() then
    btn = nil
  end
  local win = upMod.unjustifiedPointsWindow
  if win and win:isDestroyed() then
    win = nil
  end
  return btn, win
end

local function stripUnjustifiedFromMainPanelLists()
  local mp = modules and modules.game_mainpanel
  if not mp or not mp.optionPanel or mp.optionPanel:isDestroyed() then
    return
  end
  local scrollArea = mp.optionPanel:getChildById('optionControlButtonsScrollArea')
  if not scrollArea then
    return
  end

  local displayedPanel = scrollArea:getChildById('panelDisplayedButtons')
  local displayedList = displayedPanel and displayedPanel:getChildById('displayedButtonsList') or nil
  if displayedList then
    local item = displayedList:getChildById('unjustifiedPointsButton')
    if item then
      item:destroy()
    end
  end

  local availablePanel = scrollArea:getChildById('panelAvailableButtons')
  local availableList = availablePanel and availablePanel:getChildById('displayedAvailableButtonsList') or nil
  if availableList then
    local item = availableList:getChildById('unjustifiedPointsButton')
    if item then
      item:destroy()
    end
  end
end

local function refreshMainPanelButtonLists()
  local mp = modules and modules.game_mainpanel
  if not mp then
    return
  end
  if type(mp.updateDisplayedButtonsList) == 'function' then
    pcall(mp.updateDisplayedButtonsList)
  end
  if type(mp.updateAvailableButtonsList) == 'function' then
    pcall(mp.updateAvailableButtonsList)
  end
end

local function reloadMainPanel()
  if modules and modules.game_mainpanel and type(modules.game_mainpanel.reloadMainPanelSizes) == 'function' then
    modules.game_mainpanel.reloadMainPanelSizes()
  end
end

local function hidePvpOnLong()
  local ui = getInventoryRoot()
  if not ui then
    g_logger.warning('[BarbelQoL/PvPHide] Brak celu hooka: maininventorypanel w game_inventory')
    return
  end

  local onPanel = ui:getChildById('onPanel')
  local offPanel = ui:getChildById('offPanel')
  if not onPanel then
    g_logger.warning('[BarbelQoL/PvPHide] Brak panelu onPanel w game_inventory')
    return
  end

  if not savedState then
    local pvpOn = onPanel:getChildById('pvp')
    local expertOn = onPanel:getChildById('expert')
    local pvpOff = offPanel and offPanel:getChildById('pvp') or nil
    local expertOff = offPanel and offPanel:getChildById('expert') or nil
    local icons = onPanel:getChildById('icons')
    local stopBtn = onPanel:getChildById('stop')

    local boxesVisible = {}
    for i = 1, #EXPERT_BOX_IDS do
      local id = EXPERT_BOX_IDS[i]
      local box = onPanel:getChildById(id)
      boxesVisible[id] = box and box:isVisible() or false
    end

    local upBtn = getUnjustifiedWidgets()
    savedState = {
      pvpOnVisible = pvpOn and pvpOn:isVisible() or true,
      expertOnVisible = expertOn and expertOn:isVisible() or true,
      pvpOffVisible = pvpOff and pvpOff:isVisible() or true,
      expertOffVisible = expertOff and expertOff:isVisible() or true,
      unjustifiedBtnVisible = upBtn and upBtn:isVisible() or true,
      boxesVisible = boxesVisible,
      stopMarginTop = stopBtn and stopBtn:getMarginTop() or 0,
      iconsHeight = icons and icons:getHeight() or 18,
    }
  end

  local pvpOn = onPanel:getChildById('pvp')
  if pvpOn then
    pvpOn:hide()
  end

  local expertOn = onPanel:getChildById('expert')
  if expertOn then
    expertOn:hide()
  end

  for i = 1, #EXPERT_BOX_IDS do
    local box = onPanel:getChildById(EXPERT_BOX_IDS[i])
    if box then
      box:hide()
    end
  end

  if offPanel then
    local pvpOff = offPanel:getChildById('pvp')
    if pvpOff then
      pvpOff:hide()
    end
    local expertOff = offPanel:getChildById('expert')
    if expertOff then
      expertOff:hide()
    end
  end

  -- Pasek icons ma oryginalnie anchors.top: stop.top; odpinamy go zanim podniesiemy Stop
  local icons = onPanel:getChildById('icons')
  if icons then
    icons:removeAnchor(AnchorTop)
    icons:setHeight(savedState.iconsHeight > 0 and savedState.iconsHeight or 18)
  end

  local stopBtn = onPanel:getChildById('stop')
  local defenseBtn = onPanel:getChildById('defense')
  if stopBtn and defenseBtn then
    stopBtn:removeAnchor(AnchorBottom)
    stopBtn:addAnchor(AnchorTop, 'defense', AnchorBottom)
    stopBtn:setMarginTop(6)
  end

  local upBtn, upWin = getUnjustifiedWidgets()
  if upWin then
    if upWin:isVisible() then
      upWin:close()
    end
    upWin:hide()
  end
  if upBtn then
    upBtn:setOn(false)
    upBtn:hide()
  end

  isApplied = true
  stripUnjustifiedFromMainPanelLists()
  reloadMainPanel()
end

local function restorePvpLayout()
  if not isApplied and not savedState then
    return
  end

  local ui = getInventoryRoot()
  if ui then
    local onPanel = ui:getChildById('onPanel')
    local offPanel = ui:getChildById('offPanel')

    if onPanel then
      local stopBtn = onPanel:getChildById('stop')
      if stopBtn then
        stopBtn:removeAnchor(AnchorTop)
        stopBtn:setMarginTop(savedState and savedState.stopMarginTop or 0)
        stopBtn:addAnchor(AnchorBottom, 'parent', AnchorBottom)
      end

      local icons = onPanel:getChildById('icons')
      if icons and stopBtn then
        icons:addAnchor(AnchorTop, 'stop', AnchorTop)
      end

      local pvpOn = onPanel:getChildById('pvp')
      if pvpOn then
        pvpOn:setVisible(savedState and savedState.pvpOnVisible ~= false)
      end

      local expertOn = onPanel:getChildById('expert')
      if expertOn then
        expertOn:setVisible(savedState and savedState.expertOnVisible ~= false)
      end

      local fallbackShow = g_game and g_game.isOnline and g_game.isOnline() and g_game.getFeature(GamePVPMode)
      for i = 1, #EXPERT_BOX_IDS do
        local id = EXPERT_BOX_IDS[i]
        local box = onPanel:getChildById(id)
        if box then
          local visible = savedState and savedState.boxesVisible and savedState.boxesVisible[id]
          if visible == nil then
            visible = fallbackShow == true
          end
          box:setVisible(visible == true)
        end
      end
    end

    if offPanel then
      local pvpOff = offPanel:getChildById('pvp')
      if pvpOff then
        pvpOff:setVisible(savedState and savedState.pvpOffVisible ~= false)
      end
      local expertOff = offPanel:getChildById('expert')
      if expertOff then
        expertOff:setVisible(savedState and savedState.expertOffVisible ~= false)
      end
    end

    local upBtn = getUnjustifiedWidgets()
    if upBtn then
      upBtn:setVisible(savedState and savedState.unjustifiedBtnVisible ~= false)
    end

    isApplied = false
    savedState = nil
    refreshMainPanelButtonLists()
    reloadMainPanel()
    return
  end

  isApplied = false
  savedState = nil
end

local function refreshForCurrentWorld()
  if isXxxotsLongWorld() then
    hidePvpOnLong()
  else
    restorePvpLayout()
  end
end

local function onExpertCheckChange()
  if not isApplied or not isXxxotsLongWorld() then
    return
  end
  local ok, err = xpcall(hidePvpOnLong, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL/PvPHide] Blad w onExpertCheckChange:\n' .. tostring(err))
  end
end

local function attachExpertButtonHook()
  if hookedExpertBtn then
    return
  end
  local ui = getInventoryRoot()
  local onPanel = ui and ui:getChildById('onPanel') or nil
  local expertBtn = onPanel and onPanel:getChildById('expert') or nil
  if expertBtn and not expertBtn:isDestroyed() then
    connect(expertBtn, { onCheckChange = onExpertCheckChange })
    hookedExpertBtn = expertBtn
  end
end

local function detachExpertButtonHook()
  if hookedExpertBtn then
    if not hookedExpertBtn:isDestroyed() then
      disconnect(hookedExpertBtn, { onCheckChange = onExpertCheckChange })
    end
    hookedExpertBtn = nil
  end
end

function M.init()
  local invMod = modules and modules.game_inventory
  if not invMod then
    g_logger.warning('[BarbelQoL/PvPHide] Brak celu hooka: modules.game_inventory')
    return
  end

  attachExpertButtonHook()

  if type(invMod.expertMode) == 'function' then
    origExpertMode = invMod.expertMode
    wrappedExpertMode = function(self, checked)
      if isApplied and isXxxotsLongWorld() then
        local ok, err = xpcall(function()
          hidePvpOnLong()
        end, debug.traceback)
        if not ok then
          g_logger.error('[BarbelQoL/PvPHide] Blad w expertMode:\n' .. tostring(err))
          return origExpertMode(self, checked)
        end
        return
      end
      return origExpertMode(self, checked)
    end
    invMod.expertMode = wrappedExpertMode
  end

  local upMod = modules and modules.game_unjustifiedpoints
  if upMod and type(upMod.toggle) == 'function' then
    origUnjustifiedToggle = upMod.toggle
    wrappedUnjustifiedToggle = function(...)
      if isApplied and isXxxotsLongWorld() then
        return
      end
      return origUnjustifiedToggle(...)
    end
    upMod.toggle = wrappedUnjustifiedToggle
  end

  if upMod and type(upMod.onMiniWindowOpen) == 'function' then
    origUnjustifiedOpen = upMod.onMiniWindowOpen
    wrappedUnjustifiedOpen = function(...)
      if isApplied and isXxxotsLongWorld() then
        local upBtn, upWin = getUnjustifiedWidgets()
        if upWin then
          upWin:close()
          upWin:hide()
        end
        if upBtn then
          upBtn:setOn(false)
          upBtn:hide()
        end
        return
      end
      return origUnjustifiedOpen(...)
    end
    upMod.onMiniWindowOpen = wrappedUnjustifiedOpen
  end

  local mp = modules and modules.game_mainpanel
  if mp then
    if type(mp.updateDisplayedButtonsList) == 'function' then
      origUpdateDisplayedList = mp.updateDisplayedButtonsList
      wrappedUpdateDisplayedList = function(...)
        local res = origUpdateDisplayedList(...)
        if isApplied and isXxxotsLongWorld() then
          xpcall(stripUnjustifiedFromMainPanelLists, debug.traceback)
        end
        return res
      end
      mp.updateDisplayedButtonsList = wrappedUpdateDisplayedList
    end

    if type(mp.updateAvailableButtonsList) == 'function' then
      origUpdateAvailableList = mp.updateAvailableButtonsList
      wrappedUpdateAvailableList = function(...)
        local res = origUpdateAvailableList(...)
        if isApplied and isXxxotsLongWorld() then
          xpcall(stripUnjustifiedFromMainPanelLists, debug.traceback)
        end
        return res
      end
      mp.updateAvailableButtonsList = wrappedUpdateAvailableList
    end
  end
end

function M.onGameStart()
  cancelApplyEvent()
  attachExpertButtonHook()
  refreshForCurrentWorld()
  -- Powtorzenie po onGameStart z game_inventory, ktory wywoluje show() na boxach PvP
  applyEvent = scheduleEvent(function()
    applyEvent = nil
    refreshForCurrentWorld()
  end, 80)
  lateApplyEvent = scheduleEvent(function()
    lateApplyEvent = nil
    refreshForCurrentWorld()
  end, 450)
end

function M.onGameEnd()
  cancelApplyEvent()
  restorePvpLayout()
end

function M.terminate()
  cancelApplyEvent()
  detachExpertButtonHook()
  restorePvpLayout()

  local invMod = modules and modules.game_inventory
  if invMod and origExpertMode and invMod.expertMode == wrappedExpertMode then
    invMod.expertMode = origExpertMode
  end

  local upMod = modules and modules.game_unjustifiedpoints
  if upMod and origUnjustifiedToggle and upMod.toggle == wrappedUnjustifiedToggle then
    upMod.toggle = origUnjustifiedToggle
  end
  if upMod and origUnjustifiedOpen and upMod.onMiniWindowOpen == wrappedUnjustifiedOpen then
    upMod.onMiniWindowOpen = origUnjustifiedOpen
  end

  local mp = modules and modules.game_mainpanel
  if mp then
    if origUpdateDisplayedList and mp.updateDisplayedButtonsList == wrappedUpdateDisplayedList then
      mp.updateDisplayedButtonsList = origUpdateDisplayedList
    end
    if origUpdateAvailableList and mp.updateAvailableButtonsList == wrappedUpdateAvailableList then
      mp.updateAvailableButtonsList = origUpdateAvailableList
    end
  end

  origExpertMode = nil
  wrappedExpertMode = nil
  origUnjustifiedToggle = nil
  wrappedUnjustifiedToggle = nil
  origUpdateDisplayedList = nil
  wrappedUpdateDisplayedList = nil
  origUpdateAvailableList = nil
  wrappedUpdateAvailableList = nil
end

return M
