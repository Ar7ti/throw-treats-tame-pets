--!strict
-- Flight text layout. Pure rectangles in
-- screen pixels (origin top-left of the screen) for every text the player sees from the release to the landing, and
-- the screen band the treat's path takes under the flight and landing cameras. tests/FlightLayout.spec.luau checks
-- that they never meet on 16:9, 16:10 and a 667x330 phone. Screens/Throw/ThrowHud and Controllers/Throw/_Flight
-- read their sizes from here, so the test and the screen cannot drift apart.
-- top centre the luck counter stack: "4.21X", LUCK, the zone banner, "123 m" (compact, above the treat)
-- bottom centre PERFECT! / GREAT! / SUPER PERFECT! (Spin + the start of the flight), the steer hint pill under it
-- world "+x2 LUCK" / "+$N" catch popups, lifted to the flight camera's height (= its horizon line, high
-- above the treat whatever the pickup's depth)
-- centre the treat: nothing of ours there
local Throw = require("../Config/Throw")
local Steer = require("../Config/Steer")

local FlightLayout = {}

export type Rect = { X: number, Y: number, W: number, H: number }

-- Reference (1080p) px of the ThrowHud flight stack, drawn x UiScale, centred on X, from the screen top (the throw HUD
-- ignores the top bar inset). Banner = the dark full-width strip behind the zone name.
FlightLayout.Ref = {
	Luck = { Top = 12, W = 300, H = 76 },
	LuckWord = { Top = 84, W = 140, H = 30 },
	Banner = { Top = 116, H = 56 },
	Zone = { W = 480, H = 42 }, -- inside the banner, centred
	Meters = { Top = 176, W = 200, H = 32 },
	-- PERFECT! / GREAT!: bottom centre, its bottom edge BandGap screen px above the steer hint row.
	Band = { W = 420, H = 60 },
	-- SUPER PERFECT! (Config/Throw.Super): the same bottom-centre spot as the band word, wider and taller.
	Super = { W = 640, H = 76 },
}
FlightLayout.BandGap = 4 -- screen px between the band word and the steer hint row

-- Camera numbers the flight shot uses (Controllers/Throw/ThrowController, unchanged by this file): Roblox's default
-- vertical field of view, the look-ahead of the follow shot and the landing shot. Mirrored here for the test only.
FlightLayout.Camera = {
	FieldOfView = 70,
	LookAhead = 10, -- lookAt(p + forward * 10)
	Landing = { Back = 16, BackPerSecond = 2, Up = 6, Ahead = 6, FocusUp = 2, TreatUp = 0.8 },
}
-- Half-size of the treat on screen (2.4-stud brick dressed with the food model + its outline; 1.6 on the snow).
FlightLayout.TreatRadius = 2
FlightLayout.GroundRadius = 1.2
-- The catch popup billboard (Controllers/Throw/_Flight.resolve).
FlightLayout.Popup = { W = 150, H = 30 }

-- Screen px from the bottom edge to the top of the steer hint row (the hint pill sits on the bottom edge, between
-- the two touch steer buttons).
function FlightLayout.HintRowHeight(): number
	return Steer.Buttons.Margin + Steer.Hint.Height
end

-- The steer hint pill: bottom centre, between the steer buttons (touch) or the same width without them.
function FlightLayout.Hint(width: number, height: number): Rect
	local look = Steer.Hint
	local w = math.min(look.MaxWidth, width - 2 * (Steer.Buttons.Size + Steer.Buttons.Margin + look.Gap))
	return { X = (width - w) / 2, Y = height - Steer.Buttons.Margin - look.Height, W = w, H = look.Height }
end

-- The ThrowHud text rects at this screen size and UiScale.
function FlightLayout.Texts(width: number, height: number, scale: number): { [string]: Rect }
	local ref = FlightLayout.Ref
	local function centred(top: number, w: number, h: number): Rect
		return { X = width / 2 - w * scale / 2, Y = top * scale, W = w * scale, H = h * scale }
	end
	local banner = ref.Banner
	local bandBottom = height - FlightLayout.HintRowHeight() - FlightLayout.BandGap
	local band = ref.Band
	local super = ref.Super
	return {
		Luck = centred(ref.Luck.Top, ref.Luck.W, ref.Luck.H),
		LuckWord = centred(ref.LuckWord.Top, ref.LuckWord.W, ref.LuckWord.H),
		Banner = { X = 0, Y = banner.Top * scale, W = width, H = banner.H * scale },
		Zone = centred(banner.Top + (banner.H - ref.Zone.H) / 2, ref.Zone.W, ref.Zone.H),
		Meters = centred(ref.Meters.Top, ref.Meters.W, ref.Meters.H),
		Band = {
			X = width / 2 - band.W * scale / 2,
			Y = bandBottom - band.H * scale,
			W = band.W * scale,
			H = band.H * scale,
		},
		Super = {
			X = width / 2 - super.W * scale / 2,
			Y = bandBottom - super.H * scale,
			W = super.W * scale,
			H = super.H * scale,
		},
	}
end

-- Projects a point seen by a camera that sits `back` studs behind and `up` studs above a reference point and looks at
-- `ahead` studs in front of it (the shots ThrowController drives). The point is `drop` studs below the reference and
-- `lateral` studs to the side. Returns screen x, y and the px per stud at that depth.
local function project(
	width: number,
	height: number,
	back: number,
	up: number,
	ahead: number,
	drop: number,
	lateral: number
): (number, number, number)
	local focal = height / 2 / math.tan(math.rad(FlightLayout.Camera.FieldOfView / 2))
	local pitch = math.atan2(up, back + ahead)
	local depth = back * math.cos(pitch) + (up + drop) * math.sin(pitch)
	local rise = back * math.sin(pitch) - (up + drop) * math.cos(pitch)
	local perStud = focal / depth
	return width / 2 + lateral * perStud, height / 2 - rise * perStud, perStud
end

local function union(a: Rect, b: Rect): Rect
	local x0, y0 = math.min(a.X, b.X), math.min(a.Y, b.Y)
	local x1, y1 = math.max(a.X + a.W, b.X + b.W), math.max(a.Y + a.H, b.Y + b.H)
	return { X = x0, Y = y0, W = x1 - x0, H = y1 - y0 }
end

-- Rect around a screen point (cx, cy) of radius r, also rolled by +-roll degrees about the screen centre.
local function rolled(width: number, height: number, cx: number, cy: number, r: number, roll: number): Rect
	local dx, dy = cx - width / 2, cy - height / 2
	local box: Rect? = nil
	for _, sign in { -1, 1 } do
		local a = math.rad(roll * sign)
		local x = width / 2 + dx * math.cos(a) - dy * math.sin(a)
		local y = height / 2 + dx * math.sin(a) + dy * math.cos(a)
		local one = { X = x - r, Y = y - r, W = 2 * r, H = 2 * r }
		box = if box then union(box, one) else one
	end
	return box :: Rect
end

-- The screen band the treat covers from the moment the follow camera has it (0.35 s after the release) to the end
-- of the landing shot: the follow shot with the full steer offset either side (the camera follows CameraFollow of
-- it) and the camera roll, plus the landing shot from its start to the reveal.
function FlightLayout.TreatPath(width: number, height: number): Rect
	local cut = (Throw :: any).Cutscene
	local cam = FlightLayout.Camera
	local lateral = Steer.MaxOffset * (1 - Steer.CameraFollow)
	local band: Rect? = nil
	for _, side in { -1, 1 } do
		local x, y, perStud = project(width, height, cut.FollowBack, cut.FollowUp, cam.LookAhead, 0, side * lateral)
		local one = rolled(width, height, x, y, FlightLayout.TreatRadius * perStud, Steer.CameraRollDegrees)
		band = if band then union(band, one) else one
	end
	local land = cam.Landing
	for _, t in { 0, cut.LandPause } do
		local back = land.Back - land.BackPerSecond * t
		local x, y, perStud = project(width, height, back, land.Up, land.Ahead, land.FocusUp - land.TreatUp, 0)
		band = union(band :: Rect, rolled(width, height, x, y, FlightLayout.GroundRadius * perStud, 0))
	end
	return band :: Rect
end

-- The catch popup billboard: lifted FollowUp studs above the pickup, i.e. to the flight camera's height, it projects
-- onto the camera's horizon line whatever the pickup's depth, then rises RisePixels while it fades.
function FlightLayout.PopupLift(): number
	return (Throw :: any).Cutscene.FollowUp
end

function FlightLayout.CatchPopup(width: number, height: number): Rect
	local cut = (Throw :: any).Cutscene
	local _, y = project(width, height, cut.FollowBack, cut.FollowUp, FlightLayout.Camera.LookAhead, -cut.FollowUp, 0)
	local popup = FlightLayout.Popup
	local rise = Steer.Popup.RisePixels
	return { X = 0, Y = y - popup.H / 2 - rise, W = width, H = popup.H + rise }
end

function FlightLayout.Overlaps(a: Rect, b: Rect): boolean
	return a.X < b.X + b.W and b.X < a.X + a.W and a.Y < b.Y + b.H and b.Y < a.Y + a.H
end

return FlightLayout
