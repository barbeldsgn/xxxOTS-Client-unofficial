-- Silnik filtrowania, sortowania i liczenia statystyk dla barbel_stash.

local M = {}

M.TABS = {
  ALL = 'all',
  PINNED = 'pinned',
  DELIVERY = 'delivery',
  IMBUEMENTS = 'imbuements',
}

M.SORT_ORDER = {
  'Name (A-Z)',
  'Name (Z-A)',
  'Quantity (High to Low)',
  'Quantity (Low to High)',
  'Highest NPC Total Value',
  'Lowest NPC Total Value',
  'Highest Market Total Value',
  'Lowest Market Total Value',
  'Highest NPC Value',
  'Lowest NPC Value',
  'Highest Market Value',
  'Lowest Market Value',
}

local function formatWithCommas(num)
  local n = math.floor((tonumber(num) or 0) + 0.5)
  local sign = n < 0 and '-' or ''
  local s = tostring(math.abs(n))
  local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
  if out:sub(1, 1) == ',' then
    out = out:sub(2)
  end
  return sign .. out
end

function M.formatNumber(num)
  return formatWithCommas(num)
end

function M.formatWeight(oz)
  local w = tonumber(oz) or 0
  if w <= 0 then
    return '0 oz'
  end
  if w >= 100 then
    return formatWithCommas(math.floor(w + 0.5)) .. ' oz'
  end
  return string.format('%.1f oz', w)
end

function M.formatShortGp(value)
  local v = tonumber(value) or 0
  if v <= 0 then
    return '0'
  end
  if v >= 1000000 then
    local m = v / 1000000
    if m == math.floor(m) then
      return string.format('%dM+', m)
    end
    return string.format('%.1fM+', m)
  end
  if v >= 1000 then
    local k = v / 1000
    if k == math.floor(k) then
      return string.format('%dk+', k)
    end
    return string.format('%.1fk+', k)
  end
  return tostring(math.floor(v)) .. '+'
end

-- Wylicza cene najdrozszego przedmiotu w Stashu dla aktualnego Price x Value x Trader
function M.computeDynamicMaxPrice(stashList, dataProvider, traderKey, priceSource, valueMode)
  local maxVal = 0
  if not stashList or not dataProvider then
    return 0
  end
  for i = 1, #stashList do
    local entry = stashList[i]
    local meta = entry.meta
    if meta and (not traderKey or dataProvider.canSellToTrader(meta, traderKey)) then
      local unitPrice
      if priceSource == 'npc' then
        unitPrice = dataProvider.getNpcPriceForTrader(meta, traderKey)
      else
        unitPrice = meta.marketPrice or 0
      end
      local val = (valueMode == 'single') and unitPrice or (unitPrice * (entry.amount or 0))
      if val > maxVal then
        maxVal = val
      end
    end
  end
  return maxVal
end

local function matchesVocation(restrictVocation, playerVocationId)
  if not restrictVocation or restrictVocation <= 0 then
    return true
  end
  if not playerVocationId or playerVocationId <= 0 then
    return true
  end
  local demoted = playerVocationId > 10 and (playerVocationId - 10) or playerVocationId
  if demoted < 1 or demoted > 5 then
    return true
  end
  local mask = bit.lshift(1, demoted - 1)
  return bit.band(restrictVocation, mask) ~= 0
end

local function matchesCategory(meta, categoryFilter, weaponSubcategories)
  if not categoryFilter or categoryFilter == 'all' then
    return true
  end
  if categoryFilter == 'weapons' then
    return weaponSubcategories[meta.categoryId] == true
  end
  return meta.categoryId == categoryFilter
end

local function getFilterPrice(entry, dataProvider, traderKey, priceSource, valueMode)
  local unitPrice
  if priceSource == 'npc' then
    unitPrice = dataProvider.getNpcPriceForTrader(entry.meta, traderKey)
  else
    unitPrice = entry.meta.marketPrice or 0
  end
  if valueMode == 'single' then
    return unitPrice
  end
  return unitPrice * (entry.amount or 0)
end

-- Liczy laczna liczbe pojedynczych sztuk (nie stackow) dla kazdej z 4 zakladek
function M.computeTabCounts(stashList, pinnedLookup)
  local counts = {
    all = 0,
    pinned = 0,
    delivery = 0,
    imbuements = 0,
  }
  for i = 1, #stashList do
    local entry = stashList[i]
    local amount = entry.amount or 0
    local meta = entry.meta
    counts.all = counts.all + amount
    if pinnedLookup and pinnedLookup[entry.itemId] then
      counts.pinned = counts.pinned + amount
    end
    if meta and meta.isDeliveryPool then
      counts.delivery = counts.delivery + amount
    end
    if meta and meta.isImbuement then
      counts.imbuements = counts.imbuements + amount
    end
  end
  return counts
end

-- Liczy podsumowanie dla aktualnie widocznej (wyfiltrowanej) listy
function M.computeSummary(entries, dataProvider, traderKey)
  local stacks = 0
  local items = 0
  local weightOz = 0
  local marketValue = 0
  local npcValue = 0

  for i = 1, #entries do
    local entry = entries[i]
    local amount = entry.amount or 0
    local meta = entry.meta
    items = items + amount
    if meta then
      if meta.isStackable then
        stacks = stacks + math.ceil(amount / 100)
      else
        stacks = stacks + amount
      end
      weightOz = weightOz + (meta.weightOz or 0) * amount
      marketValue = marketValue + (meta.marketPrice or 0) * amount
      npcValue = npcValue + dataProvider.getNpcPriceForTrader(meta, traderKey) * amount
    else
      stacks = stacks + amount
    end
  end

  return {
    stacks = stacks,
    items = items,
    weightOz = weightOz,
    marketValue = marketValue,
    npcValue = npcValue,
  }
end

local function nameAsc(a, b)
  local aName, bName = a.meta.nameLower, b.meta.nameLower
  if aName == bName then
    return a.itemId < b.itemId
  end
  return aName < bName
end

local function compareLowestNonZeroFirst(va, vb, a, b)
  if va == vb then return nameAsc(a, b) end
  if va <= 0 then return false end
  if vb <= 0 then return true end
  return va < vb
end

local function makeComparator(sortBy, dataProvider, traderKey)
  if sortBy == 'Name (Z-A)' then
    return function(a, b)
      local aName, bName = a.meta.nameLower, b.meta.nameLower
      if aName == bName then return a.itemId < b.itemId end
      return aName > bName
    end
  elseif sortBy == 'Quantity (High to Low)' then
    return function(a, b)
      if a.amount == b.amount then return nameAsc(a, b) end
      return a.amount > b.amount
    end
  elseif sortBy == 'Quantity (Low to High)' then
    return function(a, b)
      if a.amount == b.amount then return nameAsc(a, b) end
      return a.amount < b.amount
    end
  elseif sortBy == 'Highest NPC Total Value' then
    return function(a, b)
      local va = dataProvider.getNpcPriceForTrader(a.meta, traderKey) * a.amount
      local vb = dataProvider.getNpcPriceForTrader(b.meta, traderKey) * b.amount
      if va == vb then return nameAsc(a, b) end
      return va > vb
    end
  elseif sortBy == 'Lowest NPC Total Value' then
    return function(a, b)
      local va = dataProvider.getNpcPriceForTrader(a.meta, traderKey) * a.amount
      local vb = dataProvider.getNpcPriceForTrader(b.meta, traderKey) * b.amount
      return compareLowestNonZeroFirst(va, vb, a, b)
    end
  elseif sortBy == 'Highest Market Total Value' then
    return function(a, b)
      local va = (a.meta.marketPrice or 0) * a.amount
      local vb = (b.meta.marketPrice or 0) * b.amount
      if va == vb then return nameAsc(a, b) end
      return va > vb
    end
  elseif sortBy == 'Lowest Market Total Value' then
    return function(a, b)
      local va = (a.meta.marketPrice or 0) * a.amount
      local vb = (b.meta.marketPrice or 0) * b.amount
      return compareLowestNonZeroFirst(va, vb, a, b)
    end
  elseif sortBy == 'Highest NPC Value' then
    return function(a, b)
      local va = dataProvider.getNpcPriceForTrader(a.meta, traderKey)
      local vb = dataProvider.getNpcPriceForTrader(b.meta, traderKey)
      if va == vb then return nameAsc(a, b) end
      return va > vb
    end
  elseif sortBy == 'Lowest NPC Value' then
    return function(a, b)
      local va = dataProvider.getNpcPriceForTrader(a.meta, traderKey)
      local vb = dataProvider.getNpcPriceForTrader(b.meta, traderKey)
      return compareLowestNonZeroFirst(va, vb, a, b)
    end
  elseif sortBy == 'Highest Market Value' then
    return function(a, b)
      local va = a.meta.marketPrice or 0
      local vb = b.meta.marketPrice or 0
      if va == vb then return nameAsc(a, b) end
      return va > vb
    end
  elseif sortBy == 'Lowest Market Value' then
    return function(a, b)
      local va = a.meta.marketPrice or 0
      local vb = b.meta.marketPrice or 0
      return compareLowestNonZeroFirst(va, vb, a, b)
    end
  end
  return nameAsc
end

function M.filterAndSort(stashList, params)
  local out = {}
  local dataProvider = params.dataProvider
  local activeTab = params.activeTab or M.TABS.ALL
  local searchLower = params.searchLower or ''
  local hasSearch = #searchLower > 0
  local pinnedLookup = params.pinnedLookup or {}
  local filters = params.filters or {}
  local categoryFilter = params.categoryFilter or 'all'
  local isEquipableCategory = params.isEquipableCategory == true
  local traderKey = dataProvider.normalizeTraderKey(filters.trader)
  local weaponSubcategories = dataProvider.WEAPON_SUBCATEGORIES

  local player = g_game and g_game.getLocalPlayer and g_game.getLocalPlayer()
  local playerLevel = (player and player.getLevel and player:getLevel()) or 0
  local playerVocId = (player and player.getVocation and player:getVocation()) or 0

  local priceSource = filters.priceSource or 'market'
  local valueMode = filters.valueMode or 'total'
  local minPrice = tonumber(filters.minPrice) or 0
  local maxPrice = tonumber(filters.maxPrice) or 500000
  local maxUnlimited = filters.maxUnlimited ~= false
  local checkPrice = (minPrice > 0) or (not maxUnlimited)

  local checkEqFilters = isEquipableCategory and (
    filters.myVocationOnly or filters.myLevelOnly or
    (tonumber(filters.minLevel) or 1) > 1 or (tonumber(filters.maxLevel) or 2000) < 2000
  )
  local minLvl = tonumber(filters.minLevel) or 1
  local maxLvl = tonumber(filters.maxLevel) or 2000

  for i = 1, #stashList do
    local entry = stashList[i]
    local meta = entry.meta
    local itemId = entry.itemId
    local pass = true

    if activeTab == M.TABS.PINNED then
      pass = pinnedLookup[itemId] == true
    elseif activeTab == M.TABS.DELIVERY then
      pass = meta.isDeliveryPool == true
    elseif activeTab == M.TABS.IMBUEMENTS then
      pass = meta.isImbuement == true
    end

    if pass and hasSearch then
      pass = meta.nameLower:find(searchLower, 1, true) ~= nil
    end

    if pass and categoryFilter ~= 'all' then
      pass = matchesCategory(meta, categoryFilter, weaponSubcategories)
    end

    if pass and traderKey then
      pass = dataProvider.canSellToTrader(meta, traderKey)
    end

    if pass and filters.hidePinned and pinnedLookup[itemId] then
      pass = false
    end
    if pass and filters.hideImbuement and meta.isImbuement then
      pass = false
    end
    if pass and filters.hideDelivery and meta.isDeliveryPool then
      pass = false
    end
    if pass and filters.marketableOnly and not meta.isMarketable then
      pass = false
    end
    if pass and filters.stackableOnly and not meta.isStackable then
      pass = false
    end
    if pass and filters.equipableOnly and not meta.isEquipable then
      pass = false
    end
    if pass and filters.lootListOnly and not dataProvider.isLootListItem(itemId) then
      pass = false
    end

    if pass and checkEqFilters then
      if filters.myVocationOnly and not matchesVocation(meta.restrictVocation, playerVocId) then
        pass = false
      end
      if pass then
        local reqLvl = meta.requiredLevel or 0
        if filters.myLevelOnly then
          if reqLvl > playerLevel then
            pass = false
          end
        else
          if reqLvl < minLvl or reqLvl > maxLvl then
            pass = false
          end
        end
      end
    end

    if pass and checkPrice then
      local val = getFilterPrice(entry, dataProvider, traderKey, priceSource, valueMode)
      if val < minPrice then
        pass = false
      elseif not maxUnlimited and val > maxPrice then
        pass = false
      end
    end

    if pass then
      out[#out + 1] = entry
    end
  end

  local cmp = makeComparator(filters.sortBy or 'Name (A-Z)', dataProvider, traderKey)
  table.sort(out, cmp)

  return out
end

return M
