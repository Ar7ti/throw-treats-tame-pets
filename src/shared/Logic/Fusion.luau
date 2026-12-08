--!strict
-- Pet fusion rules (Config/Fusion; Frosty the Pet Wizard). Pure, Lune-tested, shared by the server (decides) and the
-- fusion window (shows the same groups, odds and fee):
-- Fusion.Next(mutationId) next mutation on the ladder, nil = cannot fuse (top / event mutation)
-- Fusion.Odds(mutationId) { {Value, Weight} } of the result mutation (Shiny chance included), nil = none
-- Fusion.Roll(mutationId, rng) the result mutation (rng: -> [0, 1))
-- Fusion.Fee(rate) cash fee for a fusion whose input pets earn `rate` $/s each (at level 1)
-- Fusion.Groups(pets, plot) the player's pets grouped by PetId + mutation (ready groups first)
-- Fusion.Pick(uids, pets) the Count uids to fuse from a group: keeps the highest level, spends the lowest
-- Fusion.Check(pets, plot, uids) -> (ok, reason, petId, mutation): reason "Ok" | "NotEnough" | "Unknown" |
-- "NotSame" | "OnPlot" | "Max" | "EventMutation"
-- Fusion.ResultLevel(pets, uids) the level the fused pet keeps (the highest of the inputs)
local FusionConfig = require("../Config/Fusion")
local Mutations = require("../Config/Mutations")
local PetLevel = require("./PetLevel")
local Weighted = require("./Weighted")

local Fusion = {}

export type OwnedPet = { Uid: string?, Id: string, Mutation: string, Level: number? }
export type Group = {
	Key: string,
	Id: string,
	Mutation: string,
	Uids: { string }, -- free pets of this group (not on the plot), best level first
	OnPlot: number, -- pets of this group standing on the plot (not fusable until picked up)
	Next: string?, -- nil = this group cannot be fused
	Ready: boolean, -- at least Count free pets and a next step
}

local ladderIndex: { [string]: number } = {}
for index, id in FusionConfig.Ladder do
	ladderIndex[id] = index
end

function Fusion.Next(mutationId: string?): string?
	local index = ladderIndex[mutationId or "None"]
	if not index then
		return nil
	end
	local nextId = FusionConfig.Ladder[index + 1]
	return if nextId and Mutations.ById[nextId] then nextId else nil
end

function Fusion.Odds(mutationId: string?): { Weighted.Entry<string> }?
	local nextId = Fusion.Next(mutationId)
	if not nextId then
		return nil
	end
	local shiny = FusionConfig.ShinyId
	if nextId == shiny then
		return { { Value = shiny, Weight = 1 } }
	end
	local chance = math.clamp(FusionConfig.ShinyChance, 0, 1)
	return { { Value = nextId, Weight = 1 - chance }, { Value = shiny, Weight = chance } }
end

function Fusion.Roll(mutationId: string?, rng: () -> number): string?
	local odds = Fusion.Odds(mutationId)
	return if odds then Weighted.Pick(odds, rng) else nil
end

function Fusion.Fee(rate: number): number
	local safe = if type(rate) == "number" and rate == rate and rate > 0 then rate else 0
	return math.floor(math.max(FusionConfig.FeeMin, safe * FusionConfig.FeeSeconds))
end

local function onPlotSet(plot: { [string]: string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, uid in plot do
		set[uid] = true
	end
	return set
end

-- Best level first, then the lower uid (older pet) first: stable for the window and the tests.
local function byLevel(pets: { [string]: OwnedPet }): (string, string) -> boolean
	return function(a: string, b: string): boolean
		local la, lb = PetLevel.Read(pets[a].Level), PetLevel.Read(pets[b].Level)
		if la ~= lb then
			return la > lb
		end
		return (tonumber(a) or 0) < (tonumber(b) or 0)
	end
end

function Fusion.Groups(pets: { [string]: OwnedPet }, plot: { [string]: string }): { Group }
	local placed = onPlotSet(plot)
	local byKey: { [string]: Group } = {}
	local list: { Group } = {}
	for uid, pet in pets do
		local mutation = pet.Mutation or "None"
		local key = `{pet.Id}|{mutation}`
		local group = byKey[key]
		if not group then
			group = {
				Key = key,
				Id = pet.Id,
				Mutation = mutation,
				Uids = {},
				OnPlot = 0,
				Next = Fusion.Next(mutation),
				Ready = false,
			}
			byKey[key] = group
			table.insert(list, group)
		end
		if placed[uid] then
			group.OnPlot += 1
		else
			table.insert(group.Uids, uid)
		end
	end
	for _, group in list do
		table.sort(group.Uids, byLevel(pets))
		group.Ready = group.Next ~= nil and #group.Uids >= FusionConfig.Count
	end
	table.sort(list, function(a: Group, b: Group): boolean
		if a.Ready ~= b.Ready then
			return a.Ready
		end
		local ca, cb = #a.Uids + a.OnPlot, #b.Uids + b.OnPlot
		if ca ~= cb then
			return ca > cb
		end
		return a.Key < b.Key
	end)
	return list
end

-- The highest-level pet survives (its level is kept); the other Count - 1 are the lowest-level ones.
function Fusion.Pick(uids: { string }, pets: { [string]: OwnedPet }): { string }?
	if #uids < FusionConfig.Count then
		return nil
	end
	local sorted = table.clone(uids)
	table.sort(sorted, byLevel(pets))
	local picked = { sorted[1] }
	for index = #sorted, #sorted - FusionConfig.Count + 2, -1 do
		table.insert(picked, sorted[index])
	end
	return picked
end

function Fusion.Check(
	pets: { [string]: OwnedPet },
	plot: { [string]: string },
	uids: any
): (boolean, string, string?, string?)
	if type(uids) ~= "table" or #uids ~= FusionConfig.Count then
		return false, "NotEnough", nil, nil
	end
	local placed = onPlotSet(plot)
	local seen: { [string]: boolean } = {}
	local petId, mutation = nil, nil
	for index = 1, FusionConfig.Count do
		local uid = uids[index]
		if type(uid) ~= "string" or seen[uid] then
			return false, "NotEnough", nil, nil
		end
		seen[uid] = true
		local pet = pets[uid]
		if not pet then
			return false, "Unknown", nil, nil
		end
		if petId == nil then
			petId, mutation = pet.Id, pet.Mutation or "None"
		elseif pet.Id ~= petId or (pet.Mutation or "None") ~= mutation then
			return false, "NotSame", nil, nil
		end
		if placed[uid] then
			return false, "OnPlot", nil, nil
		end
	end
	if not Fusion.Next(mutation) then
		return false, if ladderIndex[mutation :: string] then "Max" else "EventMutation", petId, mutation
	end
	return true, "Ok", petId, mutation
end

function Fusion.ResultLevel(pets: { [string]: OwnedPet }, uids: { string }): number
	local best = 1
	for _, uid in uids do
		local pet = pets[uid]
		if pet then
			best = math.max(best, PetLevel.Read(pet.Level))
		end
	end
	return best
end

return Fusion
