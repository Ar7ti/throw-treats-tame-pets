--!strict
-- Zone complete bonus (2026-11-27): Config/ZoneComplete + Logic/ZoneComplete.
local T = require("./T")
local Boosts = require("../src/shared/Config/Boosts")
local Config = require("../src/shared/Config/ZoneComplete")
local Index = require("../src/shared/Logic/IndexRewards")
local Logic = require("../src/shared/Logic/ZoneComplete")
local Pets = require("../src/shared/Config/Pets")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Zones = require("../src/shared/Config/Zones")

local function foundZone(index: { [string]: boolean }, zoneIndex: number, upTo: number?)
	for rank, pet in Index.ZonePets(zoneIndex) do
		if rank <= (upTo or 8) then
			index[pet.Id] = true
		end
	end
	return index
end

T.test("ZoneComplete: a zone is complete only with all 8 pets found", function()
	local index = foundZone({}, 1, 7)
	T.ok(not Logic.IsComplete(index, 1), "7 of 8")
	T.eq(Logic.CanClaim(index, {}, "SnowyMeadow"), "NotComplete", "not claimable yet")
	foundZone(index, 1)
	T.ok(Logic.IsComplete(index, 1), "8 of 8")
	T.eq(Logic.CanClaim(index, {}, "SnowyMeadow"), "Ok", "claimable")
	T.eq(Logic.CanClaim(index, { SnowyMeadow = true }, "SnowyMeadow"), "Claimed", "once only")
	T.eq(Logic.CanClaim(index, {}, "Nowhere"), "NoZone", "unknown zone")
	T.eq(Logic.CanClaim(index, {}, 5), "NoZone", "junk id")
	T.eq(#Logic.Completed(index), 1, "one complete zone")
end)

T.test("ZoneComplete: a retired alias counts as found", function()
	for old, new in Pets.Retired do
		local pet = Pets.ById[new]
		if pet and Index.InIndex(new) then
			local index = foundZone({}, pet.Zone)
			index[new] = nil
			index[old] = true
			T.ok(Logic.IsComplete(index, pet.Zone), `{old} counts for {new}`)
			return
		end
	end
end)

T.test("ZoneComplete: pending lists complete, unclaimed zones in zone order", function()
	local index = foundZone(foundZone({}, 3), 1)
	local pending = Logic.Pending(index, {})
	T.eq(#pending, 2, "two zones")
	T.eq(pending[1], "SnowyMeadow", "zone order")
	T.eq(pending[2], "FrozenLake", "zone order")
	T.eq(#Logic.Pending(index, { SnowyMeadow = true }), 1, "claimed zone left out")
end)

T.test("ZoneComplete: cash reward is the zone's summed income x CashSeconds, grows with the zone", function()
	local last = 0
	for zoneIndex in Zones.List do
		local cash = Logic.Reward(zoneIndex)
		local sum = 0
		for _, pet in Index.ZonePets(zoneIndex) do
			sum += pet.IncomePerSec
		end
		T.eq(cash, math.floor(math.max(Config.MinCash, sum * Config.CashSeconds)), `zone {zoneIndex} formula`)
		T.ok(cash >= last, `zone {zoneIndex} grows`)
		T.ok(cash < 2 ^ 53, `zone {zoneIndex} exact cash`)
		last = cash
	end
end)

T.test("ZoneComplete: income bonus per claimed zone from BonusFromZone, capped, junk keys ignored", function()
	T.eq(Logic.Bonus({}), 0, "none")
	T.eq(Logic.Bonus(nil), 0, "nil")
	T.eq(Logic.Bonus({ SnowyMeadow = true }), 0, "an early zone adds no income bonus (pacing law)")
	local late = Zones.List[Config.BonusFromZone]
	T.ok(late ~= nil, "BonusFromZone is a real zone")
	T.near(Logic.Bonus({ [late.Id] = true }), Config.IncomeBonus, 1e-9, "a late zone")
	T.eq(Logic.Bonus({ Junk = true, [late.Id] = false } :: any), 0, "junk / false")
	local all, expected = {}, 0
	for _, zone in Zones.List do
		all[zone.Id] = true
		expected += Logic.ZoneBonus(zone.Index)
	end
	T.near(Logic.Bonus(all), math.min(Config.MaxBonus, expected), 1e-9, "capped sum")
	T.ok(Logic.Bonus(all) <= Config.MaxBonus, "never past the cap")
	T.near(Logic.Multiplier(all), 1 + Logic.Bonus(all), 1e-9, "multiplier")
	T.eq(Logic.Percent(0.15), "+15%", "percent text")
end)

T.test("ZoneComplete: the reward text names the cash, the item and the bonus", function()
	T.ok(Boosts.ById[Config.ItemReward.Item] ~= nil, "the item reward is a real boost item")
	local early = Logic.RewardText(1)
	local named = string.find(early, Boosts.ById[Config.ItemReward.Item].Name, 1, true) ~= nil
	T.eq(named, Boosts.Enabled, "the item is named only while boost items are on")
	T.ok(string.find(early, "$", 1, true) ~= nil, "the cash is named")
	T.ok(string.find(early, "income", 1, true) == nil, "no income bonus on zone 1")
	T.ok(string.find(Logic.RewardText(Config.BonusFromZone), "income", 1, true) ~= nil, "late zone bonus named")
end)

T.test("ZoneComplete: newly complete = complete now, not before", function()
	local before = foundZone({}, 2, 7)
	local after = foundZone(table.clone(before), 2)
	local new = Logic.NewlyComplete(before, after)
	T.eq(#new, 1, "one")
	T.eq(new[1], 2, "zone 2")
	T.eq(#Logic.NewlyComplete(after, after), 0, "no change, no news")
end)

T.test("ZoneComplete: saved key is additive with an empty default", function()
	local data = Template.New()
	T.eq(type(data.ZoneComplete), "table", "ZoneComplete map")
	T.eq(next(data.ZoneComplete), nil, "empty")
end)

T.test("ZoneComplete.Focus: the farthest zone with a find, the next one once it is complete", function()
	local z, found, total, cash = Logic.Focus({})
	T.eq(z, 1, "a new player follows zone 1")
	T.eq(found, 0, "nothing found")
	T.ok(total > 0 and cash == Logic.Reward(1), "zone 1 total + reward")
	local index = {}
	local two = Index.ZonePets(2)
	index[two[1].Id] = true
	T.eq((Logic.Focus(index)), 2, "a zone 2 find moves the chip to zone 2")
	for _, pet in two do
		index[pet.Id] = true
	end
	local z2, f2 = Logic.Focus(index)
	T.eq(z2, 3, "zone 2 complete: the next goal is zone 3")
	T.eq(f2, 0, "nothing of zone 3 yet")
end)
