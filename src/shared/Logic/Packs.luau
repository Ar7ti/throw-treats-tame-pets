--!strict
-- Developer product grants that scale with the player (Config/Products): cash packs = minutes of the current
-- plot income (never below MinCash), power packs = a share of the current power (never below Power).
local ServerLuck = require("./ServerLuck")
local Products = require("../Config/Products")
local PetEconomy = require("./PetEconomy")

local Packs = {}

export type OwnedPet = { Id: string, Mutation: string, Income: number? }

-- $/s of the pets on the plot: the same live rate the income drip pays (Logic/PetEconomy.PlotRate).
function Packs.IncomePerSec(pets: { [string]: OwnedPet }, plot: { [string]: string }): number
	return PetEconomy.PlotRate(plot, pets :: any)
end

function Packs.CashGrant(product: Products.Product, incomePerSec: number): number
	local minutes = product.IncomeMinutes or 0
	return math.floor(math.max(product.MinCash or 0, minutes * 60 * math.max(0, incomePerSec)))
end

function Packs.PowerGrant(product: Products.Product, power: number): number
	return math.floor(math.max(product.Power or 0, (product.PowerPercent or 0) * math.max(0, power)))
end

-- "Cash" | "Power" | "ServerLuck" | "GiftPass" | "Egg" | nil (unknown key)
function Packs.Kind(productKey: string): string?
	local product = Products.Products[productKey]
	if not product then
		return nil
	end
	if ServerLuck.StepFor(productKey) then
		return "ServerLuck"
	end
	if product.IncomeMinutes then
		return "Cash"
	end
	if product.Power then
		return "Power"
	end
	if product.GiftPass then
		return "GiftPass"
	end
	return "Egg"
end

-- Product key for a Roblox product id; id 0 (SOON) never matches.
function Packs.KeyForId(productId: number): string?
	if productId == 0 then
		return nil
	end
	for key, product in Products.Products do
		if product.Id == productId then
			return key
		end
	end
	return nil
end

return Packs
