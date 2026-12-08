--!strict
-- Throw spots: simultaneous throwers never share a spot on the line.
local T = require("./T")
local Throw = require("../src/shared/Config/Throw")
local Plot = require("../src/shared/Config/Plot")
local ThrowSlots = require("../src/shared/Logic/ThrowSlots")

T.test("ThrowSlots.Lateral: one spot per plot, apart, inside the lane; no plot = own spot clamped", function()
	local half = 40 -- Map.ThrowOrigin is 80 studs wide
	local seen = {}
	local offsets = Throw.Start.SlotOffsets
	T.ok(#offsets >= 5, "a spot for each of the 5 plots (Max Players 5)")
	for index = 1, #offsets do
		local x = ThrowSlots.Lateral(index, 0, half)
		for _, other in seen do
			T.ok(math.abs(other - x) >= 6, `plot {index} at {x} is >= 6 studs from {other}`)
		end
		T.ok(math.abs(x) <= half - Throw.Start.LaneMargin, `plot {index} inside the lane`)
		table.insert(seen, x)
	end
	T.eq(ThrowSlots.Lateral(nil, 7, half), 7, "no plot: stays where it is")
	T.eq(ThrowSlots.Lateral(nil, 100, half), half - Throw.Start.LaneMargin, "clamped into the lane")
	T.eq(ThrowSlots.Lateral(99, 3, half), 3, "an unknown plot index: own spot")
	T.ok(Plot ~= nil, "plot config loads")
end)
