-- Precyzyjna obsluga poziomych suwakow (dokladny zakres min..max, m.in. 0..100% bez buga 1%).

local M = {}

local function clamp(val, minV, maxV)
  if val < minV then return minV end
  if val > maxV then return maxV end
  return val
end

local function snapToStep(val, minV, maxV, stepV)
  if stepV <= 1 then
    return clamp(math.floor(val + 0.5), minV, maxV)
  end
  local offset = val - minV
  local snapped = minV + math.floor((offset / stepV) + 0.5) * stepV
  return clamp(snapped, minV, maxV)
end

local function valueFromMouseX(bar, mouseX, minV, maxV, stepV)
  local decBtn = bar:getChildById('decrementButton')
  local incBtn = bar:getChildById('incrementButton')
  local slider = bar:getChildById('sliderButton')

  local decW = decBtn and (decBtn:getWidth() + decBtn:getMarginLeft() + decBtn:getMarginRight()) or 0
  local incW = incBtn and (incBtn:getWidth() + incBtn:getMarginLeft() + incBtn:getMarginRight()) or 0
  local sliderW = slider and slider:getWidth() or 12

  local trackLeft = bar:getX() + decW + (sliderW / 2)
  local trackRight = bar:getX() + bar:getWidth() - incW - (sliderW / 2)
  local usable = trackRight - trackLeft

  if usable <= 1 then
    return minV
  end

  local ratio = (mouseX - trackLeft) / usable
  if ratio <= 0.01 then
    return minV
  elseif ratio >= 0.99 then
    return maxV
  end

  local raw = minV + ratio * (maxV - minV)
  return snapToStep(raw, minV, maxV, stepV)
end

function M.setup(bar, minV, maxV, stepV, initialValue, onChange)
  if not bar or bar:isDestroyed() then return end

  minV = tonumber(minV) or 0
  maxV = tonumber(maxV) or 100
  stepV = math.max(1, tonumber(stepV) or 1)
  local cur = clamp(tonumber(initialValue) or minV, minV, maxV)

  bar:setMinimum(minV)
  bar:setMaximum(maxV)
  bar:setStep(stepV)
  if bar.setIncrementStep then
    bar:setIncrementStep(stepV)
  end
  bar.shiftIncrement = math.max(stepV, 5)
  bar.ctrlIncrement = math.max(stepV, 10)
  bar:setValue(cur)

  bar.onValueChange = function(_, value)
    local v = clamp(tonumber(value) or minV, minV, maxV)
    if type(onChange) == 'function' then
      onChange(v)
    end
  end

  -- Precyzyjne klikniecie w tor suwaka (gwarantuje 0 na lewym skraju i 100 na prawym)
  bar.onClick = function(self)
    local mousePos = g_window.getMousePosition()
    local newVal = valueFromMouseX(self, mousePos.x, minV, maxV, stepV)
    self:setValue(newVal)
  end

  -- Precyzyjne przeciaganie uchwytu (omija blad range = max - min + 1 w uiscrollbar.lua)
  local slider = bar:getChildById('sliderButton')
  if slider and not slider:isDestroyed() then
    slider.onMouseMove = function(_, mousePos)
      if g_mouse.isPressed(MouseLeftButton) and slider:isPressed() then
        local newVal = valueFromMouseX(bar, mousePos.x, minV, maxV, stepV)
        bar:setValue(newVal)
        return true
      end
      return false
    end
  end
end

return M
