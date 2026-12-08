--!strict
-- Old vs new training levels: `lune run tests/pacing/levels [runs]` (default 20 seeded runs).
-- Throw distance comes from the saved Power only (Logic/ThrowMath), so it is the same for both curves.
local process = require("@lune/process")
local LevelPace = require("./LevelPace")
local Sim = require("./Sim")
local Throw = require("../../src/shared/Config/Throw")
local ThrowMath = require("../../src/shared/Logic/ThrowMath")
local TrainLevel = require("../../src/shared/Logic/TrainLevel")
local Treats = require("../../src/shared/Config/Treats")

local runs = tonumber(process.args[1]) or 20

print("min | median Power | normal throw studs (old = new) | zone | old level / Throw Power | new level / Throw Power")
for _, minutes in { 5, 15, 30, 60, 75 } do
	local powers = {}
	for seed = 1, runs do
		table.insert(powers, Sim.Run(seed, minutes * 60).Power)
	end
	local power = Sim.Median(powers)
	local distance = ThrowMath.Distance(power, 0.75, Treats.Default)
	local oldLevel = math.max(1, math.floor(ThrowMath.Level(power) + 1e-9))
	print(
		string.format(
			"%3d | %10.0f | %4.0f | %-12s | %3d / %3d | %3d / %3d",
			minutes,
			power,
			distance,
			ThrowMath.ZoneAt(distance).Name,
			oldLevel,
			oldLevel * Throw.Distance.StudsPerLevel,
			TrainLevel.Of(power),
			TrainLevel.ThrowPower(power)
		)
	)
end

print("level | old: reached at min, seconds of training | new: reached at min, seconds of training")
for _, level in { 1, 2, 5, 10, 20, 40, 60, 100, 120, 144 } do
	local oldSeconds, oldAt = LevelPace.Median(runs, 80, LevelPace.Curves.Old, level)
	local newSeconds, newAt = LevelPace.Median(runs, 80, LevelPace.Curves.New, level)
	local function cell(at: number, seconds: number): string
		return if at == math.huge then "not reached in 80 min" else string.format("%5.1f min, %6.1f s", at, seconds)
	end
	print(string.format("%5d | %s | %s", level, cell(oldAt, oldSeconds), cell(newAt, newSeconds)))
end
