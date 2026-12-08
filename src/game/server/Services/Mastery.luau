--!strict
-- Zone mastery, server side. Services/Throw calls
-- `Mastery:Landed(player, zone)` once per throw after the pet of a real landing was granted (invariant 1: the zone is
-- the server's own landing). A landing in the best zone (saved BestDistance, already raised at the release) or
-- Config.Behind short of it adds one to that best zone's saved counter (Data.Mastery[zoneId]); every Config.Throws
-- of them is a milestone paid at once, in the same step as the counter (no yield): cash (seconds of the player's
-- plot income), every LuckEvery-th the flight luck potion, every PowerEvery-th a Throw XP bump.
-- Publishes player attributes Config.Attributes (MasteryZone / MasteryCount / MasteryNeed / MasteryLevel) and fires
-- Event Config.Remote to the player with what was paid (the HUD pops it after the reveal).
-- Studio (DebugBridge): DebugState(player), DebugAdd(player, n), DebugReset(player).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local CashCap = require(Shared.Logic.CashCap)
local Config = require(Shared.Config.Mastery)
local Data = require(Shared.Features.Services.DataService.Data).server
local FlightRewards = require(Shared.Logic.FlightRewards)
local FlightRewardsConfig = require(Shared.Config.FlightRewards)
local Logic = require(Shared.Logic.Mastery)
local Net = require(Shared.Net.Net)
local IncomeService = require(ServerScriptService.Game.Services.IncomeService)

local MasteryService = { Priority = 90 }

function MasteryService:Publish(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local zone = Logic.BestZone(data.BestDistance())
	local open = zone.Index >= Config.FromZone
	local entry = Logic.Entry(data.Mastery(), zone.Id)
	local count, need = Logic.Progress(entry)
	local attrs = Config.Attributes
	player:SetAttribute(attrs.Zone, if open then zone.Name else "")
	player:SetAttribute(attrs.Count, count)
	player:SetAttribute(attrs.Need, need)
	player:SetAttribute(attrs.Level, entry.Claimed)
end

-- One landing of `player` in zone index `landed` (Services/Throw, after the grant). Returns the milestone paid, if any.
function MasteryService:Landed(player: Player, landed: number): number?
	local data = Data[player]
	if not data or not Logic.Counts(landed, data.BestDistance()) then
		return nil
	end
	local zone = Logic.BestZone(data.BestDistance())
	local entry, milestone = Logic.Land(data.Mastery(), zone.Id)
	data.Mastery[zone.Id](entry)
	local payload
	if milestone then
		local reward = Logic.Reward(milestone, IncomeService:Rate(player), data.Power())
		data.Cash(function(balance: number)
			return CashCap.Add(balance, reward.Cash)
		end)
		data.Stats.CashEarned(function(total: number)
			return total + reward.Cash
		end)
		if reward.Power > 0 then
			data.Power(data.Power() + reward.Power)
		end
		local potionUntil = 0
		if reward.Potion then
			potionUntil = FlightRewards.PotionUntil(os.time(), data.LuckPotionUntil())
			data.LuckPotionUntil(potionUntil)
			player:SetAttribute(FlightRewardsConfig.Potion.Attribute, potionUntil)
		end
		payload = {
			Zone = zone.Name,
			Milestone = milestone,
			Cash = reward.Cash,
			PotionUntil = potionUntil,
			PotionLuck = if reward.Potion then FlightRewardsConfig.Potion.Multiplier else 0,
			PotionSeconds = if reward.Potion then FlightRewardsConfig.Potion.Seconds else 0,
			Power = reward.Power,
		}
	end
	self:Publish(player)
	if payload then
		Net.Event(Config.Remote):FireClient(player, payload)
	end
	return milestone
end

function MasteryService:DebugState(player: Player): { [string]: any }?
	local data = Data[player]
	if not data then
		return nil
	end
	local zone = Logic.BestZone(data.BestDistance())
	local entry = Logic.Entry(data.Mastery(), zone.Id)
	local count, need = Logic.Progress(entry)
	return {
		Zone = zone.Id,
		ZoneIndex = zone.Index,
		Open = zone.Index >= Config.FromZone,
		Throws = entry.Throws,
		Claimed = entry.Claimed,
		Count = count,
		Need = need,
		Cash = data.Cash(),
		Power = data.Power(),
		PotionUntil = data.LuckPotionUntil(),
	}
end

-- Studio: n landings in the player's best zone, through the same path as a real landing.
function MasteryService:DebugAdd(player: Player, n: any): { number }
	assert(RunService:IsStudio(), "Studio only")
	local data = Data[player]
	local paid = {}
	if not data then
		return paid
	end
	local zone = Logic.BestZone(data.BestDistance())
	for _ = 1, math.clamp(tonumber(n) or 1, 1, 200) do
		local milestone = self:Landed(player, zone.Index)
		if milestone then
			table.insert(paid, milestone)
		end
	end
	return paid
end

function MasteryService:DebugReset(player: Player): boolean
	assert(RunService:IsStudio(), "Studio only")
	local data = Data[player]
	if not data then
		return false
	end
	data.Mastery({})
	self:Publish(player)
	return true
end

function MasteryService:Init()
	Net.Event(Config.Remote)
end

function MasteryService:Start()
	local function watch(player: Player)
		Data.Service:waitForData(player)
		if player.Parent == Players then
			self:Publish(player)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return MasteryService
