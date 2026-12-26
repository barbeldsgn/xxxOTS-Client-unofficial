-- Wspolny modul zapisu ustawien JSON + .bak w /barbel_settings/<nazwa_modu>/

local M = {}

local BASE_DIR = '/barbel_settings'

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

local function ensureDir(path)
  if not g_resources.directoryExists(path) then
    g_resources.makeDir(path)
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

function M.getModuleDir(modName)
  return BASE_DIR .. '/' .. tostring(modName)
end

function M.getGlobalPath(modName)
  return M.getModuleDir(modName) .. '/global.json'
end

-- Wczytuje /barbel_settings/<modName>/global.json z fallbackiem do .bak i scaleniem defaults.
function M.loadGlobal(modName, defaults)
  local path = M.getGlobalPath(modName)
  local data, err = readJsonFile(path)
  if not data then
    local bakPath = path .. '.bak'
    if g_resources.fileExists(bakPath) then
      local bakData, bakErr = readJsonFile(bakPath)
      if bakData then
        g_logger.warning('[BarbelLib.Settings] Odtworzono ' .. modName .. ' z kopii .bak (' .. tostring(err) .. ')')
        data = bakData
      else
        g_logger.warning('[BarbelLib.Settings] Nie udalo sie wczytac .bak dla ' .. modName .. ': ' .. tostring(bakErr))
      end
    end
  end

  if not data then
    return deepCopy(defaults or {}), err
  end

  return mergeDefaults(data, defaults), nil
end

-- Zapisuje /barbel_settings/<modName>/global.json z wczesniejsza rotacja kopii .bak.
function M.saveGlobal(modName, data)
  if type(modName) ~= 'string' or modName == '' then
    return nil, 'nieprawidlowa nazwa modulu'
  end
  if type(data) ~= 'table' then
    return nil, 'dane musza byc tabela'
  end

  local okEnc, encoded = pcall(json.encode, data)
  if not okEnc or type(encoded) ~= 'string' or encoded == '' then
    return nil, 'blad kodowania JSON: ' .. tostring(encoded)
  end

  local dirOk, dirErr = pcall(function()
    ensureDir(BASE_DIR)
    ensureDir(M.getModuleDir(modName))
  end)
  if not dirOk then
    return nil, 'blad tworzenia katalogu: ' .. tostring(dirErr)
  end

  local path = M.getGlobalPath(modName)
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

return M
