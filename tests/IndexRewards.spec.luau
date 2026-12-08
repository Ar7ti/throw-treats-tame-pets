--!strict
-- Pet Index rewards (Config/IndexRewards, Logic/IndexRewards) and the shop's pure rules (Logic/Shop).
local T = require("./T")
local Config = require("../src/shared/Config/IndexRewards")
local Index = require("../src/shared/Logic/IndexRewards")
local Packs = require("../src/shared/Logic/Packs")
local Pets = require("../src/shared/Config/Pets")
local Products = require("../src/shared/Config/Products")
local Shop = require("../src/shared/Logic/Shop")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Zones = require("../src/shared/Config/Zones")

T.test("Index: every zone has exactly 8 pets, ranks 1..8", function()
	for zone in Zones.List do
		local list = Index.ZonePets(zone)
		T.eq(#list, 8, `zone {zone} pets`)
		for rank, pet in list do
			T.eq(pet.Rank, rank, `zone {zone} rank order`)
		end
	end
end)

T.test("Index: only throw pets are in the Index; egg and special pets are not", function()
	T.ok(Index.InIndex("SnowMouse"), "zone 1 pet")
	T.ok(not Index.InIndex("WinterWisp"), "premium egg pet")
	T.ok(not Index.InIndex("GoldenEagle"), "special pet")
	T.ok(not Index.InIndex("Nope"), "unknown")
	T.ok(not Index.InIndex("Robin"), "a retired alias is not its own card")
	T.eq(Index.Reward("WinterWisp"), nil, "no reward for egg pets")
end)

T.test("Index: rewards are positive, grow with rank inside a zone and with the zone", function()
	local lastZoneCash, lastZonePower = 0, 0
	for zone in Zones.List do
		local prevCash, prevPower = 0, 0
		for _, pet in Index.ZonePets(zone) do
			local r = Index.Reward(pet.Id) :: Index.Reward
			T.ok(r.Cash >= Config.MinCash and r.Power >= Config.MinPower, `{pet.Id} minimums`)
			T.ok(r.Cash >= prevCash and r.Power >= prevPower, `{pet.Id} grows with rank`)
			T.ok(r.Cash < 2 ^ 53 and r.Power < 2 ^ 53, `{pet.Id} exact numbers`)
			prevCash, prevPower = r.Cash, r.Power
		end
		local first = Index.Reward(Index.ZonePets(zone)[1].Id) :: Index.Reward
		T.ok(first.Cash >= lastZoneCash and first.Power >= lastZonePower, `zone {zone} pays more than the last`)
		lastZoneCash = first.Cash
		lastZonePower = first.Power
	end
	local mouse = Index.Reward("SnowMouse") :: Index.Reward
	T.eq(mouse.Cash, math.floor(math.max(Config.MinCash, 1 * Config.CashSeconds)), "Snow Mouse cash")
end)

T.test("Index claims: discovered AND not yet claimed; aliases count; pending list and total", function()
	local index = { SnowMouse = true, Robin = true, WinterWisp = true }
	local claimed = {}
	T.eq(Index.CanClaim(index, claimed, "SnowMouse"), "Ok", "discovered")
	T.eq(Index.CanClaim(index, claimed, "YuleLogGuy"), "Ok", "found as the retired Robin")
	T.eq(Index.CanClaim(index, claimed, "FrostFox"), "NotDiscovered", "not found")
	T.eq(Index.CanClaim(index, claimed, "WinterWisp"), "NotInIndex", "egg pet")
	claimed.SnowMouse = true
	T.eq(Index.CanClaim(index, claimed, "SnowMouse"), "Claimed", "second claim refused")
	local pending = Index.Pending(index, claimed)
	T.eq(#pending, 1, "one pending")
	T.eq(pending[1], "YuleLogGuy", "the alias pet")
	local total = Index.Total({ "SnowMouse", "YuleLogGuy" })
	local a, b = Index.Reward("SnowMouse") :: Index.Reward, Index.Reward("YuleLogGuy") :: Index.Reward
	T.eq(total.Cash, a.Cash + b.Cash, "total cash")
	T.eq(total.Power, a.Power + b.Power, "total power")
	local found, all = Index.Progress(index, 1)
	T.eq(found, 2, "zone 1 found")
	T.eq(all, 8, "zone 1 total")
end)

T.test("Saved data: IndexClaimed and GiftedPasses are additive empty maps", function()
	T.eq(next(Template.Template.IndexClaimed), nil, "IndexClaimed empty")
	T.eq(next(Template.Template.GiftedPasses), nil, "GiftedPasses empty")
end)

T.test("Shop: real timers", function()
	T.eq(select(2, Shop.TimeLeft(1000 + 899.5, 1000)), "14:59", "mm:ss")
	T.eq(select(2, Shop.TimeLeft(1000 + 3723, 1000)), "1:02:03", "h:mm:ss")
	local left, text = Shop.TimeLeft(500, 1000)
	T.eq(left, 0, "past = 0")
	T.eq(text, "", "past = no text")
	T.eq(select(2, Shop.TimeLeft(nil, 1000)), "", "no end")
end)

T.test("Shop: motion is bounded and still under ReducedMotion", function()
	for t = 0, 30, 0.07 do
		local m = Shop.Motion(t, false)
		T.ok(math.abs(m.Bob) <= 6.001 and math.abs(m.Wiggle) <= 6.001, "bounded bob / wiggle")
		T.ok(m.Shine == -1 or (m.Shine >= 0 and m.Shine <= 1), "shine 0..1 or hidden")
	end
	local still = Shop.Motion(1.3, true)
	T.eq(still.Bob, 0, "reduced bob")
	T.eq(still.Wiggle, 0, "reduced wiggle")
	T.eq(still.Shine, -1, "reduced shine")
end)

T.test("Shop: gift rules", function()
	local base = {
		ProductKey = "CashPack1",
		BuyerId = 1,
		RecipientId = 2,
		RecipientLoaded = true,
		RecipientOwnsPass = false,
		RecipientRestricted = false,
		BuyerRestricted = false,
		RandomEgg = false,
	}
	local function with(changes: { [string]: any }): string?
		local check = table.clone(base) :: any
		for k, v in changes do
			check[k] = v
		end
		return Shop.GiftRefusal(check)
	end
	-- every id is 0 in the repo today: every gift is SOON until the owner pastes ids
	T.eq(with({}), if Products.Products.CashPack1.Id == 0 then "SOON" else nil, "cash pack")
	T.eq(with({ ProductKey = "ServerLuck" }), "This can't be gifted", "server luck")
	T.eq(with({ ProductKey = "Nope" }), "This can't be gifted", "unknown")
	local saved = Products.Products.CashPack1.Id
	Products.Products.CashPack1.Id = 123
	T.eq(with({}), nil, "allowed")
	T.eq(with({ RecipientId = 1 }), "Pick another player", "self")
	T.eq(with({ RecipientLoaded = false }), "That player is not here", "gone")
	Products.Products.CashPack1.Id = saved
	-- eggs are back and giftable; a random egg still respects PolicyService both ways
	local egg = Products.Products.RegularEgg1.Id
	Products.Products.RegularEgg1.Id = 124
	T.eq(with({ ProductKey = "RegularEgg1", RandomEgg = true }), nil, "an egg can be gifted")
	T.eq(
		with({ ProductKey = "RegularEgg1", RandomEgg = true, RecipientRestricted = true }),
		"Not available in your region"
	)
	T.eq(with({ ProductKey = "RegularEgg1", RandomEgg = true, BuyerRestricted = true }), "Not available in your region")
	Products.Products.RegularEgg1.Id = egg
	for _, key in { "RegularEgg1", "RegularEgg3", "RegularEgg10", "PremiumEgg1", "PremiumEgg3", "PremiumEgg10" } do
		T.ok(Products.Giftable[key], `{key} is in the GIFT menu`)
	end
	T.ok(not Products.Giftable.RegularEggDirect and not Products.Giftable.PremiumEggDirect, "non-random offers")
	local pass = Products.Products.GiftDoubleCash.Id
	Products.Products.GiftDoubleCash.Id = 125
	T.eq(with({ ProductKey = "GiftDoubleCash", RecipientOwnsPass = true }), "They already own it", "owned pass")
	Products.Products.GiftDoubleCash.Id = pass
	T.eq(Shop.GiftProductFor("DoubleCash"), "GiftDoubleCash", "pass -> gift product")
	T.eq(Shop.GiftProductFor("ServerLuck"), nil, "server luck has no gift")
	T.eq(Packs.Kind("GiftExtraSlots"), "GiftPass", "gift pass kind")
	for key in Products.Giftable do
		T.ok(Products.Products[key] ~= nil, `giftable {key} exists`)
	end
	for passKey, giftKey in Products.GiftPasses do
		T.eq(Products.Products[giftKey].GiftPass, passKey, `{giftKey} gifts {passKey}`)
	end
end)

T.test("Saved data: GiftCredits is an additive empty map", function()
	T.eq(next(Template.Template.GiftCredits), nil, "GiftCredits empty")
end)

T.test("Shop: who a receipt is for (gift target resolution)", function()
	local pending = { Key = "CashPack2", Recipient = 2, Expires = 100 }
	local base = {
		Pending = pending,
		ProductKey = "CashPack2",
		Now = 50,
		RecipientHere = true,
		RecipientOwnsPass = false,
		BuyerOwnsPass = false,
	}
	local function route(changes: { [string]: any }): (string, boolean)
		local facts = table.clone(base) :: any
		for k, v in changes do
			facts[k] = if k == "Pending" and v == false then nil else v -- false = no pending gift
		end
		return Shop.GiftTarget(facts)
	end
	local to, used = route({})
	T.eq(to, "Recipient", "present recipient gets it")
	T.ok(used, "the pending choice is used up")
	to, used = route({ RecipientHere = false })
	T.eq(to, "Buyer", "recipient left: buyer")
	T.ok(used, "left: still used up")
	to, used = route({ ProductKey = "CashPack1" })
	T.eq(to, "Buyer", "another product than the gift: the buyer")
	T.ok(not used, "a different product keeps the pending gift")
	to, used = route({ Pending = false })
	T.eq(to, "Buyer", "no gift choice: buyer")
	T.ok(not used, "nothing to use up")
	to = route({ Now = 101 })
	T.eq(to, "Buyer", "an expired choice is ignored")
	local passGift = { Key = "GiftDoubleCash", Recipient = 2, Expires = 100 }
	T.eq(route({ Pending = passGift, ProductKey = "GiftDoubleCash" }), "Recipient", "pass gift delivered")
	T.eq(
		route({ Pending = passGift, ProductKey = "GiftDoubleCash", RecipientHere = false }),
		"Buyer",
		"pass gift, recipient gone, buyer lacks the pass: buyer"
	)
	T.eq(
		route({ Pending = passGift, ProductKey = "GiftDoubleCash", RecipientHere = false, BuyerOwnsPass = true }),
		"Credit",
		"never a pass the buyer already owns: credit"
	)
	T.eq(
		route({ Pending = passGift, ProductKey = "GiftDoubleCash", RecipientOwnsPass = true, BuyerOwnsPass = true }),
		"Credit",
		"recipient got it meanwhile, buyer owns it: credit"
	)
	T.eq(
		route({ Pending = false, ProductKey = "GiftDoubleCash", BuyerOwnsPass = true }),
		"Credit",
		"a gift product with no choice left, buyer owns the pass: credit"
	)
	T.eq(Shop.PendingRefusal(pending, 50), "Finish your other gift first", "one pending gift at a time")
	T.eq(Shop.PendingRefusal(pending, 101), nil, "an expired one does not block")
	T.eq(Shop.PendingRefusal(nil, 50), nil, "none pending")
end)

T.test("Pets roster used by the Index keeps unique ids", function()
	local seen = {}
	for _, pet in Pets.List do
		T.ok(not seen[pet.Id], `unique {pet.Id}`)
		seen[pet.Id] = true
	end
end)
