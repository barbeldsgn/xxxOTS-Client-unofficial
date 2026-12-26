-- Defensywny hook na karty bossow w oknie Bosstiary (modules.game_cyclopedia):
-- dodaje klikalna ikone zegara po prawej stronie karty (lustrzanie do TypeIcon po lewej),
-- przelaczajaca ukrywanie bossa w Boss Cooldowns z natychmiastowa synchronizacja.

local M = {}

local ctx = nil
local hooksInstalled = false
local origCreateBosstiaryCreature = nil
local wrapperCreateBosstiaryCreature = nil

local iconVisiblePath = nil
local iconHiddenPath = nil

local function resolveIconPath(filename)
  local candidates = {
    '/mods/barbel_mods/barbel_bosstiary/images/' .. filename,
    '/barbel_mods/barbel_bosstiary/images/' .. filename,
  }
  for i = 1, #candidates do
    if g_resources.fileExists(candidates[i] .. '.png') then
      return candidates[i]
    end
  end
  return candidates[1]
end

local function getCyclopedia()
  return modules and modules.game_cyclopedia or nil
end

local function getBossListWidget()
  local mod = getCyclopedia()
  local container = mod and mod.contentContainer
  if not container then
    return nil
  end
  return container:recursiveGetChildById('BossList')
end

local function updateClockButtonVisual(btn, raceId)
  if not btn or btn:isDestroyed() then
    return
  end
  local hidden = ctx and ctx.isBossHidden(raceId) or false
  if hidden then
    btn:setImageSource(iconHiddenPath)
    btn:setTooltip('Ukryty w Boss Cooldowns - kliknij, aby pokazac')
  else
    btn:setImageSource(iconVisiblePath)
    btn:setTooltip('Widoczny w Boss Cooldowns - kliknij, aby ukryc')
  end
end

local function attachClockToggle(card, raceId)
  if not card or not raceId then
    return
  end

  local btn = card:getChildById('barbelCdToggle')
  if not btn then
    btn = g_ui.createWidget('UIWidget', card)
    btn:setId('barbelCdToggle')
    btn:setSize({ width = 13, height = 13 })
    btn:addAnchor(AnchorRight, 'parent', AnchorRight)
    btn:addAnchor(AnchorTop, 'parent', AnchorTop)
    btn:setMarginRight(7)
    btn:setMarginTop(22)
    btn:setPhantom(false)
    btn:setFocusable(false)
    if type(btn.setCursor) == 'function' then
      btn:setCursor('pointer')
    end
  end

  btn.barbelBossRaceId = tonumber(raceId)
  updateClockButtonVisual(btn, btn.barbelBossRaceId)

  btn.onMouseRelease = function(self, mousePos, mouseButton)
    if mouseButton == MouseLeftButton then
      if ctx and ctx.setBossHidden and self.barbelBossRaceId then
        local currentlyHidden = ctx.isBossHidden(self.barbelBossRaceId)
        ctx.setBossHidden(self.barbelBossRaceId, not currentlyHidden)
      end
      return true
    end
    return false
  end
end

function M.refreshVisibleCards()
  local bossList = getBossListWidget()
  if not bossList then
    return
  end
  local children = bossList:getChildren()
  for i = 1, #children do
    local card = children[i]
    local raceId = tonumber(card:getId())
    if raceId then
      local btn = card:getChildById('barbelCdToggle')
      if btn then
        updateClockButtonVisual(btn, raceId)
      else
        attachClockToggle(card, raceId)
      end
    end
  end
end

function M.init(sharedCtx)
  ctx = sharedCtx
  if hooksInstalled then
    return true
  end

  iconVisiblePath = resolveIconPath('clock_visible')
  iconHiddenPath = resolveIconPath('clock_hidden')

  local mod = getCyclopedia()
  local cyc = mod and mod.Cyclopedia
  if not cyc or type(cyc.CreateBosstiaryCreature) ~= 'function' then
    g_logger.warning('[BarbelBosstiary] Brak Cyclopedia.CreateBosstiaryCreature - pominieto ikone zegara.')
    return false
  end

  origCreateBosstiaryCreature = cyc.CreateBosstiaryCreature

  wrapperCreateBosstiaryCreature = function(data)
    local res = origCreateBosstiaryCreature(data)
    if data and data.visible and data.raceId then
      local ok, err = xpcall(function()
        local bossList = getBossListWidget()
        if not bossList then
          return
        end
        local card = bossList:getChildById(tostring(data.raceId))
        if card then
          attachClockToggle(card, data.raceId)
        end
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelBosstiary] Blad w CreateBosstiaryCreature:\n' .. tostring(err))
      end
    end
    return res
  end

  cyc.CreateBosstiaryCreature = wrapperCreateBosstiaryCreature
  hooksInstalled = true

  -- Jesli okno Bosstiary jest juz otwarte (np. po :reload()), doloz ikony od razu
  M.refreshVisibleCards()
  return true
end

function M.terminate()
  if hooksInstalled then
    local mod = getCyclopedia()
    local cyc = mod and mod.Cyclopedia
    if cyc and cyc.CreateBosstiaryCreature == wrapperCreateBosstiaryCreature then
      cyc.CreateBosstiaryCreature = origCreateBosstiaryCreature
    end
    origCreateBosstiaryCreature = nil
    wrapperCreateBosstiaryCreature = nil
    hooksInstalled = false
  end

  local bossList = getBossListWidget()
  if bossList then
    local children = bossList:getChildren()
    for i = 1, #children do
      local btn = children[i]:getChildById('barbelCdToggle')
      if btn then
        btn:destroy()
      end
    end
  end

  ctx = nil
end

return M
