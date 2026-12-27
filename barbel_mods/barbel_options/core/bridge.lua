-- Defensywny mostek API nad natywnym modules.client_options (xpcall + pelny zwrot w terminate).

local M = {}

local origFns = {}
local origTopBtnClick = nil
local origMainBtnClick = nil
local topBtnRef = nil
local mainBtnRef = nil
local installed = false

local CATEGORY_MAP = {
  ['controls'] = 'controls',
  ['interface'] = 'interface',
  ['graphics'] = 'graphics',
  ['sound'] = 'sound',
  ['chat'] = 'chat',
  ['diagnostics'] = 'diagnostics',
  ['misc.'] = 'misc',
  ['misc'] = 'misc',
}

local function mapCategoryId(categoryText)
  if type(categoryText) ~= 'string' then
    return 'misc'
  end
  local low = categoryText:lower()
  return CATEGORY_MAP[low] or 'misc'
end

local function makeSubId(categoryId, buttonText)
  local slug = tostring(buttonText or 'ext'):lower():gsub('[^a-z0-9]+', '_')
  return 'ext_' .. categoryId .. '_' .. slug
end

local function safeHook(target, fnName, wrapperBuilder)
  if type(target) ~= 'table' or type(target[fnName]) ~= 'function' then
    g_logger.warning('[BarbelOptions][Bridge] Brak celu hooka: client_options.' .. tostring(fnName))
    return
  end
  local orig = target[fnName]
  origFns[fnName] = orig
  target[fnName] = wrapperBuilder(orig)
end

-- Przejmuje juz zarejestrowane panele zewnetrznych modulow (zaladowanych przed loader.lua)
function M.adoptExistingExternalPanels(registry)
  if not registry then return end

  if modules.game_healthcircle and modules.game_healthcircle.optionPanel then
    local p = modules.game_healthcircle.optionPanel
    if p and not p:isDestroyed() then
      registry.registerSubcategory({
        id = 'ext_interface_hp_mp_circle',
        owner = 'ext_game_healthcircle',
        categoryId = 'interface',
        label = 'HP/MP Circle',
        order = 25,
        externalPanel = p,
      })
    end
  end

  if modules.game_mainpanel and modules.client_options and modules.client_options.panels then
    local panels = modules.client_options.panels
    for _, panel in pairs(panels) do
      if panel and not panel:isDestroyed() and panel:recursiveGetChildById('displayedButtonsList') then
        registry.registerSubcategory({
          id = 'ext_interface_control_buttons',
          owner = 'ext_game_mainpanel',
          categoryId = 'interface',
          label = 'Control Buttons',
          order = 50,
          externalPanel = panel,
          onShow = function()
            if modules.game_mainpanel and modules.game_mainpanel.initControlButtons then
              pcall(modules.game_mainpanel.initControlButtons)
            end
          end,
        })
        break
      end
    end
  end

  local rapMod = modules.game_xxxraport and modules.game_xxxraport.XxxRaport or nil
  local rapUi = rapMod and type(rapMod._ui) == 'function' and rapMod._ui() or nil
  if (not rapUi or rapUi:isDestroyed()) and modules.client_options and modules.client_options.panels and modules.client_options.panels.misc then
    rapUi = modules.client_options.panels.misc:recursiveGetChildById('xxxRaportPanel')
  end
  if rapUi and not rapUi:isDestroyed() then
    registry.registerSubcategory({
      id = 'diag_technical_log',
      owner = 'ext_game_xxxraport',
      categoryId = 'diagnostics',
      label = 'Technical Game Log',
      order = 10,
      externalPanel = rapUi,
      onShow = function()
        if rapMod and type(rapMod._refresh) == 'function' then
          pcall(rapMod._refresh)
        end
      end,
    })
  end
end

function M.install(handlers, registry)
  if installed then return end
  local co = modules.client_options
  if type(co) ~= 'table' then
    g_logger.warning('[BarbelOptions][Bridge] Brak modulu client_options — pominieto mostek.')
    return
  end

  installed = true

  -- Ukryj oryginalne okno jesli bylo otwarte
  if co.controller and co.controller.ui and not co.controller.ui:isDestroyed() then
    co.controller.ui:hide()
  end

  safeHook(co, 'show', function(orig)
    return function(...)
      local ok, err = xpcall(handlers.show, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad show:\n' .. tostring(err))
        return orig(...)
      end
    end
  end)

  safeHook(co, 'hide', function(orig)
    return function(...)
      local ok, err = xpcall(handlers.hide, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad hide:\n' .. tostring(err))
        return orig(...)
      end
    end
  end)

  safeHook(co, 'toggle', function(orig)
    return function(...)
      local ok, err = xpcall(handlers.toggle, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad toggle:\n' .. tostring(err))
        return orig(...)
      end
    end
  end)

  safeHook(co, 'saveOptions', function(orig)
    return function(...)
      local ok, err = xpcall(handlers.save, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad saveOptions:\n' .. tostring(err))
        return orig(...)
      end
    end
  end)

  safeHook(co, 'openOptionsCategory', function(orig)
    return function(category, subcategory)
      local ok, res = xpcall(function()
        return handlers.openCategory(category, subcategory)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad openOptionsCategory:\n' .. tostring(res))
        return orig(category, subcategory)
      end
      return res
    end
  end)

  safeHook(co, 'addButton', function(orig)
    return function(categoryText, buttonText, openPanel, callback)
      -- Natywny modul game_notifications dodaje Misc. -> Screenshot po zalogowaniu; zastepuje go nasza sekcja Screenshots
      if type(categoryText) == 'string' and type(buttonText) == 'string' then
        if categoryText:lower():find('misc', 1, true) and buttonText:lower():find('screenshot', 1, true) then
          return
        end
      end
      local ok, err = xpcall(function()
        local catId = mapCategoryId(categoryText)
        local subId = makeSubId(catId, buttonText)
        registry.registerSubcategory({
          id = subId,
          owner = 'ext_' .. subId,
          categoryId = catId,
          label = buttonText,
          order = 80,
          externalPanel = type(openPanel) ~= 'string' and openPanel or nil,
          nativePanelKey = type(openPanel) == 'string' and openPanel or nil,
          onShow = callback,
        })
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad addButton:\n' .. tostring(err))
        return orig(categoryText, buttonText, openPanel, callback)
      end
    end
  end)

  safeHook(co, 'removeButton', function(orig)
    return function(categoryText, buttonText)
      local ok, err = xpcall(function()
        local catId = mapCategoryId(categoryText)
        local subId = makeSubId(catId, buttonText)
        registry.unregisterOwner('ext_' .. subId)
      end, debug.traceback)
      if not ok then
        g_logger.error('[BarbelOptions][Bridge] Blad removeButton:\n' .. tostring(err))
      end
      return orig(categoryText, buttonText)
    end
  end)

  -- Przepiecie przyciskow topMenu i mainPanel (mogly zachowac stare domkniecie na lokalne toggle)
  if modules.client_topmenu and modules.client_topmenu.getButton then
    local btn = modules.client_topmenu.getButton('optionsButton')
    if btn and not btn:isDestroyed() then
      topBtnRef = btn
      origTopBtnClick = btn.onClick
      btn.onClick = function() handlers.toggle() end
    end
  end

  if modules.game_mainpanel and modules.game_mainpanel.getSpecialButton then
    local mbtn = modules.game_mainpanel.getSpecialButton('optionsMainButton')
    if mbtn and not mbtn:isDestroyed() then
      mainBtnRef = mbtn
      origMainBtnClick = mbtn.onClick
      mbtn.onClick = function() handlers.toggle() end
    end
  end
end

function M.uninstall()
  if not installed then return end
  installed = false

  local co = modules.client_options
  if type(co) == 'table' then
    for fnName, orig in pairs(origFns) do
      co[fnName] = orig
    end
  end
  origFns = {}

  if topBtnRef and not topBtnRef:isDestroyed() and origTopBtnClick then
    topBtnRef.onClick = origTopBtnClick
  end
  topBtnRef = nil
  origTopBtnClick = nil

  if mainBtnRef and not mainBtnRef:isDestroyed() and origMainBtnClick then
    mainBtnRef.onClick = origMainBtnClick
  end
  mainBtnRef = nil
  origMainBtnClick = nil
end

return M
