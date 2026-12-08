--!strict
-- the sound mix (Config/Audio + Logic/Audio) and the wiring rules: every sound the game names exists,
-- is levelled and rate limited, the reveal ladder only gets bigger, music crossfades between a calm and an event
-- playlist, and no script makes its own Sound instance outside the soundController.
local fs = require("@lune/fs")
local T = require("./T")
local Audio = require("../src/shared/Config/Audio")
local AudioLogic = require("../src/shared/Logic/Audio")
local Sounds = require("../src/shared/Source/Game/AssetsIds/Sounds")
local Juice = require("../src/shared/Config/Juice")
local Rarities = require("../src/shared/Config/Rarities")

local function isId(id: any): boolean
	return type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil
end

T.test("Audio: every SFX id has a mix entry and every mix entry has an id", function()
	for name, id in Sounds.SFX do
		T.ok(isId(id), `{name}: id {tostring(id)}`)
		T.ok(Audio.Sfx[name] ~= nil, `{name}: no Config/Audio.Sfx entry`)
	end
	for name in Audio.Sfx do
		T.ok(Sounds.SFX[name] ~= nil, `{name}: Config/Audio entry without an id`)
	end
end)

T.test("Audio: every sound is levelled to its target without hitting the clamp", function()
	for name, entry in Audio.Sfx do
		T.ok(Audio.Targets[entry.Class] ~= nil, `{name}: class {entry.Class}`)
		T.ok(entry.Rms > 0 and entry.Rms <= 1, `{name}: Rms`)
		local volume = AudioLogic.Volume(Audio, entry)
		local target = entry.Target or Audio.Targets[entry.Class]
		T.near(volume * entry.Rms, target, 1e-9, `{name}: levelled loudness`)
		T.ok(volume >= Audio.MinVolume and volume <= Audio.MaxVolume, `{name}: volume {volume} in range`)
		T.ok(Audio.MaxVolume <= 10, "Sound.Volume tops out at 10")
	end
	T.eq(AudioLogic.Volume(Audio, nil), 0.5, "unknown sound: a safe middle volume")
end)

T.test("Audio: classes stack hover < UI < gameplay < stings, music and wind sit under gameplay", function()
	local t = Audio.Targets
	T.ok(t.Hover < t.Ui and t.Ui < t.Sfx and t.Sfx < t.Sting, "class order")
	T.ok(t.Ambience < t.Sfx, "wind under gameplay")
	T.ok(Audio.Music.CalmTarget < t.Sfx and Audio.Music.EventTarget < t.Sting, "music is a bed")
	T.ok(Audio.Music.CalmTarget <= Audio.Music.EventTarget, "event music a little livelier")
end)

T.test("Audio: rate limits bound every sound; repeated ones get pitch variation", function()
	for name, entry in Audio.Sfx do
		local gap = AudioLogic.Gap(Audio, entry)
		T.ok(gap > 0, `{name}: gap`)
		if entry.Overlap then
			T.ok(entry.Gap ~= nil and entry.Gap >= 0.08, `{name}: overlapping copies need their own gap`)
			T.ok(entry.Pitch ~= nil, `{name}: overlapping repeats need pitch variation`)
		end
		if entry.Pitch then
			T.ok(entry.Pitch[1] > 0.5 and entry.Pitch[1] <= entry.Pitch[2] and entry.Pitch[2] < 2, `{name}: pitch`)
		end
		if entry.Region then
			T.ok(entry.Region[1] >= 0 and entry.Region[2] > 0, `{name}: region`)
		end
	end
	for _, name in { "CoinCollect", "DumbbellRep", "PetPop", "PetPlace", "MoneySound", "UiClick" } do
		T.ok(Audio.Sfx[name].Pitch ~= nil, `{name}: repeated sound without pitch variation`)
	end
	T.ok(Audio.MaxCopies >= 4 and Audio.MaxCopies <= 16, "copies bounded")
	T.ok(Audio.CopyLifetime > 0 and Audio.CopyLifetime <= 10, "copies die")
end)

T.test("Audio.Allow: a burst of one sound plays once per gap, other sounds are independent", function()
	local times = {}
	T.eq(AudioLogic.Allow(times, "CoinCollect", 10, 0.1), true, "first")
	T.eq(AudioLogic.Allow(times, "CoinCollect", 10.05, 0.1), false, "too soon")
	T.eq(AudioLogic.Allow(times, "UiClick", 10.05, 0.1), true, "another sound")
	T.eq(AudioLogic.Allow(times, "CoinCollect", 10.11, 0.1), true, "after the gap")
	local played = 0
	for i = 0, 99 do
		if AudioLogic.Allow(times, "Spam", 20 + i * 0.01, 0.095) then
			played += 1
		end
	end
	T.eq(played, 10, "100 calls in a second, gap 0.1 -> 10 plays")
end)

T.test("Audio.Pitch: inside the entry's range, 1 without one", function()
	local entry = Audio.Sfx.CoinCollect
	T.near(AudioLogic.Pitch(entry, 0), entry.Pitch[1], 1e-9, "low")
	T.near(AudioLogic.Pitch(entry, 1), entry.Pitch[2], 1e-9, "high")
	T.near(AudioLogic.Pitch(entry, 2), entry.Pitch[2], 1e-9, "clamped")
	T.eq(AudioLogic.Pitch(Audio.Sfx.WindowClose, 0.3), 1, "no range")
	T.eq(AudioLogic.Pitch(nil, 0.3), 1, "unknown")
end)

T.test("Audio: the reveal ladder has one sting per rarity and each is louder than the one below", function()
	local rules = Juice.ThrowSounds
	local previous = 0
	local seen = {}
	for rank = 1, #Rarities.List do
		local name = AudioLogic.BestReveal(rules, { { Rank = rank } })
		T.ok(seen[name] == nil, `rank {rank}: {name} reused`)
		seen[name] = true
		local entry = Audio.Sfx[name]
		T.ok(entry ~= nil, `rank {rank}: {name} has no mix entry`)
		local loudness = AudioLogic.Volume(Audio, entry) * entry.Rms
		T.ok(loudness > previous, `rank {rank}: {name} louder than the rank below`)
		previous = loudness
	end
	T.eq(AudioLogic.BestReveal(rules, { { Rank = 1 }, { Rank = 5 }, { Rank = 2 } }), "RevealLegendary", "best pet wins")
	T.eq(AudioLogic.BestReveal(rules, { { Rank = 1, Mutation = rules.TopMutation } }), "RevealSecret", "Rainbow")
	T.eq(AudioLogic.BestReveal(rules, {}), "RevealCommon", "empty")
end)

T.test("Audio: calm music outside events, upbeat during one, equal-power crossfade", function()
	T.eq(AudioLogic.ActiveWeather("Blizzard", 100, 200, 150), "Blizzard", "running")
	T.eq(AudioLogic.ActiveWeather("Blizzard", 100, 200, 200), "", "ended")
	T.eq(AudioLogic.ActiveWeather("Blizzard", 100, 200, 99), "", "not yet")
	T.eq(AudioLogic.ActiveWeather(nil, 100, 200, 150), "", "no id")
	T.eq(AudioLogic.Playlist(Audio, ""), Audio.Music.Calm, "calm")
	T.eq(AudioLogic.Playlist(Audio, "Blizzard"), Audio.Music.Event, "event")
	T.eq(AudioLogic.Playlist(Audio, "SomethingNew"), Audio.Music.Calm, "unknown weather stays calm")
	local Events = require("../src/shared/Config/Events")
	for _, id in Events.Order do
		T.eq(Audio.Music.EventWeather[id], true, `{id} switches to the event playlist`)
	end
	local outStart, inStart = AudioLogic.Crossfade(0)
	local outEnd, inEnd = AudioLogic.Crossfade(1)
	T.near(outStart, 1, 1e-9, "old full at start")
	T.near(inStart, 0, 1e-9, "new silent at start")
	T.near(outEnd, 0, 1e-9, "old silent at end")
	T.near(inEnd, 1, 1e-9, "new full at end")
	for step = 0, 10 do
		local a, b = AudioLogic.Crossfade(step / 10)
		T.near(a * a + b * b, 1, 1e-9, "equal power, no dip")
	end
	T.ok(Audio.Music.CrossfadeSeconds >= 1 and Audio.Music.CrossfadeSeconds <= 5, "crossfade length")
	for _, playlist in { Audio.Music.Calm, Audio.Music.Event } do
		local tracks = Sounds.Music[playlist]
		T.ok(type(tracks) == "table", `{playlist}: playlist exists`)
		local count = 0
		for name, id in tracks do
			count += 1
			T.ok(isId(id), `{name}: id`)
			T.ok(type(Audio.Music.Rms[name]) == "number", `{name}: measured Rms`)
			local volume = AudioLogic.MusicVolume(Audio, name, Audio.Music.CalmTarget)
			T.ok(volume >= Audio.MinVolume and volume <= Audio.MaxVolume, `{name}: volume`)
		end
		T.ok(count >= 2, `{playlist}: at least two tracks`)
	end
end)

T.test("Audio: every sound a Config names exists", function()
	local Throw = require("../src/shared/Config/Throw")
	local Dumbbells = require("../src/shared/Config/Dumbbells")
	local Plot = require("../src/shared/Config/Plot")
	local UpgradeSigns = require("../src/shared/Config/UpgradeSigns")
	local Events = require("../src/shared/Config/Events")
	local Animals = require("../src/shared/Config/Animals")
	local FlightRewards = require("../src/shared/Config/FlightRewards")
	local Advent = require("../src/shared/Config/Advent")
	local names = {
		Juice.ToastSounds.Success,
		Juice.ToastSounds.Info,
		Juice.WorldPop.Sound,
		Juice.Held.Sound,
		Juice.Coins.Sound,
		Juice.PopIn.OpenSound,
		Juice.PopIn.CloseSound,
		Juice.ThrowSounds.Charge,
		Juice.ThrowSounds.Whoosh,
		Juice.ThrowSounds.Land,
		Juice.ThrowSounds.Flake,
		Juice.ThrowSounds.EggShake,
		Throw.Gift.Sounds.Shake,
		Throw.Gift.Sounds.Pop,
		Throw.Gift.Sounds.Open,
		Throw.Gift.Celebrate.Sound,
		Throw.Gift.Landing.BigSound,
		Dumbbells.Sounds.Purchase,
		Dumbbells.Sounds.OfferAppears,
		Dumbbells.Sounds.BoostStarts,
		Dumbbells.Sounds.Rep,
		Dumbbells.LevelUp.Sound,
		Dumbbells.Banner.Sound,
		Plot.SlotShop.Sound,
		UpgradeSigns.Sounds.Press,
		UpgradeSigns.Sounds.Short,
		Events.Visual.BlizzardWindSound,
		Events.Visual.BreezeWindSound,
		Events.Visual.StartSound,
		Events.Visual.AuroraSound,
		Animals.SellWindow.Sound,
		FlightRewards.Look.Sounds.Coins,
		FlightRewards.Look.Sounds.Food,
		FlightRewards.Look.Sounds.Potion,
		Advent.OpenSound,
	}
	for _, rule in Juice.ThrowSounds.Reveal do
		table.insert(names, rule.Sound)
	end
	for _, name in Audio.Server do
		table.insert(names, name)
	end
	for index, name in names do
		T.ok(type(name) == "string" and (name == "" or Sounds.SFX[name] ~= nil), `#{index}: {tostring(name)}`)
	end
end)

T.test("Audio: the audit table covers every listed event with a real sound or a reason", function()
	T.ok(#Audio.Cues >= 40, "audit size")
	for _, cue in Audio.Cues do
		if cue.Sound == "" then
			T.ok(type(cue.Why) == "string" and cue.Why ~= "", `{cue.Event}: silent without a reason`)
		elseif cue.Kind == "Music" then
			T.ok(Sounds.Music[cue.Sound] ~= nil, `{cue.Event}: playlist {cue.Sound}`)
		else
			T.ok(Sounds.SFX[cue.Sound] ~= nil, `{cue.Event}: {cue.Sound}`)
		end
	end
end)

-- "Wire them through soundController only (no stray Sound instances)": only the soundController creates Sounds.
local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path, out)
		elseif string.match(name, "%.luau$") then
			table.insert(out, path)
		end
	end
end

T.test("Audio: no script outside the soundController creates its own Sound", function()
	local files = {}
	walk("src", files)
	T.ok(#files > 50, "source tree found")
	local allowed = "src/shared/Features/Services/SoundController/soundController.luau"
	for _, path in files do
		local source = fs.readFile(path)
		if path ~= allowed then
			T.ok(string.find(source, 'Instance.new("Sound")', 1, true) == nil, `{path} makes a Sound`)
			T.ok(string.find(source, "rbxasset://sounds/", 1, true) == nil, `{path} plays a built-in sound file`)
		end
	end
end)

T.test("Audio: no sleigh bells, pet-model loops off by default", function()
	local bells = "rbxassetid://9114826043" -- Horse Bells Sleigh Shaking Movement 2
	for name, id in Sounds.SFX do
		T.ok(id ~= bells, `{name} plays the sleigh bells`)
	end
	T.ok(type(Audio.PetSounds.GroupName) == "string" and Audio.PetSounds.GroupName ~= "", "pet sound group name")
	T.ok(Audio.PetSounds.Volume >= 0 and Audio.PetSounds.Volume <= 1, "pet sound volume 0..1")
	T.eq(Audio.PetSounds.Volume, 0, "pet jingles are off")
end)
