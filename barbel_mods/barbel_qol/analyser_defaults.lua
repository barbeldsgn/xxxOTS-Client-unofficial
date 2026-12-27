-- Domyslne ustawienia analyserow (XP, Loot, Supply, Impact, Input) dla kazdej postaci:
-- przy pierwszym zalogowaniu postaci wylacza wszystkie wykresy (Graph) i wskazniki (Gauge)
-- oraz wlacza Raw XP. Pozniejsze reczne zmiany uzytkownika nie sa nadpisywane.

local M = {}

local SETTINGS_DIR = '/barbel_settings/barbel_qol'
local SETTINGS_FILE = SETTINGS_DIR .. '/analyser_defaults.json'
local SETTINGS_BAK = SETTINGS_FILE .. '.bak'

local SETTINGS_VERSION = 2
local appliedCharacters = {}
local applyEvent = nil

local function cancelApplyEvent()
  if applyEvent then
    removeEvent(applyEvent)
    applyEvent = nil
  end
end

local function loadState()
  if not g_resources or not g_resources.fileExists(SETTINGS_FILE) then
    return
  end
  local okRead, content = pcall(g_resources.readFileContents, SETTINGS_FILE)
  if not okRead or type(content) ~= 'string' or content == '' then
    return
  end
  local okDec, data = pcall(json.decode, content)
  if okDec and type(data) == 'table' and data.version == SETTINGS_VERSION and type(data.appliedCharacters) == 'table' then
    appliedCharacters = data.appliedCharacters
  else
    appliedCharacters = {}
  end
end

local function saveState()
  if not g_resources then
    return
  end
  pcall(g_resources.makeDir, '/barbel_settings')
  pcall(g_resources.makeDir, SETTINGS_DIR)

  if g_resources.fileExists(SETTINGS_FILE) then
    local okPrev, prev = pcall(g_resources.readFileContents, SETTINGS_FILE)
    if okPrev and type(prev) == 'string' and prev ~= '' then
      pcall(g_resources.writeFileContents, SETTINGS_BAK, prev)
    end
  end

  local okEnc, encoded = pcall(json.encode, { version = SETTINGS_VERSION, appliedCharacters = appliedCharacters })
  if okEnc and type(encoded) == 'string' then
    pcall(g_resources.writeFileContents, SETTINGS_FILE, encoded)
  end
end

local function safeMethod(obj, methodName, ...)
  if obj and type(obj[methodName]) == 'function' then
    local args = { ... }
    local ok, err = xpcall(function()
      obj[methodName](obj, unpack(args))
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelQoL/AnalyserDefaults] Blad w ' .. methodName .. ':\n' .. tostring(err))
    end
  end
end

local function applyDefaultsForCharacter()
  if not g_game or type(g_game.isOnline) ~= 'function' or not g_game.isOnline() then
    return
  end
  local charName = g_game.getCharacterName()
  if not charName or charName == '' then
    return
  end
  if appliedCharacters[charName] then
    return
  end

  local ga = modules and modules.game_analyser
  if not ga then
    return
  end

  -- XP Analyser: bez Gauge/Graph, z wlaczonym Raw XP
  local xp = ga.XPAnalyser
  if xp and xp.window then
    safeMethod(xp, 'setGaugeVisible', false)
    safeMethod(xp, 'setGraphVisible', false)
    safeMethod(xp, 'setRawXPVisible', true)
  end

  -- Loot Analyser: bez Gauge/Graph
  local loot = ga.LootAnalyser
  if loot and loot.window then
    safeMethod(loot, 'setLootPerHourGauge', false)
    safeMethod(loot, 'setLootPerHourGraph', false)
  end

  -- Supply Analyser: bez Gauge/Graph
  local supply = ga.SupplyAnalyser
  if supply and supply.window then
    safeMethod(supply, 'setSupplyPerHourGauge', false)
    safeMethod(supply, 'setSupplyPerHourGraph', false)
  end

  -- Impact Analyser: bez DPS/HPS Gauge/Graph
  local impact = ga.ImpactAnalyser
  if impact and impact.window then
    safeMethod(impact, 'setDPSGauge', false, false)
    safeMethod(impact, 'setDPSGraph', false, false)
    safeMethod(impact, 'setHPSGauge', false, false)
    safeMethod(impact, 'setHPSGraph', false, false)
  end

  -- Input Analyser: bez Damage Graph
  local input = ga.InputAnalyser
  if input and input.window then
    safeMethod(input, 'setDamageGraph', false, false)
  end

  appliedCharacters[charName] = true
  saveState()
end

function M.init()
  loadState()
end

function M.onGameStart()
  cancelApplyEvent()
  -- Opoznienie, aby game_analyser najpierw wczytal wlasny config postaci
  applyEvent = scheduleEvent(function()
    applyEvent = nil
    applyDefaultsForCharacter()
  end, 250)
end

function M.onGameEnd()
  cancelApplyEvent()
end

function M.terminate()
  cancelApplyEvent()
end

return M
