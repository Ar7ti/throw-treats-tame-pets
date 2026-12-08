--!strict
-- pacing, checked by the seeded simulation in tests/pacing/Sim.luau (real Config + Logic).
-- Full table: `lune run tests/pacing/report`; one run's timeline: `lune run tests/pacing/timeline <seed>`.
local T = require("./T")
local Dumbbells = require("../src/shared/Config/Dumbbells")
local LevelPace = require("./pacing/LevelPace")
local Sim = require("./pacing/Sim")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local Treats = require("../src/shared/Config/Treats")

local RUNS = 40
local report = Sim.Report(RUNS, 75 * 60, 45 * 60)

T.test("Pacing: the simulation is deterministic per seed", function()
	local a, b = Sim.Run(11, 20 * 60), Sim.Run(11, 20 * 60)
	T.eq(a.Throws, b.Throws, "throws")
	T.eq(a.Cash, b.Cash, "cash")
	T.eq(#a.Events, #b.Events, "events")
	T.ok(Sim.Run(12, 20 * 60).Cash ~= a.Cash, "another seed differs")
end)

T.test("Pacing: zone 2 in ~6 min, zone 3 in ~20, zone 4 in ~55 (median first landing in the zone)", function()
	local z2, z3, z4 = report.ZoneMedian[2], report.ZoneMedian[3], report.ZoneMedian[4]
	print(string.format("    zones 2/3/4 reached at %.1f / %.1f / %.1f min (targets 6 / 20 / 55)", z2, z3, z4))
	T.ok(z2 >= 3 and z2 <= 9, `zone 2 at {z2} min`)
	T.ok(z3 >= 15 and z3 <= 28, `zone 3 at {z3} min`)
	T.ok(z4 >= 40 and z4 <= 70, `zone 4 at {z4} min`)
end)

-- Economy v2: the last zone is a goal of many
-- sessions. Aurora Peak ~2-2.5 h, Santa's Village ~5-6 h of active play (offline income comes on top).
T.test("Pacing: zones 5 and 6 take many sessions (zone 5 ~2 h, zone 6 ~5 h of play)", function()
	local long = Sim.Report(12, 420 * 60, 1)
	local z5, z6 = long.ZoneMedian[5], long.ZoneMedian[6]
	print(string.format("    zones 5/6 reached at %.0f / %.0f min (targets 135 / 315)", z5, z6))
	T.ok(z5 >= 100 and z5 <= 180, `zone 5 at {z5} min`)
	T.ok(z6 >= 240 and z6 <= 400, `zone 6 at {z6} min`)
end)

-- Zones 7-12: Config/Throw.Distance.StretchFrom/StretchFactor stretch the far throws. Economy v3
-- (same day, "stretch it to days"): with no break at all (24/7 active play, the classic sim) a new zone every
-- ~3-15 h after Santa's Village, Frost Giant Ruins after ~2 days of non-stop play. `lune run tests/pacing/late 72`.
T.test(
	"Pacing: zones 7-12 follow Santa's Village even in non-stop play (zone 7 ~7 h, zone 12 ~2 days, in order)",
	function()
		local late = Sim.Report(8, 72 * 3600, 1)
		local m = late.ZoneMedian
		print(
			string.format(
				"    zones 7-12 reached at %.1f / %.1f / %.1f / %.1f / %.1f / %.1f h",
				m[7] / 60,
				m[8] / 60,
				m[9] / 60,
				m[10] / 60,
				m[11] / 60,
				m[12] / 60
			)
		)
		T.ok(m[7] >= 330 and m[7] <= 540, `zone 7 at {m[7]} min`)
		T.ok(m[12] >= 36 * 60 and m[12] <= 60 * 60, `zone 12 at {m[12]} min`)
		for zone = 7, 12 do
			T.ok(m[zone] > m[zone - 1], `zone {zone} after zone {zone - 1}`)
		end
	end
)

T.test("Pacing: something new every 2-3 minutes (first 45 min: median <= 3, p90 <= 3.5)", function()
	print(
		string.format("    gaps: median %.2f, p90 %.2f, max %.2f min", report.GapMedian, report.GapP90, report.GapMax)
	)
	T.ok(report.GapMedian <= 3, `median gap {report.GapMedian}`)
	T.ok(report.GapP90 <= 3.5, `p90 gap {report.GapP90}`)
end)

-- §8 "the next treat costs ~2-5 min of income": price / plot income at the moment the treat BECOMES the next one (the
-- previous was just bought). Linear in the price, so a pricier treat always shows up here (the income at the moment
-- of buying saturates: new zone pets make income jump, a 4x Tangerine only moves it 1.2 -> 1.9 min).
-- Tolerance: each treat 4-12 within [2 - 0.5, 5 + 1] min, their mean within [2.5, 5].
-- stretch the game ~x1.5-2 (prices of treats 4-12 x2): the band moves to ~3-10 min
local TREAT_LOW, TREAT_HIGH = 1.5, 12
local DOC_TREATS = 12 -- the ECONOMY.md ladder; the owner's 20 foods after it (task 04) are the long game
T.test("Pacing: every treat 4-12 is reached and the next treat costs ~3-10 min of income", function()
	local sum, n = 0, 0
	for _, row in report.TreatMinutes do
		local tier = Treats.Tier[row.Id]
		-- Gingerbread and Candy Cane are onboarding wins in the first minute (exempt from the 2-5 min rule).
		if tier >= 4 and tier <= DOC_TREATS then
			T.ok(row.Reached >= 0.9, `{row.Id} bought in {row.Reached * 100}% of runs`)
			T.ok(
				row.NextMinutes >= TREAT_LOW and row.NextMinutes <= TREAT_HIGH,
				string.format("%s costs %.1f min of income when it becomes next", row.Id, row.NextMinutes)
			)
			sum += row.NextMinutes
			n += 1
		end
	end
	T.eq(n, DOC_TREATS - 3, "treats 4-12 all measured")
	local mean = sum / n
	print(string.format("    treats 4-12: mean %.1f min of income when they become next", mean))
	T.ok(mean >= 3 and mean <= 10, `mean {mean} min`)
end)

-- The 20 foods after the doc's ladder (task 04): the first one is the next goal right after Golden Star Cookie, and
-- none of them is ever a cheap skip (each costs >= TREAT_LOW min of income when it becomes the next one).
T.test("Pacing: the foods after tier 12 continue the ladder (first reached, none trivially cheap)", function()
	local first = nil
	for _, row in report.TreatMinutes do
		local tier = Treats.Tier[row.Id]
		if tier > DOC_TREATS and row.Reached > 0 then
			if tier == DOC_TREATS + 1 then
				first = row
			end
			T.ok(
				row.NextMinutes >= TREAT_LOW,
				string.format("%s costs %.1f min of income when it becomes next", row.Id, row.NextMinutes)
			)
		end
	end
	T.ok(first ~= nil and first.Reached >= 0.9, "treat 13 is bought in >= 90% of 75-min runs")
	if first then
		print(string.format("    treat 13 (%s): %.1f min of income when it becomes next", first.Id, first.NextMinutes))
	end
end)

T.test("Pacing: Rainbow is rare with average steering, and skill improves flake catches", function()
	local average = Sim.Report(RUNS, 75 * 60, 45 * 60, "Average")
	local skilled = Sim.Report(RUNS, 75 * 60, 45 * 60, "Skilled")
	print(
		string.format(
			"    Average: %.1f%% flakes caught, %.2f%% Rainbow. Skilled: %.1f%% flakes caught, %.2f%% Rainbow.",
			average.FlakeRate * 100,
			average.MutationRate.Rainbow * 100,
			skilled.FlakeRate * 100,
			skilled.MutationRate.Rainbow * 100
		)
	)
	T.ok(average.MutationRate.Rainbow >= 0.01 and average.MutationRate.Rainbow <= 0.015, "average Rainbow near 1-1.5%")
	T.ok(skilled.FlakeRate > average.FlakeRate, "steering skill improves catches")
	T.ok(
		math.abs(average.FlakeShownRate - ThrowMath.SnowflakeAppearChance()) <= 0.03,
		"flake appearance agrees with config"
	)
end)

-- "once you are strong, with the top dumbbell, training brings nothing; ~4 levels a night". Before
-- the top-tier floor (Config/Dumbbells.TopTier) an hour of AFK lifting on the last dumbbell gave 4.7 levels at the
-- first landing in Frost Giant Ruins, 2.6 at 20 h of play and 0.5 at Power 4.5e8. `lune run tests/pacing/training`.
-- Economy v3 (same day): every other dumbbell trains only up to its MaxLevel, so a maxed one trickles; the NEXT one
-- always trains on (>= 4 levels an hour AFK from where the player stands).
T.test(
	"Pacing: late training - a level every ~5-15 min of AFK lifting on the top tier, and the next tier trains on",
	function()
		local top = #Dumbbells.Tiers
		for _, power in { 4.7e7, 1.4e8, 4.5e8, 1e12 } do
			local afk = LevelPace.LevelsPerHour(power, top, false)
			T.ok(afk >= 4 and afk <= 12, `top tier at Power {power}: {afk} levels / h AFK`)
			local night = LevelPace.LevelsPerHour(power, top, false, 8 * 3600)
			T.ok(night >= 32, `top tier at Power {power}: {night} levels in an 8 h night`)
		end
		-- the simulated player at its first landing in each of zones 6-12: the best of the tier it owns and the next
		for seed = 1, 3 do
			local run = Sim.Run(seed, 60 * 3600)
			for zone = 6, 12 do
				local at = run.ZoneAt[zone]
				T.ok(at ~= nil, `seed {seed} reaches zone {zone}`)
				for _, point in run.Timeline do
					if point.T >= (at :: number) then
						local owned = Dumbbells.Index[point.Mill]
						local best = LevelPace.LevelsPerHour(point.Power, math.min(owned + 1, top), false)
						T.ok(best >= 4, `seed {seed} zone {zone} ({point.Mill} or the next): {best} levels / h AFK`)
						break
					end
				end
			end
		end
	end
)

-- Economy v3 ("the economy is still weak... stretch it to 3-4 days, a player should be able to AFK
-- for days and still not finish the game in 3 days"). Wall-clock profiles of tests/pacing/Sim.Profiles, 8 seeds x
-- 10 days each (`lune run tests/pacing/days`). Index = all 8 pets of Frost Giant Ruins found.
local DAYS = 10
local profileRuns: { [string]: { Sim.Result } } = {}
local function runs(name: string): { Sim.Result }
	local list = profileRuns[name]
	if not list then
		list = {}
		for seed = 1, 8 do
			table.insert(list, Sim.Run(seed, DAYS * 24 * 3600, nil, Sim.Profiles[name]))
		end
		profileRuns[name] = list
	end
	return list
end
local function hoursTo(name: string, zone: number?): { number }
	local list = {}
	for _, r in runs(name) do
		local at = if zone then r.ZoneAt[zone] else r.IndexAt
		table.insert(list, (at or math.huge) / 3600)
	end
	return list
end

T.test("Pacing v3: an AFK grinder (lifts 24/7, 4 throws an hour) needs > 3 days for zone 12 and the Index", function()
	local zone, index = hoursTo("Afk", 12), hoursTo("Afk", nil)
	print(
		string.format(
			"    AFK 24/7: zone 12 at %.0f h (fastest %.0f h), Index at %.0f h",
			Sim.Median(zone),
			Sim.Percentile(zone, 0),
			Sim.Median(index)
		)
	)
	T.ok(Sim.Percentile(zone, 0) >= 72, `fastest AFK run reaches zone 12 at {Sim.Percentile(zone, 0)} h`)
	T.ok(Sim.Percentile(index, 0) >= 72, `fastest AFK run completes the Index at {Sim.Percentile(index, 0)} h`)
	T.ok(Sim.Median(zone) >= 96, `median AFK run reaches zone 12 at {Sim.Median(zone)} h (aim ~4 days or more)`)
end)

T.test("Pacing v3: 2.5 h of strong play a day + AFK lifting the rest never finishes in under 3 days", function()
	local zone, index = hoursTo("NormalAfk", 12), hoursTo("NormalAfk", nil)
	print(
		string.format(
			"    play + AFK: zone 12 at %.0f h (fastest %.0f h), Index at %.0f h",
			Sim.Median(zone),
			Sim.Percentile(zone, 0),
			Sim.Median(index)
		)
	)
	T.ok(Sim.Percentile(zone, 0) >= 72, `fastest run reaches zone 12 at {Sim.Percentile(zone, 0)} h`)
	T.ok(Sim.Percentile(index, 0) >= 72, `fastest run completes the Index at {Sim.Percentile(index, 0)} h`)
	-- no dead wall: while AFK the next dumbbell / treat / slot / zone never takes more than ~6 h
	for seed, r in runs("NormalAfk") do
		local last, gap = 0, 0
		for _, e in r.Events do
			if e.T > (r.ZoneAt[12] or math.huge) then
				break
			end
			if e.Kind ~= "Pet" and e.Kind ~= "Mutation" then
				gap = math.max(gap, e.T - last)
				last = e.T
			end
		end
		T.ok(gap <= 6 * 3600, `seed {seed}: longest wait for something to buy or a new zone {gap / 3600} h`)
	end
end)

T.test("Pacing v3: 2.5 h of strong play a day, logged out the rest, reaches zone 12 in ~5-7 days", function()
	local zone = hoursTo("Normal", 12)
	print(string.format("    normal: zone 12 at %.0f h (%.1f days)", Sim.Median(zone), Sim.Median(zone) / 24))
	T.ok(Sim.Median(zone) >= 120 and Sim.Median(zone) <= 170, `median zone 12 at {Sim.Median(zone)} h`)
	-- every day's session brings something new (a dumbbell, a treat, a slot or a zone)
	for seed, r in runs("Normal") do
		local last, gap = 0, 0
		for _, e in r.Events do
			if e.T > (r.ZoneAt[12] or math.huge) then
				break
			end
			if e.Kind ~= "Pet" and e.Kind ~= "Mutation" then
				gap = math.max(gap, e.T - last)
				last = e.T
			end
		end
		T.ok(gap <= 24 * 3600 + 60, `seed {seed}: a session with nothing new ({gap / 3600} h)`)
	end
end)

T.test(
	"Pacing v3: every Robux boost at once (x2 Cash, x2 Training, +4 slots, Server Luck x8) still takes ~2 days",
	function()
		local zone = hoursTo("Whale", 12)
		print(
			string.format(
				"    all passes: zone 12 at %.0f h (fastest %.0f h)",
				Sim.Median(zone),
				Sim.Percentile(zone, 0)
			)
		)
		T.ok(Sim.Median(zone) >= 45, `median zone 12 at {Sim.Median(zone)} h`)
		T.ok(Sim.Percentile(zone, 0) >= 40, `fastest zone 12 at {Sim.Percentile(zone, 0)} h`)
	end
)

T.test("Pacing v3: the first day keeps the early pace (zones 2 / 3 / 5 in the first session)", function()
	for _, name in { "Normal", "NormalAfk" } do
		local z2, z3, z5 = hoursTo(name, 2), hoursTo(name, 3), hoursTo(name, 5)
		T.ok(Sim.Median(z2) * 60 <= 10, `{name}: zone 2 at {Sim.Median(z2) * 60} min`)
		T.ok(Sim.Median(z3) * 60 <= 25, `{name}: zone 3 at {Sim.Median(z3) * 60} min`)
		T.ok(Sim.Median(z5) <= 2.5, `{name}: zone 5 at {Sim.Median(z5)} h`)
	end
end)

-- but still fun to play"): minutes of ACTIVE play between new things (a new pet = an
-- Index reward, a first mutation, a treat, a dumbbell, a slot, a zone) at every stage of the Normal day
-- (`lune run tests/pacing/gaps`). Mean <= 16 min everywhere; the first four zones never wait 20 min. Later zones had
-- 1-2 h dry spells (a daily session advances about one zone); zone mastery milestones (Config/Mastery) now come every
-- few minutes of throws near the best zone, so no stage waits more than ~30 min.
T.test("Pacing v3: something new every ~5-15 min of active play at every stage (Normal day)", function()
	local stages: { [number]: { number } } = {}
	for _, r in runs("Normal") do
		for stage, gaps in Sim.StageGaps(r) do
			stages[stage] = stages[stage] or {}
			for _, gap in gaps do
				table.insert(stages[stage], gap)
			end
		end
	end
	local line = {}
	for stage = 1, 12 do
		local gaps = stages[stage]
		T.ok(gaps ~= nil and #gaps > 0, `stage {stage} reached`)
		if gaps then
			local sum = 0
			for _, gap in gaps do
				sum += gap
			end
			local mean, max = sum / #gaps, Sim.Percentile(gaps, 1)
			table.insert(line, string.format("z%d %.0f/%.0f", stage, mean, max))
			T.ok(mean <= 16, `stage {stage}: mean {mean} min between new things`)
			-- zone mastery (Config/Mastery, 2026-11-27) closed the late dry spells: 1-2 h before, <= ~30 min now
			T.ok(max <= (if stage <= 4 then 20 else 35), `stage {stage}: longest wait {max} min`)
		end
	end
	print("    mean / max min: " .. table.concat(line, " "))
end)

-- active play is clearly faster than AFK. Hours of non-stop active play (the classic sim: PERFECT-
-- ish meter, x2 taps, buys at once) vs hours of AFK lifting (Sim.Profiles.Afk) to the same zone.
T.test("Pacing v3: an hour of active play moves 2x+ as far as an hour of AFK lifting", function()
	local active: { [number]: { number } } = {}
	for seed = 1, 4 do
		local r = Sim.Run(seed, 60 * 3600)
		for zone = 4, 12 do
			active[zone] = active[zone] or {}
			table.insert(active[zone], (r.ZoneAt[zone] or math.huge) / 3600)
		end
	end
	local line = {}
	for _, zone in { 4, 6, 8, 10, 12 } do
		local ratio = Sim.Median(hoursTo("Afk", zone)) / Sim.Median(active[zone])
		table.insert(line, string.format("z%d x%.1f", zone, ratio))
		T.ok(ratio >= 2, `zone {zone}: active only {ratio}x faster than AFK`)
	end
	print("    active / AFK speed: " .. table.concat(line, " "))
end)
