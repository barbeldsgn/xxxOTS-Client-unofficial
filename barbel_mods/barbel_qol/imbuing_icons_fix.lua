-- Naprawia ikony w old_design/imbuing.lua (protokol < 1510):
-- old_design/imbuing.lua uzywa blednie activeSlot[1].id + getCorrectIconId()
-- zamiast prawdziwego activeSlot[1].imageId wysylanego przez serwer
-- (np. 48 = Vampirism, 51 = Void, 66 = Epiphany).

local M = {}

local MODERN_IMBUEMENT_VERSION = 1510
local connected = false
local applyEvent = nil

local function cancelApplyEvent()
  if applyEvent then
    removeEvent(applyEvent)
    applyEvent = nil
  end
end

local function applyCorrectSlotIcons(slotImageIds)
  if not rootWidget or rootWidget:isDestroyed() then
    return
  end
  local win = rootWidget:recursiveGetChildById('imbuingWindow')
  if not win or win:isDestroyed() then
    return
  end
  local slotsPanel = win:recursiveGetChildById('slots')
  if not slotsPanel or slotsPanel:isDestroyed() then
    return
  end

  for slotIdx, imageId in pairs(slotImageIds) do
    local slotBtn = slotsPanel:getChildById('slot' .. slotIdx)
    if slotBtn and not slotBtn:isDestroyed() then
      local slotIcon = slotBtn:getChildById('icon')
      if slotIcon and not slotIcon:isDestroyed() then
        slotIcon:setImageSource('/images/game/imbuing/icons/' .. imageId)
        slotIcon:setImageClip(torect('0 0 64 64'))
      end

      -- Owijamy onClick slotu, bo old_design/imbuing.lua nadpisuje ikone przy kazdym kliknieciu
      local origClick = slotBtn.onClick
      if type(origClick) == 'function' and not slotBtn._barbelClickWrapped then
        slotBtn._barbelClickWrapped = true
        slotBtn.onClick = function(widget, ...)
          local res = origClick(widget, ...)
          local icon = widget and not widget:isDestroyed() and widget:getChildById('icon')
          if icon and not icon:isDestroyed() then
            icon:setImageSource('/images/game/imbuing/icons/' .. imageId)
            icon:setImageClip(torect('0 0 64 64'))
          end
          return res
        end
      end
    end
  end
end

local function onImbuementItem(itemId, tier, slots, activeSlots, imbuements)
  if not g_game or g_game.getClientVersion() >= MODERN_IMBUEMENT_VERSION then
    return
  end
  if type(activeSlots) ~= 'table' then
    return
  end

  local slotImageIds = {}
  for idx, slotData in pairs(activeSlots) do
    if type(slotData) == 'table' and type(slotData[1]) == 'table' then
      local imgId = slotData[1].imageId
      if type(imgId) == 'number' and imgId > 0 then
        slotImageIds[idx] = imgId
      end
    end
  end

  if next(slotImageIds) == nil then
    return
  end

  cancelApplyEvent()
  local ok, err = xpcall(function()
    applyCorrectSlotIcons(slotImageIds)
    applyEvent = scheduleEvent(function()
      applyEvent = nil
      applyCorrectSlotIcons(slotImageIds)
    end, 15)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL/ImbuIcons] Blad w onImbuementItem:\n' .. tostring(err))
  end
end

function M.init()
  if not connected and g_game then
    connect(g_game, {
      onImbuementItem = onImbuementItem,
    })
    connected = true
  end
end

function M.terminate()
  cancelApplyEvent()
  if connected and g_game then
    disconnect(g_game, {
      onImbuementItem = onImbuementItem,
    })
    connected = false
  end
end

return M
