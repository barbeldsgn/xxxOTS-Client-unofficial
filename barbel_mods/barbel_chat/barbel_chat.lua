-- Modul barbel_chat: rozszerzenia czatu XXXOTS (PM w nowej zakladce, Read-Only Tab, Messages + Custom Tabs, Loot Log).
-- Podpliki:
--   config/defaults.lua        - domyslne ustawienia JSON i definicje kanalow Read-Only
--   config/message_rules.lua   - reguly klasyfikacji i karty kategorii dla Chat -> Messages
--   core/settings.lua          - trwaly zapis /barbel_settings/barbel_chat/global.json (+ .bak)
--   core/message_router.lua    - klasyfikator wiadomosci (Loot, Eventy, Server Log)
--   core/boss_registry.lua     - indeks bossow XXXOTS (BarbelWiki + Bosstiary + BossCooldown)
--   core/loot_formatter.lua    - dwutorowy formatter lootu ({id|name} + plain text, bossy, progi gp)
--   hooks/console_hooks.lua    - hooki game_console (PM, Event Log, Custom Tabs, auto Read-Only bez duplikatu)
--   hooks/textmessage_hooks.lua - defensywny hook displayMessage + messageModeCallbacks
--   ui/options_section.lua     - rejestracja glownej karty Chat oraz podkategorii w barbel_options
--   ui/messages_options.lua    - podkategoria Chat -> Messages (Custom Tabs + routing + kolory + reset)
--   ui/loot_options.lua        - podkategoria Chat -> Loot Log (boss highlight, priorytet cen, 5 progow gp)

local Defaults = dofile('config/defaults.lua')
local MessageRules = dofile('config/message_rules.lua')
local Settings = dofile('core/settings.lua')
local MessageRouter = dofile('core/message_router.lua')
local BossRegistry = dofile('core/boss_registry.lua')
local LootFormatter = dofile('core/loot_formatter.lua')
local ConsoleHooks = dofile('hooks/console_hooks.lua')
local TextMessageHooks = dofile('hooks/textmessage_hooks.lua')
local MessagesOptions = dofile('ui/messages_options.lua')
local LootOptions = dofile('ui/loot_options.lua')
local OptionsSection = dofile('ui/options_section.lua')

local controller = Controller:new()

local function onSettingsApplied()
  ConsoleHooks.applySettingsLive()
  if g_game and g_game.isOnline and g_game.isOnline() then
    ConsoleHooks.ensureLootTabOpen()
  end
end

function controller:onInit()
  Settings.init(Defaults)
  Settings.load()
  MessageRouter.init(MessageRules)
  BossRegistry.syncFromClient()
  LootFormatter.init(BossRegistry)

  self:registerEvents(g_game, {
    onChannelList = function()
      ConsoleHooks.onChannelList()
    end,
    onOpenChannel = function(channelId, channelName)
      ConsoleHooks.onOpenChannel(channelId, channelName)
    end,
    onCloseChannel = function(channelId)
      ConsoleHooks.onCloseChannel(channelId)
    end,
    onBossCooldown = function(bosses)
      BossRegistry.onBossCooldown(bosses)
    end,
    onParseSendBosstiary = function(bosses)
      BossRegistry.onParseSendBosstiary(bosses)
    end,
    onParseBosstiarySlots = function(data)
      BossRegistry.onParseBosstiarySlots(data)
    end,
  })

  ConsoleHooks.install(Settings, Defaults)
  TextMessageHooks.install(Settings, MessageRouter, ConsoleHooks, Defaults)
  TextMessageHooks.setLootFormatter(LootFormatter)
  OptionsSection.register(Settings, Defaults, MessageRules, MessagesOptions, LootOptions, onSettingsApplied)
end

function controller:onGameStart()
  if BarbelLib and BarbelLib.ItemPrices and type(BarbelLib.ItemPrices.invalidateCache) == 'function' then
    BarbelLib.ItemPrices.invalidateCache()
  end
  LootFormatter.invalidateCache()
  BossRegistry.syncFromClient()
  ConsoleHooks.onGameStart()
end

function controller:onGameEnd()
  ConsoleHooks.onGameEnd()
end

function controller:onTerminate()
  MessagesOptions.terminate()
  LootOptions.terminate()
  OptionsSection.unregister()
  TextMessageHooks.uninstall()
  ConsoleHooks.uninstall()
  LootFormatter.terminate()
  BossRegistry.terminate()
  MessageRouter.terminate()
  Settings.terminate()
end

function init()
  controller:init()
end

function terminate()
  controller:terminate()
end
