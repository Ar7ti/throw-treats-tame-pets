--!strict
-- Zone complete rules (Config/ZoneComplete): pure, shared by Services/IndexRewards, the Index window and the pacing sim.
-- ZoneComplete.IsComplete(index, zoneIndex) all 8 pets of the zone discovered (retired aliases count)
-- ZoneComplete.Completed(index) zone indexes that are complete, in zone order
-- ZoneComplete.CanClaim(index, claimed, zoneId) "Ok" | "NoZone" | "NotComplete" | "Claimed"
-- ZoneComplete.Pending(index, claimed) zone ids complete and not yet claimed, in zone order
-- ZoneComplete.Reward(zoneIndex) the one-time cash of that zone
-- ZoneComplete.ZoneBonus(zoneIndex) the income bonus one zone adds (0 before BonusFromZone)
-- ZoneComplete.Bonus(claimed) the income bonus fraction (0.15 = +15 %), capped
-- ZoneComplete.RewardText(zoneIndex) "$12.3K + Cash Potion + 5% income"
-- ZoneComplete.Multiplier(claimed) 1 + Bonus
-- ZoneComplete.NewlyComplete(before, after) zone indexes complete in `after` but not in `before`
-- ZoneComplete.Percent(fraction) "+15%"
-- ZoneComplete.Focus(index) the zone the HUD Index chip shows: zone, found, total, reward
local Boosts = require("../Config/Boosts")
local Config = require("../Config/ZoneComplete")
local Zones = require("../Config/Zones")
local Format = require("./Format")
local IndexRewards = require("./IndexRewards")

local ZoneComplete = {}

local zoneById: { [string]: Zones.Zone } = {}
for _, zone in Zones.List do
	zoneById[zone.Id] = zone
end

function ZoneComplete.ZoneById(zoneId: any): Zones.Zone?
	return if type(zoneId) == "string" then zoneById[zoneId] else nil
end

function ZoneComplete.IsComplete(index: { [string]: boolean }, zoneIndex: number): boolean
	local found, total = IndexRewards.Progress(index, zoneIndex)
	return total > 0 and found >= total
end

function ZoneComplete.Completed(index: { [string]: boolean }): { number }
	local list = {}
	for zoneIndex in Zones.List do
		if ZoneComplete.IsComplete(index, zoneIndex) then
			table.insert(list, zoneIndex)
		end
	end
	return list
end

function ZoneComplete.CanClaim(index: { [string]: boolean }, claimed: { [string]: boolean }, zoneId: any): string
	local zone = ZoneComplete.ZoneById(zoneId)
	if not zone then
		return "NoZone"
	end
	if claimed[zone.Id] == true then
		return "Claimed"
	end
	if not ZoneComplete.IsComplete(index, zone.Index) then
		return "NotComplete"
	end
	return "Ok"
end

function ZoneComplete.Pending(index: { [string]: boolean }, claimed: { [string]: boolean }): { string }
	local list = {}
	for _, zone in Zones.List do
		if ZoneComplete.CanClaim(index, claimed, zone.Id) == "Ok" then
			table.insert(list, zone.Id)
		end
	end
	return list
end

function ZoneComplete.Reward(zoneIndex: number): number
	local sum = 0
	for _, pet in IndexRewards.ZonePets(zoneIndex) do
		sum += pet.IncomePerSec
	end
	return math.floor(math.max(Config.MinCash, sum * Config.CashSeconds))
end

-- The zone the HUD's Index chip follows: the farthest zone with a found pet; once that zone is
-- complete, the next one (the next goal). A new player follows zone 1. -> zoneIndex, found, total, reward cash.
function ZoneComplete.Focus(index: { [string]: boolean }): (number, number, number, number)
	local focus = 1
	for zoneIndex in Zones.List do
		local found = IndexRewards.Progress(index, zoneIndex)
		if found > 0 then
			focus = zoneIndex
		end
	end
	if ZoneComplete.IsComplete(index, focus) and Zones.List[focus + 1] then
		local _, nextTotal = IndexRewards.Progress(index, focus + 1)
		if nextTotal > 0 then
			focus += 1
		end
	end
	local found, total = IndexRewards.Progress(index, focus)
	return focus, found, total, ZoneComplete.Reward(focus)
end

function ZoneComplete.ZoneBonus(zoneIndex: number): number
	return if zoneIndex >= Config.BonusFromZone then Config.IncomeBonus else 0
end

-- Only real zone ids count (a junk key in an old save never raises the bonus).
function ZoneComplete.Bonus(claimed: { [string]: boolean }?): number
	local total = 0
	for zoneId, value in claimed or {} do
		local zone = zoneById[zoneId]
		if value == true and zone then
			total += ZoneComplete.ZoneBonus(zone.Index)
		end
	end
	return math.min(Config.MaxBonus, total)
end

function ZoneComplete.Multiplier(claimed: { [string]: boolean }?): number
	return 1 + ZoneComplete.Bonus(claimed)
end

function ZoneComplete.NewlyComplete(before: { [string]: boolean }, after: { [string]: boolean }): { number }
	local list = {}
	for zoneIndex in Zones.List do
		if ZoneComplete.IsComplete(after, zoneIndex) and not ZoneComplete.IsComplete(before, zoneIndex) then
			table.insert(list, zoneIndex)
		end
	end
	return list
end

function ZoneComplete.Percent(fraction: number): string
	return `+{math.floor(fraction * 100 + 0.5)}%`
end

function ZoneComplete.RewardText(zoneIndex: number): string
	local parts = { Format.Cash(ZoneComplete.Reward(zoneIndex)) }
	local item = Boosts.ById[Config.ItemReward.Item]
	if Boosts.Enabled and item and Config.ItemReward.Count > 0 then
		table.insert(parts, if Config.ItemReward.Count > 1 then `{Config.ItemReward.Count}x {item.Name}` else item.Name)
	end
	local bonus = ZoneComplete.ZoneBonus(zoneIndex)
	if bonus > 0 then
		table.insert(parts, `{ZoneComplete.Percent(bonus)} income`)
	end
	return table.concat(parts, " + ")
end

return ZoneComplete
