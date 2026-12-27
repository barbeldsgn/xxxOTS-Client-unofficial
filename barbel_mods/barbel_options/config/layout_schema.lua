-- Deklaratywny uklad calego okna Options (100% EN).
-- Wpisy zaczynajace sie od '@' tworza podsekcje z napisem i pozioma linia wewnatrz karty.

return {
  {
    id = 'controls',
    label = 'Controls',
    icon = '/images/icons/icon_controls',
    order = 10,
    subcategories = {
      {
        id = 'controls_general',
        label = 'General',
        order = 10,
        cards = {
          { id = 'ctrl_mouse', title = 'Mouse & Quick Loot', options = { '@Mouse Controls', 'mouseControlMode', '@Quick Loot', 'lootControlMode' } },
          { id = 'ctrl_move', title = 'Movement, Combat & Chat', options = { '@Movement & Combat', 'autoChaseOverride', 'smartWalk', '@Inventory & Chat', 'moveStack', 'returnDisablesChat' } },
          { id = 'ctrl_ui', title = 'Interface Behavior', options = { 'openMaximized', 'displayText' } },
          { id = 'ctrl_timing', title = 'Input Delays', options = { 'hotkeyDelay', 'walkTurnDelay' } },
          { id = 'ctrl_tools', title = 'Hotkeys Tools', options = { 'openHotkeysManager' } },
        },
      },
      {
        id = 'controls_hotkeys',
        label = 'General Hotkeys',
        order = 20,
        nativePanelKey = 'keybindsPanel',
      },
    },
  },
  {
    id = 'interface',
    label = 'Interface',
    icon = '/images/icons/icon_interface',
    order = 20,
    subcategories = {
      {
        id = 'interface_general',
        label = 'General',
        order = 10,
        cards = {
          { id = 'if_cursor', title = 'Cursor & Crosshair', options = { '@Mouse Cursor', 'enableHighlightMouseTarget', 'nativeCursor', 'showAnimatedCursor', 'showDragIcon', '@Crosshair', 'crosshair' } },
          { id = 'if_panels', title = 'Side Panels', options = { '@Left Side Panels', 'showLeftPanel', 'showLeftExtraPanel', 'showLeftThirdPanel', '@Right Side Panels', 'showRightExtraPanel', 'showRightThirdPanel' } },
          { id = 'if_items', title = 'Items, Loot & Hover Stats', options = { '@Loot Value', 'framesRarity', '@Item Expiry', 'showExpiryInInvetory', 'showExpiryInContainers', '@Hover Stats', 'xxxItemTooltip' } },
          { id = 'if_alerts', title = 'Banners, Cooldowns & Character List', options = { '@In-Game UI', 'showSpellGroupCooldowns', 'showInfoBanner', '@Character List', 'showOutfitsOnList' } },
        },
      },
      {
        id = 'interface_hud',
        label = 'HUD',
        order = 20,
        cards = {
          { id = 'hud_creatures', title = 'Creature & Player Bars', options = { '@Creatures', 'displayNames', 'displayHealth', '@Player', 'displayMana', 'displayHarmony' } },
          { id = 'hud_status', title = 'Status Bars', options = { 'showCustomStatusBars', 'showStatusBars' } },
          { id = 'hud_map_status', title = 'Map Status Panel (Ping / FPS / Online)', options = { '@Metrics', 'showPing', 'showFps', 'xxxShowOnline', '@Appearance', 'xxxPerfHorizontal', 'xxxPerfBackground' } },
          { id = 'hud_scale', title = 'HUD & Text Scaling', options = { '@Interface', 'hudScale', '@Map & Text', 'creatureInformationScale', 'staticTextScale', 'animatedTextScale' } },
        },
      },
      {
        id = 'interface_console',
        label = 'Console',
        order = 30,
        cards = {
          { id = 'con_msgs', title = 'Console Messages', options = { '@System & Events', 'showInfoMessagesInConsole', 'showEventMessagesInConsole', 'showStatusMessagesInConsole', 'showOthersStatusMessagesInConsole', '@Private Chat', 'showPrivateMessagesInConsole' } },
          { id = 'con_screen', title = 'On-Screen Messages', options = { 'showPrivateMessagesOnScreen', 'showLootMessagesOnScreen' } },
          { id = 'con_format', title = 'Formatting & Scrollback', options = { '@Display', 'showTimestampsInConsole', 'showLevelsInConsole', 'showHighlightedUnderline', '@History', 'consoleMaxLines' } },
        },
      },
    },
  },
  {
    id = 'graphics',
    label = 'Graphics',
    icon = '/images/icons/icon_graphics',
    order = 30,
    subcategories = {
      {
        id = 'graphics_display',
        label = 'Display',
        order = 10,
        cards = {
          { id = 'gfx_screen', title = 'Display & Antialiasing', options = { '@Rendering', 'antialiasingMode', '@Window', 'fullscreen', 'dontStretchShrink' } },
          { id = 'gfx_perf', title = 'Performance & Framerate', options = { '@Framerate', 'vsync', 'backgroundFrameRate', '@Optimization', 'optimizeFps', 'forceEffectOptimization', 'asyncTxtLoading' } },
        },
      },
      {
        id = 'graphics_effects',
        label = 'Effects & Light',
        order = 20,
        cards = {
          { id = 'gfx_light', title = 'Lighting & Floors', options = { '@Lighting', 'enableLights', 'ambientLight', 'shadowFloorIntensity', '@Floors', 'floorViewMode', 'floorFading' } },
          { id = 'gfx_render', title = 'Effect Rendering', options = { 'drawEffectOnTop', 'limitVisibleDimension', 'floatingEffect' } },
          { id = 'gfx_opacity', title = 'Effects & Spells Opacity', options = { '@General', 'setEffectAlphaScroll', 'setMissileAlphaScroll', '@By Source', 'setOwnSpellEffectAlphaScroll', 'setOtherPlayerSpellEffectAlphaScroll', 'setCreatureSpellEffectAlphaScroll', 'setBossAreaCreatureEffectAlphaScroll' } },
        },
      },
    },
  },
  {
    id = 'sound',
    label = 'Sound',
    icon = '/images/icons/icon_sound',
    order = 40,
    subcategories = {
      {
        id = 'sound_main',
        label = 'Volume & Device',
        order = 10,
        cards = {
          { id = 'snd_device', title = 'Audio Output & Master Volume', options = { 'soundDevice', 'soundMaster' } },
          { id = 'snd_channels', title = 'Volume Channels', options = { '@Music & Ambience', 'soundMusic', 'soundAnthem', 'soundAmbience', '@Items & Events', 'soundItems', 'soundFoodAndBeverages', 'soundMoveItem', 'soundEventVolume' } },
        },
      },
      {
        id = 'sound_battle',
        label = 'Battle Sounds',
        order = 20,
        cards = {
          { id = 'snd_own', title = 'Own Battle', options = { 'battleSoundOwnBattle', '@Spells', 'battleSoundOwnBattlesubChannelsSpells', 'battleSoundOwnBattleSubChannelsAttack', 'battleSoundOwnBattleSoundSubChannelsHealing', 'battleSoundOwnBattleSoundSubChannelsSupport', '@Weapons', 'battleSoundOwnBattleSoundSubChannelsWeapons' } },
          { id = 'snd_others', title = 'Other Players', options = { 'battleSoundOtherPlayers', '@Spells', 'battleSoundOtherPlayersSubChannelsSpells', 'battleSoundOtherPlayersSubChannelsAttack', 'battleSoundOtherPlayersSubChannelsHealing', 'battleSoundOtherPlayersSubChannelsSupport', '@Weapons', 'battleSoundOtherPlayersSubChannelsWeapons' } },
          { id = 'snd_creatures', title = 'Creatures', options = { 'battleSoundCreature', '@Channels', 'battleSoundCreatureSubChannelsNoises', 'battleSoundCreatureSubChannelsNoisesDeath', 'battleSoundCreatureSubChannelsAttacksAndSpells' } },
        },
      },
      {
        id = 'sound_ui',
        label = 'UI & Alerts',
        order = 30,
        cards = {
          { id = 'snd_ui_vol', title = 'UI Volume & Interactions', options = { 'soundUI', 'soundUIsubChannelsInteractions', 'soundNotificationUIInteractions' } },
          { id = 'snd_social', title = 'Social Alerts', options = { 'soundUIsubChannelsJoinLeaveParty', 'soundUIsubChannelsVipLoginLogout' } },
          { id = 'snd_console', title = 'Console Notifications', options = { 'soundNotificationConsoleMessages', '@Channels', 'soundNotificationsubChannelsParty', 'soundNotificationsubChannelsGuild', 'soundNotificationsubChannelsLocalChat', 'soundNotificationsubChannelsPrivateMessages', 'soundNotificationsubChannelsNPC', 'soundNotificationsubChannelsGlobal', 'soundNotificationsubChannelsTeamFinder', 'soundNotificationsubChannelsRaidAnnouncements', 'soundNotificationsubChannelsSystemAnnouncements' } },
        },
      },
    },
  },
  {
    id = 'diagnostics',
    label = 'Diagnostics',
    icon = '/images/icons/icon_misc',
    order = 50,
    subcategories = {
      {
        id = 'diag_maintenance',
        label = 'Maintenance',
        order = 20,
        cards = {
          { id = 'diag_tools', title = 'Cache & Language', options = { 'clearCacheBtn', 'changeLanguageBtn' } },
        },
      },
    },
  },
  {
    id = 'misc',
    label = 'Misc.',
    icon = '/images/icons/icon_misc',
    order = 999,
    pinnedBottom = true,
    subcategories = {
      {
        id = 'misc_help',
        label = 'Help & Links',
        order = 20,
        cards = {
          { id = 'misc_links', title = 'Help & Links', options = { 'openWikiBtn', 'openHomeBtn' } },
        },
      },
    },
  },
}
