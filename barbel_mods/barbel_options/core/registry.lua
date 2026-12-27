-- Publiczny rejestr kategorii, podkategorii, kart i opcji dla barbel_options oraz barbel_mods.

local M = {}

local categories = {}
local categoriesById = {}
local subcategoriesById = {}
local groupsById = {}
local optionsById = {}
local changeListeners = {}

local function notifyChanged()
  for i = 1, #changeListeners do
    local ok, err = xpcall(changeListeners[i], debug.traceback)
    if not ok then
      g_logger.error('[BarbelOptions][Registry] Blad listenera:\n' .. tostring(err))
    end
  end
end

function M.reset()
  categories = {}
  categoriesById = {}
  subcategoriesById = {}
  groupsById = {}
  optionsById = {}
end

function M.onChanged(fn)
  if type(fn) == 'function' then
    changeListeners[#changeListeners + 1] = fn
  end
end

function M.clearListeners()
  changeListeners = {}
end

function M.registerCategory(def)
  if type(def) ~= 'table' or type(def.id) ~= 'string' or def.id == '' then
    return nil, 'invalid category id'
  end
  local existing = categoriesById[def.id]
  if existing then
    existing.label = def.label or existing.label
    existing.icon = def.icon ~= nil and def.icon or existing.icon
    existing.order = def.order ~= nil and def.order or existing.order
    existing.pinnedBottom = def.pinnedBottom ~= nil and def.pinnedBottom or existing.pinnedBottom
    existing.selectable = def.selectable ~= nil and (def.selectable == true) or existing.selectable
    existing.customBuilder = def.customBuilder ~= nil and def.customBuilder or existing.customBuilder
    existing.externalPanel = def.externalPanel ~= nil and def.externalPanel or existing.externalPanel
    existing.nativePanelKey = def.nativePanelKey ~= nil and def.nativePanelKey or existing.nativePanelKey
    existing.onShow = def.onShow ~= nil and def.onShow or existing.onShow
    existing.owner = def.owner or existing.owner
    notifyChanged()
    return existing
  end

  local cat = {
    id = def.id,
    owner = def.owner or 'barbel_options',
    label = def.label or def.id,
    icon = def.icon or '/images/icons/icon_misc',
    order = tonumber(def.order) or 50,
    pinnedBottom = def.pinnedBottom == true,
    selectable = def.selectable == true,
    customBuilder = def.customBuilder,
    externalPanel = def.externalPanel,
    nativePanelKey = def.nativePanelKey,
    onShow = def.onShow,
    groups = {},
    subcategories = {},
  }
  categories[#categories + 1] = cat
  categoriesById[cat.id] = cat
  notifyChanged()
  return cat
end

function M.registerSubcategory(def)
  if type(def) ~= 'table' or type(def.id) ~= 'string' or def.id == '' then
    return nil, 'invalid subcategory id'
  end
  local cat = categoriesById[def.categoryId]
  if not cat then
    return nil, 'unknown categoryId: ' .. tostring(def.categoryId)
  end

  local existing = subcategoriesById[def.id]
  if existing then
    existing.label = def.label or existing.label
    existing.order = def.order ~= nil and def.order or existing.order
    existing.customBuilder = def.customBuilder ~= nil and def.customBuilder or existing.customBuilder
    existing.externalPanel = def.externalPanel ~= nil and def.externalPanel or existing.externalPanel
    existing.nativePanelKey = def.nativePanelKey ~= nil and def.nativePanelKey or existing.nativePanelKey
    existing.onShow = def.onShow ~= nil and def.onShow or existing.onShow
    notifyChanged()
    return existing
  end

  local sub = {
    id = def.id,
    owner = def.owner or cat.owner,
    categoryId = cat.id,
    label = def.label or def.id,
    order = tonumber(def.order) or (#cat.subcategories + 1) * 10,
    customBuilder = def.customBuilder,
    externalPanel = def.externalPanel,
    nativePanelKey = def.nativePanelKey,
    onShow = def.onShow,
    groups = {},
  }
  cat.subcategories[#cat.subcategories + 1] = sub
  subcategoriesById[sub.id] = sub
  notifyChanged()
  return sub
end

function M.registerGroup(def)
  if type(def) ~= 'table' or type(def.id) ~= 'string' or def.id == '' then
    return nil, 'invalid group id'
  end
  local target = subcategoriesById[def.targetId] or categoriesById[def.targetId]
  if not target then
    return nil, 'unknown targetId: ' .. tostring(def.targetId)
  end

  local existing = groupsById[def.id]
  if existing then
    existing.title = def.title or existing.title
    existing.order = def.order ~= nil and def.order or existing.order
    notifyChanged()
    return existing
  end

  local grp = {
    id = def.id,
    owner = def.owner or target.owner,
    targetId = target.id,
    title = def.title or def.id,
    order = tonumber(def.order) or (#target.groups + 1) * 10,
    options = {},
  }
  target.groups[#target.groups + 1] = grp
  groupsById[grp.id] = grp
  notifyChanged()
  return grp
end

function M.registerOption(def)
  if type(def) ~= 'table' or type(def.id) ~= 'string' or def.id == '' then
    return nil, 'invalid option id'
  end
  local grp = groupsById[def.groupId]
  if not grp then
    return nil, 'unknown groupId: ' .. tostring(def.groupId)
  end

  local existing = optionsById[def.id]
  if existing then
    for k, v in pairs(def) do
      existing[k] = v
    end
    notifyChanged()
    return existing
  end

  local opt = {}
  for k, v in pairs(def) do
    opt[k] = v
  end
  opt.owner = def.owner or grp.owner
  opt.order = tonumber(def.order) or (#grp.options + 1) * 10
  grp.options[#grp.options + 1] = opt
  optionsById[opt.id] = opt
  notifyChanged()
  return opt
end

local function purgeGroupsByOwner(groups, owner, removeAll)
  if type(groups) ~= 'table' then return end
  for g = #groups, 1, -1 do
    local grp = groups[g]
    if removeAll or grp.owner == owner then
      for o = 1, #grp.options do
        optionsById[grp.options[o].id] = nil
      end
      groupsById[grp.id] = nil
      if not removeAll then
        table.remove(groups, g)
      end
    else
      for o = #grp.options, 1, -1 do
        if grp.options[o].owner == owner then
          optionsById[grp.options[o].id] = nil
          table.remove(grp.options, o)
        end
      end
    end
  end
end

function M.unregisterOwner(owner)
  if type(owner) ~= 'string' or owner == '' then
    return
  end

  for i = #categories, 1, -1 do
    local cat = categories[i]
    if cat.owner == owner then
      purgeGroupsByOwner(cat.groups, owner, true)
      for s = 1, #cat.subcategories do
        local sub = cat.subcategories[s]
        purgeGroupsByOwner(sub.groups, owner, true)
        subcategoriesById[sub.id] = nil
      end
      categoriesById[cat.id] = nil
      table.remove(categories, i)
    else
      purgeGroupsByOwner(cat.groups, owner, false)
      for s = #cat.subcategories, 1, -1 do
        local sub = cat.subcategories[s]
        if sub.owner == owner then
          purgeGroupsByOwner(sub.groups, owner, true)
          subcategoriesById[sub.id] = nil
          table.remove(cat.subcategories, s)
        else
          purgeGroupsByOwner(sub.groups, owner, false)
        end
      end
    end
  end

  notifyChanged()
end

function M.categoryHasContent(cat)
  if type(cat) ~= 'table' then
    return false
  end
  if cat.selectable then
    return true
  end
  if type(cat.groups) == 'table' and #cat.groups > 0 then
    return true
  end
  if cat.externalPanel ~= nil or cat.nativePanelKey ~= nil or type(cat.customBuilder) == 'function' then
    return true
  end
  return false
end

function M.getSortedCategories()
  local normal = {}
  local bottom = {}
  for i = 1, #categories do
    local c = categories[i]
    if c.pinnedBottom then
      bottom[#bottom + 1] = c
    else
      normal[#normal + 1] = c
    end
  end
  local cmp = function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.label < b.label
  end
  table.sort(normal, cmp)
  table.sort(bottom, cmp)

  local result = {}
  for i = 1, #normal do
    result[#result + 1] = normal[i]
  end
  for i = 1, #bottom do
    result[#result + 1] = bottom[i]
  end
  return result
end

function M.getSortedSubcategories(cat)
  local list = {}
  if not cat or not cat.subcategories then
    return list
  end
  for i = 1, #cat.subcategories do
    list[#list + 1] = cat.subcategories[i]
  end
  table.sort(list, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.label < b.label
  end)
  return list
end

function M.getSortedGroups(sub)
  local list = {}
  if not sub or not sub.groups then
    return list
  end
  for i = 1, #sub.groups do
    list[#list + 1] = sub.groups[i]
  end
  table.sort(list, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.title < b.title
  end)
  return list
end

function M.getSortedOptions(grp)
  local list = {}
  if not grp or not grp.options then
    return list
  end
  for i = 1, #grp.options do
    list[#list + 1] = grp.options[i]
  end
  table.sort(list, function(a, b)
    if a.order ~= b.order then
      return a.order < b.order
    end
    return (a.label or a.id) < (b.label or b.id)
  end)
  return list
end

function M.getCategory(id)
  return categoriesById[id]
end

function M.getSubcategory(id)
  return subcategoriesById[id]
end

function M.getOption(id)
  return optionsById[id]
end

function M.getCategoryByLabel(label)
  if type(label) ~= 'string' then return nil end
  local low = label:lower()
  for i = 1, #categories do
    if categories[i].label:lower() == low then
      return categories[i]
    end
  end
  return nil
end

function M.getSubcategoryByLabel(cat, label)
  if not cat or type(label) ~= 'string' then return nil end
  local low = label:lower()
  for i = 1, #cat.subcategories do
    if cat.subcategories[i].label:lower() == low then
      return cat.subcategories[i]
    end
  end
  return nil
end

return M
