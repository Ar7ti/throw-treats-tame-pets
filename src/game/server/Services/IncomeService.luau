--!strict
-- Plot income: pets on the plot pay $/s x mutation multiplier straight into Cash every
-- Config/Income.TickSeconds (no collect button); the client gets IncomeDrip(amount) for the "+$N" coin popup and
-- player attribute IncomeRate ($/s). LastOnline is stamped every Income.StampSeconds so a crash can't overpay.
-- Offline: on join, plot pets earn Logic/PetEconomy.Offline (rate x away, capped, x OfflineMultiplier) once; the
-- client shows it from player attributes OfflineEarned / OfflineSeconds. Owns Cash income + Stats.CashEarned.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Income = require(ReplicatedStorage.Shared.Config.Income)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local PetEconomy = require(ReplicatedStorage.Shared.Logic.PetEconomy)
local ZoneComplete = require(ReplicatedStorage.Shared.Logic.ZoneComplete)
local Boosts = require(script.Parent.Parent.Lib.Boosts)
local Passes = require(script.Parent.Monetization.Passes)
local PlotService = require(script.Parent.PlotService)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local IncomeService = { Priority = 60 }

local MAX_TICK_SECONDS = 5 -- a long server hitch never pays more than this in one drip

local carry: { [Player]: number } = {}
local lastStamp: { [Player]: number } = {}

local function earn(data: any, amount: number)
	data.Cash(function(cash: number)
		return CashCap.Add(cash, amount)
	end)
	data.Stats.CashEarned(function(total: number)
		return total + amount
	end)
end

function IncomeService:Rate(player: Player): number
	local data = Data[player]
	-- the x2 Cash pass doubles the whole plot rate (live drip and offline). Zone complete bonus
	-- (Config/ZoneComplete): +5 % per claimed zone, capped, player-wide and permanent.
	return if data
		then PetEconomy.PlotRate(data.Plot(), data.Pets())
			* Passes:Multiplier(player, "DoubleCash")
			* ZoneComplete.Multiplier(data.ZoneComplete())
		else 0
end

-- The live drip rate: Rate x the Cash Potion while it runs (Config/Boosts). Offline income and every "seconds of
-- income" reward keep Rate, so a potion never inflates them.
function IncomeService:LiveRate(player: Player): number
	return self:Rate(player) * Boosts.Cash(player)
end

-- Grants offline income for the time since LastOnline (once per join), then stamps LastOnline.
function IncomeService:GrantOffline(player: Player): number
	local data = Data[player]
	if not data then
		return 0
	end
	local now = os.time()
	local amount, seconds = PetEconomy.Offline(self:Rate(player), data.LastOnline(), now)
	data.LastOnline(now)
	lastStamp[player] = os.clock()
	if amount > 0 then
		earn(data, amount)
		player:SetAttribute("OfflineSeconds", seconds)
		player:SetAttribute("OfflineEarned", amount)
	end
	return amount
end

-- Studio: pretend the player left `secondsAgo` seconds ago and run the offline grant again.
function IncomeService:DebugOffline(player: Player, secondsAgo: number): number
	local data = Data[player]
	if not data then
		return 0
	end
	data.LastOnline(os.time() - secondsAgo)
	player:SetAttribute("OfflineEarned", nil)
	return self:GrantOffline(player)
end

local function onJoin(player: Player)
	local data = Data.Service:waitForData(player)
	if data and player.Parent == Players then
		IncomeService:GrantOffline(player)
	end
end

local function tick(seconds: number)
	local drip = Net.Event("IncomeDrip")
	for _, player in Players:GetPlayers() do
		local data = Data[player]
		if not data then
			continue
		end
		-- No plot (server full beyond the plot count): the pets aren't shown anywhere, so they don't earn live.
		local rate = if player:GetAttribute("PlotIndex") ~= nil then IncomeService:LiveRate(player) else 0
		if player:GetAttribute("IncomeRate") ~= rate then
			player:SetAttribute("IncomeRate", rate)
		end
		local plot = PlotService:PlotOf(player)
		if plot and plot:GetAttribute("IncomeRate") ~= rate then
			plot:SetAttribute("IncomeRate", rate)
		end
		if rate > 0 then
			local paid, rest = PetEconomy.Drip(rate, seconds, carry[player] or 0)
			carry[player] = rest
			if paid > 0 then
				earn(data, paid)
				if paid >= Income.PopupMinAmount then
					drip:FireClient(player, paid)
				end
			end
		end
		-- Only after GrantOffline ran (it sets lastStamp): stamping first would erase the offline time.
		local stamped = lastStamp[player]
		if stamped and os.clock() - stamped >= Income.StampSeconds then
			lastStamp[player] = os.clock()
			data.LastOnline(os.time())
		end
	end
end

function IncomeService:Init()
	Net.Event("IncomeDrip")
end

function IncomeService:Start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(function(player)
		carry[player] = nil
		lastStamp[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	local last = os.clock()
	while true do
		task.wait(Income.TickSeconds)
		local now = os.clock()
		local ok, err = pcall(tick, math.min(now - last, MAX_TICK_SECONDS))
		last = now
		if not ok then
			warn(`[Income] tick failed: {err}`)
		end
	end
end

return IncomeService
