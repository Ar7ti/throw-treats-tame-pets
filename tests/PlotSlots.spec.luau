--!strict
-- B2 buyable pet slots: Config/Plot price curve, Logic/PlotSlots (buy, cap, pass, load rule, placement limit) and
-- the additive saved PlotSlots default.
local T = require("./T")
local Plot = require("../src/shared/Config/Plot")
local Rules = require("../src/shared/Logic/PlotSlots")
local WalkIn = require("../src/shared/Config/WalkIn")
local Template = require("../src/shared/Features/Services/DataService/Template")

T.test("PlotSlots: start 5, max 15, one price per buyable slot, strictly rising, whole dollars", function()
	T.eq(Plot.StartSlots, 5, "start")
	T.eq(Plot.MaxSlots, 15, "max")
	T.eq(#Plot.SlotPrices, Plot.MaxSlots - Plot.StartSlots, "a price for slots 6..15")
	local last = 0
	for i, price in Plot.SlotPrices do
		T.ok(price > 0 and price % 1 == 0, `slot {Plot.StartSlots + i} price is a whole positive number`)
		T.ok(price >= last * 2, `slot {Plot.StartSlots + i} costs at least double the one before`)
		T.ok(price < 2 ^ 53, "exact in a double")
		last = price
	end
	T.eq(Rules.NextPrice(5), Plot.SlotPrices[1], "the 6th slot is the first price")
	T.eq(Rules.NextPrice(14), Plot.SlotPrices[#Plot.SlotPrices], "the 15th slot is the last price")
	T.eq(Rules.NextPrice(15), nil, "MAX: nothing more to buy")
end)

T.test("PlotSlots.CanBuy: exactly the price, one cash short refused, nothing past MAX, junk safe", function()
	local price = Plot.SlotPrices[1]
	T.eq(select(2, Rules.CanBuy(price, 5)), "Ok", "exact cash")
	T.eq(select(3, Rules.CanBuy(price, 5)), price, "the price it charges")
	T.eq(select(2, Rules.CanBuy(price - 1, 5)), "NotEnoughCash", "one short")
	T.eq(select(2, Rules.CanBuy(1e300, 15)), "Max", "at the cap")
	T.eq(select(2, Rules.CanBuy(1e300, 99)), "Max", "a saved value above the cap counts as the cap")
	T.eq(select(2, Rules.CanBuy(1e300, nil)), "Ok", "missing save = start slots")
	T.eq(select(3, Rules.CanBuy(1e300, "7")), Plot.SlotPrices[1], "junk save = start slots")
	T.eq(select(2, Rules.CanBuy(0 / 0, 5)), "NotEnoughCash", "NaN cash")
	-- buying all ten in a row costs the sum and stops at 15
	local owned, spent = 5, 0
	for _ = 1, 20 do
		local ok, _, cost = Rules.CanBuy(2 ^ 53 - 1, owned)
		if not ok then
			break
		end
		spent += cost :: number
		owned += 1
	end
	T.eq(owned, 15, "stops at MaxSlots")
	local sum = 0
	for _, price in Plot.SlotPrices do
		sum += price
	end
	T.eq(spent, sum, "pays each price once")
end)

T.test("PlotSlots: the pass adds PassSlots on top of the cash slots, past MaxSlots", function()
	T.eq(Plot.PassSlots, 4, "matches the ExtraSlots pass name (+4)")
	T.eq(Rules.Total(5, false), 5, "no pass")
	T.eq(Rules.Total(5, true), 9, "pass at the start")
	T.eq(Rules.Total(15, true), 19, "pass at the cash max")
	T.eq(Rules.Cap(false), 15, "cap")
	T.eq(Rules.Cap(true), 19, "cap with the pass")
	T.eq(Rules.NextPrice(Rules.Owned(5)), Plot.SlotPrices[1], "the pass does not make cash slots dearer")
end)

T.test("PlotSlots.Migrate: max(saved or 5, pets placed), within 5..15", function()
	T.eq(Rules.Migrate(nil, 0, false), 5, "new player")
	T.eq(Rules.Migrate(5, 6, false), 6, "an old save (6 start slots) with 6 pets keeps all 6")
	T.eq(Rules.Migrate(5, 3, false), 5, "fewer pets than slots: unchanged")
	T.eq(Rules.Migrate(9, 2, false), 9, "bought slots are never taken away")
	T.eq(Rules.Migrate(5, 40, false), 15, "never past the cap")
	T.eq(Rules.Migrate(5, 8, true), 5, "a pass owner's extra pets fill the pass slots first")
	T.eq(Rules.Migrate(5, 11, true), 7, "and only the rest raise the cash slots")
	T.eq(Rules.Migrate("x", 0, false), 5, "junk")
end)

T.test("PlotSlots.FreeKey: counts pets, not indexes; the lowest free key", function()
	T.eq(Rules.FreeKey({}, 5), "1", "empty")
	T.eq(Rules.FreeKey({ ["1"] = "a", ["3"] = "b" }, 5), "2", "gap")
	local full = {}
	for i = 1, 5 do
		full[tostring(i)] = "p" .. i
	end
	T.eq(Rules.FreeKey(full, 5), nil, "full at 5")
	T.eq(Rules.FreeKey(full, 6), "6", "one bought slot opens key 6")
	-- an old save with a pet in key 6 and a gap below never holds more pets than slots
	local gappy = { ["1"] = "a", ["2"] = "b", ["6"] = "c", ["4"] = "d", ["5"] = "e" }
	T.eq(Rules.FreeKey(gappy, 5), nil, "5 pets in 5 slots even with key 6 used")
	T.eq(Rules.FreeKey(gappy, 6), "3", "the gap is filled first")
	T.eq(Rules.Placed(gappy), 5, "placed")
end)

T.test("Slot circle prompt: gated by the cylinder, the server sells wherever it shows", function()
	-- the circle is Config/WalkIn.Zones.SlotCircle (its radius from Plot.SlotShop.Circle), the prompt
	-- shows only inside it (Controllers/UpgradeCircles) and the server sells inside it + ServerMargin.
	local zone, rules = WalkIn.Zones.SlotCircle, WalkIn.Rules
	T.eq(zone.Radius, Plot.SlotShop.Circle.Diameter / 2, "one source for the radius")
	T.eq((Plot.SlotShop :: any).ServerMargin, nil, "no second server slack")
	T.eq((Plot.SlotShop :: any).Height, nil, "no second height")
	local prompt = Plot.SlotShop.Prompt
	T.ok(
		prompt.MaxDistance >= math.sqrt((zone.Radius + 1 + rules.StayMargin) ^ 2 + zone.Height ^ 2),
		"reaches the cylinder"
	)
	T.ok(rules.StayMargin + 1.5 <= rules.ServerMargin, "where it shows the server sells, with 1.5 studs of lag")
	T.ok(prompt.HoldSeconds >= 0.5 and prompt.HoldSeconds <= 0.8, "owner: hold E")
	T.eq(prompt.TouchHoldSeconds, 0, "owner: a tap on touch")
end)

T.test("Data template: PlotSlots is additive with the start default", function()
	local template = Template.Template :: any
	T.eq(template.PlotSlots, Plot.StartSlots, "default")
	T.eq(Template.New().PlotSlots, Plot.StartSlots, "fresh profile")
	T.ok(template.Plot ~= nil, "the Plot map key is kept")
end)
