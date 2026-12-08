--!strict
-- Logic/FlightHint: the flight controls hint follows the last input and shrinks after the first Hint.Throws flights.
local T = require("./T")
local FlightHint = require("../src/shared/Logic/FlightHint")
local FlightLayout = require("../src/shared/Logic/FlightLayout")
local Steer = require("../src/shared/Config/Steer")

T.test("FlightHint: platform from the last input type", function()
	T.eq(FlightHint.Platform("Touch"), "Touch")
	T.eq(FlightHint.Platform("Gamepad1"), "Gamepad")
	T.eq(FlightHint.Platform("Keyboard", "Touch"), "Keyboard")
	T.eq(FlightHint.Platform("MouseMovement", "Gamepad"), "Keyboard")
	T.eq(FlightHint.Platform("Focus", "Touch"), "Touch", "a focus change keeps the platform")
	T.eq(FlightHint.Platform("None"), "Keyboard")
end)

T.test("FlightHint: full hint for the first throws, then one line", function()
	T.eq(Steer.Hint.Throws, 5)
	for throws = 1, Steer.Hint.Throws do
		local content = FlightHint.Content("Keyboard", throws)
		T.ok(content.Full and content.Sub == Steer.Hint.Sub, "full on throw " .. throws)
	end
	local later = FlightHint.Content("Keyboard", Steer.Hint.Throws + 1)
	T.ok(not later.Full and later.Sub == nil, "small after the first throws")
	T.ok(FlightHint.Content("Touch", nil).Full, "no data yet = full")
end)

T.test("FlightHint: each platform names its own control", function()
	local keyboard = FlightHint.Content("Keyboard", 1)
	T.eq(table.concat(keyboard.Keys :: { string }, "/"), "A/D")
	T.ok(not keyboard.Finger)
	local touch = FlightHint.Content("Touch", 1)
	T.ok(touch.Finger and touch.Keys == nil and string.find(touch.Text, "Drag") ~= nil)
	local pad = FlightHint.Content("Gamepad", 9)
	T.eq((pad.Keys :: { string })[1], Steer.Hint.Stick)
	T.eq(pad.Text, "Steer")
end)

T.test("FlightHint: both sizes fit the FlightLayout hint rect", function()
	T.ok(Steer.Hint.SmallHeight >= 44 and Steer.Hint.SmallHeight <= Steer.Hint.Height)
	local rect = FlightLayout.Hint(667, 330)
	T.eq(rect.H, Steer.Hint.Height)
end)
