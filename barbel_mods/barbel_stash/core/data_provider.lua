-- Warstwa danych i cache metadanych dla barbel_stash.
-- Laczy API silnika (g_things, game_quickloot, game_xxxcustom) z bazami BarbelWiki
-- (NPC Lolek, God Narox, wagi items-info, pula Delivery, fallback equipment-info).

local M = {}

M.CATEGORY_NAMES = {
  [1]  = 'Armors',           [2]  = 'Amulets',           [3]  = 'Boots',
  [4]  = 'Containers',       [5]  = 'Decoration',        [6]  = 'Food',
  [7]  = 'Helmets/Hats',     [8]  = 'Legs',              [9]  = 'Others',
  [10] = 'Potions',          [11] = 'Rings',             [12] = 'Runes',
  [13] = 'Shields',          [14] = 'Tools',             [15] = 'Valuables',
  [16] = 'Ammunition',       [17] = 'Axes',              [18] = 'Clubs',
  [19] = 'Distance Weapons', [20] = 'Swords',            [21] = 'Wands/Rods',
  [22] = 'Premium Scrolls',  [23] = 'Tibia Coins',       [24] = 'Creature Products',
  [25] = 'Quivers',          [26] = 'Soul Cores',        [27] = 'Fist Weapons',
}

M.EQUIPABLE_CATEGORIES = {
  [1] = true, [2] = true, [3] = true, [7] = true, [8] = true, [11] = true,
  [13] = true, [16] = true, [17] = true, [18] = true, [19] = true, [20] = true,
  [21] = true, [25] = true, [27] = true,
}

M.WEAPON_SUBCATEGORIES = {
  [16] = true, [17] = true, [18] = true, [19] = true, [20] = true, [21] = true, [27] = true,
}

M.SELLERS = {
  'No Trader Selected',
  'Sell to NPC Lolek',
  'Sell to God Narox',
  'Sell to Alaister', 'Sell to Alesar', 'Sell to Alexander',
  'Sell to Arkulius', 'Sell to Asnarus', 'Sell to Asphota', 'Sell to Augustin',
  'Sell to Avan', 'Sell to Brengus', 'Sell to Chondur', 'Sell to Dal the Huntress',
  'Sell to Domizian', 'Sell to Esrik', 'Sell to Fadil', 'Sell to Fiona',
  'Sell to Flint', 'Sell to Gladys', 'Sell to Gnominission', 'Sell to Grizzly Adams',
  'Sell to Haroun', 'Sell to Inigo', 'Sell to Irmana', 'Sell to Khanna',
  'Sell to Kiru', 'Sell to Lailene', 'Sell to Luna', 'Sell to Malunga',
  'Sell to Mugruu', "Sell to Nah'bob", 'Sell to Rafzan', 'Sell to Rashid',
  'Sell to Rock in a Hard Place', 'Sell to Talila', 'Sell to Tamoril',
  'Sell to Tamru', 'Sell to Telas', 'Sell to Tothdral', 'Sell to Valindara',
  'Sell to Yaman', 'Sell to Yasir',
}

local IMBUEMENT_SET = {}
for _, id in ipairs({
  5877, 5920, 9633, 9635, 9636, 9638, 9639, 9640, 9641, 9644, 9647, 9650, 9654,
  9657, 9660, 9661, 9663, 9665, 9685, 9686, 9691, 9694, 10196, 10281, 10295, 10298,
  10302, 10304, 10307, 10309, 10311, 10405, 10420, 11444, 11447, 11452, 11464, 11466,
  11484, 11489, 11492, 11658, 11702, 11703, 14012, 14079, 14081, 16131, 17458, 17823,
  18993, 18994, 20199, 20200, 20205, 21194, 21200, 21202, 21975, 22007, 22053, 22189,
  22728, 22730, 23507, 23508, 25694, 25702, 28567, 40529,
}) do
  IMBUEMENT_SET[id] = true
end

local wikiIndexed = false
local lolekPrices = {}
local godNaroxPrices = {}
local deliveryPoolSet = {}
local weightById = {}
local eqById = {}
local itemMetaCache = {}

local function parseVocationBitmask(vocStr)
  if type(vocStr) ~= 'string' or vocStr == '' then
    return 0
  end
  local lower = vocStr:lower()
  local mask = 0
  -- Bit.bit(p) = 2^(p-1): Knight=1->bit0, Paladin=2->bit1, Sorcerer=3->bit2, Druid=4->bit3, Monk=5->bit4
  if lower:find('knight', 1, true) then
    mask = bit.bor(mask, bit.lshift(1, 0))
  end
  if lower:find('paladin', 1, true) then
    mask = bit.bor(mask, bit.lshift(1, 1))
  end
  if lower:find('sorcerer', 1, true) then
    mask = bit.bor(mask, bit.lshift(1, 2))
  end
  if lower:find('druid', 1, true) then
    mask = bit.bor(mask, bit.lshift(1, 3))
  end
  if lower:find('monk', 1, true) then
    mask = bit.bor(mask, bit.lshift(1, 4))
  end
  return mask
end

local function indexNpcShop(npcKey, targetMap)
  if not BarbelWiki or type(BarbelWiki.getNpc) ~= 'function' then
    return
  end
  local npc = BarbelWiki.getNpc(npcKey)
  if not npc or type(npc.shop) ~= 'table' then
    return
  end
  for i = 1, #npc.shop do
    local row = npc.shop[i]
    local id = tonumber(row.id)
    local sell = tonumber(row.sell)
    if id and sell and sell > 0 then
      local prev = targetMap[id] or 0
      if sell > prev then
        targetMap[id] = sell
      end
    end
  end
end

function M.ensureWikiIndexes()
  if wikiIndexed then
    return
  end
  wikiIndexed = true

  if not BarbelWiki then
    g_logger.warning('[BarbelStash] BarbelWiki niedostepne - ceny Lolek/God Narox, wagi i pula Delivery beda puste.')
    return
  end

  indexNpcShop('lolek', lolekPrices)
  indexNpcShop('god narox npc', godNaroxPrices)

  local deliv = BarbelWiki.get('delivery-info')
  if deliv and type(deliv.pools) == 'table' then
    for _, poolList in pairs(deliv.pools) do
      if type(poolList) == 'table' then
        for i = 1, #poolList do
          local id = tonumber(poolList[i].itemId)
          if id and id > 0 then
            deliveryPoolSet[id] = true
          end
        end
      end
    end
  end

  local itemsInfo = BarbelWiki.get('items-info')
  if itemsInfo and type(itemsInfo.byId) == 'table' then
    for id, info in pairs(itemsInfo.byId) do
      local numId = tonumber(id)
      local w = tonumber(info and info.weight)
      if numId and w and w > 0 then
        weightById[numId] = w / 100
      end
    end
  end

  local eqInfo = BarbelWiki.get('equipment-info')
  if eqInfo and type(eqInfo.byId) == 'table' then
    eqById = eqInfo.byId
  end
end

function M.normalizeTraderKey(traderOption)
  if type(traderOption) ~= 'string' or traderOption == '' or traderOption == 'No Trader Selected' then
    return nil
  end
  if traderOption:sub(1, 8) == 'Sell to ' then
    return traderOption:sub(9):lower()
  end
  return traderOption:lower()
end

function M.isImbuementItem(itemId)
  return IMBUEMENT_SET[itemId] == true
end

function M.isDeliveryPoolItem(itemId)
  M.ensureWikiIndexes()
  return deliveryPoolSet[itemId] == true
end

-- Sprawdza czy itemId jest aktualnym tygodniowym zadaniem Delivery postaci (game_xxxcustom.DELIV)
function M.getActiveDeliveryInfo(itemId)
  local mod = modules and modules.game_xxxcustom
  local deliv = mod and mod.DELIV
  if not deliv or type(deliv.slots) ~= 'table' then
    return nil
  end
  for i = 1, #deliv.slots do
    local sl = deliv.slots[i]
    if sl and not sl.locked and tonumber(sl.itemId) == itemId then
      return sl
    end
  end
  return nil
end

function M.isLootListItem(itemId)
  local ql = modules and modules.game_quickloot
  if not ql or not ql.QuickLoot or type(ql.QuickLoot.lootExists) ~= 'function' then
    return false
  end
  local ok, exists = pcall(ql.QuickLoot.lootExists, itemId)
  return ok and exists == true
end

function M.getItemMeta(itemId)
  local cached = itemMetaCache[itemId]
  if cached then
    return cached
  end

  M.ensureWikiIndexes()

  local thingType = g_things.getThingType(itemId, ThingCategoryItem or 0)
  local name = ''
  local categoryId = 0
  local categoryName = ''
  local isStackable = false
  local isMarketable = false
  local requiredLevel = 0
  local restrictVocation = 0
  local marketPrice = 0
  local clothSlot = 0
  local npcPrices = {}
  local npcBestPrice = 0

  if thingType then
    name = thingType:getName() or ''
    if thingType.isStackable then
      isStackable = thingType:isStackable() == true
    end
    if thingType.isMarketable then
      isMarketable = thingType:isMarketable() == true
    end
    if thingType.getClothSlot then
      clothSlot = thingType:getClothSlot() or 0
    end
    if thingType.getMeanPrice then
      local okPrice, mp = pcall(function() return thingType:getMeanPrice() end)
      if okPrice and type(mp) == 'number' and mp > 0 then
        marketPrice = mp
      end
    end

    if isMarketable and thingType.getMarketData then
      local mData = thingType:getMarketData()
      if mData then
        categoryId = tonumber(mData.category) or 0
        categoryName = M.CATEGORY_NAMES[categoryId] or ''
        requiredLevel = tonumber(mData.requiredLevel) or 0
        restrictVocation = tonumber(mData.restrictVocation) or 0
      end
    end

    if thingType.getNpcSaleData then
      local okNpc, nData = pcall(function() return thingType:getNpcSaleData() end)
      if okNpc and type(nData) == 'table' then
        for i = 1, #nData do
          local npc = nData[i]
          if npc and npc.name then
            local key = npc.name:lower()
            local buyPrice = tonumber(npc.buyPrice) or 0
            if buyPrice > 0 then
              local prev = npcPrices[key] or 0
              if buyPrice > prev then
                npcPrices[key] = buyPrice
              end
              if buyPrice > npcBestPrice then
                npcBestPrice = buyPrice
              end
            end
          end
        end
      end
    end
  end

  local lolekPrice = lolekPrices[itemId]
  if lolekPrice and lolekPrice > 0 then
    npcPrices['npc lolek'] = lolekPrice
    npcPrices['lolek'] = lolekPrice
    if lolekPrice > npcBestPrice then
      npcBestPrice = lolekPrice
    end
  end

  local naroxPrice = godNaroxPrices[itemId]
  if naroxPrice and naroxPrice > 0 then
    npcPrices['god narox'] = naroxPrice
    npcPrices['god narox npc'] = naroxPrice
    if naroxPrice > npcBestPrice then
      npcBestPrice = naroxPrice
    end
  end

  local eqFallback = eqById[itemId]
  if eqFallback then
    if requiredLevel == 0 then
      requiredLevel = tonumber(eqFallback.level) or 0
    end
    if restrictVocation == 0 and eqFallback.vocation then
      restrictVocation = parseVocationBitmask(eqFallback.vocation)
    end
  end

  local isEquipable = (M.EQUIPABLE_CATEGORIES[categoryId] == true) or (clothSlot > 0) or (eqFallback ~= nil)

  local meta = {
    itemId = itemId,
    name = name,
    nameLower = name:lower(),
    thingType = thingType,
    categoryId = categoryId,
    categoryName = categoryName,
    isStackable = isStackable,
    isMarketable = isMarketable,
    isEquipable = isEquipable,
    requiredLevel = requiredLevel,
    restrictVocation = restrictVocation,
    weightOz = weightById[itemId] or 0,
    marketPrice = marketPrice,
    npcPrices = npcPrices,
    npcBestPrice = npcBestPrice,
    isImbuement = IMBUEMENT_SET[itemId] == true,
    isDeliveryPool = deliveryPoolSet[itemId] == true,
  }

  itemMetaCache[itemId] = meta
  return meta
end

function M.getNpcPriceForTrader(meta, traderKey)
  if not meta then
    return 0
  end
  if not traderKey then
    return meta.npcBestPrice or 0
  end
  return (meta.npcPrices and meta.npcPrices[traderKey]) or 0
end

function M.canSellToTrader(meta, traderKey)
  return M.getNpcPriceForTrader(meta, traderKey) > 0
end

function M.clearItemCache()
  itemMetaCache = {}
end

function M.resetAll()
  itemMetaCache = {}
  lolekPrices = {}
  godNaroxPrices = {}
  deliveryPoolSet = {}
  weightById = {}
  eqById = {}
  wikiIndexed = false
end

return M
