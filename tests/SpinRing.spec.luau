--!strict
-- Logic/SpinRing: the spin ring draws the exact meter value the server validates; the top windows are the bands.
local T = require("./T")
local SpinRing = require("../src/shared/Logic/SpinRing")
local Meter = require("../src/shared/Logic/Meter")
local Throw = require("../src/shared/Config/Throw")

T.test("SpinRing: the input flag is Meter or Spin", function()
	T.ok(Throw.Input == "Meter" or Throw.Input == "Spin", "Config/Throw.Input")
	T.ok(Throw.Spin.MinHoldSeconds >= 0 and Throw.Spin.MinHoldSeconds < Throw.Accept.MaxHoldSeconds)
end)

T.test("SpinRing: windows are the bands (half-width = 180 x (1 - From))", function()
	local windows = SpinRing.Windows()
	T.eq(#windows, 2)
	T.eq(windows[1].Id, "Great", "widest first")
	T.eq(windows[2].Id, "Perfect")
	T.near(windows[1].Half, 45, 1e-9)
	T.near(windows[2].Half, 14.4, 1e-9)
end)

T.test("SpinRing: spark in the top window <=> Meter.Band of the same moment", function()
	local cycle = Throw.Meter.CycleSeconds
	local samples = 4000
	local seen = { Perfect = 0, Great = 0, Normal = 0 }
	for i = 0, samples do
		local t = cycle * 3 * i / samples + 0.000137 -- off the exact band edges
		local band = Meter.Band(Meter.At(t))
		local angle = SpinRing.Angle(t)
		T.ok(angle >= 0 and angle < 360, "angle in range")
		T.eq(SpinRing.BandAt(angle).Id, band.Id, "band at t = " .. t)
		local inPerfect = SpinRing.FromTop(angle) <= SpinRing.Windows()[2].Half
		T.eq(inPerfect, band.Id == "Perfect", "perfect window at t = " .. t)
		seen[band.Id] += 1
	end
	T.ok(seen.Perfect > 0 and seen.Great > 0 and seen.Normal > 0, "every band is reached")
end)

T.test("SpinRing: one lap per meter cycle, continuous, clockwise", function()
	local cycle = Throw.Meter.CycleSeconds
	T.near(SpinRing.Angle(0), 180, 1e-9, "starts at the bottom")
	local steps = 2000
	local previous = SpinRing.Angle(0)
	local travelled = 0
	for i = 1, steps do
		local angle = SpinRing.Angle(cycle * i / steps)
		local delta = (angle - previous) % 360
		T.ok(delta < 30, "no jump at step " .. i)
		travelled += delta
		previous = angle
	end
	T.near(travelled, 360, 1e-6, "one full clockwise lap per cycle")
	T.near(SpinRing.Angle(cycle * 0.45), 0, 1e-6, "top at the end of the rise")
end)

T.test("SpinRing: angle <-> position round trip on both sides", function()
	for _, p in { 0, 0.1, 0.5, 0.75, 0.92, 1 } do
		T.near(SpinRing.Position(SpinRing.AngleOf(p, true)), p, 1e-9)
		T.near(SpinRing.Position(SpinRing.AngleOf(p, false)), p, 1e-9)
	end
end)

T.test("SpinRing: arcs, points, pitch, radius, hold", function()
	local segments = SpinRing.Segments(45, 4)
	T.ok(#segments >= 22, "enough segments")
	for _, angle in segments do
		T.ok(SpinRing.FromTop(angle) <= 45, "segment inside the arc")
	end
	local x, y = SpinRing.Point(0, 100)
	T.near(x, 0, 1e-9)
	T.near(y, -100, 1e-9, "top is up on screen")
	x, y = SpinRing.Point(90, 100)
	T.near(x, 100, 1e-9, "clockwise: right")
	T.near(y, 0, 1e-9)
	T.eq(SpinRing.Pitch(0), Throw.Spin.Sounds.PitchStart)
	T.ok(SpinRing.Pitch(1) > SpinRing.Pitch(0), "pitch rises per lap")
	T.eq(SpinRing.Pitch(100), Throw.Spin.Sounds.PitchMax)
	T.ok(SpinRing.Radius(330) >= 56, "phone ring")
	T.ok(SpinRing.Radius(330) * 2 < 330, "fits a 667x330 phone")
	T.ok(not SpinRing.IsThrow(0.05), "a tap is not a throw")
	T.ok(SpinRing.IsThrow(Throw.Spin.MinHoldSeconds), "a hold is")
	T.eq(SpinRing.Laps(0), 0)
	T.eq(SpinRing.Laps(Throw.Meter.CycleSeconds * 2.5), 2)
end)
