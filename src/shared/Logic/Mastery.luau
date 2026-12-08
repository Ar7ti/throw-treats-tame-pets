--!strict
-- Zone mastery rules (Config/Mastery). Pure; the server (Services/Mastery) and the pacing sim use the same functions.
-- Mastery.BestZone(bestDistance) Config/Zones entry of the farthest zone reached (zone 1 before a throw)
-- Mastery.Counts(landedIndex, bestDistance) does this landing count (best zone or Config.Behind short of it, once
-- the best zone is Config.FromZone or farther)?
-- Mastery.Entry(saved, zoneId) a clean { Throws, Claimed } for a zone (junk / missing -> 0)
-- Mastery.Land(saved, zoneId) the zone's entry after one more best-zone landing + the milestone
-- number it reached (nil = none); the saved table is not changed
-- Mastery.Progress(entry) landings towards the next milestone, landings it needs
-- Mastery.Reward(milestone, income, power) { Cash, Potion, Power } of that milestone
local Config = require("../Config/Mastery")
local ThrowMath = require("./ThrowMath")
local TrainLevel = require("./TrainLevel")
local Zones = require("../Config/Zones")

local Mastery = {}

export type Entry = { Throws: number, Claimed: number }
export type Saved = { [string]: Entry }
export type Reward = { Cash: number, Potion: boolean, Power: number }

local function count(value: any): number
	return if type(value) == "number"
			and value == value
			and value >= 0
			and value < math.huge
		then math.floor(value)
		else 0
end

function Mastery.BestZone(bestDistance: any): Zones.Zone
	return ThrowMath.ZoneAt(count(bestDistance))
end

function Mastery.Counts(landedIndex: number, bestDistance: any): boolean
	local best = Mastery.BestZone(bestDistance).Index
	return best >= Config.FromZone and landedIndex >= best - Config.Behind
end

function Mastery.Entry(saved: any, zoneId: string): Entry
	local raw = if type(saved) == "table" then saved[zoneId] else nil
	if type(raw) ~= "table" then
		return { Throws = 0, Claimed = 0 }
	end
	local throws = count(raw.Throws)
	-- never more milestones than the landings pay for (a junk value cannot grant early or skip ahead)
	return { Throws = throws, Claimed = math.min(count(raw.Claimed), throws // Config.Throws) }
end

function Mastery.Land(saved: any, zoneId: string): (Entry, number?)
	local entry = Mastery.Entry(saved, zoneId)
	entry.Throws += 1
	if entry.Throws // Config.Throws > entry.Claimed then
		entry.Claimed += 1
		return entry, entry.Claimed
	end
	return entry, nil
end

function Mastery.Progress(entry: Entry): (number, number)
	return math.clamp(entry.Throws - entry.Claimed * Config.Throws, 0, Config.Throws), Config.Throws
end

function Mastery.CashSeconds(milestone: number): number
	local cash = Config.Cash
	return math.min(cash.MaxSeconds, cash.Seconds + cash.SecondsPerMilestone * math.max(0, milestone - 1))
end

function Mastery.Reward(milestone: number, income: number, power: number): Reward
	local cash = math.max(Config.Cash.Min, math.floor(math.max(0, income) * Mastery.CashSeconds(milestone)))
	local bump = 0
	if milestone % Config.PowerEvery == 0 then
		local level = TrainLevel.Of(power)
		local need = TrainLevel.PowerFor(level + 1) - TrainLevel.PowerFor(level)
		bump = math.max(1, math.floor(need * Config.PowerShare))
	end
	return { Cash = cash, Potion = milestone % Config.LuckEvery == 0, Power = bump }
end

return Mastery
