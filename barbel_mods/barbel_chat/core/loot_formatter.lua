-- Dwutorowy formatter wiadomosci Loot (O(1) dla {id|label} + fallback plain text).
-- Obsluguje podswietlanie nazw bossow (Loot of ... oraz Reward Chest) i kolorowanie przedmiotow wg progow gp.

local M = {}

local bossRegistry = nil
local nameToIdMap = nil
local resolvedNameCache = {}

function M.init(bossRegistryModule)
  bossRegistry = bossRegistryModule
end

local function sanitizeChunk(str)
  if type(str) ~= 'string' then return '' end
  -- Chroni parser setColoredText przed zagniezdzonymi klamrami w nazwie
  return str:gsub('{', '('):gsub('}', ')')
end

local function wrapColor(text, hexColor)
  return '{' .. sanitizeChunk(text) .. ', ' .. (hexColor or '#FFFFFF') .. '}'
end

local function ensureNameToIdMap()
  if nameToIdMap then
    return nameToIdMap
  end
  nameToIdMap = {}
  if not BarbelWiki or type(BarbelWiki.get) ~= 'function' then
    return nameToIdMap
  end
  local ok, itemsInfo = pcall(BarbelWiki.get, 'items-info')
  if ok and type(itemsInfo) == 'table' and type(itemsInfo.nameToId) == 'table' then
    for name, id in pairs(itemsInfo.nameToId) do
      local numId = tonumber(id)
      if type(name) == 'string' and numId and numId > 0 then
        nameToIdMap[name:lower()] = numId
      end
    end
  end
  return nameToIdMap
end

local function resolveItemIdByName(rawName)
  if type(rawName) ~= 'string' or rawName == '' then
    return nil
  end
  local clean = rawName:match('^%s*(.-)%s*$')
  -- Zdejmujemy sufiksy np. (tier 1), (active prey bonus), (boosted)
  clean = clean:gsub('%s*%b()%s*$', '')
  clean = clean:gsub('%.+$', '')
  clean = clean:match('^%s*(.-)%s*$')
  if not clean or clean == '' then
    return nil
  end

  local lower = clean:lower()
  if lower:sub(1, 3) == 'an ' then
    lower = lower:sub(4)
  elseif lower:sub(1, 2) == 'a ' then
    lower = lower:sub(3)
  else
    lower = lower:gsub('^%d+%s+', '')
  end
  lower = lower:match('^%s*(.-)%s*$')
  if not lower or lower == '' then
    return nil
  end

  local cached = resolvedNameCache[lower]
  if cached ~= nil then
    return cached ~= false and cached or nil
  end

  local map = ensureNameToIdMap()
  local id = map[lower]

  -- Normalizacja liczby mnogiej (np. gold coins -> gold coin, berries -> berry, knives -> knife)
  if not id then
    if lower:sub(-3) == 'ies' then
      id = map[lower:sub(1, -4) .. 'y']
    elseif lower:sub(-3) == 'ves' then
      id = map[lower:sub(1, -4) .. 'f'] or map[lower:sub(1, -4) .. 'fe']
    end
    if not id and lower:sub(-2) == 'es' then
      id = map[lower:sub(1, -3)]
    end
    if not id and lower:sub(-1) == 's' then
      id = map[lower:sub(1, -2)]
    end
  end

  resolvedNameCache[lower] = id or false
  return id
end

local function extractCount(label)
  if type(label) ~= 'string' then return 1 end
  local num = label:match('^%s*(%d+)%s+')
  return tonumber(num) or 1
end

local function pickTierColor(value, lootCfg, baseColor)
  if not lootCfg or lootCfg.colorItemsByValue ~= true then
    return baseColor
  end
  if not value or value <= 0 then
    return baseColor
  end
  local tiers = lootCfg.tiers
  if type(tiers) ~= 'table' then
    return baseColor
  end

  local bestMin = -1
  local bestColor = nil
  for i = 1, #tiers do
    local t = tiers[i]
    if type(t) == 'table' and t.enabled == true then
      local minVal = tonumber(t.minValue) or 0
      if value >= minVal and minVal >= bestMin then
        bestMin = minVal
        bestColor = t.color
      end
    end
  end
  return bestColor or baseColor
end

local function computeItemValue(itemId, qty, lootCfg)
  if not itemId or itemId <= 0 then
    return 0
  end
  if not BarbelLib or not BarbelLib.ItemPrices then
    return 0
  end
  local priority = (lootCfg and type(lootCfg.pricePriority) == 'table' and #lootCfg.pricePriority > 0)
    and lootCfg.pricePriority
    or { 'cyclopedia', 'market', 'npc' }
  local mode = (lootCfg and lootCfg.priceMode) or 'total'
  if mode == 'unit' then
    return BarbelLib.ItemPrices.getPriceByPriority(itemId, priority)
  end
  return BarbelLib.ItemPrices.getStackPriceByPriority(itemId, qty, priority)
end

local function formatGpNumber(num)
  local s = tostring(math.floor(tonumber(num) or 0))
  return s:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^%s+', '')
end

local function computeSummaryStackValue(itemId, qty, lootCfg)
  if not itemId or itemId <= 0 then
    return 0
  end
  if not BarbelLib or not BarbelLib.ItemPrices then
    return 0
  end
  local priority = (lootCfg and type(lootCfg.valueSummaryPriority) == 'table' and #lootCfg.valueSummaryPriority > 0)
    and lootCfg.valueSummaryPriority
    or (lootCfg and type(lootCfg.pricePriority) == 'table' and #lootCfg.pricePriority > 0 and lootCfg.pricePriority)
    or { 'cyclopedia', 'market', 'npc' }
  return BarbelLib.ItemPrices.getStackPriceByPriority(itemId, qty, priority)
end

-- Tor glowny: tekst zawiera tokeny {clientId|itemLabel}
local function formatTokenizedBody(body, lootCfg, baseColor, wantSummary)
  local parts = {}
  local pos = 1
  local len = #body
  local totalSummary = 0

  while pos <= len do
    local s, e, idStr, label = body:find('{(%d+)|([^}]*)}', pos)
    if not s then
      if pos <= len then
        parts[#parts + 1] = wrapColor(body:sub(pos), baseColor)
      end
      break
    end
    if s > pos then
      parts[#parts + 1] = wrapColor(body:sub(pos, s - 1), baseColor)
    end

    local itemId = tonumber(idStr)
    local qty = extractCount(label)
    local val = computeItemValue(itemId, qty, lootCfg)
    if wantSummary then
      totalSummary = totalSummary + computeSummaryStackValue(itemId, qty, lootCfg)
    end
    local col = pickTierColor(val, lootCfg, baseColor)
    parts[#parts + 1] = wrapColor(label, col)
    pos = e + 1
  end

  return table.concat(parts), totalSummary
end

-- Tor zapasowy: plain text rozdzielany przecinkami (z poszanowaniem nawiasow)
local function formatPlainBody(body, lootCfg, baseColor, wantSummary)
  local parts = {}
  local depth = 0
  local tokenStart = 1
  local len = #body
  local totalSummary = 0

  local function flushToken(tokenStr, sep)
    local lead, core, trail = tokenStr:match('^(%s*)(.-)(%s*)$')
    if lead and lead ~= '' then
      parts[#parts + 1] = wrapColor(lead, baseColor)
    end
    if core and core ~= '' then
      local lowerCore = core:lower()
      if lowerCore == 'nothing' or lowerCore == 'nothing.' then
        parts[#parts + 1] = wrapColor(core, baseColor)
      else
        local itemId = resolveItemIdByName(core)
        local qty = extractCount(core)
        local val = computeItemValue(itemId, qty, lootCfg)
        if wantSummary then
          totalSummary = totalSummary + computeSummaryStackValue(itemId, qty, lootCfg)
        end
        local col = pickTierColor(val, lootCfg, baseColor)
        parts[#parts + 1] = wrapColor(core, col)
      end
    end
    if trail and trail ~= '' then
      parts[#parts + 1] = wrapColor(trail, baseColor)
    end
    if sep and sep ~= '' then
      parts[#parts + 1] = wrapColor(sep, baseColor)
    end
  end

  for i = 1, len do
    local ch = body:sub(i, i)
    if ch == '(' then
      depth = depth + 1
    elseif ch == ')' and depth > 0 then
      depth = depth - 1
    elseif ch == ',' and depth == 0 then
      flushToken(body:sub(tokenStart, i - 1), ',')
      tokenStart = i + 1
    end
  end

  if tokenStart <= len then
    flushToken(body:sub(tokenStart), nil)
  end

  return table.concat(parts), totalSummary
end

-- Formatuje cala linie lootu do skladni setColoredText("{tekst, #RRGGBB}...").
function M.format(rawText, cfg, mode)
  local lootCfg = cfg and cfg.lootLog or nil
  local baseColor = (lootCfg and lootCfg.baseTextColor) or '#FFFFFF'
  if type(rawText) ~= 'string' or rawText == '' then
    return wrapColor(tostring(rawText or ''), baseColor), baseColor
  end

  local highlightBoss = (lootCfg == nil) or (lootCfg.highlightBossName == true)
  local bossColor = (lootCfg and lootCfg.bossNameColor) or '#FFD700'

  local headerStr = ''
  local body = rawText

  -- Format 1: Reward Chest ("The following items dropped by <Boss> are available in your reward chest: ...")
  local rcPre, rcBoss, rcPost, rcBody = rawText:match('^(The following items dropped by )(.+)( are available in your reward chest:%s*)(.*)$')
  if rcBoss then
    local nameCol = highlightBoss and bossColor or baseColor
    headerStr = wrapColor(rcPre, baseColor) .. wrapColor(rcBoss, nameCol) .. wrapColor(rcPost, baseColor)
    body = rcBody or ''
  else
    -- Format 2: Standardowy ("Loot of <Creature>: ...")
    local loPre, loName, loPost, loBody = rawText:match('^(Loot of )([^:]+)(:%s*)(.*)$')
    if loName then
      local isBoss = bossRegistry and bossRegistry.isBoss(loName) or false
      local nameCol = (highlightBoss and isBoss) and bossColor or baseColor
      headerStr = wrapColor(loPre, baseColor) .. wrapColor(loName, nameCol) .. wrapColor(loPost, baseColor)
      body = loBody or ''
    end
  end

  local wantSummary = (lootCfg ~= nil) and (lootCfg.showValueSummary == true)
  local bodyStr = ''
  local totalSummary = 0
  if body ~= '' then
    if body:find('{', 1, true) and body:find('|', 1, true) then
      bodyStr, totalSummary = formatTokenizedBody(body, lootCfg, baseColor, wantSummary)
    else
      bodyStr, totalSummary = formatPlainBody(body, lootCfg, baseColor, wantSummary)
    end
  end

  local summaryStr = ''
  if wantSummary and totalSummary > 0 then
    local sumColor = (lootCfg and lootCfg.valueSummaryColor) or '#F5A623'
    summaryStr = wrapColor(' [' .. formatGpNumber(totalSummary) .. ' gp]', sumColor)
  end

  return headerStr .. bodyStr .. summaryStr, baseColor
end

function M.invalidateCache()
  nameToIdMap = nil
  resolvedNameCache = {}
end

function M.terminate()
  bossRegistry = nil
  nameToIdMap = nil
  resolvedNameCache = {}
end

return M
