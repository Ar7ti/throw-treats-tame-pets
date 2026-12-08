--!strict
-- Contract sample service (and a real one): publishes the HUD's server values as player attributes once data
-- has loaded, and logs the load. Feature services follow this shape: a table with Priority, Init, Start.
-- Invariant 5: the HUD shows only server-published values (Data replication or these attributes).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server

local DataProbe = { Priority = 10 }

local function watch(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	local function publish()
		player:SetAttribute("Cash", data.Cash())
		player:SetAttribute("Power", data.Power())
	end
	data.Cash.Changed(publish)
	data.Power.Changed(publish)
	publish()
	player:SetAttribute("DataLoaded", true)
	print(
		`[Data] loaded {player.Name}: Cash {data.Cash()}, Power {data.Power()}, mock {player:GetAttribute("DataMock")}`
	)
end

function DataProbe:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return DataProbe
