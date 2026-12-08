--!strict
-- Logic/Training: step timing, power gain with the X2 dash, buy checks.
local T = require("./T")
local Training = require("../src/shared/Logic/Training")
local Treadmills = require("../src/shared/Config/Treadmills")

T.test("Training.Steps: one step per interval, leftover carried, catch-up bounded", function()
	local steps, left = Training.Steps(0, 0.4, 2, 10)
	T.eq(steps, 0, "0.4 s at 2/s")
	T.near(left, 0.4, 1e-9, "carried")
	steps, left = Training.Steps(left, 0.2, 2, 10)
	T.eq(steps, 1, "0.6 s -> 1 step")
	T.near(left, 0.1, 1e-9, "leftover")
	steps, left = Training.Steps(0, 100, 2, 10)
	T.eq(steps, 10, "bounded")
	T.ok(left <= 0.5, "stall dropped")
	T.eq((Training.Steps(0, -5, 2, 10)), 0, "negative dt")
end)

T.test("Training.Gain: tier gain grows, X2 dash doubles, unknown earns nothing", function()
	local last = 0
	for _, treadmill in Treadmills.List do
		local gain = Training.Gain(treadmill.Id, 1, false)
		T.ok(gain > last, treadmill.Id .. " gains more")
		T.eq(Training.Gain(treadmill.Id, 1, true), gain * Treadmills.Dash.Multiplier, treadmill.Id .. " X2")
		last = gain
	end
	T.eq(Treadmills.Dash.Multiplier, 2, "owner decision: X2")
	T.eq(Training.Gain("Nope", 5, true), 0, "unknown")
	T.eq(Training.Gain("Wooden", 0, true), 0, "no steps")
end)

T.test("Training.CanBuy: price, owned, unknown", function()
	local ice = Treadmills.ById.Ice
	T.eq(select(2, Training.CanBuy(ice.Price - 1, {}, "Ice")), "NotEnoughCash", "short")
	T.eq((Training.CanBuy(ice.Price, {}, "Ice")), true, "exact price")
	T.eq(select(2, Training.CanBuy(1e9, { Ice = true }, "Ice")), "Owned", "owned")
	T.eq(select(2, Training.CanBuy(1e9, {}, "Nope")), "Unknown", "unknown")
	T.eq(select(2, Training.CanBuy(0, { Wooden = true }, Treadmills.Default)), "Owned", "default owned in template")
end)
