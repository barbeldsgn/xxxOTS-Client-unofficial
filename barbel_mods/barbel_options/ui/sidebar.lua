-- Lewy panel kategorii z poprawnym zwijaniem (0px artefaktow) i przypieciem Misc. na dole.

local M = {}

local MAIN_HEIGHT = 22
local SUB_HEIGHT = 20
local SUB_SPACING = 1
local SUB_TOP_GAP = 2

local listWidget = nil
local registry = nil
local onSelectCallback = nil
local expandedCatId = nil
local activeSubId = nil
local blocksById = {}

local function applyBlockState(catId, isExpanded)
  local entry = blocksById[catId]
  if not entry or not entry.block or entry.block:isDestroyed() then
    return
  end

  local subCount = #entry.subButtons
  local showSubs = isExpanded and subCount > 0

  if entry.subList then
    entry.subList:setVisible(showSubs)
    if showSubs then
      local subsH = subCount * SUB_HEIGHT + math.max(0, subCount - 1) * SUB_SPACING
      entry.subList:setHeight(subsH)
      entry.block:setHeight(MAIN_HEIGHT + SUB_TOP_GAP + subsH)
    else
      entry.subList:setHeight(0)
      entry.block:setHeight(MAIN_HEIGHT)
    end
  else
    entry.block:setHeight(MAIN_HEIGHT)
  end

  if entry.mainBtn then
    entry.mainBtn:setChecked(isExpanded)
    local arrow = entry.mainBtn:getChildById('arrow')
    if arrow then
      arrow:setVisible(subCount > 0)
      arrow:setImageSource(showSubs and '/images/ui/icon-arrow7x7-right' or '/images/ui/icon-arrow7x7-down')
    end
  end
end

local function updateSubSelectionVisuals()
  for _, entry in pairs(blocksById) do
    for i = 1, #entry.subButtons do
      local sb = entry.subButtons[i]
      if sb.btn and not sb.btn:isDestroyed() then
        local selected = (sb.sub.id == activeSubId)
        sb.btn:setChecked(selected)
        local arrow = sb.btn:getChildById('arrow')
        if arrow then
          arrow:setVisible(selected)
        end
      end
    end
  end
end

function M.init(sidebarListWidget, registryModule, onSelect)
  listWidget = sidebarListWidget
  registry = registryModule
  onSelectCallback = onSelect
  expandedCatId = nil
  activeSubId = nil
  blocksById = {}
end

function M.select(catId, subId)
  if not registry then return false end
  local cat = registry.getCategory(catId)
  if not cat then return false end

  local subs = registry.getSortedSubcategories(cat)
  local targetSub = nil
  if subId then
    for i = 1, #subs do
      if subs[i].id == subId then
        targetSub = subs[i]
        break
      end
    end
  end
  if not targetSub and #subs > 0 then
    targetSub = subs[1]
  end

  local prevCat = expandedCatId
  expandedCatId = cat.id
  activeSubId = targetSub and targetSub.id or nil

  if prevCat and prevCat ~= expandedCatId then
    applyBlockState(prevCat, false)
  end
  applyBlockState(expandedCatId, true)
  updateSubSelectionVisuals()

  if onSelectCallback and targetSub then
    onSelectCallback(cat, targetSub)
  end
  return true
end

function M.rebuild()
  if not listWidget or listWidget:isDestroyed() or not registry then
    return
  end

  listWidget:destroyChildren()
  blocksById = {}

  local cats = registry.getSortedCategories()
  for i = 1, #cats do
    local cat = cats[i]
    local subs = registry.getSortedSubcategories(cat)

    local block = g_ui.createWidget('BarbelOptionsCatBlock', listWidget)
    block:setId('cat_' .. cat.id)

    local mainBtn = block:getChildById('mainBtn')
    local subList = block:getChildById('subList')
    local icon = mainBtn and mainBtn:getChildById('icon')
    local title = mainBtn and mainBtn:getChildById('title')

    if icon and cat.icon and cat.icon ~= '' then
      icon:setIcon(cat.icon)
    end
    if title then
      title:setText(cat.label)
    end

    local subButtons = {}
    if subList then
      for s = 1, #subs do
        local sub = subs[s]
        local sbtn = g_ui.createWidget('BarbelOptionsSubBtn', subList)
        sbtn:setId('sub_' .. sub.id)
        local stitle = sbtn:getChildById('title')
        if stitle then
          stitle:setText(sub.label)
        end
        sbtn.onClick = function()
          M.select(cat.id, sub.id)
        end
        subButtons[#subButtons + 1] = { sub = sub, btn = sbtn }
      end
    end

    if mainBtn then
      mainBtn.onClick = function()
        if expandedCatId == cat.id then
          applyBlockState(cat.id, false)
          expandedCatId = nil
        else
          M.select(cat.id, subs[1] and subs[1].id or nil)
        end
      end
    end

    blocksById[cat.id] = {
      cat = cat,
      block = block,
      mainBtn = mainBtn,
      subList = subList,
      subButtons = subButtons,
    }
    applyBlockState(cat.id, expandedCatId == cat.id)
  end

  updateSubSelectionVisuals()
end

function M.getActiveSelection()
  return expandedCatId, activeSubId
end

function M.terminate()
  if listWidget and not listWidget:isDestroyed() then
    listWidget:destroyChildren()
  end
  listWidget = nil
  registry = nil
  onSelectCallback = nil
  expandedCatId = nil
  activeSubId = nil
  blocksById = {}
end

return M
