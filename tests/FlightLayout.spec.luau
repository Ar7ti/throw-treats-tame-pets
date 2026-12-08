--!strict
-- Logic/FlightLayout: no flight text (luck counter stack, zone banner, PERFECT!, steer hint,
-- catch popups) ever covers the treat's screen path, on 16:9, the owner's 16:10 Mac and a 667x330 phone, at every
-- "Interface size" setting.
local T = require("./T")
local FlightLayout = require("../src/shared/Logic/FlightLayout")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Steer = require("../src/shared/Config/Steer")

-- The UI scale (Logic/HudLayout.Scale, the one App/Common/UiScale uses), with the "Interface size" factor (0.8 .. 1.2).
local function uiScale(width: number, height: number, touch: boolean, user: number): number
	return HudLayout.Scale(width, height, touch, user)
end

local devices = {
	{ Name = "desktop 16:9 1920x1080", W = 1920, H = 1080, Touch = false },
	{ Name = "Mac Air 16:10 1470x956", W = 1470, H = 956, Touch = false },
	{ Name = "phone 667x330", W = 667, H = 330, Touch = true },
}

local function show(r: FlightLayout.Rect): string
	return string.format("y %d..%d x %d..%d", r.Y, r.Y + r.H, r.X, r.X + r.W)
end

T.test("FlightLayout: no flight text meets the treat's path", function()
	for _, device in devices do
		local path = FlightLayout.TreatPath(device.W, device.H)
		T.ok(path.Y > 0 and path.Y + path.H < device.H, device.Name .. ": path on screen")
		local hint = FlightLayout.Hint(device.W, device.H)
		T.ok(not FlightLayout.Overlaps(hint, path), device.Name .. ": steer hint covers the treat")
		T.ok(hint.Y + hint.H <= device.H, device.Name .. ": hint on screen")
		local popup = FlightLayout.CatchPopup(device.W, device.H)
		T.ok(not FlightLayout.Overlaps(popup, path), device.Name .. ": catch popup covers the treat")
		for _, user in { 0.8, 1, 1.2 } do
			local scale = uiScale(device.W, device.H, device.Touch, user)
			local texts = FlightLayout.Texts(device.W, device.H, scale)
			for name, rect in texts do
				T.ok(
					not FlightLayout.Overlaps(rect, path),
					`{device.Name} x{user}: {name} ({show(rect)}) covers the treat ({show(path)})`
				)
				T.ok(rect.Y >= 0 and rect.Y + rect.H <= device.H, `{device.Name} x{user}: {name} on screen`)
			end
			T.ok(not FlightLayout.Overlaps(texts.Band, hint), `{device.Name} x{user}: PERFECT! over the hint`)
			T.ok(texts.Meters.Y + texts.Meters.H < path.Y, `{device.Name} x{user}: counter stack above the treat`)
			if user == 1 then
				print(
					string.format(
						"  %s (scale %.3f): path %s | stack %s | band %s | hint %s | popup %s",
						device.Name,
						scale,
						show(path),
						show({
							X = 0,
							Y = texts.Luck.Y,
							W = device.W,
							H = texts.Meters.Y + texts.Meters.H - texts.Luck.Y,
						}),
						show(texts.Band),
						show(hint),
						show(popup)
					)
				)
			end
		end
	end
end)

T.test("FlightLayout: the treat sits below the screen centre in the follow shot", function()
	-- 26 back, 12 up, looking 10 ahead: the treat is ~6.3 degrees under the view axis -> ~58% down the screen.
	local path = FlightLayout.TreatPath(1920, 1080)
	T.ok(path.Y > 1080 * 0.5 and path.Y < 1080 * 0.56, "path top " .. path.Y)
	T.ok(path.Y + path.H > 1080 * 0.6 and path.Y + path.H < 1080 * 0.7, "path bottom " .. path.Y + path.H)
end)

T.test("FlightLayout: the steer hint sits between the touch steer buttons", function()
	for _, device in devices do
		local hint = FlightLayout.Hint(device.W, device.H)
		local button = Steer.Buttons.Size + Steer.Buttons.Margin
		T.ok(hint.X >= button and hint.X + hint.W <= device.W - button, device.Name .. ": hint clear of the buttons")
		T.ok(hint.H >= 44, device.Name .. ": hint stays big")
	end
end)
