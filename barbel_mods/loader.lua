-- [AI-CREATED] Moduł: barbel_mods loader | Ref: otclient-core.md
-- Centralny punkt startowy dla wszystkich modułów w mods/barbel_mods/.
-- Wywoływany przez mods/xxxotsrc.lua (gdy XXXOTS_CLEAN ~= "1").

-- 1. Moduły admina do wyłączenia przed startem własnych zamienników.
-- Odkomentuj dany wpis dopiero wtedy, gdy jego zamiennik w MODULES_ORDER jest gotowy!
local ADMIN_MODULES_TO_UNLOAD = {
  -- 'my_bot',
}

-- 2. Twoje moduły (.otmod z autoload: false) ładowane dokładnie w tej kolejności:
local MODULES_ORDER = {
  'barbel_wiki',      -- zawsze jako pierwszy (dane globalne BarbelWiki)
  -- 'barbel_bot',
  -- 'barbel_market',
}

local function safeCall(label, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    g_logger.error('[BarbelMods] BLAD (' .. label .. '):\n' .. tostring(err))
    return false
  end
  return true
end

local function unloadAdminModules()
  for i = 1, #ADMIN_MODULES_TO_UNLOAD do
    local name = ADMIN_MODULES_TO_UNLOAD[i]
    local mod = g_modules.getModule(name)
    if mod and mod:isLoaded() then
      if safeCall('unload ' .. name, function() mod:unload() end) then
        g_logger.info('[BarbelMods] Wylaczono modul admina: ' .. name)
      end
    end
  end
end

local function loadCustomModules()
  local loaded, failed = 0, 0

  for i = 1, #MODULES_ORDER do
    local name = MODULES_ORDER[i]
    local mod = g_modules.getModule(name)

    if not mod then
      failed = failed + 1
      g_logger.error('[BarbelMods] Nie znaleziono manifestu .otmod dla modulu: ' .. name)
    elseif not mod:isLoaded() then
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
  unloadAdminModules()
  loadCustomModules()
end

startBarbelMods()