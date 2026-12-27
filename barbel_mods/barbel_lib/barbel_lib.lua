-- Wspolna biblioteka pomocnicza BarbelLib (sandboxed: false).
-- Mapowanie swiatow XXXOTS:
--   g_game.getWorldName() == "XXXOTS" -> "XXXOTS Long"
--   kazdy inny swiat (online)         -> "XXXOTS ULTRA"

BarbelLib = BarbelLib or {}

local function safeLoadHelper(filename)
  local ok, res = xpcall(function()
    return dofile(filename)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelLib] Blad ladowania ' .. filename .. ':\n' .. tostring(res))
    return nil
  end
  return res
end

BarbelLib.Settings = safeLoadHelper('settings_store.lua')
BarbelLib.TrackerHelper = safeLoadHelper('tracker_helper.lua')
BarbelLib.ItemPrices = safeLoadHelper('item_price_resolver.lua')

BarbelLib.WORLD_LONG_RAW = 'XXXOTS'
BarbelLib.SERVER_LONG = 'XXXOTS Long'
BarbelLib.SERVER_ULTRA = 'XXXOTS ULTRA'

function BarbelLib.getWorldName()
  if not g_game or type(g_game.isOnline) ~= 'function' or not g_game.isOnline() then
    return nil
  end
  if type(g_game.getWorldName) ~= 'function' then
    return nil
  end
  local ok, worldName = pcall(g_game.getWorldName)
  if not ok or type(worldName) ~= 'string' or worldName == '' then
    return nil
  end
  return worldName
end

-- Zwraca 'long', 'ultra' albo nil (gdy gracz jest offline).
function BarbelLib.getServerType()
  local worldName = BarbelLib.getWorldName()
  if not worldName then
    return nil
  end

  local upper = worldName:upper()
  if upper == BarbelLib.WORLD_LONG_RAW then
    return 'long'
  end
  if upper:find('ULTRA', 1, true) then
    return 'ultra'
  end
  if upper:find('LONG', 1, true) then
    return 'long'
  end
  return 'ultra'
end

function BarbelLib.getServerDisplayName()
  local serverType = BarbelLib.getServerType()
  if serverType == 'long' then
    return BarbelLib.SERVER_LONG
  elseif serverType == 'ultra' then
    return BarbelLib.SERVER_ULTRA
  end
  return nil
end

function BarbelLib.isLong()
  return BarbelLib.getServerType() == 'long'
end

function BarbelLib.isUltra()
  return BarbelLib.getServerType() == 'ultra'
end

-- Skrot profesji: MS, ED, EK, RP, EM (lub '' dla None/Rook)
function BarbelLib.getVocationShort(vocationId)
  if type(vocationId) ~= 'number' then
    return ''
  end

  if VocationsClient then
    if vocationId == VocationsClient.Sorcerer or vocationId == VocationsClient.MasterSorcerer then
      return 'MS'
    elseif vocationId == VocationsClient.Druid or vocationId == VocationsClient.ElderDruid then
      return 'ED'
    elseif vocationId == VocationsClient.Knight or vocationId == VocationsClient.EliteKnight then
      return 'EK'
    elseif vocationId == VocationsClient.Paladin or vocationId == VocationsClient.RoyalPaladin then
      return 'RP'
    elseif vocationId == VocationsClient.Monk or vocationId == VocationsClient.ExaltedMonk then
      return 'EM'
    end
  end

  -- Fallback przez translateVocation() z corelib/util.lua
  if type(translateVocation) == 'function' then
    local t = translateVocation(vocationId)
    if t == 5 then return 'MS'
    elseif t == 6 then return 'ED'
    elseif t == 8 then return 'EK'
    elseif t == 7 then return 'RP'
    elseif t == 9 then return 'EM'
    end
  end

  return ''
end

-- Przeladowuje na czysto wszystkie moduly barbel_* bez wylogowywania postaci
function BarbelLib.reloadAll()
  local order = { 'barbel_wiki', 'barbel_lib', 'barbel_options', 'barbel_chat', 'barbel_minimap', 'barbel_stash', 'barbel_qol', 'barbel_quickloot', 'barbel_input', 'barbel_bestiary', 'barbel_bosstiary' }
  local reloaded, loaded, failed = 0, 0, 0

  for i = 1, #order do
    local name = order[i]
    local mod = g_modules.getModule(name)
    if not mod and type(g_modules.discoverModule) == 'function' then
      local path = '/mods/barbel_mods/' .. name .. '/' .. name .. '.otmod'
      if g_resources.fileExists(path) then
        pcall(g_modules.discoverModule, path)
        mod = g_modules.getModule(name)
      end
    end

    if mod then
      local ok, err = xpcall(function()
        if mod:isLoaded() then
          mod:reload()
          reloaded = reloaded + 1
        else
          mod:load()
          loaded = loaded + 1
        end
      end, debug.traceback)
      if not ok then
        failed = failed + 1
        g_logger.error('[BarbelLib] Blad przeladowania ' .. name .. ':\n' .. tostring(err))
      end
    end
  end

  local msg = string.format('[BarbelLib] Odswiezono mody: przeladowane=%d, doladowane=%d, bledy=%d', reloaded, loaded, failed)
  g_logger.info(msg)
  return msg
end

reloadBarbelMods = BarbelLib.reloadAll

function init()
  -- Brak zasobow do inicjalizacji; API eksportowane w globalnym BarbelLib
end

function terminate()
  if BarbelLib and BarbelLib.TrackerHelper and type(BarbelLib.TrackerHelper.terminateAll) == 'function' then
    pcall(BarbelLib.TrackerHelper.terminateAll)
  end
  if BarbelLib and BarbelLib.ItemPrices and type(BarbelLib.ItemPrices.invalidateCache) == 'function' then
    pcall(BarbelLib.ItemPrices.invalidateCache)
  end
  -- Zostawiamy tabele BarbelLib bezpiecznie zresetowana dopiero po unload
  if reloadBarbelMods == BarbelLib.reloadAll then
    reloadBarbelMods = nil
  end
  BarbelLib = nil
end
