-- Przebudowane okno Options (barbel_options) - 100% EN, karty, modulowy rejestr.
-- Podpliki:
--   config/option_definitions.lua - definicje opcji (klucz, typ, etykieta, tooltip, odczyt/zapis)
--   config/layout_schema.lua      - deklaratywny uklad kategorii, podkategorii i kart
--   core/registry.lua             - publiczny rejestr kategorii/podkategorii/kart/opcji (_G.BarbelOptions)
--   core/bridge.lua               - defensywny mostek API nad natywnym modules.client_options
--   core/draft_manager.lua        - transakcyjny stan roboczy dla Apply / Ok / Cancel
--   core/character_hotkeys_guard.lua - ochrona hotkeyow/actionbarow po smierci, relogu i Chat On/Off
--   core/screenshot_manager.lua   - cross-platform OpenFolder (macOS/Win), weryfikacja PNG i auto-SS
--   sections/sound_section.lua    - obsluga audio 0..100%, live preview i fix toggleMute
--   sections/screenshots_section.lua - karty sekcji Misc. -> Screenshots
--   sections/actionbars_section.lua  - karty sekcji Interface -> Action Bars (fix Bar 9 + potwierdzenia)
--   sections/special_conditions_section.lua - karta Special Conditions w Interface -> HUD
--   sections/keybinds_section.lua    - odswiezony uklad General Hotkeys (2 karty + dropdown z akcjami)
--   sections/external_adapters.lua   - defensywne etykiety EN dla zewnetrznych paneli
--   ui/styles_controls.otui       - style kart, wierszy opcji i kategorii lewego panelu
--   ui/color_picker.otui          - style probki koloru i popupu Color Picker
--   ui/color_picker.lua           - wspoldzielony popup Color Picker (presety + HEX)
--   ui/sidebar.lua                - lewy panel kategorii (0px artefaktow, Misc. pinnedBottom)
--   ui/card_renderer.lua          - renderer kart w prawym panelu i hostowanie paneli zewnetrznych
--   ui/row_factory.lua            - fabryka wierszy opcji w kartach
--   ui/slider_control.lua         - precyzyjne suwaki 0..100%

local Registry = dofile('core/registry.lua')
local Bridge = dofile('core/bridge.lua')
local DraftManager = dofile('core/draft_manager.lua')
local CharHotkeysGuard = dofile('core/character_hotkeys_guard.lua')
local ScreenshotMgr = dofile('core/screenshot_manager.lua')
local SoundSection = dofile('sections/sound_section.lua')
local ScreenshotsSection = dofile('sections/screenshots_section.lua')
local ActionBarsSection = dofile('sections/actionbars_section.lua')
local SpecialConditionsSection = dofile('sections/special_conditions_section.lua')
local KeybindsSection = dofile('sections/keybinds_section.lua')
local ExternalAdapters = dofile('sections/external_adapters.lua')
local OptionDefs = dofile('config/option_definitions.lua')
local LayoutSchema = dofile('config/layout_schema.lua')
local ColorPicker = dofile('ui/color_picker.lua')
local Sidebar = dofile('ui/sidebar.lua')
local CardRenderer = dofile('ui/card_renderer.lua')

local controller = Controller:new()
local ui = nil
local currentTarget = nil
local applyBtnRef = nil
local statusLabelRef = nil

local function registerCardsForTarget(targetId, cards)
  if type(cards) ~= 'table' then return end
  for g = 1, #cards do
    local cardDef = cards[g]
    Registry.registerGroup({
      id = cardDef.id,
      owner = 'barbel_options',
      targetId = targetId,
      title = cardDef.title,
      order = cardDef.order or (g * 10),
    })

    if cardDef.options then
      for o = 1, #cardDef.options do
        local optKey = cardDef.options[o]
        if type(optKey) == 'string' and optKey:sub(1, 1) == '@' then
          Registry.registerOption({
            id = cardDef.id .. '_sub_' .. o,
            groupId = cardDef.id,
            owner = 'barbel_options',
            type = 'subheader',
            label = optKey:sub(2),
            order = o * 10,
          })
        else
          local def = OptionDefs.get(optKey)
          if def then
            local entry = { id = optKey, groupId = cardDef.id, owner = 'barbel_options', order = o * 10 }
            for k, v in pairs(def) do
              entry[k] = v
            end
            Registry.registerOption(entry)
          end
        end
      end
    end
  end
end

local function populateSchema()
  Registry.reset()
  for c = 1, #LayoutSchema do
    local catDef = LayoutSchema[c]
    Registry.registerCategory({
      id = catDef.id,
      owner = 'barbel_options',
      label = catDef.label,
      icon = catDef.icon,
      order = catDef.order,
      pinnedBottom = catDef.pinnedBottom,
      selectable = catDef.selectable,
    })

    if catDef.cards then
      registerCardsForTarget(catDef.id, catDef.cards)
    end

    if catDef.subcategories then
      for s = 1, #catDef.subcategories do
        local subDef = catDef.subcategories[s]
        local subOnShow = nil
        if subDef.nativePanelKey == 'keybindsPanel' then
          subOnShow = function()
            KeybindsSection.apply()
            if modules.client_options and modules.client_options.updateKeybinds then
              pcall(modules.client_options.updateKeybinds)
            end
          end
        end
        Registry.registerSubcategory({
          id = subDef.id,
          owner = 'barbel_options',
          categoryId = catDef.id,
          label = subDef.label,
          order = subDef.order,
          nativePanelKey = subDef.nativePanelKey,
          customBuilder = subDef.customBuilder,
          onShow = subOnShow,
        })

        if subDef.cards then
          registerCardsForTarget(subDef.id, subDef.cards)
        end
      end
    end
  end
end

local function onSelectTarget(cat, sub)
  currentTarget = sub or cat
  local nativePanels = modules.client_options and modules.client_options.panels or nil
  CardRenderer.renderTarget(currentTarget, nativePanels)
end

local function updateFooterStatus(pendingCount)
  local count = tonumber(pendingCount) or 0
  if applyBtnRef and not applyBtnRef:isDestroyed() then
    applyBtnRef:setEnabled(count > 0)
  end
  if statusLabelRef and not statusLabelRef:isDestroyed() then
    if count > 0 then
      statusLabelRef:setText(string.format('Unsaved changes: %d', count))
      statusLabelRef:setColor('#f7af48')
    else
      statusLabelRef:setText('')
      statusLabelRef:setColor('#909090')
    end
  end
end

local function showWindow()
  if not ui or ui:isDestroyed() then return end
  DraftManager.beginSession()

  local activeCat = Sidebar.getActiveSelection()
  if not activeCat then
    local cats = Registry.getSortedCategories()
    if #cats > 0 then
      Sidebar.select(cats[1].id)
    end
  else
    CardRenderer.refreshValues()
  end

  if modules.client_options and modules.client_options.updateKeybinds then
    pcall(modules.client_options.updateKeybinds)
  end

  ui:show()
  ui:raise()
  ui:focus()
end

local function hideWindow(revertDraft)
  ColorPicker.close()
  if not ui or ui:isDestroyed() then return end
  if revertDraft then
    DraftManager.cancel()
  end
  ui:hide()
end

local function toggleWindow()
  if not ui or ui:isDestroyed() then return end
  if ui:isVisible() then
    hideWindow(true)
  else
    showWindow()
  end
end

local function saveAndPersist()
  DraftManager.apply(Registry)
  CardRenderer.refreshValues()
end

local function openCategoryByName(categoryName, subcategoryName)
  showWindow()
  -- Alias wstecznej kompatybilnosci: Interface -> Console przekierowuje na Chat
  if type(categoryName) == 'string' and type(subcategoryName) == 'string' then
    if categoryName:lower() == 'interface' and subcategoryName:lower() == 'console' then
      return Sidebar.select('chat', nil)
    end
  end

  local cat = Registry.getCategoryByLabel(categoryName) or Registry.getCategory(categoryName)
  if not cat then
    return false
  end
  local sub = subcategoryName and (Registry.getSubcategoryByLabel(cat, subcategoryName) or Registry.getSubcategory(subcategoryName)) or nil
  return Sidebar.select(cat.id, sub and sub.id or nil)
end

local function exportPublicApi()
  _G.BarbelOptions = {
    registerCategory = Registry.registerCategory,
    registerSubcategory = Registry.registerSubcategory,
    registerGroup = Registry.registerGroup,
    registerOption = Registry.registerOption,
    unregisterOwner = Registry.unregisterOwner,
    openColorPicker = ColorPicker.open,
    normalizeHex = ColorPicker.normalizeHex,
    applyColorSwatch = ColorPicker.applySwatch,
    setDraft = DraftManager.setDraft,
    getDraftValue = DraftManager.getValue,
    refreshValues = CardRenderer.refreshValues,
    show = showWindow,
    hide = hideWindow,
    toggle = toggleWindow,
    openCategory = openCategoryByName,
  }
end

function controller:onInit()
  g_ui.importStyle('ui/color_picker.otui')
  g_ui.importStyle('ui/styles_controls.otui')
  ui = g_ui.displayUI('barbel_options')
  if not ui then
    g_logger.error('[BarbelOptions] Nie udalo sie zaladowac barbel_options.otui')
    return
  end
  ui:hide()

  local sidebarList = ui:recursiveGetChildById('sidebarList')
  local cardsArea = ui:recursiveGetChildById('cardsScrollArea')
  local contentScrollBar = ui:recursiveGetChildById('contentScrollBar')
  local customHost = ui:recursiveGetChildById('customPanelHost')
  local okBtn = ui:recursiveGetChildById('okButton')
  applyBtnRef = ui:recursiveGetChildById('applyButton')
  local cancelBtn = ui:recursiveGetChildById('cancelButton')
  statusLabelRef = ui:recursiveGetChildById('statusLabel')

  SoundSection.init()
  CharHotkeysGuard.init()
  ScreenshotMgr.init()
  DraftManager.init(OptionDefs, SoundSection, updateFooterStatus, Registry)
  Sidebar.init(sidebarList, Registry, onSelectTarget)
  CardRenderer.init(cardsArea, contentScrollBar, customHost, OptionDefs, Registry, DraftManager.getValue, DraftManager.setDraft, ColorPicker)

  populateSchema()
  ActionBarsSection.register(Registry)
  SpecialConditionsSection.register(Registry)
  ScreenshotsSection.register(Registry, ScreenshotMgr, DraftManager, CardRenderer)
  Bridge.adoptExistingExternalPanels(Registry)
  ExternalAdapters.applyTechnicalLogLabels()
  Sidebar.rebuild()
  updateFooterStatus(0)

  Registry.onChanged(function()
    Sidebar.rebuild()
    if ui and not ui:isDestroyed() and ui:isVisible() and currentTarget then
      local nativePanels = modules.client_options and modules.client_options.panels or nil
      CardRenderer.renderTarget(currentTarget, nativePanels)
    end
  end)

  if okBtn then
    okBtn.onClick = function()
      saveAndPersist()
      hideWindow(false)
    end
  end
  if applyBtnRef then
    applyBtnRef.onClick = function()
      saveAndPersist()
    end
  end
  if cancelBtn then
    cancelBtn.onClick = function()
      hideWindow(true)
    end
  end
  ui.onEnter = function()
    saveAndPersist()
    hideWindow(false)
  end
  ui.onEscape = function()
    hideWindow(true)
  end

  Bridge.install({
    show = showWindow,
    hide = hideWindow,
    toggle = toggleWindow,
    save = saveAndPersist,
    openCategory = openCategoryByName,
  }, Registry)

  exportPublicApi()
end

function controller:onGameStart()
  CharHotkeysGuard.onGameStart()
  ScreenshotMgr.onGameStart()
end

function controller:onGameEnd()
  CharHotkeysGuard.onGameEnd()
  ScreenshotMgr.onGameEnd()
end

function controller:onTerminate()
  Bridge.uninstall()
  KeybindsSection.terminate()
  ExternalAdapters.terminate()
  SpecialConditionsSection.terminate()
  ActionBarsSection.terminate()
  ScreenshotMgr.terminate()
  CharHotkeysGuard.terminate()
  DraftManager.terminate()
  SoundSection.terminate()
  Registry.clearListeners()
  ColorPicker.terminate()
  CardRenderer.terminate()
  Sidebar.terminate()
  Registry.reset()

  if ui and not ui:isDestroyed() then
    ui:destroy()
  end
  ui = nil
  currentTarget = nil
  applyBtnRef = nil
  statusLabelRef = nil

  if _G.BarbelOptions and _G.BarbelOptions.show == showWindow then
    _G.BarbelOptions = nil
  end
end

function init()
  controller:init()
end

function terminate()
  controller:terminate()
end
