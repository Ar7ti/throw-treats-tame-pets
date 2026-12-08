--!strict
-- Pet Index rules: which pets are in the Index, the reward of each (Config/IndexRewards) and the
-- claim rules the server applies (discovered AND not yet claimed). Pure: the server service and the window share it.
local Config = require("../Config/IndexRewards")
local Pets = require("../Config/Pets")
local Zones = require("../Config/Zones")
local ThrowMath = require("./ThrowMath")

local IndexRewards = {}

export type Reward = { Cash: number, Power: number }

-- The 8 throw pets of a zone, by rank. Built once per zone and cached (read-only: callers never change the list).
local zonePets: { [number]: { Pets.Pet } } = {}
function IndexRewards.ZonePets(zoneIndex: number): { Pets.Pet }
	local cached = zonePets[zoneIndex]
	if cached then
		return cached
	end
	local list = {}
	for _, pet in Pets.List do
		if pet.Zone == zoneIndex then
			table.insert(list, pet)
		end
	end
	table.sort(list, function(a, b)
		return a.Rank < b.Rank
	end)
	table.freeze(list)
	zonePets[zoneIndex] = list
	return list
end

-- Only throw pets (zones 1..6) are in the Index; egg / special pets are not.
function IndexRewards.InIndex(petId: string): boolean
	local pet = Pets.ById[petId]
	return pet ~= nil and pet.Id == petId and pet.Zone >= 1 and Zones.List[pet.Zone] ~= nil
end

function IndexRewards.Reward(petId: string): Reward?
	if not IndexRewards.InIndex(petId) then
		return nil
	end
	local pet = Pets.ById[petId]
	local zone = Zones.List[pet.Zone]
	local bonus = Config.RankBonus[pet.Rank] or 1
	local cash = math.max(Config.MinCash, pet.IncomePerSec * Config.CashSeconds * bonus)
	local level = math.max(1, zone.PowerLevel * Config.EntryLevelShare)
	local levelPower = ThrowMath.PowerFor(level + Config.PowerLevels) - ThrowMath.PowerFor(level)
	local power = math.max(Config.MinPower, levelPower * bonus)
	return { Cash = math.floor(cash), Power = math.floor(power) }
end

-- Retired ids (Config/Pets.Retired) still count: an old save found "Robin", the Index shows its successor.
local aliasesOf: { [string]: { string } } = {}
for old, new in Pets.Retired do
	aliasesOf[new] = aliasesOf[new] or {}
	table.insert(aliasesOf[new], old)
end

function IndexRewards.Discovered(index: { [string]: boolean }, petId: string): boolean
	if index[petId] == true then
		return true
	end
	for _, old in aliasesOf[petId] or {} do
		if index[old] == true then
			return true
		end
	end
	return false
end

-- "Ok" | "NotInIndex" | "NotDiscovered" | "Claimed"
function IndexRewards.CanClaim(index: { [string]: boolean }, claimed: { [string]: boolean }, petId: string): string
	if not IndexRewards.InIndex(petId) then
		return "NotInIndex"
	end
	if not IndexRewards.Discovered(index, petId) then
		return "NotDiscovered"
	end
	if claimed[petId] == true then
		return "Claimed"
	end
	return "Ok"
end

-- Every claimable pet id, in Index order (zone, then rank).
function IndexRewards.Pending(index: { [string]: boolean }, claimed: { [string]: boolean }): { string }
	local list = {}
	for zone in Zones.List do
		for _, pet in IndexRewards.ZonePets(zone) do
			if IndexRewards.CanClaim(index, claimed, pet.Id) == "Ok" then
				table.insert(list, pet.Id)
			end
		end
	end
	return list
end

-- Discovered / total pets of a zone (the "2/8" bar).
function IndexRewards.Progress(index: { [string]: boolean }, zoneIndex: number): (number, number)
	local found, total = 0, 0
	for _, pet in IndexRewards.ZonePets(zoneIndex) do
		total += 1
		if IndexRewards.Discovered(index, pet.Id) then
			found += 1
		end
	end
	return found, total
end

-- Sum of the rewards of a list of pet ids.
function IndexRewards.Total(petIds: { string }): Reward
	local total = { Cash = 0, Power = 0 }
	for _, petId in petIds do
		local reward = IndexRewards.Reward(petId)
		if reward then
			total.Cash += reward.Cash
			total.Power += reward.Power
		end
	end
	return total
end

return IndexRewards
