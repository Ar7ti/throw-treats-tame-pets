--!strict
-- what the plot's upgrade signs say (Logic/UpgradeSigns): the PET SLOTS board and the
-- dumbbell BUY billboard.
local T = require("./T")
local Plot = require("../src/shared/Config/Plot")
local Signs = require("../src/shared/Logic/UpgradeSigns")

local Look = Plot.SlotShop.Look

T.test("UpgradeSigns.Hint: HOLD E with a hold, PRESS E without, the touch text on touch", function()
	T.eq(Signs.Hint(false, 0.6, "E", Look.Hint), "HOLD E", "keyboard, hold")
	T.eq(Signs.Hint(false, 0, "E", Look.Hint), "PRESS E", "keyboard, no hold")
	T.eq(Signs.Hint(true, 0.6, "E", Look.Hint), Look.Hint.Touch, "touch")
	T.eq(
		Signs.Hint(false, Plot.SlotShop.Prompt.HoldSeconds, Plot.SlotShop.Prompt.Key, Look.Hint),
		"HOLD E",
		"the slot circle today"
	)
end)

T.test("UpgradeSigns.Slots: title, big N / M, price red only when the owner cannot pay, MAX at the cap", function()
	T.eq(Look.Title, "PET SLOTS", "owner's title")
	local first = Plot.SlotPrices[1]
	local sign = Signs.Slots(5, 15, first, first)
	T.ok(sign.Known and not sign.Max, "known, not max")
	T.eq(sign.Count, "5 / 15", "count")
	T.eq(sign.Price, "$1K", "the first slot's price")
	T.ok(sign.CanPay, "exact cash pays")
	T.ok(not Signs.Slots(5, 15, first, first - 1).CanPay, "one short: red")
	T.ok(Signs.Slots(5, 15, first, nil).CanPay, "cash not loaded yet: never red")
	T.ok(Signs.Slots(5, 15, first, 0 / 0).CanPay, "NaN cash counts as unknown")
	local max = Signs.Slots(15, 15, 0, 0)
	T.ok(max.Max and max.Price == "" and max.CanPay, "at 15 the price is MAX, never red")
	T.eq(max.Count, "15 / 15", "max count")
	T.eq(Signs.Slots(9, 19, 0, 0).Count, "9 / 19", "the pass raises M")
	local unknown = Signs.Slots(nil, nil, nil, 5)
	T.ok(not unknown.Known and unknown.Count == "- / 15" and unknown.Price == "", "nothing published yet")
end)

local Dumbbells = require("../src/shared/Config/Dumbbells")

T.test(
	"UpgradeSigns.Dumbbell: next tier name, price, +now -> +next XP / rep, red only when short, MAX at the end",
	function()
		local first, second = Dumbbells.Tiers[1], Dumbbells.Tiers[2]
		local sign = Signs.Dumbbell(1, second.Price)
		T.ok(not sign.Max, "not max")
		T.eq(sign.Name, second.Name, "the next tier's name")
		T.eq(sign.Price, "$75", "its price")
		T.eq(
			sign.Gain,
			`+{Dumbbells.Xp(first.PowerPerRep)} -> +{Dumbbells.Xp(second.PowerPerRep)} XP / rep`,
			"now vs next XP per rep"
		)
		T.eq(sign.Gain, "+20 -> +40 XP / rep", "tier 1 -> 2 in the owner's words")
		T.ok(sign.CanPay, "exact cash")
		T.ok(not Signs.Dumbbell(1, second.Price - 1).CanPay, "one short: red")
		T.ok(Signs.Dumbbell(1, nil).CanPay, "cash unknown: not red")
		T.eq(Signs.Dumbbell(nil, 0).Name, second.Name, "no tier published yet = the start tier's next")
		local last = Signs.Dumbbell(#Dumbbells.Tiers, 0)
		T.ok(
			last.Max and last.Price == Dumbbells.Signs.MaxText and last.Gain == "" and last.Name == "",
			"MAX at the last tier"
		)
		T.ok(last.CanPay, "MAX is never red")
		for index = 1, #Dumbbells.Tiers - 1 do
			local s = Signs.Dumbbell(index, 1e300)
			T.ok(#s.Price <= 6 and #s.Name > 0 and #s.Gain > 0, `tier {index}: short price, a name and a gain line`)
		end
	end
)

-- tap-to-buy cards, green Buy / red Short / grey Max, "Level N > Level N+1".
local Cards = require("../src/shared/Config/UpgradeSigns")

T.test("UpgradeSigns.State / Missing / ShortText: green when covered, red with the real gap, grey at MAX", function()
	T.eq(Signs.State(false, true), "Buy", "cash covers it")
	T.eq(Signs.State(false, false), "Short", "not enough")
	T.eq(Signs.State(true, false), "Max", "MAX wins")
	T.eq(Signs.Missing(400, 1_000), 600, "the gap")
	T.eq(Signs.Missing(1_000, 1_000), 0, "exact cash: nothing missing")
	T.eq(Signs.Missing(nil, 1_000), 0, "unknown cash: nothing claimed missing")
	T.eq(Signs.Missing(0 / 0, 1_000), 0, "NaN cash: unknown")
	T.eq(Signs.ShortText(400, 1_000), "Need $600 more", "the toast in the owner's words")
	T.eq(Signs.ShortText(0, 75_000_000), "Need $75M more", "big gaps are short")
	T.ok(string.find(Cards.Texts.Short, "{amount}", 1, true) ~= nil, "the toast text has the amount slot")
end)

T.test("UpgradeSigns.Slots card: Upgrade Pen, Level N > N+1 from the slots bought, the pass does not count", function()
	local first = Plot.SlotPrices[1]
	local start = Signs.Slots(Plot.StartSlots, Plot.MaxSlots, first, first)
	T.eq(start.State, "Buy", "green with exact cash")
	T.eq(start.Title, Cards.Texts.SlotsTitle, "title")
	T.eq(start.Level, 1, "level 1 with the start slots")
	T.eq(start.LevelLine, "Level 1 > Level 2", "level line")
	T.eq(start.Sub, "5 > 6 pet slots", "what the level gives")
	T.eq(start.PriceValue, first, "the price as a number")
	T.eq(Signs.Slots(5, 15, first, first - 1).State, "Short", "one short: red")
	T.eq(Signs.Slots(5, 15, first, nil).State, "Buy", "cash not loaded: never red")
	local third = Signs.Slots(7, 15, Plot.SlotPrices[3], 0)
	T.eq(third.LevelLine, "Level 3 > Level 4", "two slots bought")
	local pass = Signs.Slots(5 + Plot.PassSlots, Plot.MaxSlots + Plot.PassSlots, first, first)
	T.eq(pass.Level, 1, "the pass slots are not cash levels")
	T.eq(pass.Sub, "9 > 10 pet slots", "but the slot count is the real one")
	local max = Signs.Slots(Plot.MaxSlots, Plot.MaxSlots, 0, 0)
	T.eq(max.State, "Max", "grey at the cap")
	T.eq(max.Level, #Plot.SlotPrices + 1, "every price bought = the last level")
	T.eq(max.LevelLine, `Level {#Plot.SlotPrices + 1} - MAX`, "MAX line")
	T.eq(max.Sub, "15 pet slots", "MAX sub")
	T.eq(max.PriceValue, 0, "no price at MAX")
	local unknown = Signs.Slots(nil, nil, nil, 5)
	T.ok(unknown.State == "Buy" and unknown.LevelLine == "" and unknown.Level == 0, "nothing published: empty, not red")
end)

T.test("UpgradeSigns.Dumbbell card: Level = tier, green / red / MAX, the gain as the sub line", function()
	local second = Dumbbells.Tiers[2]
	local sign = Signs.Dumbbell(1, second.Price)
	T.eq(sign.State, "Buy", "exact cash: green")
	T.eq(sign.Title, Cards.Texts.DumbbellTitle, "title")
	T.eq(sign.LevelLine, "Level 1 > Level 2", "tier 1 -> 2")
	T.eq(sign.Sub, sign.Gain, "sub = the XP gain")
	T.eq(sign.PriceValue, second.Price, "price value")
	T.eq(Signs.Dumbbell(1, second.Price - 1).State, "Short", "one short: red")
	T.eq(Signs.Dumbbell(5, 0).LevelLine, "Level 5 > Level 6", "mid ladder")
	local last = Signs.Dumbbell(#Dumbbells.Tiers, 0)
	T.eq(last.State, "Max", "grey at the last tier")
	T.eq(last.LevelLine, `Level {#Dumbbells.Tiers} - MAX`, "MAX line")
	T.ok(#last.Sub > 0 and last.PriceValue == 0, "MAX still says the XP per rep, no price")
	for index = 1, #Dumbbells.Tiers do
		local s = Signs.Dumbbell(index, 0)
		T.ok(#s.LevelLine <= 20 and #s.Title <= 20, `tier {index}: lines short enough for the card`)
	end
end)

T.test("XP / rep labels = what the server grants (Logic/Dumbbells.PerRep): the top tier at a high Power", function()
	local DumbbellLogic = require("../src/shared/Logic/Dumbbells")
	local last = #Dumbbells.Tiers
	local strong = 4.5e8
	local real = DumbbellLogic.Gain(last, 1, false, strong)
	T.ok(real > Dumbbells.Tiers[last].PowerPerRep, "the top tier's floor is above its base at this Power")
	T.eq(DumbbellLogic.PerRep(last, strong), real, "PerRep = one rep of Gain")
	local Format = require("../src/shared/Logic/Format")
	local sign = Signs.Dumbbell(last, 0, strong)
	T.ok(string.find(sign.Sub, Format.Xp(Dumbbells.Xp(real)), 1, true) ~= nil, `MAX sign says the real XP: {sign.Sub}`)
	local before = Signs.Dumbbell(last - 1, 0, strong)
	T.ok(
		string.find(before.Gain, Format.Xp(Dumbbells.Xp(real)), 1, true) ~= nil,
		`next = the real top XP: {before.Gain}`
	)
	-- economy v3: a lower tier shows its full XP below its MaxLevel and the real trickle once it is maxed
	T.eq(Signs.Dumbbell(1, 0).Gain, Signs.Dumbbell(1, 0, 10).Gain, "lower tiers below their cap: Power changes nothing")
	local trickle = Format.Xp(Dumbbells.Xp(DumbbellLogic.PerRep(1, strong)))
	T.ok(string.find(Signs.Dumbbell(1, 0, strong).Gain, trickle, 1, true) ~= nil, "a maxed tier says its real trickle")
end)
