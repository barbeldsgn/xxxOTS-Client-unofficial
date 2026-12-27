-- Dwuuchwytowy suwak zakresu ceny (0%..99% krzywa potegowa do dynamicMax, 100% = brak limitu).

local M = {}

local CURVE_EXP = 2.5
local MAX_FINITE_T = 0.99

local trackWidget = nil
local fillWidget = nil
local minThumb = nil
local maxThumb = nil
local maxLabel = nil

local dynamicMax = 0
local minT = 0.0
local maxT = 1.0
local minPriceVal = 0
local maxPriceVal = nil -- nil = unlimited (100%)
local activeThumb = nil -- 'min' | 'max' | nil
local commitEvent = nil
local callbacks = nil

local function cancelCommit()
  if commitEvent then
    removeEvent(commitEvent)
    commitEvent = nil
  end
end

local function clamp(val, lo, hi)
  if val < lo then return lo end
  if val > hi then return hi end
  return val
end

local function tToPrice(t, isMaxThumb)
  if isMaxThumb and t > MAX_FINITE_T then
    return nil, true
  end
  if dynamicMax <= 0 or t <= 0 then
    return 0, false
  end
  local clampedT = math.min(t, MAX_FINITE_T)
  local norm = clampedT / MAX_FINITE_T
  local price = math.floor(dynamicMax * (norm ^ CURVE_EXP) + 0.5)
  if clampedT >= MAX_FINITE_T then
    price = dynamicMax
  end
  return price, false
end

local function priceToT(price, isUnlimited)
  if isUnlimited or price == nil then
    return 1.0
  end
  if dynamicMax <= 0 or price <= 0 then
    return 0.0
  end
  if price >= dynamicMax then
    return MAX_FINITE_T
  end
  local ratio = clamp(price / dynamicMax, 0, 1)
  return MAX_FINITE_T * (ratio ^ (1 / CURVE_EXP))
end

local function updateVisuals()
  if not trackWidget or trackWidget:isDestroyed() or not minThumb or not maxThumb then
    return
  end
  local trackW = trackWidget:getWidth()
  local thumbW = minThumb:getWidth()
  local usableW = math.max(1, trackW - thumbW)

  local minX = math.floor(minT * usableW + 0.5)
  local maxX = math.floor(maxT * usableW + 0.5)

  minThumb:setMarginLeft(minX)
  maxThumb:setMarginLeft(maxX)

  if fillWidget then
    local fillLeft = minX + math.floor(thumbW / 2)
    local fillRight = maxX + math.floor(thumbW / 2)
    fillWidget:setMarginLeft(fillLeft)
    fillWidget:setWidth(math.max(0, fillRight - fillLeft))
  end
end

local function notifyChange(immediate)
  if not callbacks then
    return
  end
  local isUnlimited = (maxPriceVal == nil)
  if callbacks.onPreview then
    callbacks.onPreview(minPriceVal, maxPriceVal, isUnlimited)
  end
  cancelCommit()
  if immediate then
    if callbacks.onCommit then
      callbacks.onCommit(minPriceVal, maxPriceVal, isUnlimited)
    end
  else
    commitEvent = scheduleEvent(function()
      commitEvent = nil
      if callbacks and callbacks.onCommit then
        callbacks.onCommit(minPriceVal, maxPriceVal, isUnlimited)
      end
    end, 60)
  end
end

local function mousePosToT(mousePos)
  if not trackWidget or not minThumb then
    return 0
  end
  local thumbW = minThumb:getWidth()
  local usableW = math.max(1, trackWidget:getWidth() - thumbW)
  local relX = mousePos.x - trackWidget:getX() - math.floor(thumbW / 2)
  return clamp(relX / usableW, 0, 1)
end

local function applyDrag(mousePos, immediate)
  if not activeThumb then
    return
  end
  local t = mousePosToT(mousePos)
  if activeThumb == 'min' then
    local cap = math.min(MAX_FINITE_T, maxT)
    minT = clamp(t, 0, cap)
    minPriceVal = tToPrice(minT, false)
    if maxPriceVal ~= nil and minPriceVal > maxPriceVal then
      minPriceVal = maxPriceVal
    end
  else
    maxT = clamp(t, minT, 1.0)
    if maxT > MAX_FINITE_T then
      maxT = 1.0
      maxPriceVal = nil
    else
      local p = tToPrice(maxT, true)
      if p < minPriceVal then
        p = minPriceVal
      end
      maxPriceVal = p
    end
  end
  updateVisuals()
  notifyChange(immediate)
end

function M.attach(widgets, cbs)
  M.detach()
  trackWidget = widgets.track
  fillWidget = widgets.fill
  minThumb = widgets.minThumb
  maxThumb = widgets.maxThumb
  maxLabel = widgets.maxLabel
  callbacks = cbs

  local function bindThumb(thumb, kind)
    if not thumb then return end
    thumb.onMousePress = function(_, mousePos, button)
      if button ~= MouseLeftButton then return false end
      activeThumb = kind
      applyDrag(mousePos, false)
      return true
    end
    thumb.onMouseMove = function(_, mousePos)
      if activeThumb == kind then
        applyDrag(mousePos, false)
        return true
      end
      return false
    end
    thumb.onMouseRelease = function(_, mousePos, button)
      if button == MouseLeftButton and activeThumb == kind then
        applyDrag(mousePos, true)
        activeThumb = nil
        return true
      end
      return false
    end
  end

  bindThumb(minThumb, 'min')
  bindThumb(maxThumb, 'max')

  if trackWidget then
    trackWidget.onMousePress = function(_, mousePos, button)
      if button ~= MouseLeftButton then return false end
      local t = mousePosToT(mousePos)
      local distMin = math.abs(t - minT)
      local distMax = math.abs(t - maxT)
      activeThumb = (distMin <= distMax) and 'min' or 'max'
      applyDrag(mousePos, false)
      return true
    end
    trackWidget.onMouseMove = function(_, mousePos)
      if activeThumb then
        applyDrag(mousePos, false)
        return true
      end
      return false
    end
    trackWidget.onMouseRelease = function(_, mousePos, button)
      if button == MouseLeftButton and activeThumb then
        applyDrag(mousePos, true)
        activeThumb = nil
        return true
      end
      return false
    end
  end

  updateVisuals()
end

function M.setDynamicMax(newMax, formattedLabel)
  dynamicMax = math.max(0, tonumber(newMax) or 0)
  if maxLabel and not maxLabel:isDestroyed() then
    maxLabel:setText(formattedLabel or (dynamicMax > 0 and (tostring(dynamicMax) .. '+') or '0'))
  end
  -- Przelicz pozycje uchwytow zachowujac 100% (brak limitu) jesli bylo ustawione
  minT = clamp(priceToT(minPriceVal, false), 0, MAX_FINITE_T)
  if maxPriceVal == nil then
    maxT = 1.0
  else
    maxT = clamp(priceToT(maxPriceVal, false), minT, MAX_FINITE_T)
  end
  updateVisuals()
end

function M.setValues(minVal, maxVal, isUnlimited)
  minPriceVal = math.max(0, tonumber(minVal) or 0)
  if isUnlimited or maxVal == nil then
    maxPriceVal = nil
    maxT = 1.0
    minT = clamp(priceToT(minPriceVal, false), 0, MAX_FINITE_T)
  else
    maxPriceVal = math.max(minPriceVal, tonumber(maxVal) or 0)
    minT = clamp(priceToT(minPriceVal, false), 0, MAX_FINITE_T)
    maxT = clamp(priceToT(maxPriceVal, false), minT, MAX_FINITE_T)
  end
  updateVisuals()
end

function M.detach()
  cancelCommit()
  activeThumb = nil
  trackWidget = nil
  fillWidget = nil
  minThumb = nil
  maxThumb = nil
  maxLabel = nil
  callbacks = nil
end

return M
