-- Lewy panel boczny Categories + kontekstowy Equipable Filter dla barbel_stash.

local M = {}

local CATEGORIES = {
  { id = 'all',     label = 'All',               icon = 2854,  equipable = false },
  {
    id = 'weapons', label = 'Weapons',           icon = 3264,  equipable = true, expandable = true,
    children = {
      { id = 20, label = 'Swords',        icon = 3264,  equipable = true },
      { id = 17, label = 'Axes',          icon = 3274,  equipable = true },
      { id = 18, label = 'Clubs',         icon = 3270,  equipable = true },
      { id = 21, label = 'Rods & Wands',  icon = 3074,  equipable = true },
      { id = 19, label = 'Distance',      icon = 3350,  equipable = true },
      { id = 16, label = 'Ammunition',    icon = 3447,  equipable = true },
      { id = 27, label = 'Fist Weapons',  icon = 50157, equipable = true },
    },
  },
  { id = 13, label = 'Shields',           icon = 3412,  equipable = true },
  { id = 8,  label = 'Legs',              icon = 3372,  equipable = true },
  { id = 1,  label = 'Armor',             icon = 3357,  equipable = true },
  { id = 7,  label = 'Helmets',           icon = 3351,  equipable = true },
  { id = 3,  label = 'Boots',             icon = 3552,  equipable = true },
  { id = 25, label = 'Quivers',           icon = 35562, equipable = true },
  { id = 11, label = 'Rings',             icon = 3004,  equipable = true },
  { id = 2,  label = 'Amulets',           icon = 3054,  equipable = true },
  { id = 12, label = 'Runes',             icon = 3155,  equipable = false },
  { id = 10, label = 'Potions',           icon = 236,   equipable = false },
  { id = 24, label = 'Creature Products', icon = 5894,  equipable = false },
  { id = 5,  label = 'Decoration',        icon = 2995,  equipable = false },
  { id = 4,  label = 'Containers',        icon = 2854,  equipable = false },
  { id = 6,  label = 'Food',              icon = 3577,  equipable = false },
  { id = 14, label = 'Tools',             icon = 3457,  equipable = false },
  { id = 15, label = 'Valuables',         icon = 3035,  equipable = false },
  { id = 26, label = 'Soul Cores',        icon = 37110, equipable = false },
  { id = 9,  label = 'Others',            icon = 3031,  equipable = false },
}

local ctx = nil
local panel = nil
local listWidget = nil
local frameWidget = nil
local equipableBox = nil
local myVocCheck = nil
local myLvlCheck = nil
local minLvlEdit = nil
local maxLvlEdit = nil
local levelLabel = nil
local toLabel = nil

local rowById = {}
local weaponChildRows = {}
local weaponsArrow = nil
local weaponsExpanded = true
local selectedCategoryId = 'all'
local selectedIsEquipable = false
local suppressSync = false
local levelDebounce = nil

local function cancelLevelDebounce()
  if levelDebounce then
    removeEvent(levelDebounce)
    levelDebounce = nil
  end
end

local function defocusEdit(edit)
  if not edit or edit:isDestroyed() then
    return
  end
  if edit.clearFocus then
    edit:clearFocus()
  elseif edit.setFocused then
    edit:setFocused(false)
  end
  if ctx and ctx.focusMain then
    ctx.focusMain()
  end
end

local function updateLevelInputsEnabled()
  local myLvl = myLvlCheck and myLvlCheck:isChecked() or false
  local manualEnabled = not myLvl
  if minLvlEdit then minLvlEdit:setEnabled(manualEnabled) end
  if maxLvlEdit then maxLvlEdit:setEnabled(manualEnabled) end
  if levelLabel then levelLabel:setEnabled(manualEnabled) end
  if toLabel then toLabel:setEnabled(manualEnabled) end
  if myLvl then
    if minLvlEdit and minLvlEdit:isFocused() then defocusEdit(minLvlEdit) end
    if maxLvlEdit and maxLvlEdit:isFocused() then defocusEdit(maxLvlEdit) end
    if ctx and ctx.bindWalkKeys then ctx.bindWalkKeys() end
  end
end

local function updateEquipableVisibility()
  if not equipableBox or not frameWidget then
    return
  end
  equipableBox:setVisible(selectedIsEquipable)
  frameWidget:removeAnchor(AnchorBottom)
  if selectedIsEquipable then
    frameWidget:addAnchor(AnchorBottom, 'equipableBox', AnchorTop)
    frameWidget:setMarginBottom(6)
  else
    frameWidget:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    frameWidget:setMarginBottom(0)
  end
end

local function updateWeaponChildrenVisibility()
  for i = 1, #weaponChildRows do
    weaponChildRows[i]:setVisible(weaponsExpanded)
  end
  if weaponsArrow then
    weaponsArrow:setText(weaponsExpanded and 'v' or '>')
  end
end

local function updateRowSelection()
  for catId, row in pairs(rowById) do
    row:setChecked(catId == selectedCategoryId)
  end
end

local function selectCategory(catId, isEquipable)
  selectedCategoryId = catId
  selectedIsEquipable = isEquipable == true
  updateRowSelection()
  updateEquipableVisibility()
  if ctx and ctx.onCategoryChange then
    ctx.onCategoryChange(selectedCategoryId, selectedIsEquipable)
  end
end

local function bindLevelEdit(edit, fieldName, defaultVal)
  if not edit then
    return
  end
  edit.onTextChange = function(_, text)
    if suppressSync then
      return
    end
    local digits = tostring(text or ''):gsub('%D', '')
    if digits ~= text then
      suppressSync = true
      edit:setText(digits)
      suppressSync = false
    end
    local filters = ctx and ctx.getFilters and ctx.getFilters()
    if filters then
      local num = tonumber(digits)
      filters[fieldName] = num or defaultVal
    end
    cancelLevelDebounce()
    levelDebounce = scheduleEvent(function()
      levelDebounce = nil
      if ctx and ctx.onEquipableFilterChange then
        ctx.onEquipableFilterChange()
      end
    end, 150)
  end
  edit.onFocusChange = function(_, focused)
    if not ctx then
      return
    end
    if focused then
      ctx.unbindWalkKeys()
    else
      ctx.bindWalkKeys()
    end
  end
  local origKeyPress = edit.onKeyPress
  edit.onKeyPress = function(widget, keyCode, modifiers)
    if keyCode == KeyEscape then
      defocusEdit(widget)
      if ctx then ctx.bindWalkKeys() end
      return true
    end
    if ctx then ctx.unbindWalkKeys() end
    if origKeyPress then
      return origKeyPress(widget, keyCode, modifiers)
    end
    return false
  end
end

local function createCategoryRow(spec, isSub)
  local styleName = isSub and 'BarbelStashSubCategoryRow' or 'BarbelStashCategoryRow'
  local row = g_ui.createWidget(styleName, listWidget)
  local icon = row:getChildById('icon')
  local label = row:getChildById('label')
  local arrow = row:getChildById('arrowLabel')

  if icon and spec.icon then
    local tt = g_things.getThingType(spec.icon, ThingCategoryItem or 0)
    if tt then
      icon:setItemId(spec.icon)
    else
      icon:setItemId(3264)
    end
  end
  if label then
    label:setText(spec.label)
  end
  if arrow and spec.expandable then
    arrow:setVisible(true)
    weaponsArrow = arrow
  end

  row.onClick = function()
    if spec.expandable then
      if selectedCategoryId == spec.id then
        weaponsExpanded = not weaponsExpanded
        updateWeaponChildrenVisibility()
      else
        weaponsExpanded = true
        updateWeaponChildrenVisibility()
        selectCategory(spec.id, spec.equipable)
      end
    else
      selectCategory(spec.id, spec.equipable)
    end
  end

  rowById[spec.id] = row
  return row
end

local function populateCategories()
  if not listWidget then
    return
  end
  listWidget:destroyChildren()
  rowById = {}
  weaponChildRows = {}
  weaponsArrow = nil

  for i = 1, #CATEGORIES do
    local cat = CATEGORIES[i]
    createCategoryRow(cat, false)
    if cat.children then
      for c = 1, #cat.children do
        local subRow = createCategoryRow(cat.children[c], true)
        weaponChildRows[#weaponChildRows + 1] = subRow
      end
    end
  end

  updateWeaponChildrenVisibility()
  updateRowSelection()
end

function M.syncFromFilters(filters)
  if not panel or not filters then
    return
  end
  suppressSync = true
  if myVocCheck then myVocCheck:setChecked(filters.myVocationOnly == true) end
  if myLvlCheck then myLvlCheck:setChecked(filters.myLevelOnly == true) end
  if minLvlEdit then minLvlEdit:setText(tostring(tonumber(filters.minLevel) or 1)) end
  if maxLvlEdit then maxLvlEdit:setText(tostring(tonumber(filters.maxLevel) or 2000)) end
  suppressSync = false
  updateLevelInputsEnabled()
end

function M.getWidth()
  if panel and not panel:isDestroyed() then
    return panel:getWidth()
  end
  return 196
end

function M.syncPosition(mainWindow)
  if not panel or panel:isDestroyed() or not mainWindow or mainWindow:isDestroyed() then
    return
  end
  panel:breakAnchors()
  local h = mainWindow:getHeight()
  if h and h > 0 then
    panel:setHeight(h)
  end
  local x = math.max(0, mainWindow:getX() - panel:getWidth())
  local y = mainWindow:getY()
  panel:setPosition({ x = x, y = y })
end

function M.ensureCreated(callbacks)
  ctx = callbacks
  if panel and not panel:isDestroyed() then
    return panel
  end

  panel = g_ui.createWidget('BarbelStashCategoriesWindow', rootWidget)
  if not panel then
    return nil
  end
  panel.onEscape = function()
    if ctx and ctx.onEscape then
      ctx.onEscape()
    end
  end

  listWidget = panel:recursiveGetChildById('categoriesList')
  frameWidget = panel:recursiveGetChildById('categoriesFrame')
  equipableBox = panel:recursiveGetChildById('equipableBox')
  myVocCheck = panel:recursiveGetChildById('myVocationCheck')
  myLvlCheck = panel:recursiveGetChildById('myLevelCheck')
  minLvlEdit = panel:recursiveGetChildById('minLevelEdit')
  maxLvlEdit = panel:recursiveGetChildById('maxLevelEdit')
  levelLabel = panel:recursiveGetChildById('levelLabel')
  toLabel = panel:recursiveGetChildById('toLabel')

  local collapseBtn = panel:getChildById('collapseBtn')
  if collapseBtn then
    collapseBtn.onClick = function()
      if ctx and ctx.onCollapseClick then
        ctx.onCollapseClick()
      end
    end
  end

  if myVocCheck then
    myVocCheck.onCheckChange = function(_, checked)
      if suppressSync then return end
      local filters = ctx and ctx.getFilters and ctx.getFilters()
      if filters then
        filters.myVocationOnly = checked == true
      end
      if ctx and ctx.onEquipableFilterChange then
        ctx.onEquipableFilterChange()
      end
    end
  end

  if myLvlCheck then
    myLvlCheck.onCheckChange = function(_, checked)
      if suppressSync then return end
      local filters = ctx and ctx.getFilters and ctx.getFilters()
      if filters then
        filters.myLevelOnly = checked == true
      end
      updateLevelInputsEnabled()
      if ctx and ctx.onEquipableFilterChange then
        ctx.onEquipableFilterChange()
      end
    end
  end

  bindLevelEdit(minLvlEdit, 'minLevel', 1)
  bindLevelEdit(maxLvlEdit, 'maxLevel', 2000)

  populateCategories()
  updateEquipableVisibility()
  if ctx and ctx.getFilters then
    M.syncFromFilters(ctx.getFilters())
  end
  panel:hide()
  return panel
end

function M.show(mainWindow)
  if not panel or panel:isDestroyed() then
    return
  end
  M.syncPosition(mainWindow)
  panel:show()
  panel:raise()
end

function M.raise()
  if panel and not panel:isDestroyed() and panel:isVisible() then
    panel:raise()
  end
end

function M.hide()
  cancelLevelDebounce()
  if minLvlEdit and not minLvlEdit:isDestroyed() and minLvlEdit:isFocused() then defocusEdit(minLvlEdit) end
  if maxLvlEdit and not maxLvlEdit:isDestroyed() and maxLvlEdit:isFocused() then defocusEdit(maxLvlEdit) end
  if panel and not panel:isDestroyed() then
    panel:hide()
  end
end

function M.isVisible()
  return panel ~= nil and not panel:isDestroyed() and panel:isVisible()
end

function M.hasFocusedInput()
  return (minLvlEdit and not minLvlEdit:isDestroyed() and minLvlEdit:isFocused())
      or (maxLvlEdit and not maxLvlEdit:isDestroyed() and maxLvlEdit:isFocused())
      or false
end

function M.clearFocusedInput()
  if minLvlEdit and not minLvlEdit:isDestroyed() and minLvlEdit:isFocused() then
    defocusEdit(minLvlEdit)
  end
  if maxLvlEdit and not maxLvlEdit:isDestroyed() and maxLvlEdit:isFocused() then
    defocusEdit(maxLvlEdit)
  end
end

function M.resetSelection()
  selectedCategoryId = 'all'
  selectedIsEquipable = false
  updateRowSelection()
  updateEquipableVisibility()
end

function M.destroy()
  cancelLevelDebounce()
  if panel and not panel:isDestroyed() then
    panel:destroy()
  end
  panel = nil
  listWidget = nil
  frameWidget = nil
  equipableBox = nil
  myVocCheck = nil
  myLvlCheck = nil
  minLvlEdit = nil
  maxLvlEdit = nil
  levelLabel = nil
  toLabel = nil
  rowById = {}
  weaponChildRows = {}
  weaponsArrow = nil
  ctx = nil
end

return M
