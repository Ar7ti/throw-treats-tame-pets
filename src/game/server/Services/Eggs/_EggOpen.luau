--!strict
-- Helper (not a service): opens eggs for a player, used by the cash egg (Eggs/EggShop), receipts
-- (Monetization/Receipts) and the daily Egg reward (Rewards/DailyRewards). Rolls with Logic/EggRoll (the same
-- rows the ODDS window shows), mutation with Logic/Mutation, grants only through Lib/PetGrant, then tells the
-- client to play the hatch reel (remote EggOpened: eggId, { { Uid, Id, Mutation } }). No yields.
-- `quiet` = grant now, reveal later (EggOpen.Reveal): a Robux receipt reveals only after the save
-- that records it (Monetization), so the reel always shows a decided AND saved result.
-- Studio only: EggOpen.ForceNext(player, { { Id, Mutation } }) makes the next rolls of that player these pets (the
-- hatch scenarios need a Common / Legendary / Secret result); live servers never take it (RunService:IsStudio()).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local EggRoll = require(ReplicatedStorage.Shared.Logic.EggRoll)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Mutation = require(ReplicatedStorage.Shared.Logic.Mutation)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local HatchConfig = require(ReplicatedStorage.Shared.Config.HatchReel)
local HatchReel = require(ReplicatedStorage.Shared.Logic.HatchReel)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local EggOpen = {}

export type Opened = { Uid: string, Id: string, Mutation: string }
export type Forced = { Id: string, Mutation: string? }

local rng = Random.new()
local function roll(): number
	return rng:NextNumber()
end

local opened = Net.Event("EggOpened")
local forced = setmetatable({}, { __mode = "k" }) :: { [Player]: { Forced } }
local MAX_FORCED = 10

local function inEgg(egg: Eggs.Egg, petId: string): boolean
	for _, odds in egg.Odds do
		if odds.PetId == petId then
			return true
		end
	end
	return false
end

function EggOpen.ForceNext(player: Player, list: { Forced })
	assert(RunService:IsStudio(), "EggOpen.ForceNext is Studio only")
	local queue = {}
	for index, entry in list do
		if index > MAX_FORCED then
			break
		end
		table.insert(queue, { Id = entry.Id, Mutation = entry.Mutation })
	end
	forced[player] = queue
end

local function forcedRoll(player: Player, egg: Eggs.Egg): (string?, string?)
	local queue = forced[player]
	if not queue or not RunService:IsStudio() then
		return nil, nil
	end
	local entry = table.remove(queue, 1)
	if #queue == 0 then
		forced[player] = nil
	end
	if not entry or not inEgg(egg, entry.Id) then
		return nil, nil
	end
	local mutation = if entry.Mutation and Mutations.ById[entry.Mutation] then entry.Mutation else "None"
	return entry.Id, mutation
end

-- direct = the non-random alternative (always egg.NonRandom.PetId, no mutation roll).
function EggOpen.Open(player: Player, egg: Eggs.Egg, amount: number, direct: boolean?, quiet: boolean?): { Opened }
	local data = Data[player]
	assert(data, "EggOpen: data not loaded")
	local results: { Opened } = {}
	for _ = 1, amount do
		local petId, mutation
		if direct then
			petId, mutation = egg.NonRandom.PetId, "None"
		else
			petId, mutation = forcedRoll(player, egg)
			petId = petId or EggRoll.Roll(egg, roll)
			mutation = mutation or Mutation.Roll(roll, 1)
		end
		local uid = PetGrant:Grant(player, petId :: string, mutation :: string)
		if uid then
			table.insert(results, { Uid = uid, Id = petId :: string, Mutation = mutation :: string })
		end
	end
	data.EggsOpened(data.EggsOpened() + #results)
	if not quiet then
		EggOpen.Reveal(player, egg.Id, results)
	end
	return results
end

-- Tells the client what came out of the egg (it plays the hatch reel onto exactly these pets).
-- a Big pet (Mythic / Secret / Rainbow, Logic/HatchReel.Big) is announced to the whole server.
-- Sent with the reveal (after the save for Robux), at most HatchConfig.Announce.Max lines per opening.
function EggOpen.Reveal(player: Player, eggId: string, results: { Opened })
	if #results > 0 and player.Parent ~= nil then
		opened:FireClient(player, eggId, results)
		local sent = 0
		for _, result in results do
			local pet = Pets.ById[result.Id]
			local rank = if pet then Rarities.Order[pet.Rarity] else nil
			if pet and sent < HatchConfig.Announce.Max and HatchReel.Big(HatchConfig.Reveal, rank, result.Mutation) then
				sent += 1
				local mutation = if result.Mutation ~= "None" and Mutations.ById[result.Mutation]
					then `{Mutations.ById[result.Mutation].Name} `
					else ""
				Notify:ShowAll(
					"success",
					`{player.DisplayName} hatched a {mutation}{pet.Rarity} {pet.Name}!`,
					HatchConfig.Announce.Seconds
				)
			end
		end
	end
end

return EggOpen
