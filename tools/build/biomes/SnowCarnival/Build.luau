-- Snow Carnival (zone 18): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.SnowCarnival from the kit in
-- ServerStorage.MapKit.SnowCarnival (built first by the kit scripts in this folder, see build.sh). Idempotent: clears and
-- refills only Props / Gate / Ground. The template left this zone with no walls and a floor only 56 studs wide: the
-- lane walls (WallSegments, the same 30 / 105-stud inner / outer blocks as zones 14-17, three studs lower like the
-- floor) and the front step (Wall) are created ONLY when missing, never rebuilt or moved; the 12-stud gap between the
-- floor edge and the walls becomes candy-striped boardwalks (Ground). FloorSegments are never touched, the biome
-- folder never deleted.
-- Moving parts (client, Controllers/Biomes/StormMotion, near the camera only, never under ReducedMotion): StormOrbit
-- (the giant wheel turning with upright cabins and chasing rim bulbs, two carousels with bobbing animals and chasing
-- valance bulbs, skaters gliding round the rink, a coaster car round its loop), StormTrack (the coaster trains on the
-- straight track, looping inside the two stations), StormBob (balloon bunches), StormSpin (the gate star),
-- StormFirework (three launchers beside the lane: shells rise and burst now and then), StormBlink (lamps, bulbs).
-- Run in Studio Edit mode: sh tools/build/biomes/SnowCarnival/build.sh
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "SnowCarnival"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(
	kit
		and kit:FindFirstChild("Hero_FerrisWheel")
		and kit:FindFirstChild("CoasterCar")
		and kit:FindFirstChild("IceStar"),
	"build the kit first (build.sh)"
)

local C = L.C
local P = {
	white = C(246, 244, 252),
	snow = C(236, 240, 252),
	purple = C(132, 76, 200),
	deep = C(70, 38, 116),
	wallInner = C(112, 66, 176),
	wallOuter = C(226, 216, 242),
	pink = C(255, 112, 186),
	gold = C(255, 196, 64),
	mint = C(118, 226, 196),
	ice = C(176, 222, 248),
	navy = C(40, 46, 84),
	neon = C(255, 214, 120),
	neonPink = C(255, 110, 210),
	neonMint = C(120, 255, 220),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1818)
local biome = workspace.Biomes[BIOME]
biome:SetAttribute("BuiltParts", nil) -- stamped again when this build is done (build.sh waits for it)
biome:SetAttribute("BuildReport", nil)
biome:SetAttribute(
	"Theme",
	"A magical winter funfair at night (a giant wheel, ice carousels, a skating rink, a roller coaster, big tops, fireworks)"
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
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-65.5), zone front (-8018), zone end (-9746)
local INNER, OUTER = I.inner, I.outer -- wall tops (-24.5, 10.5)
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
local function orbit(m, attrs)
	for k, v in pairs(attrs) do
		m:SetAttribute(k, v)
	end
	atomic(m)
	CollectionService:AddTag(m, "StormOrbit")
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
local function bulb(fold, pos, col, size)
	local b =
		part(fold, size or 1.4, size or 1.4, size or 1.4, pos.X, pos.Y, pos.Z, col, { neon = true }, L.R(45, 45, 0))
	b.Name = "Bulb"
	return b
end

-- ---------- the carnival walls: candy pilasters, circus posters, a gold cornice with a warm light line ----------
local fac = PL.folder("Facility")
for side = -1, 1, 2 do
	part(fac, 30, 0.6, LEN, side * 55, INNER + 0.3, MID, P.snow)
	part(fac, 105, 0.6, LEN, side * 122.5, OUTER + 0.3, MID, P.snow)
	part(fac, 1, 1.6, LEN, side * 40.8, INNER + 1.4, MID, P.gold)
	part(fac, 2.4, 1.2, LEN, side * 71.2, OUTER + 0.6, MID, P.white)
	-- lane face: a deep skirting, a white band with a pink line, a warm light line under a gold cornice
	part(fac, 0.8, 3, LEN, side * 39.6, F + 1.5, MID, P.deep)
	part(fac, 0.6, 4, LEN, side * 39.7, F + 30, MID, P.white)
	part(fac, 0.5, 1, LEN, side * 39.6, F + 27.4, MID, P.pink)
	part(fac, 0.4, 0.9, LEN, side * 39.7, INNER - 3, MID, P.neon, { neon = true }).Name = "Window"
	part(fac, 1.4, 1.6, LEN, side * 39.4, INNER - 0.8, MID, P.gold)
	-- the upper (outer) wall face over the inner tops: a pink light band, a gold cornice
	part(fac, 0.6, 2.4, LEN, side * 69.7, INNER + 20, MID, P.neonPink, { neon = true }).Name = "Window"
	part(fac, 1.2, 1.4, LEN, side * 69.5, OUTER - 1, MID, P.gold)
	local d = 24
	local k = 0
	while d < LEN - 12 do
		local z = at(d)
		if k % 2 == 0 then
			-- a candy-striped pilaster with a gold finial
			part(fac, 1.6, 38, 4, side * 39.3, F + 19, z, P.white)
			for j = 0, 3 do
				part(fac, 2, 2.4, 4.4, side * 39.2, F + 6 + j * 8, z, P.purple)
			end
			part(fac, 2.2, 2, 2.2, side * 39.1, INNER - 4.2, z, P.gold, nil, L.R(45, 0, 0))
		else
			-- a circus poster: gold frame, pink panel, a glowing star
			part(fac, 0.4, 12, 9, side * 39.6, F + 14, z, P.gold)
			part(fac, 0.3, 10.4, 7.4, side * 39.45, F + 14, z, k % 4 == 1 and P.pink or P.purple)
			local s = part(fac, 0.3, 3.2, 3.2, side * 39.3, F + 15, z, P.neon, { neon = true }, L.R(45, 0, 0))
			s.Name = "Window"
		end
		d += 72
		k += 1
	end
	-- long carnival banners hanging down the upper wall face, pink / purple / gold with a pennant tip
	d = 60
	k = 0
	while d < LEN - 30 do
		local z = at(d)
		local col = ({ P.pink, P.purple, P.gold })[k % 3 + 1]
		part(fac, 0.5, 16, 7, side * 69.6, OUTER - 10, z, col)
		L.W(0.5, 4, 7, side * 69.6, OUTER - 20, z, col, nil, L.R(180, 0, 0)).Parent = fac
		d += 96
		k += 1
	end
end

-- ---------- string lights over the lane (thin, high: never in the way of the landing spot) ----------
local strands = PL.folder("StringLights")
local BULB_COLS = { P.neon, P.neonPink, P.neonMint }
for i, dd in ipairs({ 110, 380, 650, 920, 1190, 1460 }) do
	local z = at(dd)
	local function sag(x)
		return INNER + 0.4 - 7 * (1 - (x / 40) ^ 2)
	end
	local prev = Vector3.new(-40, sag(-40), z)
	for s = 1, 6 do
		local x = -40 + s * 80 / 6
		local p = Vector3.new(x, sag(x), z)
		bar(strands, 0.2, prev, p, P.navy, { face = true })
		prev = p
	end
	for b = 1, 13 do
		local x = -40 + b * 80 / 14
		local lamp = bulb(strands, Vector3.new(x, sag(x) - 0.9, z), BULB_COLS[(b + i) % 3 + 1], 1.1)
		if b % 3 == 0 then
			lamp.Name = "Lamp"
			CollectionService:AddTag(lamp, "StormBlink")
		end
	end
end

-- ---------- 1. the midway (d 0..480): ticket booths, lamp posts, stalls, the first carousel, big tops ----------
for _, side in ipairs({ -1, 1 }) do
	blink(put("TicketBooth", side * 34, F + 1.2, at(52), faceLane(side), 1, "Booths"))
end
for k = 0, 6 do
	local side = k % 2 == 0 and -1 or 1
	blink(put("LampPost", side * 36, F + 1.2, at(130 + k * 240), 0, 1.25, "Lamps"))
end
for i, s in ipairs({ { -1, 340 }, { 1, 470 }, { -1, 730 }, { 1, 860 }, { -1, 1140 }, { 1, 1220 } }) do
	put(i % 2 == 0 and "IceStar" or "IceSwan", s[1] * 34, F + 1.2, at(s[2]), faceLane(s[1]), 1.1, "Sculptures")
end
-- stalls / carts / balloons on the inner tops (x 41..69)
for _, s in ipairs({
	{ "GameStall", -1, 110 },
	{ "GameStall", 1, 140 },
	{ "CandyCart", 1, 250 },
	{ "GameStall", -1, 380 },
	{ "CandyCart", -1, 640 },
	{ "GameStall", -1, 860 },
	{ "CandyCart", 1, 1180 },
	{ "GameStall", 1, 1300 },
	{ "GameStall", -1, 1500 },
	{ "CandyCart", 1, 1640 },
}) do
	blink(put(s[1], s[2] * 56, INNER + 0.6, at(s[3]), faceLane(s[2]), 1.25, "Stalls"))
end
for i, s in ipairs({
	{ -1, 60 },
	{ 1, 320 },
	{ -1, 520 },
	{ 1, 760 },
	{ -1, 1060 },
	{ 1, 1400 },
}) do
	local m = put("BalloonBunch", s[1] * 62, INNER + 0.6, at(s[2]), rng:NextNumber(0, 360), 1.5, "Balloons")
	bob(m, 1.6, 3.2 + i * 0.3, i * 0.17)
end

-- the carousels on the inner tops: the Hub turns, the riders ride round and bob, the valance bulbs chase
local carousels = {}
local function carousel(side, dd, speed)
	local SCALE = 0.86
	local m = put("Hero_Carousel", side * 55, INNER + 0.6, at(dd), 0, SCALE, "Carousels")
	local hub = m:FindFirstChild("Hub")
	local rider0 = {}
	for _, n in ipairs({ "RiderA", "RiderB", "RiderC" }) do
		rider0[n] = m:FindFirstChild(n)
	end
	local hubCF = hub:GetPivot()
	m.WorldPivot = hubCF
	local rel = hubCF:ToObjectSpace(rider0.RiderA:GetPivot())
	for k = 0, 7 do
		local name = ({ "RiderA", "RiderB", "RiderC" })[k % 3 + 1]
		local src = rider0[name]
		local r = k < 3 and src or src:Clone()
		r.Parent = m
		r:PivotTo(hubCF * CFrame.Angles(0, math.rad(45 * k), 0) * rel)
	end
	for k = 0, 15 do
		local a = 2 * math.pi * (k + 0.5) / 16
		local p = hubCF * Vector3.new(16 * SCALE * math.cos(a), 14.4 * SCALE, 16 * SCALE * math.sin(a))
		bulb(hub, p, k % 2 == 0 and P.neon or P.neonPink, 0.9)
	end
	orbit(m, {
		OrbitAxis = "Y",
		OrbitSpeed = speed,
		OrbitBob = 0.9,
		OrbitBobSeconds = 2.4,
		OrbitChase = 1.2,
		OrbitChaseWaves = 4,
	})
	table.insert(carousels, m)
	return m
end
carousel(-1, 230, -24)
carousel(1, 1010, -20)

-- big tops on the outer tops
-- { x, d, scale, yaw }; the grand big top (scale 2.6) is the last one (the confetti puffs from it)
local TENTS = {
	{ 122, 190, 2.2, 200 },
	{ -128, 330, 1.6, 160 },
	{ -150, 560, 1.3, 100 },
	{ -150, 990, 1.3, 70 },
	{ 150, 1080, 1.2, 230 },
	{ 150, 1610, 1.4, 250 },
	{ 120, 1250, 2.6, 190 },
}
for _, t in ipairs(TENTS) do
	put("Hero_CircusTent", t[1], OUTER + 0.6, at(t[2]), t[4], t[3], "Tents")
end
for _, s in ipairs({ { -150, 120 }, { 156, 400 }, { 104, 1500 } }) do
	blink(put("TicketBooth", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(0, 360), 1.6, "Booths"))
end

-- ---------- 2. the ice rink (right outer top) and the roller coaster (left outer top), d 480..1150 ----------
local RINK_X, RINK_D, RINK_W, RINK_L = 122, 700, 64, 180 -- the straight part; round ends of radius RINK_W / 2
local rink = PL.folder("Rink")
local rz = at(RINK_D)
local ICE_Y = OUTER + 0.9
part(rink, RINK_W, 0.6, RINK_L, RINK_X, ICE_Y, rz, P.ice)
for _, e in ipairs({ -1, 1 }) do
	local disc = part(rink, 0.6, RINK_W, RINK_W, RINK_X, ICE_Y, rz + e * RINK_L / 2, P.ice, nil, L.R(0, 0, 90))
	disc.Shape = Enum.PartType.Cylinder
end
for _, sx in ipairs({ -1, 1 }) do
	part(rink, 1.2, 3, RINK_L, RINK_X + sx * (RINK_W / 2 + 0.6), OUTER + 2.1, rz, P.white)
	part(rink, 1.6, 0.6, RINK_L, RINK_X + sx * (RINK_W / 2 + 0.6), OUTER + 3.9, rz, P.purple)
end
for _, e in ipairs({ -1, 1 }) do
	local c = Vector3.new(RINK_X, OUTER + 2.1, rz + e * RINK_L / 2)
	for k = 0, 6 do
		local a = math.rad((k + 0.5) * 180 / 7)
		local p = c + Vector3.new((RINK_W / 2 + 0.6) * math.cos(a), 0, e * (RINK_W / 2 + 0.6) * math.sin(a))
		local cf = CFrame.lookAt(p, c * Vector3.new(1, 0, 1) + Vector3.new(0, p.Y, 0))
		part(rink, 15, 3, 1.2, cf.X, cf.Y, cf.Z, k % 2 == 0 and P.white or P.pink, nil, cf.Rotation)
	end
end
for _, s in ipairs({ { -1, -1 }, { 1, 1 } }) do
	blink(put("LampPost", RINK_X + s[1] * (RINK_W / 2 + 5), OUTER + 0.6, rz + s[2] * (RINK_L / 2 + 6), 0, 1.6, "Lamps"))
end
-- two skating loops round the rink, skaters spread along each oval (they face the way they glide)
local SKATERS = { "SkaterPink", "SkaterMint", "SkaterPurple" }
local function skaters(a, stretch, n, speed, phase)
	local ring = Instance.new("Model")
	ring.Name = "Skaters"
	ring.Parent = rink
	ring.WorldPivot = CFrame.new(RINK_X, ICE_Y + 0.3, rz)
	for k = 0, n - 1 do
		local phi = 2 * math.pi * k / n + phase
		local s = kit[SKATERS[k % 3 + 1]]:Clone()
		s:ScaleTo(1.9)
		local pos = Vector3.new(RINK_X + a * math.cos(phi), ICE_Y + 0.3, rz + a * stretch * math.sin(phi))
		s:PivotTo(CFrame.new(pos))
		s.Parent = ring
	end
	orbit(ring, { OrbitAxis = "Y", OrbitSpeed = speed, OrbitStretch = stretch })
end
skaters(25, 4.4, 5, -7, 0)
skaters(13, 6.4, 3, 9, 0.6)

-- the roller coaster: a straight track on pylons between two stations (the trains loop inside them) and a loop ride
local cst = PL.folder("Coaster")
local TRACK_X, D0, D1 = -98, 470, 1130
local RAIL_Y = OUTER + 0.6 + 30
for _, dd in ipairs({ D0, D1 }) do
	blink(put("CoasterStation", TRACK_X, OUTER + 0.6, at(dd), 0, 1, "Coaster"))
end
for dd = D0 + 80, D1 - 50, 110 do
	put("CoasterPylon", TRACK_X, OUTER + 0.6, at(dd), 0, 1, "Coaster")
end
local TLEN = D1 - D0
for _, sx in ipairs({ -1, 1 }) do
	part(cst, 0.8, 0.8, TLEN, TRACK_X + sx * 2.2, RAIL_Y + 0.4, at((D0 + D1) / 2), P.gold)
end
part(cst, 3.6, 1, TLEN, TRACK_X, RAIL_Y - 0.5, at((D0 + D1) / 2), P.purple)
for t, ph in ipairs({ 6, TLEN / 2 + 6 }) do
	for k = 0, 2 do
		local p = ph + (2 - k) * 7.4
		local car = put("CoasterCar", TRACK_X, RAIL_Y + 0.8, at(D0 + p), 0, 1, "Coaster")
		car.Name = "Train" .. t
		track(car, TLEN, 26, p)
		blink(car)
	end
end
-- the loop: a ring of rail standing along the lane beside the track, two cars racing round it
local LOOP_X, LOOP_D, LOOP_R = -124, 820, 24
local loopC = Vector3.new(LOOP_X, RAIL_Y + LOOP_R, at(LOOP_D))
local loop = Instance.new("Model")
loop.Name = "CoasterLoop"
loop.Parent = cst
local SEG = 20
for k = 0, SEG - 1 do
	local a0, a1 = 2 * math.pi * k / SEG, 2 * math.pi * (k + 1) / SEG
	local p0 = loopC + Vector3.new(0, -LOOP_R * math.cos(a0), LOOP_R * math.sin(a0))
	local p1 = loopC + Vector3.new(0, -LOOP_R * math.cos(a1), LOOP_R * math.sin(a1))
	local cf = CFrame.lookAt((p0 + p1) / 2, p1, (loopC - (p0 + p1) / 2).Unit)
	for _, sx in ipairs({ -1, 1 }) do
		local q = cf * Vector3.new(sx * 2.2, -0.6, 0)
		part(loop, 0.8, 0.8, (p1 - p0).Magnitude + 0.3, q.X, q.Y, q.Z, P.gold, nil, cf.Rotation)
	end
	local q = cf * Vector3.new(0, -1.5, 0)
	part(loop, 3.6, 1, (p1 - p0).Magnitude + 0.2, q.X, q.Y, q.Z, k % 2 == 0 and P.pink or P.purple, nil, cf.Rotation)
end
for _, e in ipairs({ -1, 1 }) do
	local top = loopC + Vector3.new(0, 0, e * LOOP_R)
	bar(loop, 1.6, Vector3.new(LOOP_X - 6, OUTER + 0.6, top.Z + e * 6), top, P.white)
	bar(loop, 1.6, Vector3.new(LOOP_X + 6, OUTER + 0.6, top.Z + e * 6), top, P.white)
	bar(loop, 1.6, Vector3.new(LOOP_X, OUTER + 0.6, loopC.Z), loopC - Vector3.new(0, LOOP_R + 2, 0), P.white)
end
for k = 0, 7 do -- warm bulbs round the loop's inside
	local a = 2 * math.pi * (k + 0.5) / 8
	local lp =
		bulb(loop, loopC + Vector3.new(0, -(LOOP_R - 2.6) * math.cos(a), (LOOP_R - 2.6) * math.sin(a)), P.neon, 1)
	lp.Name = "Lamp"
	CollectionService:AddTag(lp, "StormBlink")
end
local ride = Instance.new("Model")
ride.Name = "LoopCars"
ride.Parent = cst
ride.WorldPivot = CFrame.new(loopC)
for k = 0, 1 do
	local car = kit.CoasterCar:Clone()
	car:PivotTo(CFrame.new(loopC) * CFrame.Angles(math.pi * k, 0, 0) * CFrame.new(0, -LOOP_R + 0.2, 0))
	car.Parent = ride
	blink(car)
end
orbit(ride, { OrbitAxis = "X", OrbitSpeed = 80 })

-- ---------- 3. the giant wheel (left outer top) and the grand big top, d 1150..1728 ----------
local WHEEL_SCALE = 2.25
local wheel = put("Hero_FerrisWheel", -123, OUTER + 0.6, at(1400), 55, WHEEL_SCALE, "Hero")
local whub = wheel:FindFirstChild("Hub")
local axle = whub:GetPivot()
wheel.WorldPivot = axle
local cab0 = {}
for _, n in ipairs({ "CabinA", "CabinB", "CabinC" }) do
	cab0[n] = wheel:FindFirstChild(n)
end
local hangRel = axle:ToObjectSpace(cab0.CabinA:GetPivot()) -- the bottom bar
local RW = -hangRel.Position.Y
for k = 0, 11 do
	local name = ({ "CabinA", "CabinB", "CabinC" })[k % 3 + 1]
	local c = k < 3 and cab0[name] or cab0[name]:Clone()
	c.Parent = wheel
	local a = 2 * math.pi * k / 12 - math.pi / 2
	c:PivotTo(axle * CFrame.new(RW * math.cos(a), RW * math.sin(a), hangRel.Position.Z) * hangRel.Rotation)
end
-- chasing rim bulbs on both faces of the wheel
for _, face in ipairs({ -1, 1 }) do
	for k = 0, 17 do
		local a = 2 * math.pi * k / 18
		local p = axle * Vector3.new((RW + 1.6) * math.cos(a), (RW + 1.6) * math.sin(a), face * 4.9 * WHEEL_SCALE)
		bulb(whub, p, k % 2 == 0 and P.neon or P.neonPink, 1.6)
	end
end
orbit(wheel, { OrbitAxis = "Z", OrbitSpeed = 7, OrbitUpright = true, OrbitChase = 0.8, OrbitChaseWaves = 3 })
-- the queue: a ticket booth and lamp posts at the wheel's foot
for _, s in ipairs({ { -88, 1330 }, { -160, 1480 }, { -96, 1500 } }) do
	blink(put("LampPost", s[1], OUTER + 0.6, at(s[2]), 0, 1.8, "Lamps"))
end

-- ---------- the fairground on the outer tops: a lilac promenade along each top, paved plazas under the attractions ----------
local plaza = PL.folder("Plazas")
local PAVE = C(214, 192, 242)
for side = -1, 1, 2 do
	part(plaza, 10, 0.2, LEN - 8, side * 80, OUTER + 0.7, MID, PAVE, { face = true })
end
local function disc(x, dd, r, col, y)
	local p = part(plaza, 0.2, 2 * r, 2 * r, x, OUTER + (y or 0.7), at(dd), col, { face = true }, L.R(0, 0, 90))
	p.Shape = Enum.PartType.Cylinder
	return p
end
for _, t in ipairs(TENTS) do
	local r = math.min(17.2 * t[3] + 6, 49)
	disc(t[1], t[2], r, P.gold)
	disc(t[1], t[2], r - 1.6, C(244, 196, 232), 0.9)
end
do -- the giant wheel's square, turned with the wheel
	local cf = CFrame.new(-123, OUTER + 0.7, at(1400)) * L.R(0, 55, 0)
	part(plaza, 110, 0.2, 44, cf.X, cf.Y, cf.Z, P.gold, { face = true }, cf.Rotation)
	part(plaza, 106, 0.2, 40, cf.X, cf.Y + 0.2, cf.Z, C(206, 176, 246), { face = true }, cf.Rotation)
end
part(plaza, RINK_W + 28, 0.2, RINK_L + RINK_W + 28, RINK_X, OUTER + 0.7, rz, PAVE, { face = true })

-- ---------- Gate (at the zone front): a carnival entrance: two candy towers with onion domes, a bulb arch, a star ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local gateLamps = {}
local TOP = F + 46
for side = -1, 1, 2 do
	local x = side * 34
	L.B(10, 2, 10, x, F + 1, GATE_Z, P.gold)
	for j = 0, 5 do
		L.B(
			8,
			7.4,
			8,
			x,
			F + 2 + 3.7 + j * 7.4,
			GATE_Z,
			j % 2 == 0 and P.purple or P.white,
			nil,
			L.R(0, (j % 2) * 45, 0)
		)
	end
	L.B(10, 1.6, 10, x, TOP + 0.8, GATE_Z, P.gold)
	L.B(9, 3, 9, x, TOP + 3.1, GATE_Z, P.pink, nil, L.R(0, 45, 0))
	L.B(7, 3, 7, x, TOP + 6.1, GATE_Z, P.pink)
	L.B(4.6, 2.4, 4.6, x, TOP + 8.8, GATE_Z, P.purple, nil, L.R(0, 45, 0))
	L.B(1.6, 4, 1.6, x, TOP + 12, GATE_Z, P.gold)
	local lp = L.B(2.6, 2.6, 2.6, x, TOP + 15, GATE_Z, P.neon, { neon = true }, L.R(45, 45, 0))
	lp.Name = "Lamp"
	CollectionService:AddTag(lp, "StormBlink")
	table.insert(gateLamps, lp)
end
-- the arch: a half ring of pink / white blocks between the tower tops, warm bulbs on its inner edge
local AC, AR = Vector3.new(0, TOP - 4, GATE_Z), 34
local N = 12
for k = 0, N - 1 do
	local a0, a1 = math.pi * k / N, math.pi * (k + 1) / N
	local p0 = AC + Vector3.new(AR * math.cos(a0), AR * math.sin(a0) * 0.62, 0)
	local p1 = AC + Vector3.new(AR * math.cos(a1), AR * math.sin(a1) * 0.62, 0)
	local mid = (p0 + p1) / 2
	local cf = CFrame.lookAt(mid, p1)
	L.B(4.4, 3.4, (p1 - p0).Magnitude + 0.6, mid.X, mid.Y, mid.Z, k % 2 == 0 and P.pink or P.white, nil, cf.Rotation)
	local b = L.B(1.3, 1.3, 1.3, mid.X, mid.Y - 2.6, mid.Z - 1.4, P.neon, { neon = true }, L.R(45, 45, 0))
	b.Name = "Lamp"
	CollectionService:AddTag(b, "StormBlink")
end
-- the star on the arch's crown, turning slowly
local star = Instance.new("Model")
star.Name = "GateStar"
star.Parent = gate
L.cur = star
local SC = AC + Vector3.new(0, AR * 0.62 + 8, 0)
for k = 0, 4 do
	local cf = CFrame.new(SC) * CFrame.Angles(0, 0, math.rad(k * 72)) * CFrame.new(0, 3.2, 0)
	L.B(2.6, 6.4, 1.6, cf.X, cf.Y, cf.Z, P.gold, nil, cf.Rotation)
end
local starCore = L.B(3.6, 3.6, 2, SC.X, SC.Y, SC.Z, P.neon, { neon = true }, L.R(0, 0, 45))
L.cur = gate
star.WorldPivot = CFrame.new(SC)
spin(star, "Y", 45)
-- pennant flags strung from the towers to the arch
for side = -1, 1, 2 do
	local a = Vector3.new(side * 34, TOP + 1.5, GATE_Z - 3)
	local b = Vector3.new(side * 8, AC.Y + AR * 0.62 - 2, GATE_Z - 3)
	for k = 1, 5 do
		local p = a:Lerp(b, k / 6) - Vector3.new(0, 2.5 * math.sin(math.pi * k / 6), 0)
		L.W(2.2, 3, 0.3, p.X, p.Y - 1.5, p.Z, ({ P.pink, P.gold, P.mint })[k % 3 + 1], nil, L.R(0, 0, 180))
	end
end
L.cur = nil

-- ---------- Ground: candy-striped boardwalks over the 12-stud gaps, confetti, snow drifts ----------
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
	L.B(12, 3, glen, side * 34, F - 1.1, MID - 0.5, P.deep)
	L.B(11.4, 0.8, glen, side * 34, F + 0.8, MID - 0.5, P.white)
	for _, x in ipairs({ 31, 37 }) do
		L.B(1.2, 0.1, glen, side * x, F + 1.25, MID - 0.5, P.purple, { face = true })
	end
	L.B(0.8, 1.2, glen, side * 28.5, F + 1, MID - 0.5, P.gold)
end
-- three star medallions on the lane (painted: flat tiles, a ring and a five-point star)
for _, dd in ipairs({ 260, 760, 1300 }) do
	local c = Vector3.new(0, F + 0.06, at(dd))
	if not nearCross(c.Z, 24) then
		for k = 0, 15 do
			local a = math.rad(k * 22.5)
			local cf = CFrame.new(c + Vector3.new(16 * math.cos(a), (k % 2) * 0.06, 16 * math.sin(a)))
				* L.R(0, -k * 22.5, 0)
			L.B(1.6, 0.1, 6.4, cf.X, cf.Y, cf.Z, k % 2 == 0 and P.pink or P.gold, { face = true }, cf.Rotation)
		end
		for k = 0, 4 do
			local cf = CFrame.new(c + Vector3.new(0, 0.14 + k * 0.06, 0)) * L.R(0, k * 72, 0) * CFrame.new(0, 0, -4.2)
			L.B(3, 0.1, 8.4, cf.X, cf.Y, cf.Z, P.purple, { face = true }, cf.Rotation)
		end
	end
end
-- confetti on the lane: small flat squares in the carnival colours (outside the crossing lines)
local CONF = { P.pink, P.gold, P.mint, P.purple, P.ice }
local n = 0
while n < 140 do
	local x, d = rng:NextNumber(-26, 26), rng:NextNumber(14, LEN - 6)
	if not nearCross(at(d), 3) then
		local cf = CFrame.new(x, F + 0.05 + (n % 5) * 0.06, at(d)) * L.R(0, rng:NextNumber(0, 90), 0)
		L.B(0.9, 0.1, 0.9, cf.X, cf.Y, cf.Z, CONF[n % #CONF + 1], { face = true }, cf.Rotation)
		n += 1
	end
end
for side = -1, 1, 2 do
	local d = 40 + (side > 0 and 45 or 0)
	while d < LEN - 20 do
		if not nearCross(at(d), 12) then
			local cf = CFrame.new(side * 25.5, F + 0.15, at(d)) * L.R(0, rng:NextNumber(-8, 8), 0)
			L.B(4.5, 0.3, rng:NextNumber(10, 20), cf.X, cf.Y, cf.Z, P.snow, nil, cf.Rotation)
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
-- fireworks: three launchers in the sky beside the lane (|x| >= 120: a burst never reaches the lane); each holds a
-- Launch attachment on the wall top (the rising shell) and a Burst emitter, both Rate 0 (StormFirework emits them)
for _, s in ipairs({ { -146, 640, 95 }, { 140, 1060, 105 }, { -150, 1560, 120 } }) do
	local pos = Vector3.new(s[1], OUTER + s[3], at(s[2]))
	local fw = fxPart("Firework", Vector3.new(1, 1, 1), pos, fx)
	local launch = Instance.new("Attachment")
	launch.Name = "Launch"
	launch.Parent = fw
	launch.WorldPosition = Vector3.new(pos.X, OUTER + 4, pos.Z)
	local h = pos.Y - (OUTER + 4)
	emitter(launch, {
		Name = "Trail",
		Texture = SPARKLE,
		Rate = 0,
		LightEmission = 1,
		LightInfluence = 0,
		Lifetime = NumberRange.new(0.85),
		Speed = NumberRange.new(h / 0.85),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(1, 1),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(1, 1.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.3) }),
	})
	emitter(fw, {
		Name = "Burst",
		Texture = SPARKLE,
		Rate = 0,
		LightEmission = 1,
		LightInfluence = 0,
		Lifetime = NumberRange.new(1.6, 2.4),
		Speed = NumberRange.new(90, 130),
		Drag = 2.4,
		Acceleration = Vector3.new(0, -6, 0),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 9),
			NumberSequenceKeypoint.new(0.6, 6),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	pcall(function()
		(fw:FindFirstChild("Burst") :: any).Brightness = 3
	end)
	light(fw, P.neon, 140, 0)
	CollectionService:AddTag(fw, "StormFirework")
end
-- the giant wheel: a pink glow at the hub, glints round it
local hubFx = fxPart("WheelGlints", Vector3.new(30, 30, 4), axle.Position, whub)
light(hubFx, P.neonPink, 70, 2.4)
sparkle(hubFx, ColorSequence.new(P.neon, P.neonPink), 8, 3.4, true)
-- the carousels: a warm light under each canopy, glints on the first one
for i, m in ipairs(carousels) do
	local c = m:GetPivot().Position + Vector3.new(0, 9, 0)
	local p = fxPart("CarouselGlow", Vector3.new(22, 8, 22), c, m:FindFirstChild("Hub"))
	light(p, P.neon, 34, 1.8)
	if i == 1 then
		sparkle(p, ColorSequence.new(P.neon, P.neonPink), 6, 1.6, true)
	end
end
-- the rink: frost glints over the ice
sparkle(
	fxPart("RinkGlints", Vector3.new(RINK_W, 3, RINK_L + RINK_W), Vector3.new(RINK_X, ICE_Y + 2, rz), rink),
	ColorSequence.new(C(220, 240, 255), P.neonMint),
	10,
	1.4,
	true
)
-- the gate: warm lights on both tower lamps, glints round the star
for _, lp in ipairs(gateLamps) do
	light(lp, P.neon, 28, 1.6)
end
sparkle(starCore, ColorSequence.new(P.neon), 6, 2.2, false)
-- confetti puffing from the grand big top's peak
local tents = PL.props:FindFirstChild("Tents")
local grand = tents and tents:GetChildren()[#tents:GetChildren()]
if grand then
	local cf, size = grand:GetBoundingBox()
	local peak = fxPart("Confetti", Vector3.new(8, 1, 8), cf.Position + Vector3.new(0, size.Y / 2 - 6, 0), fx)
	emitter(peak, {
		Name = "Confetti",
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.pink),
			ColorSequenceKeypoint.new(0.33, P.gold),
			ColorSequenceKeypoint.new(0.66, P.mint),
			ColorSequenceKeypoint.new(1, P.purple),
		}),
		LightEmission = 0.4,
		Rate = 6,
		Lifetime = NumberRange.new(3, 4.5),
		Speed = NumberRange.new(10, 16),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -5, 0),
		Drag = 0.6,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		Size = NumberSequence.new(0.8),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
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
L.trim(PL.props, 1500, { "Balloons", "Sculptures", "Stalls" })
-- the z-fight pass outlasts one MCP call (and a timed-out call is stopped): it runs in its own thread after this script
-- returns and leaves the report on the biome (build.sh polls BuildReport)
biome:SetAttribute("BuildReport", "placed; z-fight pass running")
task.spawn(function()
	local passes = {}
	for _ = 1, 6 do
		local fixes = L.zfix(biome)
		table.insert(passes, fixes)
		if fixes == 0 then
			break
		end
	end
	local function count(root)
		local c = 0
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				c += 1
			end
		end
		return c
	end
	local per = {}
	for _, f in ipairs(PL.props:GetChildren()) do
		table.insert(per, f.Name .. " " .. count(f))
	end
	game:GetService("ChangeHistoryService"):SetWaypoint("Build Snow Carnival zone")
	local report = ("SnowCarnival: props %d (%s), gate %d, ground %d, walls %d parts; emitters %d, lights %d; zfix passes %s"):format(
		count(PL.props),
		table.concat(per, ", "),
		count(biome.Gate),
		count(biome.Ground),
		count(biome.WallSegments),
		emitters,
		lights,
		table.concat(passes, ",")
	)
	biome:SetAttribute("BuildReport", report)
	biome:SetAttribute("BuiltParts", count(PL.props))
end)
return "placed; z-fight pass running (poll BuildReport)"
