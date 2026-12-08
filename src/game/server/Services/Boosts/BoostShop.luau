--!strict
-- Boost items, server side (Config/Boosts, Logic/Boosts; ). Bought with in-game CASH only.
-- Net function "BuyBoost"(itemId, shownPrice) -> (ok, reason): re-prices at the player's income now
-- (IncomeService:Rate, no Cash Potion), refuses a price above the one the window showed, a full stack or too little
-- cash; else spends the cash and adds one to saved data.Items[itemId] in one step (no yield between).
-- Net function "UseBoost"(itemId) -> (ok, reason): needs >= 1 owned and room on the timer (Logic/Boosts.CanUse:
-- never past Config/Boosts.MaxSeconds); takes one and extends the boost's saved end time in one step.
-- Timers: the Luck Potion = data.LuckPotionUntil (the flight gift potion's), the others data.BoostUntil[Kind]; the
-- multipliers are read by Lib/Boosts (IncomeService live drip, Throw luck, training gain).
-- Publishes every Boosts.PublishSeconds (bounded loop): player attributes BoostRate ($/s the prices use),
-- LuckPotionUntil and BoostUntil_<Kind> (os.time, 0 = none) for the shop, the Items tab and the event tray tile.
-- Studio: BoostShop:DebugState(player), :DebugGive(player, itemId, count), :DebugClear(player).
-- Config/Boosts.Enabled false: Buy / Use answer (false, "Off"), nothing is published.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Boosts)
local Data = require(Shared.Features.Services.DataService.Data).server
local Format = require(Shared.Logic.Format)
local Logic = require(Shared.Logic.Boosts)
local Net = require(Shared.Net.Net)
local Notify = require(Shared.Features.Services.Notify.Notify)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local BoostLib = require(script.Parent.Parent.Parent.Lib.Boosts)
local IncomeService = require(script.Parent.Parent.IncomeService)

local BoostShop = { Priority = 70 }

local function publish(player: Player)
	local data = Data[player]
	if not data or player.Parent ~= Players then
		return
	end
	local rate = IncomeService:Rate(player)
	if player:GetAttribute(Config.RateAttribute) ~= rate then
		player:SetAttribute(Config.RateAttribute, rate)
	end
	for _, item in Config.List do
		local name = if item.Kind == "Luck" then "LuckPotionUntil" else Config.AttributePrefix .. item.Kind
		local untilTime = BoostLib.UntilOf(player, item.Kind)
		if player:GetAttribute(name) ~= untilTime then
			player:SetAttribute(name, untilTime)
		end
	end
end

local function setUntil(data: any, kind: string, untilTime: number)
	if kind == "Luck" then
		data.LuckPotionUntil(untilTime)
	else
		data.BoostUntil[kind](untilTime)
	end
end

function BoostShop:Buy(player: Player, itemId: any, shownPrice: any): (boolean, string)
	if not Config.Enabled then
		return false, "Off"
	end
	local data = Data[player]
	if not data then
		return false, "NoData"
	end
	local item = if type(itemId) == "string" then Config.ById[itemId] else nil
	local count = if item then tonumber(data.Items()[item.Id]) or 0 else 0
	local reason, price = Logic.CanBuy(item, data.Cash(), count, IncomeService:Rate(player), shownPrice)
	if reason == "NotEnoughCash" then
		Notify:ShowError(`Not enough money! Need {Format.Cash(price - data.Cash())} more`, player)
		return false, reason
	elseif reason == "PriceChanged" then
		publish(player)
		Notify:ShowError("The price changed, try again", player)
		return false, reason
	elseif reason == "Full" then
		Notify:ShowError(`You can hold at most {Config.MaxCount}`, player)
		return false, reason
	elseif reason ~= "Ok" or not item then
		return false, reason
	end
	-- pay, then grant: one step, no yield (invariant 1)
	data.Cash(data.Cash() - price)
	data.Items[item.Id](count + 1)
	Notify:ShowSuccess(string.format(Config.Look.Bought, item.Name), player)
	soundController:PlaySFX(Config.Sounds.Buy, player)
	return true, "Bought"
end

function BoostShop:Use(player: Player, itemId: any): (boolean, string)
	if not Config.Enabled then
		return false, "Off"
	end
	local data = Data[player]
	if not data then
		return false, "NoData"
	end
	local item = if type(itemId) == "string" then Config.ById[itemId] else nil
	local count = if item then tonumber(data.Items()[item.Id]) or 0 else 0
	local now = os.time()
	local current = if item then BoostLib.UntilOf(player, item.Kind) else 0
	local reason = Logic.CanUse(item, count, current, now)
	if reason == "Full" then
		Notify:ShowError(string.format(Config.Look.Full, Config.MaxSeconds // 60) .. " of boost time", player)
		return false, reason
	elseif reason ~= "Ok" or not item then
		return false, reason
	end
	local untilTime = Logic.Extend(item, current, now)
	data.Items[item.Id](count - 1)
	setUntil(data, item.Kind, untilTime)
	publish(player)
	Notify:ShowSuccess(string.format(Config.Look.Used, item.Name, Logic.Clock(untilTime - now)), player)
	soundController:PlaySFX(Config.Sounds.Use, player)
	return true, "Used"
end

function BoostShop:DebugState(player: Player)
	local data = Data[player]
	if not data then
		return nil
	end
	local now = os.time()
	local state = { Rate = IncomeService:Rate(player), Items = table.clone(data.Items()), Left = {}, Prices = {} }
	for _, item in Config.List do
		state.Left[item.Kind] = Logic.Left(BoostLib.UntilOf(player, item.Kind), now)
		state.Prices[item.Id] = Logic.Price(item, state.Rate)
	end
	state.Cash = BoostLib.Cash(player)
	state.Xp = BoostLib.Xp(player)
	state.Luck = BoostLib.PotionLuck(player)
	return state
end

function BoostShop:DebugGive(player: Player, itemId: string, count: number)
	local data = Data[player]
	if data and Config.ById[itemId] then
		data.Items[itemId](math.clamp(math.floor(count), 0, Config.MaxCount))
	end
	return self:DebugState(player)
end

function BoostShop:DebugClear(player: Player)
	local data = Data[player]
	if data then
		for _, item in Config.List do
			data.Items[item.Id](0)
			setUntil(data, item.Kind, 0)
		end
		publish(player)
	end
	return self:DebugState(player)
end

function BoostShop:Init()
	Net.Handle("BuyBoost", function(player, itemId, shownPrice)
		return self:Buy(player, itemId, shownPrice)
	end, Config.RequestsPerSecond.Buy)
	Net.Handle("UseBoost", function(player, itemId)
		return self:Use(player, itemId)
	end, Config.RequestsPerSecond.Use)
end

function BoostShop:Start()
	if not Config.Enabled then
		return -- switched off (Config/Boosts.Enabled): nothing to publish
	end
	while true do -- bounded per tick: one pass over the players
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(publish, player)
			if not ok then
				warn(`[BoostShop] publish failed: {err}`)
			end
		end
		task.wait(Config.PublishSeconds)
	end
end

return BoostShop
