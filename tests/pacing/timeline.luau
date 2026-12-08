--!strict
-- One run's "something new" timeline: `lune run tests/pacing/timeline [seed] [minutes]`.
local process = require("@lune/process")
local Sim = require("./Sim")

local seed = tonumber(process.args[1]) or 1
local minutes = tonumber(process.args[2]) or 60
local r = Sim.Run(seed, minutes * 60)
local last = 0
for _, e in r.Events do
	print(string.format("%6.2f min  +%5.2f  %-9s %s", e.T / 60, (e.T - last) / 60, e.Kind, e.Name))
	last = e.T
end
