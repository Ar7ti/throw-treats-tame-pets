--!strict
-- Egg pets earn a share of the player's CURRENT best pet / §7: "a purchase never loses value"),
-- computed live wherever income is computed (PetEconomy plot rate + offline, Packs, inventory/ODDS/egg cards):
-- EggIncome.BestRate(pets) best BASE $/s (Config IncomePerSec, no mutation) among owned
-- NON-egg pets (unknown ids 0)
-- EggIncome.Rate(petId, mutationId, bestRate, level) $/s of ANY pet: throw pet = IncomePerSec x mutation; egg pet =
-- IncomePercent x max(bestRate, Eggs.MinBestRate) x its own mutation;
-- both x Logic/PetLevel.Multiplier(level) (Frosty's pet levels,
-- nil / missing level = Lv 1 = x1)
-- EggIncome.CashPrice(egg, bestRate) cash price of a cash egg (nil = Robux only), grows with the best pet
-- fix (2026-11-25): a mutation multiplies ONLY its own pet, once. bestRate used to carry the best pet's mutation
-- too, so a Crystal / Rainbow best pet (x10 / x20) also multiplied every egg / special pet, and placing one such pet
-- could add ~7x the plot's income. Now bestRate is the best non-egg pet's BASE income; the egg pet's own mutation
-- still multiplies its share (a Rainbow Premium pet = 20 x its share). Egg pets never count as "best" (no compounding).
-- A saved pet field Income (written by #32 drafts) is tolerated but ignored.
local Eggs = require("../Config/Eggs")
local Mutations = require("../Config/Mutations")
local Pets = require("../Config/Pets")
local PetLevel = require("./PetLevel")

local EggIncome = {}

export type OwnedPet = { Id: string, Mutation: string, Income: number?, Level: number? }

local function multiplier(mutationId: string?): number
	local mutation = Mutations.ById[mutationId or "None"]
	return if mutation then mutation.IncomeMultiplier else 1
end

function EggIncome.BestRate(pets: { [string]: OwnedPet }): number
	local best = 0
	for _, owned in pets do
		local pet = Pets.ById[owned.Id]
		-- egg pets (fixed $/s since ) and the %-income calendar pet never set the best rate
		if pet and not pet.IncomePercent and not pet.Egg then
			best = math.max(best, pet.IncomePerSec)
		end
	end
	return best
end

-- BestRate stays the best BASE income (no mutation, no level): a level multiplies only its own pet, once.
function EggIncome.Rate(petId: string, mutationId: string?, bestRate: number?, level: number?): number
	local pet = Pets.ById[petId]
	if not pet then
		return 0
	end
	local own = multiplier(mutationId) * PetLevel.Multiplier(level)
	if pet.IncomePercent then
		return pet.IncomePercent * math.max(bestRate or 0, Eggs.MinBestRate) * own
	end
	return pet.IncomePerSec * own
end

function EggIncome.CashPrice(egg: Eggs.Egg, bestRate: number): number?
	if not egg.CashPrice then
		return nil
	end
	local minutes = egg.CashBestMinutes or 0
	return math.floor(math.max(egg.CashPrice, minutes * 60 * math.max(0, bestRate)))
end

return EggIncome
