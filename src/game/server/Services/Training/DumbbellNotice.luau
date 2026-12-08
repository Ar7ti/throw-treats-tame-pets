--!strict
-- NEW EQUIPMENT (#58, #75; owner reference 2026-11-24): the first time a player's cash reaches the price of their
-- next dumbbell tier the server tells that client once (Event "DumbbellOffer"(tierIndex)) and remembers the tier in
-- the saved DumbbellAnnounced, so every tier is announced once, ever (also after a rejoin). The client shows the
-- banner (Screens/Training/NewEquipment); its UPGRADE button may buy exactly the announced tier
-- (Services/Training/DumbbellShop, source "Banner"). Pure rule: Logic/Dumbbells.ShouldAnnounce.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Net = require(Shared.Net.Net)
local Config = require(Shared.Config.Dumbbells)
local Logic = require(Shared.Logic.Dumbbells)

local DumbbellNotice = { Priority = 61 }

local function check(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local index = Logic.ShouldAnnounce(data.Cash(), data.DumbbellTier(), data.DumbbellAnnounced())
	local tier = index and Config.Tiers[index]
	if not index or not tier then
		return
	end
	data.DumbbellAnnounced(index)
	Net.Event("DumbbellOffer"):FireClient(player, index)
end

local function watch(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	local function update()
		check(player)
	end
	data.Cash.Changed(update)
	data.DumbbellTier.Changed(update)
	update()
end

function DumbbellNotice:Init()
	Net.Event("DumbbellOffer") -- created up front so clients can connect before the first offer
end

function DumbbellNotice:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return DumbbellNotice
