--!strict
-- Boost items (2026-11-27): Config/Boosts + Logic/Boosts.
local T = require("./T")
local Config = require("../src/shared/Config/Boosts")
local FlightRewards = require("../src/shared/Config/FlightRewards")
local Logic = require("../src/shared/Logic/Boosts")
local Products = require("../src/shared/Config/Products")
local Template = require("../src/shared/Features/Services/DataService/Template")

T.test("Boosts: every item is well formed, one per kind, never a Robux product", function()
	local kinds = {}
	for _, item in Config.List do
		T.ok(Config.ById[item.Id] == item, `{item.Id} by id`)
		T.ok(not kinds[item.Kind], `{item.Kind} once`)
		kinds[item.Kind] = true
		T.ok(item.Multiplier > 1 and item.Seconds > 0 and item.Seconds <= Config.MaxSeconds, `{item.Id} numbers`)
		T.ok(item.PriceSeconds > 0 and item.MinPrice > 0, `{item.Id} price`)
		T.ok(Products.Products[item.Id] == nil and Products.Passes[item.Id] == nil, `{item.Id} is not a Robux product`)
	end
	for _, kind in { "Luck", "SuperLuck", "Cash", "Xp" } do
		T.ok(Config.ByKind[kind], `{kind} exists`)
	end
end)

T.test("Boosts: the Luck Potion is the existing luck potion (same x1.5)", function()
	T.eq(Config.ByKind.Luck.Multiplier, FlightRewards.Potion.Multiplier, "same multiplier as the gift potion")
	T.eq(FlightRewards.Potion.Attribute, "LuckPotionUntil", "same saved timer")
end)

T.test("Boosts: price = max(floor, seconds of income), rounded up to 3 digits, grows with income", function()
	local luck = Config.ById.LuckPotion
	T.eq(Logic.Price(luck, 0), luck.MinPrice, "no income = floor")
	T.eq(Logic.Price(luck, nil), luck.MinPrice, "missing rate = floor")
	T.eq(Logic.Price(luck, 0 / 0), luck.MinPrice, "NaN rate = floor")
	T.eq(Logic.Price(luck, 1000), 240000, "240 s of $1000/s")
	T.eq(Logic.Price(luck, 1234), 297000, "296160 rounded up to 3 digits")
	T.ok(Logic.Price(luck, 1234) >= 1234 * luck.PriceSeconds, "never below the exact seconds of income")
	T.ok(Logic.Price(luck, 1e9) > Logic.Price(luck, 1e6), "grows")
	T.ok(Logic.Price(luck, 1e12) < 2 ^ 53, "exact cash at the top")
	for _, item in Config.List do
		T.ok(Logic.Price(item, 50) >= item.MinPrice, `{item.Id} floor`)
	end
end)

T.test("Boosts: buy checks the item, the shown price, the stack and the cash", function()
	local cash = Config.ById.CashPotion
	local price = Logic.Price(cash, 100)
	T.eq((Logic.CanBuy(nil, 1e9, 0, 100, price)), "NoItem", "unknown item")
	T.eq((Logic.CanBuy(cash, 1e9, 0, 100, price)), "Ok", "ok")
	T.eq(select(2, Logic.CanBuy(cash, 1e9, 0, 100, price)), price, "server price")
	T.eq((Logic.CanBuy(cash, 1e9, 0, 200, price)), "PriceChanged", "price went up since the window showed it")
	T.eq((Logic.CanBuy(cash, 1e9, 0, 50, price)), "Ok", "a lower price now is fine (the server charges its own)")
	T.eq((Logic.CanBuy(cash, 1e9, 0, 100, "1")), "PriceChanged", "junk shown price")
	T.eq((Logic.CanBuy(cash, price - 1, 0, 100, price)), "NotEnoughCash", "short")
	T.eq((Logic.CanBuy(cash, 1e9, Config.MaxCount, 100, price)), "Full", "stack cap")
end)

T.test("Boosts: use needs one owned, stacks time, never past MaxSeconds", function()
	local xp = Config.ById.XpPotion
	local now = 1000
	T.eq(Logic.CanUse(xp, 0, 0, now), "None", "0 items refused")
	T.eq(Logic.CanUse(xp, nil, 0, now), "None", "nil count refused")
	T.eq(Logic.CanUse(nil, 3, 0, now), "NoItem", "unknown item")
	T.eq(Logic.CanUse(xp, 1, 0, now), "Ok", "fresh")
	T.eq(Logic.Extend(xp, 0, now), now + xp.Seconds, "starts")
	T.eq(Logic.Extend(xp, now - 50, now), now + xp.Seconds, "an expired timer starts fresh")
	T.eq(Logic.Extend(xp, now + 100, now), now + 100 + xp.Seconds, "time stacks")
	local full = now + Config.MaxSeconds - xp.Seconds + 1
	T.eq(Logic.CanUse(xp, 5, full, now), "Full", "would overflow the cap: refused, nothing wasted")
	T.eq(Logic.CanUse(xp, 5, full - 1, now), "Ok", "exactly to the cap")
	T.ok(Logic.Extend(xp, full - 1, now) - now <= Config.MaxSeconds, "never past the cap")
end)

T.test("Boosts: multipliers only while running; potions never multiply with each other", function()
	local now = 500
	local cash = Config.ById.CashPotion
	T.eq(Logic.Multiplier(cash, now + 1, now), cash.Multiplier, "running")
	T.eq(Logic.Multiplier(cash, now, now), 1, "ended")
	T.eq(Logic.Multiplier(cash, nil, now), 1, "never")
	T.eq(Logic.PotionLuck(0, 0, now), 1, "no potion")
	T.eq(Logic.PotionLuck(now + 10, 0, now), Config.ByKind.Luck.Multiplier, "luck")
	T.eq(Logic.PotionLuck(0, now + 10, now), Config.ByKind.SuperLuck.Multiplier, "super")
	T.eq(Logic.PotionLuck(now + 10, now + 10, now), Config.ByKind.SuperLuck.Multiplier, "both: the strongest, x3")
end)

T.test("Boosts: running list soonest first, clock text", function()
	local now = 0
	local list = Logic.Running({ Luck = 300, Cash = 100, Xp = 0, SuperLuck = 200 }, now)
	T.eq(#list, 3, "three running")
	T.eq(list[1].Item.Kind, "Cash", "soonest first")
	T.eq(list[3].Item.Kind, "Luck", "latest last")
	T.eq(Logic.Clock(65), "1:05", "m:ss")
	T.eq(Logic.Clock(3600), "1:00:00", "h:mm:ss")
	T.eq(Logic.Clock(-5), "0:00", "never negative")
end)

T.test("Boosts: saved keys are additive with empty defaults", function()
	local data = Template.New()
	T.eq(next(data.Items), nil, "Items empty")
	T.eq(next(data.BoostUntil), nil, "BoostUntil empty")
	T.eq(data.LuckPotionUntil, 0, "the luck potion timer is unchanged")
end)
