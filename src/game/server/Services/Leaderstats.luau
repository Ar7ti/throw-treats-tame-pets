--!strict
-- Roblox player list (Tab) stats, every player shows their cash and how many pets they have found
-- in total. Folder `leaderstats` under the Player (Roblox draws it in the player list):
-- Cash StringValue, Logic/Format.Cash of data.Cash (short "$16.9B"; an IntValue would print 16,900,000,000)
-- Pets Found IntValue, data.Stats.PetsFound (every pet ever granted, PetGrant keeps it; never goes down)
-- Read-only mirror of saved data, updated on Changed (no loop); connections dropped when the player leaves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Format = require(Shared.Logic.Format)

local Leaderstats = { Priority = 80 }

local unsubscribe: { [Player]: { () -> () } } = {}

local function watch(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players or unsubscribe[player] then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Parent = folder
	local found = Instance.new("IntValue")
	found.Name = "Pets Found"
	found.Parent = folder
	local function update()
		cash.Value = Format.Cash(tonumber(data.Cash()) or 0)
		found.Value = math.floor(tonumber(data.Stats.PetsFound()) or 0)
	end
	update()
	folder.Parent = player
	unsubscribe[player] = { data.Cash.Changed(update), data.Stats.PetsFound.Changed(update) }
end

function Leaderstats:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, stop in unsubscribe[player] or {} do
			stop()
		end
		unsubscribe[player] = nil
	end)
end

return Leaderstats
