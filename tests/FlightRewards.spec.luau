--!strict
-- Logic/FlightRewards (task D, 2026-11-25): the gift roll, gift cash, the luck potion, the snowflake boost maths and
-- the flight badge / popup layout (never over the treat or the other flight text).
local T = require("./T")
local FlightRewards = require("../src/shared/Logic/FlightRewards")
local FlightLayout = require("../src/shared/Logic/FlightLayout")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Config = require("../src/shared/Config/FlightRewards")

local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function constant(value: number): () -> number
	return function()
		return value
	end
end

T.test("FlightRewards.RollGift: 70 / 25 / 5 by config, deterministic with a seed", function()
	local w = Config.Gift.Weights
	T.eq(w.Coins + w.Food + w.Potion, 100, "weights are percents")
	T.eq(FlightRewards.RollGift(constant(0)), "Coins", "bottom")
	T.eq(FlightRewards.RollGift(constant(0.69)), "Coins", "under 70%")
	T.eq(FlightRewards.RollGift(constant(0.71)), "Food", "70..95%")
	T.eq(FlightRewards.RollGift(constant(0.96)), "Potion", "top 5%")
	local a, b = seeded(7), seeded(7)
	for _ = 1, 50 do
		T.eq(FlightRewards.RollGift(a), FlightRewards.RollGift(b), "same seed, same kinds")
	end
	local counts = { Coins = 0, Food = 0, Potion = 0 }
	local rng = seeded(42)
	local n = 20000
	for _ = 1, n do
		local kind = FlightRewards.RollGift(rng)
		counts[kind] += 1
	end
	T.near(counts.Coins / n, 0.70, 0.02, "coins share")
	T.near(counts.Food / n, 0.25, 0.02, "food share")
	T.near(counts.Potion / n, 0.05, 0.01, "potion share")
end)

T.test("FlightRewards.GiftCash: coins and potion pay the coin gift, food = share of the next food, clamped", function()
	local food = Config.Gift.Food
	T.eq(FlightRewards.GiftCash("Coins", 50, 1e9), 50, "coins")
	T.eq(FlightRewards.GiftCash("Potion", 50, 1e9), 50, "potion also pays the coin gift")
	T.eq(FlightRewards.GiftCash("Food", 50, nil), 50 * food.AllOwnedGifts, "every food owned")
	T.eq(FlightRewards.GiftCash("Food", 50, 0), 50 * food.MinGifts, "never under the coin gift")
	T.eq(FlightRewards.GiftCash("Food", 50, 1e9), 50 * food.MaxGifts, "never over MaxGifts coin gifts")
	local price = math.floor(50 * 2 / food.PriceShare) -- share of it = 2 coin gifts, inside the clamp
	T.eq(FlightRewards.GiftCash("Food", 50, price), 100, "share of the next price")
	T.eq(FlightRewards.GiftCash("Coins", 12.7, nil), 12, "whole cash")
end)

T.test("FlightRewards: luck potion expiry restarts, never stacks, runs down on os.time", function()
	local p = Config.Potion
	T.eq(FlightRewards.PotionUntil(1000, 0), 1000 + p.Seconds, "fresh potion")
	T.eq(FlightRewards.PotionUntil(1100, 1000 + p.Seconds), 1100 + p.Seconds, "a new one restarts the full time")
	T.eq(FlightRewards.PotionUntil(1000, nil), 1000 + p.Seconds, "missing value")
	T.eq(FlightRewards.PotionLuck(1000 + p.Seconds, 1000), p.Multiplier, "running")
	T.eq(FlightRewards.PotionLuck(1000 + p.Seconds, 1000 + p.Seconds), 1, "expired at the second")
	T.eq(FlightRewards.PotionLuck(0, 1000), 1, "none")
	T.eq(FlightRewards.PotionLuck(nil, 1000), 1, "nil")
	T.ok(p.Multiplier > 1 and p.Seconds > 0, "a potion helps")
end)

T.test("FlightRewards.Boost: share of the distance still to fly", function()
	T.near(FlightRewards.Boost(400, 0.5), 200 * Config.Boost.Share, 1e-9, "half way")
	T.eq(FlightRewards.Boost(400, 1), 0, "at the landing")
	T.near(FlightRewards.Boost(400, -1), 400 * Config.Boost.Share, 1e-9, "clamped s")
	T.eq(FlightRewards.Boost(-5, 0.2), 0, "no negative distance")
	T.eq(Config.Boost.Enabled, false, "not wired until the client arc can follow it (see Config header)")
end)

-- The UI scale (Logic/HudLayout.Scale, the one App/Common/UiScale uses), with the "Interface size" factor.
local function uiScale(width: number, height: number, touch: boolean, user: number): number
	return HudLayout.Scale(width, height, touch, user)
end

T.test("FlightRewards.Layout: badge and popup never cover the treat or the flight text", function()
	local devices = {
		{ W = 1920, H = 1080, Touch = false },
		{ W = 1470, H = 956, Touch = false },
		{ W = 1280, H = 720, Touch = false },
		{ W = 667, H = 330, Touch = true },
		{ W = 932, H = 430, Touch = true },
		{ W = 1024, H = 768, Touch = true },
	}
	for _, d in devices do
		local path = FlightLayout.TreatPath(d.W, d.H)
		local catch = FlightLayout.CatchPopup(d.W, d.H)
		local hint = FlightLayout.Hint(d.W, d.H)
		for _, user in { 0.8, 1, 1.2 } do
			local scale = uiScale(d.W, d.H, d.Touch, user)
			local texts = FlightLayout.Texts(d.W, d.H, scale)
			local mine = FlightRewards.Layout(d.W, d.H, scale)
			local name = `{d.W}x{d.H} x{user}`
			T.ok(not FlightLayout.Overlaps(mine.Badge, mine.Popup), name .. ": badge vs popup")
			for key, rect in mine do
				T.ok(rect.X >= 0 and rect.X + rect.W <= d.W, `{name}: {key} inside the width`)
				T.ok(rect.Y >= 0 and rect.Y + rect.H <= d.H, `{name}: {key} inside the height`)
				T.ok(not FlightLayout.Overlaps(rect, path), `{name}: {key} covers the treat`)
				if key == "Popup" then -- the badge sits in the counter row, which shares the catch band by design
					T.ok(not FlightLayout.Overlaps(rect, catch), `{name}: {key} covers the catch popups`)
				end
				T.ok(not FlightLayout.Overlaps(rect, hint), `{name}: {key} covers the steer hint`)
				for textName, text in texts do
					if textName ~= "Banner" then -- the banner is a full-width strip above the counter
						T.ok(not FlightLayout.Overlaps(rect, text), `{name}: {key} covers {textName}`)
					end
				end
				T.ok(not FlightLayout.Overlaps(rect, texts.Banner), `{name}: {key} covers the zone banner`)
			end
		end
	end
end)

-- the server shows at most one gift per throw, on ~1 throw
-- in 6, more often while Gift Snowfall runs; the chance is Config and the roll is seeded (same seed, same throw).
T.test("Gift spawn: at most one per throw, ~1 in 6 throws, Gift Snowfall raises it, deterministic per seed", function()
	local ThrowMath = require("../src/shared/Logic/ThrowMath")
	local Pickups = require("../src/shared/Config/Pickups")
	T.near(ThrowMath.GiftChance(), 1 / 6, 1e-9, "calm chance")
	T.near(ThrowMath.GiftChance(""), 1 / 6, 1e-9, "calm id")
	T.near(ThrowMath.GiftChance("Blizzard"), 1 / 6, 1e-9, "other events do not change it")
	T.near(ThrowMath.GiftChance("GiftSnowfall"), math.min(1, Pickups.Gift.ThrowChance * 3), 1e-9, "Gift Snowfall x3")
	T.ok(ThrowMath.GiftChance("GiftSnowfall") > ThrowMath.GiftChance(), "the event raises it")

	local function share(chance: number?, seed: number): number
		local rng = seeded(seed)
		local throws, withGift = 6000, 0
		for _ = 1, throws do
			local distance = 100 + rng() * 700
			local seconds, apex = ThrowMath.Flight(distance)
			local gifts = 0
			for _, pickup in ThrowMath.Pickups(rng, distance, apex, seconds, { GiftChance = chance }) do
				if pickup.Kind == "Gift" then
					gifts += 1
				end
			end
			T.ok(gifts <= 1, "never more than one gift on a throw")
			if gifts == 1 then
				withGift += 1
			end
		end
		return withGift / throws
	end
	local calm = share(nil, 11)
	T.near(calm, 1 / 6, 0.02, "about 1 throw in 6 shows a gift")
	T.ok(calm < 0.3, "far from every throw (was ~70%)")
	T.near(share(ThrowMath.GiftChance("GiftSnowfall"), 12), ThrowMath.GiftChance("GiftSnowfall"), 0.03, "Gift Snowfall")
	T.eq(share(0, 13), 0, "chance 0 = no gift")

	local a = ThrowMath.Pickups(seeded(5), 400, 40, 4, { GiftChance = 1 })
	local b = ThrowMath.Pickups(seeded(5), 400, 40, 4, { GiftChance = 1 })
	T.eq(#a, #b, "same seed, same pickups")
	for i, pickup in a do
		T.eq(pickup.S, b[i].S, "same spot")
		T.eq(pickup.Lateral, b[i].Lateral, "same side")
	end
end)
