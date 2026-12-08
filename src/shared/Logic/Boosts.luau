--!strict
-- Boost item rules (Config/Boosts): pure, shared by Services/Boosts/BoostShop, the shop cards, the Items tab and the
-- event tray tile.
-- Boosts.Price(item, rate) cash price at income `rate` $/s
-- Boosts.CanBuy(item?, cash, count, rate, shown) -> reason ("Ok" | "NoItem" | "PriceChanged" | "NotEnoughCash"
-- | "Full"), price
-- Boosts.Left(untilTime, now) seconds left (0 = not running)
-- Boosts.CanUse(item?, count, untilTime, now) "Ok" | "NoItem" | "None" (0 owned) | "Full"
-- Boosts.Extend(item, untilTime, now) the new end time after one use
-- Boosts.Multiplier(item, untilTime, now) the item's multiplier while it runs, else 1
-- Boosts.PotionLuck(luckUntil, superUntil, now) pet luck of the potions: the strongest running one (never both)
-- Boosts.Running(untils, now) running boosts { Item, Left }, soonest end first
-- Boosts.Clock(seconds) "9:05" / "1:00:00"
local Config = require("../Config/Boosts")

local Boosts = {}

export type Running = { Item: Config.Item, Left: number }

local function roundUp(value: number, digits: number): number
	if value <= 0 then
		return 0
	end
	local magnitude = 10 ^ math.max(0, math.floor(math.log10(value)) - digits + 1)
	return math.ceil(value / magnitude - 1e-9) * magnitude
end

function Boosts.Price(item: Config.Item, rate: any): number
	local perSecond = if type(rate) == "number" and rate == rate and rate > 0 then rate else 0
	return math.max(item.MinPrice, roundUp(perSecond * item.PriceSeconds, Config.PriceDigits))
end

function Boosts.CanBuy(item: Config.Item?, cash: number, count: number?, rate: any, shown: any): (string, number)
	if not item then
		return "NoItem", 0
	end
	local price = Boosts.Price(item, rate)
	if type(shown) ~= "number" or shown ~= shown or price > shown then
		return "PriceChanged", price
	end
	if (count or 0) >= Config.MaxCount then
		return "Full", price
	end
	if cash < price then
		return "NotEnoughCash", price
	end
	return "Ok", price
end

function Boosts.Left(untilTime: any, now: number): number
	local ends = tonumber(untilTime) or 0
	return math.max(0, ends - now)
end

function Boosts.CanUse(item: Config.Item?, count: number?, untilTime: any, now: number): string
	if not item then
		return "NoItem"
	end
	if (count or 0) < 1 then
		return "None"
	end
	if Boosts.Left(untilTime, now) + item.Seconds > Config.MaxSeconds then
		return "Full"
	end
	return "Ok"
end

function Boosts.Extend(item: Config.Item, untilTime: any, now: number): number
	return now + math.min(Config.MaxSeconds, Boosts.Left(untilTime, now) + item.Seconds)
end

function Boosts.Multiplier(item: Config.Item, untilTime: any, now: number): number
	return if Boosts.Left(untilTime, now) > 0 then item.Multiplier else 1
end

function Boosts.PotionLuck(luckUntil: any, superUntil: any, now: number): number
	local luck = Config.ByKind.Luck
	local super = Config.ByKind.SuperLuck
	return math.max(Boosts.Multiplier(luck, luckUntil, now), Boosts.Multiplier(super, superUntil, now))
end

-- untils: Kind -> end time (os.time).
function Boosts.Running(untils: { [string]: any }, now: number): { Running }
	local list: { Running } = {}
	for _, item in Config.List do
		local left = Boosts.Left(untils[item.Kind], now)
		if left > 0 then
			table.insert(list, { Item = item, Left = left })
		end
	end
	table.sort(list, function(a, b)
		if a.Left ~= b.Left then
			return a.Left < b.Left
		end
		return a.Item.Id < b.Item.Id
	end)
	return list
end

function Boosts.Clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	local hours, minutes, secs = total // 3600, (total % 3600) // 60, total % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, secs)
	end
	return string.format("%d:%02d", minutes, secs)
end

return Boosts
