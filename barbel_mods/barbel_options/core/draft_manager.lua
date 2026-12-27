-- Transakcyjny zarzadca stanu roboczego (draft) dla Apply / Ok / Cancel.
-- Zmiany kontrolek trafiaja wylacznie do pending; wdrozenie dopiero po Apply/Ok.

local M = {}

local optionDefs = nil
local soundSection = nil
local registryRef = nil
local baseline = {}
local pending = {}
local pendingOpts = {}
local onChangeCallback = nil
local hasAudioPreview = false

local function cloneValue(val)
  if type(val) ~= 'table' then
    return val
  end
  local copy = {}
  for k, v in pairs(val) do
    copy[k] = v
  end
  return copy
end

local function valuesEqual(a, b)
  if a == b then
    return true
  end
  if type(a) ~= 'table' or type(b) ~= 'table' then
    return false
  end
  for k, v in pairs(a) do
    if b[k] ~= v then
      return false
    end
  end
  for k, v in pairs(b) do
    if a[k] ~= v then
      return false
    end
  end
  return true
end

local function readLive(opt)
  if type(opt) == 'string' and registryRef and type(registryRef.getOption) == 'function' then
    local regOpt = registryRef.getOption(opt)
    if regOpt then
      opt = regOpt
    end
  end
  if type(opt) == 'table' then
    if type(opt.get) == 'function' then
      return opt.get()
    end
    if optionDefs then
      return optionDefs.readValue(opt.id)
    end
  elseif type(opt) == 'string' and optionDefs then
    return optionDefs.readValue(opt)
  end
  return nil
end

local function writeLive(opt, val)
  if type(opt) == 'table' and type(opt.set) == 'function' then
    opt.set(val)
    return
  end
  local key = type(opt) == 'table' and opt.id or opt
  if key == 'soundMaster' and soundSection then
    soundSection.applyMasterVolume(val, true)
    return
  end
  if optionDefs then
    optionDefs.writeValue(key, val)
  end
end

local function notifyChange()
  if type(onChangeCallback) == 'function' then
    onChangeCallback(M.getPendingCount())
  end
end

function M.init(defsModule, soundMod, onChange, registryModule)
  optionDefs = defsModule
  soundSection = soundMod
  onChangeCallback = onChange
  registryRef = registryModule
  baseline = {}
  pending = {}
  pendingOpts = {}
  hasAudioPreview = false
end

function M.beginSession()
  baseline = {}
  pending = {}
  pendingOpts = {}
  hasAudioPreview = false
  if soundSection then
    soundSection.captureBaseline()
  end
  notifyChange()
end

function M.getValue(opt)
  local key = type(opt) == 'table' and opt.id or opt
  if pending[key] ~= nil then
    return cloneValue(pending[key])
  end
  if baseline[key] == nil then
    baseline[key] = cloneValue(readLive(opt))
  end
  return cloneValue(baseline[key])
end

function M.setDraft(opt, value)
  if not opt then return end
  local key = type(opt) == 'table' and opt.id or opt
  if type(opt) == 'table' and opt.immediate then
    return
  end

  if baseline[key] == nil then
    baseline[key] = cloneValue(readLive(opt))
  end

  if valuesEqual(value, baseline[key]) then
    pending[key] = nil
    pendingOpts[key] = nil
  else
    pending[key] = cloneValue(value)
    if type(opt) == 'table' then
      pendingOpts[key] = opt
    end
  end

  -- Wzajemne wykluczanie (np. nativeCursor <-> showAnimatedCursor)
  if value == true and type(opt) == 'table' and opt.mutuallyExclusiveWith then
    local otherKey = opt.mutuallyExclusiveWith
    if baseline[otherKey] == nil then
      baseline[otherKey] = readLive(otherKey)
    end
    if baseline[otherKey] == false then
      pending[otherKey] = nil
    else
      pending[otherKey] = false
    end
  end

  -- Live preview glosnosci (cofane przy Cancel)
  if type(opt) == 'table' and opt.audioPreview and soundSection then
    hasAudioPreview = true
    soundSection.previewAudio(M.getValue)
  end

  notifyChange()
end

function M.getPendingCount()
  local count = 0
  for _ in pairs(pending) do
    count = count + 1
  end
  return count
end

function M.hasChanges()
  return next(pending) ~= nil
end

function M.apply(registry)
  if not M.hasChanges() then
    return false
  end

  -- Najpierw opcje bazowe (np. soundMaster, mouseControlMode), potem reszta
  local priority = { 'soundMaster', 'mouseControlMode', 'enableLights', 'floorViewMode' }
  local applied = {}

  local function applyKey(key, val)
    local opt = pendingOpts[key] or (registry and registry.getOption and registry.getOption(key)) or (optionDefs and optionDefs.get(key)) or key
    writeLive(opt, cloneValue(val))
    baseline[key] = cloneValue(val)
    applied[key] = true
  end

  for i = 1, #priority do
    local k = priority[i]
    if pending[k] ~= nil then
      applyKey(k, pending[k])
    end
  end

  for k, val in pairs(pending) do
    if not applied[k] then
      applyKey(k, val)
    end
  end

  pending = {}
  pendingOpts = {}
  hasAudioPreview = false
  g_settings.save()
  if soundSection then
    soundSection.captureBaseline()
  end
  notifyChange()
  return true
end

function M.cancel()
  pending = {}
  pendingOpts = {}
  if hasAudioPreview and soundSection then
    soundSection.restoreBaseline()
  end
  hasAudioPreview = false
  notifyChange()
end

function M.terminate()
  if hasAudioPreview and soundSection then
    soundSection.restoreBaseline()
  end
  baseline = {}
  pending = {}
  pendingOpts = {}
  hasAudioPreview = false
  optionDefs = nil
  soundSection = nil
  registryRef = nil
  onChangeCallback = nil
end

return M
