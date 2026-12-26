-- Odczyt i natychmiastowy zapis znacznikow w /barbel_settings/barbel_minimap/marks.json (+ .bak)
-- Schemat tablicy obiektow: { { x = int, y = int, z = int, icon = 0..34, description = string }, ... }

local M = {}

local DIR_ROOT = '/barbel_settings'
local DIR_MOD = '/barbel_settings/barbel_minimap'
local FILE_MARKS = DIR_MOD .. '/marks.json'
local FILE_BACKUP = FILE_MARKS .. '.bak'
local FILE_DEFAULT = '/mods/barbel_mods/barbel_minimap/data/default_marks.json'

local MAX_DESC_LEN = 100

local function clamp(val, minVal, maxVal)
  if val < minVal then return minVal end
  if val > maxVal then return maxVal end
  return val
end

local function sanitizeEntry(raw)
  if type(raw) ~= 'table' then
    return nil
  end
  local x = tonumber(raw.x)
  local y = tonumber(raw.y)
  local z = tonumber(raw.z)
  local icon = tonumber(raw.icon)
  if not x or not y or not z or not icon then
    return nil
  end
  local desc = tostring(raw.description or '')
  if #desc > MAX_DESC_LEN then
    desc = string.sub(desc, 1, MAX_DESC_LEN)
  end
  return {
    x = math.floor(x),
    y = math.floor(y),
    z = clamp(math.floor(z), 0, 15),
    icon = clamp(math.floor(icon), 0, 34),
    description = desc,
  }
end

local function ensureDirs()
  if not g_resources.directoryExists(DIR_ROOT) then
    g_resources.makeDir(DIR_ROOT)
  end
  if not g_resources.directoryExists(DIR_MOD) then
    g_resources.makeDir(DIR_MOD)
  end
end

local function readJsonFile(path)
  if not g_resources.fileExists(path) then
    return nil, 'brak pliku'
  end
  local okRead, content = pcall(g_resources.readFileContents, path)
  if not okRead or type(content) ~= 'string' or content == '' then
    return nil, 'blad odczytu pliku'
  end
  local okDecode, decoded = pcall(json.decode, content)
  if not okDecode or type(decoded) ~= 'table' then
    return nil, 'blad parsowania JSON'
  end
  return decoded, nil
end

function M.load()
  local raw, err = readJsonFile(FILE_MARKS)
  if not raw and g_resources.fileExists(FILE_BACKUP) then
    g_logger.warning('[BarbelMinimap] Uszkodzony marks.json (' .. tostring(err) .. '), przywracam z .bak')
    raw = readJsonFile(FILE_BACKUP)
  end

  local list = {}
  local seen = {}
  if type(raw) == 'table' then
    for i = 1, #raw do
      local entry = sanitizeEntry(raw[i])
      if entry then
        local key = entry.x .. ':' .. entry.y .. ':' .. entry.z
        if not seen[key] then
          seen[key] = true
          list[#list + 1] = entry
        end
      end
    end
  end

  local importedDefaults = false
  if #list < 50 and g_resources.fileExists(FILE_DEFAULT) then
    local defRaw = readJsonFile(FILE_DEFAULT)
    if type(defRaw) == 'table' and #defRaw > 0 then
      for i = 1, #defRaw do
        local entry = sanitizeEntry(defRaw[i])
        if entry then
          local key = entry.x .. ':' .. entry.y .. ':' .. entry.z
          if not seen[key] then
            seen[key] = true
            list[#list + 1] = entry
            importedDefaults = true
          end
        end
      end
    end
  end

  if importedDefaults and #list > 0 then
    g_logger.info('[BarbelMinimap] Zaimportowano domyslne znaczniki (' .. #list .. ') do globalnego marks.json')
    M.save(list)
  end

  return list
end

function M.save(marksList)
  local clean = {}
  if type(marksList) == 'table' then
    for i = 1, #marksList do
      local entry = sanitizeEntry(marksList[i])
      if entry then
        clean[#clean + 1] = entry
      end
    end
  end

  local encoded = '[]'
  if #clean > 0 then
    local okEnc, res = pcall(json.encode, clean)
    if not okEnc or type(res) ~= 'string' then
      g_logger.error('[BarbelMinimap] Blad serializacji marks.json')
      return false, 'encode error'
    end
    encoded = res
  end

  local okDir, dirErr = pcall(ensureDirs)
  if not okDir then
    g_logger.error('[BarbelMinimap] Nie mozna utworzyc katalogu marks.json: ' .. tostring(dirErr))
    return false, tostring(dirErr)
  end

  if g_resources.fileExists(FILE_MARKS) then
    local okPrev, prevContent = pcall(g_resources.readFileContents, FILE_MARKS)
    if okPrev and type(prevContent) == 'string' and prevContent ~= '' then
      pcall(g_resources.writeFileContents, FILE_BACKUP, prevContent)
    end
  end

  local okWrite, writeErr = pcall(g_resources.writeFileContents, FILE_MARKS, encoded)
  if not okWrite then
    g_logger.error('[BarbelMinimap] Blad zapisu marks.json: ' .. tostring(writeErr))
    return false, tostring(writeErr)
  end

  return true, nil
end

function M.saveFromMinimap(minimapWidget)
  if not minimapWidget or minimapWidget:isDestroyed() or type(minimapWidget.flags) ~= 'table' then
    return false, 'brak minimapy'
  end

  local list = {}
  for i = 1, #minimapWidget.flags do
    local flag = minimapWidget.flags[i]
    if flag and not flag:isDestroyed() and not flag.temporary and flag.pos then
      local iconId = tonumber(flag.markId)
      if iconId == nil then
        iconId = tonumber(flag.icon)
      end
      if iconId ~= nil then
        list[#list + 1] = {
          x = flag.pos.x,
          y = flag.pos.y,
          z = flag.pos.z,
          icon = iconId,
          description = tostring(flag.description or ''),
        }
      end
    end
  end

  return M.save(list)
end

return M
