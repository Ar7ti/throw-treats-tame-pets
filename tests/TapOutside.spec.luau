--!strict
-- Tap outside a window closes it: Logic/TapOutside with Config/TapOutside.
local T = require("./T")
local Config = require("../src/shared/Config/TapOutside")
local Logic = require("../src/shared/Logic/TapOutside")

T.test("TapOutside.IsTap: a short still press, never a camera drag", function()
	T.ok(Logic.IsTap(0.1, 2), "quick tap")
	T.ok(not Logic.IsTap(Config.MaxSeconds + 0.1, 0), "a long hold is not a tap")
	T.ok(not Logic.IsTap(0.1, Config.MaxMovePx + 1), "a drag is not a tap")
end)

T.test("TapOutside.ShouldClose: off the window closes it, never the opening tap or a tap on UI", function()
	T.ok(Logic.ShouldClose("Animals", "Animals", false, false), "tap on the world closes My Animals")
	T.ok(not Logic.ShouldClose(nil, "Index", false, false), "the tap that opened the window keeps it open")
	T.ok(not Logic.ShouldClose("Shop", "Shop", true, false), "a tap on the window (or any HUD art) keeps it")
	T.ok(not Logic.ShouldClose("Shop", "Shop", false, true), "a button / thumbstick press keeps it")
	T.ok(not Logic.ShouldClose(nil, nil, false, false), "nothing open: nothing to close")
end)
