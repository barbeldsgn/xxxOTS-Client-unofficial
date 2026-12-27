-- Sekcja Misc. -> Screenshots (2-kolumnowe zdarzenia, ukryte opcje PvP na XXXOTS Long).

local M = {}

local PVP_EVENT_KEYS = {
  DeathPvP = true,
  PlayerKill = true,
  PlayerKillAssist = true,
  PlayerAttacking = true,
}

local eventCheckboxes = {}
local eventOptCache = {}
local eventsContainerRef = nil

local function getEventOpt(shotMgr, key)
  local opt = eventOptCache[key]
  if not opt then
    opt = {
      id = key,
      get = function() return shotMgr.getEventEnabled(key) end,
      set = function(v) shotMgr.setEventEnabled(key, v) end,
    }
    eventOptCache[key] = opt
  end
  return opt
end

local function shouldHidePvpEvents()
  if BarbelLib and type(BarbelLib.isUltra) == 'function' then
    return not BarbelLib.isUltra()
  end
  return true
end

local function getVisibleEvents(shotMgr)
  local hidePvp = shouldHidePvpEvents()
  local list = {}
  for i = 1, #shotMgr.EVENTS do
    local ev = shotMgr.EVENTS[i]
    if not (hidePvp and PVP_EVENT_KEYS[ev.key]) then
      list[#list + 1] = ev
    end
  end
  return list
end

local function refreshEventCheckboxes(shotMgr, draftMgr)
  local enabled = draftMgr and (draftMgr.getValue('enableScreenshots') == true) or shotMgr.isEnabled()
  if eventsContainerRef and not eventsContainerRef:isDestroyed() then
    eventsContainerRef:setEnabled(enabled)
  end
  for key, cb in pairs(eventCheckboxes) do
    if cb and not cb:isDestroyed() then
      local val = draftMgr and (draftMgr.getValue(getEventOpt(shotMgr, key)) == true) or shotMgr.getEventEnabled(key)
      cb:setChecked(val)
    end
  end
end

function M.register(registry, shotMgr, draftMgr, cardRenderer)
  if not registry or not shotMgr then return end

  registry.registerSubcategory({
    id = 'misc_screenshots',
    owner = 'barbel_options',
    categoryId = 'misc',
    label = 'Screenshots',
    order = 10,
  })

  registry.registerGroup({
    id = 'shot_capture',
    owner = 'barbel_options',
    targetId = 'misc_screenshots',
    title = 'Capture Mode & Folder',
    order = 10,
  })

  registry.registerOption({
    id = 'onlyCaptureGameWindow',
    owner = 'barbel_options',
    groupId = 'shot_capture',
    type = 'checkbox',
    label = 'Only capture game window',
    tooltip = 'Captures only the game map viewport instead of the entire client window.',
    order = 10,
    get = shotMgr.isMapOnly,
    set = shotMgr.setMapOnly,
  })

  registry.registerOption({
    id = 'enableScreenshots',
    owner = 'barbel_options',
    groupId = 'shot_capture',
    type = 'checkbox',
    label = 'Enable auto screenshots',
    tooltip = 'Automatically takes screenshots for the selected in-game events.',
    order = 20,
    get = shotMgr.isEnabled,
    set = function(val)
      shotMgr.setEnabled(val)
    end,
  })

  registry.registerOption({
    id = 'openScreenshotsFolderBtn',
    owner = 'barbel_options',
    groupId = 'shot_capture',
    type = 'button',
    label = 'Screenshots folder',
    buttonText = 'Open Folder',
    immediate = true,
    order = 30,
    onClick = function()
      shotMgr.openFolder()
    end,
  })

  registry.registerOption({
    id = 'takeTestScreenshotBtn',
    owner = 'barbel_options',
    groupId = 'shot_capture',
    type = 'button',
    label = 'Verify PNG capture now',
    buttonText = 'Take Test Screenshot',
    immediate = true,
    order = 40,
    onClick = function()
      shotMgr.takeScreenshot('Test', true)
    end,
  })

  registry.registerOption({
    id = 'resetScreenshotEventsBtn',
    owner = 'barbel_options',
    groupId = 'shot_capture',
    type = 'button',
    label = 'Restore default event triggers',
    buttonText = 'Reset Events',
    immediate = true,
    order = 50,
    onClick = function()
      local visible = getVisibleEvents(shotMgr)
      for i = 1, #visible do
        local ev = visible[i]
        if draftMgr then
          draftMgr.setDraft(getEventOpt(shotMgr, ev.key), ev.default)
        else
          shotMgr.setEventEnabled(ev.key, ev.default)
        end
      end
      refreshEventCheckboxes(shotMgr, draftMgr)
    end,
  })

  registry.registerGroup({
    id = 'shot_events',
    owner = 'barbel_options',
    targetId = 'misc_screenshots',
    title = 'Auto-Screenshot Events',
    order = 20,
  })

  registry.registerOption({
    id = 'shot_events_grid',
    owner = 'barbel_options',
    groupId = 'shot_events',
    type = 'custom',
    order = 10,
    dependsOn = { key = 'enableScreenshots', equals = true },
    refresh = function()
      refreshEventCheckboxes(shotMgr, draftMgr)
    end,
    build = function(parent)
      eventCheckboxes = {}
      local visible = getVisibleEvents(shotMgr)
      local rowsPerCol = math.ceil(#visible / 2)
      local rowH = 22
      local totalH = rowsPerCol * rowH

      local container = g_ui.createWidget('Panel', parent)
      container:setHeight(totalH)
      eventsContainerRef = container

      local leftCol = g_ui.createWidget('Panel', container)
      leftCol:addAnchor(AnchorTop, 'parent', AnchorTop)
      leftCol:addAnchor(AnchorBottom, 'parent', AnchorBottom)
      leftCol:addAnchor(AnchorLeft, 'parent', AnchorLeft)
      leftCol:addAnchor(AnchorRight, 'parent', AnchorHorizontalCenter)
      leftCol:setMarginRight(6)

      local rightCol = g_ui.createWidget('Panel', container)
      rightCol:addAnchor(AnchorTop, 'parent', AnchorTop)
      rightCol:addAnchor(AnchorBottom, 'parent', AnchorBottom)
      rightCol:addAnchor(AnchorLeft, 'parent', AnchorHorizontalCenter)
      rightCol:addAnchor(AnchorRight, 'parent', AnchorRight)
      rightCol:setMarginLeft(6)

      for i = 1, #visible do
        local ev = visible[i]
        local isLeft = (i <= rowsPerCol)
        local col = isLeft and leftCol or rightCol
        local idxInCol = isLeft and (i - 1) or (i - rowsPerCol - 1)

        local cb = g_ui.createWidget('QtCheckBox', col)
        cb:setText(ev.label)
        cb:setColor('#dfdfdf')
        cb:setHeight(16)
        cb:setTextOffset({ x = 18, y = -1 })
        cb:addAnchor(AnchorTop, 'parent', AnchorTop)
        cb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        cb:addAnchor(AnchorRight, 'parent', AnchorRight)
        cb:setMarginTop(idxInCol * rowH + 2)

        local optObj = getEventOpt(shotMgr, ev.key)
        local cur = draftMgr and (draftMgr.getValue(optObj) == true) or shotMgr.getEventEnabled(ev.key)
        cb:setChecked(cur)

        cb.onCheckChange = function(_, checked)
          if draftMgr then
            draftMgr.setDraft(optObj, checked)
          else
            shotMgr.setEventEnabled(ev.key, checked)
          end
        end

        eventCheckboxes[ev.key] = cb
      end

      return container
    end,
  })
end

return M
