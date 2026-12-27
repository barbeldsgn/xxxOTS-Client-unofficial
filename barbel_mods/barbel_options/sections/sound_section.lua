-- Obsluga audio 0..100% (wyciszenie na 0% zamiast 1%), live preview z cofaniem na Cancel i fix toggleMute.

local M = {}

local baselineAudio = nil
local origAudioBtnClick = nil
local audioBtnRef = nil

local function getNativeOpt(key, fallback)
  if modules.client_options and modules.client_options.getOption then
    local v = modules.client_options.getOption(key)
    if v ~= nil then return v end
  end
  return fallback
end

local function applyGains(masterPct, musicPct, ambiencePct, itemsPct, eventPct, uiPct)
  if not g_sounds then return end
  local master = math.max(0, math.min(100, tonumber(masterPct) or 0))
  local masterGain = (master == 0) and 0 or (master / 100)

  local channelVolumes = {
    Music = tonumber(musicPct) or 100,
    Ambient = tonumber(ambiencePct) or 100,
    Item = tonumber(itemsPct) or 100,
    Event = tonumber(eventPct) or 100,
    SoundUI = tonumber(uiPct) or 100,
  }

  if SoundChannels then
    for channelName, channelId in pairs(SoundChannels) do
      local ch = g_sounds.getChannel(channelId)
      if ch then
        local chVol = channelVolumes[channelName] or 100
        ch:setGain((chVol / 100) * masterGain)
        if channelName == 'Music' then
          ch:setEnabled(master > 0 and chVol > 0)
        end
      end
    end
  end

  local muted = (master == 0)
  g_sounds.setAudioEnabled(not muted)

  if audioBtnRef and not audioBtnRef:isDestroyed() then
    audioBtnRef:setIcon(muted and '/images/topbuttons/button_mute_pressed' or '/images/topbuttons/button_mute_up')
  end
end

function M.applyMasterVolume(value, persist)
  local v = math.max(0, math.min(100, math.floor((tonumber(value) or 0) + 0.5)))
  applyGains(
    v,
    getNativeOpt('soundMusic', 100),
    getNativeOpt('soundAmbience', 100),
    getNativeOpt('soundItems', 100),
    getNativeOpt('soundEventVolume', 100),
    getNativeOpt('soundUI', 100)
  )

  if persist then
    if modules.client_options and modules.client_options.setOption then
      -- Ustawiamy bezposrednio w g_settings i synchronizujemy natywny stan, a potem wymuszamy poprawny gain dla 0%/1%
      g_settings.set('soundMaster', v)
      pcall(modules.client_options.setOption, 'soundMaster', v, true)
      -- Natywne action traktuje <=1 jako mute, wiec przy v==1 wymuszamy z powrotem wlaczone audio!
      if v == 1 then
        applyGains(
          1,
          getNativeOpt('soundMusic', 100),
          getNativeOpt('soundAmbience', 100),
          getNativeOpt('soundItems', 100),
          getNativeOpt('soundEventVolume', 100),
          getNativeOpt('soundUI', 100)
        )
      end
    else
      g_settings.set('soundMaster', v)
    end
  end
end

function M.captureBaseline()
  baselineAudio = {
    soundMaster = tonumber(getNativeOpt('soundMaster', 25)) or 25,
    soundMusic = tonumber(getNativeOpt('soundMusic', 100)) or 100,
    soundAmbience = tonumber(getNativeOpt('soundAmbience', 100)) or 100,
    soundItems = tonumber(getNativeOpt('soundItems', 100)) or 100,
    soundEventVolume = tonumber(getNativeOpt('soundEventVolume', 100)) or 100,
    soundUI = tonumber(getNativeOpt('soundUI', 100)) or 100,
  }
end

function M.previewAudio(draftGetter)
  if type(draftGetter) ~= 'function' then return end
  applyGains(
    draftGetter('soundMaster'),
    draftGetter('soundMusic'),
    draftGetter('soundAmbience'),
    draftGetter('soundItems'),
    draftGetter('soundEventVolume'),
    draftGetter('soundUI')
  )
end

function M.restoreBaseline()
  if not baselineAudio then return end
  applyGains(
    baselineAudio.soundMaster,
    baselineAudio.soundMusic,
    baselineAudio.soundAmbience,
    baselineAudio.soundItems,
    baselineAudio.soundEventVolume,
    baselineAudio.soundUI
  )
end

local function toggleMuteFixed()
  local cur = tonumber(getNativeOpt('soundMaster', 25)) or 0
  if cur <= 0 then
    local restore = tonumber(g_settings.getNumber('soundMasterLastVolume', 25)) or 25
    if restore <= 0 then restore = 25 end
    M.applyMasterVolume(restore, true)
  else
    g_settings.set('soundMasterLastVolume', cur)
    M.applyMasterVolume(0, true)
  end
  g_settings.save()
end

function M.init()
  if modules.client_topmenu and modules.client_topmenu.getButton then
    local btn = modules.client_topmenu.getButton('audioButton')
    if btn and not btn:isDestroyed() then
      audioBtnRef = btn
      origAudioBtnClick = btn.onClick
      btn.onClick = toggleMuteFixed
    end
  end
end

function M.terminate()
  if audioBtnRef and not audioBtnRef:isDestroyed() and origAudioBtnClick then
    audioBtnRef.onClick = origAudioBtnClick
  end
  audioBtnRef = nil
  origAudioBtnClick = nil
  baselineAudio = nil
end

return M
