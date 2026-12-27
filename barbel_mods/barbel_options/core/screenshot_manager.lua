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
local lastDeathShotAt = 0
local lastLevel = nil
local lastBaseMagicLevel = nil
local lastBaseSkills = {}
local lastHealth = nil
local lowHpArmed = true
local pendingEvents = {}
local notifHooks = {}

-- Zakres prawdziwych skilli postaci (Fist=0 .. Fishing=6); pomija crit/leech/dodge/momentum
local MAX_TRACKED_SKILL_ID = (Skill and Skill.Fishing) or 6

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

local function buildUniqueVirtualPath(name, lvl, tag)
  local stamp = os.date('%Y%m%d_%H%M%S')
  local baseName = string.format('%s_L%d_%s_%s', name, lvl, tag, stamp)
  local fileName = baseName .. '.png'
  local virtualPath = VIRTUAL_DIR .. '/' .. fileName
  local suffix = 2
  while g_resources.fileExists(virtualPath) and suffix <= 20 do
    fileName = string.format('%s_%d.png', baseName, suffix)
    virtualPath = VIRTUAL_DIR .. '/' .. fileName
    suffix = suffix + 1
  end
  return fileName, virtualPath
end

function M.takeScreenshot(reasonLabel, isManual)
  ensureDir()
  local player = g_game.isOnline() and g_game.getLocalPlayer() or nil
  local name = sanitizeFilePart(player and player:getName() or 'Client')
  local lvl = player and player:getLevel() or 0
  local tag = sanitizeFilePart(reasonLabel or (isManual and 'Manual' or 'Event'))
  local fileName, virtualPath = buildUniqueVirtualPath(name, lvl, tag)
  local mapOnly = M.isMapOnly() and g_game.isOnline()

  local ev
  ev = scheduleEvent(function()
    pendingEvents[ev] = nil
    if mapOnly then
      g_app.doMapScreenshot(virtualPath)
    else
      g_app.doScreenshot(virtualPath)
    end
    local verifyEv
    verifyEv = scheduleEvent(function()
      pendingEvents[verifyEv] = nil
      if g_resources.fileExists(virtualPath) then
        notifyUser(string.format('Screenshot saved: %s/%s', M.getNativeFolderPath(), fileName))
      else
        g_logger.warning('[BarbelOptions][Screenshots] Plik nie powstal po zrzucie: ' .. virtualPath)
        notifyUser('Screenshot failed to save. Check xxxots.log or toggle "Only Capture Game Window".')
      end
    end, 300)
    pendingEvents[verifyEv] = true
  end, 50)
  pendingEvents[ev] = true
end

local function triggerByKey(key, cooldownMs)
  if not M.isEnabled() or not M.getEventEnabled(key) then return false end
  local now = g_clock.millis()
  local cd = cooldownMs or 3000
  if lastTriggerByKey[key] and (now - lastTriggerByKey[key]) < cd then
    return false
  end
  -- Wspolna blokada dla DeathPvE i DeathPvP, aby jedna smierc nie robila 2 zrzutow
  if key == 'DeathPvE' or key == 'DeathPvP' then
    if (now - lastDeathShotAt) < 5000 then
      return false
    end
    lastDeathShotAt = now
  end
  lastTriggerByKey[key] = now
  M.takeScreenshot(key, false)
  return true
end

local function seedPlayerStats()
  lastLevel = nil
  lastBaseMagicLevel = nil
  lastBaseSkills = {}
  lastHealth = nil
  lowHpArmed = true

  if not g_game.isOnline() then return end
  local player = g_game.getLocalPlayer()
  if not player then return end

  if player.getLevel then
    local lvl = player:getLevel()
    if lvl and lvl > 0 then lastLevel = lvl end
  end
  if player.getBaseMagicLevel then
    local ml = player:getBaseMagicLevel()
    if ml and ml >= 0 then lastBaseMagicLevel = ml end
  end
  if player.getSkillBaseLevel then
    for id = 0, MAX_TRACKED_SKILL_ID do
      local sk = player:getSkillBaseLevel(id)
      if sk and sk >= 0 then lastBaseSkills[id] = sk end
    end
  end
  if player.getHealth and player.getMaxHealth then
    local hp = player:getHealth()
    local maxHp = player:getMaxHealth()
    if maxHp and maxHp > 0 then
      lastHealth = hp
      lowHpArmed = ((hp / maxHp) * 100) > 15
    end
  end
end

local function onServerTakeScreenshot(shotType)
  local ev = eventsById[shotType]
  if ev then
    local cd = (ev.key == 'LowHealth') and 30000 or ((ev.key == 'DeathPvE' or ev.key == 'DeathPvP' or ev.key == 'BossDefeated') and 5000 or 3000)
    triggerByKey(ev.key, cd)
  end
end

local function onLevelChange(_, level)
  if not level or level <= 0 then return end
  if g_clock.millis() < readyAt or lastLevel == nil then
    lastLevel = level
    return
  end
  local prev = lastLevel
  lastLevel = level
  if prev > 0 and level > prev then
    triggerByKey('LevelUp', 3000)
  end
end

local function onBaseSkillChange(_, id, baseLevel)
  if type(id) ~= 'number' or id < 0 or id > MAX_TRACKED_SKILL_ID then return end
  if not baseLevel or baseLevel < 0 then return end
  if g_clock.millis() < readyAt or lastBaseSkills[id] == nil then
    lastBaseSkills[id] = baseLevel
    return
  end
  local prev = lastBaseSkills[id]
  lastBaseSkills[id] = baseLevel
  if prev > 0 and baseLevel > prev then
    triggerByKey('SkillUp', 3000)
  end
end

local function onBaseMagicLevelChange(_, baseMagicLevel)
  if not baseMagicLevel or baseMagicLevel < 0 then return end
  if g_clock.millis() < readyAt or lastBaseMagicLevel == nil then
    lastBaseMagicLevel = baseMagicLevel
    return
  end
  local prev = lastBaseMagicLevel
  lastBaseMagicLevel = baseMagicLevel
  if prev > 0 and baseMagicLevel > prev then
    triggerByKey('SkillUp', 3000)
  end
end

local function onHealthChange(_, health, maxHealth)
  if not maxHealth or maxHealth <= 0 then return end
  local prev = lastHealth
  lastHealth = health
  if g_clock.millis() < readyAt then return end

  local pct = (health / maxHealth) * 100
  if pct > 35 then
    lowHpArmed = true
  elseif lowHpArmed and pct > 0 and pct <= 15 and (prev == nil or health < prev) then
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
  if low:find('loot of ', 1, true) == 1 then return end

  if low:find('earned the achievement', 1, true) then
    triggerByKey('Achievement', 3000)
  elseif low:find('unlocked a new bestiary', 1, true) or low:find('unlocked details for the creature', 1, true) then
    triggerByKey('BestiaryEntryUnlocked', 3000)
  elseif low:find('completed the bestiary', 1, true) then
    triggerByKey('BestiaryEntryCompleted', 3000)
  elseif low:find('you defeated the boss', 1, true) or low:find('boss has been defeated', 1, true) then
    triggerByKey('BossDefeated', 5000)
  end
end

function M.onGameStart()
  readyAt = g_clock.millis() + 2500
  lastTriggerByKey = {}
  lastDeathShotAt = 0
  seedPlayerStats()
  ensureDir()
end

function M.onGameEnd()
  for ev in pairs(pendingEvents) do
    removeEvent(ev)
  end
  pendingEvents = {}
  lastLevel = nil
  lastBaseMagicLevel = nil
  lastBaseSkills = {}
  lastHealth = nil
  lowHpArmed = true
end

local function installNotifHook(target, fnName, replacement)
  if type(target[fnName]) ~= 'function' then return end
  notifHooks[fnName] = { orig = target[fnName], wrapper = replacement }
  target[fnName] = replacement
end

local function uninstallNotifHooks(target)
  if type(target) == 'table' then
    for fnName, info in pairs(notifHooks) do
      if target[fnName] == info.wrapper then
        target[fnName] = info.orig
      end
    end
  end
  notifHooks = {}
end

function M.init()
  if installed then return end
  installed = true
  ensureDir()
  if g_game.isOnline() then
    readyAt = g_clock.millis() + 1000
    seedPlayerStats()
  end

  connect(LocalPlayer, {
    onTakeScreenshot = onServerTakeScreenshot,
    onLevelChange = onLevelChange,
    onBaseSkillChange = onBaseSkillChange,
    onBaseMagicLevelChange = onBaseMagicLevelChange,
    onHealthChange = onHealthChange,
  })
  connect(g_game, {
    onDeath = onDeath,
    onTextMessage = onTextMessage,
  })

  -- Neutralizuje natywny game_notifications (zapobiega dublowaniu zrzutow i nadpisywaniu g_settings przy wylogowaniu)
  local gn = modules.game_notifications
  if type(gn) == 'table' then
    local noop = function() end
    installNotifHook(gn, 'onScreenShot', noop)
    installNotifHook(gn, 'takeScreenshot', noop)
    installNotifHook(gn, 'screenshot_onGameStart', noop)
    installNotifHook(gn, 'screenshot_onGameEnd', noop)
    installNotifHook(gn, 'OpenFolder', M.openFolder)
    if type(gn.destroyOptionsModule) == 'function' then
      pcall(gn.destroyOptionsModule)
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
    onBaseSkillChange = onBaseSkillChange,
    onBaseMagicLevelChange = onBaseMagicLevelChange,
    onHealthChange = onHealthChange,
  })
  disconnect(g_game, {
    onDeath = onDeath,
    onTextMessage = onTextMessage,
  })

  uninstallNotifHooks(modules.game_notifications)
end

return M
