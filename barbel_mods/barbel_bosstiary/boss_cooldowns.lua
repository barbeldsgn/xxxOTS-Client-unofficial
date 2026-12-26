-- Defensywne hooki dla okna Boss Cooldowns (modules.game_analyser):
--   - Show no CD on top w menu opcji (zawsze utrzymuje gotowych bossow na gorze)
--   - Hide pod PPM na wierszu bossa
--   - Przywroc wszystkie ukryte w menu opcji

local M = {}

local ctx = nil
local hooksInstalled = false

local origUpdateWindow = nil
local origCheckTicks = nil
local origOnBossExtra = nil
local wrapperUpdateWindow = nil
local wrapperCheckTicks = nil
local wrapperOnBossExtra = nil

local function getAnalyser()
  return modules and modules.game_analyser or nil
end

local function isWidgetReady(widget)
  if widget.type == 'nocd' then
    return true
  end
  if widget.tick ~= nil then
    return widget.tick <= 0
  end
  return false
end

local function compareWidgets(a, b, sortMode, noCdOnTop)
  if noCdOnTop then
    local aReady = isWidgetReady(a)
    local bReady = isWidgetReady(b)
    if aReady ~= bReady then
      return aReady
    end
  end

  local nameA = (a.name or ''):lower()
  local nameB = (b.name or ''):lower()

  if sortMode == 1 then
    if nameA == nameB then
      return (a.bossId or 0) < (b.bossId or 0)
    end
    return nameA < nameB
  end

  -- sortMode == 0 (by cooldown): w grupie gotowych sortuj alfabetycznie, z CD rosnaco po czasie
  if noCdOnTop and isWidgetReady(a) and isWidgetReady(b) then
    if nameA == nameB then
      return (a.bossId or 0) < (b.bossId or 0)
    end
    return nameA < nameB
  end

  local now = os.time()
  local farFuture = now + 60 * 365 * 60 * 24
  local aTick = a.tick or 0
  local bTick = b.tick or 0
  local acd = aTick > 0 and (now + aTick) or farFuture
  local bcd = bTick > 0 and (now + bTick) or farFuture

  if acd == bcd then
    if nameA == nameB then
      return (a.bossId or 0) < (b.bossId or 0)
    end
    return nameA < nameB
  end
  return acd < bcd
end

local function sortAndReorderWidgets(bc, force)
  if not bc or not bc.window or not bc.window.contentsPanel or not bc.window.contentsPanel.bosses then
    return
  end
  local list = bc.widgets
  if not list or #list <= 1 then
    return
  end

  local sortMode = bc.sort or 0
  local noCdOnTop = ctx and ctx.isShowNoCdOnTop() or false

  if not force then
    local needsSort = false
    for i = 1, #list - 1 do
      if compareWidgets(list[i + 1], list[i], sortMode, noCdOnTop) then
        needsSort = true
        break
      end
    end
    if not needsSort then
      return
    end
  end

  table.sort(list, function(a, b)
    return compareWidgets(a, b, sortMode, noCdOnTop)
  end)
  bc.window.contentsPanel.bosses:reorderChildren(list)
end

local function bindRightClickHide(bc)
  if not bc or not bc.widgets then
    return
  end
  for i = 1, #bc.widgets do
    local widget = bc.widgets[i]
    if widget and not widget.barbelRmbBound then
      widget.barbelRmbBound = true
      local origRelease = widget.onMouseRelease
      widget.onMouseRelease = function(self, mousePos, mouseButton)
        if mouseButton == MouseRightButton and self.bossId then
          local menu = g_ui.createWidget('PopupMenu')
          menu:setGameMenu(true)
          local labelName = self.name and self.name ~= '' and self.name or ('Boss #' .. tostring(self.bossId))
          menu:addOption(tr('Hide') .. ' ' .. labelName, function()
            if ctx and ctx.setBossHidden then
              ctx.setBossHidden(self.bossId, true)
            end
          end)
          menu:display(mousePos)
          return true
        end
        if origRelease then
          return origRelease(self, mousePos, mouseButton)
        end
        return false
      end
    end
  end
end

local function applyPreservedSearch(analyser, bc, prevSearch, prevText)
  if not bc or not bc.window or not bc.window.contentsPanel then
    return
  end
  local searchEdit = bc.window.contentsPanel.searchText
  if prevText and prevText ~= '' and searchEdit then
    searchEdit:setText(prevText, false)
  end
  bc.search = prevSearch or ''
  if bc.search ~= '' and analyser and type(analyser.checkBossSearch) == 'function' then
    analyser.checkBossSearch(bc.search)
  end
end

function M.refreshWindow()
  local analyser = getAnalyser()
  local bc = analyser and analyser.BossCooldown
  if not bc or not bc.window or not bc.window.contentsPanel then
    return
  end
  bc:updateWindow()
end

function M.init(sharedCtx)
  ctx = sharedCtx
  if hooksInstalled then
    return true
  end

  local analyser = getAnalyser()
  local bc = analyser and analyser.BossCooldown
  if not bc or type(bc.updateWindow) ~= 'function' or type(bc.checkTicks) ~= 'function' or type(analyser.onBossExtra) ~= 'function' then
    g_logger.warning('[BarbelBosstiary] Brak docelowych funkcji w modules.game_analyser.BossCooldown.')
    return false
  end

  origUpdateWindow = bc.updateWindow
  origCheckTicks = bc.checkTicks
  origOnBossExtra = analyser.onBossExtra

  wrapperUpdateWindow = function(self)
    if not self or not self.window or not self.window.contentsPanel then
      return origUpdateWindow(self)
    end

    local prevSearch = self.search or ''
    local prevText = self.window.contentsPanel.searchText and self.window.contentsPanel.searchText:getText() or ''
    local fullCooldown = self.cooldown or {}

    local filtered = {}
    for i = 1, #fullCooldown do
      local entry = fullCooldown[i]
      if not (ctx and ctx.isBossHidden(entry.bossId)) then
        filtered[#filtered + 1] = entry
      end
    end

    self.cooldown = filtered
    local ok, err = xpcall(function()
      origUpdateWindow(self)
    end, debug.traceback)
    self.cooldown = fullCooldown

    if not ok then
      g_logger.error('[BarbelBosstiary] Blad w BossCooldown.updateWindow:\n' .. tostring(err))
      return origUpdateWindow(self)
    end

    xpcall(function()
      sortAndReorderWidgets(self, true)
      bindRightClickHide(self)
      applyPreservedSearch(analyser, self, prevSearch, prevText)
    end, debug.traceback)
  end

  wrapperCheckTicks = function(self)
    local res = origCheckTicks(self)
    if ctx and ctx.isShowNoCdOnTop() then
      local ok, err = xpcall(function()
        sortAndReorderWidgets(self, false)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelBosstiary] Blad w BossCooldown.checkTicks:\n' .. tostring(err))
      end
    end
    return res
  end

  wrapperOnBossExtra = function(mousePosition)
    local ok, res = xpcall(function()
      if analyser.cancelNextRelease then
        analyser.cancelNextRelease = false
        return false
      end
      local player = g_game.getLocalPlayer()
      if not player then
        return false
      end

      local sortByCooldown = bc.sort == 0
      local sortByName = bc.sort == 1
      local showNoCd = ctx and ctx.isShowNoCdOnTop() or false
      local hiddenCount = ctx and ctx.getHiddenBossCount() or 0

      local menu = g_ui.createWidget('PopupMenu')
      menu:setGameMenu(true)
      menu:addCheckBox(tr('sort by cooldown'), sortByCooldown, function()
        bc.sort = 0
        bc:updateWindow()
      end)
      menu:addCheckBox(tr('sort by name'), sortByName, function()
        bc.sort = 1
        bc:updateWindow()
      end)
      menu:addSeparator()
      menu:addCheckBox(tr('Show no CD on top'), showNoCd, function()
        if ctx and ctx.setShowNoCdOnTop then
          ctx.setShowNoCdOnTop(not showNoCd)
        end
      end)

      if hiddenCount > 0 then
        menu:addSeparator()
        menu:addOption(string.format('Przywroc wszystkie ukryte (%d)', hiddenCount), function()
          if ctx and ctx.unhideAllBosses then
            ctx.unhideAllBosses()
          end
        end)
      end

      menu:display(mousePosition)
      return true
    end, debug.traceback)

    if ok then
      return res
    end
    g_logger.error('[BarbelBosstiary] Blad w onBossExtra:\n' .. tostring(res))
    return origOnBossExtra(mousePosition)
  end

  bc.updateWindow = wrapperUpdateWindow
  bc.checkTicks = wrapperCheckTicks
  analyser.onBossExtra = wrapperOnBossExtra
  hooksInstalled = true

  if g_game and g_game.isOnline and g_game.isOnline() then
    M.refreshWindow()
  end
  return true
end

function M.onGameStart()
  -- Po zalogowaniu setupCooldown wywola nasz wrapperUpdateWindow automatycznie
end

function M.onGameEnd()
end

function M.terminate()
  if hooksInstalled then
    local analyser = getAnalyser()
    local bc = analyser and analyser.BossCooldown
    if bc then
      if bc.updateWindow == wrapperUpdateWindow then
        bc.updateWindow = origUpdateWindow
      end
      if bc.checkTicks == wrapperCheckTicks then
        bc.checkTicks = origCheckTicks
      end
    end
    if analyser and analyser.onBossExtra == wrapperOnBossExtra then
      analyser.onBossExtra = origOnBossExtra
    end

    origUpdateWindow = nil
    origCheckTicks = nil
    origOnBossExtra = nil
    wrapperUpdateWindow = nil
    wrapperCheckTicks = nil
    wrapperOnBossExtra = nil
    hooksInstalled = false

    if bc and bc.window and bc.window.contentsPanel and g_game and g_game.isOnline and g_game.isOnline() then
      pcall(function() bc:updateWindow() end)
    end
  end
  ctx = nil
end

return M
