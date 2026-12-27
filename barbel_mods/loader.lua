-- Centralny punkt startowy dla wszystkich modulow w mods/barbel_mods/.
-- Wywolywany przez mods/xxxotsrc.lua (gdy XXXOTS_CLEAN ~= "1").

-- Kolejnosc ladowania modulow (.otmod z autoload: false).
-- Jesli wpis ma pole `replaces`, modul admina jest wylaczany dopiero po potwierdzeniu,
-- ze zamiennik istnieje, i automatycznie przywracany w razie bledu ladowania.
local MODULES_ORDER = {
  { name = 'barbel_wiki' },
  { name = 'barbel_lib' },
  { name = 'barbel_options' },
  { name = 'barbel_chat' },
  { name = 'barbel_minimap', replaces = 'game_minimap' },
  { name = 'barbel_stash', replaces = 'game_stash' },
  { name = 'barbel_qol' },
  { name = 'barbel_quickloot' },
  { name = 'barbel_input' },
  { name = 'barbel_bestiary' },
  { name = 'barbel_bosstiary' },
  -- { name = 'barbel_bot', replaces = 'my_bot' },
}

local function safeCall(label, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    g_logger.error('[BarbelMods] BLAD (' .. label .. '):\n' .. tostring(err))
    return false
  end
  return true
end

local function discoverBarbelModules()
  -- 1. Proba bezposredniego odkrycia pojedynczych manifestow .otmod przez PhysFS
  if type(g_modules.discoverModule) == 'function' then
    for i = 1, #MODULES_ORDER do
      local name = MODULES_ORDER[i].name
      if not g_modules.getModule(name) then
        local candidates = {
          '/mods/barbel_mods/' .. name .. '/' .. name .. '.otmod',
          '/barbel_mods/' .. name .. '/' .. name .. '.otmod',
        }
        for c = 1, #candidates do
          local path = candidates[c]
          if g_resources.fileExists(path) then
            safeCall('discoverModule ' .. name, function()
              g_modules.discoverModule(path)
            end)
            if g_modules.getModule(name) then
              break
            end
          end
        end
      end
    end
  end

  -- 2. Fallback: jesli nadal brakuje ktoregos modulu, dodaj mods/barbel_mods do searchPath i uruchom discoverModules()
  local missingAny = false
  for i = 1, #MODULES_ORDER do
    if not g_modules.getModule(MODULES_ORDER[i].name) then
      missingAny = true
      break
    end
  end

  if missingAny then
    local barbelDir = g_resources.getWorkDir() .. 'mods/barbel_mods'
    safeCall('addSearchPath barbel_mods', function()
      g_resources.addSearchPath(barbelDir, true)
      g_modules.discoverModules()
    end)
  end
end

local function loadCustomModules()
  local loaded, failed = 0, 0

  for i = 1, #MODULES_ORDER do
    local entry = MODULES_ORDER[i]
    local name = entry.name
    local replaces = entry.replaces
    local mod = g_modules.getModule(name)

    if not mod then
      failed = failed + 1
      g_logger.error('[BarbelMods] Nie znaleziono manifestu .otmod dla modulu: ' .. name)
      if replaces then
        g_logger.warning('[BarbelMods] Pozostawiono oryginalny modul admina: ' .. replaces)
      end
    elseif not mod:isLoaded() then
      local replacedMod = nil
      local replacedWasLoaded = false

      if replaces then
        replacedMod = g_modules.getModule(replaces)
        if replacedMod and replacedMod:isLoaded() then
          if safeCall('unload ' .. replaces, function() replacedMod:unload() end) then
            replacedWasLoaded = true
            g_logger.info('[BarbelMods] Wylaczono modul admina: ' .. replaces)
          end
        end
      end

      local ok = safeCall('load ' .. name, function()
        if not mod:load() then
          error('mod:load() zwrocilo false')
        end
      end)

      if ok then
        loaded = loaded + 1
        g_logger.info('[BarbelMods] Zaladowano modul: ' .. name)
      else
        failed = failed + 1
        -- Rollback: przywroc oryginalny modul admina, aby gracz nie zostal bez funkcji
        if replacedWasLoaded and replacedMod and not replacedMod:isLoaded() then
          g_logger.warning('[BarbelMods] Przywracam oryginalny modul admina: ' .. replaces)
          safeCall('rollback ' .. replaces, function() replacedMod:load() end)
        end
      end
    end
  end

  g_logger.info(string.format('[BarbelMods] Gotowe — zaladowano: %d, bledy: %d.', loaded, failed))
end

local function startBarbelMods()
  if _G.BARBEL_MODS_LOADED then
    return
  end

  if os.getenv('XXXOTS_CLEAN') == '1' then
    g_logger.info('[BarbelMods] Tryb czystego klienta (XXXOTS_CLEAN=1) - pominieto.')
    return
  end

  _G.BARBEL_MODS_LOADED = true
  discoverBarbelModules()
  loadCustomModules()
end

startBarbelMods()
