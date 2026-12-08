--!strict
-- Training level pacing over the simulated session (tests/pacing/Sim.luau timeline). The simulated player lifts the
-- dumbbell tier it owns (Config/Dumbbells: PowerPerRep / RepInterval), so the seconds of training a level takes = the
-- Power it costs / that rate, unboosted (an x2 boost now and then only shortens it). A level reached in a round is priced at the rate the
-- player had at the START of that round (the slower one when they upgraded in between).
local Sim = require("./Sim")
local ThrowMath = require("../../src/shared/Logic/ThrowMath")
local TrainLevel = require("../../src/shared/Logic/TrainLevel")
local DumbbellLogic = require("../../src/shared/Logic/Dumbbells")
local Dumbbells = require("../../src/shared/Config/Dumbbells")

local LevelPace = {}

-- Power at which a level starts: the old curve (#74 to 2026-11-25: one level per throw level) and the current one.
LevelPace.Curves = {
	Old = function(level: number): number
		return ThrowMath.PowerFor(level)
	end,
	New = function(level: number): number
		return TrainLevel.PowerFor(level)
	end,
}

local byId: { [string]: Dumbbells.Tier } = {}
for _, tier in Dumbbells.Tiers do
	byId[tier.Id] = tier
end

local function rate(id: string): number
	local tier = byId[id]
	return tier.PowerPerRep / tier.RepInterval
end

-- Seconds of training level `level` takes in one simulated run, and the minute the run reaches it (nil, nil when
-- the run does not reach the level's start).
function LevelPace.Seconds(
	timeline: { { T: number, Power: number, Mill: string } },
	powerFor: (number) -> number,
	level: number
): (number?, number?)
	local from, to = powerFor(level), powerFor(level + 1)
	local mill = Dumbbells.Tiers[Dumbbells.StartTier].Id
	for _, sample in timeline do
		if sample.Power >= from then
			return (to - from) / rate(mill), sample.T / 60
		end
		mill = sample.Mill
	end
	return nil, nil
end

-- Median over `runs` seeds of the seconds a level takes and the minute it is reached (math.huge if most runs never
-- get there within `minutes`).
function LevelPace.Median(runs: number, minutes: number, powerFor: (number) -> number, level: number): (number, number)
	local seconds, at = {}, {}
	for seed = 1, runs do
		local s, m = LevelPace.Seconds(Sim.Run(seed, minutes * 60).Timeline, powerFor, level)
		table.insert(seconds, s or math.huge)
		table.insert(at, m or math.huge)
	end
	return Sim.Median(seconds), Sim.Median(at)
end

-- Average gain factor of the x2 boost for a player who taps Sim.Behaviour.BoostTapShare of the offers: an offer every
-- Boost.CooldownMin..Max s (mean), tapped after BoostReactSeconds, then DurationSeconds at Multiplier rep speed AND
-- gain (Multiplier^2 power per second); an untapped offer waits ButtonLifetime.
function LevelPace.BoostFactor(): number
	local boost, b = Dumbbells.Boost, Sim.Behaviour
	local cooldown = (boost.CooldownMin + boost.CooldownMax) / 2
	local tapped, missed = b.BoostTapShare, 1 - b.BoostTapShare
	local plain = cooldown + tapped * b.BoostReactSeconds + missed * boost.ButtonLifetime
	local boosted = tapped * boost.DurationSeconds
	return (plain + boosted * boost.Multiplier ^ 2) / (plain + boosted)
end

-- Fractional training level of a saved Power (level + the share of it done).
function LevelPace.Exact(power: number): number
	local level, into, need = TrainLevel.Progress(power)
	return level + into / need
end

-- Training levels `seconds` (default one hour) of lifting tier `tier` (index) give from `power`, rep by rep with the
-- real Logic/Dumbbells.Gain (the top tier's floor included), without or with the Sim's tapping (taps = the reps
-- come BoostFactor times as fast on average).
function LevelPace.LevelsPerHour(power: number, tier: number, taps: boolean, seconds: number?): number
	local interval = Dumbbells.Tiers[tier].RepInterval / (if taps then LevelPace.BoostFactor() else 1)
	local after = power
	for _ = 1, math.floor((seconds or 3600) / interval) do
		after += DumbbellLogic.Gain(tier, 1, false, after)
	end
	return LevelPace.Exact(after) - LevelPace.Exact(power)
end

return LevelPace
