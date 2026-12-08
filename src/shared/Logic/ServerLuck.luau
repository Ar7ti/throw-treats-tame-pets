--!strict
-- The Server Luck ladder, pure so it is Lune-tested. Levels x1 -> x2 -> x4 -> ... -> the last
-- step of Config/Events.ServerLuck.Steps (x128). One step per purchase, every purchase restarts the timer at
-- ServerLuck.Seconds, and when the timer runs out the server drops straight back to x1.
-- A receipt is always honoured (no Robux lost, the buyer never gets less than they paid for):
-- bought step's level > the server's next level (the luck expired between prompt and receipt): set that level;
-- bought step's level <= the server's next level (someone else bought first): advance ONE step from now;
-- the server is already at the max: stay at the max, the timer restarts.
local Events = require("../Config/Events")
local ThrowMath = require("./ThrowMath")

local ServerLuck = {}

export type Step = { Level: number, ProductKey: string }

local config = Events.ServerLuck

-- The highest level (the last step's level).
function ServerLuck.Max(): number
	return config.Steps[#config.Steps].Level
end

-- The step a key buys, or nil when the key is not a Server Luck product.
function ServerLuck.StepFor(productKey: string): Step?
	for _, step in config.Steps do
		if step.ProductKey == productKey then
			return step
		end
	end
	return nil
end

-- The step that takes `level` one doubling higher, nil at the max.
function ServerLuck.NextStep(level: number): Step?
	for _, step in config.Steps do
		if step.Level > level then
			return step
		end
	end
	return nil
end

-- The level in force at `now` (x1 once the timer ran out).
function ServerLuck.Current(level: number, endsAt: number, now: number): number
	if level <= 1 or now >= endsAt then
		return 1
	end
	return level
end

-- A purchase of `productKey` at `now`: the new level and the new end time (now + Seconds). nil for a key that is not
-- a Server Luck step.
function ServerLuck.Purchase(level: number, endsAt: number, now: number, productKey: string): (number?, number)
	local bought = ServerLuck.StepFor(productKey)
	if not bought then
		return nil, endsAt
	end
	local current = ServerLuck.Current(level, endsAt, now)
	local nextStep = ServerLuck.NextStep(current)
	local target = if nextStep then math.max(bought.Level, nextStep.Level) else ServerLuck.Max()
	return target, now + config.Seconds
end

-- The shop card: the level now, the next step (nil at the max).
function ServerLuck.Card(level: number): { Now: number, Next: Step?, Max: boolean }
	local nextStep = ServerLuck.NextStep(level)
	return { Now = math.max(1, level), Next = nextStep, Max = nextStep == nil }
end

-- The ODDS list of the luck card (invariant 5): for each in-zone rank (1 = most common .. 8 = rarest) the real chance
-- of one throw now and after the next step, with no other luck (the free treat, no snowflake). The same in every
-- zone (Config/Pets.RankOdds + RankCap). `After` = nil at the max. `extra` = the free luck that multiplies with it
-- right now (the daily Lucky Hour, Logic/LuckyHour.Multiplier; default 1), so the list stays the real odds.
function ServerLuck.OddsRows(level: number, extra: number?): { { Rank: number, Now: number, After: number? } }
	local nextStep = ServerLuck.NextStep(level)
	local bonus = extra or 1
	local now = ThrowMath.Odds(1, level * bonus)
	local after = if nextStep then ThrowMath.Odds(1, nextStep.Level * bonus) else nil
	local rows = {}
	for rank, entry in now do
		table.insert(rows, { Rank = rank, Now = entry.Weight, After = if after then after[rank].Weight else nil })
	end
	return rows
end

return ServerLuck
