--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Advent)
local Advent = require(Shared.Logic.Advent)
local Data = require(Shared.Features.Services.DataService.Data).server
local Eggs = require(Shared.Config.Eggs)
local EggOpen = require(script.Parent.Parent.Eggs._EggOpen)
local Income = require(script.Parent.Parent.IncomeService)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local TreatOrder = require(Shared.Logic.TreatOrder)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local Rewards = {}
local dates: { [Player]: number } = {}

function Rewards.Calendar(player: Player): Advent.Calendar
	return Advent.Calendar(dates[player] or os.time())
end

function Rewards.DebugDate(player: Player, now: number?): boolean
	if not RunService:IsStudio() or player:GetAttribute("DataMock") ~= true then
		return false
	end
	dates[player] = now
	return true
end

function Rewards.Publish(player: Player): boolean
	local data = Data[player]
	if not data then
		return false
	end
	local calendar = Rewards.Calendar(player)
	local mask = Advent.Mask(data.AdventClaimed(), calendar.Year)
	local actionable = false
	for door = 1, math.min(calendar.Day, Config.LastDoor) do
		actionable = actionable or Advent.Claimable(Advent.Status(calendar.Day, mask, door))
	end
	player:SetAttribute("AdventMask", mask)
	player:SetAttribute("AdventTeaser", calendar.Teaser)
	player:SetAttribute("AdventDay", calendar.Day)
	player:SetAttribute("AdventLuckUntil", data.AdventLuckUntil())
	return actionable
end

local grant: (Player, any, Config.Reward) -> ()

function Rewards.Claim(player: Player, door: any): (boolean, string)
	local data = Data[player]
	if not data then
		return false, "Still loading"
	end
	local calendar = Rewards.Calendar(player)
	local mask = Advent.Mask(data.AdventClaimed(), calendar.Year)
	if not Advent.Claimable(Advent.Status(calendar.Day, mask, door)) then
		return false, "This door cannot be claimed yet"
	end
	local reward = Config.Rewards[door]
	if not PetGrant:HasRoom(player, Advent.PetsIn(reward)) then
		return false, "Make room in your pet inventory first"
	end

	data.AdventClaimed({ Year = calendar.Year, Mask = Advent.Mark(mask, door) })
	local extra: Config.Reward? = reward
	while extra do
		grant(player, data, extra)
		extra = extra.Extra
	end
	return true, "Opened"
end

-- One reward of a door (a door may chain a second one in Extra). No yield before the data writes.
grant = function(player: Player, data: any, reward: Config.Reward)
	local amount = reward.Amount or 1
	local id = reward.Id or ""
	if reward.Kind == "Treat" then
		id = Advent.TreatFor(reward, data.OwnedTreats()) or ""
	end
	if reward.Kind == "Cash" or (reward.Kind == "Treat" and (id == "" or TreatOrder.Owns(data.OwnedTreats(), id))) then
		local seconds = if reward.Kind == "Cash" then amount else Config.DuplicateTreatSeconds
		local cash = math.floor(math.max(Config.MinCash, seconds * Income:Rate(player)))
		data.Cash(CashCap.Add(data.Cash(), cash))
		data.Stats.CashEarned(data.Stats.CashEarned() + cash)
	elseif reward.Kind == "Luck" then
		data.AdventLuckUntil(math.max(os.time(), data.AdventLuckUntil()) + amount)
	elseif reward.Kind == "Egg" then
		EggOpen.Open(player, Eggs.ById[id], amount) -- a real opening: random pet by the egg's odds + the hatch reel
	elseif reward.Kind == "Treat" then
		data.OwnedTreats[id](true)
	elseif reward.Kind == "Pet" then
		PetGrant:Grant(player, id)
	elseif reward.Kind == "ZonePet" then
		PetGrant:Grant(player, Advent.ZonePet(data.Stats.BestDistance(), reward.Rank or 1), reward.Mutation)
	end
end

Players.PlayerRemoving:Connect(function(player)
	dates[player] = nil
end)

return Rewards
