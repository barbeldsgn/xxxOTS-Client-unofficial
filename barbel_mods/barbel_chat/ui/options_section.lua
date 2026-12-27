-- Rejestracja kart i podkategorii modulu barbel_chat w oknie barbel_options (_G.BarbelOptions).

local M = {}

local OWNER_ID = 'barbel_chat'
local registered = false

function M.register(settingsMod, defaultsMod, rulesMod, messagesOptionsMod, lootOptionsMod, onApplied)
  local opts = _G.BarbelOptions
  if type(opts) ~= 'table' or type(opts.registerGroup) ~= 'function' then
    g_logger.warning('[BarbelChat] _G.BarbelOptions niedostepne — pominieto rejestracje UI opcji.')
    return false
  end

  M.unregister()

  local function saveAndNotify()
    settingsMod.save()
    if type(onApplied) == 'function' then
      onApplied()
    end
  end

  -- 1. Karta na glownej zakladce Chat (order = 10)
  opts.registerGroup({
    id = 'barbel_chat_split',
    owner = OWNER_ID,
    targetId = 'chat',
    title = 'Private Chat & Split View',
    order = 10,
  })

  opts.registerOption({
    id = 'barbel_chat_openPrivateInNewTab',
    groupId = 'barbel_chat_split',
    owner = OWNER_ID,
    type = 'checkbox',
    label = 'Open private chat in new tab',
    tooltip = 'Incoming private messages open a dedicated tab without stealing chat focus.',
    order = 10,
    get = function()
      return settingsMod.get().general.openPrivateInNewTab == true
    end,
    set = function(val)
      settingsMod.get().general.openPrivateInNewTab = (val == true)
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_defaultReadOnlyTab',
    groupId = 'barbel_chat_split',
    owner = OWNER_ID,
    type = 'combobox',
    label = 'Default Read-Only tab on login',
    tooltip = 'Automatically opens the chosen channel in the right-hand Read-Only panel after login.',
    order = 20,
    choicesProvider = function()
      local out = {}
      local base = defaultsMod and defaultsMod.READ_ONLY_CHOICES or {}
      for i = 1, #base do
        out[#out + 1] = base[i]
      end
      local custom = settingsMod.get().messages.customTabs
      if type(custom) == 'table' then
        for i = 1, #custom do
          local name = custom[i]
          if type(name) == 'string' and name ~= '' then
            out[#out + 1] = { label = name, data = name }
          end
        end
      end
      return out
    end,
    get = function()
      return settingsMod.get().general.defaultReadOnlyTab or 'none'
    end,
    set = function(val)
      settingsMod.get().general.defaultReadOnlyTab = tostring(val or 'none')
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_hideActiveReadOnlyFromMainBar',
    groupId = 'barbel_chat_split',
    owner = OWNER_ID,
    type = 'checkbox',
    label = 'Hide active Read-Only tab from main bar',
    tooltip = 'Temporarily hides the tab shown in Read-Only mode from the left tab bar to prevent duplicates.',
    order = 30,
    get = function()
      return settingsMod.get().general.hideActiveReadOnlyFromMainBar == true
    end,
    set = function(val)
      settingsMod.get().general.hideActiveReadOnlyFromMainBar = (val == true)
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_keepLootTabOpen',
    groupId = 'barbel_chat_split',
    owner = OWNER_ID,
    type = 'checkbox',
    label = 'Keep Loot tab open on login',
    tooltip = 'Automatically opens the Loot channel tab after login so loot does not fall back to Server Log. Always enabled when Default Read-Only tab is set to Loot.',
    order = 40,
    forceCheckedWhen = { key = 'barbel_chat_defaultReadOnlyTab', equals = 'Loot' },
    get = function()
      return settingsMod.get().general.keepLootTabOpen == true
    end,
    set = function(val)
      settingsMod.get().general.keepLootTabOpen = (val == true)
      saveAndNotify()
    end,
  })

  opts.registerOption({
    id = 'barbel_chat_guildAlternateColors',
    groupId = 'barbel_chat_split',
    owner = OWNER_ID,
    type = 'checkbox',
    label = 'Alternate sender colors in Guild Chat',
    tooltip = 'Alternates message color whenever a different player writes in Guild Chat. Consecutive messages from the same player keep the same color.',
    order = 50,
    get = function()
      return settingsMod.get().general.guildAlternateColors == true
    end,
    set = function(val)
      settingsMod.get().general.guildAlternateColors = (val == true)
      saveAndNotify()
    end,
  })

  -- 2. Podkategoria Chat -> Messages (Event Log + Server Log + Custom Tabs)
  if messagesOptionsMod and type(messagesOptionsMod.register) == 'function' then
    messagesOptionsMod.register(opts, OWNER_ID, settingsMod, defaultsMod, rulesMod, saveAndNotify)
  end

  -- 3. Podkategoria Chat -> Loot Log
  if lootOptionsMod and type(lootOptionsMod.register) == 'function' then
    lootOptionsMod.register(opts, OWNER_ID, settingsMod, defaultsMod, saveAndNotify)
  end

  registered = true
  return true
end

function M.unregister()
  if not registered then
    return
  end
  local opts = _G.BarbelOptions
  if type(opts) == 'table' and type(opts.unregisterOwner) == 'function' then
    pcall(opts.unregisterOwner, OWNER_ID)
  end
  registered = false
end

return M
