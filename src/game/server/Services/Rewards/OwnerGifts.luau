--!strict
-- Grants Config/OwnerGifts once per gift id: on join (after the profile loaded) a listed player opens the egg(s)
-- through the normal egg path (Eggs/_EggOpen: PetGrant + the hatch reel), and the id is saved in
-- data.OwnerGiftsClaimed first, so it is never granted twice. NoProgress (Studio mock) players get it too (not saved).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config.OwnerGifts)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local EggOpen = require(ServerScriptService.Game.Services.Eggs._EggOpen)

local OwnerGifts = { Priority = 120 }

-- `list` (Studio scenarios through the DebugBridge) replaces Config/OwnerGifts.List; live code passes nothing.
function OwnerGifts:Grant(player: Player, list: { Config.Gift }?)
	local data = Data[player]
	if not data then
		return
	end
	for _, gift in list or Config.List do
		local egg = Eggs.ById[gift.Egg]
		if gift.UserId == player.UserId and egg and data.OwnerGiftsClaimed()[gift.Id] ~= true then
			if gift.Kind == "Credit" then
				data.OwnerGiftsClaimed[gift.Id](true)
				local credits = data.EggCredits()
				data.EggCredits[gift.Egg]((credits[gift.Egg] or 0) + gift.Amount)
				Notify:ShowSuccess(`A gift for you: {gift.Amount} {egg.Name}! Open it in the Shop`, player)
				continue
			end
			if not PetGrant:HasRoom(player, gift.Amount) then
				Notify:ShowError("You have a gift waiting! Make room in your inventory and rejoin", player)
				continue
			end
			data.OwnerGiftsClaimed[gift.Id](true) -- saved before the grant: never twice
			EggOpen.Open(player, egg, gift.Amount)
			Notify:ShowSuccess(`A gift for you: {gift.Amount} {egg.Name}!`, player)
		end
	end
end

function OwnerGifts:Init() end

function OwnerGifts:Start()
	local function join(player: Player)
		Data.Service:waitForData(player)
		task.wait(3) -- let the HUD and the hatch reel load first
		if player.Parent == Players then
			self:Grant(player)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
end

return OwnerGifts
