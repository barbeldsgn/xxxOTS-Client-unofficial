-- System znacznikow (badge'y) 10x10 px dla Stasha (All Items) i plecakow (game_containers).
-- Stale sloty widzetow (bez destroyChildren w petli), sztywne skalowanie bez image-auto-resize, phantom: true.

local M = {}

local BADGE_SIZE = 10
local BADGE_STEP = 11 -- 10 px ikonka + 1 px odstepu

local BADGE_SPECS = {
  pinned    = { custom = '/mods/barbel_mods/barbel_stash/images/badges/badge_pinned.png',    fallback = '/images/game/actionbar/locked',           w = 9,  h = 9  },
  delivery  = { custom = '/mods/barbel_mods/barbel_stash/images/badges/badge_delivery.png',  fallback = '/images/ui/menubox',                       w = 11, h = 10 },
  imbuement = { custom = '/mods/barbel_mods/barbel_stash/images/badges/badge_imbuement.png', fallback = '/images/game/imbuing/imbue_green',         w = 10, h = 10 },
  npc       = { custom = '/mods/barbel_mods/barbel_stash/images/badges/badge_npc.png',       fallback = '/images/game/battle/icon-battlelist-npc',  w = 9,  h = 9  },
}

local resolvedPaths = nil
local tmpList = {}

local function resolvePaths()
  if resolvedPaths then
    return resolvedPaths
  end
  resolvedPaths = {}
  for key, spec in pairs(BADGE_SPECS) do
    if g_resources and g_resources.fileExists and g_resources.fileExists(spec.custom) then
      resolvedPaths[key] = spec.custom
    else
      resolvedPaths[key] = spec.fallback
    end
  end
  return resolvedPaths
end

function M.resetPathsCache()
  resolvedPaths = nil
end

local function ensureBadgeSlots(rowWidget, maxSlots)
  local slots = rowWidget._barbelBadgeSlots
  if slots and #slots == maxSlots then
    return slots
  end
  rowWidget:destroyChildren()
  slots = {}
  for i = 1, maxSlots do
    local icon = g_ui.createWidget('UIWidget', rowWidget)
    icon:setId('barbelBadge' .. i)
    icon:setSize({ width = BADGE_SIZE, height = BADGE_SIZE })
    icon:setImageFixedRatio(true)
    icon:setImageSmooth(false)
    icon:setPhantom(true)
    icon:setFocusable(false)
    icon:addAnchor(AnchorTop, 'parent', AnchorTop)
    icon:addAnchor(AnchorRight, 'parent', AnchorRight)
    icon:setMarginTop(0)
    icon:setMarginRight((i - 1) * BADGE_STEP)
    icon:hide()
    slots[i] = icon
  end
  rowWidget._barbelBadgeSlots = slots
  return slots
end

local function applyListToRow(rowWidget, list, count, maxSlots)
  if not rowWidget or rowWidget:isDestroyed() then
    return
  end
  if count <= 0 then
    local slots = rowWidget._barbelBadgeSlots
    if slots then
      for i = 1, #slots do
        if slots[i] and not slots[i]:isDestroyed() then
          slots[i]:hide()
        end
      end
    end
    rowWidget:hide()
    return
  end

  local paths = resolvePaths()
  local slots = ensureBadgeSlots(rowWidget, maxSlots)
  rowWidget:show()
  local shown = math.min(count, maxSlots)
  local offsetRight = 0
  for i = 1, maxSlots do
    local icon = slots[i]
    if icon and not icon:isDestroyed() then
      if i <= shown then
        local key = list[i]
        local src = paths[key]
        local spec = BADGE_SPECS[key]
        if src and spec then
          local w = spec.w or BADGE_SIZE
          local h = spec.h or BADGE_SIZE
          icon:setSize({ width = w, height = h })
          icon:setMarginRight(offsetRight)
          icon:setMarginTop(math.floor((BADGE_SIZE - h) / 2))
          icon:setImageSource(src)
          icon:show()
          offsetRight = offsetRight + w + 1
        else
          icon:hide()
        end
      else
        icon:hide()
      end
    end
  end
end

-- Znaczniki dla kafelka Stasha (wylacznie zakladka All Items; max 3 ikonki)
function M.applyStashBadges(itemBox, entry, activeTab, isPinned, dataProvider, traderKey)
  if not itemBox or itemBox:isDestroyed() then
    return
  end
  local rowWidget = itemBox:getChildById('badgeRow')
  if not rowWidget then
    return
  end
  if activeTab ~= 'all' or not entry or not entry.meta then
    applyListToRow(rowWidget, tmpList, 0, 3)
    return
  end

  local meta = entry.meta
  local count = 0

  if isPinned then
    count = count + 1
    tmpList[count] = 'pinned'
  end
  if meta.isDeliveryPool then
    count = count + 1
    tmpList[count] = 'delivery'
  end
  if meta.isImbuement then
    count = count + 1
    tmpList[count] = 'imbuement'
  end
  -- Twarde wykluczenie: badge NPC tylko gdy przedmiot NIE jest ani Imbuement, ani Delivery
  if not meta.isImbuement and not meta.isDeliveryPool and dataProvider and dataProvider.canSellToTrader(meta, traderKey) then
    count = count + 1
    tmpList[count] = 'npc'
  end

  applyListToRow(rowWidget, tmpList, count, 3)
end

function M.clearStashBadges(itemBox)
  if not itemBox or itemBox:isDestroyed() then
    return
  end
  local rowWidget = itemBox:getChildById('badgeRow')
  if rowWidget then
    applyListToRow(rowWidget, tmpList, 0, 3)
  end
end

-- Znaczniki O(1) dla slotu w plecaku (wylacznie Delivery i Imbuement, bez Tier > 0)
function M.applyContainerSlotBadges(itemWidget, item, dataProvider)
  if not itemWidget or itemWidget:isDestroyed() then
    return
  end

  local rowWidget = itemWidget:getChildById('barbelBadgeRow')

  if not item or not dataProvider then
    if rowWidget then
      applyListToRow(rowWidget, tmpList, 0, 2)
    end
    return
  end

  local itemId = item.getId and item:getId() or 0
  local tier = (item.getTier and item:getTier()) or 0
  if not itemId or itemId <= 0 or tier > 0 then
    if rowWidget then
      applyListToRow(rowWidget, tmpList, 0, 2)
    end
    return
  end

  local opts = BarbelLib and BarbelLib.containerBadgeOptions or nil
  local allowDelivery = (not opts) or (opts.showDelivery ~= false)
  local allowImbu = (not opts) or (opts.showImbu ~= false)

  local count = 0
  if allowDelivery and dataProvider.isDeliveryPoolItem(itemId) then
    count = count + 1
    tmpList[count] = 'delivery'
  end
  if allowImbu and dataProvider.isImbuementItem(itemId) then
    count = count + 1
    tmpList[count] = 'imbuement'
  end

  if count == 0 then
    if rowWidget then
      applyListToRow(rowWidget, tmpList, 0, 2)
    end
    return
  end

  if not rowWidget then
    rowWidget = g_ui.createWidget('UIWidget', itemWidget)
    rowWidget:setId('barbelBadgeRow')
    rowWidget:setSize({ width = 21, height = BADGE_SIZE })
    rowWidget:addAnchor(AnchorTop, 'parent', AnchorTop)
    rowWidget:addAnchor(AnchorRight, 'parent', AnchorRight)
    rowWidget:setMarginTop(1)
    rowWidget:setMarginRight(1)
    rowWidget:setPhantom(true)
    rowWidget:setFocusable(false)
  end

  applyListToRow(rowWidget, tmpList, count, 2)
end

function M.removeContainerSlotBadges(itemWidget)
  if not itemWidget or itemWidget:isDestroyed() then
    return
  end
  local rowWidget = itemWidget:getChildById('barbelBadgeRow')
  if rowWidget and not rowWidget:isDestroyed() then
    rowWidget:destroy()
  end
end

return M
