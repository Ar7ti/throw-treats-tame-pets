--!strict
-- NEW FOOD!:
-- the first time a player's cash covers the lowest treat they do not own, the server tells that client once (Event
-- "TreatOffer"(treatId)) and saves its Config/Treats.List index in TreatAnnounced, so every treat is announced once,
-- ever (also after a rejoin). The client shows the card (Screens/Shop/NewFood); its BUY (Function "BuyTreatBanner")
-- buys exactly the announced treat from anywhere (TreatShop:BuyAnnounced). Pure rule: Logic/TreatOrder.Announce.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Net = require(Shared.Net.Net)
local Treats = require(Shared.Config.Treats)
local TreatOrder = require(Shared.Logic.TreatOrder)
local TreatShop = require(script.Parent.TreatShop)

local TreatNotice = { Priority = 62 }

local function check(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local index = TreatOrder.Announce(data.Cash(), data.OwnedTreats(), data.TreatAnnounced())
	local treat = index and Treats.List[index]
	if not index or not treat then
		return
	end
	data.TreatAnnounced(index)
	Net.Event("TreatOffer"):FireClient(player, treat.Id)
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
	data.OwnedTreats.Changed(update)
	update()
end

function TreatNotice:Init()
	Net.Event("TreatOffer") -- created up front so clients can connect before the first offer
	Net.Handle("BuyTreatBanner", function(player, treatId)
		return TreatShop:BuyAnnounced(player, treatId)
	end, Treats.ShopRequestsPerSecond)
end

function TreatNotice:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return TreatNotice
