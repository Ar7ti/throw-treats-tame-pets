--!strict
-- Minutes of ACTIVE play between new things per stage (economy v3): `lune run tests/pacing/gaps [profile] [seeds]`.
-- Prints the table with zone mastery (Sim.Options.Mastery, the game) and without it (before #mastery), plus the
-- same table without counting mastery milestones as "new" (what the cash / luck / power alone do to the waits).
local process = require("@lune/process")
local Sim = require("./Sim")
local name = process.args[1] or "Normal"
local seeds = tonumber(process.args[2]) or 8

local function table_(label: string, mastery: boolean, skip: string?)
	Sim.Options.Mastery = mastery
	local all: { [number]: { number } } = {}
	local zone12: { number } = {}
	for seed = 1, seeds do
		local r = Sim.Run(seed, 10 * 86400, nil, Sim.Profiles[name])
		table.insert(zone12, (r.ZoneAt[12] or math.huge) / 3600)
		if skip then
			local kept = {}
			for _, e in r.Events do
				if e.Kind ~= skip then
					table.insert(kept, e)
				end
			end
			r.Events = kept
		end
		for stage, gaps in Sim.StageGaps(r) do
			all[stage] = all[stage] or {}
			for _, g in gaps do
				table.insert(all[stage], g)
			end
		end
	end
	print(
		`{name} {label}: minutes of active play between new things, {seeds} runs (zone 12 at {string.format(
			"%.0f",
			Sim.Median(zone12)
		)} h)`
	)
	for stage = 1, 12 do
		local gaps = all[stage]
		if gaps then
			local sum = 0
			for _, g in gaps do
				sum += g
			end
			print(
				string.format(
					"zone %2d: %4d new things, mean %5.1f, p90 %5.1f, max %5.1f min",
					stage,
					#gaps,
					sum / #gaps,
					Sim.Percentile(gaps, 0.9),
					Sim.Percentile(gaps, 1)
				)
			)
		end
	end
end

table_("WITH zone mastery", true)
table_("with mastery, milestones not counted", true, "Mastery")
table_("WITHOUT zone mastery", false)
Sim.Options.Mastery = true
