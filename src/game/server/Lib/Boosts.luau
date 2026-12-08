--!strict
-- Boost multipliers for the server systems (not auto-loaded; Config/Boosts, Logic/Boosts). Reads the player's saved
-- timers only, never yields:
-- Boosts.Cash(player) x2 while a Cash Potion runs (IncomeService live drip)
-- Boosts.Xp(player) x2 while an XP Potion runs (DumbbellTraining, Treadmill)
-- Boosts.PotionLuck(player) pet luck of the potions (Throw): the strongest of Luck x1.5 / Super Luck x3
-- The shop / USE side is Services/Boosts/BoostShop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Boosts)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Logic = require(ReplicatedStorage.Shared.Logic.Boosts)

local Boosts = {}

local function untilOf(player: Player, kind: string): number
	local data = Data[player]
	if not data then
		return 0
	end
	if kind == "Luck" then
		return data.LuckPotionUntil()
	end
	return tonumber(data.BoostUntil()[kind]) or 0
end
Boosts.UntilOf = untilOf

-- Config/Boosts.Enabled false: no item timer counts (the gift luck potion still does, as before the items).
function Boosts.Cash(player: Player): number
	if not Config.Enabled then
		return 1
	end
	return Logic.Multiplier(Config.ByKind.Cash, untilOf(player, "Cash"), os.time())
end

function Boosts.Xp(player: Player): number
	if not Config.Enabled then
		return 1
	end
	return Logic.Multiplier(Config.ByKind.Xp, untilOf(player, "Xp"), os.time())
end

function Boosts.PotionLuck(player: Player): number
	local super = if Config.Enabled then untilOf(player, "SuperLuck") else 0
	return Logic.PotionLuck(untilOf(player, "Luck"), super, os.time())
end

return Boosts
