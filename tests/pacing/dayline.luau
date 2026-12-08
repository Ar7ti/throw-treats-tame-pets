--!strict
-- One profile run's purchases and zones on the wall clock: `lune run tests/pacing/dayline <profile> [seed] [days]`.
local process = require("@lune/process")
local Sim = require("./Sim")
local TrainLevel = require("../../src/shared/Logic/TrainLevel")
local ThrowMath = require("../../src/shared/Logic/ThrowMath")
local name = process.args[1] or "Afk"
local seed = tonumber(process.args[2]) or 1
local days = tonumber(process.args[3]) or 5
local r = Sim.Run(seed, days * 86400, nil, Sim.Profiles[name])
local function powerAt(t: number): number
	local p = 0
	for _, point in r.Timeline do
		if point.T > t then
			break
		end
		p = point.Power
	end
	return p
end
for _, e in r.Events do
	if e.Kind ~= "Pet" and e.Kind ~= "Mutation" then
		local p = powerAt(e.T)
		print(
			string.format(
				"%7.2f h  %-8s %-20s Power %.3g (throw lvl %.1f, train lvl %d)",
				e.T / 3600,
				e.Kind,
				e.Name,
				p,
				ThrowMath.Level(p),
				TrainLevel.Of(p)
			)
		)
	end
end
print(`index (last zone complete) at {if r.IndexAt then string.format("%.1f h", r.IndexAt / 3600) else "never"}`)
