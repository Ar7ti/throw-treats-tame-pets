-- North Pole Lab (zone 17): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.NorthPoleLab from the kit in
-- ServerStorage.MapKit.NorthPoleLab (built first by the kit scripts in this folder, see build.sh). Idempotent: clears and
-- refills only Props / Gate / Ground. The template left this zone with no walls and a floor only 56 studs wide: the
-- lane walls (WallSegments, the same 30 / 105-stud inner / outer blocks as zones 14-16, three studs lower like the
-- floor) and the front step (Wall) are created ONLY when missing, never rebuilt or moved; the 12-stud gap between the
-- floor edge and the walls becomes the steel service walkways (Ground). FloorSegments are never touched, the biome
-- folder never deleted.
-- Moving parts (client, Controllers/Biomes/StormMotion, near the camera only, never under ReducedMotion): StormSpin (the
-- radar dish, the drone rings, the gate radars), StormSwing (snow cannons sweeping their spray), StormTrack (the cable
-- car gondolas), StormBob (the gate's scanner bar, weather balloons, the frozen mammoths floating in their tanks),
-- StormLightning (green arcs crackling round the aurora generator), StormBlink (guide lights, beacons, lamps).
-- Run in Studio Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/biomes/NorthPoleLab/Build.luau
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "NorthPoleLab"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(
	kit and kit:FindFirstChild("Snowcat") and kit:FindFirstChild("Hero_AuroraCoil") and kit:FindFirstChild("Gondola"),
	"build the kit first (build.sh)"
)

local C = L.C
local P = {
	white = C(240, 244, 248),
	snow = C(236, 242, 248),
	panel = C(214, 222, 230),
	steel = C(168, 180, 192),
	wallInner = C(150, 162, 176),
	wallOuter = C(206, 214, 224),
	darksteel = C(84, 96, 110),
	black = C(36, 40, 48),
	green = C(52, 178, 104),
	yellow = C(250, 200, 40),
	glass = C(176, 226, 230),
	neon = C(48, 255, 110),
	aurora = C(120, 255, 200),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1717)
local biome = workspace.Biomes[BIOME]
biome:SetAttribute("BuiltParts", nil) -- stamped again when this build is done (build.sh waits for it)
biome:SetAttribute("BuildReport", nil)
biome:SetAttribute(
	"Theme",
	"A futuristic polar research base on a bright day (Halley VI pods on legs, snow cannons, a radar dish, a Tesla-coil aurora generator)"
)

-- ---------- walls + front step, only when the template left them out ----------
local floorTop, frontZ, endZ = -1e9, -1e9, 1e9
for _, p in ipairs(biome.FloorSegments:GetChildren()) do
	if p:IsA("BasePart") and p.Name ~= "CrossLine" and p.Name ~= "BorderLine" then
		floorTop = math.max(floorTop, p.Position.Y + p.Size.Y / 2)
		frontZ = math.max(frontZ, p.Position.Z + p.Size.Z / 2)
		endZ = math.min(endZ, p.Position.Z - p.Size.Z / 2)
	end
end
local function wallPart(parent, sx, sy, sz, x, y, z, col)
	local p = Instance.new("Part")
	p.Name = "Wall"
	p.Anchored = true
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = CFrame.new(x, y, z)
	p.Color = col
	p.Material = Enum.Material.Plastic
	for _, s in ipairs({ "Top", "Bottom", "Left", "Right", "Front", "Back" }) do
		p[s .. "Surface"] = Enum.SurfaceType.Studs
	end
	p.Parent = parent
	return p
end
if not biome:FindFirstChild("WallSegments") then
	local ws = Instance.new("Folder")
	ws.Name = "WallSegments"
	local bottom = floorTop - 1
	local n = math.floor((frontZ - endZ) / 24 + 0.5)
	for k = 0, n - 1 do
		local seg = Instance.new("Model")
		seg.Name = "Segment"
		local z = frontZ - 12 - k * 24
		for side = -1, 1, 2 do
			wallPart(seg, 30, 42, 24, side * 55, bottom + 21, z, P.wallInner)
			wallPart(seg, 105, 77, 24, side * 122.5, bottom + 38.5, z, P.wallOuter)
		end
		seg.Parent = ws
	end
	ws.Parent = biome
end
if not biome:FindFirstChild("Wall") then
	wallPart(biome, 80, 3, 10, 0, floorTop + 0.5, frontZ + 5, P.wallInner)
end

local PL = L.placer(BIOME)
local I = PL.I
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-62.5), zone front (-6290), zone end (-8018)
local INNER, OUTER = I.inner, I.outer -- wall tops (-21.5, 13.5)
local LEN, MID = Z0 - Z1, (Z0 + Z1) / 2

local function put(name, x, y, z, yaw, scale, fold)
	return PL.place(name, Vector3.new(x, y, z), yaw or 0, scale or 1, fold, 1, true)
end
local function at(d)
	return Z0 - d
end
local function atomic(m)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
end
local function spin(m, axis, speed)
	m:SetAttribute("SpinAxis", axis)
	m:SetAttribute("SpinSpeed", speed)
	atomic(m)
	CollectionService:AddTag(m, "StormSpin")
end
local function swing(m, axis, angle, seconds, phase)
	m:SetAttribute("SwingAxis", axis)
	m:SetAttribute("SwingAngle", angle)
	m:SetAttribute("SwingSeconds", seconds)
	m:SetAttribute("SwingPhase", phase or rng:NextNumber())
	atomic(m)
	CollectionService:AddTag(m, "StormSwing")
end
local function bob(m, height, seconds, phase)
	m:SetAttribute("BobHeight", height)
	m:SetAttribute("BobSeconds", seconds)
	m:SetAttribute("BobPhase", phase)
	atomic(m)
	CollectionService:AddTag(m, "StormBob")
end
local function track(m, length, speed, phase)
	m:SetAttribute("TrackLength", length)
	m:SetAttribute("TrackSpeed", speed)
	m:SetAttribute("TrackPhase", phase)
	atomic(m)
	CollectionService:AddTag(m, "StormTrack")
end
local function blink(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Lamp" then
			CollectionService:AddTag(d, "StormBlink")
		end
	end
end
-- yaw that turns a model's front (-Z) toward the lane centre from side -1 (left) / 1 (right)
local function faceLane(side)
	return side < 0 and -90 or 90
end
local function part(fold, sx, sy, sz, x, y, z, col, f, rot)
	local p = L.B(sx, sy, sz, x, y, z, col, f, rot)
	p.Parent = fold
	return p
end
local function bar(fold, t, a, b, col, f)
	local cf = CFrame.lookAt((a + b) / 2, b)
	return part(fold, t, t, (b - a).Magnitude, cf.X, cf.Y, cf.Z, col, f, cf.Rotation)
end

-- ---------- the lab walls: steel panels with pipe runs, a green guide strip, lit hatches; white facades above ----------
local fac = PL.folder("Facility")
for side = -1, 1, 2 do
	-- steel grating on the inner tops, a snow sheet on the outer tops, rails along the edges
	part(fac, 30, 0.6, LEN, side * 55, INNER + 0.3, MID, P.steel)
	part(fac, 105, 0.6, LEN, side * 122.5, OUTER + 0.3, MID, P.snow)
	part(fac, 1, 2.6, LEN, side * 40.8, INNER + 1.9, MID, P.yellow)
	part(fac, 2.4, 1.2, LEN, side * 71.2, OUTER + 0.6, MID, P.white)
	for _, x in ipairs({ 48, 56, 64 }) do
		part(fac, 0.3, 0.1, LEN, side * x, INNER + 0.65, MID, P.darksteel, { face = true })
	end
	-- lane face: dark skirting, two pipe runs, the green guide strip, a steel cornice
	part(fac, 0.8, 4, LEN, side * 39.6, F + 2, MID, P.darksteel)
	part(fac, 2, 2, LEN, side * 38.9, F + 10, MID, P.steel)
	part(fac, 1.6, 1.6, LEN, side * 39.1, F + 13.4, MID, P.green)
	local strip = part(fac, 0.4, 1.2, LEN, side * 39.7, F + 24, MID, P.neon, { neon = true })
	strip.Name = "Window"
	part(fac, 1.4, 1.6, LEN, side * 39.4, INNER - 0.8, MID, P.darksteel)
	-- upper (outer) wall face over the inner tops: a facade with a lit window band and mullions
	part(fac, 0.6, 3, LEN, side * 69.8, INNER + 18, MID, P.neon, { neon = true }).Name = "Window"
	part(fac, 1.2, 1.4, LEN, side * 69.5, OUTER - 1, MID, P.darksteel)
	part(fac, 0.8, 2.4, LEN, side * 69.7, INNER + 1.2, MID, P.darksteel)
	local d = 10
	while d < LEN - 6 do
		local z = at(d)
		part(fac, 2.6, 2.6, 1.4, side * 38.8, F + 10, z, P.darksteel) -- pipe flange
		part(fac, 1, 4, 1.2, side * 69.3, INNER + 18, z, P.darksteel) -- window mullion
		d += 72
	end
	d = 50
	while d < LEN - 30 do
		local z = at(d)
		-- a lit airlock hatch: frame, glowing door, hazard sill, a lamp above
		part(fac, 0.5, 14, 11, side * 39.7, F + 7, z, P.darksteel)
		local door = part(fac, 0.3, 11, 7, side * 39.5, F + 6.5, z, P.neon, { neon = true })
		door.Name = "Window"
		part(fac, 0.4, 11.4, 0.8, side * 39.4, F + 6.5, z, P.darksteel)
		part(fac, 0.6, 1, 11, side * 39.4, F + 0.5, z, P.yellow)
		local lp = part(fac, 0.8, 1.4, 1.4, side * 39.3, F + 16.2, z, P.neon, { neon = true })
		lp.Name = "Lamp"
		CollectionService:AddTag(lp, "StormBlink")
		d += 144
	end
end

-- ---------- 1. the snowmaking field (d 30..420): snow cannons on the inner tops, tanks and crates ----------
local cannons = {}
for i, s in ipairs({ { -1, 70 }, { 1, 150 }, { -1, 240 }, { 1, 330 }, { -1, 990 }, { 1, 1080 } }) do
	local m = put("Hero_SnowCannon", s[1] * 56, INNER + 0.6, at(s[2]), faceLane(s[1]), 1.7, "Cannons")
	swing(m, "Y", 26, 6 + i * 0.4)
	table.insert(cannons, m)
end
for _, s in ipairs({ { 1, 40 }, { -1, 120 }, { 1, 210 }, { -1, 300 }, { 1, 1160 } }) do
	put(
		rng:NextNumber() < 0.5 and "FuelTank" or "LabCrates",
		s[1] * 57,
		INNER + 0.6,
		at(s[2]),
		rng:NextNumber(-20, 20),
		1.1,
		"Tanks"
	)
end
-- outer left: a chain of Halley-style pods on legs joined by covered walkways, drones circling over them
local POD_X = -112
local podZ = {}
for k = 0, 3 do
	local d = 80 + k * 44
	put(k % 2 == 0 and "LabPodWhite" or "LabPodGreen", POD_X, OUTER + 0.6, at(d), 90, 1.35, "Pods")
	table.insert(podZ, at(d))
	if k < 3 then
		put("PodLink", POD_X, OUTER + 0.6, at(d + 22), 90, 1.35, "Pods")
	end
end
for _, s in ipairs({ { -150, 130, 1.1 }, { -84, 250, 1 } }) do
	put("LatticeMast", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(0, 360), s[3], "Masts")
end
-- outer right: masts, a snowcat, fuel tanks
for _, s in ipairs({ { 100, 60, 1.3 }, { 140, 200, 1.6 } }) do
	put("LatticeMast", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(0, 360), s[3], "Masts")
end
put("Snowcat", 120, OUTER + 0.6, at(120), 160, 1.5, "Vehicles")
put("Snowcat", -96, INNER + 0.6, at(700), 15, 1.3, "Vehicles")
for _, s in ipairs({ { 150, 100 }, { 104, 260 }, { 150, 280 } }) do
	put("FuelTank", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(-10, 10), 1.5, "Tanks")
end

-- drone rings: survey drones circling over the pods and round the aurora generator
local function droneRing(center, radius, n, speed)
	local ring = Instance.new("Model")
	ring.Name = "DroneRing"
	ring.Parent = PL.folder("Drones")
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		local g = kit.Drone:Clone()
		g:ScaleTo(1.8)
		local pos = center + Vector3.new(radius * math.cos(a), rng:NextNumber(-4, 4), radius * math.sin(a))
		g:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(math.sin(a), 0, -math.cos(a))) * L.R(-8, 0, 10))
		for _, p in ipairs(g:GetChildren()) do
			p.Parent = ring
		end
		g:Destroy()
	end
	ring.WorldPivot = CFrame.new(center)
	spin(ring, "Y", speed)
	blink(ring)
	return ring
end
droneRing(Vector3.new(POD_X, OUTER + 62, (podZ[1] + podZ[4]) / 2), 52, 4, 20)

-- ---------- 2. the research campus (d 420..900): specimen tanks, the cable car, the antenna field ----------
local tanks = {}
for i, s in ipairs({ { -1, 470 }, { 1, 560 }, { -1, 650 }, { 1, 740 }, { -1, 830 } }) do
	local m = put("Hero_SpecimenTank", s[1] * 33.5, F + 1.2, at(s[2]), faceLane(s[1]), 1.15, "Specimens")
	local spec = m:FindFirstChild("Spec")
	bob(spec, 0.9, 4 + i * 0.3, i * 0.2)
	table.insert(tanks, m)
end
for _, s in ipairs({ { -1, 520 }, { 1, 610 }, { -1, 760 }, { 1, 860 } }) do
	put(s[1] < 0 and "LabPodGreen" or "LabPodWhite", s[1] * 55, INNER + 0.6, at(s[2]), faceLane(s[1]), 1.05, "Pods")
end

-- the cable car along the left outer top: two terminals, pylons, one cable, four gondolas looping between the houses
local CAR_X, CAR_D0, CAR_D1 = -150, 400, 1200
local CABLE_Y = OUTER + 0.6 + 30 * 1.2
local cars = PL.folder("CableCar")
for _, dd in ipairs({ CAR_D0, CAR_D1 }) do
	blink(put("CableStation", CAR_X, OUTER + 0.6, at(dd), 0, 1.2, "CableCar"))
end
for dd = CAR_D0 + 160, CAR_D1 - 100, 160 do
	blink(put("Pylon", CAR_X, OUTER + 0.6, at(dd), 0, 1.2, "CableCar"))
end
part(cars, 0.5, 0.5, CAR_D1 - CAR_D0, CAR_X, CABLE_Y + 0.6, at((CAR_D0 + CAR_D1) / 2), P.black)
local CAR_LEN = CAR_D1 - CAR_D0
for k = 0, 3 do
	local phase = k * CAR_LEN / 4 + 30
	local g = put("Gondola", CAR_X, CABLE_Y, at(CAR_D0 + phase), 0, 1.2, "CableCar")
	track(g, CAR_LEN, 14, phase)
	blink(g)
end

-- the HAARP-style antenna field on the right outer top and the radar dish
for row = 0, 6 do
	for col = 0, 2 do
		put("Dipole", 96 + col * 16 + (row % 2) * 8, OUTER + 0.6, at(470 + row * 22), 0, 1.15, "AntennaField")
	end
end
local dish = put("Hero_RadarDish", 128, OUTER + 0.6, at(760), 70, 2.5, "Hero")
spin(dish:FindFirstChild("Rotor"), "Y", 14)
for _, s in ipairs({ { 152, 660 }, { -100, 1300 } }) do
	put("LatticeMast", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(0, 360), 1.4, "Masts")
end

-- research halls on the outer tops: big white blocks with a lit window band, a green roof stripe, a snowy roof
local halls = PL.folder("Halls")
for _, h in ipairs({
	{ -100, 330, 34, 20, 44 },
	{ -96, 640, 30, 16, 60 },
	{ -104, 920, 36, 22, 50 },
	{ -150, 1660, 40, 26, 70 },
	{ 120, 400, 34, 18, 40 },
	{ 104, 1020, 30, 24, 56 },
	{ 146, 1120, 34, 16, 70 },
	{ 104, 1260, 26, 20, 40 },
	{ 150, 860, 30, 14, 44 },
}) do
	local x, z, w, ht, ln = h[1], at(h[2]), h[3], h[4], h[5]
	local face = x < 0 and 1 or -1 -- the lane-facing side
	part(halls, w, ht, ln, x, OUTER + ht / 2, z, P.white)
	part(halls, w + 0.8, 1.6, ln + 0.8, x, OUTER + ht - 0.8, z, P.green)
	part(halls, w - 2, 2.4, ln - 2, x, OUTER + ht + 1.2, z, P.snow)
	part(halls, 0.4, 3, ln - 6, x + face * (w / 2 + 0.1), OUTER + ht * 0.6, z, P.neon, { neon = true }).Name = "Window"
	part(halls, 0.6, ht * 0.45, 10, x + face * (w / 2 + 0.2), OUTER + ht * 0.225, z, P.darksteel)
	part(halls, 4, 4, 4, x - face * w / 4, OUTER + ht + 4, z + ln / 4, P.steel)
end

-- ---------- 3. the balloon launch + the aurora generator (d 900..1728) ----------
for i, s in ipairs({ { 1, 1000 }, { -1, 1120 }, { 1, 1230 }, { -1, 1330 } }) do
	local m = put("WeatherBalloon", s[1] * 57, INNER + 0.6, at(s[2]), 0, 1.6, "Balloons")
	bob(m, 7, 7 + i * 0.6, i * 0.23)
	blink(m)
end
for _, s in ipairs({ { 1, 950 }, { -1, 1250 }, { 1, 1530 }, { -1, 1640 } }) do
	put(s[1] < 0 and "LabPodWhite" or "LabPodGreen", s[1] * 55, INNER + 0.6, at(s[2]), faceLane(s[1]), 1.05, "Pods")
end
for _, s in ipairs({ { 1, 1380 }, { -1, 1560 }, { 1, 1660 } }) do
	put("LabCrates", s[1] * 57, INNER + 0.6, at(s[2]), rng:NextNumber(0, 360), 1.2, "Tanks")
end
-- Concordia-style twin round towers on the right outer top, lit window bands
local towers = PL.folder("Towers")
for _, t in ipairs({ { 118, 1420, 64 }, { 150, 1480, 52 } }) do
	local x, z, h = t[1], at(t[2]), t[3]
	part(towers, 26, h, 26, x, OUTER + h / 2, z, P.white)
	part(towers, 26, h - 0.4, 26, x, OUTER + h / 2, z, P.white, nil, L.R(0, 45, 0))
	for k = 1, 3 do
		local y = OUTER + h * k / 4
		part(towers, 26.6, 2, 26.6, x, y, z, P.neon, { neon = true }).Name = "Window"
		part(towers, 26.6, 1.9, 26.6, x, y, z, P.neon, { neon = true }, L.R(0, 45, 0)).Name = "Window"
	end
	part(towers, 27, 2, 27, x, OUTER + h + 1, z, P.darksteel)
	part(towers, 27, 2, 27, x, OUTER + h + 1, z, P.darksteel, nil, L.R(0, 45, 0))
	part(towers, 4, 8, 4, x + 5, OUTER + h + 6, z, P.steel)
end
for _, s in ipairs({ { 104, 1560 }, { 150, 1620 }, { -108, 1180 } }) do
	put("FuelTank", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(-20, 20), 1.6, "Tanks")
end
local dish2 = put("Hero_RadarDish", 120, OUTER + 0.6, at(1690), 110, 1.8, "Hero")
spin(dish2:FindFirstChild("Rotor"), "Y", -10)

-- the landmark: the aurora generator on the left outer top, crackling arcs, aurora ribbons over the lane
local COIL_SCALE = 3.4
local coil = put("Hero_AuroraCoil", -122, OUTER + 0.6, at(1450), 90, COIL_SCALE, "Hero")
local top = coil:FindFirstChild("Top").Position
local arcs = Instance.new("Model")
arcs.Name = "Arcs"
arcs.Parent = PL.folder("Hero")
-- four lightning-rod pylons round the coil, arcs from the toroid to each rod and from the top ball into the sky
local rods = {}
for k = 0, 3 do
	local a = math.rad(45 + k * 90)
	local rx, rz = -122 + 62 * math.cos(a), at(1450) + 70 * math.sin(a)
	rx = math.clamp(rx, -172, -76)
	part(arcs, 3, 46, 3, rx, OUTER + 23.6, rz, P.darksteel).Name = "Rod"
	part(arcs, 5, 2, 5, rx, OUTER + 1.6, rz, P.steel).Name = "Rod"
	part(arcs, 3.6, 3.6, 3.6, rx, OUTER + 48, rz, P.neon, { neon = true }).Name = "Rod"
	table.insert(rods, Vector3.new(rx, OUTER + 48, rz))
end
local function bolt(from, to, steps, jitter)
	local prev = from
	for s = 1, steps do
		local t = s / steps
		local p = from:Lerp(to, t)
		if s < steps then
			p += Vector3.new(
				rng:NextNumber(-jitter, jitter),
				rng:NextNumber(-jitter, jitter),
				rng:NextNumber(-jitter, jitter)
			)
		end
		local b = bar(arcs, 2.4, prev, p, P.neon, { neon = true })
		b.Name = "Bolt"
		b.Transparency = 1
		prev = p
	end
end
for k, r in ipairs(rods) do
	local dir = (r - top) * Vector3.new(1, 0, 1)
	bolt(top + dir.Unit * 40 + Vector3.new(0, -2, 0), r, 5, 5)
	if k % 2 == 0 then
		bolt(top + dir.Unit * 44, top + dir.Unit * 80 + Vector3.new(0, 30, 0), 4, 6)
	end
end
bolt(top + Vector3.new(0, 36, 0), top + Vector3.new(14, 90, -8), 5, 7)
atomic(arcs)
CollectionService:AddTag(arcs, "StormLightning")
droneRing(top + Vector3.new(0, 20, 0), 96, 5, -14)

-- ---------- Gate (at the zone front): an airlock scanner gate: two lab pylons, an octagon ring, a sweeping scanner ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local gateLamps = {}
local radars = {}
for side = -1, 1, 2 do
	local x = side * 36
	L.B(10, 46, 10, x, F + 23, GATE_Z, P.white)
	L.B(10.6, 4, 10.6, x, F + 2, GATE_Z, P.darksteel)
	for k = -1, 1 do
		L.B(10.8, 1.2, 2, x, F + 5, GATE_Z + k * 3.4, P.yellow)
	end
	L.B(10.4, 2, 10.4, x, F + 18, GATE_Z, P.green)
	L.B(10.4, 2, 10.4, x, F + 34, GATE_Z, P.darksteel)
	local w = L.B(0.4, 12, 4, x - side * 5.2, F + 26, GATE_Z, P.neon, { neon = true })
	w.Name = "Window"
	L.B(12, 2, 12, x, F + 47, GATE_Z, P.steel)
	-- a little radar on top that turns
	local radar = Instance.new("Model")
	radar.Name = "GateRadar"
	radar.Parent = gate
	L.cur = radar
	L.B(1.6, 5, 1.6, x, F + 50.5, GATE_Z, P.darksteel)
	L.B(10, 3, 0.8, x, F + 54, GATE_Z, P.white)
	L.B(10.4, 0.8, 1.2, x, F + 55.8, GATE_Z, P.green)
	L.cur = gate
	radar.WorldPivot = CFrame.new(x, F + 50, GATE_Z)
	table.insert(radars, radar)
	local lp = L.B(2.4, 2.4, 2.4, x + side * 4.6, F + 49.4, GATE_Z - 4.6, P.neon, { neon = true })
	lp.Name = "Lamp"
	CollectionService:AddTag(lp, "StormBlink")
	table.insert(gateLamps, lp)
end
-- the octagonal scanner ring: four segments over the lane between the pylons
local RC, RR = Vector3.new(0, F + 10, GATE_Z), 40
for k = 0, 3 do
	local a0, a1 = math.rad(k * 45), math.rad((k + 1) * 45)
	local p0 = RC + Vector3.new(RR * math.cos(a0), RR * math.sin(a0), 0)
	local p1 = RC + Vector3.new(RR * math.cos(a1), RR * math.sin(a1), 0)
	local mid = (p0 + p1) / 2
	local cf = CFrame.lookAt(mid, p1)
	L.B(5, 5, (p1 - p0).Magnitude + 3.4, mid.X, mid.Y, mid.Z, k % 2 == 0 and P.white or P.steel, nil, cf.Rotation)
	local inner = RC + (mid - RC).Unit * (RR - 2.9)
	L.B(1.2, 0.8, (p1 - p0).Magnitude * 0.85, inner.X, inner.Y, inner.Z, P.neon, { neon = true }, cf.Rotation).Name =
		"Window"
	local node = RC + (p1 - RC).Unit * (RR + 0.2)
	if k < 3 then
		L.B(6.4, 6.4, 6.4, node.X, node.Y, node.Z, P.darksteel, nil, L.R(0, 0, (k + 1) * 45))
	end
end
-- the scanner: a thin glowing bar that sweeps up and down through the gate
local scan = Instance.new("Model")
scan.Name = "Scanner"
scan.Parent = gate
L.cur = scan
local sb = L.B(62, 0.6, 1, 0, F + 22, GATE_Z - 1, P.neon, { neon = true })
sb.Transparency = 0.25
L.cur = gate
scan.WorldPivot = CFrame.new(0, F + 22, GATE_Z - 1)
L.cur = nil
for _, r in ipairs(radars) do
	spin(r, "Y", 40)
end
bob(scan, 16, 5, 0)

-- ---------- Ground: steel service walkways with guide lights, helipads, snow drifts ----------
local ground = L.zoneFolder(BIOME, "Ground")
local cross = {}
for _, p in ipairs(biome.FloorSegments:GetChildren()) do
	if p.Name == "CrossLine" then
		table.insert(cross, p.Position.Z)
	end
end
local function nearCross(z, r)
	for _, cz in ipairs(cross) do
		if math.abs(cz - z) < r then
			return true
		end
	end
	return false
end
local glen = LEN - 1
for side = -1, 1, 2 do
	L.B(12, 3, glen, side * 34, F - 1.1, MID - 0.5, P.darksteel)
	L.B(11.4, 0.8, glen, side * 34, F + 0.8, MID - 0.5, P.steel)
	for _, x in ipairs({ 30.5, 34, 37.5 }) do
		L.B(0.3, 0.1, glen, side * x, F + 1.25, MID - 0.5, P.darksteel, { face = true })
	end
	L.B(0.8, 1.2, glen, side * 28.5, F + 1, MID - 0.5, P.yellow)
	local d = 20
	while d < LEN - 10 do
		L.B(1.4, 2.6, 1.4, side * 29.4, F + 2.2, at(d), P.darksteel)
		local lp = L.B(1, 0.8, 1, side * 29.4, F + 3.9, at(d), P.neon, { neon = true })
		lp.Name = "Lamp"
		CollectionService:AddTag(lp, "StormBlink")
		d += 64
	end
end
-- two helipads painted on the lane (no text: a ring and a cross bar mark)
for _, dd in ipairs({ 300, 1100 }) do
	local c = Vector3.new(0, F + 0.05, at(dd))
	if not nearCross(c.Z, 20) then
		for k = 0, 11 do
			local a = math.rad(k * 30)
			local cf = CFrame.new(c + Vector3.new(15 * math.cos(a), 0, 15 * math.sin(a))) * L.R(0, -k * 30, 0)
			L.B(1.2, 0.1, 7.6, cf.X, cf.Y + (k % 2) * 0.02, cf.Z, P.green, { face = true }, cf.Rotation)
		end
		L.B(10, 0.1, 1.4, c.X, c.Y, c.Z, P.green, { face = true })
		L.B(1.4, 0.1, 10, c.X - 4.3, c.Y + 0.01, c.Z, P.green, { face = true })
		L.B(1.4, 0.1, 10, c.X + 4.3, c.Y + 0.01, c.Z, P.green, { face = true })
	end
end
-- wind-blown snow along the lane edges
for side = -1, 1, 2 do
	local d = 25 + (side > 0 and 40 or 0)
	while d < LEN - 20 do
		if not nearCross(at(d), 12) then
			local cf = CFrame.new(side * 25.5, F + 0.15, at(d)) * L.R(0, rng:NextNumber(-8, 8), 0)
			L.B(4.5, 0.3, rng:NextNumber(10, 22), cf.X, cf.Y, cf.Z, P.white, nil, cf.Rotation)
		end
		d += 90
	end
end
L.cur = nil

-- ---------- VFX: <= 12 emitters, <= 8 lights ----------
local emitters, lights = 0, 0
local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	emitters += 1
	return e
end
local function light(parent, color, range, bright)
	local l = L.light(parent, color, range, bright)
	l.Shadows = false
	lights += 1
	return l
end
local function sparkle(parent, color, rate, size, area)
	return emitter(parent, {
		Name = "Glints",
		Texture = SPARKLE,
		Color = color,
		LightEmission = 1,
		LightInfluence = 0,
		Rate = rate,
		Lifetime = NumberRange.new(0.6, 1.4),
		Speed = NumberRange.new(0.5, 3),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, size),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) }),
		Shape = area and Enum.ParticleEmitterShape.Box or Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = area and Enum.ParticleEmitterShapeStyle.Volume or Enum.ParticleEmitterShapeStyle.Surface,
	})
end
local fx = PL.folder("Fx")
local function fxPart(name, size, pos, parent)
	local p = L.B(size.X, size.Y, size.Z, pos.X, pos.Y, pos.Z, P.white)
	p.Name = name
	p.Transparency = 1
	p.Parent = parent or fx
	return p
end
-- snow cannons blast white snow out of their nozzles (the emitters ride the Muzzle part, so they swing along)
for i, m in ipairs(cannons) do
	if i <= 4 then
		local muzzle = m:FindFirstChild("Muzzle")
		emitter(muzzle, {
			Name = "SnowJet",
			Color = ColorSequence.new(P.white),
			LightEmission = 0.15,
			Rate = 12,
			Lifetime = NumberRange.new(1.6, 2.4),
			Speed = NumberRange.new(26, 38),
			EmissionDirection = Enum.NormalId.Front,
			SpreadAngle = Vector2.new(9, 9),
			Acceleration = Vector3.new(0, -9, 0),
			Drag = 0.8,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-60, 60),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) }),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(0.7, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
end
-- the aurora generator: a strong green light, sparks round the toroid, steam from the base vents
local coilFx = fxPart("CoilTop", Vector3.new(90, 30, 90), top, fx)
light(coilFx, P.neon, 60, 3)
sparkle(coilFx, ColorSequence.new(P.neon, P.aurora), 10, 5, true)
local steam = fxPart("CoilSteam", Vector3.new(60, 1, 60), coil:GetPivot().Position + Vector3.new(0, 4, 0), fx)
emitter(steam, {
	Name = "Steam",
	Color = ColorSequence.new(P.white),
	LightEmission = 0.05,
	Rate = 4,
	Lifetime = NumberRange.new(3, 4.5),
	Speed = NumberRange.new(4, 7),
	EmissionDirection = Enum.NormalId.Top,
	SpreadAngle = Vector2.new(20, 20),
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-25, 25),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6), NumberSequenceKeypoint.new(1, 16) }),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
})
-- the arcs light the coil when they strike (StormLightning drives every PointLight under Arcs)
light(fxPart("ArcLight", Vector3.new(1, 1, 1), top + Vector3.new(0, -10, 0), arcs), P.neon, 80, 0)
-- aurora ribbons: three slow shimmering beams arching from the toroid over the lane
local ribbons = PL.folder("Aurora")
for k, target in ipairs({
	Vector3.new(240, 230, at(1380)),
	Vector3.new(200, 290, at(1560)),
	Vector3.new(170, 200, at(1250)),
}) do
	local holder = fxPart("Ribbon" .. k, Vector3.new(1, 1, 1), top + Vector3.new(0, 30, 0), ribbons)
	local a0 = Instance.new("Attachment")
	a0.Parent = holder
	a0.Orientation = Vector3.new(0, 0, 90) -- the curve leaves both ends upward: an arch over the lane
	local a1 = Instance.new("Attachment")
	a1.Parent = holder
	a1.WorldPosition = target
	a1.Orientation = Vector3.new(0, 0, 90)
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 80
	beam.TextureSpeed = 0.15 + k * 0.05
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.neon),
		ColorSequenceKeypoint.new(0.6, P.aurora),
		ColorSequenceKeypoint.new(1, C(150, 120, 255)),
	})
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.45, 0.12),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	beam.Width0 = 20
	beam.Width1 = 110
	beam.CurveSize0 = 150
	beam.CurveSize1 = -110
	beam.Segments = 30
	beam.FaceCamera = true
	beam.Parent = holder
end
-- the specimen tanks: tiny rising bubbles and a green glow in two of them
for i, m in ipairs(tanks) do
	if i <= 2 then
		local spec = m:FindFirstChild("Spec")
		local cf = spec:GetPivot()
		local b = fxPart("Bubbles", Vector3.new(6, 10, 6), cf.Position, m)
		emitter(b, {
			Name = "Bubbles",
			Texture = SPARKLE,
			Color = ColorSequence.new(C(220, 255, 236)),
			LightEmission = 0.8,
			Rate = 5,
			Lifetime = NumberRange.new(1.5, 2.5),
			Speed = NumberRange.new(2, 4),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(5, 5),
			Size = NumberSequence.new(0.5),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		light(b, P.neon, 22, 1.4)
	end
end
-- the gate: green lights on both pylons, glints along the scanner bar
for _, lp in ipairs(gateLamps) do
	light(lp, P.neon, 26, 1.6)
end
sparkle(sb, ColorSequence.new(P.neon), 6, 1.6, true)
-- the radar dish feed horn glints
local dishFeed = dish:FindFirstChild("Rotor")
if dishFeed then
	local cf, size = dishFeed:GetBoundingBox()
	local p = fxPart("DishGlints", size * 0.6, cf.Position, dishFeed)
	sparkle(p, ColorSequence.new(P.neon), 4, 2.4, true)
end

-- ---------- finish: decor contract + z-fight pass until clean ----------
for _, root in ipairs({ PL.props, gate, ground }) do
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
end
L.trim(PL.props, 1500, { "Tanks", "AntennaField", "Masts" })
local passes = {}
for _ = 1, 4 do
	local fixes = L.zfix(biome)
	table.insert(passes, fixes)
	if fixes == 0 then
		break
	end
end
local function count(root)
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local per = {}
for _, f in ipairs(PL.props:GetChildren()) do
	table.insert(per, f.Name .. " " .. count(f))
end
game:GetService("ChangeHistoryService"):SetWaypoint("Build North Pole Lab zone")
local report = ("NorthPoleLab: props %d (%s), gate %d, ground %d, walls %d parts; emitters %d, lights %d; zfix passes %s"):format(
	count(PL.props),
	table.concat(per, ", "),
	count(gate),
	count(ground),
	count(biome.WallSegments),
	emitters,
	lights,
	table.concat(passes, ",")
)
-- the z-fight pass outlasts one MCP call: the report is also left on the biome (build.sh)
biome:SetAttribute("BuildReport", report)
biome:SetAttribute("BuiltParts", count(PL.props))
return report
