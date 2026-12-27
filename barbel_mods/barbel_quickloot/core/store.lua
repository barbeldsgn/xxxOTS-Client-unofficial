-- Odczyt i zapis globalnej listy QuickLoot w /barbel_settings/barbel_quickloot/global_loot_list.json (+ .bak)

local M = {}

M.BASE_DIR = '/barbel_settings'
M.MOD_DIR = '/barbel_settings/barbel_quickloot'
M.DATA_PATH = M.MOD_DIR .. '/global_loot_list.json'
M.BAK_PATH = M.DATA_PATH .. '.bak'
M.BACKUP_DIR = M.MOD_DIR .. '/legacy_backup'

local MAX_JSON_BYTES = 104857600

local function copyArray(src)
  local out = {}
  if type(src) ~= 'table' then
    return out
  end
  for i = 1, #src do
    out[i] = src[i]
  end
  return out
end

local function ensureDir(path)
  if not g_resources.directoryExists(path) then
    g_resources.makeDir(path)
  end
end

local function readJsonFile(path)
  if not g_resources.fileExists(path) then
    return nil, 'brak pliku: ' .. tostring(path)
  end
  local okRead, content = pcall(g_resources.readFileContents, path)
  if not okRead or type(content) ~= 'string' or content == '' then
    return nil, 'blad odczytu pliku: ' .. tostring(path)
  end
  local okDecode, decoded = pcall(json.decode, content)
  if not okDecode or type(decoded) ~= 'table' then
    return nil, 'blad dekodowania JSON (' .. tostring(path) .. '): ' .. tostring(decoded)
  end
  return decoded, nil
end

function M.ensureDirectories()
  local ok, err = pcall(function()
    ensureDir(M.BASE_DIR)
    ensureDir(M.MOD_DIR)
  end)
  if not ok then
    return nil, 'blad tworzenia katalogu: ' .. tostring(err)
  end
  return true, nil
end

function M.ensureBackupDirectory()
  local okDir, dirErr = M.ensureDirectories()
  if not okDir then
    return nil, dirErr
  end
  local ok, err = pcall(function()
    ensureDir(M.BACKUP_DIR)
  end)
  if not ok then
    return nil, 'blad tworzenia katalogu backupu: ' .. tostring(err)
  end
  return true, nil
end

function M.normalizeFilter(filter)
  if filter == 2 then
    return 2
  end
  return 1
end

function M.normalizeItemList(list)
  local out = {}
  if type(list) ~= 'table' then
    return out
  end
  local seen = {}
  for i = 1, #list do
    local id = list[i]
    if type(id) == 'number' and id > 0 and id == math.floor(id) and not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

function M.createEmptyData()
  return {
    version = 1,
    migrated = true,
    filter = 1,
    loots = {
      skipped = {},
      accepted = {},
    },
    meta = {},
  }
end

function M.normalizeData(raw)
  if type(raw) ~= 'table' then
    return M.createEmptyData()
  end

  local rawLoots = type(raw.loots) == 'table' and raw.loots or {}
  local skippedSrc = rawLoots.skipped
  local acceptedSrc = rawLoots.accepted
  -- Obsluga ewentualnego starszego formatu tablicowego [1]/[2]
  if type(skippedSrc) ~= 'table' and type(rawLoots[1]) == 'table' then
    skippedSrc = rawLoots[1]
  end
  if type(acceptedSrc) ~= 'table' and type(rawLoots[2]) == 'table' then
    acceptedSrc = rawLoots[2]
  end

  return {
    version = 1,
    migrated = raw.migrated == true,
    filter = M.normalizeFilter(raw.filter),
    loots = {
      skipped = M.normalizeItemList(skippedSrc),
      accepted = M.normalizeItemList(acceptedSrc),
    },
    meta = type(raw.meta) == 'table' and raw.meta or {},
  }
end

function M.hasPersistedFile()
  return g_resources.fileExists(M.DATA_PATH) or g_resources.fileExists(M.BAK_PATH)
end

-- Wczytuje global_loot_list.json z automatycznym fallbackiem do .bak.
function M.load()
  local data, err = readJsonFile(M.DATA_PATH)
  if data then
    return M.normalizeData(data), nil
  end

  if g_resources.fileExists(M.BAK_PATH) then
    local bakData, bakErr = readJsonFile(M.BAK_PATH)
    if bakData then
      g_logger.warning('[BarbelQuickLoot] Odtworzono global_loot_list.json z kopii .bak (' .. tostring(err) .. ')')
      return M.normalizeData(bakData), nil
    end
    return nil, 'blad odczytu glownego pliku i .bak: ' .. tostring(bakErr)
  end

  return nil, err
end

-- Zapisuje global_loot_list.json z rotacja poprzedniej wersji do .bak.
function M.save(data)
  if type(data) ~= 'table' then
    return nil, 'dane musza byc tabela'
  end

  local payload = M.normalizeData(data)
  local okEnc, encoded = pcall(json.encode, payload, 2)
  if not okEnc or type(encoded) ~= 'string' or encoded == '' then
    return nil, 'blad kodowania JSON: ' .. tostring(encoded)
  end
  if #encoded > MAX_JSON_BYTES then
    return nil, 'przekroczono maksymalny rozmiar pliku JSON'
  end

  local okDir, dirErr = M.ensureDirectories()
  if not okDir then
    return nil, dirErr
  end

  if g_resources.fileExists(M.DATA_PATH) then
    local okOld, oldContent = pcall(g_resources.readFileContents, M.DATA_PATH)
    if okOld and type(oldContent) == 'string' and oldContent ~= '' then
      pcall(g_resources.writeFileContents, M.BAK_PATH, oldContent)
    end
  end

  local okWrite, writeErr = pcall(g_resources.writeFileContents, M.DATA_PATH, encoded)
  if not okWrite then
    return nil, 'blad zapisu pliku: ' .. tostring(writeErr)
  end

  return true, nil
end

-- Konwertuje strukture globalna na format oczekiwany przez game_quickloot (QuickLoot.data).
function M.toQuickLootData(globalData)
  local normalized = M.normalizeData(globalData)
  return {
    filter = normalized.filter,
    loots = {
      [1] = copyArray(normalized.loots.skipped),
      [2] = copyArray(normalized.loots.accepted),
    },
  }
end

-- Aktualizuje strukture globalna z QuickLoot.data, zachowujac metadane migracji.
function M.fromQuickLootData(qlData, prevGlobalData)
  local base = M.normalizeData(prevGlobalData)
  if type(qlData) ~= 'table' then
    return base
  end

  local qlLoots = type(qlData.loots) == 'table' and qlData.loots or {}
  base.filter = M.normalizeFilter(qlData.filter)
  base.loots = {
    skipped = M.normalizeItemList(qlLoots[1]),
    accepted = M.normalizeItemList(qlLoots[2]),
  }
  base.version = 1
  base.migrated = true
  return base
end

return M
