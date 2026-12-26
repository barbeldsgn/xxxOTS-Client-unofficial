-- Modul barbel_bosstiary:
--   BarbelLib.TrackerHelper ('bosstiary') - wyszukiwarka, licznik na pasku, klikalnosc, sortowanie
--   boss_cooldowns.lua                    - Show no CD on top, Hide pod PPM, Przywroc wszystkie ukryte
--   bosstiary_cards.lua                   - klikalna ikona zegara na kartach w oknie Bosstiary
-- Ustawienia: /barbel_settings/barbel_bosstiary/global.json (+ .bak)

local MOD_NAME = 'barbel_bosstiary'
local DEFAULT_SETTINGS = {
  version = 1,
  showNoCdOnTop = false,
  hiddenBossIds = {},
  sortInitializedChars = {},
}

local settings = nil
local bossCooldowns = nil
local bosstiaryCards = nil
local initialized = false
local gameConnected = false

local function safeLoadSubmodule(filename)
  local ok, result = xpcall(function()
    return dofile(filename)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelBosstiary] Blad ladowania ' .. filename .. ':\n' .. tostring(result))
    return nil
  end
  return result
end

local function loadSettings()
  if BarbelLib and BarbelLib.Settings then
    settings = BarbelLib.Settings.loadGlobal(MOD_NAME, DEFAULT_SETTINGS)
  else
    settings = {
      version = 1,
      showNoCdOnTop = false,
      hiddenBossIds = {},
      sortInitializedChars = {},
    }
  end
  if type(settings.hiddenBossIds) ~= 'table' then
    settings.hiddenBossIds = {}
  end
  if type(settings.sortInitializedChars) ~= 'table' then
    settings.sortInitializedChars = {}
  end
  settings.showNoCdOnTop = settings.showNoCdOnTop == true
end

local function saveSettings()
  if not settings or not BarbelLib or not BarbelLib.Settings then
    return
  end
  local ok, err = BarbelLib.Settings.saveGlobal(MOD_NAME, settings)
  if not ok then
    g_logger.error('[BarbelBosstiary] Blad zapisu ustawien: ' .. tostring(err))
  end
end

local ctx = {}

function ctx.isShowNoCdOnTop()
  return settings ~= nil and settings.showNoCdOnTop == true
end

function ctx.setShowNoCdOnTop(value)
  if not settings then
    return
  end
  settings.showNoCdOnTop = value == true
  saveSettings()
  if bossCooldowns and bossCooldowns.refreshWindow then
    bossCooldowns.refreshWindow()
  end
end

function ctx.isBossHidden(raceId)
  if not settings or not settings.hiddenBossIds or not raceId then
    return false
  end
  return settings.hiddenBossIds[tostring(raceId)] == true
end

function ctx.getHiddenBossCount()
  if not settings or not settings.hiddenBossIds then
    return 0
  end
  local count = 0
  for _, v in pairs(settings.hiddenBossIds) do
    if v == true then
      count = count + 1
    end
  end
  return count
end

function ctx.setBossHidden(raceId, hidden)
  if not settings or not raceId then
    return
  end
  local key = tostring(raceId)
  if hidden then
    settings.hiddenBossIds[key] = true
  else
    settings.hiddenBossIds[key] = nil
  end
  saveSettings()

  if bossCooldowns and bossCooldowns.refreshWindow then
    bossCooldowns.refreshWindow()
  end
  if bosstiaryCards and bosstiaryCards.refreshVisibleCards then
    bosstiaryCards.refreshVisibleCards()
  end
end

function ctx.unhideAllBosses()
  if not settings then
    return
  end
  settings.hiddenBossIds = {}
  saveSettings()

  if bossCooldowns and bossCooldowns.refreshWindow then
    bossCooldowns.refreshWindow()
  end
  if bosstiaryCards and bosstiaryCards.refreshVisibleCards then
    bosstiaryCards.refreshVisibleCards()
  end
end

local function onGameStart()
  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.onGameStart('bosstiary')
  end
  if bossCooldowns and bossCooldowns.onGameStart then
    bossCooldowns.onGameStart()
  end
end

local function onGameEnd()
  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.onGameEnd('bosstiary')
  end
  if bossCooldowns and bossCooldowns.onGameEnd then
    bossCooldowns.onGameEnd()
  end
end

function init()
  if initialized then
    terminate()
  end
  initialized = true

  loadSettings()

  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.enable('bosstiary', {
      isSortInitialized = function(charName)
        return settings and settings.sortInitializedChars and settings.sortInitializedChars[charName] == true
      end,
      markSortInitialized = function(charName)
        if not settings then
          return
        end
        settings.sortInitializedChars[charName] = true
        saveSettings()
      end,
    })
  else
    g_logger.warning('[BarbelBosstiary] Brak BarbelLib.TrackerHelper - pominieto czesc trackera.')
  end

  bossCooldowns = safeLoadSubmodule('boss_cooldowns.lua')
  if bossCooldowns and bossCooldowns.init then
    local ok, err = xpcall(function() bossCooldowns.init(ctx) end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelBosstiary] Blad boss_cooldowns.init:\n' .. tostring(err))
    end
  end

  bosstiaryCards = safeLoadSubmodule('bosstiary_cards.lua')
  if bosstiaryCards and bosstiaryCards.init then
    local ok, err = xpcall(function() bosstiaryCards.init(ctx) end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelBosstiary] Blad bosstiary_cards.init:\n' .. tostring(err))
    end
  end

  if not gameConnected then
    connect(g_game, {
      onGameStart = onGameStart,
      onGameEnd = onGameEnd,
    })
    gameConnected = true
  end
end

function terminate()
  if gameConnected then
    disconnect(g_game, {
      onGameStart = onGameStart,
      onGameEnd = onGameEnd,
    })
    gameConnected = false
  end

  if bosstiaryCards and bosstiaryCards.terminate then
    pcall(bosstiaryCards.terminate)
    bosstiaryCards = nil
  end

  if bossCooldowns and bossCooldowns.terminate then
    pcall(bossCooldowns.terminate)
    bossCooldowns = nil
  end

  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.disable('bosstiary')
  end

  settings = nil
  initialized = false
end
