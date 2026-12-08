--!strict
-- Pet Index rewards, server side. The window asks; the
-- server decides (invariant 1): Net function "IndexClaim"(petId) -> (ok, reason) pays one pet that is discovered
-- (saved Index) AND not yet claimed (saved IndexClaimed), "IndexClaimAll"() -> (ok, reason, count) pays every
-- pending one. Mark claimed and pay in one step with no yield. Player attribute IndexClaimable = pending count
-- (the red badge on the Index button), refreshed on join, on every claim and when saved Index / IndexClaimed change
-- (data change hooks, unsubscribed on leave; no polling).
-- Zone complete (2026-11-27, Config/ZoneComplete, Logic/ZoneComplete): Net function "IndexClaimZone"(zoneId) ->
-- (ok, reason) pays a zone whose 8 pets are all found, once: the zone's cash + a boost item (saved Items) + from zone 7
-- a permanent income bonus (saved ZoneComplete[zoneId], read by IncomeService:Rate). IndexClaimable also counts claimable zones; player attribute
-- ZoneBonus = the total bonus fraction. The moment the 8th pet of a zone is found the player gets a toast and Event
-- "ZoneComplete" { Kind = "Found" } (banner); a claim fires { Kind = "Claimed", Cash, Bonus }.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.IndexRewards)
local Data = require(Shared.Features.Services.DataService.Data).server
local Format = require(Shared.Logic.Format)
local Logic = require(Shared.Logic.IndexRewards)
local Net = require(Shared.Net.Net)
local Notify = require(Shared.Features.Services.Notify.Notify)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)
local ZoneConfig = require(Shared.Config.ZoneComplete)
local BoostsConfig = require(Shared.Config.Boosts)
local ZoneLogic = require(Shared.Logic.ZoneComplete)
local Zones = require(Shared.Config.Zones)

local IndexRewardsService = { Priority = 75 }

local function publish(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local count = #Logic.Pending(data.Index(), data.IndexClaimed())
		+ #ZoneLogic.Pending(data.Index(), data.ZoneComplete())
	if player:GetAttribute("IndexClaimable") ~= count then
		player:SetAttribute("IndexClaimable", count)
	end
	local bonus = ZoneLogic.Bonus(data.ZoneComplete())
	if player:GetAttribute(ZoneConfig.Attribute) ~= bonus then
		player:SetAttribute(ZoneConfig.Attribute, bonus)
	end
end

-- Pays the listed pets (already checked); no yield between marking and paying.
local function pay(player: Player, data: any, petIds: { string })
	local total = Logic.Total(petIds)
	for _, petId in petIds do
		data.IndexClaimed[petId](true)
	end
	data.Cash(CashCap.Add(data.Cash(), total.Cash))
	data.Power(data.Power() + total.Power)
	Notify:ShowSuccess(`+{Format.Cash(total.Cash)}  +{Format.Short(total.Power)} power`, player)
	publish(player)
end

function IndexRewardsService:Claim(player: Player, petId: any): (boolean, string)
	local data = Data[player]
	if not data then
		return false, "NoData"
	end
	if type(petId) ~= "string" then
		return false, "NotInIndex"
	end
	local reason = Logic.CanClaim(data.Index(), data.IndexClaimed(), petId)
	if reason ~= "Ok" then
		return false, reason
	end
	pay(player, data, { petId })
	return true, "Claimed"
end

function IndexRewardsService:ClaimAll(player: Player): (boolean, string, number)
	local data = Data[player]
	if not data then
		return false, "NoData", 0
	end
	local pending = Logic.Pending(data.Index(), data.IndexClaimed())
	if #pending == 0 then
		return false, "Nothing", 0
	end
	pay(player, data, pending)
	return true, "Claimed", #pending
end

function IndexRewardsService:ClaimZone(player: Player, zoneId: any): (boolean, string)
	local data = Data[player]
	if not data then
		return false, "NoData"
	end
	local reason = ZoneLogic.CanClaim(data.Index(), data.ZoneComplete(), zoneId)
	local zone = ZoneLogic.ZoneById(zoneId)
	if reason ~= "Ok" or not zone then
		return false, reason
	end
	-- mark and pay in one step, no yield
	local cash = ZoneLogic.Reward(zone.Index)
	data.ZoneComplete[zone.Id](true)
	data.Cash(CashCap.Add(data.Cash(), cash))
	local reward = ZoneConfig.ItemReward
	if BoostsConfig.Enabled and BoostsConfig.ById[reward.Item] and reward.Count > 0 then
		local have = tonumber(data.Items()[reward.Item]) or 0
		data.Items[reward.Item](math.min(BoostsConfig.MaxCount, have + reward.Count))
	end
	local bonus = ZoneLogic.Bonus(data.ZoneComplete())
	publish(player)
	-- no toast: the Index window is open and the ZONE BONUS! banner answers the claim (a toast drew over the gold bar)
	Net.Event(ZoneConfig.Remote):FireClient(player, { Kind = "Claimed", Zone = zone.Index, Cash = cash, Bonus = bonus })
	return true, "Claimed"
end

-- Studio (scenarios zone_complete_*): the zone's first `found` pets (by rank) discovered, the rest not, and its zone
-- reward unclaimed again; returns the state the scenarios check.
function IndexRewardsService:DebugZone(player: Player, zoneIndex: number, found: number)
	local data = Data[player]
	local zone = Zones.List[zoneIndex]
	if not data or not zone then
		return nil
	end
	data.ZoneComplete[zone.Id](false)
	for rank, pet in Logic.ZonePets(zoneIndex) do
		data.Index[pet.Id](rank <= found)
	end
	return self:DebugZoneState(player, zoneIndex)
end

function IndexRewardsService:DebugZoneState(player: Player, zoneIndex: number)
	local data = Data[player]
	local zone = Zones.List[zoneIndex]
	if not data or not zone then
		return nil
	end
	publish(player)
	return {
		Zone = zone.Id,
		State = ZoneLogic.CanClaim(data.Index(), data.ZoneComplete(), zone.Id),
		Reward = ZoneLogic.Reward(zoneIndex),
		ZoneBonus = ZoneLogic.ZoneBonus(zoneIndex),
		Bonus = ZoneLogic.Bonus(data.ZoneComplete()),
		Claimable = player:GetAttribute("IndexClaimable"),
		Cash = data.Cash(),
		Items = tonumber(data.Items()[ZoneConfig.ItemReward.Item]) or 0,
	}
end

-- Studio: a fresh look at the pending count (scenarios).
function IndexRewardsService:Refresh(player: Player): number
	publish(player)
	return player:GetAttribute("IndexClaimable") or 0
end

local unsubscribe: { [Player]: { () -> () } } = {}
local lastIndex: { [Player]: { [string]: boolean } } = {}

-- The 8th pet of a zone was just found: toast + banner once (not again for an already claimed zone).
local function announce(player: Player, data: any)
	local now = data.Index()
	local before = lastIndex[player] or now
	lastIndex[player] = table.clone(now)
	for _, zoneIndex in ZoneLogic.NewlyComplete(before, now) do
		local zone = Zones.List[zoneIndex]
		if data.ZoneComplete()[zone.Id] ~= true then
			Notify:ShowSuccess(string.format(ZoneConfig.Look.FoundToast, zone.Name), player)
			Net.Event(ZoneConfig.Remote):FireClient(player, {
				Kind = "Found",
				Zone = zoneIndex,
				Cash = ZoneLogic.Reward(zoneIndex),
				Bonus = ZoneLogic.Bonus(data.ZoneComplete()),
			})
		end
	end
end

local function watch(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	local function update()
		publish(player)
	end
	lastIndex[player] = table.clone(data.Index())
	unsubscribe[player] = {
		data.Index.Changed(function()
			announce(player, data)
			publish(player)
		end),
		data.IndexClaimed.Changed(update),
		data.ZoneComplete.Changed(update),
	}
	publish(player)
end

function IndexRewardsService:Init()
	Net.Handle("IndexClaim", function(player, petId)
		return self:Claim(player, petId)
	end, Config.ClaimRequestsPerSecond)
	Net.Handle("IndexClaimAll", function(player)
		return self:ClaimAll(player)
	end, Config.ClaimRequestsPerSecond)
	Net.Handle("IndexClaimZone", function(player, zoneId)
		return self:ClaimZone(player, zoneId)
	end, ZoneConfig.ClaimRequestsPerSecond)
	Net.Event(ZoneConfig.Remote)
end

function IndexRewardsService:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, stop in unsubscribe[player] or {} do
			stop()
		end
		unsubscribe[player] = nil
		lastIndex[player] = nil
	end)
end

return IndexRewardsService
