-- Fabryka pojedynczych wierszy opcji wewnatrz kart (checkbox, combobox, slider, button, custom).

local SliderControl = dofile('slider_control.lua')

local M = {}

local function attachHelpTooltip(row, tooltip)
  local icon = row:getChildById('helpIcon')
  if not icon then return end
  if type(tooltip) == 'string' and tooltip ~= '' then
    icon:setVisible(true)
    icon:setTooltip(tooltip)
  else
    icon:setVisible(false)
  end
end

function M.buildRow(parent, opt, ctx)
  local rowType = opt.type or 'checkbox'
  local row = nil
  local baseHeight = 20

  if rowType == 'checkbox' then
    row = g_ui.createWidget('BarbelOptRowCheck', parent)
    baseHeight = 20
    local cb = row:getChildById('checkBox')
    if cb then
      cb:setText(opt.label or opt.id)
      ctx.setSyncing(true)
      cb:setChecked(ctx.getVal(opt) == true)
      ctx.setSyncing(false)
      cb.onCheckChange = function(_, checked)
        ctx.setVal(opt, checked)
        if checked and opt.mutuallyExclusiveWith then
          local other = ctx.rowRegistry[opt.mutuallyExclusiveWith]
          if other and other.control and not other.control:isDestroyed() then
            ctx.setSyncing(true)
            other.control:setChecked(false)
            ctx.setSyncing(false)
          end
        end
        ctx.updateDependencies()
      end
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = cb, baseHeight = baseHeight }
    end
    attachHelpTooltip(row, opt.tooltip)

  elseif rowType == 'combobox' then
    row = g_ui.createWidget('BarbelOptRowCombo', parent)
    baseHeight = 24
    local lbl = row:getChildById('label')
    local combo = row:getChildById('comboBox')
    if lbl then lbl:setText(opt.label or opt.id) end
    if combo then
      combo:clearOptions()
      local choices = type(opt.choicesProvider) == 'function' and opt.choicesProvider() or (opt.choices or {})
      for i = 1, #choices do
        combo:addOption(choices[i].label, choices[i].data)
      end
      local cur = ctx.getVal(opt)
      ctx.setSyncing(true)
      if cur ~= nil then
        combo:setCurrentOptionByData(cur, true)
      end
      ctx.setSyncing(false)
      combo.onOptionChange = function(self)
        local current = self:getCurrentOption()
        if current then
          ctx.setVal(opt, current.data)
          ctx.updateDependencies()
        end
      end
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = combo, baseHeight = baseHeight }
    end
    attachHelpTooltip(row, opt.tooltip)

  elseif rowType == 'slider' then
    row = g_ui.createWidget('BarbelOptRowSlider', parent)
    baseHeight = 22
    local lbl = row:getChildById('label')
    local bar = row:getChildById('valueBar')
    local minV = opt.min or 0
    local maxV = opt.max or 100
    local stepV = opt.step or 1
    local cur = tonumber(ctx.getVal(opt)) or minV
    cur = math.max(minV, math.min(maxV, cur))

    local function formatLbl(v)
      if type(opt.format) == 'function' then
        return opt.format(v)
      end
      return string.format('%s: %d', opt.label or opt.id, v)
    end

    if lbl then lbl:setText(formatLbl(cur)) end
    if bar then
      ctx.setSyncing(true)
      SliderControl.setup(bar, minV, maxV, stepV, cur, function(value)
        if lbl and not lbl:isDestroyed() then
          lbl:setText(formatLbl(value))
        end
        ctx.setVal(opt, value)
      end)
      ctx.setSyncing(false)
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = bar, label = lbl, baseHeight = baseHeight }
    end
    attachHelpTooltip(row, opt.tooltip)

  elseif rowType == 'button' then
    row = g_ui.createWidget('BarbelOptRowButton', parent)
    baseHeight = 24
    local lbl = row:getChildById('label')
    local btn = row:getChildById('actionBtn')
    if lbl then lbl:setText(opt.label or opt.id) end
    if btn then
      btn:setText(opt.buttonText or 'Run')
      btn.onClick = function()
        if type(opt.onClick) == 'function' then
          local ok, err = xpcall(opt.onClick, debug.traceback)
          if not ok then
            g_logger.error('[BarbelOptions] Blad akcji przycisku ' .. tostring(opt.id) .. ':\n' .. tostring(err))
          end
        end
      end
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = btn, baseHeight = baseHeight }
    end

  elseif rowType == 'color' then
    row = g_ui.createWidget('BarbelOptRowColor', parent)
    baseHeight = 22
    local lbl = row:getChildById('label')
    local swatch = row:getChildById('colorSwatch')
    local cp = ctx.colorPicker
    if lbl then lbl:setText(opt.label or opt.id) end
    if swatch and cp then
      local cur = cp.normalizeHex(ctx.getVal(opt)) or '#FFFFFF'
      cp.applySwatch(swatch, cur)
      swatch.onClick = function(self)
        local currentHex = cp.normalizeHex(ctx.getVal(opt)) or '#FFFFFF'
        cp.open(self, currentHex, function(pickedHex)
          cp.applySwatch(self, pickedHex)
          ctx.setVal(opt, pickedHex)
          ctx.updateDependencies()
        end)
      end
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = swatch, baseHeight = baseHeight }
    end
    attachHelpTooltip(row, opt.tooltip)

  elseif rowType == 'color_toggle' then
    row = g_ui.createWidget('BarbelOptRowColorToggle', parent)
    baseHeight = 22
    local cb = row:getChildById('checkBox')
    local swatch = row:getChildById('colorSwatch')
    local cp = ctx.colorPicker
    local cur = ctx.getVal(opt)
    local curEnabled = type(cur) == 'table' and (cur.enabled == true) or false
    local curColor = (cp and cp.normalizeHex(type(cur) == 'table' and cur.color or nil)) or '#FFFFFF'

    if cb then
      cb:setText(opt.label or opt.id)
      ctx.setSyncing(true)
      cb:setChecked(curEnabled)
      ctx.setSyncing(false)
    end
    if swatch and cp then
      cp.applySwatch(swatch, curColor)
      swatch:setEnabled(curEnabled)
      swatch.onClick = function(self)
        local latest = ctx.getVal(opt)
        local isEn = type(latest) == 'table' and (latest.enabled == true) or false
        local latestHex = cp.normalizeHex(type(latest) == 'table' and latest.color or nil) or '#FFFFFF'
        cp.open(self, latestHex, function(pickedHex)
          cp.applySwatch(self, pickedHex)
          ctx.setVal(opt, { enabled = isEn, color = pickedHex })
          ctx.updateDependencies()
        end)
      end
    end
    if cb then
      cb.onCheckChange = function(_, checked)
        local latest = ctx.getVal(opt)
        local latestHex = (cp and cp.normalizeHex(type(latest) == 'table' and latest.color or nil)) or '#FFFFFF'
        if swatch and not swatch:isDestroyed() then
          swatch:setEnabled(checked == true)
        end
        ctx.setVal(opt, { enabled = checked == true, color = latestHex })
        ctx.updateDependencies()
      end
    end
    ctx.rowRegistry[opt.id] = { opt = opt, row = row, control = cb, swatch = swatch, baseHeight = baseHeight }
    attachHelpTooltip(row, opt.tooltip)

  elseif rowType == 'subheader' then
    row = g_ui.createWidget('BarbelOptSubHeader', parent)
    baseHeight = 16
    local lbl = row:getChildById('title')
    if lbl then
      lbl:setText(opt.label or '')
    end

  elseif rowType == 'custom' and type(opt.build) == 'function' then
    row = opt.build(parent)
    if row then
      baseHeight = row:getHeight()
      ctx.rowRegistry[opt.id] = { opt = opt, row = row, baseHeight = baseHeight }
    end
  end

  return row, baseHeight
end

return M
