--!strict
-- Flight controls hint (Screens/Throw/_FlightHint): which input the player uses and what the hint says. Pure (input
-- types by Enum name), tested in tests/FlightHint.spec.luau. Numbers and texts live in Config/Steer.Hint.
local Steer = require("../Config/Steer")

local FlightHint = {}

export type Platform = "Keyboard" | "Touch" | "Gamepad"
export type Content = {
	Platform: Platform,
	Full: boolean, -- two lines (first flights) or the small one-line hint
	Keys: { string }?, -- key caps before the text (keyboard, gamepad)
	Finger: boolean, -- the finger icon before the text (touch)
	Text: string,
	Sub: string?,
}

-- UserInputType name -> platform; anything else (Focus, None, TextInput...) keeps the previous one.
function FlightHint.Platform(inputType: string, previous: Platform?): Platform
	if inputType == "Touch" then
		return "Touch"
	elseif string.sub(inputType, 1, 7) == "Gamepad" then
		return "Gamepad"
	elseif inputType == "Keyboard" or string.sub(inputType, 1, 5) == "Mouse" then
		return "Keyboard"
	end
	return previous or "Keyboard"
end

-- Full hint while the saved throw count (already counting this flight) is within Config.Hint.Throws.
function FlightHint.Full(throws: number?): boolean
	return (tonumber(throws) or 0) <= Steer.Hint.Throws
end

function FlightHint.Content(platform: Platform, throws: number?): Content
	local look = Steer.Hint
	local full = FlightHint.Full(throws)
	return {
		Platform = platform,
		Full = full,
		Keys = if platform == "Keyboard" then look.Keys elseif platform == "Gamepad" then { look.Stick } else nil,
		Finger = platform == "Touch",
		Text = look.Text[platform],
		Sub = if full then look.Sub else nil,
	}
end

return FlightHint
