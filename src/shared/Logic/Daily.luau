--!strict
-- Daily login streak (Config/Rewards, saved as Data.Daily = { Streak, LastClaimDay }). One claim per UTC day
-- (Logic/Day); claiming the next day grows the streak, a missed day starts again at day 1; the 7-reward table loops
-- every week and every finished week adds Config WeekBonus. Pure.
-- Daily.RewardIndex(streak) index into Config/Rewards.Daily of streak day `streak`
-- Daily.Preview(state, today) allowed, the streak day the claim gives, its reward index
-- Daily.Claim(state, today) new state + reward index, nil when today was already claimed
-- Daily.Keep(state, today) the state with today counted as a login (Advent door), never lower
-- Daily.NextClaimAt(state, today) unix time the next claim opens (0 = now)
-- Daily.ResetAt(state, today) unix time the streak breaks if nobody claims (0 = no streak to keep)
-- Daily.Bonus(streak) week multiplier of streak day `streak`
-- Daily.Reward(streak, income, power) { Cash, Power, LuckSeconds } that streak day pays now
-- Daily.Week(day) first streak day of the week that holds `day` (window tiles)
local Day = require("./Day")
local Rewards = require("../Config/Rewards")
local TrainLevel = require("./TrainLevel")

local Daily = {}

export type State = { Streak: number, LastClaimDay: number }
export type Paid = { Cash: number, Power: number, LuckSeconds: number }

local function clean(state: any): State
	local streak = if type(state) == "table" then tonumber(state.Streak) else nil
	local last = if type(state) == "table" then tonumber(state.LastClaimDay) else nil
	return {
		Streak = if streak and streak == streak and streak >= 0 and streak < math.huge then math.floor(streak) else 0,
		LastClaimDay = if last and last == last and last < math.huge then math.floor(last) else 0,
	}
end

function Daily.RewardIndex(streak: number): number
	return ((math.max(1, streak) - 1) % #Rewards.Daily) + 1
end

function Daily.Preview(state: any, today: number): (boolean, number, number)
	local s = clean(state)
	local streak, allowed = Day.NextStreak(s.LastClaimDay, s.Streak, today)
	return allowed, math.max(1, streak), Daily.RewardIndex(streak)
end

function Daily.Claim(state: any, today: number): (State?, number)
	local allowed, streak, index = Daily.Preview(state, today)
	if not allowed then
		return nil, index
	end
	return { Streak = streak, LastClaimDay = today }, index
end

function Daily.Keep(state: any, today: number): State
	local s = clean(state)
	if s.LastClaimDay == today then
		return s
	end
	local _, streak = Daily.Preview(s, today)
	return { Streak = streak, LastClaimDay = today }
end

function Daily.NextClaimAt(state: any, today: number): number
	if clean(state).LastClaimDay ~= today then
		return 0
	end
	return (today + 1) * 86400
end

function Daily.ResetAt(state: any, today: number): number
	local s = clean(state)
	if s.Streak <= 0 or s.LastClaimDay < today - 1 then
		return 0
	end
	-- claimed today: the streak lives through tomorrow; claimed yesterday: through today
	return (s.LastClaimDay + 2) * 86400
end

function Daily.Bonus(streak: number): number
	local weeks = (math.max(1, streak) - 1) // #Rewards.Daily
	return math.min(Rewards.MaxBonus, 1 + Rewards.WeekBonus * weeks)
end

function Daily.Reward(streak: number, income: number, power: number): Paid
	local bonus = Daily.Bonus(streak)
	local paid: Paid = { Cash = 0, Power = 0, LuckSeconds = 0 }
	local reward: Rewards.DailyReward? = Rewards.Daily[Daily.RewardIndex(streak)]
	while reward do
		if reward.Kind == "Cash" then
			local cash = math.max(0, income) * (reward.Seconds or 0) * bonus
			paid.Cash += math.max(Rewards.MinCash, math.floor(cash))
		elseif reward.Kind == "Power" then
			local level = TrainLevel.Of(power)
			local need = TrainLevel.PowerFor(level + 1) - TrainLevel.PowerFor(level)
			paid.Power += math.max(1, math.floor(need * (reward.LevelShare or 0) * bonus))
		elseif reward.Kind == "Luck" then
			paid.LuckSeconds += math.floor((reward.Seconds or 0) * bonus)
		end
		reward = reward.Extra
	end
	return paid
end

function Daily.Week(day: number): number
	return (math.max(1, day) - 1) // #Rewards.Daily * #Rewards.Daily + 1
end

return Daily
