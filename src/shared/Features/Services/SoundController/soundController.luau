-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (volume table trimmed to Throw-Treats SFX names;
-- levels, rate limits, pitch jitter and slices from Config/Audio, bounded overlapping copies, playlist crossfade)
--
-- The one way the game plays a sound. Every sound is in one of two SoundGroups (Music / SFX, the Settings sliders).
-- PlaySFX(name, player?) server: plays on that player (or everyone); client: plays here. Rate limited per name
-- (Config/Audio Gap), fresh pitch each time (Pitch), overlapping copies when Overlap.
-- PlaySFXCopy(name, speed?, volumeScale?) a separate copy (bounded by Config/Audio.MaxCopies)
-- PlaySFXAt(name, part) the sound comes from a part in the world
-- SetLoop(name, playing) a looping SFX (wind); remembered across SFX on/off
-- PlayPlaylist(name) music playlist (AssetsIds/Sounds Music); a change crossfades (Config/Audio.Music)
local Debris = game:GetService("Debris")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Networker = require(ReplicatedStorage.Packages.Networker)

local Sounds = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Sounds)
local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local AudioLogic = require(ReplicatedStorage.Shared.Logic.Audio)

local SoundController = {}
local serverNetworker

local currentMusic: Sound? = nil
local currentPlaylist: string? = nil
local musicFade: Tween? = nil
local crossfade: RBXScriptConnection? = nil
local fadingOut: Sound? = nil

-- Settings scales (0..1) on top of the Config/Audio levels. The Settings window drives the SoundGroups instead
-- (Controllers/SettingsApply); these stay for code that mutes or scales directly.
local sfxScale = 1
local musicScale = 1
local musicEnabled = true
local sfxEnabled = true
local musicEndedConnection: RBXScriptConnection? = nil
local musicPlaylists: { [string]: { string } } = {}
local trackPlaylist: { [string]: string } = {} -- track name -> its playlist

local sfxInstances: { [string]: Sound } = {}
local musicInstances: { [string]: Sound } = {}
local spatialSounds = setmetatable({}, { __mode = "k" })
local random = Random.new()
local loopsWanted: { [string]: boolean } = {}
local lastPlayed: { [string]: number } = {}
local liveCopies = 0

-- Pool sounds are created at runtime and must never be saved into the place file.
-- In Studio edit mode (story previews, plugins) RunService:IsClient() is also true, so every
-- reload used to leave a full set of Sounds in SoundService; they were saved with the place,
-- some with Playing = true, and all of them fired at once when a player joined.
local POOL_ATTRIBUTE = "SoundControllerPool"

-- (Settings window): every sound of the game plays through one of two SoundGroups, so the Music and SFX
-- sliders are just the group volumes (Controllers/SettingsApply). Client only, created on first use, never saved.
local GROUP_NAMES = { Music = "MusicGroup", SFX = "SfxGroup" }
local groups: { [string]: SoundGroup } = {}

local function group(kind: string): SoundGroup
	local existing = groups[kind]
	if existing and existing.Parent then
		return existing
	end
	local name = GROUP_NAMES[kind] or GROUP_NAMES.SFX
	local found = SoundService:FindFirstChild(name)
	local soundGroup: SoundGroup
	if found and found:IsA("SoundGroup") then
		soundGroup = found
	else
		soundGroup = Instance.new("SoundGroup")
		soundGroup.Name = name
		soundGroup.Volume = 1
		soundGroup.Archivable = false
		soundGroup.Parent = SoundService
	end
	groups[kind] = soundGroup
	return soundGroup
end

local function entryOf(name: string): Audio.Entry?
	return Audio.Sfx[name]
end

-- Config/Audio level of an SFX (before the Settings scale).
local function levelOf(name: string): number
	return AudioLogic.Volume(Audio, entryOf(name))
end

local function trackTarget(name: string): number
	return if trackPlaylist[name] == Audio.Music.Event then Audio.Music.EventTarget else Audio.Music.CalmTarget
end

local function musicLevel(name: string): number
	return AudioLogic.MusicVolume(Audio, name, trackTarget(name)) * musicScale
end

local function applyRegion(sound: Sound, entry: Audio.Entry?)
	local region = entry and entry.Region
	if region and #region == 2 then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(region[1], region[1] + region[2])
	end
end

local function newSound(name: string, soundId: string, kind: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Archivable = false
	sound.SoundGroup = group(kind)
	sound:SetAttribute(POOL_ATTRIBUTE, true)
	return sound
end

local function initSounds()
	-- Drop pools left by an earlier require (story hot-reload in edit mode).
	for _, child in ipairs(SoundService:GetChildren()) do
		if child:IsA("Sound") and child:GetAttribute(POOL_ATTRIBUTE) then
			child:Destroy()
		end
	end
	for name, soundId in pairs(Sounds.SFX) do
		if type(soundId) == "string" and string.match(soundId, "^rbxassetid://%d+$") then
			local sound = newSound(name, soundId, "SFX")
			sound.Volume = levelOf(name) * sfxScale
			applyRegion(sound, entryOf(name))
			sound.Parent = SoundService
			sfxInstances[name] = sound
		end
	end
	for playlistName, tracks in pairs(Sounds.Music) do
		if type(tracks) == "table" then
			local list = {}
			for name, soundId in pairs(tracks) do
				if type(soundId) == "string" and string.match(soundId, "^rbxassetid://%d+$") then
					trackPlaylist[name] = playlistName
					local sound = newSound(name, soundId, "Music")
					sound.Volume = 0
					sound.Parent = SoundService
					musicInstances[name] = sound
					table.insert(list, name)
				end
			end
			table.sort(list)
			musicPlaylists[playlistName] = list
		end
	end

	local assets = {}
	for _, sound in sfxInstances do
		table.insert(assets, sound)
	end
	for _, sound in musicInstances do
		table.insert(assets, sound)
	end
	if #assets > 0 then
		task.spawn(function()
			ContentProvider:PreloadAsync(assets)
		end)
	end
end

if RunService:IsClient() then
	initSounds()
end

-- A separate Sound built from a pool template (templates are not Archivable, so Clone() gives nil). Bounded: at most
-- Audio.MaxCopies alive; each is destroyed when it ends or after Audio.CopyLifetime.
local function copyOf(template: Sound, name: string, playbackSpeed: number, volume: number, parent: Instance): Sound?
	if liveCopies >= Audio.MaxCopies then
		return nil
	end
	liveCopies += 1
	local sound = Instance.new("Sound")
	sound.Name = name .. "Copy"
	sound.SoundId = template.SoundId
	sound.SoundGroup = template.SoundGroup
	sound.PlaybackRegionsEnabled = template.PlaybackRegionsEnabled
	sound.PlaybackRegion = template.PlaybackRegion
	sound.PlaybackSpeed = playbackSpeed
	sound.Volume = volume
	sound.Archivable = false
	sound.Parent = parent
	local released = false
	local function release()
		if not released then
			released = true
			liveCopies -= 1
		end
		if sound.Parent then
			sound:Destroy()
		end
	end
	sound.Ended:Once(release)
	sound.Destroying:Once(release)
	task.delay(Audio.CopyLifetime, release)
	sound:Play()
	return sound
end

function SoundController:PlaySFX(soundName: string, player: Player?): Sound?
	if RunService:IsServer() then
		if not Sounds.SFX[soundName] then
			warn(`Unknown SFX: {soundName}`)
			return nil
		end
		if player then
			serverNetworker:fire(player, "PlaySFX", soundName)
		else
			serverNetworker:fireAll("PlaySFX", soundName)
		end
		return nil
	end
	if not sfxEnabled then
		return nil
	end
	local sound = sfxInstances[soundName]
	if not sound then
		warn(`Sound "{soundName}" was not found in category "SFX"`)
		return nil
	end
	local entry = entryOf(soundName)
	if not AudioLogic.Allow(lastPlayed, soundName, os.clock(), AudioLogic.Gap(Audio, entry)) then
		return nil -- rate limit: a burst of the same sound plays once
	end
	local pitch = AudioLogic.Pitch(entry, random:NextNumber())
	if entry and entry.Overlap and sound.IsPlaying then
		return copyOf(sound, soundName, pitch, sound.Volume, SoundService)
	end
	sound.PlaybackSpeed = pitch
	sound.TimePosition = if sound.PlaybackRegionsEnabled then sound.PlaybackRegion.Min else 0
	sound:Play()
	return sound
end

-- Plays a separate copy, so quick repeats overlap instead of restarting (e.g. coins landing one
-- after another), at its own pitch. Client only.
function SoundController:PlaySFXCopy(soundName: string, playbackSpeed: number?, volumeScale: number?): Sound?
	if not RunService:IsClient() or not sfxEnabled then
		return nil
	end
	local template = sfxInstances[soundName]
	if not template then
		warn(`Sound "{soundName}" was not found in category "SFX"`)
		return nil
	end
	return copyOf(template, soundName, playbackSpeed or 1, template.Volume * (volumeScale or 1), SoundService)
end

-- Plays one region (from `start`, `length` seconds) of a sound sprite, e.g. a case-opening cue (CaseSounds).
-- It follows the SFX settings like every other SFX: nothing plays while SFX is off, and the volume slider changes
-- it live. volumeScale multiplies the SFX volume; fadeIn (seconds) ramps it up for a cue started part-way in.
local regionSounds = setmetatable({}, { __mode = "k" }) :: { [Sound]: number }
local REGION_BASE = 0.5
function SoundController:PlayRegion(
	soundId: string,
	start: number,
	length: number,
	volumeScale: number?,
	playbackSpeed: number?,
	fadeIn: number?
): Sound?
	if not RunService:IsClient() or not sfxEnabled then
		return nil
	end
	local scale = volumeScale or 1
	local sound = Instance.new("Sound")
	sound.Name = "Region"
	sound.SoundId = soundId
	sound.SoundGroup = group("SFX")
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = NumberRange.new(start, start + length)
	sound.PlaybackSpeed = playbackSpeed or 1
	sound.Volume = if fadeIn and fadeIn > 0 then 0 else REGION_BASE * sfxScale * scale
	sound.Archivable = false
	sound.Parent = SoundService
	regionSounds[sound] = scale
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, length / (playbackSpeed or 1) + 2)
	sound:Play()
	if fadeIn and fadeIn > 0 then
		TweenService:Create(sound, TweenInfo.new(fadeIn), { Volume = REGION_BASE * sfxScale * scale }):Play()
	end
	return sound
end

-- The BasePart parent makes this sound originate in the world.
function SoundController:PlaySFXAt(soundName: string, source: BasePart): Sound?
	if not RunService:IsClient() or not sfxEnabled or not source:IsDescendantOf(workspace) then
		return nil
	end
	local template = sfxInstances[soundName]
	if not template then
		warn("Unknown spatial SFX: " .. soundName)
		return nil
	end
	local entry = entryOf(soundName)
	if not AudioLogic.Allow(lastPlayed, "@" .. soundName, os.clock(), AudioLogic.Gap(Audio, entry)) then
		return nil
	end
	local sound = copyOf(template, soundName, AudioLogic.Pitch(entry, random:NextNumber()), template.Volume, source)
	if sound then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 8
		sound.RollOffMaxDistance = 55
		spatialSounds[sound] = true
	end
	return sound
end

local function stopCrossfade()
	if crossfade then
		crossfade:Disconnect()
		crossfade = nil
	end
	if fadingOut then
		fadingOut:Stop()
		fadingOut = nil
	end
end

-- Starts track `soundName`. With a track already playing, the two crossfade over `fadeSeconds` (equal power,
-- Logic/Audio.Crossfade); else the new one fades in.
function SoundController:PlayMusic(soundName: string, looped: boolean?, fadeSeconds: number?)
	local sound = musicInstances[soundName]
	if not sound then
		warn(`Sound "{soundName}" was not found in category "Music"`)
		return
	end
	if musicFade then
		musicFade:Cancel()
		musicFade = nil
	end
	stopCrossfade()
	local old = if currentMusic and currentMusic ~= sound and currentMusic.IsPlaying then currentMusic else nil
	if currentMusic and currentMusic ~= sound and not old then
		currentMusic:Stop()
	end
	currentMusic = sound
	sound.Looped = looped ~= false
	sound.TimePosition = 0
	sound.Volume = 0
	if not musicEnabled then
		if old then
			old:Stop()
		end
		return
	end
	sound:Play()
	local seconds = fadeSeconds or 1.5
	local oldFrom = if old then old.Volume else 0
	fadingOut = old
	local started = os.clock()
	crossfade = RunService.Heartbeat:Connect(function()
		local alpha = if seconds > 0 then math.min((os.clock() - started) / seconds, 1) else 1
		local outGain, inGain = AudioLogic.Crossfade(alpha)
		sound.Volume = musicLevel(soundName) * inGain
		if old then
			old.Volume = oldFrom * outGain
		end
		if alpha >= 1 then
			if old and old ~= currentMusic then
				old:Stop()
			end
			fadingOut = nil
			if crossfade then
				crossfade:Disconnect()
				crossfade = nil
			end
		end
	end)
end

function SoundController:StopMusic()
	if musicFade then
		musicFade:Cancel()
		musicFade = nil
	end
	stopCrossfade()
	if musicEndedConnection then
		musicEndedConnection:Disconnect()
		musicEndedConnection = nil
	end
	currentPlaylist = nil
	if not currentMusic then
		return
	end
	currentMusic:Stop()
	currentMusic = nil
end

-- Plays a playlist in shuffled order (reshuffled when it runs out, never repeating the track that just ended). A call
-- for the playlist already playing does nothing; another one crossfades in over Config/Audio.Music.CrossfadeSeconds.
function SoundController:PlayPlaylist(category: string)
	if currentPlaylist == category and currentMusic then
		return
	end
	local playlist = musicPlaylists[category]
	if not playlist or #playlist == 0 then
		warn("No playable music in category: " .. category)
		return
	end
	if musicEndedConnection then
		musicEndedConnection:Disconnect()
		musicEndedConnection = nil
	end
	local fade = if currentMusic then Audio.Music.CrossfadeSeconds else 1.5
	currentPlaylist = category
	local order: { string } = {}
	local lastName: string? = nil
	local function reshuffle()
		order = table.clone(playlist)
		for i = #order, 2, -1 do
			local j = random:NextInteger(1, i)
			order[i], order[j] = order[j], order[i]
		end
		if #order > 1 and order[1] == lastName then
			order[1], order[#order] = order[#order], order[1]
		end
	end
	local function playNext()
		if currentPlaylist ~= category then
			return
		end
		if musicEndedConnection then
			musicEndedConnection:Disconnect()
		end
		if #order == 0 then
			reshuffle()
		end
		local name = table.remove(order, 1) :: string
		lastName = name
		musicEndedConnection = musicInstances[name].Ended:Connect(playNext)
		self:PlayMusic(name, false, fade)
		fade = 1.5
	end
	playNext()
end

function SoundController:GetCurrentPlaylist(): string?
	return currentPlaylist
end

-- Temporarily lowers the music (e.g. under a victory/defeat sting), then fades it back.
function SoundController:DuckMusic(duration: number, level: number?)
	local sound = currentMusic
	if not sound or not musicEnabled or crossfade then
		return
	end
	if musicFade then
		musicFade:Cancel()
	end
	local full = musicLevel(sound.Name)
	musicFade = TweenService:Create(sound, TweenInfo.new(0.3), { Volume = full * (level or 0.2) })
	musicFade:Play()
	task.delay(duration, function()
		if currentMusic ~= sound or not musicEnabled or crossfade then
			return
		end
		if musicFade then
			musicFade:Cancel()
		end
		musicFade = TweenService:Create(
			sound,
			TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Volume = musicLevel(sound.Name) }
		)
		musicFade:Play()
	end)
end

function SoundController:SetMusicEnabled(enabled: boolean)
	if musicEnabled == enabled then
		return
	end
	musicEnabled = enabled
	if currentMusic then
		if enabled then
			if musicFade then
				musicFade:Cancel()
			end
			currentMusic.Volume = 0
			currentMusic:Play()
			musicFade = TweenService:Create(
				currentMusic,
				TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = musicLevel(currentMusic.Name) }
			)
			musicFade:Play()
		else
			if musicFade then
				musicFade:Cancel()
				musicFade = nil
			end
			stopCrossfade()
			currentMusic:Pause()
		end
	end
end

function SoundController:SetSFXEnabled(enabled: boolean)
	sfxEnabled = enabled
	if not enabled then
		for sound in pairs(regionSounds) do
			if sound.Parent then
				sound:Stop()
			end
		end
	end
	for name, wanted in pairs(loopsWanted) do
		local sound = sfxInstances[name]
		if sound then
			if enabled and wanted then
				if not sound.IsPlaying then
					sound:Play()
				end
			else
				sound:Stop()
			end
		end
	end
end

-- Starts/stops a looping SFX (ambience, wind). Remembers the wish so turning SFX off and on again in settings
-- restores it.
function SoundController:SetLoop(soundName: string, playing: boolean)
	local sound = sfxInstances[soundName]
	if not sound then
		return
	end
	loopsWanted[soundName] = playing
	sound.Looped = true
	if playing and sfxEnabled then
		if not sound.IsPlaying then
			sound:Play()
		end
	else
		sound:Stop()
	end
end

-- volume is the 0..1 settings value.
function SoundController:SetSFXVolume(volume: number)
	sfxScale = math.clamp(volume, 0, 1)
	for name, sound in sfxInstances do
		sound.Volume = levelOf(name) * sfxScale
	end
	for sound in pairs(spatialSounds) do
		if sound.Parent then
			sound.Volume = levelOf((string.gsub(sound.Name, "Copy$", ""))) * sfxScale
		end
	end
	for sound, scale in pairs(regionSounds) do
		if sound.Parent then
			sound.Volume = REGION_BASE * sfxScale * scale
		end
	end
end

-- volume is the 0..1 settings value.
function SoundController:SetMusicVolume(volume: number)
	musicScale = math.clamp(volume, 0, 1)
	if currentMusic and not crossfade then
		if musicFade then
			musicFade:Cancel()
		end
		musicFade = TweenService:Create(currentMusic, TweenInfo.new(0.3), { Volume = musicLevel(currentMusic.Name) })
		musicFade:Play()
	end
end

-- The SoundGroup ("Music" or "SFX") a sound made outside this module joins, so the Settings sliders reach it too.
-- Client only.
function SoundController:Group(kind: string): SoundGroup
	return group(kind)
end

function SoundController:GetCurrentMusic(): Sound?
	return currentMusic
end

-- Server-confirmed actions play on the intended clients, not on server Sound objects.
if RunService:IsServer() then
	serverNetworker = Networker.server.new("SoundService", {}, {})
else
	task.spawn(function()
		local client = {}
		function client:PlaySFX(soundName)
			SoundController:PlaySFX(soundName)
		end
		Networker.client.new("SoundService", client)
	end)
end

return SoundController
