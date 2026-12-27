-- Domyslne ustawienia i definicje kategorii dla modulu barbel_chat.

local M = {}

M.MOD_NAME = 'barbel_chat'
M.EVENT_LOG_TAB = 'Event Log'
M.SERVER_LOG_TAB = 'Server Log'

-- Kanalowe ID serwerowe XXXOTS dla opcji Default Read-Only tab on login
M.READ_ONLY_CHOICES = {
  { label = 'None (Disabled)', data = 'none' },
  { label = 'Local Chat',      data = 'Local Chat' },
  { label = 'NPCs',            data = 'NPCs' },
  { label = 'Server Log',      data = 'Server Log' },
  { label = 'Event Log',       data = 'Event Log' },
  { label = 'Loot',            data = 'Loot' },
  { label = 'World Chat',      data = 'World Chat',  channelId = 3 },
  { label = 'Advertising',     data = 'Advertising', channelId = 5 },
  { label = 'Help',            data = 'Help',        channelId = 9 },
  { label = 'Guild Chat',      data = 'guild',       channelId = 0 },
}

M.READ_ONLY_CHANNEL_IDS = {
  ['World Chat']  = 3,
  ['Advertising'] = 5,
  ['Help']        = 9,
  ['guild']       = 0,
}

M.DEFAULTS = {
  version = 2,
  general = {
    openPrivateInNewTab = true,
    defaultReadOnlyTab = 'none',
    hideActiveReadOnlyFromMainBar = true,
    keepLootTabOpen = true,
    guildAlternateColors = true,
    guildColorA = '#FFE066',
    guildColorB = '#9CDCFE',
    savedTabOrder = {},
  },
  messages = {
    openEventLogOnLogin = true,
    suppressScreenForDisabled = true,
    customTabs = {},
    rules = {
      -- Event Log (domyslnie kierowane do Event Log)
      personal_boosts       = { enabled = true,  screen = true, target = 'Event Log',  color = '#55E080' },
      world_boosts          = { enabled = true,  screen = true, target = 'Event Log',  color = '#55E080' },
      boosted_daily         = { enabled = true,  screen = true, target = 'Event Log',  color = '#55E080' },
      happy_hour            = { enabled = true,  screen = true, target = 'Event Log',  color = '#55E080' },
      daily_arenas          = { enabled = true,  screen = true, target = 'Event Log',  color = '#FFD700' },
      bossiero              = { enabled = true,  screen = true, target = 'Event Log',  color = '#FFD700' },
      world_bosses          = { enabled = true,  screen = true, target = 'Event Log',  color = '#FFD700' },
      city_raids            = { enabled = true,  screen = true, target = 'Event Log',  color = '#FF6B6B' },
      world_changes         = { enabled = true,  screen = true, target = 'Event Log',  color = '#FF6B6B' },
      daily_rewards         = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      birthday_rewards      = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      tasks_quests          = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      weekly_delivery       = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      bestiary_bosstiary    = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      achievements          = { enabled = true,  screen = true, target = 'Event Log',  color = '#5FF7F7' },
      lotteries             = { enabled = true,  screen = true, target = 'Event Log',  color = '#C084FC' },
      tournaments           = { enabled = true,  screen = true, target = 'Event Log',  color = '#C084FC' },
      server_events         = { enabled = true,  screen = true, target = 'Event Log',  color = '#C084FC' },
      server_save           = { enabled = true,  screen = true, target = 'Event Log',  color = '#F5A623' },
      auto_ads              = { enabled = true,  screen = true, target = 'Event Log',  color = '#F5A623' },
      gm_broadcasts         = { enabled = true,  screen = true, target = 'Event Log',  color = '#F5A623' },
      -- Server Log (domyslnie kierowane do Server Log)
      damage_dealt          = { enabled = true,  screen = true, target = 'Server Log', color = '#FFFFFF' },
      damage_received       = { enabled = true,  screen = true, target = 'Server Log', color = '#F55E5E' },
      healing               = { enabled = true,  screen = true, target = 'Server Log', color = '#5EE066' },
      experience            = { enabled = true,  screen = true, target = 'Server Log', color = '#A3E635' },
      others_combat         = { enabled = false, screen = true, target = 'Server Log', color = '#AAAAAA' },
      look_inspect          = { enabled = true,  screen = true, target = 'Server Log', color = '#00EB00' },
      items_hotkeys         = { enabled = true,  screen = true, target = 'Server Log', color = '#9CDCFE' },
      party_guild           = { enabled = true,  screen = true, target = 'Server Log', color = '#5FF7F7' },
      status_login          = { enabled = true,  screen = true, target = 'Server Log', color = '#DFDFDF' },
      other_game            = { enabled = true,  screen = true, target = 'Server Log', color = '#FFFFFF' },
    },
  },
  lootLog = {
    highlightBossName = true,
    bossNameColor = '#FFD700',
    baseTextColor = '#FFFFFF',
    colorItemsByValue = true,
    pricePriority = { 'cyclopedia', 'market', 'npc' },
    priceMode = 'total',
    showValueSummary = true,
    valueSummaryColor = '#F5A623',
    valueSummaryPriority = { 'cyclopedia', 'market', 'npc' },
    tiers = {
      { id = 't1', label = 'Common',    enabled = true, minValue = 50,     color = '#AAAAAA' },
      { id = 't2', label = 'Uncommon',  enabled = true, minValue = 1000,   color = '#00EB00' },
      { id = 't3', label = 'Rare',      enabled = true, minValue = 10000,  color = '#55A2FF' },
      { id = 't4', label = 'Very Rare', enabled = true, minValue = 50000,  color = '#C070FF' },
      { id = 't5', label = 'Legendary', enabled = true, minValue = 250000, color = '#FFD700' },
    },
  },
}

function M.deepCopy(val)
  if type(val) ~= 'table' then
    return val
  end
  local out = {}
  for k, v in pairs(val) do
    out[k] = M.deepCopy(v)
  end
  return out
end

return M
