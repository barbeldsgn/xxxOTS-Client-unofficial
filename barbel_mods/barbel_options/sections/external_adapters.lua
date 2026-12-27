-- Defensywne adaptery statycznych etykiet dla zewnetrznych paneli (np. game_xxxraport).
-- Nie ingeruje w dynamiczne dane ani wysylke raportu.

local M = {}

local savedLabels = {}

local function setStaticText(widget, newText)
  if not widget or widget:isDestroyed() then return end
  savedLabels[#savedLabels + 1] = {
    widget = widget,
    kind = 'text',
    orig = widget:getText(),
  }
  pcall(function() widget:setText(newText) end)
end

local function setStaticPlaceholder(widget, newPlaceholder)
  if not widget or widget:isDestroyed() or not widget.setPlaceholder then return end
  savedLabels[#savedLabels + 1] = {
    widget = widget,
    kind = 'placeholder',
    orig = widget.getPlaceholder and widget:getPlaceholder() or '',
  }
  pcall(function() widget:setPlaceholder(newPlaceholder) end)
end

function M.applyTechnicalLogLabels()
  local rapMod = modules.game_xxxraport and modules.game_xxxraport.XxxRaport or nil
  local rapUi = rapMod and type(rapMod._ui) == 'function' and rapMod._ui() or nil
  if (not rapUi or rapUi:isDestroyed()) and modules.client_options and modules.client_options.panels and modules.client_options.panels.misc then
    rapUi = modules.client_options.panels.misc:recursiveGetChildById('xxxRaportPanel')
  end
  if not rapUi or rapUi:isDestroyed() then return end

  setStaticText(rapUi:getChildById('tytul'), 'Technical Game Log (last 3 hours, stored locally)')
  setStaticPlaceholder(rapUi:getChildById('opis'), 'Describe what happened and when')
  setStaticText(
    rapUi:getChildById('info'),
    'Sent only when you click the button. Includes action counts, ping, FPS, position, client errors, and hardware info. No password, email, or chat.'
  )
end

function M.terminate()
  for i = #savedLabels, 1, -1 do
    local entry = savedLabels[i]
    if entry.widget and not entry.widget:isDestroyed() then
      if entry.kind == 'text' then
        pcall(function() entry.widget:setText(entry.orig) end)
      elseif entry.kind == 'placeholder' and entry.widget.setPlaceholder then
        pcall(function() entry.widget:setPlaceholder(entry.orig) end)
      end
    end
  end
  savedLabels = {}
end

return M
