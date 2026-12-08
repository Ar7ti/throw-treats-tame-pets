--!strict
-- The one way to put a new pet into a player's saved inventory (throw landing, eggs, daily rewards, direct buys),
-- so every source keeps NextPetUid, Index and Stats.PetsFound in step. Not a service (Lib/ is not auto-loaded):
-- local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
-- if not PetGrant:HasRoom(player, 1) then ... end -- check BEFORE the throw / purchase prompt (invariant 4)
-- local uid = PetGrant:Grant(player, "IceOtter", Mutation.Roll(rng, luck)) -- nil if data is not loaded
-- Grant never refuses for a full inventory: a paid receipt must always deliver. No yields inside.
-- Optional `extra` (Frosty's fusion, ): Level = the new pet's level (Logic/PetLevel; > 1 is saved),
-- Fused = true: the pet was made from the player's own pets, so it does not count as a newly found pet
-- (Stats.PetsFound / leaderstats "Pets Found" and the tutorial's "Throw" step read that).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Limits = require(ReplicatedStorage.Shared.Config.Limits)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PetLevel = require(ReplicatedStorage.Shared.Logic.PetLevel)
local HotbarData = require(script.Parent.HotbarData)

local PetGrant = {}

-- Pets not on the plot (Limits.InventoryCap counts only these).
function PetGrant:InventoryCount(player: Player): number
	local data = Data[player]
	if not data then
		return 0
	end
	local onPlot: { [string]: boolean } = {}
	for _, uid in data.Plot() do
		onPlot[uid] = true
	end
	local count = 0
	for uid in data.Pets() do
		if not onPlot[uid] then
			count += 1
		end
	end
	return count
end

function PetGrant:HasRoom(player: Player, amount: number): boolean
	return Data[player] ~= nil and self:InventoryCount(player) + amount <= Limits.InventoryCap
end

export type Extra = { Level: number?, Fused: boolean? }

function PetGrant:Grant(player: Player, petId: string, mutationId: string?, extra: Extra?): string?
	local data = Data[player]
	assert(Pets.ById[petId], `PetGrant: unknown pet {petId}`)
	local mutation = mutationId or "None"
	assert(Mutations.ById[mutation], `PetGrant: unknown mutation {mutation}`)
	if not data then
		return nil
	end
	petId = Pets.ById[petId].Id -- a retired alias is granted as its replacement
	-- No Income is stored: egg pets earn a live % of the current best non-egg pet (Logic/EggIncome.Rate).
	local uid = tostring(data.NextPetUid())
	data.NextPetUid(data.NextPetUid() + 1)
	local level = PetLevel.Read(extra and extra.Level)
	data.Pets[uid]({ Uid = uid, Id = petId, Mutation = mutation, Level = if level > 1 then level else nil })
	if not data.Index()[petId] then
		data.Index[petId](true)
	end
	if not (extra and extra.Fused) then
		data.Stats.PetsFound(data.Stats.PetsFound() + 1)
	end
	HotbarData.Add(player, uid) -- a new pet takes the first free hotbar slot, else the backpack
	return uid
end

return PetGrant
