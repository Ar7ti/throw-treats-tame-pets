--!strict
-- Training progress as Level + XP (#74, rebalanced 2026-11-25): the saved Power is the source of truth, XP is it x
-- Progress.XpPerPower, levels are shrinking steps (FirstStuds -> MinStuds) of the throw's Throw Power. Nobody's throw
-- changes.
local T = require("./T")
local LevelPace = require("./pacing/LevelPace")
local Sim = require("./pacing/Sim")
local Dumbbells = require("../src/shared/Config/Dumbbells")
local Throw = require("../src/shared/Config/Throw")
local Treats = require("../src/shared/Config/Treats")
local Format = require("../src/shared/Logic/Format")
local Meter = require("../src/shared/Logic/Meter")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local TrainLevel = require("../src/shared/Logic/TrainLevel")

local STUDS = Throw.Distance.StudsPerLevel
local PROGRESS = Dumbbells.Progress

T.test("TrainLevel.Of: level 1 at zero, a whole number, exactly at every threshold, junk is level 1", function()
	T.eq(TrainLevel.Of(0), 1, "a new player is level 1")
	T.eq(TrainLevel.Of(-50), 1, "negative")
	T.eq(TrainLevel.Of(0 / 0), 1, "NaN")
	T.eq(TrainLevel.Of("12" :: any), 1, "not a number")
	T.eq(TrainLevel.Of(nil), 1, "nil")
	T.ok(TrainLevel.Of(math.huge) >= 1 and TrainLevel.Of(math.huge) < 1e5, "infinity stays finite")
	T.eq(TrainLevel.PowerFor(1), 0, "level 1 starts at zero Power")
	for level = 1, 1000 do
		local threshold = TrainLevel.PowerFor(level)
		T.eq(TrainLevel.Of(threshold), level, "the threshold of level " .. level .. " is that level")
		if level > 1 then
			T.eq(TrainLevel.Of(threshold * (1 - 1e-6)), level - 1, "just under it is the level before")
		end
	end
end)

T.test("TrainLevel.Progress: XP into the level and the XP it needs; every level needs more XP", function()
	local level, xp, need = TrainLevel.Progress(0)
	T.eq(level, 1, "level 1")
	T.near(xp, 0, 1e-9, "nothing done")
	T.near(need, TrainLevel.Xp(TrainLevel.PowerFor(2)), 1e-9, "level 1 needs the XP of level 2")
	local previous = 0
	for n = 1, 800 do
		local from, to = TrainLevel.PowerFor(n), TrainLevel.PowerFor(n + 1)
		local middle = from + (to - from) * 0.25
		local l, done, all = TrainLevel.Progress(middle)
		T.eq(l, n, "a quarter into level " .. n)
		T.near(done / all, 0.25, 1e-6, "a quarter done")
		T.near(all, (to - from) * Dumbbells.Progress.XpPerPower, all * 1e-9, "the bar is in XP units")
		T.ok(all > previous, "every level needs more XP than the last")
		previous = all
	end
	local _, done, all = TrainLevel.Progress(123456.789)
	T.ok(done >= 0 and done <= all, "the bar is never under 0 or over full")
end)

T.test("TrainLevel: Throw Power is whole studs, smaller per level later, never more than the throw gives", function()
	T.ok(PROGRESS.FirstStuds < STUDS, "a level gives less Throw Power than a throw level (finer levels, 2026-11-25)")
	T.ok(PROGRESS.MinStuds >= 1 and PROGRESS.MinStuds <= PROGRESS.FirstStuds, "every level gives at least +1")
	T.ok(
		PROGRESS.StepDecay < 1
			and PROGRESS.StepDecay * math.exp(Throw.Level.LevelGrowth / STUDS) ^ PROGRESS.MinStuds > 1,
		"steps shrink slower than the XP per stud grows (so every level still costs more XP)"
	)
	T.eq(TrainLevel.ThrowPower(0), STUDS, "level 1 shows the studs of throw level 1, as before")
	local previousStep = math.huge
	for level = 1, 2000 do
		local exact = STUDS * ThrowMath.Level(TrainLevel.PowerFor(level))
		local shown = TrainLevel.ThrowPower(TrainLevel.PowerFor(level))
		T.eq(shown, math.floor(shown), "whole studs at level " .. level)
		T.ok(shown <= exact + 1e-6 and shown > exact - 1, "the HUD shows the throw's studs, rounded down: " .. level)
		local step = STUDS
			* (ThrowMath.Level(TrainLevel.PowerFor(level + 1)) - ThrowMath.Level(TrainLevel.PowerFor(level)))
		T.ok(
			step <= previousStep + 1e-6 and step >= PROGRESS.MinStuds - 1e-6,
			"a level never gives more than the one before"
		)
		previousStep = step
	end
	for _, saved in { 0, 9.9, 37, 1023, 99999, 250000, 4.2e9 } do
		local exact = STUDS * ThrowMath.Level(saved)
		local shown = TrainLevel.ThrowPower(saved)
		T.ok(shown <= exact + 1e-6, "the HUD never promises more than the throw: " .. saved)
		T.ok(shown > exact - PROGRESS.FirstStuds - 1, "and lags it by less than one level: " .. saved)
	end
end)

T.test("TrainLevel.Gained: levels and Throw Power of one XP grant; throw distance is untouched", function()
	local levels, power = TrainLevel.Gained(0, 1e-3)
	T.ok(levels == 0 and power == 0, "inside a level: no level-up")
	levels, power = TrainLevel.Gained(TrainLevel.PowerFor(2) - 1, TrainLevel.PowerFor(2))
	T.ok(
		levels == 1 and power == TrainLevel.ThrowPower(TrainLevel.PowerFor(2)) - STUDS,
		"over one threshold: one level"
	)
	T.ok(power >= 1, "a level-up always shows Throw Power +1 or more")
	levels, power = TrainLevel.Gained(0, TrainLevel.PowerFor(7) + 1e-6)
	T.ok(levels == 6 and power == TrainLevel.ThrowPower(TrainLevel.PowerFor(7)) - STUDS, "several levels at once")
	levels, power = TrainLevel.Gained(500, 100)
	T.ok(levels == 0 and power == 0, "never negative")
	for level = 1, 2000 do
		local _, gain = TrainLevel.Gained(TrainLevel.PowerFor(level), TrainLevel.PowerFor(level + 1))
		T.ok(gain >= 1 and gain <= math.ceil(PROGRESS.FirstStuds), "level " .. level .. " gives +" .. gain)
	end
	-- every rep of every tier: the level never goes down and never jumps by more than the XP explains
	for _, tier in Dumbbells.Tiers do
		local xp = 0
		local level = TrainLevel.Of(xp)
		for _ = 1, 400 do
			local gained = TrainLevel.Gained(xp, xp + tier.PowerPerRep)
			xp += tier.PowerPerRep
			T.eq(TrainLevel.Of(xp), level + gained, tier.Id .. ": Gained matches the level change")
			level += gained
		end
	end
end)

T.test("TrainLevel: an existing save keeps its throw; its level is recomputed, nothing migrated", function()
	-- [2026-11-25] the old level was floor(throw level) with Throw Power 5 per level; the throw itself never used it
	for _, saved in { 0, 37, 1584, 12302, 250325, 4.2e9 } do
		local level = 1 + math.log(1 + saved / Throw.Level.LevelPower) / Throw.Level.LevelGrowth
		T.near(ThrowMath.Level(saved), level, 1e-9, "the throw level of saved Power " .. saved)
		T.near(
			ThrowMath.Distance(saved, 0.75, Treats.Default),
			math.min(
				(Throw.Distance.BaseDistance + STUDS * level)
					* Meter.Multiplier(0.75)
					* Treats.ById[Treats.Default].DistanceMultiplier,
				Throw.Distance.MaxDistance
			),
			1e-6,
			"a normal throw of saved Power " .. saved .. " lands where it did"
		)
		local oldThrowPower = math.max(1, math.floor(level + 1e-9)) * STUDS
		T.ok(
			math.abs(TrainLevel.ThrowPower(saved) - oldThrowPower) < STUDS,
			"the HUD Throw Power stays within a few studs of the old one: " .. saved
		)
	end
	-- the 75-minute player of the pacing sim: Power 250,325 = old level 58 (Throw Power 290) -> level 140 (289)
	T.eq(TrainLevel.Of(250325), 140, "a big save maps to a sensible level")
	T.eq(TrainLevel.ThrowPower(250325), 289, "with the same Throw Power to a stud")
	T.eq(math.floor(ThrowMath.Distance(250325, 0.75, Treats.Default)), 321, "and the same 321-stud normal throw")
end)

T.test("TrainLevel: a rep shows XP x XpPerPower; the XP number grew, the Power it adds did not", function()
	local scale = Dumbbells.Progress.XpPerPower
	T.ok(scale >= 5 and scale == math.floor(scale), "XP per Power is a whole multiplier >= 5")
	for _, tier in Dumbbells.Tiers do
		T.eq(Dumbbells.Xp(tier.PowerPerRep), tier.PowerPerRep * scale, tier.Id .. ": XP per rep")
		T.eq(TrainLevel.Xp(tier.PowerPerRep), Dumbbells.Xp(tier.PowerPerRep), tier.Id .. ": same in Logic")
	end
	T.eq(Dumbbells.Xp(Dumbbells.Tiers[1].PowerPerRep), 20, "the first dumbbell shows +20 XP")
end)

-- Pacing (tests/pacing/LevelPace: the simulated player's Power per second = the dumbbell tier at the same price,
-- unboosted). Owner ask 2026-11-25: early a LEVEL UP every 5-10 s, later slower but never boring.
T.test("TrainLevel pacing: first level 5-10 s, no level over ~90 s of training in the first 75 min", function()
	local first = TrainLevel.PowerFor(2) / (Dumbbells.Tiers[1].PowerPerRep / Dumbbells.Tiers[1].RepInterval)
	T.ok(first >= 5 and first <= 10, `level 1 takes {first} s on the first dumbbell`)
	local worst = {}
	for seed = 1, 10 do
		local timeline = Sim.Run(seed, 75 * 60).Timeline
		local most = 0
		for level = 1, 1000 do
			local seconds, at = LevelPace.Seconds(timeline, LevelPace.Curves.New, level)
			if not seconds or not at or at > 75 then
				break
			end
			most = math.max(most, seconds)
		end
		T.ok(most <= 90, `seed {seed}: slowest level {most} s`)
		table.insert(worst, most)
	end
	local median = Sim.Median(worst)
	print(string.format("    slowest level in the first 75 min: median %.0f s of training", median))
	T.ok(median <= 90, `median slowest level {median} s`)
end)

T.test("Format.Commas / Xp: every digit with separators, short above a million", function()
	T.eq(Format.Commas(0), "0", "zero")
	T.eq(Format.Commas(7), "7", "one digit")
	T.eq(Format.Commas(999), "999", "three digits")
	T.eq(Format.Commas(1000), "1,000", "a thousand")
	T.eq(Format.Commas(7223), "7,223", "the reference bar")
	T.eq(Format.Commas(28649), "28,649", "the reference bar")
	T.eq(Format.Commas(123456), "123,456", "six digits")
	T.eq(Format.Commas(1234567), "1,234,567", "seven digits")
	T.eq(Format.Commas(-4096), "-4,096", "negative")
	T.eq(Format.Commas(4096.9), "4,096", "whole numbers only")
	T.eq(Format.Xp(8192), "8,192", "XP per rep as in the reference")
	T.eq(Format.Xp(999999), "999,999", "just under a million")
	T.eq(Format.Xp(4200000), "4.2M", "short above")
end)
