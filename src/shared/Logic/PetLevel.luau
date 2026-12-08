--!strict
-- Pet levels (Config/PetLevels; Frosty the Pet Wizard). Pure, Lune-tested:
-- PetLevel.Read(level) saved OwnedPet.Level -> 1 .. Max (missing / junk = 1: old saves load as Lv 1)
-- PetLevel.Multiplier(level) income factor of that level (Lv 1 = 1), used by Logic/EggIncome.Rate
-- PetLevel.Price(rate, level) cash for the NEXT level of a pet earning `rate` $/s now; nil at Max
-- PetLevel.CanBuy(cash, rate, level) -> (ok, reason "Ok" | "Max" | "NotEnoughCash", price)
local PetLevels = require("../Config/PetLevels")

local PetLevel = {}

function PetLevel.Read(level: any): number
	if type(level) ~= "number" or level ~= level then
		return 1
	end
	return math.clamp(math.floor(level), 1, PetLevels.Max)
end

function PetLevel.Multiplier(level: any): number
	return 1 + PetLevels.BonusPerLevel * (PetLevel.Read(level) - 1)
end

function PetLevel.Price(rate: number, level: any): number?
	local current = PetLevel.Read(level)
	if current >= PetLevels.Max then
		return nil
	end
	local safe = if type(rate) == "number" and rate == rate and rate > 0 then rate else 0
	local price = safe * PetLevels.PriceSeconds * PetLevels.PriceGrowth ^ (current - 1)
	return math.floor(math.max(PetLevels.PriceMin, price))
end

function PetLevel.CanBuy(cash: number, rate: number, level: any): (boolean, string, number?)
	local price = PetLevel.Price(rate, level)
	if not price then
		return false, "Max", nil
	end
	if type(cash) ~= "number" or cash < price then
		return false, "NotEnoughCash", price
	end
	return true, "Ok", price
end

return PetLevel
