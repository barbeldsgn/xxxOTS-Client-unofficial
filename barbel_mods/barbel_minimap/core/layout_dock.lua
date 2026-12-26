-- Dokowanie minimapy nad 1-3 prawymi kolumnami paneli, margin-top i plynny resize w pionie

local M = {}

local COL_WIDTH = 176
local COL_GAP = 1
local MIN_HEIGHT = 120
local MAX_COLS = 3

local panelWidget = nil
local resizeHandle = nil
local expandLeftBtn = nil
local shrinkRightBtn = nil
local state = nil
local onSaveCallback = nil

local isExtendedView = false
local isFullscreen = false
local isHiddenByToggle = false
local dragStartY = nil
local dragStartHeight = nil
local layoutEvent = nil

local panelConnections = {}

local function getRightPanels()
  if not modules or not modules.game_interface then
    return nil, nil, nil
  end
  local mainRight = modules.game_interface.getMainRightPanel and modules.game_interface.getMainRightPanel() or nil
  local extraRight = modules.game_interface.getRightExtraPanel and modules.game_interface.getRightExtraPanel() or nil
  local thirdRight = modules.game_interface.getRightThirdPanel and modules.game_interface.getRightThirdPanel() or nil
  return mainRight, extraRight, thirdRight
end

local function isPanelActive(p)
  return p ~= nil and not p:isDestroyed() and p:isOn() and p:isExplicitlyVisible() and p:getWidth() > 0
end

local function getMaxHeight()
  local root = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  if root and root:getHeight() > 240 then
    return math.max(220, math.floor(root:getHeight() * 0.65))
  end
  return 520
end

local function clampHeight(h)
  local maxH = getMaxHeight()
  if h < MIN_HEIGHT then return MIN_HEIGHT end
  if h > maxH then return maxH end
  return math.floor(h)
end

local function getAvailableColumns()
  local mainRight, extraRight, thirdRight = getRightPanels()
  local count = 0
  if mainRight and not mainRight:isDestroyed() then
    count = 1
    if isPanelActive(extraRight) then
      count = 2
      if isPanelActive(thirdRight) then
        count = 3
      end
    end
  end
  return math.max(1, count)
end

local function resetAllMargins()
  local mainRight, extraRight, thirdRight = getRightPanels()
  if mainRight and not mainRight:isDestroyed() then
    mainRight:setMarginTop(0)
  end
  if extraRight and not extraRight:isDestroyed() then
    extraRight:setMarginTop(0)
  end
  if thirdRight and not thirdRight:isDestroyed() then
    thirdRight:setMarginTop(0)
  end
end

local function updateArrowButtons(effectiveCols, availableCols)
  if not expandLeftBtn or not shrinkRightBtn then
    return
  end

  local canExpand = (not isExtendedView) and (effectiveCols < math.min(MAX_COLS, availableCols))
  local canShrink = (not isExtendedView) and (effectiveCols > 1)

  expandLeftBtn:setVisible(canExpand)
  shrinkRightBtn:setVisible(canShrink)

  -- Gdy strzalka w lewo jest ukryta, dosun strzalke w prawo do lewej krawedzi
  shrinkRightBtn:breakAnchors()
  shrinkRightBtn:addAnchor(AnchorTop, 'parent', AnchorTop)
  shrinkRightBtn:setMarginTop(3)
  if canExpand then
    shrinkRightBtn:addAnchor(AnchorLeft, 'expandLeftButton', AnchorRight)
    shrinkRightBtn:setMarginLeft(2)
  else
    shrinkRightBtn:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    shrinkRightBtn:setMarginLeft(3)
  end
end

function M.applyLayout()
  if not panelWidget or panelWidget:isDestroyed() or not state then
    return
  end

  if isFullscreen then
    resetAllMargins()
    panelWidget:hide()
    return
  end

  if isExtendedView then
    resetAllMargins()
    local h = clampHeight(state.height)
    panelWidget:setWidth(COL_WIDTH)
    panelWidget:setHeight(h)
    panelWidget:setVisible(not isHiddenByToggle)
    updateArrowButtons(1, 1)
    return
  end

  local availableCols = getAvailableColumns()
  local effectiveCols = math.max(1, math.min(state.columns, math.min(MAX_COLS, availableCols)))
  local h = clampHeight(state.height)
  local w = (effectiveCols * COL_WIDTH) + ((effectiveCols - 1) * COL_GAP)

  panelWidget:setWidth(w)
  panelWidget:setHeight(h)
  panelWidget:show()
  panelWidget:raise()

  local mainRight, extraRight, thirdRight = getRightPanels()
  if mainRight and not mainRight:isDestroyed() then
    mainRight:setMarginTop(h)
  end
  if extraRight and not extraRight:isDestroyed() then
    extraRight:setMarginTop(effectiveCols >= 2 and h or 0)
  end
  if thirdRight and not thirdRight:isDestroyed() then
    thirdRight:setMarginTop(effectiveCols >= 3 and h or 0)
  end

  updateArrowButtons(effectiveCols, availableCols)
end

local function scheduleApply()
  if layoutEvent then
    removeEvent(layoutEvent)
    layoutEvent = nil
  end
  layoutEvent = scheduleEvent(function()
    layoutEvent = nil
    M.applyLayout()
  end, 15)
end

function M.expandLeft()
  if not state or isExtendedView then
    return
  end
  local maxNow = math.min(MAX_COLS, getAvailableColumns())
  if state.columns < maxNow then
    state.columns = state.columns + 1
    M.applyLayout()
    if onSaveCallback then onSaveCallback() end
  end
end

function M.shrinkRight()
  if not state or isExtendedView then
    return
  end
  local availableCols = getAvailableColumns()
  local effectiveCols = math.min(state.columns, availableCols)
  if effectiveCols > 1 then
    state.columns = effectiveCols - 1
    M.applyLayout()
    if onSaveCallback then onSaveCallback() end
  end
end

function M.setExtendedView(enabled)
  isExtendedView = enabled and true or false
  if not isExtendedView then
    isHiddenByToggle = false
  end
  M.applyLayout()
end

function M.setFullscreen(enabled)
  isFullscreen = enabled and true or false
  M.applyLayout()
end

function M.setHiddenByToggle(hidden)
  isHiddenByToggle = hidden and true or false
  M.applyLayout()
end

function M.isVisible()
  return panelWidget ~= nil and not panelWidget:isDestroyed() and panelWidget:isVisible()
end

local function connectPanelWatch(widget)
  if not widget or widget:isDestroyed() then
    return
  end
  local handler = {
    onGeometryChange = scheduleApply,
    onVisibilityChange = scheduleApply,
  }
  connect(widget, handler)
  panelConnections[#panelConnections + 1] = { widget = widget, handler = handler }
end

local function disconnectPanelWatches()
  for i = 1, #panelConnections do
    local entry = panelConnections[i]
    if entry.widget and not entry.widget:isDestroyed() then
      disconnect(entry.widget, entry.handler)
    end
  end
  panelConnections = {}
end

local function setupResizeHandle()
  if not resizeHandle then
    return
  end

  resizeHandle.onDragEnter = function(self, mousePos)
    dragStartY = mousePos.y
    dragStartHeight = panelWidget:getHeight()
    return true
  end

  resizeHandle.onDragMove = function(self, mousePos)
    if not dragStartY or not dragStartHeight or not state then
      return false
    end
    local deltaY = mousePos.y - dragStartY
    local newH = clampHeight(dragStartHeight + deltaY)
    if newH ~= state.height then
      state.height = newH
      M.applyLayout()
    end
    return true
  end

  resizeHandle.onDragLeave = function()
    dragStartY = nil
    dragStartHeight = nil
    if onSaveCallback then onSaveCallback() end
    return true
  end
end

function M.init(uiPanel, cfgState, saveCb)
  panelWidget = uiPanel
  state = cfgState
  onSaveCallback = saveCb

  isExtendedView = false
  isFullscreen = false
  isHiddenByToggle = false

  resizeHandle = panelWidget:recursiveGetChildById('resizeHandle')
  expandLeftBtn = panelWidget:recursiveGetChildById('expandLeftButton')
  shrinkRightBtn = panelWidget:recursiveGetChildById('shrinkRightButton')

  if expandLeftBtn then
    expandLeftBtn.onClick = function() M.expandLeft() end
  end
  if shrinkRightBtn then
    shrinkRightBtn.onClick = function() M.shrinkRight() end
  end

  setupResizeHandle()

  local root = modules.game_interface and modules.game_interface.getRootPanel and modules.game_interface.getRootPanel()
  local mainRight, extraRight, thirdRight = getRightPanels()
  connectPanelWatch(root)
  connectPanelWatch(mainRight)
  connectPanelWatch(extraRight)
  connectPanelWatch(thirdRight)

  M.applyLayout()
  scheduleApply()
end

function M.terminate()
  if layoutEvent then
    removeEvent(layoutEvent)
    layoutEvent = nil
  end
  disconnectPanelWatches()
  resetAllMargins()

  panelWidget = nil
  resizeHandle = nil
  expandLeftBtn = nil
  shrinkRightBtn = nil
  state = nil
  onSaveCallback = nil
  dragStartY = nil
  dragStartHeight = nil
end

return M
