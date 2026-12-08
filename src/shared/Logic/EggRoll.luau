--!strict
-- Egg rolls and the ODDS rows (Config/Eggs). The ODDS window renders exactly OddsRows(egg), and the server rolls
-- with exactly Entries(egg), both straight from Config/Eggs.Odds, so the shown odds are the real odds (invariant 5).
local Eggs = require("../Config/Eggs")
local Mutations = require("../Config/Mutations")
local Pets = require("../Config/Pets")
local Weighted = require("./Weighted")

local EggRoll = {}

export type OddsRow = { PetId: string, Name: string, Rarity: string, Chance: number, Percent: string }

function EggRoll.Entries(egg: Eggs.Egg): { Weighted.Entry<string> }
	local entries = table.create(#egg.Odds)
	for _, odds in egg.Odds do
		table.insert(entries, { Value = odds.PetId, Weight = odds.Chance })
	end
	return entries
end

function EggRoll.Roll(egg: Eggs.Egg, rng: () -> number): string
	return Weighted.Pick(EggRoll.Entries(egg), rng)
end

-- 0.4 -> "40%", 0.04 -> "4%", 0.005 -> "0.5%", 0.0001 -> "0.01%" (up to 2 decimals, no trailing zeros).
function EggRoll.PercentText(chance: number): string
	local text = string.format("%.2f", chance * 100)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text .. "%"
end

function EggRoll.OddsRows(egg: Eggs.Egg): { OddsRow }
	local rows = table.create(#egg.Odds)
	for _, odds in egg.Odds do
		local pet = Pets.ById[odds.PetId]
		table.insert(rows, {
			PetId = odds.PetId,
			Name = if pet then pet.Name else odds.PetId,
			Rarity = if pet then pet.Rarity else "Common",
			Chance = odds.Chance,
			Percent = EggRoll.PercentText(odds.Chance),
		})
	end
	return rows
end

-- Mutation chances every random egg pet also rolls (Logic/Mutation at luck 1, as Eggs/_EggOpen does), shown under
-- the ODDS rows: "Mutations: Frost 7% · Golden 2% · Rainbow 0.5%".
function EggRoll.MutationText(): string
	local parts = {}
	for _, mutation in Mutations.List do
		if mutation.Id ~= "None" then
			table.insert(parts, `{mutation.Name} {EggRoll.PercentText(mutation.Chance)}`)
		end
	end
	return "Mutations: " .. table.concat(parts, " · ")
end

-- Which egg (and how many) a developer product key buys. Direct = the non-random alternative (one fixed pet).
export type EggProduct = { Egg: Eggs.Egg, Amount: number, Direct: boolean }

function EggRoll.ForProduct(productKey: string): EggProduct?
	for _, egg in Eggs.List do
		if egg.NonRandom.ProductKey == productKey then
			return { Egg = egg, Amount = 1, Direct = true }
		end
		for amount, key in egg.ProductKeys do
			if key == productKey then
				return { Egg = egg, Amount = amount, Direct = false }
			end
		end
	end
	return nil
end

return EggRoll
