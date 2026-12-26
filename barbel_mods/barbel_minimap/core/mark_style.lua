-- Silnik stylow znacznikow (35 ikon, 4 Color, 5 Border, 7 Animation) + jeden wspolny timer animacji

local M = {}

local ANIM_INTERVAL_MS = 40
local IMG_MARKS_DIR = '/mods/barbel_mods/barbel_minimap/images/marks/mark'
local IMG_BORDERS_DIR = '/mods/barbel_mods/barbel_minimap/images/borders/'

M.ICON_COUNT = 35

M.COLORS = {
  { id = 'normal',   label = 'Normalny',         tint = '#ffffff', glowTint = false },
  { id = 'brighter', label = 'Jasniejszy',       tint = '#fff8dc', glowTint = true },
  { id = 'gold',     label = 'Zloty / Zywy',     tint = '#ffe066', glowTint = false },
  { id = 'violet',   label = 'Fiolet / Kontrast', tint = '#c8a2ff', glowTint = false },
}

M.BORDERS = {
  { id = 'none',   label = 'Brak',             image = nil },
  { id = 'black',  label = 'Czarna',           image = IMG_BORDERS_DIR .. 'border_black' },
  { id = 'white',  label = 'Biala',            image = IMG_BORDERS_DIR .. 'border_white' },
  { id = 'gold',   label = 'Zlota',            image = IMG_BORDERS_DIR .. 'border_gold' },
  { id = 'double', label = 'Podwojny pierscien', image = IMG_BORDERS_DIR .. 'border_double_v2' },
}

-- Kolejnosc zgodna z ustaleniami uzytkownika (Pulse i Blink na koncu)
M.ANIMATIONS = {
  { id = 'none',         label = 'Brak animacji' },
  { id = 'bounce',       label = 'Podskakiwanie (Bounce)' },
  { id = 'glow',         label = 'Poswiata (Glow)' },
  { id = 'border_pulse', label = 'Pulsowanie ramki' },
  { id = 'shine',        label = 'Blysk (Shine)' },
  { id = 'pulse',        label = 'Pulsowanie (Pulse)' },
  { id = 'blink',        label = 'Mruganie (Blink)' },
}

local COLOR_BY_ID = {}
for i = 1, #M.COLORS do COLOR_BY_ID[M.COLORS[i].id] = M.COLORS[i] end

local BORDER_BY_ID = {}
for i = 1, #M.BORDERS do BORDER_BY_ID[M.BORDERS[i].id] = M.BORDERS[i] end

local globalStyle = {
  color = 'normal',
  border = 'none',
  animation = 'none',
}

local previewStyle = nil
local tracked = {} -- lista wpisow: { widget = w, iconId = n, isPreview = bool, fixedStyle = tbl|nil }
local animEvent = nil

function M.getIconPath(iconId)
  local id = tonumber(iconId)
  if not id then
    return nil
  end
  id = math.floor(id)
  if id >= 0 and id <= 19 then
    return '/images/game/minimap/flag' .. id
  elseif id >= 20 and id <= 34 then
    return IMG_MARKS_DIR .. id
  end
  return '/images/game/minimap/flag0'
end

-- Wartosc przekazywana do flag.icon (kompatybilnosc z Cyclopedia Map: 0..19 jako liczba, 20..34 jako sciezka)
function M.getCyclopediaIconValue(iconId)
  local id = tonumber(iconId) or 0
  id = math.floor(id)
  if id >= 0 and id <= 19 then
    return id
  end
  return M.getIconPath(id)
end

local function applyStaticStyleToEntry(entry, style)
  local w = entry.widget
  if not w or w:isDestroyed() then
    return
  end

  local borderLayer = w:getChildById('borderLayer')
  local iconLayer = w:getChildById('iconLayer')
  local fxLayer = w:getChildById('fxLayer')

  local colorDef = COLOR_BY_ID[style.color] or M.COLORS[1]
  local borderDef = BORDER_BY_ID[style.border] or M.BORDERS[1]

  if iconLayer then
    local path = M.getIconPath(entry.iconId)
    if path then
      iconLayer:setImageSource(path)
    end
    iconLayer:setImageColor(colorDef.tint)
    iconLayer:setOpacity(1.0)
    iconLayer:setMarginTop(0)
  end

  if borderLayer then
    if borderDef.image then
      borderLayer:setSize({ width = 15, height = 15 })
      borderLayer:setImageSource(borderDef.image)
      borderLayer:setOpacity(1.0)
      borderLayer:show()
    elseif colorDef.glowTint then
      borderLayer:setSize({ width = 15, height = 15 })
      borderLayer:setImageSource(IMG_BORDERS_DIR .. 'fx_glow')
      borderLayer:setOpacity(0.55)
      borderLayer:show()
    else
      borderLayer:hide()
    end
  end

  if fxLayer then
    fxLayer:hide()
    fxLayer:setSize({ width = 15, height = 15 })
    fxLayer:setOpacity(1.0)
  end
end

local function applyAnimFrameToEntry(entry, style, phase)
  local w = entry.widget
  if not w or w:isDestroyed() or not w:isVisible() then
    return
  end

  local anim = style.animation or 'none'
  local borderLayer = w:getChildById('borderLayer')
  local iconLayer = w:getChildById('iconLayer')
  local fxLayer = w:getChildById('fxLayer')
  if not iconLayer then
    return
  end

  local wave = 0.5 - 0.5 * math.cos(phase * 6.2831853) -- 0..1..0

  if anim == 'none' then
    iconLayer:setOpacity(1.0)
    iconLayer:setMarginTop(0)
    if fxLayer then
      fxLayer:setSize({ width = 15, height = 15 })
      fxLayer:hide()
    end
    return
  elseif anim == 'bounce' then
    local dy = (wave > 0.65) and -2 or ((wave > 0.30) and -1 or 0)
    iconLayer:setMarginTop(dy)
    iconLayer:setOpacity(1.0)
    if fxLayer then fxLayer:hide() end
  elseif anim == 'glow' then
    -- Zlota aura plynnie rosnie i maleje, nigdy calkiem nie gasnac
    iconLayer:setMarginTop(0)
    iconLayer:setOpacity(1.0)
    if fxLayer then
      local sz = math.floor(13 + wave * 6 + 0.5)
      fxLayer:setImageSource(IMG_BORDERS_DIR .. 'fx_glow')
      fxLayer:setSize({ width = sz, height = sz })
      fxLayer:setOpacity(0.35 + wave * 0.60)
      fxLayer:show()
    end
  elseif anim == 'border_pulse' then
    -- Impuls radarowy 1:1 z referencja: szeroki zloty pierscien rozchodzi sie na zewnatrz (2s cykl)
    iconLayer:setMarginTop(0)
    iconLayer:setOpacity(1.0)
    if fxLayer then
      local radarPhase = ((g_clock.millis() % 2000) / 2000)
      local maxGrow = entry.fixedStyle and 12 or 28
      local sz = math.floor(14 + radarPhase * maxGrow + 0.5)
      fxLayer:setImageSource(IMG_BORDERS_DIR .. 'fx_radar_v2')
      fxLayer:setSize({ width = sz, height = sz })
      local fade = math.max(0.0, 1.0 - radarPhase)
      fxLayer:setOpacity(math.min(1.0, fade * fade * 1.15))
      fxLayer:show()
    end
  elseif anim == 'shine' then
    iconLayer:setMarginTop(0)
    iconLayer:setOpacity(1.0)
    if fxLayer then
      fxLayer:setSize({ width = 15, height = 15 })
      if phase < 0.32 then
        fxLayer:setImageSource(IMG_BORDERS_DIR .. 'fx_shine')
        fxLayer:setOpacity(math.sin((phase / 0.32) * 3.1415926) * 0.95)
        fxLayer:show()
      else
        fxLayer:hide()
      end
    end
  elseif anim == 'pulse' then
    iconLayer:setMarginTop(0)
    iconLayer:setOpacity(0.50 + wave * 0.50)
    if fxLayer then fxLayer:hide() end
  elseif anim == 'blink' then
    iconLayer:setMarginTop(0)
    iconLayer:setOpacity(phase < 0.55 and 1.0 or 0.25)
    if fxLayer then fxLayer:hide() end
  end
end

local function needsTimer()
  if globalStyle.animation ~= 'none' then
    return true
  end
  if previewStyle and previewStyle.animation ~= 'none' then
    return true
  end
  for i = 1, #tracked do
    local e = tracked[i]
    if e.fixedStyle and e.fixedStyle.animation and e.fixedStyle.animation ~= 'none' then
      return true
    end
  end
  return false
end

local function stopTimer()
  if animEvent then
    removeEvent(animEvent)
    animEvent = nil
  end
end

local function tickAnimations()
  local phase = ((g_clock.millis() % 1400) / 1400)
  local alive = {}
  for i = 1, #tracked do
    local e = tracked[i]
    if e.widget and not e.widget:isDestroyed() then
      alive[#alive + 1] = e
      local st = e.fixedStyle or (e.isPreview and previewStyle) or globalStyle
      applyAnimFrameToEntry(e, st, phase)
    end
  end
  tracked = alive

  if #tracked == 0 or not needsTimer() then
    stopTimer()
  end
end

local function syncTimer()
  if #tracked > 0 and needsTimer() then
    if not animEvent then
      animEvent = cycleEvent(tickAnimations, ANIM_INTERVAL_MS)
    end
  else
    stopTimer()
  end
end

function M.refreshAll()
  local alive = {}
  for i = 1, #tracked do
    local e = tracked[i]
    if e.widget and not e.widget:isDestroyed() then
      alive[#alive + 1] = e
      local st = e.fixedStyle or (e.isPreview and previewStyle) or globalStyle
      applyStaticStyleToEntry(e, st)
    end
  end
  tracked = alive
  syncTimer()
end

function M.setGlobalStyle(colorId, borderId, animId)
  globalStyle.color = COLOR_BY_ID[colorId] and colorId or 'normal'
  globalStyle.border = BORDER_BY_ID[borderId] and borderId or 'none'
  globalStyle.animation = animId or 'none'
  M.refreshAll()
end

function M.getGlobalStyle()
  return {
    color = globalStyle.color,
    border = globalStyle.border,
    animation = globalStyle.animation,
  }
end

function M.setPreviewOverride(styleOrNil)
  if styleOrNil then
    previewStyle = {
      color = styleOrNil.color or globalStyle.color,
      border = styleOrNil.border or globalStyle.border,
      animation = styleOrNil.animation or globalStyle.animation,
    }
  else
    previewStyle = nil
  end
  M.refreshAll()
end

function M.applyToWidget(widget, iconId, opts)
  if not widget or widget:isDestroyed() then
    return
  end
  opts = opts or {}

  -- Sprawdz czy widget juz jest zarejestrowany
  local entry = nil
  for i = 1, #tracked do
    if tracked[i].widget == widget then
      entry = tracked[i]
      break
    end
  end

  if not entry then
    entry = {
      widget = widget,
      iconId = tonumber(iconId) or 0,
      isPreview = opts.isPreview == true,
      fixedStyle = opts.fixedStyle,
    }
    tracked[#tracked + 1] = entry
  else
    entry.iconId = tonumber(iconId) or entry.iconId
    entry.isPreview = opts.isPreview == true
    entry.fixedStyle = opts.fixedStyle
  end

  local st = entry.fixedStyle or (entry.isPreview and previewStyle) or globalStyle
  applyStaticStyleToEntry(entry, st)
  syncTimer()
end

function M.unregisterWidget(widget)
  if not widget then
    return
  end
  for i = #tracked, 1, -1 do
    if tracked[i].widget == widget or (tracked[i].widget and tracked[i].widget:isDestroyed()) then
      table.remove(tracked, i)
    end
  end
  syncTimer()
end

function M.terminate()
  stopTimer()
  tracked = {}
  previewStyle = nil
end

return M
