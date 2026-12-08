--!strict
-- Late-game training pace (2026-11-27): `lune run tests/pacing/training [seeds] [hours]`.
-- Table 1, per zone: the median simulated player at its first landing in the zone (saved Power, training level, the
-- dumbbell tier it lifts) and the training levels ONE HOUR of pure lifting at that tier gives from there.
-- Table 2, per dumbbell tier: when it is bought (median), the Power then, and levels per hour of lifting it then.
-- "AFK" = no x2 taps; "taps" = the Sim's tapping (Sim.Behaviour.BoostTapShare, LevelPace.BoostFactor).
local process = require("@lune/process")
local Dumbbells = require("../../src/shared/Config/Dumbbells")
local LevelPace = require("./LevelPace")
local Sim = require("./Sim")
local TrainLevel = require("../../src/shared/Logic/TrainLevel")

local seeds = tonumber(process.args[1]) or 6
local hours = tonumber(process.args[2]) or 20

type Point = { T: number, Power: number, Mill: string }
local function at(timeline: { Point }, seconds: number): Point?
	for _, point in timeline do
		if point.T >= seconds then
			return point
		end
	end
	return nil
end
local function median(list: { Point }?): Point?
	if not list or #list == 0 then
		return nil
	end
	table.sort(list, function(a, b)
		return a.T < b.T
	end)
	return list[math.floor((#list + 1) / 2)]
end

local zones, tiers = {} :: { [number]: { Point } }, {} :: { [string]: { Point } }
for seed = 1, seeds do
	local run = Sim.Run(seed, hours * 3600)
	for zone = 2, 12 do
		local point = run.ZoneAt[zone] and at(run.Timeline, run.ZoneAt[zone])
		if point then
			zones[zone] = zones[zone] or {}
			table.insert(zones[zone], point)
		end
	end
	for _, e in run.Events do
		if e.Kind == "Dumbbell" then
			local point = at(run.Timeline, e.T)
			if point then
				tiers[e.Name] = tiers[e.Name] or {}
				table.insert(tiers[e.Name], point)
			end
		end
	end
end

local function row(label: string, point: Point, tier: number)
	print(
		string.format(
			"%-10s | %6.1f h | %10.4g | %4d | %-10s | %5.1f | %5.1f",
			label,
			point.T / 3600,
			point.Power,
			TrainLevel.Of(point.Power),
			Dumbbells.Tiers[tier].Id,
			LevelPace.LevelsPerHour(point.Power, tier, false),
			LevelPace.LevelsPerHour(point.Power, tier, true)
		)
	)
end
print(`{seeds} runs x {hours} h; levels per hour of lifting: AFK | with taps (x{LevelPace.BoostFactor()})`)
print("zone       | reached  |      Power | lvl  | lifts      | AFK/h | taps/h")
for zone = 2, 12 do
	local point = median(zones[zone])
	if point then
		row("zone " .. zone, point, Dumbbells.Index[point.Mill])
	end
end
print("bought     |          |            |      |            |       |")
for index, tier in Dumbbells.Tiers do
	local point = median(tiers[tier.Id])
	if point then
		row(tier.Id, point, index)
	end
end
