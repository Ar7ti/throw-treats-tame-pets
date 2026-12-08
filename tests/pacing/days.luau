--!strict
-- Wall-clock pacing per day profile (economy v3, Sim.Profiles): `lune run tests/pacing/days [profile] [days] [seeds]`.
-- Without a profile name it prints every profile. Hours = WALL-clock hours from the first join (median of the seeds).
local process = require("@lune/process")
local Dumbbells = require("../../src/shared/Config/Dumbbells")
local Format = require("../../src/shared/Logic/Format")
local Sim = require("./Sim")
local Zones = require("../../src/shared/Config/Zones")

local only = process.args[1]
local days = tonumber(process.args[2]) or 8
local seeds = tonumber(process.args[3]) or 5

local function hours(x: number): string
	return if x == math.huge then "  never" else string.format("%7.1f", x / 3600)
end

for _, name in { "Afk", "Normal", "NormalAfk", "Whale" } do
	if only and only ~= "" and only ~= name then
		continue
	end
	local profile = Sim.Profiles[name]
	local zoneTimes: { [number]: { number } } = {}
	local indexTimes, power, cash, income, throws = {}, {}, {}, {}, {}
	local last: Sim.Result? = nil
	for i in Zones.List do
		zoneTimes[i] = {}
	end
	for seed = 1, seeds do
		local r = Sim.Run(seed, days * 24 * 3600, nil, profile)
		for i in Zones.List do
			table.insert(zoneTimes[i], r.ZoneAt[i] or math.huge)
		end
		table.insert(indexTimes, r.IndexAt or math.huge)
		table.insert(power, r.Power)
		table.insert(cash, r.Cash)
		table.insert(income, r.Income)
		table.insert(throws, r.Throws)
		last = r
	end
	local parts = {}
	for i = 2, #Zones.List do
		table.insert(parts, `z{i} {hours(Sim.Median(zoneTimes[i]))}`)
	end
	print(string.format("%-9s | %s | index %s h", name, table.concat(parts, " |"), hours(Sim.Median(indexTimes))))
	if last then
		print(
			string.format(
				"          end of %d d: Power %.3g, cash %s, income %s/s, %d throws, %s, %s, %d slots",
				days,
				Sim.Median(power),
				Format.Cash(Sim.Median(cash)),
				Format.Cash(Sim.Median(income)),
				Sim.Median(throws),
				Dumbbells.Tiers[last.Tier].Id,
				last.Treat,
				last.Slots
			)
		)
	end
end
