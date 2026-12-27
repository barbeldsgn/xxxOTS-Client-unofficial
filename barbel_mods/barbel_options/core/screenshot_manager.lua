-- Zarzadca zrzutow ekranu: cross-platform OpenFolder (macOS/Win), weryfikacja PNG i lokalne detektory.

local M = {}

local DIR_NAME = 'auto_screenshots'
local VIRTUAL_DIR = '/' .. DIR_NAME

M.EVENTS = {
  { id = 7,  key = 'LevelUp',                label = 'Level Up',                 default = true },
  { id = 12, key = 'SkillUp',                label = 'Skill Up',                 default = true },
  { id = 1,  key = 'Achievement',            label = 'Achievement',              default = true },
  { id = 3,  key = 'BestiaryEntryUnlocked',  label = 'Bestiary Entry Unlocked',  default = false },
  { id = 2,  key = 'BestiaryEntryCompleted', label = 'Bestiary Entry Completed', default = false },
  { id = 11, key = 'TreasureFound',          label = 'Treasure Found',           default = false },
  { id = 17, key = 'ValuableLoot',           label = 'Valuable Loot',            default = false },
  { id = 4,  key = 'BossDefeated',           label = 'Boss Defeated',            default = false },
  { id = 5,  key = 'DeathPvE',               label = 'Death PvE',                default = true },
  { id = 6,  key = 'DeathPvP',               label = 'Death PvP',                default = false },
  { id = 9,  key = 'PlayerKill',             label = 'Player Kill',              default = false },
  { id = 8,  key = 'PlayerKillAssist',       label = 'Player Kill Assist',       default = false },
  { id = 10, key = 'PlayerAttacking',        label = 'Player Attacking',         default = false },
  { id = 13, key = 'HighestDamageDealt',     label = 'Highest Damage Dealt',     default = false },
  { id = 14, key = 'HighestHealingDone',     label = 'Highest Healing Done',     default = false },
  { id = 15, key = 'LowHealth',              label = 'Low Health',               default = false },
  { id = 16, key = 'GiftOfLifeTriggered',    label = 'Gift of Life Triggered',   default = true },
}

local eventsById = {}
local eventsByKey = {}
for i = 1, #M.EVENTS do
  eventsById[M.EVENTS[i].id] = M.EVENTS[i]
  eventsByKey[M.EVENTS[i].key] = M.EVENTS[i]
end

local installed = false
local readyAt = 0
local lastTriggerByKey = {}
local lowHpArmed = true
local pendingEvents = {}
local origNotifOnShot = nil
local origNotifOpenFolder = nil

local function isWindows()
  local osName = g_platform and g_platform.getOSName and g_platform.getOSName() or ''
  return osName:lower():find('windows', 1, true) ~= nil
end

local function ensureDir()
  if not g_resources.directoryExists(VIRTUAL_DIR) then
    g_resources.makeDir(DIR_NAME)
  end
end

function M.getNativeFolderPath()
  local base = g_resources.getWriteDir() or ''
  base = base:gsub('[/\\]+$', '')
  if isWindows() then
    return (base .. '\\' .. DIR_NAME):gsub('[/\\]+', '\\')
  end
  return (base .. '/' .. DIR_NAME):gsub('[/\\]+', '/')
end

function M.openFolder()
  ensureDir()
  local dir = M.getNativeFolderPath()
  if isWindows() then
    local ok = g_platform.openDir and g_platform.openDir(dir)
    if not ok and g_platform.spawnProcess then
      g_platform.spawnProcess('explorer.exe', { dir })
    end
  else
    if g_platform.spawnProcess then
      g_platform.spawnProcess('/usr/bin/open', { dir })
    elseif g_platform.openDir then
      g_platform.openDir(dir)
    end
  end
end

function M.getEventEnabled(key)
  local ev = eventsByKey[key]
  local def = ev and ev.default or false
  return g_settings.getBoolean(key, def)
end

function M.setEventEnabled(key, val)
  g_settings.set(key, val == true)
end

function M.isEnabled()
  return g_settings.getBoolean('enableScreenshots', false)
end

function M.setEnabled(val)
  g_settings.set('enableScreenshots', val == true)
end

function M.isMapOnly()
  return g_settings.getBoolean('onlyCaptureGameWindow', false)
end

function M.setMapOnly(val)
  g_settings.set('onlyCaptureGameWindow', val == true)
end

local function notifyUser(message)
  if modules.game_console and modules.game_console.addText then
    pcall(modules.game_console.addText, message, modules.game_console.SpeakTypesSettings, tr('Server Log'))
  end
  if modules.game_textmessage and modules.game_textmessage.displayStatusMessage then
    pcall(modules.game_textmessage.displayStatusMessage, message)
  end
end

local function sanitizeFilePart(s)
  return tostring(s or 'player'):gsub('[^%w_%-]', '_')
end

function M.takeScreenshot(reasonLabel, isManual)
  ensureDir()
  local player = g_game.isOnline() and g_game.getLocalPlayer() or nil
  local name = sanitizeFilePart(player and player:getName() or 'Client')
  local lvl = player and player:getLevel() or 0
  local tag = sanitizeFilePart(reasonLabel or (isManual and 'Manual' or 'Event'))
  local fileName = string.format('%s_L%d_%s_%s.png', name, lvl, tag, os.date('%Y%m%d_%H%M%S'))
  local virtualPath = VIRTUAL_DIR .. '/' .. fileName
  local mapOnly = M.isMapOnly() and g_game.isOnline()

  local ev = scheduleEvent(function()
    if mapOnly then
      g_app.doMapScreenshot(virtualPath)
    else
      g_app.doScreenshot(virtualPath)
    end
    local verifyEv = scheduleEvent(function()
      if g_resources.fileExists(virtualPath) then
        notifyUser(string.format('Screenshot saved: %s/%s', M.getNativeFolderPath(), fileName))
      else
        g_logger.warning('[BarbelOptions][Screenshots] Plik nie powstal po zrzucie: ' .. virtualPath)
        notifyUser('Screenshot failed to save. Check xxxots.log or toggle "Only Capture Game Window".')
      end
    end, 300)
    pendingEvents[#pendingEvents + 1] = verifyEv
  end, 50)
  pendingEvents[#pendingEvents + 1] = ev
end

local function triggerByKey(key, cooldownMs)
  if not M.isEnabled() or not M.getEventEnabled(key) then return end
  local now = g_clock.millis()
  local cd = cooldownMs or 3000
  if lastTriggerByKey[key] and (now - lastTriggerByKey[key]) < cd then
    return
  end
  lastTriggerByKey[key] = now
  M.takeScreenshot(key, false)
end

local function onServerTakeScreenshot(shotType)
  local ev = eventsById[shotType]
  if ev then
    triggerByKey(ev.key, 3000)
  end
end

local function onLevelChange(_, level, _, oldLevel)
  if g_clock.millis() < readyAt then return end
  if oldLevel and oldLevel > 0 and level and level > oldLevel then
    triggerByKey('LevelUp', 3000)
  end
end

local function onSkillChange(_, _, level, _, oldLevel)
  if g_clock.millis() < readyAt then return end
  if oldLevel and oldLevel > 0 and level and level > oldLevel then
    triggerByKey('SkillUp', 3000)
  end
end

local function onMagicLevelChange(_, level, _, oldLevel)
  if g_clock.millis() < readyAt then return end
  if oldLevel and oldLevel > 0 and level and level > oldLevel then
    triggerByKey('SkillUp', 3000)
  end
end

local function onHealthChange(_, health, maxHealth)
  if g_clock.millis() < readyAt or not maxHealth or maxHealth <= 0 then return end
  local pct = (health / maxHealth) * 100
  if pct > 35 then
    lowHpArmed = true
  elseif lowHpArmed and pct > 0 and pct <= 15 then
    lowHpArmed = false
    triggerByKey('LowHealth', 30000)
  end
end

local function onDeath()
  triggerByKey('DeathPvE', 5000)
end

local function onTextMessage(_, text)
  if g_clock.millis() < readyAt or type(text) ~= 'string' then return end
  local low = text:lower()
  if low:find('earned the achievement', 1, true) then
    triggerByKey('Achievement', 3000)
  elseif low:find('unlocked a new bestiary', 1, true) then
    triggerByKey('BestiaryEntryUnlocked', 3000)
  elseif low:find('completed the bestiary', 1, true) then
    triggerByKey('BestiaryEntryCompleted', 3000)
  elseif low:find('boss', 1, true) and low:find('defeated', 1, true) then
    triggerByKey('BossDefeated', 5000)
  end
end

function M.onGameStart()
  readyAt = g_clock.millis() + 2500
  lowHpArmed = true
  ensureDir()
end

function M.onGameEnd()
  for i = 1, #pendingEvents do
    removeEvent(pendingEvents[i])
  end
  pendingEvents = {}
end

function M.init()
  if installed then return end
  installed = true
  ensureDir()

  connect(LocalPlayer, {
    onTakeScreenshot = onServerTakeScreenshot,
    onLevelChange = onLevelChange,
    onSkillChange = onSkillChange,
    onMagicLevelChange = onMagicLevelChange,
    onHealthChange = onHealthChange,
  })
  connect(g_game, {
    onDeath = onDeath,
    onTextMessage = onTextMessage,
  })

  if modules.game_notifications then
    if type(modules.game_notifications.onScreenShot) == 'function' then
      origNotifOnShot = modules.game_notifications.onScreenShot
      modules.game_notifications.onScreenShot = function() end
    end
    if type(modules.game_notifications.OpenFolder) == 'function' then
      origNotifOpenFolder = modules.game_notifications.OpenFolder
      modules.game_notifications.OpenFolder = M.openFolder
    end
  end
end

function M.terminate()
  if not installed then return end
  installed = false
  M.onGameEnd()

  disconnect(LocalPlayer, {
    onTakeScreenshot = onServerTakeScreenshot,
    onLevelChange = onLevelChange,
    onSkillChange = onSkillChange,
    onMagicLevelChange = onMagicLevelChange,
    onHealthChange = onHealthChange,
  })
  disconnect(g_game, {
    onDeath = onDeath,
    onTextMessage = onTextMessage,
  })

  if modules.game_notifications then
    if origNotifOnShot then modules.game_notifications.onScreenShot = origNotifOnShot end
    if origNotifOpenFolder then modules.game_notifications.OpenFolder = origNotifOpenFolder end
  end
  origNotifOnShot = nil
  origNotifOpenFolder = nil
end

return M
