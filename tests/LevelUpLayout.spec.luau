--!strict
-- The LEVEL UP banner: level-ups within MergeSeconds join one "LEVEL UP x N" with the gains
-- summed; the banner's whole life never covers the trainer's head + overhead name; the x2 circle never spawns on
-- the banner or the head (Logic/LevelUpLayout, Logic/HudLayout.BoostSpot).
local T = require("./T")
local Dumbbells = require("../src/shared/Config/Dumbbells")
local HudLayout = require("../src/shared/Logic/HudLayout")
local LevelUpLayout = require("../src/shared/Logic/LevelUpLayout")

local SETTINGS = Dumbbells.LevelUp
local WINDOW = SETTINGS.MergeSeconds

-- the UI scale (Logic/HudLayout.Scale, the one Common/UiScale uses)
local function uiScale(width: number, height: number, touch: boolean): number
	return HudLayout.Scale(width, height, touch)
end

-- mirror of Screens/Training/_Screen.LevelUpPlacement / LevelUpArea
local function banner(width: number, height: number, scale: number, touch: boolean): LevelUpLayout.Banner
	local slots = HudLayout.Compute(width, height, scale, touch)
	local titleH = SETTINGS.TitleHeight * scale
	local pad = SETTINGS.StrokePad * scale -- every child (icon, title, gain, outlines) is inside the box
	return {
		Width = titleH * SETTINGS.Width + 2 * pad,
		Height = titleH + SETTINGS.GainHeight * scale + 2 * pad,
		Top = SETTINGS.Top * height,
		Rise = SETTINGS.RisePixels * scale,
		Overshoot = SETTINGS.Overshoot,
		Gutter = SETTINGS.GutterPixels,
		MinShrink = SETTINGS.MinShrink,
		Bottom = HudLayout.AboveBoostRow(slots, math.max(64, Dumbbells.Boost.ButtonSize * scale)),
	}
end

local screens = {
	{ Name = "16:9 1920x1080", W = 1920, H = 1080, Touch = false },
	{ Name = "laptop 1470x956", W = 1470, H = 956, Touch = false },
	{ Name = "short phone 667x330", W = 667, H = 330, Touch = true },
	{ Name = "phone 844x390", W = 844, H = 390, Touch = true },
}

-- what the training camera can show (front camera, zoomed in or out, trainer left / centre / right): the head +
-- name alone, and with an owner billboard (headshot + name + $/s, bigger than the head) above and behind it
local function scenes(width: number, height: number): { { HudLayout.Rect } }
	local list = {}
	for _, cx in { 0.35, 0.5, 0.62 } do
		for _, nameTop in { 0.2, 0.3, 0.4, 0.5 } do
			for _, tall in { 0.14, 0.22 } do
				local w = math.max(160, height * tall * 0.9)
				local head = { X = width * cx - w / 2, Y = height * nameTop, W = w, H = height * tall }
				table.insert(list, { head })
				local side = height * 0.24
				local sign =
					{ X = width * (cx - 0.06) - side / 2, Y = height * math.max(0, nameTop - 0.14), W = side, H = side }
				table.insert(list, { head, sign })
			end
		end
	end
	return list
end

T.test("LevelUpLayout.Merge: level-ups within the window join one banner, the gains add up", function()
	T.eq(WINDOW, 1.5, "the owner's window")
	local a = LevelUpLayout.Merge(nil, 3, 10, WINDOW, 1)
	T.eq(a.Id, 1, "a first level-up starts a banner")
	T.eq(a.Count, 1, "count 1")
	local b = LevelUpLayout.Merge(a, 2, 10.6, WINDOW, 2)
	local c = LevelUpLayout.Merge(b, 1, 11.9, WINDOW, 3)
	T.eq(c.Id, 1, "a burst of 3 keeps one banner")
	T.eq(c.Count, 3, "LEVEL UP x3")
	T.eq(c.Gain, 6, "Throw Power +6")
	T.eq(a.Count, 1, "merging never mutates the earlier burst")
	-- the window counts from the LAST level-up, so a long steady burst keeps merging
	local d = LevelUpLayout.Merge(c, 2, 11.9 + WINDOW, WINDOW, 4)
	T.eq(d.Id, 1, "exactly at the window edge still merges")
	local e = LevelUpLayout.Merge(d, 2, 11.9 + WINDOW * 2 + 0.01, WINDOW, 5)
	T.eq(e.Id, 5, "past the window a new banner starts")
	T.eq(e.Count, 1, "with count 1")
	T.eq(e.Gain, 2, "and only its own gain")
	local back = LevelUpLayout.Merge(e, 2, 1, WINDOW, 6)
	T.eq(back.Id, 6, "a clock that went back starts a new banner")
end)

T.test("LevelUpLayout.Title: LEVEL UP! for one, LEVEL UP xN for a burst", function()
	T.eq(LevelUpLayout.Title(1, SETTINGS.Title, SETTINGS.MultiTitle), "LEVEL UP!", "one")
	T.eq(LevelUpLayout.Title(3, SETTINGS.Title, SETTINGS.MultiTitle), "LEVEL UP x3", "three")
	T.eq(LevelUpLayout.Title(0, SETTINGS.Title, SETTINGS.MultiTitle), "LEVEL UP!", "junk count")
end)

T.test("LevelUpLayout.Place: no head = top centre at full size; a clear head keeps it there", function()
	local b = banner(1920, 1080, uiScale(1920, 1080, false), false)
	local p = LevelUpLayout.Place(1920, 1080, b, {})
	T.eq(p.Shrink, 1, "full size")
	T.near(p.Rect.X + p.Rect.W / 2, 960, 0.01, "centred")
	T.near(p.Rect.Y, SETTINGS.Top * 1080, 0.01, "at Top")
	local low = { X = 900, Y = 800, W = 120, H = 150 }
	T.eq(LevelUpLayout.Place(1920, 1080, b, { low }).Shrink, 1, "a head low on screen does not move it")
end)

T.test(
	"LevelUpLayout.Place: the banner's whole life never covers the head + name or an owner billboard (16:9, 1470x956, 667x330)",
	function()
		for _, screen in screens do
			local scale = uiScale(screen.W, screen.H, screen.Touch)
			local b = banner(screen.W, screen.H, scale, screen.Touch)
			for _, scene in scenes(screen.W, screen.H) do
				local p = LevelUpLayout.Place(screen.W, screen.H, b, scene)
				local area = LevelUpLayout.Area(p.Rect, b.Rise, b.Overshoot)
				for _, rect in scene do
					local label =
						string.format("%s name rect at (%d, %d %dx%d)", screen.Name, rect.X, rect.Y, rect.W, rect.H)
					T.ok(not HudLayout.Overlaps(area, rect), label .. ": banner clears it")
				end
				T.ok(p.Shrink >= LevelUpLayout.Unreadable, screen.Name .. ": still readable (" .. p.Shrink .. ")")
				T.ok(area.X >= 0 and area.X + area.W <= screen.W, screen.Name .. ": on screen")
			end
		end
	end
)

T.test(
	"HudLayout.BoostSpot: the x2 circle never spawns on the LEVEL UP banner, nor on the head / billboards when there is room",
	function()
		local seed = 7
		local function rng(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		for _, screen in screens do
			local scale = uiScale(screen.W, screen.H, screen.Touch)
			local slots = HudLayout.Compute(screen.W, screen.H, scale, screen.Touch)
			local size = math.max(64, Dumbbells.Boost.ButtonSize * scale)
			local b = banner(screen.W, screen.H, scale, screen.Touch)
			for _, scene in scenes(screen.W, screen.H) do
				local p = LevelUpLayout.Place(screen.W, screen.H, b, scene)
				local area = LevelUpLayout.Area(p.Rect, b.Rise, b.Overshoot)
				for _ = 1, 40 do
					-- mirror of Screens/Training/BoostButton: banner + head, else banner only (a crowded short phone)
					local rx, ry = rng(), rng()
					local all = table.clone(scene)
					table.insert(all, 1, area)
					local spot, found = HudLayout.BoostSpot(slots, screen.W, screen.H, size, rx, ry, all)
					if found then
						for _, rect in scene do
							T.ok(not HudLayout.Overlaps(spot, rect), screen.Name .. ": x2 clears the head / billboard")
						end
					else
						T.ok(screen.H < 400, screen.Name .. ": only a short phone runs out of room beside the head")
						spot, found = HudLayout.BoostSpot(slots, screen.W, screen.H, size, rx, ry, { area })
					end
					T.ok(found, screen.Name .. ": a free spot off the banner always exists")
					T.ok(not HudLayout.Overlaps(spot, area), screen.Name .. ": x2 clears the banner")
					T.ok(not HudLayout.Overlaps(spot, slots.Training), screen.Name .. ": x2 still clears STOP")
				end
			end
		end
	end
)
