--!strict
-- Daily login streak (Config/Rewards, Logic/Daily; ): one claim per UTC day, the streak grows on
-- consecutive days and starts again at Day 1 after a missed day; rewards scale with the player's income and training
-- level and grow every finished week. Remote ClaimDaily() -> (ok, message, rewardDay). Publishes player attributes for
-- the UI (invariant 5: server values only): DailyClaimable (bool), DailyDay (reward index the next claim gives),
-- DailyNextAt (unix time the next claim opens, 0 = now), DailyStreakDay (the streak day the next claim gives, or
-- today's once claimed), DailyStreak (claimed days in a row, 0 = broken), DailyResetAt (unix time the streak breaks,
-- 0 = none), DailyTiles (JSON: the 7 days of that week with what each pays at the player's income now). Re-checked
-- every Rewards.DailyCheckSeconds (midnight, income changes). In December opening today's Advent door keeps the streak.
-- Studio (DebugBridge): DebugState(player), DebugSetDay(player, streak, daysAgo), DebugClaim(player).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Advent = require(script.Parent._AdventRewards)
local AdventConfig = require(ReplicatedStorage.Shared.Config.Advent)
local Daily = require(ReplicatedStorage.Shared.Logic.Daily)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Day = require(ReplicatedStorage.Shared.Logic.Day)
local FlightRewardsConfig = require(ReplicatedStorage.Shared.Config.FlightRewards)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local IncomeService = require(script.Parent.Parent.IncomeService)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local DailyRewards = { Priority = 60 }

local function today(): number
	return Day.Index(os.time())
end

function DailyRewards:Publish(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local state = data.Daily()
	local now = today()
	local allowed, streakDay, index = Daily.Preview(state, now)
	local shownDay = if allowed then streakDay else math.max(1, state.Streak)
	local adventClaim = Advent.Publish(player)
	player:SetAttribute("DailyClaimable", if Advent.Calendar(player).Day > 0 then adventClaim else allowed)
	player:SetAttribute("DailyDay", index)
	player:SetAttribute("DailyNextAt", Daily.NextClaimAt(state, now))
	player:SetAttribute("DailyStreakDay", shownDay)
	player:SetAttribute("DailyStreak", if Daily.ResetAt(state, now) > 0 then state.Streak else 0)
	player:SetAttribute("DailyResetAt", Daily.ResetAt(state, now))
	local income, power = IncomeService:Rate(player), data.Power()
	local tiles = {}
	local first = Daily.Week(shownDay)
	for day = first, first + #Rewards.Daily - 1 do
		local paid = Daily.Reward(day, income, power)
		table.insert(tiles, { Day = day, Cash = paid.Cash, Power = paid.Power, Luck = paid.LuckSeconds })
	end
	local encoded = HttpService:JSONEncode({ Bonus = Daily.Bonus(first), Tiles = tiles })
	if player:GetAttribute("DailyTiles") ~= encoded then
		player:SetAttribute("DailyTiles", encoded)
	end
end

function DailyRewards:Claim(player: Player): (boolean, string, number?)
	local data = Data[player]
	if not data then
		return false, "Still loading", nil
	end
	if Advent.Calendar(player).Day > 0 then
		return false, "Open an Advent door instead", nil
	end
	local state, index = Daily.Claim(data.Daily(), today())
	if not state then
		Notify:ShowError("Already claimed today, come back tomorrow!", player)
		return false, "Already claimed", nil
	end
	local paid = Daily.Reward(state.Streak, IncomeService:Rate(player), data.Power())
	-- Record the claim first, then pay in the same step (no yield).
	data.Daily(state)
	local parts = {}
	if paid.Cash > 0 then
		data.Cash(CashCap.Add(data.Cash(), paid.Cash))
		data.Stats.CashEarned(function(total: number)
			return total + paid.Cash
		end)
		table.insert(parts, "+" .. Format.Cash(paid.Cash))
	end
	if paid.Power > 0 then
		data.Power(data.Power() + paid.Power)
		table.insert(parts, `+{Format.Short(paid.Power)} Throw XP`)
	end
	if paid.LuckSeconds > 0 then
		local untilTime = math.max(data.LuckPotionUntil(), os.time()) + paid.LuckSeconds
		data.LuckPotionUntil(untilTime)
		player:SetAttribute(FlightRewardsConfig.Potion.Attribute, untilTime)
		table.insert(parts, `x{FlightRewardsConfig.Potion.Multiplier} luck {paid.LuckSeconds // 60} min`)
	end
	Notify:ShowSuccess(`Day {state.Streak}: {table.concat(parts, "  ")}`, player)
	soundController:PlaySFX(Audio.Server.DailyClaim, player)
	self:Publish(player)
	return true, "Claimed", index
end

-- Opens one Advent door (today's or a missed one); the server validates the door against its own calendar.
function DailyRewards:ClaimAdvent(player: Player, door: any): (boolean, string)
	local ok, message = Advent.Claim(player, door)
	-- Today's Advent door is the day's login: the streak is kept (the door is that day's reward).
	local data = Data[player]
	if ok and data and door == Advent.Calendar(player).Day then
		data.Daily(Daily.Keep(data.Daily(), today()))
	end
	self:Publish(player)
	return ok, message
end

function DailyRewards:DebugAdventDate(player: Player, now: number?): boolean
	if not Advent.DebugDate(player, now) then
		return false
	end
	self:Publish(player)
	return true
end

function DailyRewards:DebugState(player: Player): { [string]: any }?
	local data = Data[player]
	if not data then
		return nil
	end
	local state = data.Daily()
	local now = today()
	local allowed, streakDay = Daily.Preview(state, now)
	return {
		Streak = state.Streak,
		LastClaimDay = state.LastClaimDay,
		Today = now,
		Claimable = allowed,
		NextDay = streakDay,
		ResetAt = Daily.ResetAt(state, now),
		NextAt = Daily.NextClaimAt(state, now),
		Paid = Daily.Reward(streakDay, IncomeService:Rate(player), data.Power()),
		Cash = data.Cash(),
		Power = data.Power(),
		PotionUntil = data.LuckPotionUntil(),
	}
end

-- Studio: a saved streak of `streak` days whose last claim was `daysAgo` UTC days ago (0 = today).
function DailyRewards:DebugSetDay(player: Player, streak: any, daysAgo: any): boolean
	assert(RunService:IsStudio(), "Studio only")
	local data = Data[player]
	if not data then
		return false
	end
	local days = math.floor(tonumber(daysAgo) or 1)
	data.Daily({ Streak = math.max(0, math.floor(tonumber(streak) or 0)), LastClaimDay = today() - days })
	self:Publish(player)
	return true
end

function DailyRewards:DebugClaim(player: Player): (boolean, string, number?)
	assert(RunService:IsStudio(), "Studio only")
	return self:Claim(player)
end

function DailyRewards:Init()
	Net.Handle("ClaimAdvent", function(player, door)
		return self:ClaimAdvent(player, door)
	end, AdventConfig.RequestsPerSecond)
	Net.Handle("ClaimDaily", function(player)
		return self:Claim(player)
	end, Rewards.ClaimRequestsPerSecond)
end

function DailyRewards:Start()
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
	-- One loop for the whole server (bounded by the player count per pass).
	while true do
		task.wait(Rewards.DailyCheckSeconds)
		for _, player in Players:GetPlayers() do
			self:Publish(player)
		end
	end
end

return DailyRewards
