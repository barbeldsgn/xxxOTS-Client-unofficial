-- Wspolny resolver cen przedmiotow (O(1) cache) dla modulow barbel_mods.
-- Zrodla cen: Cyclopedia Custom (itemprices.json), Market (getMeanPrice) oraz NPC (getNpcSaleData + Lolek + God Narox).

local M = {}

local CURRENCY_PRICES = {
  [3031] = 1,      -- gold coin
  [3035] = 100,    -- platinum coin
  [3043] = 10000,  -- crystal coin
}

local DEFAULT_PRIORITY = { 'cyclopedia', 'market', 'npc' }

local priceCache = {}
local lolekPrices = {}
local godNaroxPrices = {}
local cyclopediaPrices = {}
local wikiIndexed = false
local cyclopediaIndexed = false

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
    local id = tonumber(row and row.id)
    local sell = tonumber(row and row.sell)
    if id and sell and sell > 0 then
      local prev = targetMap[id] or 0
      if sell > prev then
        targetMap[id] = sell
      end
    end
  end
end

local function ensureWikiIndexes()
  if wikiIndexed then
    return
  end
  if not BarbelWiki then
    return
  end
  wikiIndexed = true
  indexNpcShop('lolek', lolekPrices)
  indexNpcShop('god narox npc', godNaroxPrices)
end

-- Odczytuje wlasne ceny z Cyclopedii (/characterdata/<id>/itemprices.json -> customSalePrices)
local function ensureCyclopediaIndexes()
  if cyclopediaIndexed then
    return
  end
  if not LoadedPlayer or type(LoadedPlayer.isLoaded) ~= 'function' or not LoadedPlayer:isLoaded() then
    return
  end
  cyclopediaIndexed = true

  local file = '/characterdata/' .. tostring(LoadedPlayer:getId()) .. '/itemprices.json'
  if not g_resources or not g_resources.fileExists(file) then
    return
  end
  local okRead, content = pcall(g_resources.readFileContents, file)
  if not okRead or type(content) ~= 'string' or content == '' then
    return
  end
  local okDec, decoded = pcall(json.decode, content)
  if not okDec or type(decoded) ~= 'table' or type(decoded.customSalePrices) ~= 'table' then
    return
  end
  for k, v in pairs(decoded.customSalePrices) do
    local id = tonumber(k)
    local price = tonumber(v)
    if id and id > 0 and price and price > 0 then
      cyclopediaPrices[id] = price
    end
  end
end

-- Zwraca zcache'owany rekord { cyclopediaPrice, marketPrice, npcBestPrice, maxPrice } dla danego clientId.
function M.getItemPrices(itemId)
  local id = tonumber(itemId)
  if not id or id <= 0 then
    return { cyclopediaPrice = 0, marketPrice = 0, npcBestPrice = 0, maxPrice = 0 }
  end

  ensureWikiIndexes()
  ensureCyclopediaIndexes()

  local cached = priceCache[id]
  if cached then
    return cached
  end

  local cyclopediaPrice = cyclopediaPrices[id] or 0
  local marketPrice = 0
  local npcBestPrice = 0

  if g_things and type(g_things.getThingType) == 'function' then
    local thingType = g_things.getThingType(id, ThingCategoryItem or 0)
    if thingType then
      if thingType.getMeanPrice then
        local okPrice, mp = pcall(function() return thingType:getMeanPrice() end)
        if okPrice and type(mp) == 'number' and mp > 0 then
          marketPrice = mp
        end
      end

      if thingType.getNpcSaleData then
        local okNpc, nData = pcall(function() return thingType:getNpcSaleData() end)
        if okNpc and type(nData) == 'table' then
          for i = 1, #nData do
            local npc = nData[i]
            local buyPrice = tonumber(npc and npc.buyPrice) or 0
            if buyPrice > npcBestPrice then
              npcBestPrice = buyPrice
            end
          end
        end
      end
    end
  end

  local lolekPrice = lolekPrices[id]
  if lolekPrice and lolekPrice > npcBestPrice then
    npcBestPrice = lolekPrice
  end

  local naroxPrice = godNaroxPrices[id]
  if naroxPrice and naroxPrice > npcBestPrice then
    npcBestPrice = naroxPrice
  end

  local currencyVal = CURRENCY_PRICES[id]
  if currencyVal then
    if marketPrice < currencyVal then
      marketPrice = currencyVal
    end
    if npcBestPrice < currencyVal then
      npcBestPrice = currencyVal
    end
  end

  local entry = {
    cyclopediaPrice = cyclopediaPrice,
    marketPrice = marketPrice,
    npcBestPrice = npcBestPrice,
    maxPrice = math.max(cyclopediaPrice, marketPrice, npcBestPrice),
  }
  priceCache[id] = entry
  return entry
end

-- Zwraca cene 1 sztuki wg pojedynczego zrodla: 'cyclopedia', 'npc', 'market' lub 'max'.
function M.getPrice(itemId, source)
  local entry = M.getItemPrices(itemId)
  if source == 'cyclopedia' then
    return entry.cyclopediaPrice
  elseif source == 'npc' then
    return entry.npcBestPrice
  elseif source == 'market' then
    return entry.marketPrice
  end
  return entry.maxPrice
end

-- Zwraca cene 1 sztuki wg listy priorytetow (np. { 'cyclopedia', 'market', 'npc' }).
-- Pierwsze zrodlo z cena > 0 wygrywa.
function M.getPriceByPriority(itemId, priorityList)
  local entry = M.getItemPrices(itemId)
  local list = (type(priorityList) == 'table' and #priorityList > 0) and priorityList or DEFAULT_PRIORITY
  for i = 1, #list do
    local src = list[i]
    local val = 0
    if src == 'cyclopedia' then
      val = entry.cyclopediaPrice
    elseif src == 'market' then
      val = entry.marketPrice
    elseif src == 'npc' then
      val = entry.npcBestPrice
    elseif src == 'max' then
      val = entry.maxPrice
    end
    if val and val > 0 then
      return val
    end
  end
  return 0
end

function M.getStackPrice(itemId, count, source)
  local qty = tonumber(count) or 1
  if qty < 1 then qty = 1 end
  return M.getPrice(itemId, source) * qty
end

function M.getStackPriceByPriority(itemId, count, priorityList)
  local qty = tonumber(count) or 1
  if qty < 1 then qty = 1 end
  return M.getPriceByPriority(itemId, priorityList) * qty
end

-- Czysci cache cen oraz indeksy (np. po relogu lub zmianie w Cyclopedii).
function M.invalidateCache()
  priceCache = {}
  lolekPrices = {}
  godNaroxPrices = {}
  cyclopediaPrices = {}
  wikiIndexed = false
  cyclopediaIndexed = false
end

return M
