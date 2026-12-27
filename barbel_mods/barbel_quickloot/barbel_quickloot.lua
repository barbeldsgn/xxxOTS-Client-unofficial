-- Modul barbel_quickloot: globalna Loot Lista wspoldzielona miedzy wszystkimi postaciami.
-- Podpliki:
--   core/store.lua           - odczyt/zapis global_loot_list.json z rotacja .bak
--   core/migrator.lua        - jednorazowy, idempotentny merge *_containers.json + legacy_backup
--   hooks/quickloot_hook.lua - defensywne hooki na modules.game_quickloot.QuickLoot

local Store = nil
local Migrator = nil
local QuickLootHook = nil

local function safeDofile(relPath)
  local ok, res = xpcall(function()
    return dofile(relPath)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQuickLoot] Blad ladowania ' .. relPath .. ':\n' .. tostring(res))
    return nil
  end
  return res
end

function init()
  Store = safeDofile('core/store.lua')
  Migrator = safeDofile('core/migrator.lua')
  QuickLootHook = safeDofile('hooks/quickloot_hook.lua')

  if not Store or not Migrator or not QuickLootHook then
    g_logger.error('[BarbelQuickLoot] Przerwano inicjalizacje - brak wymaganych podplikow.')
    return
  end

  if QuickLootHook.install(Store, Migrator) then
    if g_game and g_game.isOnline() then
      QuickLootHook.syncToGame()
    end
  end
end

function terminate()
  if QuickLootHook and type(QuickLootHook.uninstall) == 'function' then
    pcall(QuickLootHook.uninstall)
  end
  QuickLootHook = nil
  Migrator = nil
  Store = nil
end
