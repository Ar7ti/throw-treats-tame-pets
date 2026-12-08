-- Zones 7-12 pacing (2026-11-27): lune run tests/pacing/late [hours] [seeds]
local process = require("@lune/process")
local Sim = require("./Sim")
local hours = tonumber(process.args[1]) or 24
local seeds = tonumber(process.args[2]) or 6
local r = Sim.Report(seeds, hours * 3600, 1)
for zone = 2, 12 do
	local m = r.ZoneMedian[zone]
	print(
		string.format("zone %2d: %s", zone, if m then string.format("%.0f min (%.1f h)", m, m / 60) else "not reached")
	)
end
