-- Zapis i odczyt ustawien barbel_stash wylacznie per postac:
-- /barbel_settings/barbel_stash/characters/<sanitizedNick>.json (+ kopia .bak)

local M = {}

local BASE_DIR = '/barbel_settings'
local MOD_DIR = BASE_DIR .. '/barbel_stash'
local CHARS_DIR = MOD_DIR .. '/characters'

local function deepCopy(val)
  if type(val) ~= 'table' then
    return val
  end
  local out = {}
  for k, v in pairs(val) do
    out[k] = deepCopy(v)
  end
  return out
end

local function mergeDefaults(target, defaults)
  if type(defaults) ~= 'table' then
    return target
  end
  if type(target) ~= 'table' then
    target = {}
  end
  for k, v in pairs(defaults) do
    if target[k] == nil then
      target[k] = deepCopy(v)
    elseif type(v) == 'table' and type(target[k]) == 'table' then
      mergeDefaults(target[k], v)
    end
  end
  return target
end

local function ensureDirs()
  if not g_resources.directoryExists(BASE_DIR) then
    g_resources.makeDir(BASE_DIR)
  end
  if not g_resources.directoryExists(MOD_DIR) then
    g_resources.makeDir(MOD_DIR)
  end
  if not g_resources.directoryExists(CHARS_DIR) then
    g_resources.makeDir(CHARS_DIR)
  end
end

local function readJsonFile(path)
  if not g_resources.fileExists(path) then
    return nil, 'brak pliku'
  end
  local okRead, content = pcall(g_resources.readFileContents, path)
  if not okRead or type(content) ~= 'string' or content == '' then
    return nil, 'blad odczytu pliku: ' .. tostring(path)
  end
  local okDecode, decoded = pcall(json.decode, content)
  if not okDecode or type(decoded) ~= 'table' then
    return nil, 'blad dekodowania JSON: ' .. tostring(decoded)
  end
  return decoded, nil
end

function M.sanitizeNick(playerName)
  local raw = tostring(playerName or '')
  local clean = raw:gsub('%s+', '_'):gsub('[^%w_%-]', '')
  if clean == '' then
    return 'default'
  end
  return clean
end

function M.getCharacterPath(playerName)
  return CHARS_DIR .. '/' .. M.sanitizeNick(playerName) .. '.json'
end

function M.getFilterDefaults()
  return {
    trader = 'No Trader Selected',
    sortBy = 'Name (A-Z)',
    priceSource = 'market',
    valueMode = 'total',
    minPrice = 0,
    maxPrice = 500000,
    maxUnlimited = true,
    hidePinned = false,
    hideImbuement = false,
    hideDelivery = false,
    marketableOnly = false,
    stackableOnly = false,
    lootListOnly = false,
    equipableOnly = false,
    myVocationOnly = false,
    myLevelOnly = false,
    minLevel = 1,
    maxLevel = 2000,
  }
end

function M.getDefaults()
  return {
    version = 1,
    pinnedItems = {},
    panels = {
      categoriesOpen = false,
      filtersOpen = false,
    },
    filters = M.getFilterDefaults(),
  }
end

-- Buduje szybki slownik lookup [itemId (number)] = true z tabeli JSON pinnedItems
function M.buildPinnedLookup(settingsData)
  local lookup = {}
  local raw = settingsData and settingsData.pinnedItems
  if type(raw) ~= 'table' then
    return lookup
  end
  for k, v in pairs(raw) do
    if v == true then
      local id = tonumber(k)
      if id and id > 0 then
        lookup[id] = true
      end
    end
  end
  return lookup
end

function M.setPinned(settingsData, pinnedLookup, itemId, isPinned)
  if not settingsData or not itemId then
    return false
  end
  settingsData.pinnedItems = settingsData.pinnedItems or {}
  local key = tostring(itemId)
  if isPinned then
    settingsData.pinnedItems[key] = true
    if pinnedLookup then
      pinnedLookup[itemId] = true
    end
  else
    settingsData.pinnedItems[key] = nil
    if pinnedLookup then
      pinnedLookup[itemId] = nil
    end
  end
  return true
end

function M.loadForPlayer(playerName)
  local defaults = M.getDefaults()
  local path = M.getCharacterPath(playerName)
  local data, err = readJsonFile(path)

  if not data then
    local bakPath = path .. '.bak'
    if g_resources.fileExists(bakPath) then
      local bakData, bakErr = readJsonFile(bakPath)
      if bakData then
        g_logger.warning('[BarbelStash] Odtworzono ustawienia z kopii .bak dla ' .. M.sanitizeNick(playerName) .. ' (' .. tostring(err) .. ')')
        data = bakData
      else
        g_logger.warning('[BarbelStash] Nie udalo sie wczytac kopii .bak: ' .. tostring(bakErr))
      end
    end
  end

  if not data then
    return deepCopy(defaults), err
  end

  local merged = mergeDefaults(data, defaults)
  if type(merged.pinnedItems) ~= 'table' then
    merged.pinnedItems = {}
  end
  return merged, nil
end

function M.saveForPlayer(playerName, data)
  if type(data) ~= 'table' then
    return nil, 'dane musza byc tabela'
  end

  local okEnc, encoded = pcall(json.encode, data)
  if not okEnc or type(encoded) ~= 'string' or encoded == '' then
    return nil, 'blad kodowania JSON: ' .. tostring(encoded)
  end

  local dirOk, dirErr = pcall(ensureDirs)
  if not dirOk then
    return nil, 'blad tworzenia katalogu: ' .. tostring(dirErr)
  end

  local path = M.getCharacterPath(playerName)
  local bakPath = path .. '.bak'

  if g_resources.fileExists(path) then
    local okOld, oldContent = pcall(g_resources.readFileContents, path)
    if okOld and type(oldContent) == 'string' and oldContent ~= '' then
      pcall(g_resources.writeFileContents, bakPath, oldContent)
    end
  end

  local okWrite, writeErr = pcall(g_resources.writeFileContents, path, encoded)
  if not okWrite then
    return nil, 'blad zapisu pliku: ' .. tostring(writeErr)
  end

  return true, nil
end

function M.clearFiltersForPlayer(playerName, data)
  if type(data) ~= 'table' then
    data = M.getDefaults()
  end
  data.filters = M.getFilterDefaults()
  return M.saveForPlayer(playerName, data)
end

return M
