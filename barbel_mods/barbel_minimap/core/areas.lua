-- Rozpoznawanie nazwy strefy dla pozycji (x, y, z) z bazy barbel_wiki/custom/minimap-areas-info.lua

local M = {}

local FALLBACK_FILE = '/mods/barbel_mods/barbel_wiki/custom/minimap-areas-info.lua'
local DEFAULT_SERVER_NAME = 'XXXOTS Long'

local areaData = nil
local lastX, lastY, lastZ = nil, nil, nil
local lastLabel = nil

local function loadAreaData()
  if areaData ~= nil then
    return areaData
  end

  if BarbelWiki and type(BarbelWiki.get) == 'function' then
    local ok, data = pcall(BarbelWiki.get, 'minimap-areas-info')
    if ok and type(data) == 'table' then
      areaData = data
      return areaData
    end
  end

  if g_resources and g_resources.fileExists(FALLBACK_FILE) then
    local ok, data = xpcall(function() return dofile(FALLBACK_FILE) end, debug.traceback)
    if ok and type(data) == 'table' then
      areaData = data
      return areaData
    else
      g_logger.error('[BarbelMinimap] Blad ladowania bazy stref: ' .. tostring(data))
    end
  end

  areaData = { customAreas = {}, areas = {} }
  return areaData
end

local function matchList(list, x, y, z, exactFloor)
  if type(list) ~= 'table' then
    return nil
  end

  for i = 1, #list do
    local e = list[i]
    if x >= e[1] and x <= e[3] and y >= e[2] and y <= e[4] then
      local ez = e[5]
      if exactFloor then
        if ez == nil or ez == z then
          return e[6]
        end
      else
        return e[6]
      end
    end
  end

  return nil
end

function M.getFallbackTitle()
  local worldName = nil
  if g_game and type(g_game.getWorldName) == 'function' then
    local ok, w = pcall(g_game.getWorldName)
    if ok and type(w) == 'string' and w ~= '' then
      worldName = w
    end
  end
  return (worldName or DEFAULT_SERVER_NAME) .. ' Minimap'
end

function M.getAreaName(pos)
  if not pos or not pos.x or not pos.y or not pos.z then
    return M.getFallbackTitle()
  end

  if pos.x == lastX and pos.y == lastY and pos.z == lastZ and lastLabel then
    return lastLabel
  end

  local data = loadAreaData()
  local label = matchList(data.customAreas, pos.x, pos.y, pos.z, true)
    or matchList(data.areas, pos.x, pos.y, pos.z, true)
    or matchList(data.areas, pos.x, pos.y, pos.z, false)
    or M.getFallbackTitle()

  lastX, lastY, lastZ = pos.x, pos.y, pos.z
  lastLabel = label
  return label
end

function M.resetCache()
  lastX, lastY, lastZ = nil, nil, nil
  lastLabel = nil
end

return M
