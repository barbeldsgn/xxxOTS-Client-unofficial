-- Klasyfikator komunikatow gry na identyfikatory regul (Loot, Eventy, Server Log).

local M = {}

local rulesMod = nil

function M.init(rulesModule)
  rulesMod = rulesModule
end

function M.isLootMode(mode)
  if not MessageModes then return false end
  return mode == MessageModes.Loot or mode == MessageModes.ValuableLoot
end

local function matchesAnyPattern(lowerText, patterns)
  if type(patterns) ~= 'table' then return false end
  for i = 1, #patterns do
    if lowerText:find(patterns[i], 1, true) then
      return true
    end
  end
  return false
end

-- Zwraca ruleId dla komunikatu eventowego albo nil, jesli nie jest to event.
function M.classifyEvent(mode, text)
  if not MessageModes then return nil end

  if mode == MessageModes.BoostedCreature then
    return 'boosted_daily'
  end
  if mode == MessageModes.Transaction or mode == MessageModes.OfflineTrainning then
    return 'daily_rewards'
  end

  local lower = type(text) == 'string' and text:lower() or ''

  local isEventEligibleMode = (
    mode == MessageModes.GamemasterBroadcast
    or mode == MessageModes.Warning
    or mode == MessageModes.Game
    or mode == MessageModes.GameHighlight
    or mode == MessageModes.Attention
    or mode == MessageModes.Login
  )

  if isEventEligibleMode and rulesMod and type(rulesMod.EVENT_GROUPS) == 'table' and lower ~= '' then
    for g = 1, #rulesMod.EVENT_GROUPS do
      local grp = rulesMod.EVENT_GROUPS[g]
      if type(grp.items) == 'table' then
        for i = 1, #grp.items do
          local item = grp.items[i]
          if matchesAnyPattern(lower, item.patterns) then
            return item.id
          end
        end
      end
    end
  end

  if mode == MessageModes.GamemasterBroadcast or mode == MessageModes.Warning then
    return 'gm_broadcasts'
  end

  return nil
end

-- Zwraca ruleId dla wiadomosci kierowanych do Server Log.
function M.classifyServerLog(mode, text)
  if not MessageModes then return 'other_game' end

  if mode == MessageModes.DamageDealed then
    return 'damage_dealt'
  elseif mode == MessageModes.DamageReceived then
    return 'damage_received'
  elseif mode == MessageModes.Heal then
    return 'healing'
  elseif mode == MessageModes.Exp then
    return 'experience'
  elseif mode == MessageModes.DamageOthers or mode == MessageModes.HealOthers or mode == MessageModes.ExpOthers then
    return 'others_combat'
  elseif mode == MessageModes.Look then
    return 'look_inspect'
  elseif mode == MessageModes.HotkeyUse or mode == MessageModes.TradeNpc then
    return 'items_hotkeys'
  elseif mode == MessageModes.Guild or mode == MessageModes.Party or mode == MessageModes.PartyManagement then
    return 'party_guild'
  elseif mode == MessageModes.Status or mode == MessageModes.Login or mode == MessageModes.Attention then
    return 'status_login'
  end

  return 'other_game'
end

function M.terminate()
  rulesMod = nil
end

return M
