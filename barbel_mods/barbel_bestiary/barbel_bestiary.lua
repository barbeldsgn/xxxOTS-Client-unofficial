-- Modul barbel_bestiary: ulepszenia Bestiary Tracker przez wspolny BarbelLib.TrackerHelper.
-- Ustawienia: /barbel_settings/barbel_bestiary/global.json (+ .bak)

local MOD_NAME = 'barbel_bestiary'
local DEFAULT_SETTINGS = {
  version = 1,
  sortInitializedChars = {},
}

local settings = nil
local initialized = false
local gameConnected = false

local function loadSettings()
  if BarbelLib and BarbelLib.Settings then
    settings = BarbelLib.Settings.loadGlobal(MOD_NAME, DEFAULT_SETTINGS)
  else
    settings = { version = 1, sortInitializedChars = {} }
  end
  if type(settings.sortInitializedChars) ~= 'table' then
    settings.sortInitializedChars = {}
  end
end

local function saveSettings()
  if not settings or not BarbelLib or not BarbelLib.Settings then
    return
  end
  local ok, err = BarbelLib.Settings.saveGlobal(MOD_NAME, settings)
  if not ok then
    g_logger.error('[BarbelBestiary] Blad zapisu ustawien: ' .. tostring(err))
  end
end

local function onGameStart()
  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.onGameStart('bestiary')
  end
end

local function onGameEnd()
  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.onGameEnd('bestiary')
  end
end

function init()
  if initialized then
    terminate()
  end
  initialized = true

  if not BarbelLib or not BarbelLib.TrackerHelper then
    g_logger.warning('[BarbelBestiary] Brak BarbelLib.TrackerHelper - pominieto uruchomienie.')
    return
  end

  loadSettings()

  BarbelLib.TrackerHelper.enable('bestiary', {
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

  if BarbelLib and BarbelLib.TrackerHelper then
    BarbelLib.TrackerHelper.disable('bestiary')
  end

  settings = nil
  initialized = false
end
