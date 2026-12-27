-- Definicje opcji: Graphics, Effects & Light, Sound, Battle Sounds, UI & Alerts (100% EN).

local function getAudioDeviceChoices()
  local list = { { label = '(auto-select)', data = '(auto-select)' } }
  if g_sounds and g_sounds.getAudioDevices then
    local ok, devices = pcall(g_sounds.getAudioDevices)
    if ok and type(devices) == 'table' then
      for i = 1, #devices do
        local dev = devices[i]
        local display = tostring(dev):gsub('^OpenAL Soft on%s*', '')
        list[#list + 1] = { label = display, data = dev }
      end
    end
  end
  return list
end

return {
  -- Graphics -> Display
  antialiasingMode = {
    type = 'combobox',
    label = 'Antialiasing Mode',
    choices = {
      { label = 'None', data = 0 },
      { label = 'Antialiasing', data = 1 },
      { label = 'Smooth Retro', data = 2 },
    },
  },
  fullscreen = { type = 'checkbox', label = 'Full screen mode', tooltip = 'Shortcut: Ctrl+Shift+F' },
  dontStretchShrink = { type = 'checkbox', label = "Don't stretch/shrink game window" },
  vsync = { type = 'checkbox', label = 'V-Sync', tooltip = 'Limits FPS to monitor refresh rate.' },
  backgroundFrameRate = {
    type = 'slider',
    label = 'Game framerate limit',
    min = 1,
    max = 300,
    step = 1,
    format = function(v) return string.format('Game framerate limit: %d FPS', v) end,
  },
  optimizeFps = {
    type = 'checkbox',
    label = 'Optimize FPS',
    tooltip = 'Attempts to optimize rendering when FPS drops below 60.',
  },
  forceEffectOptimization = {
    type = 'checkbox',
    label = 'Force effect optimization',
    tooltip = 'Skips drawing certain effects under heavy load.',
  },
  asyncTxtLoading = {
    type = 'checkbox',
    label = 'Async texture loading',
    tooltip = 'Loads textures asynchronously and reduces RAM usage.',
  },

  -- Graphics -> Effects & Light
  enableLights = { type = 'checkbox', label = 'Enable lights' },
  ambientLight = {
    type = 'slider',
    label = 'Ambient light',
    min = 0,
    max = 100,
    step = 1,
    dependsOn = { key = 'enableLights', equals = true },
    format = function(v) return string.format('Ambient light: %d%%', v) end,
  },
  shadowFloorIntensity = {
    type = 'slider',
    label = 'Floor shadowing intensity',
    min = 0,
    max = 100,
    step = 1,
    format = function(v) return string.format('Floor Shadowing: %d%%', v) end,
  },
  floorViewMode = {
    type = 'combobox',
    label = 'Floor View Mode',
    choices = {
      { label = 'Normal', data = 0 },
      { label = 'Fade', data = 1 },
      { label = 'Locked', data = 2 },
      { label = 'Always', data = 3 },
      { label = 'Always with transparency', data = 4 },
    },
  },
  floorFading = {
    type = 'slider',
    label = 'Floor Fading',
    min = 0,
    max = 1000,
    step = 10,
    dependsOn = { key = 'floorViewMode', equals = 1 },
    format = function(v) return string.format('Floor Fading: %d ms', v) end,
  },
  drawEffectOnTop = {
    type = 'checkbox',
    label = 'Draw effects on top',
    tooltip = 'Draws effects after rendering the entire floor.',
  },
  limitVisibleDimension = {
    type = 'checkbox',
    label = 'Limit visible dimension',
    tooltip = 'Limits visible area based on your maximum range.',
  },
  floatingEffect = { type = 'checkbox', label = 'Draw floating effects' },
  setEffectAlphaScroll = {
    type = 'slider',
    label = 'Effect Opacity',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Effect Opacity: %d%%', v) end,
  },
  setMissileAlphaScroll = {
    type = 'slider',
    label = 'Missile Opacity',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Missile Opacity: %d%%', v) end,
  },
  setOwnSpellEffectAlphaScroll = {
    type = 'slider',
    label = 'Own Spells Effect',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Own Spells Effect: %d%%', v) end,
  },
  setOtherPlayerSpellEffectAlphaScroll = {
    type = 'slider',
    label = 'Other Players Spells',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Other Players Spells: %d%%', v) end,
  },
  setCreatureSpellEffectAlphaScroll = {
    type = 'slider',
    label = 'Creature Spells Effect',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Creature Spells Effect: %d%%', v) end,
  },
  setBossAreaCreatureEffectAlphaScroll = {
    type = 'slider',
    label = 'Boss Area Effects',
    min = 10,
    max = 100,
    step = 1,
    format = function(v) return string.format('Boss Area Effects: %d%%', v) end,
  },

  -- Sound -> Volume & Device
  soundDevice = { type = 'combobox', label = 'Sound Device', choicesProvider = getAudioDeviceChoices },
  soundMaster = {
    type = 'slider',
    label = 'Master Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('Master Volume: %d%%', v) end,
  },
  soundMusic = {
    type = 'slider',
    label = 'Music Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('Music Volume: %d%%', v) end,
  },
  soundAnthem = { type = 'checkbox', label = 'Play login anthem' },
  soundAmbience = {
    type = 'slider',
    label = 'Ambience Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('Ambience Volume: %d%%', v) end,
  },
  soundItems = {
    type = 'slider',
    label = 'Item Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('Item Volume: %d%%', v) end,
  },
  soundFoodAndBeverages = { type = 'checkbox', label = 'Food and beverages' },
  soundMoveItem = { type = 'checkbox', label = 'Move item' },
  soundEventVolume = {
    type = 'slider',
    label = 'Event Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('Event Volume: %d%%', v) end,
  },

  -- Sound -> Battle Sounds
  battleSoundOwnBattle = {
    type = 'slider',
    label = 'Own Battle Sounds',
    min = 0,
    max = 100,
    step = 1,
    format = function(v) return string.format('Own Battle: %d%%', v) end,
  },
  battleSoundOwnBattlesubChannelsSpells = { type = 'checkbox', label = 'Spells' },
  battleSoundOwnBattleSubChannelsAttack = { type = 'checkbox', label = 'Attack', dependsOn = { key = 'battleSoundOwnBattlesubChannelsSpells', equals = true } },
  battleSoundOwnBattleSoundSubChannelsHealing = { type = 'checkbox', label = 'Healing', dependsOn = { key = 'battleSoundOwnBattlesubChannelsSpells', equals = true } },
  battleSoundOwnBattleSoundSubChannelsSupport = { type = 'checkbox', label = 'Support', dependsOn = { key = 'battleSoundOwnBattlesubChannelsSpells', equals = true } },
  battleSoundOwnBattleSoundSubChannelsWeapons = { type = 'checkbox', label = 'Weapons' },

  battleSoundOtherPlayers = {
    type = 'slider',
    label = 'Other Players',
    min = 0,
    max = 100,
    step = 1,
    format = function(v) return string.format('Other Players: %d%%', v) end,
  },
  battleSoundOtherPlayersSubChannelsSpells = { type = 'checkbox', label = 'Spells' },
  battleSoundOtherPlayersSubChannelsAttack = { type = 'checkbox', label = 'Attack', dependsOn = { key = 'battleSoundOtherPlayersSubChannelsSpells', equals = true } },
  battleSoundOtherPlayersSubChannelsHealing = { type = 'checkbox', label = 'Healing', dependsOn = { key = 'battleSoundOtherPlayersSubChannelsSpells', equals = true } },
  battleSoundOtherPlayersSubChannelsSupport = { type = 'checkbox', label = 'Support', dependsOn = { key = 'battleSoundOtherPlayersSubChannelsSpells', equals = true } },
  battleSoundOtherPlayersSubChannelsWeapons = { type = 'checkbox', label = 'Weapons' },

  battleSoundCreature = {
    type = 'slider',
    label = 'Creatures',
    min = 0,
    max = 100,
    step = 1,
    format = function(v) return string.format('Creatures: %d%%', v) end,
  },
  battleSoundCreatureSubChannelsNoises = { type = 'checkbox', label = 'Creature noises' },
  battleSoundCreatureSubChannelsNoisesDeath = { type = 'checkbox', label = 'Death' },
  battleSoundCreatureSubChannelsAttacksAndSpells = { type = 'checkbox', label = 'Attacks and spells' },

  -- Sound -> UI & Alerts
  soundUI = {
    type = 'slider',
    label = 'UI Volume',
    min = 0,
    max = 100,
    step = 1,
    audioPreview = true,
    format = function(v) return string.format('UI Volume: %d%%', v) end,
  },
  soundUIsubChannelsInteractions = { type = 'checkbox', label = 'UI interactions' },
  soundNotificationUIInteractions = { type = 'checkbox', label = 'UI interaction notifications' },
  soundUIsubChannelsJoinLeaveParty = { type = 'checkbox', label = 'Join / leave party' },
  soundUIsubChannelsVipLoginLogout = { type = 'checkbox', label = 'VIP login / logout' },
  soundNotificationConsoleMessages = { type = 'checkbox', label = 'Console messages' },
  soundNotificationsubChannelsParty = { type = 'checkbox', label = 'Party', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsGuild = { type = 'checkbox', label = 'Guild', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsLocalChat = { type = 'checkbox', label = 'Private messages in local chat', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsPrivateMessages = { type = 'checkbox', label = 'Private messages', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsNPC = { type = 'checkbox', label = 'NPCs', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsGlobal = { type = 'checkbox', label = 'Global', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsTeamFinder = { type = 'checkbox', label = 'Team Finder', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsRaidAnnouncements = { type = 'checkbox', label = 'Raid announcements', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
  soundNotificationsubChannelsSystemAnnouncements = { type = 'checkbox', label = 'System announcements', dependsOn = { key = 'soundNotificationConsoleMessages', equals = true } },
}
