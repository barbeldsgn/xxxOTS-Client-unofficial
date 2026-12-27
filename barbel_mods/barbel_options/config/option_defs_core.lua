-- Definicje opcji: Controls, Interface, HUD, Console, Diagnostics, Misc (100% EN).

return {
  -- Controls -> General
  mouseControlMode = {
    type = 'combobox',
    label = 'Mouse Control',
    tooltip = 'Regular Controls: Right-click opens menu, Ctrl+Click uses item.\nClassic Controls: Right-click for direct use.\nLeft Smart-Click: Left-click for direct use, look or walk.',
    choices = {
      { label = 'Regular Controls', data = 0 },
      { label = 'Classic Controls', data = 1 },
      { label = 'Left Smart-Click', data = 2 },
    },
  },
  lootControlMode = {
    type = 'combobox',
    label = 'Quick Loot Mode',
    tooltip = 'Choose how to quick-loot when using Classic Controls.',
    visibleWhen = { key = 'mouseControlMode', equals = 1 },
    choices = {
      { label = 'Loot: Right', data = 0 },
      { label = 'Loot: SHIFT+Right', data = 1 },
      { label = 'Loot: Left', data = 2 },
    },
  },
  autoChaseOverride = { type = 'checkbox', label = 'Allow auto chase override' },
  smartWalk = {
    type = 'checkbox',
    label = 'Enable smart walking',
    tooltip = 'Detects diagonal steps based on the movement keys you press.',
  },
  moveStack = { type = 'checkbox', label = 'Move stacks directly' },
  returnDisablesChat = {
    type = 'checkbox',
    label = 'Enter to disable chat',
    tooltip = 'Pressing Enter toggles chat and enables WASD walking.',
  },
  openMaximized = { type = 'checkbox', label = 'Open containers maximized' },
  displayText = { type = 'checkbox', label = 'Display text messages' },
  hotkeyDelay = {
    type = 'slider',
    label = 'Hotkey delay',
    min = 30,
    max = 250,
    step = 1,
    format = function(v) return string.format('Hotkey delay: %d ms', v) end,
  },
  walkTurnDelay = {
    type = 'slider',
    label = 'Walk delay after turn',
    min = 10,
    max = 500,
    step = 1,
    format = function(v) return string.format('Walk delay after turn: %d ms', v) end,
  },
  openHotkeysManager = {
    type = 'button',
    label = 'Classic Hotkeys Manager',
    buttonText = 'Open Hotkeys',
    immediate = true,
    onClick = function()
      if modules.game_hotkeys and modules.game_hotkeys.show then
        modules.game_hotkeys.show()
      end
    end,
  },

  -- Interface -> General
  enableHighlightMouseTarget = { type = 'checkbox', label = 'Highlight mouse target' },
  nativeCursor = {
    type = 'checkbox',
    label = 'Use native mouse cursor',
    mutuallyExclusiveWith = 'showAnimatedCursor',
  },
  showAnimatedCursor = {
    type = 'checkbox',
    label = 'Show animated mouse cursor',
    mutuallyExclusiveWith = 'nativeCursor',
  },
  showDragIcon = { type = 'checkbox', label = 'Show item icon while dragging' },
  crosshair = {
    type = 'combobox',
    label = 'Crosshair',
    choices = {
      { label = 'Disabled', data = 'disabled' },
      { label = 'Default', data = 'default' },
      { label = 'Full', data = 'full' },
      { label = 'Animation', data = 'animation' },
    },
  },
  showLeftPanel = { type = 'checkbox', label = 'Show left panel' },
  showLeftExtraPanel = { type = 'checkbox', label = 'Show extra left panel' },
  showLeftThirdPanel = { type = 'checkbox', label = 'Show third left panel' },
  showRightExtraPanel = { type = 'checkbox', label = 'Show extra right panel' },
  showRightThirdPanel = { type = 'checkbox', label = 'Show third right panel' },
  showSpellGroupCooldowns = {
    type = 'checkbox',
    label = 'Show spell group cooldowns',
    tooltip = 'Displays spell group cooldown indicators on the cooldown bar.',
  },
  showInfoBanner = {
    type = 'checkbox',
    label = 'Show info banner',
    tooltip = 'Displays an info banner for in-game events.',
  },
  showOutfitsOnList = { type = 'checkbox', label = 'Show character outfits on character list' },
  framesRarity = {
    type = 'combobox',
    label = 'Colourise Loot Value',
    tooltip = 'Marks loot with value-based frames or corners in containers and loot messages.',
    choices = {
      { label = 'None', data = 'none' },
      { label = 'Frames', data = 'frames' },
      { label = 'Corners', data = 'corners' },
    },
  },
  showExpiryInInvetory = {
    type = 'checkbox',
    label = 'Show expiry in inventory',
    tooltip = 'Shows remaining time or charges on equipped items.',
  },
  showExpiryInContainers = {
    type = 'checkbox',
    label = 'Show expiry in containers',
    tooltip = 'Shows remaining time or charges on items in open containers.',
  },
  xxxItemTooltip = {
    type = 'checkbox',
    label = 'Show item stats popup on hover',
    tooltip = 'Hold Shift while hovering an item to compare it with your equipped item.',
  },

  -- Interface -> HUD
  displayNames = { type = 'checkbox', label = 'Display creature names' },
  displayHealth = { type = 'checkbox', label = 'Display creature health bars' },
  displayMana = { type = 'checkbox', label = 'Display player mana bar' },
  displayHarmony = { type = 'checkbox', label = 'Display player Harmony bar' },
  showCustomStatusBars = {
    type = 'checkbox',
    label = 'Show customisable status bars',
    tooltip = 'Shows health/mana circles and stats bar on the game window.',
  },
  showStatusBars = {
    type = 'checkbox',
    label = 'Show side panel status bars',
    tooltip = 'Shows health and mana bars in the side panel.',
  },
  showPing = {
    type = 'checkbox',
    label = 'Show connection ping',
    tooltip = 'Displays connection latency to the server in milliseconds.',
  },
  showFps = { type = 'checkbox', label = 'Show frame rate (FPS)' },
  xxxShowOnline = { type = 'checkbox', label = 'Show online players count' },
  xxxPerfHorizontal = { type = 'checkbox', label = 'Horizontal layout (single line)' },
  xxxPerfBackground = { type = 'checkbox', label = 'Show panel background' },
  hudScale = {
    type = 'slider',
    label = 'HUD Scale',
    min = 1,
    max = 5,
    step = 1,
    format = function(v) return string.format('HUD Scale: %sx', math.max((v / 2) + 0.5, 1)) end,
  },
  creatureInformationScale = {
    type = 'slider',
    label = 'Creature Information Scale',
    min = 1,
    max = 9,
    step = 1,
    format = function(v) return string.format('Creature Info Scale: %sx', math.max((v / 2) + 0.5, 1)) end,
  },
  staticTextScale = {
    type = 'slider',
    label = 'Message Scale',
    min = 1,
    max = 9,
    step = 1,
    format = function(v) return string.format('Message Scale: %sx', math.max((v / 2) + 0.5, 1)) end,
  },
  animatedTextScale = {
    type = 'slider',
    label = 'Animated Message Scale',
    min = 1,
    max = 9,
    step = 1,
    format = function(v) return string.format('Animated Text Scale: %sx', math.max((v / 2) + 0.5, 1)) end,
  },

  -- Interface -> Console
  showInfoMessagesInConsole = { type = 'checkbox', label = 'Show info messages' },
  showEventMessagesInConsole = { type = 'checkbox', label = 'Show event messages' },
  showStatusMessagesInConsole = { type = 'checkbox', label = 'Show status messages' },
  showOthersStatusMessagesInConsole = { type = 'checkbox', label = 'Show others status messages' },
  showPrivateMessagesInConsole = { type = 'checkbox', label = 'Show private messages' },
  showPrivateMessagesOnScreen = { type = 'checkbox', label = 'Show private messages on screen' },
  showLootMessagesOnScreen = { type = 'checkbox', label = 'Show loot messages on screen' },
  showTimestampsInConsole = { type = 'checkbox', label = 'Show timestamps' },
  showLevelsInConsole = { type = 'checkbox', label = 'Show levels' },
  showHighlightedUnderline = { type = 'checkbox', label = 'Show highlighted text underline' },
  consoleMaxLines = {
    type = 'slider',
    label = 'Chat scrollback',
    min = 50,
    max = 10000,
    step = 50,
    format = function(v) return string.format('Chat scrollback: %d lines', v) end,
  },

  -- Diagnostics -> Maintenance
  clearCacheBtn = {
    type = 'button',
    label = 'Clear client settings cache (restarts client)',
    buttonText = 'Clear Cache',
    immediate = true,
    onClick = function()
      g_settings.clear()
      scheduleEvent(function() g_app.restart() end, 1000)
    end,
  },
  changeLanguageBtn = {
    type = 'button',
    label = 'Client language',
    buttonText = 'Change Language',
    immediate = true,
    onClick = function()
      if modules.client_locales and modules.client_locales.createWindow then
        modules.client_locales.createWindow()
      end
    end,
  },

  -- Misc. -> Help & Links
  openWikiBtn = {
    type = 'button',
    label = 'Open server wiki in browser',
    buttonText = 'Wiki',
    immediate = true,
    onClick = function()
      if Services and Services.wikiUrl then
        g_platform.openUrl(Services.wikiUrl)
      end
    end,
  },
  openHomeBtn = {
    type = 'button',
    label = 'Open server website in browser',
    buttonText = 'Website / Info',
    immediate = true,
    onClick = function()
      if Services and Services.homeUrl then
        g_platform.openUrl(Services.homeUrl)
      end
    end,
  },
}
