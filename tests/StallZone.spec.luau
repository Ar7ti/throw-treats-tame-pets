--!strict
-- Logic/StallZone: every walk-in zone is a vertical cylinder ("touch the cylinder and
-- you can buy, don't touch it and you can't"); the Food Shop opens on EVERY entry, also when the entry happened while
-- the HUD could not show it, and after a respawn.
local T = require("./T")
local StallZone = require("../src/shared/Logic/StallZone")
local Treats = require("../src/shared/Config/Treats")
local WalkIn = require("../src/shared/Config/WalkIn")

local WINDOW = Treats.Stall.Window
local RULES = WalkIn.Rules
local FOOD = WalkIn.Zones.Food
-- the owner's Food Shop: axis at (72.25, -27.75), pad bottom at Y 2.475 (ZonePad lying on its side, 12 x 8.25 x 8.25)
local CYL: StallZone.Cylinder = { X = 72.25, Z = -27.75, Base = 2.475, Radius = FOOD.Radius, Height = FOOD.Height }

-- an R15 body box: `w` wide (X), `d` deep (Z), feet at `feet`, `tall` studs high, centred at (x, z)
local function body(x: number, z: number, feet: number, tall: number?, w: number?, d: number?): StallZone.Box
	local hw, hd = (w or 2) / 2, (d or 1) / 2
	return {
		MinX = x - hw,
		MaxX = x + hw,
		MinY = feet,
		MaxY = feet + (tall or 5),
		MinZ = z - hd,
		MaxZ = z + hd,
	}
end
local FLOOR = CYL.Base + 0.05 -- standing on the pad

local function inside(box: StallZone.Box, margin: number?): boolean
	return StallZone.Inside(CYL, box, margin or 0, RULES.Below)
end

T.test("StallZone.Inside: the radius edge counts the body footprint, not the root", function()
	T.ok(inside(body(CYL.X, CYL.Z, FLOOR)), "standing in the middle")
	local r = CYL.Radius
	-- the body is 2 wide: its near side reaches the line while its centre is r + 1 away
	T.ok(inside(body(CYL.X + r + 0.99, CYL.Z, FLOOR)), "body edge just inside the radius (centre outside it)")
	T.ok(not inside(body(CYL.X + r + 1.01, CYL.Z, FLOOR)), "body edge just outside the radius")
	T.ok(inside(body(CYL.X, CYL.Z - r - 0.49, FLOOR)), "from the other side (body 1 deep)")
	T.ok(not inside(body(CYL.X, CYL.Z - r - 0.51, FLOOR)), "just out on that side")
	-- a corner: the closest point of the box, not its centre or its axis-aligned distance
	local diag = r / math.sqrt(2)
	T.ok(
		inside(body(CYL.X + diag + 1 - 0.05, CYL.Z + diag + 0.5 - 0.05, FLOOR)),
		"box corner just inside on the diagonal"
	)
	T.ok(not inside(body(CYL.X + diag + 1 + 0.1, CYL.Z + diag + 0.5 + 0.1, FLOOR)), "box corner just outside")
	-- the stay margin keeps an open window through a step exactly on the line, no further
	local out = body(CYL.X + r + 1 + RULES.StayMargin / 2, CYL.Z, FLOOR)
	T.ok(not inside(out) and inside(out, RULES.StayMargin), "half the stay margin past the line: stays open")
	T.ok(not inside(body(CYL.X + r + 1 + RULES.StayMargin + 0.05, CYL.Z, FLOOR), RULES.StayMargin), "past it: closes")
	T.ok(RULES.StayMargin < RULES.ServerMargin, "the server allows more than the window ever stays open")
end)

T.test("StallZone.Inside: jumping, a tall avatar, the rim, the roof and under the map", function()
	T.ok(inside(body(CYL.X, CYL.Z, FLOOR + 7.5)), "the top of a default jump (feet 7.5 studs up)")
	T.ok(FOOD.Height >= 7.5 + 1, "the cylinder is taller than a jump")
	T.ok(inside(body(CYL.X, CYL.Z, FLOOR, 9)), "a tall avatar (9 studs)")
	T.ok(inside(body(CYL.X + 0.3, CYL.Z, FLOOR, 2.5, 1, 1)), "a tiny avatar")
	-- the owner's ActivationCircle rim: standing with one foot on it
	T.ok(inside(body(CYL.X - CYL.Radius - 0.6, CYL.Z, FLOOR + 0.05)), "standing on the pad rim, half outside")
	T.ok(inside(body(CYL.X, CYL.Z, CYL.Base - RULES.Below + 0.5 - 5)), "a pad sunk into the floor (head above it)")
	T.ok(not inside(body(CYL.X, CYL.Z, CYL.Base + FOOD.Height + 0.5)), "standing on something above the cylinder")
	T.ok(not inside(body(CYL.X, CYL.Z, CYL.Base - RULES.Below - 6)), "far under the pad")
	T.ok(not inside(body(CYL.X + 30, CYL.Z, FLOOR)), "across the street")
end)

T.test("StallZone.Sane: the server refuses a body box stretched by a flung or detached limb", function()
	local m, maxBox, slack = RULES.ServerMargin, RULES.MaxBoxStuds, RULES.RootSlack
	local function sane(box: StallZone.Box, rx: number, rz: number): boolean
		return StallZone.Sane(CYL, box, rx, rz, m, maxBox, slack)
	end
	local near = body(CYL.X + 1, CYL.Z, FLOOR)
	T.ok(sane(near, CYL.X + 1, CYL.Z), "a normal body by the axis")
	T.ok(sane(body(CYL.X, CYL.Z, FLOOR, 9), CYL.X, CYL.Z), "a tall avatar (9 studs) is believed")
	T.ok(sane(body(CYL.X - CYL.Radius - 1, CYL.Z, FLOOR), CYL.X - CYL.Radius - 1, CYL.Z), "on the rim")
	-- the root 30 studs away, one arm "reaching" back into the cylinder: the box spans 30 studs
	local far = CYL.X + 30
	local stretched = StallZone.Grow(body(far, CYL.Z, FLOOR), CYL.X + 1, FLOOR + 2, CYL.Z, 0.5, 0.5, 0.5)
	T.ok(inside(stretched, m), "the stretched box alone would pass Inside")
	T.ok(not sane(stretched, far, CYL.Z), "but it is refused (wider than MaxBoxStuds)")
	-- a small box that sits in the cylinder while the root is far away (a detached body part box)
	T.ok(not sane(body(CYL.X, CYL.Z, FLOOR), CYL.X + CYL.Radius + m + slack + 0.5, CYL.Z), "root too far from the axis")
	T.ok(sane(body(CYL.X, CYL.Z, FLOOR), CYL.X + CYL.Radius + m + slack - 0.5, CYL.Z), "root just within the slack")
	T.ok(not sane(body(CYL.X, CYL.Z, FLOOR, maxBox + 1), CYL.X, CYL.Z), "taller than MaxBoxStuds")
	T.ok(maxBox >= 9 + 1, "a tall avatar fits under the cap")
end)

T.test("StallZone.Grow / Extent: the world box of turned body parts", function()
	local hx, hy, hz = StallZone.Extent(
		{ X = 1, Y = 0, Z = 0 },
		{ X = 0, Y = 1, Z = 0 },
		{ X = 0, Y = 0, Z = -1 },
		{ X = 2, Y = 4, Z = 1 }
	)
	T.ok(hx == 1 and hy == 2 and hz == 0.5, "an upright part")
	local c = math.sqrt(0.5)
	hx, hy, hz = StallZone.Extent({ X = c, Y = 0, Z = -c }, { X = 0, Y = 1, Z = 0 }, { X = -c, Y = 0, Z = -c }, {
		X = 2,
		Y = 4,
		Z = 2,
	})
	T.ok(math.abs(hx - 2 * c) < 1e-6 and hy == 2 and math.abs(hz - hx) < 1e-6, "turned 45 degrees")
	-- a part lying on its side (the owner's ZonePad: Cylinder 12 x 8.25 x 8.25 turned 90 degrees about Z)
	hx, hy, hz = StallZone.Extent({ X = 0, Y = 1, Z = 0 }, { X = -1, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = -1 }, {
		X = 12,
		Y = 8.25,
		Z = 8.25,
	})
	T.ok(hy == 6 and hx == 4.125, "a lying cylinder part: its X is the height")
	local box = StallZone.Grow(nil, 0, 3, 0, 1, 1, 0.5)
	box = StallZone.Grow(box, 0.5, 5, 0, 0.5, 0.5, 0.5)
	T.ok(box.MinY == 2 and box.MaxY == 5.5 and box.MaxX == 1 and box.MinZ == -0.5, "parts add up")
end)

T.test("StallZone.Step: opens on every entry, closes on leaving, X keeps it closed until the next entry", function()
	local s = StallZone.new()
	local current: string? = nil
	local function step(inside: boolean, canShow: boolean?): string?
		local action = StallZone.Step(s, inside, canShow ~= false, current, WINDOW)
		if action == "Open" then
			current = WINDOW
		elseif action == "Close" then
			current = nil
		end
		return action
	end
	T.eq(step(false), nil, "outside: nothing")
	for round = 1, 3 do
		T.eq(step(true), "Open", `entry {round} opens`)
		T.eq(step(true), nil, "staying: no reopen spam")
		T.eq(step(false), "Close", `leaving {round} closes`)
	end
	T.eq(step(true), "Open", "entry")
	current = nil -- the player pressed X
	T.eq(step(true), nil, "X keeps it closed while inside")
	T.eq(step(false), nil, "leaving after X: nothing to close")
	T.eq(step(true), "Open", "coming back opens it again")
	current = "Animals" -- the player opened another window in the zone
	T.eq(step(false), nil, "leaving never closes someone else's window")
end)

T.test("StallZone.Step: an entry while the HUD cannot show it waits; a respawn starts fresh", function()
	local s = StallZone.new()
	local current: string? = nil
	T.eq(StallZone.Step(s, true, false, current, WINDOW), nil, "entered during the throw cutscene: not yet")
	T.eq(StallZone.Step(s, true, false, current, WINDOW), nil, "still hidden")
	T.eq(StallZone.Step(s, true, true, current, WINDOW), "Open", "opens as soon as it can be seen")
	current = WINDOW
	T.eq(StallZone.Step(s, true, true, current, WINDOW), nil, "once")

	-- died inside the zone while the window was open; the new character spawns elsewhere and walks back
	T.eq(StallZone.Reset(s, current, WINDOW), "Close", "a respawn closes the open window")
	current = nil
	T.eq(StallZone.Step(s, false, true, current, WINDOW), nil, "respawned away")
	T.eq(StallZone.Step(s, true, true, current, WINDOW), "Open", "walking back in after a respawn opens it")

	-- respawned INSIDE the zone (spawn on the stall): it still opens
	T.eq(StallZone.Reset(s, current, WINDOW), nil, "nothing to close when we were outside")
	current = nil
	T.eq(StallZone.Step(s, true, true, current, WINDOW), "Open", "a fresh character inside the zone gets it")

	-- entered and left again while hidden: nothing pops up later
	local t = StallZone.new()
	T.eq(StallZone.Step(t, true, false, nil, WINDOW), nil, "in while hidden")
	T.eq(StallZone.Step(t, false, true, nil, WINDOW), nil, "left before it could be shown")
	T.eq(StallZone.Step(t, false, true, nil, WINDOW), nil, "no late open outside")
end)

T.test("WalkIn.Look: a wall that fades going up and a thin floor ring, bounded", function()
	local look = WalkIn.Look
	T.ok(look.Bands >= 4 and look.Bands <= 16, "a few bands, bounded instances per zone")
	T.ok(look.WallBottomTransparency < look.WallTopTransparency, "it fades towards the top (no hard lid)")
	T.ok(look.WallTopTransparency >= 0.9, "nearly gone at the top")
	for name, zone in WalkIn.Zones do
		T.ok(look.RingWidth <= zone.Radius / 4, `{name}: the floor ring is thin (the owner's circle stays visible)`)
		T.ok(look.WallThickness < zone.Radius, `{name}: the wall is a hollow tube`)
	end
	T.ok(look.WallActiveBoost > 0, "brighter while inside")
end)
