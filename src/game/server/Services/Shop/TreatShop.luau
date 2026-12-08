--!strict
-- BuyTreat buys and equips any current treat if the player can afford its listed price and stands in the Food Shop
-- stall's cylinder or on a TreatShop pad's.
-- EquipTreat equips an owned treat. Price check, cash and ownership changes run without yielding. The NEW FOOD!
-- card buys its announced treat from anywhere (BuyAnnounced, remote BuyTreatBanner in Services/Shop/TreatNotice).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local TreatOrder = require(ReplicatedStorage.Shared.Logic.TreatOrder)
local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)

local TreatShop = { Priority = 60 }

-- Is the player inside a cylinder where the "Treats" window opens (with the server's slack, a stretched body box
-- refused)? The Food Shop stall (Config/WalkIn.Zones.Food) or a Map.Shops pad with Shop = "TreatShop"
-- (Zones.ShopPad, Controllers/ShopPads opens the same window there). No such zone on the map: no sale.
function TreatShop:AtStall(player: Player): boolean
	local folder = workspace:FindFirstChild(Treats.Stall.Folder)
	local stall = folder and folder:FindFirstChild(Treats.Stall.Model)
	local zone = stall and stall:FindFirstChild(Treats.Stall.Zone)
	if zone and zone:IsA("BasePart") and WalkIn.ServerContains(player, zone, WalkInConfig.Zones.Food) then
		return true
	end
	local map = workspace:FindFirstChild("Map")
	local shops = map and map:FindFirstChild("Shops")
	for _, model in if shops then shops:GetChildren() else {} do
		local pad = model:FindFirstChild("Pad")
		if
			model:GetAttribute("Shop") == "TreatShop"
			and pad
			and pad:IsA("BasePart")
			and WalkIn.ServerContains(player, pad, WalkInConfig.Zones.ShopPad)
		then
			return true
		end
	end
	return false
end

-- The equipped treat as a player attribute: the client shows that food in the hand on the throw line (#79).
local function publish(player: Player)
	local data = Data[player]
	if data then
		player:SetAttribute("EquippedTreat", data.EquippedTreat())
	end
end

-- skipStall: the NEW FOOD! card's BUY (BuyAnnounced) works from anywhere, for the announced treat only
function TreatShop:Buy(player: Player, treatId: any, skipStall: boolean?): (boolean, string)
	local treat = if type(treatId) == "string" then Treats.ById[treatId] else nil
	local data = Data[player]
	if not treat or not data then
		return false, "Unknown treat"
	end
	local ok, reason = TreatOrder.CanBuy(data.Cash(), data.OwnedTreats(), treatId)
	if reason == "Owned" then
		return self:Equip(player, treatId)
	elseif not skipStall and not self:AtStall(player) then
		Notify:ShowError(Treats.Stall.NotAtStall, player)
		return false, "NotAtStall"
	elseif reason == "NotEnoughCash" then
		Notify:ShowError(`Not enough cash ({Format.Cash(treat.Price)})`, player)
		return false, "Not enough cash"
	elseif not ok then
		return false, "Unknown treat"
	end
	data.Cash(data.Cash() - treat.Price)
	data.OwnedTreats[treat.Id](true)
	data.EquippedTreat(treat.Id)
	publish(player)
	soundController:PlaySFX(Audio.Server.FoodBuy, player)
	return true, "Bought"
end

-- The NEW FOOD! card's BUY (Config/Treats.Banner, Services/Shop/TreatNotice): only the treat the server announced
-- last (saved TreatAnnounced = its Treats.List index) is sold this way, at its listed price, without the stall walk.
function TreatShop:BuyAnnounced(player: Player, treatId: any): (boolean, string)
	local data = Data[player]
	local announced = data and Treats.List[data.TreatAnnounced()]
	if not announced or type(treatId) ~= "string" or announced.Id ~= treatId then
		return false, "Not offered"
	end
	return self:Buy(player, treatId, true)
end

function TreatShop:Equip(player: Player, treatId: any): (boolean, string)
	local data = Data[player]
	if
		type(treatId) ~= "string"
		or not data
		or not Treats.ById[treatId]
		or not TreatOrder.Owns(data.OwnedTreats(), treatId)
	then
		return false, "Not owned"
	end
	data.EquippedTreat(Treats.ById[treatId].Id) -- a retired alias equips the treat it stands for
	publish(player)
	return true, "Equipped"
end

function TreatShop:Init()
	Net.Handle("BuyTreat", function(player, treatId)
		return self:Buy(player, treatId)
	end, Treats.ShopRequestsPerSecond)
	Net.Handle("EquipTreat", function(player, treatId)
		return self:Equip(player, treatId)
	end, Treats.ShopRequestsPerSecond)
end

function TreatShop:Start()
	local function watch(player: Player)
		local data = Data.Service:waitForData(player)
		if data and player.Parent == Players then
			publish(player)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return TreatShop
