--!strict
-- Logic/Mastery + Config/Mastery (zone mastery, ): which landings count, the milestone every
-- Config.Throws of them (never twice, never early on a junk save), and rewards that scale with progress.
local T = require("./T")
local Config = require("../src/shared/Config/Mastery")
local Mastery = require("../src/shared/Logic/Mastery")
local TrainLevel = require("../src/shared/Logic/TrainLevel")
local Zones = require("../src/shared/Config/Zones")

T.test("Mastery: the best zone is the farthest zone reached; nearby landings count from FromZone on", function()
	T.eq(Mastery.BestZone(0).Index, 1, "no throw yet = zone 1")
	T.eq(Mastery.BestZone(nil).Index, 1, "junk distance = zone 1")
	local z7 = Zones.List[7]
	T.eq(Mastery.BestZone(z7.From + 1).Index, 7, "best distance in zone 7")
	T.ok(Mastery.Counts(7, z7.From + 1), "a landing in the best zone counts")
	T.eq(Mastery.Counts(7 - Config.Behind, z7.From + 1), true, "Behind zones short of it count")
	T.eq(Mastery.Counts(6 - Config.Behind, z7.From + 1), false, "farther back does not")
	local early = Zones.List[Config.FromZone - 1]
	T.eq(Mastery.Counts(early.Index, early.From + 1), false, "not open before FromZone")
	T.ok(Mastery.Counts(Config.FromZone, Zones.List[Config.FromZone].From + 1), "open at FromZone")
end)

T.test("Mastery: a milestone every Throws landings, counted once, junk saves cannot skip ahead", function()
	local saved: Mastery.Saved = {}
	local milestones = {}
	for i = 1, Config.Throws * 3 do
		local entry, milestone = Mastery.Land(saved, "PolarNight")
		saved.PolarNight = entry
		if milestone then
			table.insert(milestones, `{i}:{milestone}`)
		end
	end
	T.eq(
		table.concat(milestones, " "),
		`{Config.Throws}:1 {Config.Throws * 2}:2 {Config.Throws * 3}:3`,
		"milestones at every Throws-th landing"
	)
	local count, need = Mastery.Progress(saved.PolarNight)
	T.eq(count, 0, "progress restarts after a milestone")
	T.eq(need, Config.Throws, "need = Throws")
	local entry = Mastery.Land(saved, "PolarNight")
	T.eq(entry.Throws, Config.Throws * 3 + 1, "one more landing")
	T.eq(saved.PolarNight.Throws, Config.Throws * 3, "Land never changes the saved table")
	-- a junk save: Claimed above what the landings pay for is clamped, never a skipped / free milestone
	local junk = Mastery.Entry({ PolarNight = { Throws = 3, Claimed = 99 } }, "PolarNight")
	T.eq(junk.Claimed, 0, "claimed clamped to the landings")
	T.eq(Mastery.Entry({ PolarNight = "x" }, "PolarNight").Throws, 0, "junk entry = 0")
	T.eq(Mastery.Entry(nil, "PolarNight").Throws, 0, "no table = 0")
	local _, none = Mastery.Land({ PolarNight = { Throws = Config.Throws - 2, Claimed = 0 } }, "PolarNight")
	T.eq(none, nil, "no milestone before the Throws-th landing")
	-- zones keep separate counters
	local other = Mastery.Entry(saved, "GingerbreadTown")
	T.eq(other.Throws, 0, "another zone starts at 0")
end)

T.test("Mastery: rewards scale with income and power; luck and power at their milestones", function()
	local low = Mastery.Reward(1, 10, 0)
	T.eq(low.Cash, math.max(Config.Cash.Min, 10 * Config.Cash.Seconds), "first milestone = Seconds of income")
	local rich = Mastery.Reward(1, 1e9, 0)
	T.eq(rich.Cash, 1e9 * Config.Cash.Seconds, "scales with income")
	T.eq(Mastery.Reward(1, 0, 0).Cash, Config.Cash.Min, "never under Min")
	T.ok(Mastery.CashSeconds(2) > Mastery.CashSeconds(1), "later milestones pay more seconds")
	T.eq(Mastery.CashSeconds(1000), Config.Cash.MaxSeconds, "capped")
	T.eq(Mastery.Reward(Config.LuckEvery, 1, 0).Potion, true, "luck potion at LuckEvery")
	T.eq(Mastery.Reward(Config.LuckEvery + 1, 1, 0).Potion, false, "not in between")
	local power = TrainLevel.PowerFor(150) + 1
	local bump = Mastery.Reward(Config.PowerEvery, 1, power).Power
	local need = TrainLevel.PowerFor(151) - TrainLevel.PowerFor(150)
	T.near(bump, need * Config.PowerShare, 1, "power = PowerShare of the level's XP")
	T.eq(Mastery.Reward(Config.PowerEvery - 1, 1, power).Power, 0, "no power in between")
	T.ok(Mastery.Reward(Config.PowerEvery, 1, 0).Power >= 1, "at least 1 XP")
end)
