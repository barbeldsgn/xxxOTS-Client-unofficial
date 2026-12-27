-- Przywraca opisy ulepszonych czarow w Wheel of Destiny:
-- 1. Naprawia kolizje setStringColor(t, text, color) w sandboxie game_wheel.
-- 2. Konwertuje tabele z getConvictionBonus() na czysty string dla Label:setText(),
--    poniewaz Label:setColoredText(table) w tej binarce nie renderuje tabeli.

local M = {}

local hadOwnSetStringColor = false
local origWheelSetStringColor = nil
local fallbackGlobalSetStringColor = nil
local wrappedSetStringColor = nil

local origGetConvictionBonus = nil
local wrappedGetConvictionBonus = nil

local function formatColoredTableToString(t)
  local parts = {}
  local stageNum = 0
  for i = 1, #t, 2 do
    local chunk = t[i]
    if type(chunk) == 'string' and chunk ~= '' then
      -- W bonus.lua ikony poziomow I / II to pojedyncze zepsute bajty non-ASCII
      local isGlyphPlaceholder = (chunk:len() <= 3 and chunk:byte(1) >= 128)
      if isGlyphPlaceholder then
        stageNum = stageNum + 1
        table.insert(parts, stageNum == 1 and 'I' or 'II')
      else
        table.insert(parts, chunk)
      end
    end
  end
  return table.concat(parts)
end

function M.init()
  local wheelMod = modules and modules.game_wheel
  if not wheelMod then
    g_logger.warning('[BarbelQoL/WheelDesc] Brak celu hooka: modules.game_wheel')
    return
  end

  origWheelSetStringColor = rawget(wheelMod, 'setStringColor')
  hadOwnSetStringColor = (origWheelSetStringColor ~= nil)
  fallbackGlobalSetStringColor = wheelMod.setStringColor

  wrappedSetStringColor = function(first, second, third)
    if type(first) == 'table' then
      table.insert(first, second)
      table.insert(first, third)
      return first
    end
    if type(fallbackGlobalSetStringColor) == 'function' then
      return fallbackGlobalSetStringColor(first, second, third)
    end
    return first
  end
  wheelMod.setStringColor = wrappedSetStringColor

  if type(wheelMod.getConvictionBonus) == 'function' then
    origGetConvictionBonus = wheelMod.getConvictionBonus
    wrappedGetConvictionBonus = function(index, fullMessage)
      local res = origGetConvictionBonus(index, fullMessage)
      if type(res) == 'table' and #res > 0 then
        local ok, text = xpcall(function()
          return formatColoredTableToString(res)
        end, debug.traceback)
        if ok and type(text) == 'string' and text ~= '' then
          return text
        end
      end
      return res
    end
    wheelMod.getConvictionBonus = wrappedGetConvictionBonus
  end
end

function M.terminate()
  local wheelMod = modules and modules.game_wheel
  if wheelMod then
    if origGetConvictionBonus and wheelMod.getConvictionBonus == wrappedGetConvictionBonus then
      wheelMod.getConvictionBonus = origGetConvictionBonus
    end
    if rawget(wheelMod, 'setStringColor') == wrappedSetStringColor then
      if hadOwnSetStringColor then
        wheelMod.setStringColor = origWheelSetStringColor
      else
        wheelMod.setStringColor = nil
      end
    end
  end

  hadOwnSetStringColor = false
  origWheelSetStringColor = nil
  fallbackGlobalSetStringColor = nil
  wrappedSetStringColor = nil
  origGetConvictionBonus = nil
  wrappedGetConvictionBonus = nil
end

return M
