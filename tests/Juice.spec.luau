--!strict
-- Feedback maths (#80): income batching, count-up, bump, throttle.
local T = require("./T")
local JuiceLogic = require("../src/shared/Logic/Juice")
local Config = require("../src/shared/Config/Juice")
local Income = require("../src/shared/Config/Income")

T.test("Juice batch: drips every second show at most one popup per BatchSeconds, nothing is lost", function()
	local every = Config.Income.BatchSeconds
	local batch = JuiceLogic.NewBatch()
	local shown, popups = 0, 0
	local lastPopup = -math.huge
	for second = 0, 59 do
		local out = JuiceLogic.BatchAdd(batch, 10, second, every)
		if out then
			T.eq(second - lastPopup >= every, true, `gap at {second}`)
			lastPopup = second
			popups += 1
			shown += out
		end
	end
	local rest = JuiceLogic.BatchFlush(batch, 1000, every) or 0
	T.eq(shown + rest, 600, "every drip counted once")
	T.eq(popups, 30, "one popup per 2 s over a minute")
	T.eq(JuiceLogic.BatchFlush(batch, 2000, every), nil, "empty batch shows nothing")
end)

T.test("Juice batch: the first drip after a quiet spell shows at once; leftovers flush when due", function()
	local batch = JuiceLogic.NewBatch()
	T.eq(JuiceLogic.BatchAdd(batch, 5, 100, 2), 5, "first")
	T.eq(JuiceLogic.BatchAdd(batch, 7, 101, 2), nil, "collecting")
	T.eq(JuiceLogic.BatchFlush(batch, 101.5, 2), nil, "not due")
	T.eq(JuiceLogic.BatchFlush(batch, 102, 2), 7, "due")
	T.eq(JuiceLogic.BatchAdd(batch, 3, 200, 2), 3, "quiet spell over")
end)

T.test("Juice batch window is longer than the income tick (otherwise it batches nothing)", function()
	T.eq(Config.Income.BatchSeconds > Income.TickSeconds, true)
	T.eq(Config.Income.MaxPopups >= 1, true)
end)

T.test("Juice.CountUp rises from `from` to exactly `to`, drops at once", function()
	T.eq(JuiceLogic.CountUp(100, 200, 0), 100, "start")
	T.eq(JuiceLogic.CountUp(100, 200, 1), 200, "end")
	T.eq(JuiceLogic.CountUp(100, 200, 2), 200, "past the end")
	local mid = JuiceLogic.CountUp(100, 200, 0.5)
	T.eq(mid > 150 and mid < 200, true, "ease-out is past half at half time")
	T.eq(JuiceLogic.CountUp(200, 50, 0.1), 50, "spending shows at once")
	local last = 100
	for i = 1, 20 do
		local v = JuiceLogic.CountUp(100, 200, i / 20)
		T.eq(v >= last, true, "never goes back")
		last = v
	end
end)

T.test("Juice.Bump swells to the peak and lands on exactly 1", function()
	T.eq(JuiceLogic.Bump(0, 1.08), 1, "start")
	T.eq(JuiceLogic.Bump(1, 1.08), 1, "end")
	T.near(JuiceLogic.Bump(0.5, 1.08), 1.08, 1e-9, "peak")
	T.eq(Config.Bump.Seconds <= 0.3 and Config.CountUp.Seconds <= 0.5, true, "short tweens")
end)

T.test("Juice.Allow throttles per key", function()
	local state = {}
	T.eq(JuiceLogic.Allow(state, "a", 0, 0.5), true, "first")
	T.eq(JuiceLogic.Allow(state, "a", 0.2, 0.5), false, "too soon")
	T.eq(JuiceLogic.Allow(state, "b", 0.2, 0.5), true, "other key")
	T.eq(JuiceLogic.Allow(state, "a", 0.5, 0.5), true, "gap passed")
end)

T.test("Juice.PopScale starts small, overshoots once and lands on exactly 1", function()
	local pop = Config.WorldPop
	T.eq(JuiceLogic.PopScale(0, pop.From, pop.Over), pop.From, "start")
	T.eq(JuiceLogic.PopScale(1, pop.From, pop.Over), 1, "end")
	T.near(JuiceLogic.PopScale(0.6, pop.From, pop.Over), pop.Over, 1e-9, "peak")
	local peak = 0
	for i = 0, 50 do
		peak = math.max(peak, JuiceLogic.PopScale(i / 50, pop.From, pop.Over))
	end
	T.eq(peak <= pop.Over + 1e-9, true, "never past Over")
	T.eq(pop.Seconds <= 0.3 and pop.Puff <= 20, true, "short and cheap")
end)

T.test("Juice gains: income drips never count as a gain; a SELL on top of a drip does", function()
	local keep = Config.Coins.DripKeepSeconds
	local gains = JuiceLogic.NewGains()
	for second = 1, 10 do
		JuiceLogic.GainsDrip(gains, 50, second, keep)
		T.eq(JuiceLogic.GainsExtra(gains, 50, second + 0.1), 0, `drip {second}`)
	end
	JuiceLogic.GainsDrip(gains, 50, 11, keep)
	T.eq(JuiceLogic.GainsExtra(gains, 50 + 900, 11.1), 900, "sell in the same tick")
	T.eq(JuiceLogic.GainsExtra(gains, 700, 20), 700, "old credit expired: a daily reward")
	T.eq(JuiceLogic.GainsExtra(gains, -300, 21), 0, "spending is not a gain")
end)

T.test("Juice gains: the cash change can arrive before its drip (settle window)", function()
	local gains = JuiceLogic.NewGains()
	-- cash rose at t=5.00, drip remote arrived at t=5.05, judged at t=5.30
	JuiceLogic.GainsDrip(gains, 40, 5.05, Config.Coins.DripKeepSeconds)
	T.eq(JuiceLogic.GainsExtra(gains, 40, 5 + Config.Coins.SettleSeconds), 0)
	T.eq(Config.Coins.SettleSeconds < 1 and Config.Coins.Pool >= Config.Coins.Count, true)
end)

T.test("Juice sounds named in Config exist in AssetsIds/Sounds", function()
	local Sounds = require("../src/shared/Source/Game/AssetsIds/Sounds")
	local names = { Config.ToastSounds.Success, Config.ToastSounds.Info, Config.WorldPop.Sound, Config.Coins.Sound }
	local throw = Config.ThrowSounds
	table.insert(names, throw.Whoosh)
	table.insert(names, throw.Land)
	table.insert(names, throw.Flake)
	for _, rule in throw.Reveal do
		table.insert(names, rule.Sound)
	end
	for _, name in names do
		local id = Sounds.SFX[name]
		T.eq(type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil, true, name)
	end
end)

T.test("Juice.RevealSound: rarer pets get a bigger sting, Rainbow always the top one", function()
	local Rarities = require("../src/shared/Config/Rarities")
	local rules = Config.ThrowSounds
	T.eq(JuiceLogic.RevealSound(rules, Rarities.Order.Common, "None"), "RevealCommon", "common")
	T.eq(JuiceLogic.RevealSound(rules, Rarities.Order.Epic, "None"), "RevealEpic", "epic")
	T.eq(JuiceLogic.RevealSound(rules, Rarities.Order.Legendary, "None"), "RevealLegendary", "legendary")
	T.eq(JuiceLogic.RevealSound(rules, Rarities.Order.Secret, nil), "RevealSecret", "secret")
	T.eq(JuiceLogic.RevealSound(rules, Rarities.Order.Common, "Rainbow"), "RevealSecret", "rainbow")
	T.eq(JuiceLogic.RevealSound(rules, nil, nil), "RevealCommon", "unknown rarity")
	local Mutations = require("../src/shared/Config/Mutations")
	local found = false
	for _, mutation in Mutations.List or {} do
		if mutation.Id == rules.TopMutation then
			found = true
		end
	end
	T.eq(found, true, "TopMutation is a real mutation")
end)

T.test("Juice.PopIn opens from From with a small overshoot and settles on exactly 1", function()
	local from = Config.PopIn.From
	T.near(JuiceLogic.PopIn(0, from), from, 1e-9, "start")
	T.eq(JuiceLogic.PopIn(1, from), 1, "end")
	local peak = 0
	for i = 0, 100 do
		peak = math.max(peak, JuiceLogic.PopIn(i / 100, from))
	end
	T.eq(peak > 1 and peak < 1.05, true, `small overshoot ({peak})`)
	T.eq(Config.PopIn.Seconds >= 0.1 and Config.PopIn.Seconds <= 0.3, true, "0.1-0.3 s")
end)

T.test("Juice.BigMoment: Mythic+ or Rainbow only", function()
	local Rarities = require("../src/shared/Config/Rarities")
	local kick = Config.Kick
	local function pet(rarity: string, mutation: string?)
		return { Rank = Rarities.Order[rarity], Mutation = mutation or "None" }
	end
	T.eq(JuiceLogic.BigMoment({ pet("Common"), pet("Legendary") }, kick.MinRank, kick.Mutation), false, "legendary")
	T.eq(JuiceLogic.BigMoment({ pet("Common"), pet("Mythic") }, kick.MinRank, kick.Mutation), true, "mythic")
	T.eq(JuiceLogic.BigMoment({ pet("Secret") }, kick.MinRank, kick.Mutation), true, "secret")
	T.eq(JuiceLogic.BigMoment({ pet("Common", "Rainbow") }, kick.MinRank, kick.Mutation), true, "rainbow")
	T.eq(JuiceLogic.BigMoment({}, kick.MinRank, kick.Mutation), false, "empty")
	T.eq(kick.Fov <= 8 and kick.Seconds <= 0.4, true, "small")
end)

T.test("Juice.ShakeOffset dies out and ends at exactly 0", function()
	local shake = Config.Shake
	T.eq(JuiceLogic.ShakeOffset(0, shake.Pixels, shake.Cycles), 0, "start")
	T.eq(JuiceLogic.ShakeOffset(1, shake.Pixels, shake.Cycles), 0, "end")
	for i = 1, 99 do
		T.eq(math.abs(JuiceLogic.ShakeOffset(i / 100, shake.Pixels, shake.Cycles)) <= shake.Pixels, true, "bounded")
	end
end)
