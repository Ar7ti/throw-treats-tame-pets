--!strict
-- Sound mix maths, pure: used by Features/Services/SoundController and Controllers/Music, tested by
-- tests/Audio.spec. Numbers: Config/Audio.

local AudioLogic = {}

-- Volume of one Config/Audio.Sfx entry: its class (or own) loudness target over its measured RMS, clamped.
function AudioLogic.Volume(config: any, entry: any): number
	if type(entry) ~= "table" or type(entry.Rms) ~= "number" or entry.Rms <= 0 then
		return 0.5
	end
	local target = entry.Target or config.Targets[entry.Class] or config.Targets.Sfx
	return math.clamp(target / entry.Rms, config.MinVolume, config.MaxVolume)
end

-- Volume of a music track (by name) in a playlist that aims at `target`.
function AudioLogic.MusicVolume(config: any, trackName: string, target: number): number
	local rms = config.Music.Rms[trackName]
	if type(rms) ~= "number" or rms <= 0 then
		return math.clamp(target / 0.1, config.MinVolume, config.MaxVolume)
	end
	return math.clamp(target / rms, config.MinVolume, config.MaxVolume)
end

-- Rate limit: true (and remembers `now`) when `key` last played at least `gap` seconds ago.
function AudioLogic.Allow(times: { [string]: number }, key: string, now: number, gap: number): boolean
	local last = times[key]
	if last ~= nil and now - last < gap then
		return false
	end
	times[key] = now
	return true
end

-- Gap of an entry (DefaultGap when it has none).
function AudioLogic.Gap(config: any, entry: any): number
	if type(entry) == "table" and type(entry.Gap) == "number" then
		return entry.Gap
	end
	return config.DefaultGap
end

-- PlaybackSpeed for one play: `roll` (0..1, e.g. Random:NextNumber()) mapped into the entry's Pitch range; 1 without.
function AudioLogic.Pitch(entry: any, roll: number): number
	local range = if type(entry) == "table" then entry.Pitch else nil
	if type(range) ~= "table" or #range ~= 2 then
		return 1
	end
	return range[1] + (range[2] - range[1]) * math.clamp(roll, 0, 1)
end

-- The weather id that is running at `now` from the server-published attributes, or "" (Controllers/Weather rule).
function AudioLogic.ActiveWeather(id: any, startsAt: any, endsAt: any, now: number): string
	if type(id) == "string" and type(startsAt) == "number" and type(endsAt) == "number" then
		if now >= startsAt and now < endsAt then
			return id
		end
	end
	return ""
end

-- Playlist for the active weather: Event while an event of EventWeather runs, else Calm.
function AudioLogic.Playlist(config: any, activeWeather: string): string
	if activeWeather ~= "" and config.Music.EventWeather[activeWeather] then
		return config.Music.Event
	end
	return config.Music.Calm
end

-- Crossfade gains at `alpha` (0..1): the old track's and the new track's share of their full volume. Equal-power,
-- so the mix does not dip in the middle.
function AudioLogic.Crossfade(alpha: number): (number, number)
	local a = math.clamp(alpha, 0, 1)
	return math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
end

-- Reveal sound for the best of several pets (egg hatch): the highest rank wins; a TopMutation pet plays the top
-- sting. `pets` = { { Rank = n?, Mutation = s? } }. Same rules table as Config/Juice.ThrowSounds.
function AudioLogic.BestReveal(rules: any, pets: { { Rank: number?, Mutation: string? } }): string
	local best = 1
	for _, pet in pets do
		if pet.Mutation ~= nil and pet.Mutation == rules.TopMutation then
			return rules.Reveal[1].Sound
		end
		best = math.max(best, pet.Rank or 1)
	end
	for _, rule in rules.Reveal do
		if best >= rule.MinRank then
			return rule.Sound
		end
	end
	return rules.Reveal[#rules.Reveal].Sound
end

return AudioLogic
