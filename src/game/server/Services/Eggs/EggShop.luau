--!strict
-- Cash eggs (Logic/EggIncome.CashPrice: grows with the best pet; the Regular egg x1 is the no-Robux path). Remote OpenEggCash(eggId) ->
-- (ok, message). Room is checked first; cash is checked and spent in the same step as the grant (invariant 1).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local EggIncome = require(ReplicatedStorage.Shared.Logic.EggIncome)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local EggOpen = require(script.Parent._EggOpen)

local EggShop = { Priority = 60 }

-- Opens one unopened egg the player owns (data.EggCredits, e.g. an owner gift): room first, the count goes down in
-- the same step as the grant (invariant 1).
function EggShop:OpenCredit(player: Player, eggId: any): (boolean, string)
	local egg = if type(eggId) == "string" then Eggs.ById[eggId] else nil
	local data = Data[player]
	if not egg or not data then
		return false, "Unknown egg"
	end
	local have = data.EggCredits()[egg.Id] or 0
	if have < 1 then
		return false, "No egg to open"
	end
	if not PetGrant:HasRoom(player, 1) then
		Notify:ShowError("Inventory full! Place or release pets first", player)
		return false, "Inventory full"
	end
	data.EggCredits[egg.Id](have - 1)
	EggOpen.Open(player, egg, 1)
	return true, "Opened"
end

function EggShop:OpenWithCash(player: Player, eggId: any): (boolean, string)
	local egg = if type(eggId) == "string" then Eggs.ById[eggId] else nil
	if not egg or not egg.CashPrice then
		return false, "This egg is Robux only"
	end
	local data = Data[player]
	if not data then
		return false, "Still loading"
	end
	if not PetGrant:HasRoom(player, 1) then
		Notify:ShowError("Inventory full! Place or release pets first", player)
		return false, "Inventory full"
	end
	local price = EggIncome.CashPrice(egg, EggIncome.BestRate(data.Pets())) :: number
	if data.Cash() < price then
		Notify:ShowError(`Not enough cash ({Format.Cash(price)})`, player)
		return false, "Not enough cash"
	end
	data.Cash(data.Cash() - price)
	EggOpen.Open(player, egg, 1)
	return true, "Opened"
end

-- Studio scenarios (DebugBridge "call"): the next egg rolls of this player give these pets ({ { Id, Mutation } }).
function EggShop:DebugForceRoll(player: Player, list: { EggOpen.Forced })
	EggOpen.ForceNext(player, list)
end

function EggShop:Init()
	Net.Handle("OpenEggCash", function(player, eggId)
		return self:OpenWithCash(player, eggId)
	end, Eggs.CashRequestsPerSecond)
	Net.Handle("OpenEggCredit", function(player, eggId)
		return self:OpenCredit(player, eggId)
	end, Eggs.CashRequestsPerSecond)
end

return EggShop
