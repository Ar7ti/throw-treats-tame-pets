--!strict
local T = require("./T")
local Advent = require("../src/shared/Logic/Advent")
local Config = require("../src/shared/Config/Advent")
local EggIncome = require("../src/shared/Logic/EggIncome")
local Pets = require("../src/shared/Config/Pets")
local Products = require("../src/shared/Config/Products")

T.test("Advent: UTC teaser, season, and January return to daily", function()
	T.eq(Advent.Calendar(1795737600).Teaser, 4) -- Nov 27 UTC
	T.eq(Advent.Calendar(1796083199).Teaser, 1) -- Nov 30
	T.eq(Advent.Calendar(1796083200).Day, 1)
	T.eq(Advent.Calendar(1798761599).Day, 31)
	T.eq(Advent.Calendar(1798761600).Day, 0)
end)

T.test("Advent: today is free, every missed past door is claimable late, and future doors are locked", function()
	local mask = Advent.Mark(0, 4)
	T.eq(Advent.Status(5, mask, 4), "Opened")
	T.eq(Advent.Status(5, mask, 5), "Free")
	T.eq(Advent.Status(5, mask, 6), "Locked")
	T.eq(Advent.Status(5, mask, 3), "Missed")
	T.eq(Advent.Status(5, mask, 1), "Missed")
	T.eq(Advent.Claimable(Advent.Status(5, mask, 1)), true)
	T.eq(Advent.Claimable(Advent.Status(5, mask, 4)), false)
	T.eq(Advent.Claimable(Advent.Status(5, mask, 6)), false)
	T.eq(Advent.Status(24, mask, 24), "Free")
	T.eq(Advent.Status(26, mask, 24), "Missed")
	T.eq(Advent.Status(31, mask, 1), "Missed")
	T.eq(Advent.Status(31, mask, 25), "Locked")
	T.eq(Advent.Status(5, mask, 0), "Locked")
	T.eq(Advent.Status(5, mask, 2.5), "Locked")
	T.eq(Advent.Status(5, mask, "3"), "Locked")
	T.eq(Advent.Mask({ Year = 2026, Mask = mask }, 2027), 0)
	T.eq(Products.Products.AdventMissedDoor, nil) -- missed doors are free: no paid unlock product
end)

T.test("Advent: day 24 gives the exclusive scaled Jingle Reindeer", function()
	local reward = Config.Rewards[24]
	T.eq(#Config.Rewards, 24)
	T.eq(reward.Kind, "Pet")
	T.eq(reward.Id, "JingleReindeer")
	local pet = Pets.ById[reward.Id or ""]
	T.eq(pet.Zone, 0)
	T.eq(pet.Egg, nil)
	T.eq(EggIncome.Rate(pet.Id, "None", 100), 250)
end)

-- ): every door fits the player's progress and they grow.
T.test("Advent rewards: no eggs, cash and luck grow towards Christmas, foods and pets follow the player", function()
	local Treats = require("../src/shared/Config/Treats")
	local Zones = require("../src/shared/Config/Zones")
	local lastCash, lastLuck = 0, 0
	for door, reward in Config.Rewards do
		T.ok(reward.Kind ~= "Egg", `door {door}: no egg door (an egg pet skips the economy; only Dec 24 adds one)`)
		if reward.Kind == "Cash" then
			T.ok((reward.Amount or 0) >= lastCash and (reward.Amount or 0) >= 300, `door {door}: cash grows, >= 5 min`)
			lastCash = reward.Amount or 0
		elseif reward.Kind == "Luck" then
			T.ok(
				(reward.Amount or 0) >= lastLuck and (reward.Amount or 0) >= 1800,
				`door {door}: luck grows, >= 30 min`
			)
			lastLuck = reward.Amount or 0
		elseif reward.Kind == "ZonePet" then
			T.ok(reward.Rank and reward.Rank >= 5 and reward.Rank <= 8, `door {door}: a top rank`)
		end
	end
	-- the pet of the zone the best throw reached, rank clamped
	T.eq(Advent.ZonePet(0, 7), Pets.ByZone[1][7].Id)
	T.eq(Advent.ZonePet(nil, 5), Pets.ByZone[1][5].Id)
	T.eq(Advent.ZonePet(Zones.List[4].From + 1, 7), Pets.ByZone[4][7].Id)
	T.eq(Advent.ZonePet(1e9, 99), Pets.ByZone[#Zones.List][8].Id)
	-- the next food not owned; nil once every food is owned
	T.eq(Advent.TreatFor({ Kind = "Treat" }, { Carrot = true }), Treats.List[2].Id)
	local all = {}
	for _, treat in Treats.List do
		all[treat.Id] = true
	end
	T.eq(Advent.TreatFor({ Kind = "Treat" }, all), nil)
	T.eq(Advent.TreatFor({ Kind = "Treat", Id = "Apple" }, all), "Apple")
	-- Dec 24: Jingle Reindeer + one real Premium egg; the only egg of the month
	local last = Config.Rewards[24]
	T.ok(last.Extra ~= nil and last.Extra.Kind == "Egg" and last.Extra.Id == "Premium", "Dec 24 adds a Premium egg")
	T.eq(Advent.PetsIn(last), 2)
	T.eq(Advent.PetsIn(Config.Rewards[1]), 0)
	for door, reward in Config.Rewards do
		T.ok(door == 24 or reward.Extra == nil, `door {door}: no extra`)
	end
end)
