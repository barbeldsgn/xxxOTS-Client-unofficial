-- Reguly klasyfikacji komunikatow XXXOTS oraz definicje kart kategorii z opisami i przykladami (100% EN).

local M = {}

M.EVENT_GROUPS = {
  {
    id = 'boosts',
    title = 'Boosts & Bonus Rates',
    items = {
      {
        id = 'personal_boosts',
        label = 'Personal Boosts',
        tooltip = 'Personal Damage, Defense, Training and XP Boosts.\nExample: "Damage Boost is now active for 1h 30m!"',
        patterns = { 'damage boost', 'defense boost', 'training boost', 'xp boost', 'exp boost' },
      },
      {
        id = 'world_boosts',
        label = 'World Bonus Events',
        tooltip = 'Global server EXP, Loot, Skill and Bestiary bonus rates.\nExample: "Double EXP & Double Loot event is active!"',
        patterns = {
          'world exp', 'world boost', 'exp event', 'skill event', 'loot event',
          'duble exp', 'double exp', 'duble loot', 'double loot', 'duble skill', 'double skill',
          'duble bestiary', 'double bestiary', 'bonus exp', 'bonus loot', 'bonus skill',
        },
      },
      {
        id = 'boosted_daily',
        label = 'Boosted Creature & Boss',
        tooltip = 'Daily Boosted Creature and Boosted Boss announcements.\nExample: "Today\'s boosted creature: Demon"',
        patterns = { 'boosted creature', 'boosted boss' },
      },
      {
        id = 'happy_hour',
        label = 'Happy Hour',
        tooltip = 'Happy Hour bonus window notifications.\nExample: "Happy Hour has started! +50% EXP!"',
        patterns = { 'happy hour' },
      },
    },
  },
  {
    id = 'bosses',
    title = 'Boss Spawns & Arenas',
    items = {
      {
        id = 'daily_arenas',
        label = 'Daily Boss Arenas (19:45 / 20:00)',
        tooltip = 'Evening boss arena countdowns and portal openings in Thais.\nExample: "Dzienna Arena Bossow otwiera sie o 20:00!"',
        patterns = { 'arena boss', 'wieczorne areny', 'dzienna arena' },
      },
      {
        id = 'bossiero',
        label = 'Bossiero',
        tooltip = 'Bossiero points, pools and reward bag messages.\nExample: "Otrzymales punkt Bossiero za pokonanie Drume."',
        patterns = { 'bossiero' },
      },
      {
        id = 'world_bosses',
        label = 'World Boss Spawns, Portals & Defeats',
        tooltip = 'World boss spawns, portals and defeat announcements.\nExample: "Morgaroth has appeared! / Alestazor has been defeated!"',
        patterns = {
          'portal na boss', 'has appeared', 'has been defeated', 'zostal pokonany', 'pojawil sie boss',
          'morgaroth', 'ghazbaran', 'apocalypse', 'ferumbras', 'orshabaal',
          'alestazor', 'expik', 'brutal', 'skillerson', 'ignaroth', 'cholesterol',
          'plugrom', 'zenit', 'nytharion', 'bulwerso', 'cafarios', 'vharun',
        },
      },
    },
  },
  {
    id = 'raids',
    title = 'Raids & World Changes',
    items = {
      {
        id = 'city_raids',
        label = 'City Raids & Creature Invasions',
        tooltip = 'City raids and monster invasions across the map.\nExample: "Orcs are attacking Thais! / Inwazja na miasto..."',
        patterns = { 'raid', 'inwazj', 'attacking', 'invading', 'under attack', 'are marching', 'horde of', 'preparing to attack' },
      },
      {
        id = 'world_changes',
        label = 'Mini World Changes & Plagues',
        tooltip = 'Mini world changes, Feverish Citizens and plagues.\nExample: "Feverish Citizens are invading Venore!"',
        patterns = { 'feverish', 'mini world change', 'world change', 'plague of' },
      },
    },
  },
  {
    id = 'rewards',
    title = 'Rewards, Tasks & Achievements',
    items = {
      {
        id = 'daily_rewards',
        label = 'Daily Reward & Reward Wall',
        tooltip = 'Daily Reward shrine, Reward Wall and offline training bonuses.\nExample: "You claimed your Daily Reward."',
        patterns = { 'daily reward', 'reward wall' },
      },
      {
        id = 'birthday_rewards',
        label = 'XXXOTS Birthday & Special Gifts',
        tooltip = 'Server birthday bonuses and direct item/reward grants.\nExample: "Urodziny XXXOTS! Otrzymales nagrode."',
        patterns = { 'urodziny xxxots', 'you received', 'otrzymales', 'odebrano', 'nagrod' },
      },
      {
        id = 'tasks_quests',
        label = 'Tasks & Quests',
        tooltip = 'Task progress, task completions and quest completions.\nExample: "Task completed! Report back to Grizzly Adams."',
        patterns = { 'task completed', 'quest completed' },
      },
      {
        id = 'weekly_delivery',
        label = 'Weekly Delivery',
        tooltip = 'Weekly Delivery task updates and completion rewards.\nExample: "Weekly Delivery task completed!"',
        patterns = { 'weekly delivery', 'delivery task' },
      },
      {
        id = 'bestiary_bosstiary',
        label = 'Bestiary & Bosstiary',
        tooltip = 'Bestiary and Bosstiary tier unlocks and charm points.\nExample: "You unlocked Bestiary stage for Dragon!"',
        patterns = { 'bestiary', 'bosstiary' },
      },
      {
        id = 'achievements',
        label = 'Achievements',
        tooltip = 'Unlocked achievements and achievement point notices.\nExample: "Congratulations! You earned the achievement..."',
        patterns = { 'achievement', 'unlocked', 'you have gained' },
      },
    },
  },
  {
    id = 'events',
    title = 'Lotteries, Tournaments & Events',
    items = {
      {
        id = 'lotteries',
        label = 'Lotteries (!loteria) & Raffles',
        tooltip = 'Server lottery draws, ticket purchases and winners.\nExample: "[Loteria] Wylosowano zwyciezce! Wpisz !loteria"',
        patterns = { '!loteria', 'loteria', 'losowanie', 'bilet' },
      },
      {
        id = 'tournaments',
        label = 'Tournaments & Giveaways',
        tooltip = 'PvP/PvE tournaments and server giveaways.\nExample: "Giveaway starts in 5 minutes!"',
        patterns = { 'turniej', 'tournament', 'giveaway' },
      },
      {
        id = 'server_events',
        label = 'Other Server Events',
        tooltip = 'General custom server events start/end notices.\nExample: "Server event has started!"',
        patterns = { 'server event', 'event rozpocz', 'event zakoncz' },
      },
    },
  },
  {
    id = 'broadcasts',
    title = 'Server Broadcasts & Announcements',
    items = {
      {
        id = 'server_save',
        label = 'Server Save & Restarts',
        tooltip = 'Server Save countdowns (05:00), restarts and maintenance.\nExample: "Server is saving game in 5 minutes. Please logout."',
        patterns = { 'server save', 'zapis serwera', 'restart', 'maintenance', 'aktualizacj' },
      },
      {
        id = 'auto_ads',
        label = 'Periodic Discord & Shop Ads',
        tooltip = '30-minute automatic Discord, website and Shop announcements.\nExample: "Join our Discord: discord.gg/xxxots"',
        patterns = { 'discord.gg', 'discord', 'xxxots', 'sklep', 'shop' },
      },
      {
        id = 'gm_broadcasts',
        label = 'GM / GOD & Other Broadcasts',
        tooltip = 'Direct Gamemaster/GOD broadcasts and unclassified warnings.\nExample: "[GOD]: Welcome to XXXOTS!"',
        patterns = {},
      },
    },
  },
}

M.SERVER_GROUPS = {
  {
    id = 'srv_combat',
    title = 'Combat & Progress',
    items = {
      {
        id = 'damage_dealt',
        label = 'Damage Dealt',
        tooltip = 'Damage you deal to creatures and players.\nExample: "A dragon loses 420 hitpoints due to your attack."',
      },
      {
        id = 'damage_received',
        label = 'Damage Received',
        tooltip = 'Damage taken from creatures, players or fields.\nExample: "You lose 150 hitpoints due to an attack by a dragon."',
      },
      {
        id = 'healing',
        label = 'Healing',
        tooltip = 'Your own healing spells, runes and potions.\nExample: "You healed yourself for 530 hitpoints."',
      },
      {
        id = 'experience',
        label = 'Experience Gained',
        tooltip = 'Experience points gained from killing monsters.\nExample: "You gained 1400 experience points."',
      },
      {
        id = 'others_combat',
        label = 'Other Players Combat',
        tooltip = 'Damage, healing and experience messages of other players.\nExample: "Player loses 200 hitpoints due to an attack by a demon."',
      },
    },
  },
  {
    id = 'srv_system',
    title = 'System & Interaction',
    items = {
      {
        id = 'look_inspect',
        label = 'Look / Inspect Messages',
        tooltip = 'Item, creature and player descriptions.\nExample: "You see a royal helmet (Arm:9). It weighs 48.00 oz."',
      },
      {
        id = 'items_hotkeys',
        label = 'Item & Hotkey Usage',
        tooltip = 'Hotkey item usage counts and NPC trade messages.\nExample: "Using one of 184 great mana potions..."',
      },
      {
        id = 'party_guild',
        label = 'Party & Guild Messages',
        tooltip = 'Party shared exp, invitations and guild notices in Server Log.\nExample: "Shared Experience is now active."',
      },
      {
        id = 'status_login',
        label = 'Status & Login Messages',
        tooltip = 'Login timestamp and general system status notices.\nExample: "Your last visit in XXXOTS: 27 Dec 2026 18:10."',
      },
      {
        id = 'other_game',
        label = 'Other Game Messages',
        tooltip = 'Any remaining unclassified game messages directed to Server Log.\nExample: "You are now entering a protection zone."',
      },
    },
  },
}

return M
