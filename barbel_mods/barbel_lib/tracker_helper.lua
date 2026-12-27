-- Wspolny helper UI i defensywnych hookow dla Bestiary Tracker oraz Bosstiary Tracker.
-- Referencyjnie zliczany: barbel_bestiary i barbel_bosstiary moga sie niezaleznie wlaczac i przeladowywac.

local M = {}

local SEGMENT_WIDTH = 44
local ORIG_SEGMENT_WIDTH = 54
local NAME_MAX_LEN = 20
local SHIFTED_CONTENTS_MARGIN_TOP = 24

local activeKinds = {}
local raceNameCache = {}
local searchStyleLoaded = false

local hooksInstalled = false
local origSetBestiaryProgress = nil
local origOnParseCyclopediaTracker = nil
local origLoadTrackerFilters = nil
local wrapperSetBestiaryProgress = nil
local wrapperOnParseCyclopediaTracker = nil
local wrapperLoadTrackerFilters = nil

local function getCyclopediaModule()
  return modules and modules.game_cyclopedia or nil
end

local function getTrackerWindow(kind)
  local mod = getCyclopediaModule()
  if not mod then
    return nil
  end
  if kind == 'bosstiary' then
    return mod.trackerMiniWindowBosstiary
  end
  return mod.trackerMiniWindow
end

local function getFullRaceName(raceId)
  raceId = tonumber(raceId)
  if not raceId then
    return ''
  end
  local cached = raceNameCache[raceId]
  if cached then
    return cached
  end
  if g_things and type(g_things.getRaceData) == 'function' then
    local race = g_things.getRaceData(raceId)
    if race and type(race.name) == 'string' and race.name ~= '' then
      raceNameCache[raceId] = race.name
      return race.name
    end
  end
  return ''
end

local function unbindWalkKeys()
  local gameWalk = modules and modules.game_walk
  if not gameWalk then
    return
  end
  gameWalk.unbindWalkKey('W')
  gameWalk.unbindWalkKey('D')
  gameWalk.unbindWalkKey('S')
  gameWalk.unbindWalkKey('A')
  gameWalk.unbindWalkKey('E')
  gameWalk.unbindWalkKey('Q')
  gameWalk.unbindWalkKey('C')
  gameWalk.unbindWalkKey('Z')
  gameWalk.unbindTurnKey('Control+W')
  gameWalk.unbindTurnKey('Control+D')
  gameWalk.unbindTurnKey('Control+S')
  gameWalk.unbindTurnKey('Control+A')
end

local function bindWalkKeys()
  local gameWalk = modules and modules.game_walk
  if not gameWalk then
    return
  end
  gameWalk.bindWalkKey('W', North)
  gameWalk.bindWalkKey('D', East)
  gameWalk.bindWalkKey('S', South)
  gameWalk.bindWalkKey('A', West)
  gameWalk.bindWalkKey('E', NorthEast)
  gameWalk.bindWalkKey('Q', NorthWest)
  gameWalk.bindWalkKey('C', SouthEast)
  gameWalk.bindWalkKey('Z', SouthWest)
  gameWalk.bindTurnKey('Control+W', North)
  gameWalk.bindTurnKey('Control+D', East)
  gameWalk.bindTurnKey('Control+S', South)
  gameWalk.bindTurnKey('Control+A', West)
end

local function setPhantomTree(widget, value)
  if not widget then
    return
  end
  widget:setPhantom(value)
  local children = widget:getChildren()
  if children then
    for i = 1, #children do
      children[i]:setPhantom(value)
    end
  end
end

local function applySearchToRow(kind, row)
  local state = activeKinds[kind]
  if not state or not row then
    return
  end
  local query = state.searchText
  if not query or query == '' then
    row:setVisible(true)
    return
  end
  local fullName = getFullRaceName(row.trackerRaceId)
  if fullName == '' and row.label then
    fullName = row.label:getText() or ''
  end
  local matched = string.find(fullName:lower(), query:lower(), 1, true) ~= nil
  row:setVisible(matched)
end

local function applySearchFilter(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end
  local window = getTrackerWindow(kind)
  local panel = window and window.contentsPanel
  if not panel then
    return
  end
  local layout = panel:getLayout()
  if layout then
    layout:disableUpdates()
  end
  local children = panel:getChildren()
  for i = 1, #children do
    local child = children[i]
    if child.trackerRaceId ~= nil then
      applySearchToRow(kind, child)
    end
  end
  if layout then
    layout:enableUpdates()
    layout:update()
  end
end

local function cancelSearchReapply(state)
  if state and state.reapplyEvent then
    removeEvent(state.reapplyEvent)
    state.reapplyEvent = nil
  end
end

local function scheduleSearchReapply(kind, delay)
  local state = activeKinds[kind]
  if not state then
    return
  end
  cancelSearchReapply(state)
  state.reapplyEvent = scheduleEvent(function()
    if activeKinds[kind] then
      activeKinds[kind].reapplyEvent = nil
      applySearchFilter(kind)
    end
  end, delay or 80)
end

local function styleTrackerRow(row, kind, killCount, thirdGoal)
  if not row then
    return
  end

  local b1 = row:getChildById('ProgressBorder1')
  local b2 = row:getChildById('ProgressBorder2')
  local b3 = row:getChildById('ProgressBorder3')

  if b1 then b1:setWidth(SEGMENT_WIDTH) end
  if b2 then b2:setWidth(SEGMENT_WIDTH) end
  if b3 then b3:setWidth(SEGMENT_WIDTH) end

  local killsLabel = row:getChildById('kills')
  if killsLabel then
    killsLabel:setVisible(false)
    killsLabel:setPhantom(true)
  end

  local centerLabel = row:getChildById('barbelCenterKills')
  if not centerLabel and b2 then
    centerLabel = g_ui.createWidget('Label', row)
    centerLabel:setId('barbelCenterKills')
    centerLabel:setFont('Verdana Bold-11px')
    centerLabel:setColor('#ffffff')
    centerLabel:setTextAutoResize(true)
    centerLabel:setPhantom(true)
    centerLabel:addAnchor(AnchorHorizontalCenter, 'ProgressBorder2', AnchorHorizontalCenter)
    centerLabel:addAnchor(AnchorVerticalCenter, 'ProgressBorder2', AnchorVerticalCenter)
  end
  if centerLabel then
    centerLabel:setText(tostring(killCount) .. '/' .. tostring(thirdGoal))
    centerLabel:setVisible(true)
    centerLabel:raise()
  end

  -- Pelna nazwa z g_things (nie z przycietego juz widget.label)
  local fullName = getFullRaceName(row.trackerRaceId)
  if fullName ~= '' then
    local label = row:getChildById('label')
    if label then
      label:setTextOverflowLength(NAME_MAX_LEN)
      label:setText(fullName)
      row.trackerNameLength = NAME_MAX_LEN
    end
    row:setTooltip(fullName)
  end

  if not row.barbelStyled then
    row.barbelStyled = true
    row:setPhantom(false)

    setPhantomTree(row:getChildById('creature'), true)
    setPhantomTree(row:getChildById('spacer'), true)
    setPhantomTree(row:getChildById('label'), true)
    setPhantomTree(killsLabel, true)
    setPhantomTree(b1, true)
    setPhantomTree(b2, true)
    setPhantomTree(b3, true)
    setPhantomTree(row:getChildById('killsBar2'), true)
    setPhantomTree(row:getChildById('ProgressBack33'), true)
    setPhantomTree(row:getChildById('ProgressBack55'), true)

    row.barbelOrigOnMouseRelease = row.onMouseRelease
    row.onMouseRelease = function(widget, mousePos, mouseButton)
      local mod = getCyclopediaModule()
      if mod and type(mod.onTrackerClick) == 'function' then
        local ok, res = xpcall(function()
          return mod.onTrackerClick(widget, mousePos, mouseButton)
        end, debug.traceback)
        if ok then
          return res
        end
        g_logger.error('[BarbelTrackerHelper] Blad onTrackerClick:\n' .. tostring(res))
      end
      return false
    end
  end

  applySearchToRow(kind, row)
end

local function restoreTrackerRow(row)
  if not row or not row.barbelStyled then
    return
  end

  local b1 = row:getChildById('ProgressBorder1')
  local b2 = row:getChildById('ProgressBorder2')
  local b3 = row:getChildById('ProgressBorder3')
  if b1 then b1:setWidth(ORIG_SEGMENT_WIDTH) end
  if b2 then b2:setWidth(ORIG_SEGMENT_WIDTH) end
  if b3 then b3:setWidth(ORIG_SEGMENT_WIDTH) end

  local killsLabel = row:getChildById('kills')
  if killsLabel then
    killsLabel:setVisible(true)
    killsLabel:setPhantom(false)
  end

  local centerLabel = row:getChildById('barbelCenterKills')
  if centerLabel then
    centerLabel:destroy()
  end

  setPhantomTree(row:getChildById('spacer'), false)
  setPhantomTree(row:getChildById('label'), false)
  setPhantomTree(b1, false)
  setPhantomTree(b2, false)
  setPhantomTree(b3, false)

  row.onMouseRelease = row.barbelOrigOnMouseRelease
  row.barbelOrigOnMouseRelease = nil
  row.barbelStyled = nil
  row.trackerValues = nil
  row.trackerNameLength = nil
  row:removeTooltip()
  row:setVisible(true)
end

local function ensureSearchStyleLoaded()
  if searchStyleLoaded then
    return true
  end
  local candidates = {
    '/mods/barbel_mods/barbel_lib/tracker_search',
    '/barbel_mods/barbel_lib/tracker_search',
  }
  for i = 1, #candidates do
    if g_resources.fileExists(candidates[i] .. '.otui') then
      g_ui.importStyle(candidates[i])
      searchStyleLoaded = true
      return true
    end
  end
  g_logger.error('[BarbelTrackerHelper] Nie znaleziono tracker_search.otui')
  return false
end

local function attachSearchBar(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end
  local window = getTrackerWindow(kind)
  if not window then
    return
  end
  if state.window == window and state.searchBox and not state.searchBox:isDestroyed() then
    return
  end

  if not ensureSearchStyleLoaded() then
    return
  end

  -- Sprzatnij ewentualna stara instancje po :reload()
  local existing = window:getChildById('barbelSearchBox')
  if existing then
    existing:destroy()
  end

  local contentsPanel = window:getChildById('contentsPanel')
  if not contentsPanel then
    g_logger.warning('[BarbelTrackerHelper] Brak contentsPanel w oknie: ' .. kind)
    return
  end

  local searchEdit = g_ui.createWidget('BarbelTrackerSearchBar', window)
  local clearBtn = searchEdit:getChildById('clearSearchButton')

  if clearBtn then
    clearBtn.onClick = function()
      searchEdit:setText('', false)
      state.searchText = ''
      applySearchFilter(kind)
      return true
    end
  end

  searchEdit.onTextChange = function(_, text)
    state.searchText = text or ''
    applySearchFilter(kind)
  end

  searchEdit.onFocusChange = function(_, focused)
    if focused then
      state.focusUnbound = true
      unbindWalkKeys()
    elseif state.focusUnbound then
      state.focusUnbound = false
      bindWalkKeys()
    end
  end

  local origKeyPress = searchEdit.onKeyPress
  searchEdit.onKeyPress = function(widget, keyCode, keyboardModifiers)
    if keyCode == KeyEscape then
      local parent = widget:getParent()
      if parent and type(parent.focusChild) == 'function' then
        parent:focusChild(nil)
      end
      if state.focusUnbound then
        state.focusUnbound = false
        bindWalkKeys()
      end
      return true
    end
    if not state.focusUnbound then
      state.focusUnbound = true
      unbindWalkKeys()
    end
    if origKeyPress then
      return origKeyPress(widget, keyCode, keyboardModifiers)
    end
    return false
  end

  -- Przesun contentsPanel ponizej paska wyszukiwania (scrollbar zostaje na samej gorze jak w Boss Cooldowns)
  state.origContentsMarginTop = contentsPanel:getMarginTop()
  contentsPanel:setMarginTop(SHIFTED_CONTENTS_MARGIN_TOP)

  -- Powiaz widocznosc paska ze stanem zminimalizowania MiniWindow
  searchEdit:setVisible(not window:isOn())
  local miniCallbacks = {
    onMinimize = function()
      if searchEdit and not searchEdit:isDestroyed() then
        searchEdit:clearFocus()
        if state.focusUnbound then
          state.focusUnbound = false
          bindWalkKeys()
        end
        searchEdit:setVisible(false)
      end
    end,
    onMaximize = function()
      if searchEdit and not searchEdit:isDestroyed() then
        searchEdit:setVisible(true)
      end
    end,
  }
  connect(window, miniCallbacks)

  state.window = window
  state.searchBox = searchEdit
  state.searchEdit = searchEdit
  state.miniCallbacks = miniCallbacks
end

local function detachSearchBar(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end

  if state.focusUnbound then
    state.focusUnbound = false
    bindWalkKeys()
  end

  local window = state.window or getTrackerWindow(kind)
  if window and not window:isDestroyed() then
    if state.miniCallbacks then
      disconnect(window, state.miniCallbacks)
      state.miniCallbacks = nil
    end

    local contentsPanel = window:getChildById('contentsPanel')
    if contentsPanel then
      contentsPanel:setMarginTop(state.origContentsMarginTop or -2)
    end
  end

  if state.searchBox and not state.searchBox:isDestroyed() then
    state.searchBox:destroy()
  end
  state.searchBox = nil
  state.searchEdit = nil
  state.window = nil
  state.searchText = ''
end

local function ensureDefaultSortForCurrentChar(kind, filters)
  local state = activeKinds[kind]
  if not state or not state.opts then
    return filters
  end
  local char = g_game and g_game.getCharacterName and g_game.getCharacterName()
  if not char or #char == 0 then
    return filters
  end
  if type(state.opts.isSortInitialized) ~= 'function' or state.opts.isSortInitialized(char) then
    return filters
  end

  local defaultSort = {
    sortByName = false,
    ShortByPercentage = true,
    sortByKills = false,
    sortByAscending = false,
    sortByDescending = true,
  }

  local filterKey = kind == 'bosstiary' and 'bosstiaryTracker' or 'bestiaryTracker'
  local charFilterKey = string.format('%s_%s', filterKey, char)
  g_settings.mergeNode(charFilterKey, {
    filters = defaultSort,
    character = char,
  })

  if type(state.opts.markSortInitialized) == 'function' then
    state.opts.markSortInitialized(char)
  end

  return defaultSort
end

local function hasAnyActiveKind()
  for _ in pairs(activeKinds) do
    return true
  end
  return false
end

local function installHooks()
  if hooksInstalled then
    return true
  end

  local mod = getCyclopediaModule()
  local cyc = mod and mod.Cyclopedia
  if not cyc or type(cyc.SetBestiaryProgress) ~= 'function' or type(cyc.onParseCyclopediaTracker) ~= 'function' then
    g_logger.warning('[BarbelTrackerHelper] Brak docelowych funkcji w modules.game_cyclopedia.Cyclopedia.')
    return false
  end

  origSetBestiaryProgress = cyc.SetBestiaryProgress
  origOnParseCyclopediaTracker = cyc.onParseCyclopediaTracker
  origLoadTrackerFilters = cyc.loadTrackerFilters

  wrapperSetBestiaryProgress = function(fit, firstBar, secondBar, thirdBar, killCount, firstGoal, secondGoal, thirdGoal)
    local parent = firstBar and firstBar:getParent()
    local isTrackerRow = firstBar and firstBar:getId() == 'killsBar2' and parent and parent.trackerRaceId ~= nil
    if isTrackerRow then
      local kind = parent.trackerType == 1 and 'bosstiary' or 'bestiary'
      if activeKinds[kind] then
        local ok, err = xpcall(function()
          styleTrackerRow(parent, kind, killCount, thirdGoal)
          origSetBestiaryProgress(SEGMENT_WIDTH, firstBar, secondBar, thirdBar, killCount, firstGoal, secondGoal, thirdGoal)
          local centerLabel = parent:getChildById('barbelCenterKills')
          if centerLabel then
            centerLabel:raise()
          end
        end, debug.traceback)
        if ok then
          return
        end
        g_logger.error('[BarbelTrackerHelper] Blad w SetBestiaryProgress:\n' .. tostring(err))
      end
    end
    return origSetBestiaryProgress(fit, firstBar, secondBar, thirdBar, killCount, firstGoal, secondGoal, thirdGoal)
  end

  wrapperOnParseCyclopediaTracker = function(trackerType, data)
    local kind = trackerType == 1 and 'bosstiary' or 'bestiary'
    if activeKinds[kind] then
      xpcall(function()
        attachSearchBar(kind)
        ensureDefaultSortForCurrentChar(kind)
      end, debug.traceback)
    end

    local res = origOnParseCyclopediaTracker(trackerType, data)

    if activeKinds[kind] then
      scheduleSearchReapply(kind, 90)
    end
    return res
  end

  if type(origLoadTrackerFilters) == 'function' then
    wrapperLoadTrackerFilters = function(trackerType)
      local filters = origLoadTrackerFilters(trackerType)
      if activeKinds[trackerType] then
        local ok, updated = xpcall(function()
          return ensureDefaultSortForCurrentChar(trackerType, filters)
        end, debug.traceback)
        if ok and updated then
          return updated
        end
        if not ok then
          g_logger.error('[BarbelTrackerHelper] Blad w loadTrackerFilters:\n' .. tostring(updated))
        end
      end
      return filters
    end
    cyc.loadTrackerFilters = wrapperLoadTrackerFilters
  end

  cyc.SetBestiaryProgress = wrapperSetBestiaryProgress
  cyc.onParseCyclopediaTracker = wrapperOnParseCyclopediaTracker
  hooksInstalled = true
  return true
end

local function uninstallHooks()
  if not hooksInstalled then
    return
  end

  local mod = getCyclopediaModule()
  local cyc = mod and mod.Cyclopedia
  if cyc then
    if cyc.SetBestiaryProgress == wrapperSetBestiaryProgress then
      cyc.SetBestiaryProgress = origSetBestiaryProgress
    end
    if cyc.onParseCyclopediaTracker == wrapperOnParseCyclopediaTracker then
      cyc.onParseCyclopediaTracker = origOnParseCyclopediaTracker
    end
    if wrapperLoadTrackerFilters and cyc.loadTrackerFilters == wrapperLoadTrackerFilters then
      cyc.loadTrackerFilters = origLoadTrackerFilters
    end
  end

  origSetBestiaryProgress = nil
  origOnParseCyclopediaTracker = nil
  origLoadTrackerFilters = nil
  wrapperSetBestiaryProgress = nil
  wrapperOnParseCyclopediaTracker = nil
  wrapperLoadTrackerFilters = nil
  hooksInstalled = false
end

local function forceRestyleExistingRows(kind)
  local window = getTrackerWindow(kind)
  local panel = window and window.contentsPanel
  if not panel then
    return
  end
  local children = panel:getChildren()
  for i = 1, #children do
    local row = children[i]
    if row.trackerRaceId ~= nil then
      row.trackerValues = nil
      row.trackerNameLength = nil
    end
  end
  local mod = getCyclopediaModule()
  if mod and mod.Cyclopedia and type(mod.Cyclopedia.refreshTracker) == 'function' then
    mod.Cyclopedia.refreshTracker(kind)
  end
end

function M.enable(kind, opts)
  if kind ~= 'bestiary' and kind ~= 'bosstiary' then
    return false
  end

  activeKinds[kind] = {
    opts = opts or {},
    searchText = '',
    searchBox = nil,
    searchEdit = nil,
    window = nil,
    miniCallbacks = nil,
    reapplyEvent = nil,
    focusUnbound = false,
  }

  if not installHooks() then
    activeKinds[kind] = nil
    return false
  end

  attachSearchBar(kind)
  if g_game and g_game.isOnline and g_game.isOnline() then
    ensureDefaultSortForCurrentChar(kind)
    forceRestyleExistingRows(kind)
  end
  return true
end

function M.onGameStart(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end
  state.searchText = ''
  -- Opoznione podpiecie po onGameStart game_cyclopedia (utworzenie trackerMiniWindow i ladowanie filtrow)
  cancelSearchReapply(state)
  state.reapplyEvent = scheduleEvent(function()
    if not activeKinds[kind] then
      return
    end
    activeKinds[kind].reapplyEvent = nil
    attachSearchBar(kind)
    ensureDefaultSortForCurrentChar(kind)
    forceRestyleExistingRows(kind)
  end, 150)
end

function M.onGameEnd(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end
  cancelSearchReapply(state)
  if state.focusUnbound then
    state.focusUnbound = false
    bindWalkKeys()
  end
  state.searchText = ''
  if state.searchEdit and not state.searchEdit:isDestroyed() then
    state.searchEdit:setText('')
  end
end

function M.disable(kind)
  local state = activeKinds[kind]
  if not state then
    return
  end

  cancelSearchReapply(state)

  local window = state.window or getTrackerWindow(kind)
  local panel = window and window.contentsPanel
  if panel then
    local children = panel:getChildren()
    for i = 1, #children do
      restoreTrackerRow(children[i])
    end
  end

  detachSearchBar(kind)
  activeKinds[kind] = nil

  if not hasAnyActiveKind() then
    uninstallHooks()
  end

  local mod = getCyclopediaModule()
  if mod and mod.Cyclopedia and type(mod.Cyclopedia.refreshTracker) == 'function' then
    pcall(mod.Cyclopedia.refreshTracker, kind)
  end
end

function M.terminateAll()
  M.disable('bestiary')
  M.disable('bosstiary')
  raceNameCache = {}
end

return M
