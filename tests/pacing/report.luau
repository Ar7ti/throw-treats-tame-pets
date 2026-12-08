--!strict
-- Prints the full pacing report: `lune run tests/pacing/report [runs] [minutes]` (defaults 200 runs, 240 min).
local process = require("@lune/process")
local Sim = require("./Sim")
local Zones = require("../../src/shared/Config/Zones")
local Format = require("../../src/shared/Logic/Format")

local runs = tonumber(process.args[1]) or 200
local minutes = tonumber(process.args[2]) or 240
local report = Sim.Report(runs, minutes * 60, 45 * 60)

local function m(x: number): string
	return if x == math.huge then "never" else string.format("%.1f", x)
end

print(`Pacing: {runs} seeded runs x {minutes} min`)
print("zone | first landing min: median (p10-p90)")
for i, zone in Zones.List do
	print(
		string.format(
			"%d %-15s | %s (%s-%s)",
			i,
			zone.Name,
			m(report.ZoneMedian[i]),
			m(report.ZoneP10[i]),
			m(report.ZoneP90[i])
		)
	)
end
print(
	string.format(
		"gaps between new things (first 45 min): median %.2f, p90 %.2f, max %.2f min",
		report.GapMedian,
		report.GapP90,
		report.GapMax
	)
)
print(
	"treat | doc price | price | step | min of income when it becomes next | min of income when bought | wait min | bought in runs"
)
local previous = 0
for _, row in report.TreatMinutes do
	print(
		string.format(
			"%-15s | %8s | %8s | %5s | %6s | %6s | %6s | %3d%%",
			row.Id,
			Format.Cash(row.DocPrice),
			Format.Cash(row.Price),
			if previous > 0 then string.format("x%.2g", row.Price / previous) else "-",
			if row.NextMinutes > 1e6 then "-" else m(row.NextMinutes),
			m(row.PriceMinutes),
			m(row.WaitMinutes),
			math.floor(row.Reached * 100 + 0.5)
		)
	)
	previous = row.Price
end
-- Mutation shares depend on the player's steering, so report them for each simulated style.
for _, style in { "Idle", "Average", "Skilled" } do
	local result = Sim.Report(runs, minutes * 60, 45 * 60, style)
	print(
		string.format(
			"%s: flakes shown %.1f%%, caught %.1f%%, Rainbow %.2f%%",
			style,
			result.FlakeShownRate * 100,
			result.FlakeRate * 100,
			result.MutationRate.Rainbow * 100
		)
	)
end

-- Median time (min) each dumbbell tier and each treat was bought.
local Dumbbells = require("../../src/shared/Config/Dumbbells")
local Treats = require("../../src/shared/Config/Treats")
local times: { [string]: { number } } = {}
for seed = 1, runs do
	local r = Sim.Run(seed, minutes * 60)
	local seen: { [string]: number } = {}
	for _, e in r.Events do
		if e.Kind == "Dumbbell" or e.Kind == "Treat" then
			seen[e.Kind .. e.Name] = e.T
		end
	end
	for kind, list in { Dumbbell = Dumbbells.Tiers :: { any }, Treat = Treats.List :: { any } } do
		for _, t in list do
			local key = kind .. t.Id
			times[key] = times[key] or {}
			table.insert(times[key], seen[key] or (if t.Price == 0 then 0 else math.huge))
		end
	end
end
local parts = {}
for _, t in Dumbbells.Tiers do
	table.insert(parts, `{t.Id} {m(Sim.Median(times["Dumbbell" .. t.Id]) / 60)}`)
end
print("dumbbells bought at (median min): " .. table.concat(parts, ", "))
local treatParts = {}
for _, t in Treats.List do
	if t.Price > 0 then
		table.insert(treatParts, `{t.Id} {m(Sim.Median(times["Treat" .. t.Id]) / 60)}`)
	end
end
print("treat bought at (median min): " .. table.concat(treatParts, ", "))
