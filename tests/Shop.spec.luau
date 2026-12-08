--!strict
-- Shop pure logic (#11): egg odds = ODDS rows, egg rolls, pack scaling, daily streak, receipt idempotence.
local T = require("./T")
local Pets = require("../src/shared/Config/Pets")
local Daily = require("../src/shared/Logic/Daily")
local EggRoll = require("../src/shared/Logic/EggRoll")
local Eggs = require("../src/shared/Config/Eggs")
local Mutations = require("../src/shared/Config/Mutations")
local Packs = require("../src/shared/Logic/Packs")
local Products = require("../src/shared/Config/Products")
local ReceiptFlow = require("../src/shared/Logic/ReceiptFlow")
local Rewards = require("../src/shared/Config/Rewards")

local function seq(values: { number }): () -> number
	local i = 0
	return function()
		i += 1
		return values[(i - 1) % #values + 1]
	end
end

T.test("EggRoll: odds sum to 1 and the ODDS rows are exactly Config/Eggs", function()
	for _, egg in Eggs.List do
		local rows = EggRoll.OddsRows(egg)
		T.eq(#rows, #egg.Odds, egg.Id .. " rows")
		local sum = 0
		for i, row in rows do
			T.eq(row.PetId, egg.Odds[i].PetId, egg.Id .. " row pet")
			T.eq(row.Chance, egg.Odds[i].Chance, egg.Id .. " row chance")
			sum += row.Chance
		end
		T.near(sum, 1, 1e-9, egg.Id .. " odds sum")
		local entries = EggRoll.Entries(egg)
		for i, entry in entries do
			T.eq(entry.Weight, rows[i].Chance, egg.Id .. " roll weight = shown chance")
		end
	end
end)

T.test("EggRoll: percent text", function()
	T.eq(EggRoll.PercentText(0.4), "40%")
	T.eq(EggRoll.PercentText(0.04), "4%")
	T.eq(EggRoll.PercentText(0.005), "0.5%")
	T.eq(EggRoll.PercentText(0.0001), "0.01%")
	T.eq(EggRoll.PercentText(0.275), "27.5%")
end)

T.test("EggRoll: rolls follow the cumulative odds; empirical rates match", function()
	local egg = Eggs.ById.Premium
	T.eq(EggRoll.Roll(egg, seq({ 0 })), egg.Odds[1].PetId, "lowest roll = first pet")
	T.eq(EggRoll.Roll(egg, seq({ 0.9999 })), egg.Odds[#egg.Odds].PetId, "top roll = last pet")
	local counts: { [string]: number } = {}
	local n = 20000
	local rng: () -> number
	local state = 12345
	rng = function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	for _ = 1, n do
		local id = EggRoll.Roll(egg, rng)
		counts[id] = (counts[id] or 0) + 1
	end
	for _, odds in egg.Odds do
		T.near((counts[odds.PetId] or 0) / n, odds.Chance, 0.015, odds.PetId .. " rate")
	end
end)

T.test("EggRoll: ODDS also list every mutation chance an egg pet rolls", function()
	local text = EggRoll.MutationText()
	for _, mutation in Mutations.List do
		if mutation.Id ~= "None" then
			local shown = `{mutation.Name} {EggRoll.PercentText(mutation.Chance)}`
			T.ok(string.find(text, shown, 1, true) ~= nil, "ODDS shows " .. shown)
		end
	end
end)

T.test("EggRoll: product keys map to egg + amount; direct = non-random", function()
	for _, egg in Eggs.List do
		for _, amount in Eggs.Amounts do
			local found = EggRoll.ForProduct(egg.ProductKeys[amount])
			T.ok(found and found.Egg == egg and found.Amount == amount and not found.Direct, `{egg.Id} x{amount}`)
		end
		local direct = EggRoll.ForProduct(egg.NonRandom.ProductKey)
		T.ok(direct and direct.Direct and direct.Amount == 1, egg.Id .. " direct")
	end
	T.eq(EggRoll.ForProduct("CashPack1"), nil, "not an egg")
end)

T.test("Packs: cash packs scale with income and keep the floor", function()
	local pack = Products.Products.CashPack2 -- 60 min, min 3000
	T.eq(Packs.CashGrant(pack, 0), 3000, "floor for a new player")
	T.eq(Packs.CashGrant(pack, 100), 360000, "60 min of $100/s")
	local pets = {
		["1"] = { Id = "SnowMouse", Mutation = "None" }, -- 1
		["2"] = { Id = "Otter", Mutation = "Rainbow" }, -- 12K x20
		["3"] = { Id = "Walrus", Mutation = "None" }, -- not on the plot
		["4"] = { Id = "IceOtter", Mutation = "Golden" }, -- retired id = Otter, 12K x1.5
		["5"] = { Id = "PolarGriffin", Mutation = "Frost", Income = 100 }, -- egg pet: 500% of the best BASE (Walrus 18K) x3; saved Income ignored
		["6"] = { Id = "GoneForever", Mutation = "None" }, -- unknown id counts 0
	}
	T.eq(Packs.IncomePerSec(pets, { ["1"] = "1", ["2"] = "2" }), 240001, "plot income with mutation")
	T.eq(
		Packs.IncomePerSec(pets, { ["4"] = "4", ["5"] = "5", ["6"] = "6" }),
		18000 + Pets.ById.PolarGriffin.IncomePerSec * 3,
		"retired id, live egg share, unknown id"
	)
	T.eq(Packs.IncomePerSec(pets, {}), 0, "empty plot")
	for _, key in Products.CashPacks do
		T.eq(Packs.Kind(key), "Cash", key)
	end
end)

T.test("Packs: power packs scale with level and keep the floor", function()
	local pack = Products.Products.PowerPack2 -- min 2000, 100%
	T.eq(Packs.PowerGrant(pack, 0), 2000, "floor")
	T.eq(Packs.PowerGrant(pack, 5000), 5000, "100% of power")
	for _, key in Products.PowerPacks do
		T.eq(Packs.Kind(key), "Power", key)
	end
	T.eq(Packs.Kind("PremiumEgg3"), "Egg")
	T.eq(Packs.Kind("Nope"), nil)
	T.eq(Packs.KeyForId(0), nil, "id 0 (SOON) never maps")
end)

T.test("Daily: once per UTC day, next day grows, a gap resets, the table loops", function()
	local state = { Streak = 0, LastClaimDay = 0 }
	local s1, i1 = Daily.Claim(state, 100)
	T.ok(s1 and s1.Streak == 1 and i1 == 1, "first claim = day 1")
	local again = Daily.Claim(s1 :: any, 100)
	T.eq(again, nil, "second claim the same day refused")
	T.eq(Daily.NextClaimAt(s1 :: any, 100), 101 * 86400, "timer to next UTC midnight")
	local s2, i2 = Daily.Claim(s1 :: any, 101)
	T.ok(s2 and s2.Streak == 2 and i2 == 2, "next day = day 2")
	local s3, i3 = Daily.Claim(s2 :: any, 103)
	T.ok(s3 and s3.Streak == 1 and i3 == 1, "missed a day = back to day 1")
	T.eq(Daily.RewardIndex(#Rewards.Daily + 1), 1, "loops after the last day")
	T.eq(Daily.NextClaimAt(s3 :: any, 104), 0, "claimable now")
end)

T.test("ReceiptFlow: the same purchase id is granted once; a failed grant is retried", function()
	local history = {}
	local granted = 0
	local function grant()
		granted += 1
	end
	T.eq(ReceiptFlow.Apply(history, "p1", 5, grant), "Granted")
	T.eq(ReceiptFlow.Apply(history, "p1", 5, grant), "AlreadyGranted")
	T.eq(granted, 1, "granted once")
	T.eq(
		ReceiptFlow.Apply(history, "p2", 5, function()
			error("boom")
		end),
		"GrantFailed"
	)
	T.eq(ReceiptFlow.Apply(history, "p2", 5, grant), "Granted", "failed id was not recorded")
	T.eq(granted, 2)
end)

return nil
