-- Odczyt i zapis ustawien modulu barbel_minimap w /barbel_settings/barbel_minimap/global.json (+ .bak)

local M = {}

local DIR_ROOT = '/barbel_settings'
local DIR_MOD = '/barbel_settings/barbel_minimap'
local FILE_GLOBAL = DIR_MOD .. '/global.json'
local FILE_BACKUP = FILE_GLOBAL .. '.bak'

local VALID_COLORS = { normal = true, brighter = true, gold = true, violet = true }
local VALID_BORDERS = { none = true, black = true, white = true, gold = true, double = true }
local VALID_ANIMATIONS = {
  none = true,
  bounce = true,
  glow = true,
  border_pulse = true,
  shine = true,
  pulse = true,
  blink = true,
}

local DEFAULTS = {
  columns = 1,
  height = 180,
  zoom = 0,
  zoomFull = 0,
  markColor = 'normal',
  markBorder = 'none',
  markAnimation = 'none',
  quickMenuIcons = { 0, 1, 2, 3, 4 },
}

local function clamp(val, minVal, maxVal)
  if val < minVal then return minVal end
  if val > maxVal then return maxVal end
  return val
end

local function cloneDefaults()
  return {
    columns = DEFAULTS.columns,
    height = DEFAULTS.height,
    zoom = DEFAULTS.zoom,
    zoomFull = DEFAULTS.zoomFull,
    markColor = DEFAULTS.markColor,
    markBorder = DEFAULTS.markBorder,
    markAnimation = DEFAULTS.markAnimation,
    quickMenuIcons = { 0, 1, 2, 3, 4 },
  }
end

local function normalize(raw)
  local cfg = cloneDefaults()
  if type(raw) ~= 'table' then
    return cfg
  end

  if type(raw.columns) == 'number' then
    cfg.columns = clamp(math.floor(raw.columns), 1, 3)
  end
  if type(raw.height) == 'number' then
    cfg.height = clamp(math.floor(raw.height), 120, 900)
  end
  if type(raw.zoom) == 'number' then
    cfg.zoom = clamp(math.floor(raw.zoom), -5, 5)
  end
  if type(raw.zoomFull) == 'number' then
    cfg.zoomFull = clamp(math.floor(raw.zoomFull), -5, 5)
  end
  if type(raw.markColor) == 'string' and VALID_COLORS[raw.markColor] then
    cfg.markColor = raw.markColor
  end
  if type(raw.markBorder) == 'string' and VALID_BORDERS[raw.markBorder] then
    cfg.markBorder = raw.markBorder
  end
  if type(raw.markAnimation) == 'string' and VALID_ANIMATIONS[raw.markAnimation] then
    cfg.markAnimation = raw.markAnimation
  end
  if type(raw.quickMenuIcons) == 'table' then
    local q = {}
    for i = 1, 5 do
      local v = tonumber(raw.quickMenuIcons[i])
      if v then
        q[i] = clamp(math.floor(v), 0, 34)
      else
        q[i] = DEFAULTS.quickMenuIcons[i]
      end
    end
    cfg.quickMenuIcons = q
  end

  return cfg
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
  local data, err = readJsonFile(FILE_GLOBAL)
  if not data and g_resources.fileExists(FILE_BACKUP) then
    g_logger.warning('[BarbelMinimap] Uszkodzony global.json (' .. tostring(err) .. '), przywracam z .bak')
    data = readJsonFile(FILE_BACKUP)
  end
  return normalize(data)
end

function M.save(cfg)
  local clean = normalize(cfg)
  local okEnc, encoded = pcall(json.encode, clean, 2)
  if not okEnc or type(encoded) ~= 'string' then
    g_logger.error('[BarbelMinimap] Blad serializacji ustawien do JSON')
    return false, 'encode error'
  end

  local okDir, dirErr = pcall(ensureDirs)
  if not okDir then
    g_logger.error('[BarbelMinimap] Nie mozna utworzyc katalogu ustawien: ' .. tostring(dirErr))
    return false, tostring(dirErr)
  end

  if g_resources.fileExists(FILE_GLOBAL) then
    local okPrev, prevContent = pcall(g_resources.readFileContents, FILE_GLOBAL)
    if okPrev and type(prevContent) == 'string' and prevContent ~= '' then
      pcall(g_resources.writeFileContents, FILE_BACKUP, prevContent)
    end
  end

  local okWrite, writeErr = pcall(g_resources.writeFileContents, FILE_GLOBAL, encoded)
  if not okWrite then
    g_logger.error('[BarbelMinimap] Blad zapisu global.json: ' .. tostring(writeErr))
    return false, tostring(writeErr)
  end

  return true, nil
end

return M
