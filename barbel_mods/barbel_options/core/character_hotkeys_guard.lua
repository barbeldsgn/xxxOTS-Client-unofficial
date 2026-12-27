-- Ochrona hotkeyow i action barow per postac (smierc + reconnect + relog + Chat On/Off).
-- Nie tworzy automatycznie nowych presetow dla postaci bez wlasnego zestawu.

local M = {}

local installed = false
local isLoadingHotkeys = false
local syncEvent = nil
local rebindEvent = nil

local origHotkeysLoad = nil
local origRemoveFromBar = nil
local origSetupActionBar = nil
local origSwitchChat = nil

local BACKUP_DIR = '/barbel_settings/barbel_options'
local BACKUP_FILE = BACKUP_DIR .. '/actionbar_hotkeys_backup.json'

local function saveHotkeysBackup()
  local ab = modules.game_actionbar
  if not ab or not ab.ApiJson or not ab.ApiJson.getHotkeySet then return end
  local name = g_game.isOnline() and g_game.getCharacterName() or nil
  if not name or name == '' then return end

  local set = ab.ApiJson.getHotkeySet(name)
  if type(set) ~= 'table' then return end

  local payload = {
    character = name,
    timestamp = os.time(),
    chatOn = set.chatOn or {},
    chatOff = set.chatOff or {},
  }
  local okEnc, encoded = pcall(json.encode, payload, 2)
  if not okEnc or type(encoded) ~= 'string' then return end

  pcall(function()
    if not g_resources.directoryExists('/barbel_settings') then
      g_resources.makeDir('/barbel_settings')
    end
    if not g_resources.directoryExists(BACKUP_DIR) then
      g_resources.makeDir(BACKUP_DIR)
    end
    if g_resources.fileExists(BACKUP_FILE) then
      local prev = g_resources.readFileContents(BACKUP_FILE)
      if prev and #prev > 0 then
        g_resources.writeFileContents(BACKUP_FILE .. '.bak', prev)
      end
    end
    g_resources.writeFileContents(BACKUP_FILE, encoded)
  end)
end

local function buildActiveModeHotkeySet(ab)
  local map = {}
  if not ab or not ab.ApiJson or not ab.ApiJson.hasCurrentHotkeySet or not ab.ApiJson.hasCurrentHotkeySet() then
    return map
  end
  local mode = (modules.game_console and modules.game_console.isChatEnabled and modules.game_console.isChatEnabled()) and 'chatOn' or 'chatOff'
  local entries = ab.ApiJson.getHotkeyEntries and ab.ApiJson.getHotkeyEntries(mode) or nil
  if type(entries) ~= 'table' then return map end
  for _, data in pairs(entries) do
    local act = data and data.actionsetting and data.actionsetting.action
    local seq = data and data.keysequence
    if act and seq and seq ~= '' then
      map[act] = seq
    end
  end
  return map
end

local function fixPlaceholdersOnBar(n)
  local ab = modules.game_actionbar
  if not ab or not ab.actionBars or not ab.ApiJson or not ab.updateButton then return end
  if not g_game.isOnline() then return end

  local bar = ab.actionBars[n]
  if not bar or bar:isDestroyed() or not bar.tabBar then return end

  local hotkeysMap = buildActiveModeHotkeySet(ab)
  for i = 1, 50 do
    local id = n .. '.' .. i
    local widget = bar.tabBar:getChildById(id)
    if widget and not widget:isDestroyed() and not widget:getChildById('item') then
      local hasMapping = ab.ApiJson.getMapping and ab.ApiJson.getMapping(n, i) ~= nil
      local hasHotkey = hotkeysMap['TriggerActionButton_' .. id] ~= nil
      if hasMapping or hasHotkey then
        pcall(ab.updateButton, widget)
      end
    end
  end
end

local function rebindVisibleActionBars()
  local ab = modules.game_actionbar
  if not ab or not ab.actionBars or not g_game.isOnline() then return end

  if ab.clearHotkeyCache then
    pcall(ab.clearHotkeyCache)
  end

  for i = 1, #ab.actionBars do
    local bar = ab.actionBars[i]
    if bar and not bar:isDestroyed() and bar:isVisible() then
      if ab.unbindActionBarEvent then
        pcall(ab.unbindActionBarEvent, bar)
      end
      if ab.setupActionBar then
        pcall(ab.setupActionBar, i)
      end
    end
  end
end

local function findCaseInsensitive(list, target)
  if type(list) ~= 'table' or type(target) ~= 'string' or target == '' then
    return nil
  end
  local low = target:lower()
  for i = 1, #list do
    if type(list[i]) == 'string' and list[i]:lower() == low then
      return list[i]
    end
  end
  return nil
end

local function findActionBarSetName(ab, target)
  if not ab or not ab.ApiJson or type(target) ~= 'string' or target == '' then
    return nil
  end
  if ab.ApiJson.getHotkeySet and ab.ApiJson.getHotkeySet(target) then
    return target
  end
  if ab.ApiJson.getProfiles then
    local ok, profiles = pcall(ab.ApiJson.getProfiles)
    if ok and type(profiles) == 'table' then
      return findCaseInsensitive(profiles, target)
    end
  end
  return nil
end

local function syncCharacterPresets()
  if not g_game.isOnline() then return end
  if not g_settings.getBoolean('autoSwitchPreset') then
    rebindVisibleActionBars()
    return
  end

  local charName = g_game.getCharacterName()
  if type(charName) ~= 'string' or charName == '' then return end

  -- 1. Keybind (niezaleznie od ActionBar, bez tworzenia nowych presetow dla nowych postaci)
  if Keybind and type(Keybind.presets) == 'table' then
    local kbMatch = findCaseInsensitive(Keybind.presets, charName)
    if kbMatch and Keybind.currentPreset ~= kbMatch then
      if Keybind.selectPreset(kbMatch) then
        g_settings.setValue('controls-preset-current', kbMatch)
        local co = modules.client_options
        if co and co.panels and co.panels.keybindsPanel and co.panels.keybindsPanel.presets then
          pcall(function()
            co.panels.keybindsPanel.presets.list:setCurrentOption(kbMatch, true)
          end)
        end
        if co and co.updateKeybinds then
          pcall(co.updateKeybinds)
        end
      end
    end
  end

  -- 2. ActionBar (niezaleznie od wyniku Keybind.selectPreset, bez zbednego saveData gdy zestaw juz aktywny)
  local ab = modules.game_actionbar
  if ab and ab.ApiJson then
    local abMatch = findActionBarSetName(ab, charName)
    local curSetName = ab.ApiJson.getCurrentHotkeySetName and ab.ApiJson.getCurrentHotkeySetName() or nil
    if abMatch and abMatch ~= curSetName then
      if ab.selectHotkeySet then
        pcall(ab.selectHotkeySet, abMatch)
      end
    else
      -- Zestaw juz aktywny lub brak dedykowanego zestawu dla nowej postaci -> tylko czysty re-bind
      rebindVisibleActionBars()
    end
  end
end

local function onPlayerDeath()
  pcall(saveHotkeysBackup)
end

function M.onGameStart()
  if syncEvent then
    removeEvent(syncEvent)
    syncEvent = nil
  end
  -- 80ms po onGameStart: wykonuje sie po game_hotkeys, game_console i game_actionbar
  syncEvent = scheduleEvent(function()
    syncEvent = nil
    local ok, err = xpcall(syncCharacterPresets, debug.traceback)
    if not ok then
      g_logger.error('[BarbelOptions][HotkeysGuard] Blad syncCharacterPresets:\n' .. tostring(err))
    end
  end, 80)
end

function M.onGameEnd()
  if syncEvent then
    removeEvent(syncEvent)
    syncEvent = nil
  end
  if rebindEvent then
    removeEvent(rebindEvent)
    rebindEvent = nil
  end
end

function M.init()
  if installed then return end
  installed = true

  -- Hook 1: blokada kasowania hotkeyow ActionBar podczas game_hotkeys.load()
  if modules.game_hotkeys and type(modules.game_hotkeys.load) == 'function' then
    origHotkeysLoad = modules.game_hotkeys.load
    modules.game_hotkeys.load = function(...)
      isLoadingHotkeys = true
      local ok, res = xpcall(origHotkeysLoad, debug.traceback, ...)
      isLoadingHotkeys = false
      if not ok then
        g_logger.error('[BarbelOptions][HotkeysGuard] Blad game_hotkeys.load:\n' .. tostring(res))
        return nil
      end
      return res
    end
  end

  if modules.game_actionbar and type(modules.game_actionbar.removeHotkeyFromActionBar) == 'function' then
    origRemoveFromBar = modules.game_actionbar.removeHotkeyFromActionBar
    modules.game_actionbar.removeHotkeyFromActionBar = function(keyCombo)
      if isLoadingHotkeys then
        return false
      end
      return origRemoveFromBar(keyCombo)
    end
  end

  -- Hook 2: fix placeholderow w setupActionBar
  if modules.game_actionbar and type(modules.game_actionbar.setupActionBar) == 'function' then
    origSetupActionBar = modules.game_actionbar.setupActionBar
    modules.game_actionbar.setupActionBar = function(n)
      local ok, res = xpcall(origSetupActionBar, debug.traceback, n)
      if not ok then
        g_logger.error('[BarbelOptions][HotkeysGuard] Blad setupActionBar:\n' .. tostring(res))
        return nil
      end
      pcall(fixPlaceholdersOnBar, n)
      return res
    end
  end

  -- Hook 3: re-bind ActionBar po zmianie Chat On <-> Chat Off
  if modules.game_console and type(modules.game_console.switchChat) == 'function' then
    origSwitchChat = modules.game_console.switchChat
    modules.game_console.switchChat = function(enabled)
      local ok, res = xpcall(origSwitchChat, debug.traceback, enabled)
      if not ok then
        g_logger.error('[BarbelOptions][HotkeysGuard] Blad switchChat:\n' .. tostring(res))
        return nil
      end
      if g_game.isOnline() then
        if rebindEvent then removeEvent(rebindEvent) end
        rebindEvent = scheduleEvent(function()
          rebindEvent = nil
          pcall(rebindVisibleActionBars)
        end, 20)
      end
      return res
    end
  end

  connect(g_game, { onDeath = onPlayerDeath })
end

function M.terminate()
  if not installed then return end
  installed = false

  M.onGameEnd()
  disconnect(g_game, { onDeath = onPlayerDeath })

  if modules.game_hotkeys and origHotkeysLoad then
    modules.game_hotkeys.load = origHotkeysLoad
  end
  origHotkeysLoad = nil

  if modules.game_actionbar and origRemoveFromBar then
    modules.game_actionbar.removeHotkeyFromActionBar = origRemoveFromBar
  end
  origRemoveFromBar = nil

  if modules.game_actionbar and origSetupActionBar then
    modules.game_actionbar.setupActionBar = origSetupActionBar
  end
  origSetupActionBar = nil

  if modules.game_console and origSwitchChat then
    modules.game_console.switchChat = origSwitchChat
  end
  origSwitchChat = nil

  isLoadingHotkeys = false
end

return M
