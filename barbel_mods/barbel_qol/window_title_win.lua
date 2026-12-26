-- Opcjonalny podmodul TYLKO dla Windows:
-- Ustawia tytul paska okna w formacie "<Serwer> • <Nick> <Level><SkrotProfesji>".
-- Na macOS jest calkowicie nieaktywny. Mozna bezpiecznie usunac ten plik w calosci.

local M = {}

local BULLET_UTF8 = ' \226\128\162 ' -- ' • '
local BULLET_ASCII = ' * '
local utf8TitleSupported = true
local playerConnected = false
local refreshEvent = nil

local function isWindows()
  if g_app and type(g_app.getOs) == 'function' then
    return g_app.getOs() == 'windows'
  end
  if g_platform and type(g_platform.getOSName) == 'function' then
    local name = g_platform.getOSName()
    return type(name) == 'string' and name:lower():find('windows', 1, true) ~= nil
  end
  return false
end

local function cancelRefreshEvent()
  if refreshEvent then
    removeEvent(refreshEvent)
    refreshEvent = nil
  end
end

local function getServerName()
  if BarbelLib and type(BarbelLib.getServerDisplayName) == 'function' then
    return BarbelLib.getServerDisplayName()
  end
  if g_game and type(g_game.getWorldName) == 'function' then
    local ok, w = pcall(g_game.getWorldName)
    if ok and type(w) == 'string' and w ~= '' then
      if w:upper() == 'XXXOTS' then
        return 'XXXOTS Long'
      end
      return 'XXXOTS ULTRA'
    end
  end
  return nil
end

local function getVocationShort(vocationId)
  if BarbelLib and type(BarbelLib.getVocationShort) == 'function' then
    return BarbelLib.getVocationShort(vocationId)
  end
  if type(translateVocation) == 'function' and type(vocationId) == 'number' then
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

local function restoreDefaultTitle()
  if not isWindows() then
    return
  end
  if g_window and type(g_window.setTitle) == 'function' then
    local appName = (g_app and type(g_app.getName) == 'function' and g_app.getName()) or 'XXXOTS'
    pcall(g_window.setTitle, appName)
  end
end

local function updateWindowTitle()
  if not isWindows() then
    return
  end
  if not g_window or type(g_window.setTitle) ~= 'function' then
    return
  end
  if not g_game or type(g_game.isOnline) ~= 'function' or not g_game.isOnline() then
    restoreDefaultTitle()
    return
  end

  local player = g_game.getLocalPlayer()
  if not player then
    return
  end

  local serverName = getServerName() or 'XXXOTS'
  local charName = g_game.getCharacterName()
  if not charName or charName == '' then
    charName = player:getName() or ''
  end

  local level = player:getLevel() or 0
  local vocShort = getVocationShort(player:getVocation())
  local suffix = (level > 0) and (tostring(level) .. vocShort) or vocShort

  local function buildTitle(sep)
    if charName ~= '' and suffix ~= '' then
      return serverName .. sep .. charName .. ' ' .. suffix
    elseif charName ~= '' then
      return serverName .. sep .. charName
    end
    return serverName
  end

  if utf8TitleSupported then
    local ok = pcall(g_window.setTitle, buildTitle(BULLET_UTF8))
    if ok then
      return
    end
    utf8TitleSupported = false
  end

  pcall(g_window.setTitle, buildTitle(BULLET_ASCII))
end

local function onPlayerStatChange()
  local ok, err = xpcall(updateWindowTitle, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL/WindowTitleWin] Blad aktualizacji tytulu:\n' .. tostring(err))
  end
end

function M.init()
  if not isWindows() then
    return
  end
  if not playerConnected and LocalPlayer then
    connect(LocalPlayer, {
      onLevelChange = onPlayerStatChange,
      onVocationChange = onPlayerStatChange,
    })
    playerConnected = true
  end
end

function M.onGameStart()
  if not isWindows() then
    return
  end
  cancelRefreshEvent()
  updateWindowTitle()
  refreshEvent = scheduleEvent(function()
    refreshEvent = nil
    updateWindowTitle()
  end, 150)
end

function M.onGameEnd()
  if not isWindows() then
    return
  end
  cancelRefreshEvent()
  restoreDefaultTitle()
end

function M.terminate()
  cancelRefreshEvent()
  if playerConnected and LocalPlayer then
    disconnect(LocalPlayer, {
      onLevelChange = onPlayerStatChange,
      onVocationChange = onPlayerStatChange,
    })
    playerConnected = false
  end
  restoreDefaultTitle()
end

return M
