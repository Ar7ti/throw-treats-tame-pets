--!strict
-- Logic/Daily + Config/Rewards (daily login streak, ): Day N grows with no end, a missed day = back to
-- Day 1, the honest timers (next claim, streak ends), rewards that scale with income / training level / weeks, and an
-- Advent door that keeps the streak.
local T = require("./T")
local Daily = require("../src/shared/Logic/Daily")
local Rewards = require("../src/shared/Config/Rewards")
local TrainLevel = require("../src/shared/Logic/TrainLevel")

T.test("Daily streak: Day N keeps growing past the 7-day table; a missed day = Day 1", function()
	local state: Daily.State = { Streak = 0, LastClaimDay = 0 }
	for day = 1, 10 do
		local nextState, index = Daily.Claim(state, 500 + day)
		assert(nextState, "claim")
		T.eq(nextState.Streak, day, `day {day} of the streak`)
		T.eq(index, (day - 1) % #Rewards.Daily + 1, `reward {index} loops`)
		state = nextState
	end
	local allowed, streakDay = Daily.Preview(state, 512)
	T.ok(allowed and streakDay == 1, "missed day 511: the next claim is Day 1")
	local broken = Daily.Claim(state, 512)
	T.eq(broken and broken.Streak, 1, "back to Day 1")
	T.eq(Daily.Week(1), 1, "week 1 starts at day 1")
	T.eq(Daily.Week(9), 8, "day 9 is in the week of days 8-14")
	T.eq(Daily.Preview({ Streak = "x", LastClaimDay = nil } :: any, 5), true, "a junk save can claim (Day 1)")
end)

T.test("Daily streak: honest timers (next claim at UTC midnight, streak ends after tomorrow)", function()
	local today = 600
	local claimed = { Streak = 4, LastClaimDay = today }
	T.eq(Daily.NextClaimAt(claimed, today), (today + 1) * 86400, "next claim at the next UTC midnight")
	T.eq(Daily.ResetAt(claimed, today), (today + 2) * 86400, "claimed today: the streak lives through tomorrow")
	local yesterday = { Streak = 4, LastClaimDay = today - 1 }
	T.eq(Daily.NextClaimAt(yesterday, today), 0, "claimable now")
	T.eq(Daily.ResetAt(yesterday, today), (today + 1) * 86400, "claimed yesterday: claim before tonight's midnight")
	T.eq(Daily.ResetAt({ Streak = 4, LastClaimDay = today - 2 }, today), 0, "already broken: no timer")
	T.eq(Daily.ResetAt({ Streak = 0, LastClaimDay = 0 }, today), 0, "no streak: no timer")
end)

T.test("Daily streak: an Advent door keeps the streak (never lowers it, once a day)", function()
	local kept = Daily.Keep({ Streak = 6, LastClaimDay = 99 }, 100)
	T.eq(kept.Streak, 7, "door on the next day = streak + 1")
	T.eq(kept.LastClaimDay, 100, "today counted")
	T.eq(Daily.Keep(kept, 100).Streak, 7, "a second door the same day changes nothing")
	T.eq(Daily.Keep({ Streak = 6, LastClaimDay = 90 }, 100).Streak, 1, "after a gap it starts again")
end)

T.test("Daily streak: rewards scale with income, training level and finished weeks", function()
	local cashDay = 1
	assert(Rewards.Daily[cashDay].Kind == "Cash", "day 1 is cash")
	local seconds = Rewards.Daily[cashDay].Seconds :: number
	T.eq(Daily.Reward(cashDay, 1000, 0).Cash, 1000 * seconds, "cash = seconds of income")
	T.eq(Daily.Reward(cashDay, 1e9, 0).Cash, 1e9 * seconds, "scales with income")
	T.eq(Daily.Reward(cashDay, 0, 0).Cash, Rewards.MinCash, "never under MinCash")
	T.eq(Daily.Bonus(7), 1, "week 1: no bonus")
	T.eq(Daily.Bonus(8), 1 + Rewards.WeekBonus, "week 2: + WeekBonus")
	T.eq(Daily.Bonus(1000), Rewards.MaxBonus, "capped")
	T.eq(
		Daily.Reward(cashDay + 7, 1000, 0).Cash,
		math.floor(1000 * seconds * (1 + Rewards.WeekBonus)),
		"week 2 pays more"
	)
	local power = TrainLevel.PowerFor(120) + 1
	local need = TrainLevel.PowerFor(121) - TrainLevel.PowerFor(120)
	for day, reward in Rewards.Daily do
		local paid = Daily.Reward(day, 50, power)
		if reward.Kind == "Power" then
			T.near(paid.Power, need * (reward.LevelShare :: number), 1, `day {day}: a share of the level's XP`)
		end
		if reward.Kind == "Luck" or (reward.Extra and reward.Extra.Kind == "Luck") then
			T.ok(paid.LuckSeconds > 0, `day {day}: luck time`)
		end
		T.ok(paid.Cash + paid.Power + paid.LuckSeconds > 0, `day {day} pays something`)
	end
	local last = Daily.Reward(#Rewards.Daily, 100, 0)
	T.ok(last.Cash > 0 and last.LuckSeconds > 0, "day 7: cash AND luck")
end)
