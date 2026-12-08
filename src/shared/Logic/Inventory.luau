--!strict
-- Pure rules of the Inventory panel (#76, ): which of the pets it lists match the search box and in
-- what order they are drawn. The panel lists the pets off the plot that are not on the hotbar (Logic/Hotbar).
-- Inventory.Modes sort modes in the order of the Sort menu: { Id, Label }
-- Inventory.Default the mode a session starts with
-- Inventory.Matches(pet, query) does one pet match the search text (name or mutation, any case)
-- Inventory.List(uids, pets, rates, query, mode) -> the uids to draw, filtered and sorted (a new list)
local Mutations = require("../Config/Mutations")
local Pets = require("../Config/Pets")
local Rarities = require("../Config/Rarities")

local Inventory = {}

export type OwnedPet = { Id: string, Mutation: string, Level: number? }

Inventory.Modes = {
	{ Id = "Income", Label = "Best $/s" },
	{ Id = "Newest", Label = "Newest" },
	{ Id = "Rarity", Label = "Rarity" },
	{ Id = "Name", Label = "Name" },
}
Inventory.Default = "Income"
Inventory.MaxQuery = 24 -- characters of the search box that are used

local rarityRank = Rarities.Order

local function nameOf(pet: OwnedPet): string
	local definition = Pets.ById[pet.Id]
	return if definition then definition.Name else pet.Id
end

local function mutationOf(pet: OwnedPet): Mutations.Mutation?
	return Mutations.ById[pet.Mutation]
end

local function trim(text: string): string
	return (string.gsub(string.gsub(text, "^%s+", ""), "%s+$", ""))
end

function Inventory.Matches(pet: OwnedPet, query: any): boolean
	if type(query) ~= "string" then
		return true
	end
	local wanted = string.lower(trim(string.sub(query, 1, Inventory.MaxQuery)))
	if wanted == "" then
		return true
	end
	local mutation = mutationOf(pet)
	local haystack = string.lower(nameOf(pet))
	if mutation and mutation.Name ~= "" then
		haystack ..= " " .. string.lower(mutation.Name) .. " " .. string.lower(mutation.Label)
	end
	return string.find(haystack, wanted, 1, true) ~= nil -- plain find: the text is never a pattern
end

-- Newest first: uids are tostring(NextPetUid) at creation, so a bigger number is a newer pet.
local function newer(a: string, b: string): boolean
	local na, nb = tonumber(a) or 0, tonumber(b) or 0
	if na ~= nb then
		return na > nb
	end
	return a > b
end

function Inventory.List(
	uids: { string },
	pets: { [string]: OwnedPet },
	rates: { [string]: number },
	query: any,
	mode: any
): { string }
	local list = {}
	for _, uid in uids do
		local pet = pets[uid]
		if pet and Inventory.Matches(pet, query) then
			table.insert(list, uid)
		end
	end
	local function rate(uid: string): number
		local value = rates[uid]
		return if type(value) == "number" and value == value then value else 0
	end
	local compare: (string, string) -> boolean
	if mode == "Newest" then
		compare = newer
	elseif mode == "Name" then
		compare = function(a, b)
			local na, nb = string.lower(nameOf(pets[a])), string.lower(nameOf(pets[b]))
			if na ~= nb then
				return na < nb
			end
			return newer(a, b)
		end
	elseif mode == "Rarity" then
		-- the rarest pet first; inside one rarity the stronger mutation, then the better income
		compare = function(a, b)
			local da, db = Pets.ById[pets[a].Id], Pets.ById[pets[b].Id]
			local ra = if da then rarityRank[da.Rarity] or 0 else 0
			local rb = if db then rarityRank[db.Rarity] or 0 else 0
			if ra ~= rb then
				return ra > rb
			end
			local ma, mb = mutationOf(pets[a]), mutationOf(pets[b])
			local xa = if ma then ma.IncomeMultiplier else 1
			local xb = if mb then mb.IncomeMultiplier else 1
			if xa ~= xb then
				return xa > xb
			end
			if rate(a) ~= rate(b) then
				return rate(a) > rate(b)
			end
			return newer(a, b)
		end
	else
		compare = function(a, b)
			if rate(a) ~= rate(b) then
				return rate(a) > rate(b)
			end
			return newer(a, b)
		end
	end
	table.sort(list, compare)
	return list
end

return Inventory
