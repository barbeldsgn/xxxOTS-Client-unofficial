-- Indeks bossow XXXOTS (O(1) lookup) laczacy bazy BarbelWiki oraz dynamiczne dane klienta (Bosstiary, BossCooldown).

local M = {}

local bossSet = {}
local wikiLoaded = false

local function normalizeName(name)
  if type(name) ~= 'string' then
    return nil
  end
  local s = name:match('^%s*(.-)%s*$')
  if not s or s == '' then
    return nil
  end
  s = s:lower()
  if s:sub(1, 4) == 'the ' then
    s = s:sub(5)
  elseif s:sub(1, 3) == 'an ' then
    s = s:sub(4)
  elseif s:sub(1, 2) == 'a ' then
    s = s:sub(3)
  end
  s = s:match('^%s*(.-)%s*$')
  if not s or s == '' then
    return nil
  end
  return s
end

function M.addBossName(name)
  local key = normalizeName(name)
  if key then
    bossSet[key] = true
  end
end

function M.addBossRaceId(raceId)
  local id = tonumber(raceId)
  if not id or id <= 0 then
    return
  end
  if g_things and type(g_things.getRaceData) == 'function' then
    local ok, raceData = pcall(g_things.getRaceData, id)
    if ok and raceData and type(raceData.name) == 'string' and raceData.name ~= '' then
      M.addBossName(raceData.name)
    end
  end
end

function M.ensureWikiLoaded()
  if wikiLoaded then
    return
  end
  if not BarbelWiki or type(BarbelWiki.get) ~= 'function' then
    return
  end
  wikiLoaded = true

  -- 1. bosses-info: wylacznie glowne wpisy bossow (entry.name), bez skanowania lootu i summonow
  local okBosses, bossesData = pcall(BarbelWiki.get, 'bosses-info')
  if okBosses and type(bossesData) == 'table' then
    for _, entry in pairs(bossesData) do
      if type(entry) == 'table' and type(entry.name) == 'string' then
        M.addBossName(entry.name)
      end
    end
  end

  -- 2. bossiero-info: wylacznie nazwy pul i bossow w pools[i].bosses
  local okBossiero, bossieroData = pcall(BarbelWiki.get, 'bossiero-info')
  if okBossiero and type(bossieroData) == 'table' and type(bossieroData.pools) == 'table' then
    for i = 1, #bossieroData.pools do
      local pool = bossieroData.pools[i]
      if type(pool) == 'table' then
        if type(pool.name) == 'string' then
          M.addBossName(pool.name)
        end
        if type(pool.bosses) == 'table' then
          for b = 1, #pool.bosses do
            local boss = pool.bosses[b]
            if type(boss) == 'table' and type(boss.name) == 'string' then
              M.addBossName(boss.name)
            end
          end
        end
      end
    end
  end

  -- 3. special-loot-info: wylacznie tablica droppedByBosses
  local okSpec, spec = pcall(BarbelWiki.get, 'special-loot-info')
  if okSpec and type(spec) == 'table' then
    for _, entry in pairs(spec) do
      if type(entry) == 'table' and type(entry.droppedByBosses) == 'table' then
        for i = 1, #entry.droppedByBosses do
          M.addBossName(entry.droppedByBosses[i])
        end
      end
    end
  end
end

function M.syncFromClient()
  M.ensureWikiLoaded()

  -- Odczyt biezacych BossCooldowns (game_analyser)
  local analyser = modules and modules.game_analyser or nil
  local bc = analyser and analyser.BossCooldown or nil
  if type(bc) == 'table' and type(bc.cooldown) == 'table' then
    for raceId, _ in pairs(bc.cooldown) do
      M.addBossRaceId(raceId)
    end
  end

  -- Odczyt biezacego Bosstiary (game_cyclopedia)
  local cyc = modules and modules.game_cyclopedia or nil
  local bosstiary = cyc and cyc.Cyclopedia and cyc.Cyclopedia.Bosstiary or nil
  if type(bosstiary) == 'table' and type(bosstiary.bosses) == 'table' then
    for raceId, entry in pairs(bosstiary.bosses) do
      if type(entry) == 'table' and type(entry.name) == 'string' then
        M.addBossName(entry.name)
      else
        M.addBossRaceId(raceId)
      end
    end
  end
end

function M.onBossCooldown(bosses)
  if type(bosses) ~= 'table' then return end
  for i = 1, #bosses do
    local entry = bosses[i]
    if type(entry) == 'table' then
      M.addBossRaceId(entry.bossId or entry.raceId or entry[1])
    elseif type(entry) == 'number' then
      M.addBossRaceId(entry)
    end
  end
end

function M.onParseSendBosstiary(bosses)
  if type(bosses) ~= 'table' then return end
  for i = 1, #bosses do
    local entry = bosses[i]
    if type(entry) == 'table' then
      M.addBossRaceId(entry.raceId or entry.bossId or entry.id or entry[1])
    end
  end
end

function M.onParseBosstiarySlots(data)
  if type(data) ~= 'table' then return end
  if type(data.slots) == 'table' then
    for i = 1, #data.slots do
      local sl = data.slots[i]
      if type(sl) == 'table' then
        M.addBossRaceId(sl.raceId or sl.bossId)
      end
    end
  end
end

function M.isBoss(creatureName)
  M.ensureWikiLoaded()
  local key = normalizeName(creatureName)
  if not key then
    return false
  end
  return bossSet[key] == true
end

function M.terminate()
  bossSet = {}
  wikiLoaded = false
end

return M
