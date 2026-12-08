--!strict
-- Logic/PetTags: tag texts, sizes for tiny and giant pets, popup amount = rate x period, staggered
-- popup clock, bounded pool and the popup curve (scale in, rise, fade out at the top).
local T = require("./T")
local Logic = require("../src/shared/Logic/PetTags")
local Config = require("../src/shared/Config/PetTags")
local Pets = require("../src/shared/Config/Pets")
local Rarities = require("../src/shared/Config/Rarities")
local PetEconomy = require("../src/shared/Logic/PetEconomy")

T.test("PetTags.Lines: rarity in its colour, mutation in the name, $/s from the given rate", function()
	local fox = Logic.Lines("FrostFox", "None", 25)
	T.eq(fox.Rarity, "Epic", "rarity")
	T.eq(fox.RarityColor, Rarities.ById.Epic.Color, "rarity colour")
	T.eq(fox.Name, "Frost Fox", "no mutation prefix")
	T.eq(fox.Rate, "$25/s", "rate")
	local golden = Logic.Lines("FrostFox", "Golden", 9500)
	T.eq(golden.Name, "Golden Frost Fox", "mutation in the name")
	T.eq(golden.Rate, "$9.5K/s", "short money")
	T.eq(Logic.Lines("FrostFox", "None", nil).Rate, "", "unknown rate: empty line, never a guess")
	T.eq(Logic.Lines("FrostFox", "None", 0 / 0).Rate, "", "NaN rate")
	T.eq(Logic.Lines("NoSuchPet", "None", 1).Name, "NoSuchPet", "unknown id does not error")
end)

T.test("PetTags.Lines rate equals the server's PetEconomy rate for a mutated pet", function()
	local rate = PetEconomy.PetRate("ScarfPenguin", "Golden")
	T.eq(rate, 27, "18 x 1.5")
	T.eq(Logic.Lines("ScarfPenguin", "Golden", rate).Rate, "$27/s", "tag text")
end)

T.test(
	"PetTags sizes: tiny pets get the minimum, giants a bigger tag that stays above them and is seen from far",
	function()
		local tag = Config.Tag
		local mouse = 8 * Pets.ById.SnowMouse.Size * Pets.ShownScale
		T.eq(Logic.TagHeight(mouse), tag.MinStuds, "mouse: minimum tag")
		T.ok(Logic.TagOffset(mouse) > mouse, "tag above the mouse")
		local whale = 8 * Pets.ById.AuroraWhale.Size * Pets.ShownScale
		T.eq(Logic.TagHeight(whale), tag.MaxStuds, "whale: capped tag")
		T.eq(Logic.TagOffset(whale), tag.TallTagStuds, "giant tag pulled down to its chest, where the camera looks")
		T.ok(Logic.TagInsidePet(whale), "giant tag sits in the body: drawn on top")
		T.ok(not Logic.TagInsidePet(mouse), "mouse tag above its head")
		T.ok(Logic.MaxDistance(whale) > Logic.TagOffset(whale), "whale tag visible from its feet")
		T.ok(Logic.MaxDistance(4, true) < Logic.MaxDistance(4), "other players' tags: tighter range")
		T.eq(Logic.MaxDistance(0), tag.MaxDistanceStuds, "base max distance")
		local shark = 8 * Pets.ById.GlacierShark.Size * Pets.ShownScale
		T.ok(
			Logic.TagHeight(shark) > Logic.TagHeight(mouse) and Logic.TagHeight(shark) < tag.MaxStuds,
			"a big pet scales between"
		)
		T.ok(Logic.SpawnHeight(whale) <= Config.Popups.MaxSpawnStuds, "giant popups spawn low enough to see")
		T.eq(Logic.SpawnHeight(10), 10 * Config.Popups.MiddleOfPet, "popup from the pet's middle")
		T.eq(Logic.RiseStuds(mouse), Config.Popups.RiseStuds, "normal pet rises RiseStuds")
		T.ok(Logic.RiseStuds(whale) <= Config.Popups.MaxRiseStuds, "giant rise capped")
	end
)

T.test("PetTags.Amount: the pet's earnings for the popup period, nothing for tiny / bad rates", function()
	T.eq(Logic.Amount(9500, 2), 19000, "rate x seconds")
	T.eq(Logic.Amount(1.5, 2), 3, "x1.5 pet")
	T.eq(Logic.Amount(0.2, 2), 0, "below MinAmount")
	T.eq(Logic.Amount(0, 2), 0, "zero")
	T.eq(Logic.Amount(nil, 2), 0, "no rate")
	T.eq(Logic.Amount(0 / 0, 2), 0, "NaN")
	T.eq(Logic.Amount(-5, 2), 0, "negative")
	T.eq(Logic.AmountText(19000), "+$19K", "text")
	-- Over a minute, a pet's popups sum to what the server paid it (EverySeconds divides 60).
	local every = Config.Popups.EverySeconds
	local paid = 0
	for _ = 1, 60 / every do
		paid += Logic.Amount(25, every)
	end
	T.eq(paid, 25 * 60, "popups add up to rate x time")
end)

T.test("PetTags clock: one popup per period per pet, pets of one plot spread out", function()
	local every = 2
	local phases = {}
	for slot = 1, 8 do
		local phase = Logic.Phase(slot, every)
		T.ok(phase >= 0 and phase < every, "phase inside the period")
		for _, seen in phases do
			T.ok(math.abs(seen - phase) > 0.05, "slots spread apart")
		end
		table.insert(phases, phase)
	end
	local phase = Logic.Phase(3, every)
	local now = 100.3
	local nextAt = Logic.NextAt(now, every, phase)
	T.ok(nextAt > now and nextAt <= now + every, "next popup within one period")
	T.ok(math.abs((nextAt - phase) / every - math.floor((nextAt - phase) / every + 0.5)) < 1e-9, "on the pet's beat")
	T.ok(math.abs(Logic.NextAt(nextAt, every, phase) - (nextAt + every)) < 1e-9, "exactly at a beat: the next one")
	-- A long hitch never queues a burst: the next time is still one period ahead.
	T.ok(Logic.NextAt(now + 60, every, phase) <= now + 60 + every, "no backlog after a hitch")
end)

T.test("PetTags.Admit: bounded per pet and in total", function()
	local p = Config.Popups
	T.ok(Logic.Admit(0, 0), "empty pool")
	T.ok(not Logic.Admit(p.MaxPerPet, 0), "per-pet cap")
	T.ok(not Logic.Admit(0, p.MaxTotal), "total cap")
	T.ok(Logic.Admit(p.MaxPerPet - 1, p.MaxTotal - 1), "just under both caps")
	T.ok(p.Others.MaxTotal <= p.MaxTotal and p.Others.EverySeconds >= p.EverySeconds, "others are lighter")
	-- Two popups of one pet never overlap more than MaxPerPet: life vs period.
	T.ok(math.ceil(p.LifeSeconds / p.EverySeconds) <= p.MaxPerPet, "a pet's popups fit its cap")
end)

T.test("PetTags.Popup: scales in, rises, then fades to transparent at the top", function()
	local p = Config.Popups
	local start = Logic.Popup(0)
	T.eq(start.scale, p.ScaleFrom, "starts small")
	T.eq(start.rise, 0, "starts at the middle")
	T.eq(start.transparency, 0, "opaque")
	local peak = Logic.Popup(p.ScaleInSeconds)
	T.ok(math.abs(peak.scale - p.ScalePeak) < 1e-9, "peak")
	local mid = Logic.Popup(p.LifeSeconds * p.FadeFrom * 0.9)
	T.eq(mid.transparency, 0, "still opaque before FadeFrom")
	T.ok(mid.rise > 0.5, "most of the rise early (ease out)")
	local last = Logic.Popup(p.LifeSeconds * 0.999)
	T.ok(last.transparency > 0.95, "nearly transparent at the top")
	T.ok(last.scale < 1, "shrinks while fading")
	T.ok(not last.done, "not done yet")
	local done = Logic.Popup(p.LifeSeconds)
	T.ok(done.done and done.transparency == 1 and done.rise == 1, "done at the top, invisible")
	local prev = -1
	for i = 0, 20 do
		local look = Logic.Popup(p.LifeSeconds * i / 20)
		T.ok(look.rise >= prev, "rise never goes down")
		prev = look.rise
	end
end)

T.test("PetTags.TagPixels: stud size seen from the camera, clamped in px, hidden right next to the camera", function()
	local tag = Config.Tag
	local phone, desktop, fov = 310, 900, 70
	T.eq(Logic.TagPixels(4, tag.HideWithinStuds - 0.1, phone, fov), 0, "too close to the camera: hidden")
	local near = Logic.TagPixels(40, 10, phone, fov)
	T.ok(near <= tag.MaxViewportShare * phone + 1e-9, "a giant tag up close never passes the phone cap: " .. near)
	T.ok(near <= 0.25 * phone, "under a quarter of the phone screen")
	T.eq(Logic.TagPixels(40, 10, desktop, fov), tag.MaxPixels, "desktop cap")
	T.eq(Logic.TagPixels(4, 500, phone, fov), tag.MinPixels, "far: never smaller than MinPixels")
	local mid = Logic.TagPixels(tag.MinStuds, 30, desktop, fov)
	T.ok(mid > tag.MinPixels and mid < tag.MaxPixels, "plot distance on desktop: real perspective size " .. mid)
	T.ok(Logic.TagPixels(4, 20, desktop, fov) > Logic.TagPixels(4, 40, desktop, fov), "nearer is bigger")
	-- Two neighbouring tags at plot distance on a phone fit inside the screen height several times over.
	T.ok(Logic.TagPixels(tag.MaxStuds, 25, phone, fov) * 4 < phone, "4 stacked tags still fit a 310 px phone")
end)

T.test("PetTags.RichText: one label, three coloured lines, px sizes, escaped, no empty rate line", function()
	local lines = Logic.Lines("FrostFox", "Golden", 9500)
	local text = Logic.RichText(lines, 14)
	T.ok(string.find(text, "Epic", 1, true) ~= nil, "rarity")
	T.ok(string.find(text, "Golden Frost Fox", 1, true) ~= nil, "name")
	T.ok(string.find(text, "$9.5K/s", 1, true) ~= nil, "rate")
	T.ok(string.find(text, Config.Tag.RateColor, 1, true) ~= nil, "rate colour")
	local _, newlines = string.gsub(text, "\n", "")
	T.eq(newlines, 2, "three lines")
	T.ok(string.find(text, 'size="14"', 1, true) ~= nil, "name line px")
	local _, noRate = string.gsub(Logic.RichText(Logic.Lines("FrostFox", "None", nil), 14), "\n", "")
	T.eq(noRate, 1, "unknown rate: two lines")
	local odd = Logic.RichText({ Rarity = "<b>", RarityColor = "#FFFFFF", Name = "A&B", Rate = "" }, 10)
	T.ok(string.find(odd, "&lt;b&gt;", 1, true) ~= nil and string.find(odd, "A&amp;B", 1, true) ~= nil, "escaped")
	local s = Config.Tag.LineScale
	T.ok(math.abs(Logic.LinePixels(65) * (s.Rarity + s.Name + s.Rate) - 65) < 1e-9, "line px add up to the tag")
end)

T.test("PetTags.PopupPixels: big earners pop bigger, phones and far pets smaller, always in range", function()
	local p = Config.Popups
	local small = Logic.PopupPixels(8, p.RefViewportPixels, 10)
	local big = Logic.PopupPixels(576000, p.RefViewportPixels, 10)
	local giant = Logic.PopupPixels(2.4e9, p.RefViewportPixels, 10)
	T.ok(big > small * 1.8 and giant > big, "+$8 < +$576K < +$2.4B: " .. small .. " " .. big .. " " .. giant)
	T.eq(Logic.PopupPixels(1e15, p.RefViewportPixels, 10), p.MaxPixels, "capped at MaxPixels")
	T.eq(Logic.PopupPixels(0.5, p.RefViewportPixels, 10), p.MinPixels, "floor at MinPixels")
	T.ok(Logic.PopupPixels(576000, 310, 10) < big, "phone smaller")
	T.ok(Logic.PopupPixels(576000, 310, 10) >= big * p.MinViewportFactor - 1e-9, "phone not below its factor")
	T.ok(Logic.PopupPixels(576000, p.RefViewportPixels, 200) < big, "far pet smaller")
	T.ok(
		p.FadeFrom >= 0.7 and p.StrokeThickness >= 4 and p.AlwaysOnTop,
		"opaque most of its life, thick outline, on top"
	)
end)

T.test("PetTags.Declutter: the nearer tag wins an overlap, apart tags all stay, work is bounded", function()
	local keep = Logic.Declutter({
		{ x = 100, y = 100, w = 120, h = 50 }, -- nearest
		{ x = 110, y = 105, w = 120, h = 50 }, -- almost on top of it: hidden
		{ x = 300, y = 100, w = 120, h = 50 }, -- apart: kept
		{ x = 100, y = 160, w = 120, h = 50 }, -- just below the first (touching): kept
		{ x = 160, y = 110, w = 120, h = 50 }, -- half over the first: hidden (> OverlapHide)
	})
	T.eq(keep[1], true, "nearest kept")
	T.eq(keep[2], false, "covered: hidden")
	T.eq(keep[3], true, "apart: kept")
	T.eq(keep[4], true, "stacked without overlap: kept")
	T.eq(keep[5], false, "half covered: hidden")
	local many = {}
	for i = 1, Config.Tag.DeclutterMax + 10 do
		many[i] = { x = 10, y = 10, w = 50, h = 20 }
	end
	local out = Logic.Declutter(many)
	T.eq(out[1], true, "first of a pile kept")
	T.eq(out[2], false, "the pile hides")
	T.eq(out[Config.Tag.DeclutterMax + 5], true, "past DeclutterMax not compared (kept, bounded work)")
	T.eq(#Logic.Declutter({}), 0, "empty")
end)

T.test("PetTags (#150 release fix): touch declutter hides any overlap, tags keep clear of the HUD", function()
	local a = { x = 100, y = 100, w = 80, h = 40 }
	local b = { x = 170, y = 100, w = 80, h = 40 } -- 10 px of 80 overlap: under the desktop share, any on touch
	local desk = Logic.Declutter({ a, b })
	T.ok(desk[1] and desk[2], "desktop: a small overlap keeps both")
	local touch = Logic.Declutter({ a, b }, Config.Tag.OverlapHideTouch)
	T.ok(touch[1] and not touch[2], "touch: the farther one hides")
	local HudLayout = require("../src/shared/Logic/HudLayout")
	for _, screen in { { 667, 330, true }, { 1280, 720, false }, { 932, 430, true } } do
		local w, h, isTouch = screen[1], screen[2], screen[3]
		local slots = HudLayout.Compute(w, h, HudLayout.Scale(w, h, isTouch), isTouch)
		local rects = Logic.HudRects(slots :: any, w, 58)
		T.ok(#rects >= 5, `{w}x{h}: HUD rects ({#rects})`)
		local stats = slots.Stats
		T.ok(
			Logic.UnderHud({ x = stats.X + stats.W / 2, y = stats.Y + 5, w = 60, h = 30 }, rects),
			`{w}x{h}: over the stats`
		)
		T.ok(Logic.UnderHud({ x = w / 2, y = 20, w = 60, h = 30 }, rects), `{w}x{h}: under the top bar`)
		T.ok(not Logic.UnderHud({ x = w * 0.66, y = h * 0.4, w = 60, h = 30 }, rects), `{w}x{h}: the middle is free`)
	end
	T.ok(Config.Tag.MinPixels >= 46, "tags are at least 46 px, the name line readable on a phone")
end)
