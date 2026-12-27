-- Zapis i odczyt ustawien barbel_chat w /barbel_settings/barbel_chat/global.json (+ .bak).

local M = {}

local defaultsMod = nil
local data = nil

function M.init(defaultsModule)
  defaultsMod = defaultsModule
end

function M.load()
  local defs = defaultsMod and defaultsMod.DEFAULTS or {}
  local modName = defaultsMod and defaultsMod.MOD_NAME or 'barbel_chat'
  if BarbelLib and BarbelLib.Settings and type(BarbelLib.Settings.loadGlobal) == 'function' then
    local loaded, err = BarbelLib.Settings.loadGlobal(modName, defs)
    if loaded then
      data = loaded
    else
      g_logger.warning('[BarbelChat] Nie udalo sie wczytac ustawien, uzywam domyslnych: ' .. tostring(err))
      data = defaultsMod and defaultsMod.deepCopy(defs) or {}
    end
  else
    data = defaultsMod and defaultsMod.deepCopy(defs) or {}
  end
  return data
end

function M.get()
  if not data then
    M.load()
  end
  return data
end

function M.save()
  if not data then
    return nil, 'brak danych do zapisu'
  end
  if not BarbelLib or not BarbelLib.Settings or type(BarbelLib.Settings.saveGlobal) ~= 'function' then
    return nil, 'BarbelLib.Settings niedostepne'
  end
  local modName = defaultsMod and defaultsMod.MOD_NAME or 'barbel_chat'
  local ok, err = BarbelLib.Settings.saveGlobal(modName, data)
  if not ok then
    g_logger.error('[BarbelChat] Blad zapisu ustawien: ' .. tostring(err))
  end
  return ok, err
end

function M.resetSection(sectionKey)
  local cfg = M.get()
  if defaultsMod and defaultsMod.DEFAULTS[sectionKey] then
    cfg[sectionKey] = defaultsMod.deepCopy(defaultsMod.DEFAULTS[sectionKey])
    return true
  end
  return false
end

function M.terminate()
  data = nil
  defaultsMod = nil
end

return M
