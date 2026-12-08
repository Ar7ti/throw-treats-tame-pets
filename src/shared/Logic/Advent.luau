--!strict
local Config = require("../Config/Advent")
local Pets = require("../Config/Pets")
local ThrowMath = require("./ThrowMath")
local TreatOrder = require("./TreatOrder")
local Advent = {}

export type Claims = { Year: number, Mask: number }
export type Calendar = { Year: number, Day: number, Teaser: number }
-- Locked: a future date ("SOON"). Free: today's door. Missed: an earlier date not opened yet ("MISSED - claim").
-- Free and Missed doors are claimable.
export type Status = "Locked" | "Opened" | "Free" | "Missed"

function Advent.Calendar(now: number): Calendar
	local date = os.date("!*t", now)
	return {
		Year = date.year,
		Day = if date.month == 12 then date.day else 0,
		Teaser = if date.month == 11 and date.day >= Config.TeaserFrom then 31 - date.day else 0,
	}
end

function Advent.Mask(claims: Claims, year: number): number
	return if claims.Year == year then claims.Mask else 0
end

function Advent.Status(day: number, mask: number, door: any): Status
	if type(door) ~= "number" or door % 1 ~= 0 or door < 1 or door > math.min(day, Config.LastDoor) then
		return "Locked"
	end
	if bit32.btest(mask, bit32.lshift(1, door - 1)) then
		return "Opened"
	end
	return if door == day then "Free" else "Missed"
end

function Advent.Claimable(status: Status): boolean
	return status == "Free" or status == "Missed"
end

function Advent.Mark(mask: number, door: number): number
	return bit32.bor(mask, bit32.lshift(1, door - 1))
end

-- The pet a "ZonePet" door gives: rank `rank` of the zone the player's best throw reached (zone 1 before any throw).
function Advent.ZonePet(bestDistance: any, rank: number): string
	local distance = if type(bestDistance) == "number" and bestDistance == bestDistance then bestDistance else 0
	local zone = ThrowMath.ZoneAt(math.max(0, distance))
	local pool = Pets.ByZone[zone.Index]
	return pool[math.clamp(rank, 1, #pool)].Id
end

-- The food a "Treat" door gives: its own Id, or the next food the player does not own; nil = owns them all.
function Advent.TreatFor(reward: Config.Reward, owned: { [string]: boolean }): string?
	if reward.Id then
		return reward.Id
	end
	local nextTreat = TreatOrder.Next(owned)
	return if nextTreat then nextTreat.Id else nil
end

-- How many pets a door grants with its Extra chain (the inventory must have that much room before it opens).
function Advent.PetsIn(reward: Config.Reward?): number
	local n = 0
	while reward do
		if reward.Kind == "Egg" or reward.Kind == "Pet" or reward.Kind == "ZonePet" then
			n += reward.Amount or 1
		end
		reward = reward.Extra
	end
	return n
end

return Advent
