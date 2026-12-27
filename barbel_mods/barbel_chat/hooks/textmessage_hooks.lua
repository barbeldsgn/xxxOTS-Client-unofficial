-- Defensywny hook na modules.game_textmessage.displayMessage oraz messageModeCallbacks.
-- Kieruje Event Log, filtruje i koloruje Server Log oraz pilnuje aby Loot nie wpadal do Server Log.

local M = {}

local installed = false
local settingsMod = nil
local routerMod = nil
local consoleHooksMod = nil
local defaultsMod = nil
local lootFormatterMod = nil

local origDisplayMessage = nil
local wrapperDisplayMessage = nil
local hookedModes = {}

local function getTextMessageMod()
  return modules and modules.game_textmessage or nil
end

local function cloneSpeakType(msgtype, customColor, isColored)
  local copy = {}
  if type(msgtype) == 'table' then
    for k, v in pairs(msgtype) do
      copy[k] = v
    end
  end
  if customColor then
    copy.color = customColor
  end
  if isColored ~= nil then
    copy.colored = isColored
  end
  return copy
end

local function showOnScreen(tm, msgtype, text, color, isColored)
  if not tm or not msgtype or not msgtype.screenTarget then
    return
  end
  local panel = tm.messagesPanel
  if not panel or panel:isDestroyed() then
    return
  end
  local label = panel:recursiveGetChildById(msgtype.screenTarget)
  if not label or label:isDestroyed() then
    return
  end

  if isColored then
    label:setColoredText(text)
  else
    label:setText(text)
    label:setColor(color or msgtype.color or '#FFFFFF')
  end

  label:setVisible(true)
  removeEvent(label.hideEvent)
  local visTime = type(tm.calculateVisibleTime) == 'function' and tm.calculateVisibleTime(text) or 4000
  label.hideEvent = scheduleEvent(function()
    if label and not label:isDestroyed() then
      label:setVisible(false)
    end
  end, visTime)
end

local function handleLootMessage(tm, mode, text, msgtype)
  local cfg = settingsMod and settingsMod.get() or nil
  local gc = modules and modules.game_console or nil

  local formattedText = text
  local baseColor = (cfg and cfg.lootLog and cfg.lootLog.baseTextColor) or (msgtype and msgtype.color) or '#FFFFFF'
  local useColored = true

  if lootFormatterMod and type(lootFormatterMod.format) == 'function' then
    formattedText, baseColor = lootFormatterMod.format(text, cfg, mode)
  elseif ItemsDatabase and type(ItemsDatabase.setColorLootMessage) == 'function' then
    formattedText = ItemsDatabase.setColorLootMessage(text)
  else
    useColored = false
  end

  if gc and type(gc.addText) == 'function' then
    if consoleHooksMod and type(consoleHooksMod.ensureLootTabOpen) == 'function' then
      consoleHooksMod.ensureLootTabOpen()
    end
    -- Jesli gracz celowo zamknal zakladke Loot, otwieramy ja na potrzeby lootu zamiast wrzucac do Server Log
    if not gc.getTab('Loot') and type(gc.addChannel) == 'function' then
      local prevTab = gc.getCurrentTab and gc.getCurrentTab() or nil
      gc.addChannel('Loot', 0xFFF0)
      if prevTab and not prevTab:isDestroyed() and gc.consoleTabBar then
        gc.consoleTabBar:selectTab(prevTab)
      end
    end
    local speak = cloneSpeakType(msgtype, baseColor, useColored)
    gc.addText(formattedText, speak, 'Loot')
  end

  if msgtype and msgtype.screenTarget then
    local showOnScreenOpt = true
    if mode == MessageModes.Loot and modules.client_options and modules.client_options.getOption then
      showOnScreenOpt = modules.client_options.getOption('showLootMessagesOnScreen') == true
    end
    if showOnScreenOpt then
      showOnScreen(tm, msgtype, formattedText, baseColor, useColored)
    end
  end
end

local function handleDisplayMessage(mode, text)
  if not g_game or not g_game.isOnline or not g_game.isOnline() then
    return
  end

  local tm = getTextMessageMod()
  if not tm or type(tm.MessageTypes) ~= 'table' then
    return origDisplayMessage(mode, text)
  end

  local msgtype = tm.MessageTypes[mode]
  if not msgtype or (tm.MessageSettings and msgtype == tm.MessageSettings.none) then
    return
  end

  local cfg = settingsMod and settingsMod.get() or nil
  local gc = modules and modules.game_console or nil

  -- 1. Loot -> zawsze do zakladki Loot (nigdy fallback do Server Log)
  if routerMod and routerMod.isLootMode(mode) then
    handleLootMessage(tm, mode, text, msgtype)
    return
  end

  -- 2. Eventy -> routing wg reguly w cfg.messages.rules[ruleId] (niezaleznie czat i ekran)
  local eventRuleId = routerMod and routerMod.classifyEvent(mode, text) or nil
  if eventRuleId then
    local rulesTbl = cfg and cfg.messages and cfg.messages.rules or nil
    local ruleCfg = rulesTbl and rulesTbl[eventRuleId] or nil
    local chatEnabled = (ruleCfg == nil) or (ruleCfg.enabled == true)
    local screenEnabled = chatEnabled and ((ruleCfg == nil) or (ruleCfg.screen ~= false))
    local targetTab = (ruleCfg and ruleCfg.target) or (defaultsMod and defaultsMod.EVENT_LOG_TAB) or 'Event Log'
    local color = (ruleCfg and ruleCfg.color) or msgtype.color or '#FFFFFF'

    if chatEnabled and gc and type(gc.addText) == 'function' then
      if targetTab == (defaultsMod and defaultsMod.EVENT_LOG_TAB or 'Event Log') then
        if consoleHooksMod and type(consoleHooksMod.ensureEventLogTab) == 'function' then
          consoleHooksMod.ensureEventLogTab(false)
        end
      end
      if gc.getTab and gc.getTab(targetTab) then
        local speak = cloneSpeakType(msgtype, color, false)
        gc.addText(text, speak, targetTab)
      end
    end
    if screenEnabled and msgtype.screenTarget then
      showOnScreen(tm, msgtype, text, chatEnabled and color or msgtype.color, false)
    end
    return
  end

  -- 3. Server Log -> routing, filtrowanie i kolorowanie wg reguly w cfg.messages.rules[ruleId] (niezaleznie czat i ekran)
  if msgtype.consoleTab == 'Server Log' then
    local srvRuleId = routerMod and routerMod.classifyServerLog(mode, text) or 'other_game'
    local rulesTbl = cfg and cfg.messages and cfg.messages.rules or nil
    local ruleCfg = rulesTbl and rulesTbl[srvRuleId] or nil
    local chatEnabled = (ruleCfg == nil) or (ruleCfg.enabled == true)
    local screenEnabled = chatEnabled and ((ruleCfg == nil) or (ruleCfg.screen ~= false))
    local targetTab = (ruleCfg and ruleCfg.target) or 'Server Log'
    local color = (ruleCfg and ruleCfg.color) or msgtype.color or '#FFFFFF'

    if chatEnabled and gc and type(gc.addText) == 'function' then
      if gc.getTab and gc.getTab(targetTab) then
        local speak = cloneSpeakType(msgtype, color, false)
        gc.addText(text, speak, targetTab)
      end
    end
    if screenEnabled and msgtype.screenTarget then
      showOnScreen(tm, msgtype, text, chatEnabled and color or msgtype.color, false)
    end
    return
  end

  -- 4. Pozostale tryby (Failure bez consoleTab, inne kanaly) -> bez zmian do oryginalu
  return origDisplayMessage(mode, text)
end

function M.setLootFormatter(formatterModule)
  lootFormatterMod = formatterModule
end

function M.install(settingsModule, routerModule, consoleHooksModule, defaultsModule)
  if installed then
    return
  end
  local tm = getTextMessageMod()
  if not tm or type(tm.displayMessage) ~= 'function' or type(tm.MessageTypes) ~= 'table' then
    g_logger.warning('[BarbelChat] Brak modules.game_textmessage.displayMessage — pominieto hook wiadomosci.')
    return
  end

  settingsMod = settingsModule
  routerMod = routerModule
  consoleHooksMod = consoleHooksModule
  defaultsMod = defaultsModule

  origDisplayMessage = tm.displayMessage
  wrapperDisplayMessage = function(mode, text)
    local ok, err = xpcall(function()
      handleDisplayMessage(mode, text)
    end, debug.traceback)
    if not ok then
      g_logger.error('[BarbelChat] Blad displayMessage:\n' .. tostring(err))
      return origDisplayMessage(mode, text)
    end
  end

  tm.displayMessage = wrapperDisplayMessage

  hookedModes = {}
  if type(unregisterMessageMode) == 'function' and type(registerMessageMode) == 'function' then
    for mode, _ in pairs(tm.MessageTypes) do
      if unregisterMessageMode(mode, origDisplayMessage) then
        registerMessageMode(mode, wrapperDisplayMessage)
        hookedModes[#hookedModes + 1] = mode
      end
    end
  end

  installed = true
end

function M.uninstall()
  if not installed then
    return
  end

  local tm = getTextMessageMod()
  if type(unregisterMessageMode) == 'function' and type(registerMessageMode) == 'function' then
    for i = 1, #hookedModes do
      local mode = hookedModes[i]
      if unregisterMessageMode(mode, wrapperDisplayMessage) then
        registerMessageMode(mode, origDisplayMessage)
      end
    end
  end
  hookedModes = {}

  if tm and tm.displayMessage == wrapperDisplayMessage then
    tm.displayMessage = origDisplayMessage
  end

  origDisplayMessage = nil
  wrapperDisplayMessage = nil
  settingsMod = nil
  routerMod = nil
  consoleHooksMod = nil
  defaultsMod = nil
  lootFormatterMod = nil
  installed = false
end

return M
