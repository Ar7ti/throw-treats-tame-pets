-- Aurora Kingdom (zone 19, the last zone): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.AuroraKingdom
-- from the kit in ServerStorage.MapKit.AuroraKingdom (Heroes.luau + Kit.luau first, see build.sh). Idempotent: clears
-- and refills only Props / Gate / Ground. The template left this zone with no walls and a floor only 56 studs wide: the
-- lane walls (WallSegments, the same 30 / 105-stud inner / outer blocks as zones 14-18) and the front step (Wall) are
-- created ONLY when missing, never rebuilt or moved; the 12-stud gaps between the floor edge and the walls become stone
-- parapet walks (Ground). FloorSegments are never touched, the biome folder never deleted.
-- Scenes along the lane: the castle gatehouse (gate), the royal road (ice knights, braziers, banners, battlements and
-- wall towers), the royal fair on the outer tops (pavilions, treasure, ice gardens, crystal fields), and at the end of
-- the lane the landmark: the Aurora Castle (~250 studs tall) with its turning rainbow crown.
-- Moving parts (client, Controllers/Biomes/StormMotion, near the camera only, never under ReducedMotion): StormAurora
-- (brick aurora curtains in the sky waving and drifting through the colours), StormOrbit (ice dragons circling over the
-- walls and round the castle), StormTrack (royal sleighs driving along the right outer top between two towers),
-- StormSpin (the castle crown, the gate crown), StormSwing (banners), StormFirework (two launchers beside the castle),
-- StormBlink (braziers, windows).
-- Run in Studio Edit mode: sh tools/build/biomes/AuroraKingdom/build.sh
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "AuroraKingdom"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(
	kit and kit:FindFirstChild("Hero_AuroraCastle") and kit:FindFirstChild("WallTower"),
	"build the kit first (build.sh)"
)

local C = L.C
local P = {
	white = C(246, 248, 255),
	snow = C(236, 242, 252),
	stone = C(196, 206, 226),
	navy = C(34, 44, 104),
	deep = C(20, 26, 66),
	wallInner = C(54, 70, 140),
	wallOuter = C(214, 224, 244),
	gold = C(255, 200, 70),
	ice = C(166, 216, 248),
	neonW = C(255, 214, 120),
	neonA = C(90, 255, 170),
	neonC = C(100, 236, 255),
	neonV = C(176, 120, 255),
	neonP = C(255, 120, 210),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1919)
local biome = workspace.Biomes[BIOME]
biome:SetAttribute("BuiltParts", nil) -- stamped again when this build is done (build.sh waits for it)
biome:SetAttribute("BuildReport", nil)
biome:SetAttribute(
	"Theme",
	"A royal winter kingdom at midnight under the northern lights (an ice castle with a rainbow crown, dragons, royal sleighs, knights)"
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
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-68.5), zone front (-9746), zone end (-11474)
local INNER, OUTER = I.inner, I.outer -- wall tops (-27.5, 7.5)
local LEN, MID = Z0 - Z1, (Z0 + Z1) / 2

-- Blender heroes face -Z after the import like the kit props (heroes.py front -Y); HERO turns them all at once
local HERO = 0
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
	m:SetAttribute("SwingPhase", phase)
	atomic(m)
	CollectionService:AddTag(m, "StormSwing")
end
local function blink(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Lamp" then
			CollectionService:AddTag(d, "StormBlink")
		end
	end
end
-- yaw that turns a kit model's front (-Z) toward the lane centre from side -1 (left) / 1 (right)
local function faceLane(side)
	return side < 0 and -90 or 90
end
local function part(fold, sx, sy, sz, x, y, z, col, f, rot)
	local p = L.B(sx, sy, sz, x, y, z, col, f, rot)
	p.Parent = fold
	return p
end

-- ---------- the battlements: lane faces in stone and gold, merlons on the inner tops, banners, buttresses ----------
local fac = PL.folder("Facility")
for side = -1, 1, 2 do
	part(fac, 30, 0.6, LEN, side * 55, INNER + 0.3, MID, P.snow)
	part(fac, 105, 0.6, LEN, side * 122.5, OUTER + 0.3, MID, P.snow)
	-- lane face: a stone skirting, a gold band, a line of warm arrow-slit light under a stone cornice
	part(fac, 0.8, 3, LEN, side * 39.6, F + 1.5, MID, P.stone)
	part(fac, 0.5, 1.2, LEN, side * 39.7, F + 26, MID, P.gold)
	part(fac, 0.4, 0.9, LEN, side * 39.7, INNER - 4, MID, P.neonW, { neon = true }).Name = "Window"
	part(fac, 1.6, 1.8, LEN, side * 39.4, INNER - 0.9, MID, P.stone)
	-- the upper (outer) wall face over the inner tops: an aurora-green light band, a gold cornice
	part(fac, 0.6, 1.6, LEN, side * 69.7, INNER + 22, MID, P.neonA, { neon = true }).Name = "Window"
	part(fac, 1.4, 1.6, LEN, side * 69.5, OUTER - 1, MID, P.gold)
	-- merlons along the inner wall's lane edge and the outer wall's edge
	local d = 10
	while d < LEN - 6 do
		part(fac, 3, 3.4, 7, side * 41.6, INNER + 2.3, at(d), P.white)
		d += 28
	end
	d = 24
	while d < LEN - 6 do
		part(fac, 3, 3.4, 8, side * 71.6, OUTER + 2.3, at(d), P.white)
		d += 36
	end
	-- buttresses with gold caps on the lane face, every 144 studs
	d = 60
	while d < LEN - 20 do
		part(fac, 2.4, 38, 6, side * 39.0, F + 19, at(d), P.white)
		part(fac, 2.8, 2, 6.4, side * 38.9, F + 39, at(d), P.gold)
		part(fac, 2.6, 3, 6.2, side * 38.9, F + 3, at(d), P.stone)
		d += 144
	end
end
-- royal banners down the upper wall faces (navy / violet with a gold stripe), swinging slowly from their top
local banners = PL.folder("Banners")
for side = -1, 1, 2 do
	local d, k = 132, 0 -- one banner every 192 studs
	while d < LEN - 40 do
		local m = Instance.new("Model")
		m.Name = "Banner"
		m.Parent = banners
		local x, top, z = side * 69.3, OUTER - 3, at(d)
		local col = k % 2 == 0 and P.navy or C(84, 52, 150)
		part(m, 0.5, 18, 8, x, top - 9, z, col)
		part(m, 0.6, 18, 1.6, x, top - 9, z, P.gold)
		part(m, 0.7, 1, 9, x, top - 0.5, z, P.gold)
		L.W(0.5, 4, 8, x, top - 20, z, col, nil, L.R(180, 0, 0)).Parent = m
		part(
			m,
			0.6,
			2.2,
			2.2,
			x - side * 0.1,
			top - 10,
			z,
			k % 3 == 0 and P.neonA or P.neonC,
			{ neon = true },
			L.R(45, 0, 0)
		)
		m.WorldPivot = CFrame.new(x, top, z)
		swing(m, "Z", 3, 4 + (k % 3) * 0.7, rng:NextNumber())
		d += 192
		k += 1
	end
end

-- ---------- wall towers on the outer tops ----------
for i, s in ipairs({
	{ -1, 40 },
	{ 1, 40 },
	{ -1, 400 },
	{ 1, 560 },
	{ -1, 820 },
	{ 1, 980 },
	{ -1, 1240 },
	{ 1, 1400 },
}) do
	blink(put("WallTower", s[1] * 82, OUTER + 0.6, at(s[2]), (i % 2) * 45, i <= 2 and 1.3 or 1, "Towers"))
end

-- ---------- 1. the royal road (lane walks): ice knights, braziers ----------
for k = 0, 5 do
	local side = k % 2 == 0 and -1 or 1
	local d = 150 + k * 260
	put("Hero_IceKnight", side * 34, F + 1.2, at(d), faceLane(side) + HERO, 1.5, "Knights")
	put("Hero_IceKnight", -side * 34, F + 1.2, at(d + 130), faceLane(-side) + HERO, 1.5, "Knights")
end
for k = 0, 11 do
	local side = k % 2 == 0 and 1 or -1
	blink(put("Brazier", side * 34, F + 1.2, at(80 + k * 140), 0, 1.4, "Braziers"))
end

-- ---------- 2. the royal fair on the tops: treasure, ice gardens, crystal fields, pavilions ----------
for _, s in ipairs({ { -1, 210 }, { 1, 470 }, { -1, 760 }, { 1, 1060 }, { -1, 1330 } }) do
	put("TreasurePile", s[1] * 55, INNER + 0.6, at(s[2]), faceLane(s[1]) + rng:NextNumber(-20, 20), 1.6, "Treasure")
end
for _, s in ipairs({
	{ 1, 120 },
	{ -1, 330 },
	{ 1, 640 },
	{ -1, 930 },
	{ 1, 1200 },
	{ -1, 1480 },
	{ 1, 1560 },
	{ -1, 60 },
}) do
	put("IceTopiary", s[1] * 56, INNER + 0.6, at(s[2]), 0, 1.6, "Gardens")
end
for i, s in ipairs({
	{ -150, 230 },
	{ 150, 300 },
	{ -120, 600 },
	{ 160, 760 },
	{ -150, 1050 },
	{ 120, 1150 },
	{ -110, 1500 },
	{ 150, 1620 },
	{ 62, 820 },
	{ -62, 1100 },
}) do
	put(
		"AuroraCrystal",
		s[1],
		(math.abs(s[1]) < 70 and INNER or OUTER) + 0.6,
		at(s[2]),
		rng:NextNumber(0, 360),
		i <= 8 and 2.6 or 1.6,
		"Crystals"
	)
end
for _, s in ipairs({ { -130, 150, 1.6 }, { -140, 720, 1.4 }, { 140, 1300, 1.5 }, { -150, 1330, 1.8 } }) do
	blink(put("Pavilion", s[1], OUTER + 0.6, at(s[2]), rng:NextNumber(-25, 25), s[3], "Pavilions"))
end

-- ---------- the royal sleighs: along the right outer top between two towers (the loop seam hides in them) ----------
local SL_X, SD0, SD1 = 120, 330, 1320
for _, dd in ipairs({ SD0, SD1 }) do
	blink(put("WallTower", SL_X, OUTER + 0.6, at(dd), 45, 2.1, "Towers"))
end
local road = PL.folder("RoyalRoad")
part(road, 30, 0.3, SD1 - SD0, SL_X, OUTER + 0.75, at((SD0 + SD1) / 2), P.navy, { face = true })
for _, sx in ipairs({ -1, 1 }) do
	part(road, 1.2, 0.3, SD1 - SD0, SL_X + sx * 15.6, OUTER + 0.85, at((SD0 + SD1) / 2), P.gold, { face = true })
end
local TLEN = SD1 - SD0
for t, ph in ipairs({ 30, TLEN / 2 + 30 }) do
	local m = put("Hero_RoyalSleigh", SL_X, OUTER + 0.9, at(SD0 + ph), HERO, 1.7, "Sleighs")
	m.WorldPivot = CFrame.new(m:GetPivot().Position) -- the track runs along the world -Z (down the lane)
	m.Name = "Sleigh" .. t
	m:SetAttribute("TrackLength", TLEN)
	m:SetAttribute("TrackSpeed", 22)
	m:SetAttribute("TrackPhase", ph)
	atomic(m)
	CollectionService:AddTag(m, "StormTrack")
end

-- ---------- 3. the Aurora Castle at the end of the lane, its turning crown ----------
local CASTLE_SCALE = 2.6
local CASTLE_D = LEN + 64 -- its front wall stands just past the zone end; the lane runs into its gate
local castle = put("Hero_AuroraCastle", 0, F, at(CASTLE_D), HERO + 180, CASTLE_SCALE, "Hero")
local crown = castle:FindFirstChild("Crown")
spin(crown, "Y", 16)
-- the castle square: a snow-stone apron and a gold-edged royal plaza in front of the gate
local plaza = PL.folder("Plazas")
part(plaza, 260, 0.6, 150, 0, F - 0.1, at(CASTLE_D), P.stone)
part(plaza, 56, 0.2, 60, 0, F + 0.3, at(LEN + 4), P.gold, { face = true })
part(plaza, 52, 0.2, 56, 0, F + 0.5, at(LEN + 4), C(70, 92, 180), { face = true })
-- plazas under the pavilions and along the sleigh road ends
for _, s in ipairs({ { -130, 150, 1.6 }, { -140, 720, 1.4 }, { 140, 1300, 1.5 }, { -150, 1330, 1.8 } }) do
	local disc =
		part(plaza, 0.2, 34 * s[3], 34 * s[3], s[1], OUTER + 0.7, at(s[2]), P.gold, { face = true }, L.R(0, 0, 90))
	disc.Shape = Enum.PartType.Cylinder
end
for side = -1, 1, 2 do
	part(plaza, 10, 0.2, LEN - 8, side * 84, OUTER + 0.7, MID, C(200, 212, 238), { face = true })
end

-- ---------- ice dragons circling: two over the walls, two round the castle crown ----------
local dragons = PL.folder("Dragons")
local function flight(center, radius, n, speed, scale, bank, phase)
	local ring = Instance.new("Model")
	ring.Name = "DragonFlight"
	ring.Parent = dragons
	ring.WorldPivot = CFrame.new(center)
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n + phase
		local pos = center + Vector3.new(radius * math.cos(a), 0, radius * math.sin(a))
		-- fly along the circle's tangent (counter-clockwise seen from above for a negative speed), banked inward
		local dir = Vector3.new(-math.sin(a), 0, math.cos(a)) * (speed < 0 and 1 or -1)
		local d = kit.Hero_IceDragon:Clone()
		d:ScaleTo(scale)
		local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad(HERO), 0)
		d:PivotTo(cf * CFrame.Angles(0, 0, math.rad(bank * (speed < 0 and 1 or -1))))
		d.Parent = ring
	end
	ring:SetAttribute("OrbitAxis", "Y")
	ring:SetAttribute("OrbitSpeed", speed)
	ring:SetAttribute("OrbitBob", 5)
	ring:SetAttribute("OrbitBobSeconds", 5.5)
	atomic(ring)
	CollectionService:AddTag(ring, "StormOrbit")
end
flight(Vector3.new(-125, OUTER + 85, at(520)), 60, 1, 14, 2.2, 14, 0)
flight(Vector3.new(125, OUTER + 105, at(1020)), 70, 2, -12, 2.4, 14, 0.4)
local castleTop = castle:GetBoundingBox()
flight(Vector3.new(0, F + 210, at(CASTLE_D)), 150, 2, 10, 3, 18, 1.2)

-- ---------- aurora curtains in the sky (brick ribbons: StormAurora waves them and drifts their colours) ----------
local sky = PL.folder("Aurora")
local AUR = { P.neonA, P.neonC, P.neonV, P.neonP }
local function curtain(origin, dirYaw, slabs, step, height, sway, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = sky
	local base = CFrame.new(origin) * CFrame.Angles(0, math.rad(dirYaw), 0)
	m.WorldPivot = base
	for k = 0, slabs - 1 do
		-- a smooth fold: the curtain sways sideways, its hem rises and falls, the light fades upward from a bright hem
		local u = k / (slabs - 1)
		local off = sway * math.sin(u * math.pi * 2.4)
		local h = height * (0.7 + 0.3 * math.sin(u * math.pi * 3.1 + 0.6))
		local hem = 10 * math.sin(u * math.pi * 1.7)
		local x = u * 3
		local i = math.min(math.floor(x), 2)
		local col = AUR[i + 1]:Lerp(AUR[i + 2], x - i)
		local cf = base * CFrame.new(k * step, hem, off)
		local glow = part(m, step + 1.2, 4, 1.4, cf.X, cf.Y + 2, cf.Z, col, { neon = true }, cf.Rotation)
		glow.Transparency = 0.15
		glow.Name = "Ribbon"
		local body = part(m, step + 1.2, h, 1, cf.X, cf.Y + 4 + h / 2, cf.Z, col, { neon = true }, cf.Rotation)
		body.Transparency = 0.68
		body.Name = "Ribbon"
	end
	m:SetAttribute("AuroraHeight", 8)
	m:SetAttribute("AuroraSeconds", 8)
	m:SetAttribute("AuroraWave", slabs * step * 0.7)
	atomic(m)
	CollectionService:AddTag(m, "StormAurora")
end
-- along the walls high over the outer tops (local X = down the lane), then across the sky behind the castle
curtain(Vector3.new(-200, OUTER + 170, at(100)), 90, 18, 16, 60, 30, "AuroraLeft")
curtain(Vector3.new(210, OUTER + 190, at(520)), 90, 18, 16, 66, 34, "AuroraRight")
curtain(Vector3.new(-210, OUTER + 200, at(1000)), 90, 16, 16, 60, 30, "AuroraLeft2")
curtain(Vector3.new(-280, F + 330, at(LEN + 260)), 0, 28, 20, 90, 50, "AuroraCrown")

-- ---------- Gate (at the zone front): the castle gatehouse: two towers, a battlement bridge, a hanging crown ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local gateLamps = {}
local TOP = F + 44
for side = -1, 1, 2 do
	local x = side * 36
	L.B(12, 2, 12, x, F + 1, GATE_Z, P.stone)
	L.B(10, TOP - F - 2, 10, x, (F + 2 + TOP) / 2, GATE_Z, P.white)
	for _, y in ipairs({ F + 12, F + 26 }) do
		L.B(10.6, 1.2, 10.6, x, y, GATE_Z, P.stone)
	end
	L.B(12, 1.6, 12, x, TOP + 0.8, GATE_Z, P.gold)
	for k = 0, 3 do
		local s = 11 - k * 2.4
		L.B(s, 3, s, x, TOP + 3.1 + k * 3, GATE_Z, k % 2 == 0 and P.navy or P.deep, nil, L.R(0, 45, 0))
	end
	L.B(0.8, 4, 0.8, x, TOP + 16, GATE_Z, P.gold)
	local lp = L.B(2.4, 2.4, 2.4, x, TOP + 19, GATE_Z, P.neonC, { neon = true }, L.R(45, 0, 45))
	lp.Name = "Lamp"
	CollectionService:AddTag(lp, "StormBlink")
	table.insert(gateLamps, lp)
	-- an arrow slit glowing on the lane side
	L.B(0.4, 4, 1.4, x - side * 5.05, F + 20, GATE_Z, P.neonW, { neon = true })
	-- a long banner down each tower's front
	L.B(6, 14, 0.4, x, F + 30, GATE_Z + 5.2, P.navy)
	L.B(1.2, 14, 0.5, x, F + 30, GATE_Z + 5.25, P.gold)
	L.W(6, 3, 0.4, x, F + 21.5, GATE_Z + 5.2, P.navy, nil, L.R(0, 0, 180))
end
-- the battlement bridge between the towers, merlons on top, portcullis teeth below
L.B(62, 6, 8, 0, TOP - 3, GATE_Z, P.white)
L.B(62.4, 1.2, 8.4, 0, TOP - 6.6, GATE_Z, P.gold)
for k = 0, 6 do
	L.B(4, 3, 8.2, -24 + k * 8, TOP + 1.5, GATE_Z, P.white)
end
for k = 0, 9 do
	L.W(1.4, 3, 1.4, -18 + k * 4, TOP - 8.7, GATE_Z, P.gold, nil, L.R(180, 0, 0))
end
-- the royal crown hanging from the bridge, turning slowly
local crownM = Instance.new("Model")
crownM.Name = "GateCrown"
crownM.Parent = gate
L.cur = crownM
local CC = Vector3.new(0, TOP - 16, GATE_Z)
L.B(0.4, 6, 0.4, 0, TOP - 10.5, GATE_Z, P.gold)
L.B(7, 2.4, 7, CC.X, CC.Y, CC.Z, P.gold)
for k = 0, 4 do
	local a = math.rad(k * 72)
	L.W(
		1.6,
		2.6,
		1.2,
		CC.X + 3.3 * math.cos(a),
		CC.Y + 2.5,
		CC.Z + 3.3 * math.sin(a),
		P.gold,
		nil,
		L.R(0, -k * 72 + 90, 0)
	)
	L.B(
		1,
		1,
		1,
		CC.X + 3.6 * math.cos(a),
		CC.Y,
		CC.Z + 3.6 * math.sin(a),
		AUR[k % 4 + 1],
		{ neon = true },
		L.R(45, 45, 0)
	)
end
local crownGem = L.B(2.2, 2.2, 2.2, CC.X, CC.Y + 2.8, CC.Z, P.neonC, { neon = true }, L.R(45, 0, 45))
L.cur = gate
crownM.WorldPivot = CFrame.new(CC)
spin(crownM, "Y", 30)
L.cur = nil

-- ---------- Ground: stone parapet walks over the 12-stud gaps, a royal carpet, crown medallions, snow ----------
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
	L.B(11.4, 0.8, glen, side * 34, F + 0.8, MID - 0.5, P.stone)
	L.B(0.8, 1.4, glen, side * 28.5, F + 1.1, MID - 0.5, P.gold)
	L.B(1, 0.1, glen, side * 34, F + 1.25, MID - 0.5, P.white, { face = true })
end
-- the royal carpet down the lane centre (flat, painted: never in the way)
L.B(18, 0.1, glen, 0, F + 0.05, MID - 0.5, C(46, 60, 140), { face = true })
for _, sx in ipairs({ -1, 1 }) do
	L.B(1.2, 0.1, glen, sx * 9.6, F + 0.06, MID - 0.5, P.gold, { face = true })
end
-- crown medallions on the carpet
for _, dd in ipairs({ 300, 860, 1420 }) do
	local c = Vector3.new(0, F + 0.12, at(dd))
	if not nearCross(c.Z, 22) then
		for k = 0, 11 do
			local a = math.rad(k * 30)
			local cf = CFrame.new(c + Vector3.new(14 * math.cos(a), (k % 2) * 0.05, 14 * math.sin(a)))
				* L.R(0, -k * 30, 0)
			L.B(1.4, 0.1, 7.6, cf.X, cf.Y, cf.Z, P.gold, { face = true }, cf.Rotation)
		end
		for k = 0, 4 do -- the crown's points
			local cf = CFrame.new(c + Vector3.new(-6 + k * 3, 0.1, 1.6))
			L.B(1.6, 0.1, 5 + (k % 2) * 2, cf.X, cf.Y, cf.Z - (k % 2), AUR[k % 4 + 1], { face = true })
		end
		L.B(14, 0.1, 2.4, c.X, c.Y + 0.15, c.Z + 4.4, P.gold, { face = true })
	end
end
-- snow drifts along the lane edges
for side = -1, 1, 2 do
	local d = 40 + (side > 0 and 45 or 0)
	while d < LEN - 20 do
		if not nearCross(at(d), 12) then
			local cf = CFrame.new(side * 24, F + 0.15, at(d)) * L.R(0, rng:NextNumber(-8, 8), 0)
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
		Lifetime = NumberRange.new(0.8, 1.6),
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
-- royal fireworks: two launchers beside the castle (|x| >= 150: a burst never reaches the lane)
for _, s in ipairs({ { -165, LEN - 60, 150 }, { 170, LEN - 140, 165 } }) do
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
	light(fw, P.neonW, 140, 0)
	CollectionService:AddTag(fw, "StormFirework")
end
-- the castle crown: a cyan glow and rainbow glints
local ccf, csize = crown:GetBoundingBox()
local crownFx = fxPart("CrownGlints", csize, ccf.Position, crown)
light(crownFx, P.neonC, 90, 3)
sparkle(
	crownFx,
	ColorSequence.new({
		ColorSequenceKeypoint.new(0, P.neonA),
		ColorSequenceKeypoint.new(0.5, P.neonC),
		ColorSequenceKeypoint.new(1, P.neonV),
	}),
	10,
	5,
	true
)
-- the castle gate: a warm light spilling out on the plaza
local _, cs = castle:GetBoundingBox()
light(fxPart("GateGlow", Vector3.new(2, 2, 2), Vector3.new(0, F + 20, at(LEN + 6)), fx), P.neonW, 60, 2.2)
-- the zone gate: cyan lights on the tower gems, glints round the hanging crown
for _, lp in ipairs(gateLamps) do
	light(lp, P.neonC, 30, 1.6)
end
sparkle(crownGem, ColorSequence.new(P.neonC, P.neonV), 6, 2.2, false)
-- embers from the two braziers nearest the gate
local braziers = PL.props:FindFirstChild("Braziers")
for i = 1, 2 do
	local b = braziers and braziers:GetChildren()[i]
	local flame = b and b:FindFirstChild("Lamp")
	if flame then
		emitter(flame, {
			Name = "Embers",
			Texture = SPARKLE,
			Color = ColorSequence.new(P.neonW, C(255, 120, 40)),
			LightEmission = 1,
			LightInfluence = 0,
			Rate = 5,
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(3, 6),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(20, 20),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
		})
	end
end
-- treasure glints on the first chest, frost sparkles over the first crystal field
local tr = PL.props:FindFirstChild("Treasure")
if tr and tr:GetChildren()[1] then
	local cf, size = tr:GetChildren()[1]:GetBoundingBox()
	sparkle(fxPart("TreasureGlints", size, cf.Position, fx), ColorSequence.new(P.gold, P.neonW), 6, 1.4, true)
end
local cr = PL.props:FindFirstChild("Crystals")
if cr and cr:GetChildren()[1] then
	local cf, size = cr:GetChildren()[1]:GetBoundingBox()
	sparkle(fxPart("CrystalGlints", size * 1.4, cf.Position, fx), ColorSequence.new(P.neonA, P.neonC), 8, 2, true)
end
local _ = castleTop
local _ = cs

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
L.trim(PL.props, 1500, { "Gardens", "Crystals", "Treasure" })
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
	game:GetService("ChangeHistoryService"):SetWaypoint("Build Aurora Kingdom zone")
	local report = ("AuroraKingdom: props %d (%s), gate %d, ground %d, walls %d parts; emitters %d, lights %d; zfix passes %s"):format(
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
