-- Modul barbel_qol: lekkie poprawki QoL w formie defensywnych hookow.
-- Podpliki:
--   tooltip_fix.lua    - pozycjonowanie tooltipow wewnatrz rootWidget (przerzut + clamp)
--   chord_look.lua     - niezawodny Look/Inspect pod LPM+PPM z zatrzaskiem
--   pvp_hide_long.lua     - ukrycie ikon PvP w game_inventory wylacznie na XXXOTS Long
--   move_stack_window.lua    - okno Move Stackable Item z polem ilosci (wzor Stash Withdraw)
--   wheel_spell_desc_fix.lua   - przywraca opisy ulepszonych czarow w Wheel of Destiny
--   inventory_bars_options.lua - opcje ukrycia paska statusow i HP/Many przy ekwipunku
--   imbuing_icons_fix.lua      - poprawka przesunietych ikon imbuingu w Imbuing Shrine
--   analyser_defaults.lua      - domyslne wylaczenie Graph/Gauge i wlaczenie Raw XP w analyserach
--   window_title_win.lua       - opcjonalny tytul okna TYLKO na Windows

local tooltipFix = nil
local chordLook = nil
local pvpHideLong = nil
local moveStackWindow = nil
local wheelSpellDescFix = nil
local inventoryBarsOptions = nil
local imbuingIconsFix = nil
local analyserDefaults = nil
local windowTitleWin = nil

local initialized = false
local gameConnected = false

local function safeLoadSubmodule(filename)
  local ok, result = xpcall(function()
    return dofile(filename)
  end, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL] Blad ladowania ' .. filename .. ':\n' .. tostring(result))
    return nil
  end
  return result
end

local function safeRun(label, fn)
  if type(fn) ~= 'function' then
    return
  end
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    g_logger.error('[BarbelQoL] Blad w ' .. label .. ':\n' .. tostring(err))
  end
end

local function onGameStart()
  if chordLook then
    safeRun('chordLook.onGameStart', chordLook.onGameStart)
  end
  if pvpHideLong then
    safeRun('pvpHideLong.onGameStart', pvpHideLong.onGameStart)
  end
  if inventoryBarsOptions then
    safeRun('inventoryBarsOptions.onGameStart', inventoryBarsOptions.onGameStart)
  end
  if analyserDefaults then
    safeRun('analyserDefaults.onGameStart', analyserDefaults.onGameStart)
  end
  if windowTitleWin then
    safeRun('windowTitleWin.onGameStart', windowTitleWin.onGameStart)
  end
end

local function onGameEnd()
  if chordLook then
    safeRun('chordLook.onGameEnd', chordLook.onGameEnd)
  end
  if pvpHideLong then
    safeRun('pvpHideLong.onGameEnd', pvpHideLong.onGameEnd)
  end
  if moveStackWindow then
    safeRun('moveStackWindow.onGameEnd', moveStackWindow.onGameEnd)
  end
  if inventoryBarsOptions then
    safeRun('inventoryBarsOptions.onGameEnd', inventoryBarsOptions.onGameEnd)
  end
  if analyserDefaults then
    safeRun('analyserDefaults.onGameEnd', analyserDefaults.onGameEnd)
  end
  if windowTitleWin then
    safeRun('windowTitleWin.onGameEnd', windowTitleWin.onGameEnd)
  end
end

function init()
  if initialized then
    terminate()
  end
  initialized = true

  tooltipFix = safeLoadSubmodule('tooltip_fix.lua')
  chordLook = safeLoadSubmodule('chord_look.lua')
  pvpHideLong = safeLoadSubmodule('pvp_hide_long.lua')
  moveStackWindow = safeLoadSubmodule('move_stack_window.lua')
  wheelSpellDescFix = safeLoadSubmodule('wheel_spell_desc_fix.lua')
  inventoryBarsOptions = safeLoadSubmodule('inventory_bars_options.lua')
  imbuingIconsFix = safeLoadSubmodule('imbuing_icons_fix.lua')
  analyserDefaults = safeLoadSubmodule('analyser_defaults.lua')
  if g_resources.fileExists('/mods/barbel_mods/barbel_qol/window_title_win.lua') then
    windowTitleWin = safeLoadSubmodule('window_title_win.lua')
  end

  if tooltipFix then
    safeRun('tooltipFix.init', tooltipFix.init)
  end
  if chordLook then
    safeRun('chordLook.init', chordLook.init)
  end
  if pvpHideLong then
    safeRun('pvpHideLong.init', pvpHideLong.init)
  end
  if moveStackWindow then
    safeRun('moveStackWindow.init', moveStackWindow.init)
  end
  if wheelSpellDescFix then
    safeRun('wheelSpellDescFix.init', wheelSpellDescFix.init)
  end
  if inventoryBarsOptions then
    if type(inventoryBarsOptions.setTooltipFix) == 'function' then
      inventoryBarsOptions.setTooltipFix(tooltipFix)
    end
    safeRun('inventoryBarsOptions.init', inventoryBarsOptions.init)
  end
  if imbuingIconsFix then
    safeRun('imbuingIconsFix.init', imbuingIconsFix.init)
  end
  if analyserDefaults then
    safeRun('analyserDefaults.init', analyserDefaults.init)
  end
  if windowTitleWin then
    safeRun('windowTitleWin.init', windowTitleWin.init)
  end

  if not gameConnected then
    connect(g_game, {
      onGameStart = onGameStart,
      onGameEnd = onGameEnd,
    })
    gameConnected = true
  end

  if g_game and g_game.isOnline and g_game.isOnline() then
    onGameStart()
  end
end

function terminate()
  if gameConnected then
    disconnect(g_game, {
      onGameStart = onGameStart,
      onGameEnd = onGameEnd,
    })
    gameConnected = false
  end

  if windowTitleWin then
    safeRun('windowTitleWin.terminate', windowTitleWin.terminate)
    windowTitleWin = nil
  end
  if analyserDefaults then
    safeRun('analyserDefaults.terminate', analyserDefaults.terminate)
    analyserDefaults = nil
  end
  if imbuingIconsFix then
    safeRun('imbuingIconsFix.terminate', imbuingIconsFix.terminate)
    imbuingIconsFix = nil
  end
  if inventoryBarsOptions then
    safeRun('inventoryBarsOptions.terminate', inventoryBarsOptions.terminate)
    inventoryBarsOptions = nil
  end
  if wheelSpellDescFix then
    safeRun('wheelSpellDescFix.terminate', wheelSpellDescFix.terminate)
    wheelSpellDescFix = nil
  end
  if moveStackWindow then
    safeRun('moveStackWindow.terminate', moveStackWindow.terminate)
    moveStackWindow = nil
  end
  if pvpHideLong then
    safeRun('pvpHideLong.terminate', pvpHideLong.terminate)
    pvpHideLong = nil
  end
  if chordLook then
    safeRun('chordLook.terminate', chordLook.terminate)
    chordLook = nil
  end
  if tooltipFix then
    safeRun('tooltipFix.terminate', tooltipFix.terminate)
    tooltipFix = nil
  end

  initialized = false
end
