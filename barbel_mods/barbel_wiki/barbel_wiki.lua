-- barbel_wiki/barbel_wiki.lua
local BarbelWiki = {}

local BASE_PATH = "/mods/barbel_mods/barbel_wiki/" -- dopasuj np. do "/modules/barbel_wiki/" w kliencie
local cache = {}
local manifest = nil
local astralByName = nil

local function loadLuaFile(relPath)
  local fullPath = BASE_PATH .. relPath
  if g_resources and g_resources.fileExists and not g_resources.fileExists(fullPath) then
    return nil
  end
  local ok, res = pcall(dofile, fullPath)
  return ok and res or nil
end

local CUSTOM_MODULES = {
  ["astral-sources-info"] = "custom/astral-sources-info.lua",
}

local CUSTOM_ALIASES = {
  astral_sources_info = "astral-sources-info",
  astral_sources = "astral-sources-info",
}

function BarbelWiki.init(customBasePath)
  if customBasePath then BASE_PATH = customBasePath end
  cache = {}
  manifest = loadLuaFile("manifest.lua") or { generated = "unknown", modules = {}, aliases = {}, groups = {} }
  manifest.modules = manifest.modules or {}
  manifest.aliases = manifest.aliases or {}

  for k, v in pairs(CUSTOM_MODULES) do
    manifest.modules[k] = v
  end
  for k, v in pairs(CUSTOM_ALIASES) do
    manifest.aliases[k] = v
  end

  return manifest ~= nil
end

function BarbelWiki.reload()
  return BarbelWiki.init()
end

function BarbelWiki.getVersion()
  if not manifest then BarbelWiki.init() end
  return manifest.generated
end

function BarbelWiki.listModules()
  if not manifest then BarbelWiki.init() end
  local list = {}
  for name in pairs(manifest.modules or {}) do
    table.insert(list, name)
  end
  table.sort(list)
  return list
end

function BarbelWiki.get(name)
  if not manifest then BarbelWiki.init() end
  local modKey = manifest.modules[name] and name or (manifest.aliases and manifest.aliases[name])
  if not modKey then return nil end

  if cache[modKey] ~= nil then return cache[modKey] end
  local rel = manifest.modules[modKey]
  if not rel then return nil end

  cache[modKey] = loadLuaFile(rel)
  return cache[modKey]
end

function BarbelWiki.getGroup(groupName, subName)
  if not manifest then BarbelWiki.init() end
  local cacheKey = "grp:" .. groupName .. ":" .. subName
  if cache[cacheKey] ~= nil then return cache[cacheKey] end

  local grp = manifest.groups and manifest.groups[groupName]
  local rel = grp and grp[subName]
  if not rel then return nil end

  cache[cacheKey] = loadLuaFile(rel)
  return cache[cacheKey]
end

function BarbelWiki.loadAll()
  if not manifest then BarbelWiki.init() end
  for modKey in pairs(manifest.modules or {}) do
    BarbelWiki.get(modKey)
  end
  return cache
end

-- =========================================================
-- HELPERY DLA SKRYPTOW
-- =========================================================

function BarbelWiki.getMonster(name)
  local m = BarbelWiki.get("monsters-info")
  return (m and name) and m[string.lower(name)] or nil
end

function BarbelWiki.getBoss(name)
  local b = BarbelWiki.get("bosses-info")
  return (b and name) and b[string.lower(name)] or nil
end

function BarbelWiki.getBestElement(name)
  local e = BarbelWiki.getBoss(name) or BarbelWiki.getMonster(name)
  if not e or not e.elements then return nil, 0 end
  local bestElem, bestVal = nil, 999
  for elem, val in pairs(e.elements) do
    if val < bestVal then bestVal, bestElem = val, elem end
  end
  return bestElem, bestVal
end

function BarbelWiki.isImmuneTo(name, element)
  local e = BarbelWiki.getBoss(name) or BarbelWiki.getMonster(name)
  if not e or not e.elements or not element then return false end
  return (e.elements[string.lower(element)] or 0) >= 100
end

function BarbelWiki.getItem(idOrName)
  local items = BarbelWiki.get("items-info")
  if not items or not idOrName then return nil end
  local num = tonumber(idOrName)
  if num then return items.byId[num], num end
  local id = items.nameToId[string.lower(tostring(idOrName))]
  return id and items.byId[id] or nil, id
end

function BarbelWiki.getEquipment(idOrName)
  local eq = BarbelWiki.get("equipment-info")
  if not eq or not idOrName then return nil end
  local num = tonumber(idOrName)
  if num then return eq.byId[num] end
  return eq.byName[string.lower(tostring(idOrName))]
end

function BarbelWiki.getCustomItem(idOrName)
  local ci = BarbelWiki.get("custom-items-info")
  if not ci or not idOrName then return nil end
  local num = tonumber(idOrName)
  if num then return ci.byId[num] end
  return ci.byName[string.lower(tostring(idOrName))]
end

function BarbelWiki.getWeaponLevel(itemId)
  local wl = BarbelWiki.get("weapons-info")
  return (wl and wl.byId) and wl.byId[tonumber(itemId)] or nil
end

function BarbelWiki.getBisSet(vocKey)
  local bis = BarbelWiki.get("bis-set")
  return (bis and bis.setsByKey and vocKey) and bis.setsByKey[string.lower(vocKey)] or nil
end

function BarbelWiki.getBossieroPoolByBoss(bossName)
  local bs = BarbelWiki.get("bossiero-info")
  if not bs or not bossName then return nil end
  local pkey = bs.bossToPool and bs.bossToPool[string.lower(bossName)]
  return (pkey and bs.poolsByKey) and bs.poolsByKey[pkey] or nil
end

function BarbelWiki.getHuntingTask(monsterName)
  local ht = BarbelWiki.get("hunting-info")
  return (ht and ht.pool and monsterName) and ht.pool[string.lower(monsterName)] or nil
end

function BarbelWiki.getKuzniaSpot(spotName)
  local kz = BarbelWiki.get("kuznia-info")
  return (kz and kz.expowiska and spotName) and kz.expowiska[string.lower(spotName)] or nil
end

function BarbelWiki.getNpc(name)
  local npcs = BarbelWiki.get("npcs-info")
  return (npcs and name) and npcs[string.lower(name)] or nil
end

function BarbelWiki.getQuest(name)
  local q = BarbelWiki.get("quests-info")
  return (q and name) and q[string.lower(name)] or nil
end

function BarbelWiki.getCommand(cmd)
  local c = BarbelWiki.get("commands-info")
  return (c and cmd) and c[string.lower(cmd)] or nil
end

function BarbelWiki.getAstralSources()
  return BarbelWiki.get("astral-sources-info")
end

function BarbelWiki.getAstralSource(name)
  if not name then return nil end
  if not astralByName then
    astralByName = {}
    local data = BarbelWiki.get("astral-sources-info")
    if data and data.items then
      for _, entry in ipairs(data.items) do
        if entry.name then
          astralByName[string.lower(entry.name)] = entry
        end
      end
    end
  end
  return astralByName[string.lower(name)]
end

setmetatable(BarbelWiki, {
  __index = function(_, key)
    return BarbelWiki.get(key)
  end
})

BarbelWiki.init()
_G.BarbelWiki = BarbelWiki
return BarbelWiki