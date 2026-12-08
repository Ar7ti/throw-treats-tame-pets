--!strict
-- Game passes: who owns what, and the real effect of each pass.
-- owned = MarketplaceService.UserOwnsGamePassAsync (Id ~= 0; id 0 = SOON, nobody owns it) OR a gift received
-- (saved GiftedPasses[key], Logic/Shop gift rules, granted by Monetization's ProcessReceipt).
-- Effects: DoubleCash -> IncomeService:Rate x Multiplier; DoubleTraining -> dumbbell + treadmill power x Multiplier;
-- ExtraSlots -> Services/PlotSlots (+Plot.PassSlots), which listens to Passes.OnChanged.
-- Player attributes Pass_<Key> = true for the HUD / shop ("OWNED").
-- Studio: Invoke("call", "Passes", "DebugSet", player, key, bool).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Products = require(ReplicatedStorage.Shared.Config.Products)

local Passes = { Priority = 40 }

local owned: { [Player]: { [string]: boolean } } = {}
local listeners: { (Player, string) -> () } = {}

local function publish(player: Player, key: string)
	local has = Passes:Has(player, key)
	if player:GetAttribute("Pass_" .. key) ~= has then
		player:SetAttribute("Pass_" .. key, has)
	end
	for _, listener in listeners do
		task.spawn(listener, player, key)
	end
end

function Passes:Has(player: Player, key: string): boolean
	local own = owned[player]
	if own and own[key] then
		return true
	end
	local data = Data[player]
	return data ~= nil and data.GiftedPasses()[key] == true
end

-- The pass's multiplier when owned (Products.Passes[key].Multiplier), else 1.
function Passes:Multiplier(player: Player, key: string): number
	local pass = Products.Passes[key]
	if pass and pass.Multiplier and self:Has(player, key) then
		return pass.Multiplier
	end
	return 1
end

-- listener(player, key) after any ownership change of that player.
function Passes.OnChanged(listener: (Player, string) -> ())
	table.insert(listeners, listener)
end

-- A gift receipt (no yield): the recipient owns the pass from now on, saved.
function Passes:GrantGift(player: Player, key: string)
	local data = Data[player]
	assert(data and Products.Passes[key], `Passes: cannot gift {key}`)
	data.GiftedPasses[key](true)
	publish(player, key)
end

function Passes:DebugSet(player: Player, key: string, value: boolean)
	owned[player] = owned[player] or {}
	owned[player][key] = value == true
	publish(player, key)
	return self:Has(player, key)
end

local function check(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	owned[player] = owned[player] or {}
	for key, pass in Products.Passes do
		if pass.Id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
			if player.Parent ~= Players then
				return
			end
			owned[player][key] = ok and has == true
		end
		publish(player, key)
	end
end

function Passes:Init() end

function Passes:Start()
	Players.PlayerAdded:Connect(check)
	Players.PlayerRemoving:Connect(function(player: Player)
		owned[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, bought: boolean)
		if not bought or id == 0 or player.Parent ~= Players then
			return
		end
		for key, pass in Products.Passes do
			if pass.Id == id then
				owned[player] = owned[player] or {}
				owned[player][key] = true
				publish(player, key)
			end
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
end

return Passes
