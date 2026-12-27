-- Inspekcja fokusu, aktywnych pol tekstowych (UITextEdit), search boxow i pol liczbowych

local M = {}

local MAX_FOCUS_DEPTH = 64

local FORM_FIELD_IDS = {
  consoletextedit = true,
  countedit = true,
  amountedit = true,
  hexedit = true,
  descriptionedit = true,
  markdescription = true,
  reporttext = true,
}

local NUMERIC_FIELD_IDS = {
  countedit = true,
  amountedit = true,
}

local function safeCall(fn, ...)
  if type(fn) ~= 'function' then
    return nil
  end
  local ok, res = pcall(fn, ...)
  if not ok then
    return nil
  end
  return res
end

local function isWidgetAlive(w)
  if not w then
    return false
  end
  if type(w.isDestroyed) == 'function' and safeCall(w.isDestroyed, w) then
    return false
  end
  return true
end

function M.getDeepestFocusedWidget()
  if not rootWidget or not isWidgetAlive(rootWidget) then
    return nil
  end

  local w = safeCall(rootWidget.getFocusedChild, rootWidget)
  local depth = 0
  while w and depth < MAX_FOCUS_DEPTH do
    if not isWidgetAlive(w) then
      return nil
    end
    local child = safeCall(w.getFocusedChild, w)
    if not child or child == w then
      return w
    end
    w = child
    depth = depth + 1
  end
  return w
end

function M.isConsoleTextEdit(widget)
  if not isWidgetAlive(widget) then
    return false
  end
  local id = safeCall(widget.getId, widget)
  if id == 'consoleTextEdit' then
    return true
  end
  local consoleMod = modules and modules.game_console
  if consoleMod and type(consoleMod.getConsoleTextEdit) == 'function' then
    local consoleEdit = safeCall(consoleMod.getConsoleTextEdit)
    if consoleEdit and consoleEdit == widget then
      return true
    end
  end
  return false
end

function M.isEditableTextEdit(widget)
  if not isWidgetAlive(widget) then
    return false
  end
  if safeCall(widget.getClassName, widget) ~= 'UITextEdit' then
    return false
  end
  if not safeCall(widget.isVisible, widget) then
    return false
  end
  if not safeCall(widget.isEnabled, widget) then
    return false
  end
  if not safeCall(widget.isEditable, widget) then
    return false
  end
  return true
end

local MAX_DFS_NODES = 400

local function findFocusedTextEditRecursive(root)
  if not isWidgetAlive(root) then
    return nil
  end
  local visited = 0
  local function dfs(node)
    if visited >= MAX_DFS_NODES or not isWidgetAlive(node) then
      return nil
    end
    visited = visited + 1
    if not safeCall(node.isVisible, node) then
      return nil
    end
    if M.isEditableTextEdit(node) and safeCall(node.isFocused, node) then
      return node
    end
    local children = safeCall(node.getChildren, node)
    if type(children) == 'table' then
      for i = 1, #children do
        local found = dfs(children[i])
        if found then
          return found
        end
      end
    end
    return nil
  end
  return dfs(root)
end

-- Zwraca (widget, isConsole) jesli fokus jest w aktywnym, edytowalnym UITextEdit.
function M.getActiveTextEdit()
  local focused = M.getDeepestFocusedWidget()
  if M.isEditableTextEdit(focused) then
    return focused, M.isConsoleTextEdit(focused)
  end
  -- Fallback dla UITextEdit zagniezdzonych wewnatrz Panel (focusable: false), np. barbel_stash:
  -- przeszukujemy cale aktywne okno top-level (rootWidget:getFocusedChild()).
  local topFocused = isWidgetAlive(rootWidget) and safeCall(rootWidget.getFocusedChild, rootWidget) or nil
  if isWidgetAlive(topFocused) then
    local nested = findFocusedTextEditRecursive(topFocused)
    if nested then
      return nested, M.isConsoleTextEdit(nested)
    end
  end
  return nil, false
end

function M.isNonChatTextInputActive()
  local edit, isConsole = M.getActiveTextEdit()
  if edit and not isConsole then
    return true, edit
  end
  return false, nil
end

function M.isConsoleTextInputActive()
  local edit, isConsole = M.getActiveTextEdit()
  if edit and isConsole then
    return true, edit
  end
  return false, nil
end

-- Rozpoznaje pola wyszukiwania/filtrowania (na potrzeby Opcji B: 1. Esc czysci tekst i zdejmuje fokus).
function M.isSearchBox(widget)
  if not M.isEditableTextEdit(widget) then
    return false
  end
  if M.isConsoleTextEdit(widget) then
    return false
  end
  if safeCall(widget.isMultiline, widget) then
    return false
  end

  local id = tostring(safeCall(widget.getId, widget) or ''):lower()
  if FORM_FIELD_IDS[id] then
    return false
  end
  if id:find('search', 1, true) or id:find('filter', 1, true) then
    return true
  end

  local clearChild = safeCall(widget.getChildById, widget, 'clearSearchButton')
  if clearChild then
    return true
  end

  local parent = safeCall(widget.getParent, widget)
  if isWidgetAlive(parent) then
    if safeCall(parent.getChildById, parent, 'clearSearchButton') then
      return true
    end
    local parentId = tostring(safeCall(parent.getId, parent) or ''):lower()
    if parentId:find('search', 1, true) then
      return true
    end
  end

  return false
end

function M.isNumericOnlyEdit(widget)
  if not isWidgetAlive(widget) then
    return false
  end
  local id = tostring(safeCall(widget.getId, widget) or ''):lower()
  return NUMERIC_FIELD_IDS[id] == true
end

return M
