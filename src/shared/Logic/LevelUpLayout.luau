--!strict
-- Pure maths of the LEVEL UP banner (Screens/Training/LevelUp, ):
-- * Merge: level-ups that come within Config/Dumbbells.LevelUp.MergeSeconds of the last one join ONE banner
-- "LEVEL UP x N" with the Throw Power gains summed.
-- * Place: where the banner goes so it never covers the trainer's head + name or an owner billboard (headshot,
-- name). It prefers the top centre at full size; else smaller and / or beside them.
-- * Area: the whole screen rect the banner uses (pop-in overshoot + the float up while it fades), so the x2
-- circle (Logic/HudLayout.BoostSpot) can keep out of it.
-- No `game`: Lune runs this file in tests/LevelUpLayout.spec.luau.
local HudLayout = require("./HudLayout")

local LevelUpLayout = {}

type Rect = HudLayout.Rect

LevelUpLayout.Unreadable = 0.2 -- a banner shrunk below this is not worth showing there

export type Burst = {
	Id: number, -- one id per banner: a merged level-up keeps it
	Count: number, -- level-ups merged into this banner
	Gain: number, -- Throw Power gained by all of them
	LastAt: number, -- clock of the last level-up in the burst
}

-- Adds one level-up (`gain` Throw Power, at clock `now`) to `current`. Within `window` seconds of the last one it
-- merges (same Id); otherwise a new burst starts with `nextId`. Never mutates `current`.
function LevelUpLayout.Merge(current: Burst?, gain: number, now: number, window: number, nextId: number): Burst
	if current and now >= current.LastAt and now - current.LastAt <= window then
		return { Id = current.Id, Count = current.Count + 1, Gain = current.Gain + gain, LastAt = now }
	end
	return { Id = nextId, Count = 1, Gain = gain, LastAt = now }
end

-- The banner's big line: `title` for one level-up, "LEVEL UP x N" for a merged burst.
function LevelUpLayout.Title(count: number, title: string, multiTitle: string): string
	if count <= 1 then
		return title
	end
	return multiTitle .. " x" .. math.floor(count)
end

export type Placement = {
	Rect: Rect, -- the banner frame at rest (scale 1 of the pop), screen px
	Shrink: number, -- 1 = full size; < 1 = shrunk so it clears the head
}

export type Banner = {
	Width: number, -- full-size banner, screen px
	Height: number,
	Top: number, -- preferred top edge, screen px
	Rise: number, -- px it floats up while it fades
	Overshoot: number, -- peak scale of the pop-in (grows down from the top edge: anchor at the top)
	Gutter: number, -- px kept from the screen edges and from the head area
	MinShrink: number, -- the size used when nothing clears the avoided rects at all
	Bottom: number?, -- the banner's whole life ends above this y when it can stay readable (room for the x2 row)
}

-- The screen rect the banner uses in its life at `rect`: the pop-in overshoot below, the float-up above.
function LevelUpLayout.Area(rect: Rect, rise: number, overshoot: number): Rect
	local grownW = rect.W * overshoot
	return {
		X = rect.X - (grownW - rect.W) / 2,
		Y = rect.Y - rise,
		W = grownW,
		H = rect.H * overshoot + rise,
	}
end

local function at(cx: number, top: number, banner: Banner, shrink: number): Rect
	local w, h = banner.Width * shrink, banner.Height * shrink
	return { X = cx - w / 2, Y = top, W = w, H = h }
end

-- Where the banner goes on a `width` x `height` screen. `avoid` = the screen rects it must never cover: the
-- trainer's head + overhead name and every owner billboard (headshot, name, $/s) on screen. The top edge stays at
-- Top and never under Bottom (when given); the first fit wins, biggest first: full size at the top centre, then shrinking in ShrinkStep steps, each
-- size tried at the centre, against both screen edges and beside every avoided rect. The whole life of the banner
-- (pop overshoot + float-up) is what must clear them. Nothing fits even at Unreadable: MinShrink at the top centre
-- (a camera zoomed right in; a readable banner beats a hidden one).
LevelUpLayout.ShrinkStep = 0.05
function LevelUpLayout.Place(width: number, _height: number, banner: Banner, avoid: { Rect }): Placement
	local g = banner.Gutter
	local cx = width / 2
	local top = math.max(banner.Top, g)
	local function clear(rect: Rect): boolean
		local area = LevelUpLayout.Area(rect, banner.Rise, banner.Overshoot)
		if area.X < 0 or area.X + area.W > width then
			return false
		end
		for _, other in avoid do
			local grown = { X = other.X - g, Y = other.Y - g, W = other.W + 2 * g, H = other.H + 2 * g }
			if HudLayout.Overlaps(area, grown) then
				return false
			end
		end
		return true
	end
	local biggest = 1
	if banner.Bottom then
		local fit = (banner.Bottom - top) / (banner.Height * banner.Overshoot)
		if fit >= LevelUpLayout.Unreadable then
			biggest = math.min(1, fit)
		end
	end
	local steps = math.floor((biggest - LevelUpLayout.Unreadable) / LevelUpLayout.ShrinkStep + 0.5)
	for step = 0, steps do
		local shrink = biggest - step * LevelUpLayout.ShrinkStep
		local grownHalf = banner.Width * shrink * banner.Overshoot / 2 -- half width of the area at its widest
		local centres = { cx, grownHalf, width - grownHalf }
		for _, other in avoid do
			table.insert(centres, other.X - g - grownHalf) -- left of it
			table.insert(centres, other.X + other.W + g + grownHalf) -- right of it
		end
		for _, centre in centres do
			local rect = at(centre, top, banner, shrink)
			if clear(rect) then
				return { Rect = rect, Shrink = shrink }
			end
		end
	end
	return { Rect = at(cx, top, banner, banner.MinShrink), Shrink = banner.MinShrink }
end

return LevelUpLayout
