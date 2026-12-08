-- Frozen Harbor (zone 16): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.FrozenHarbor from the kit in
-- ServerStorage.MapKit.FrozenHarbor (built first by the kit scripts in this folder, see build.sh). Idempotent: clears and
-- refills only Props / Gate / Ground. The template left this zone with no walls and a floor only 56 studs wide: the
-- lane walls (WallSegments, the same 30 / 105-stud inner / outer blocks as zones 14-15, three studs lower like the
-- floor) and the front step (Wall) are created ONLY when missing, never rebuilt or moved; the 12-stud gap between the
-- floor edge and the walls becomes the wooden docks (Ground). FloorSegments are never touched, the biome folder never
-- deleted.
-- Moving parts (client, Controllers/Biomes/StormMotion, near the camera only, never under ReducedMotion): StormSpin (the
-- lighthouse beams, gull rings), StormSwing (buoys rocking in the ice, crane nets, the gate's ship wheel), StormBob
-- (narwhals breaching out of ice holes and diving back), StormBlink (dock and buoy lanterns).
-- Run in Studio Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/biomes/FrozenHarbor/Build.luau
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "FrozenHarbor"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(kit and kit:FindFirstChild("Gull") and kit:FindFirstChild("Hero_Lighthouse"), "build the kit first (build.sh)")

local C = L.C
local P = {
	navy = C(34, 58, 108),
	deepnavy = C(22, 34, 70),
	stone = C(58, 74, 110),
	stoneOuter = C(48, 62, 96),
	white = C(244, 247, 252),
	snow = C(232, 240, 250),
	ice = C(190, 224, 246),
	yellow = C(255, 198, 58),
	wood = C(152, 112, 78),
	darkwood = C(104, 74, 54),
	red = C(206, 60, 58),
	black = C(36, 38, 50),
	grey = C(150, 158, 176),
	rope = C(214, 186, 132),
	neon = C(255, 214, 110),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1616)
local biome = workspace.Biomes[BIOME]
biome:SetAttribute(
	"Theme",
	"A northern fishing harbour frozen into the sea ice at dusk (Lofoten rorbuer, Svalbard, a lighthouse, narwhals)"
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
			wallPart(seg, 30, 42, 24, side * 55, bottom + 21, z, P.stone)
			wallPart(seg, 105, 77, 24, side * 122.5, bottom + 38.5, z, P.stoneOuter)
		end
		seg.Parent = ws
	end
	ws.Parent = biome
end
if not biome:FindFirstChild("Wall") then
	wallPart(biome, 80, 3, 10, 0, floorTop + 0.5, frontZ + 5, P.stone)
end

local PL = L.placer(BIOME)
local I = PL.I
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-59.5), zone front (-5210), zone end (-6290)
local INNER, OUTER = I.inner, I.outer -- wall tops (-18.5, 16.5)
local LEN, MID = Z0 - Z1, (Z0 + Z1) / 2

local function put(name, x, y, z, yaw, scale, fold)
	return PL.place(name, Vector3.new(x, y, z), yaw or 0, scale or 1, fold, 1, true)
end
local function at(d)
	return Z0 - d
end
local function spin(m, axis, speed)
	m:SetAttribute("SpinAxis", axis)
	m:SetAttribute("SpinSpeed", speed)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormSpin")
end
local function swing(m, axis, angle, seconds, phase)
	m:SetAttribute("SwingAxis", axis)
	m:SetAttribute("SwingAngle", angle)
	m:SetAttribute("SwingSeconds", seconds)
	m:SetAttribute("SwingPhase", phase or rng:NextNumber())
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormSwing")
end
local function bob(m, height, seconds, phase, duty, tilt, travel)
	m:SetAttribute("BobHeight", height)
	m:SetAttribute("BobSeconds", seconds)
	m:SetAttribute("BobPhase", phase)
	m:SetAttribute("BobDuty", duty)
	m:SetAttribute("BobTilt", tilt)
	m:SetAttribute("BobTravel", travel)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormBob")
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
local function wedge(fold, sx, sy, sz, x, y, z, col, f, rot)
	local p = L.W(sx, sy, sz, x, y, z, col, f, rot)
	p.Parent = fold
	return p
end

-- ---------- the quay walls: snow-capped stone with icicles, tyre fenders and lit boathouse arches ----------
local quay = PL.folder("Quay")
for side = -1, 1, 2 do
	-- wooden dock deck on the inner wall top, a snow sheet on the outer wall top, a white snow lip on both edges
	part(quay, 30, 0.6, LEN, side * 55, INNER + 0.3, MID, P.wood)
	part(quay, 105, 0.6, LEN, side * 122.5, OUTER + 0.3, MID, P.snow)
	part(quay, 2.4, 1.2, LEN, side * 41.2, INNER + 0.6, MID, P.white)
	part(quay, 2.4, 1.2, LEN, side * 71.2, OUTER + 0.6, MID, P.white)
	for _, x in ipairs({ 47, 54, 61 }) do
		part(quay, 0.3, 0.1, LEN, side * x, INNER + 0.65, MID, P.darkwood, { face = true })
	end
	-- darker stone courses along the lane face
	part(quay, 0.6, 2, LEN, side * 39.8, F + 12, MID, P.deepnavy)
	part(quay, 0.6, 2, LEN, side * 69.8, INNER + 14, MID, P.deepnavy)
	local d = 12
	while d < LEN - 6 do
		local z = at(d)
		local ic = L.W(1.2, 3 + rng:NextNumber(0, 2.5), 6, side * 39.6, INNER - 2.4, z, P.ice, nil, L.R(180, 0, 0))
		ic.Parent = quay
		d += 30
	end
	d = 30
	while d < LEN - 20 do
		local z = at(d)
		-- a boathouse arch: dark recess, white frame, a warm lamp above it
		part(quay, 0.5, 15, 12, side * 39.8, F + 7.5, z, P.deepnavy)
		part(quay, 0.4, 1.2, 14, side * 39.6, F + 15.6, z, P.white)
		local win = part(quay, 0.3, 5, 8, side * 39.5, F + 9, z, P.neon, { neon = true })
		win.Name = "Window"
		part(quay, 0.35, 5.4, 0.6, side * 39.45, F + 9, z, P.deepnavy)
		local lampPart = part(quay, 0.6, 1.6, 1.6, side * 39.5, F + 18, z, P.neon, { neon = true })
		lampPart.Name = "Lamp"
		CollectionService:AddTag(lampPart, "StormBlink")
		-- tyre fenders between the arches
		part(quay, 1.2, 3.4, 3.4, side * 39.4, F + 5, z - 36, P.black)
		d += 72
	end
end

-- the upper (outer) wall faces over the inner tops: a row of coloured harbour houses with lit windows
local town = PL.folder("Town")
local HOUSE = { P.navy, P.yellow, P.white, P.red }
for side = -1, 1, 2 do
	local d, k = 18, side > 0 and 1 or 2
	while d < LEN - 18 do
		local z = at(d)
		local col = HOUSE[k % #HOUSE + 1]
		local h = 20 + (k % 3) * 4
		part(town, 0.8, h, 26, side * 69.6, INNER + h / 2, z, col)
		wedge(town, 0.8, 8, 13, side * 69.6, INNER + h + 4, z - 6.5, col, nil, L.R(0, 0, 0))
		wedge(town, 0.8, 8, 13, side * 69.6, INNER + h + 4, z + 6.5, col, nil, L.R(0, 180, 0))
		for _, dz in ipairs({ -6, 6 }) do
			local w = part(town, 0.4, 4, 4, side * 69.1, INNER + h - 7, z + dz, P.neon, { neon = true })
			w.Name = "Window"
		end
		d += 44
		k += 1
	end
end

-- ---------- 1. the fishing pier (d 20..330): fish huts, drying racks, crab traps, buoys frozen in the ice ----------
local HUTS = { "FishHutNavy", "FishHutYellow", "FishHutRed" }
for i, s in ipairs({ { -1, 40 }, { 1, 70 }, { -1, 135 }, { 1, 170 }, { -1, 240 }, { 1, 290 }, { -1, 860 }, { 1, 1010 } }) do
	put(HUTS[i % #HUTS + 1], s[1] * 54, INNER, at(s[2]), faceLane(s[1]) + rng:NextNumber(-8, 8), 1.15, "Huts")
end
for _, s in ipairs({ { 1, 115 }, { -1, 190 }, { 1, 950 } }) do
	put("FishRack", s[1] * 56, INNER, at(s[2]), faceLane(s[1]), 1.1, "Huts")
end
for _, s in ipairs({ { -1, 90 }, { 1, 225 }, { -1, 300 }, { 1, 640 }, { -1, 905 }, { 1, 1050 } }) do
	put("CrabTraps", s[1] * 47, INNER, at(s[2]), rng:NextNumber(0, 360), 1.2, "Traps")
end
for i, s in ipairs({
	{ -1, 60 },
	{ 1, 150 },
	{ -1, 260 },
	{ 1, 340 },
	{ -1, 430 },
	{ 1, 520 },
	{ -1, 600 },
	{ 1, 720 },
	{ -1, 800 },
}) do
	local b =
		put(i % 2 == 0 and "BuoyRed" or "BuoyYellow", s[1] * 23, F, at(s[2]), rng:NextNumber(0, 360), 1.1, "Buoys")
	swing(b, i % 2 == 0 and "X" or "Z", 6, 3 + rng:NextNumber(0, 1.5))
	blink(b)
end
-- dock lanterns on the floor-level docks
for side = -1, 1, 2 do
	local d = side < 0 and 50 or 110
	while d < LEN - 30 do
		blink(put("DockLamp", side * 36.5, F + 1.2, at(d), faceLane(side), 1, "Lamps"))
		d += 120
	end
end

-- ---------- 2. ice fishing (d 330..640): polar bears at holes, the narwhals breaching on the outer ice ----------
for i, s in ipairs({ { -1, 380 }, { 1, 470 }, { -1, 560 } }) do
	put("Hero_FisherBear", s[1] * 21.5, F, at(s[2]), 0, 1.25, "Hero")
	if i == 2 then
		put("CargoPile", s[1] * 33, F + 1.2, at(s[2] + 30), rng:NextNumber(0, 360), 1, "Cargo")
	end
end
local holes = {}
local function narwhal(x, d, phase)
	local z = at(d)
	local h = PL.folder("Hero")
	-- the ice hole: open dark water ringed by broken ice
	part(h, 24, 0.3, 40, x, OUTER + 0.75, z, P.deepnavy)
	part(h, 30, 0.2, 30, x, OUTER + 0.7, z, P.deepnavy, nil, L.R(0, 45, 0))
	for k = 0, 7 do
		local a = math.rad(k * 45 + 10)
		local cf = CFrame.new(x + 16 * math.cos(a), OUTER + 1.2, z + 22 * math.sin(a))
			* L.R(rng:NextNumber(-12, 12), k * 37, 0)
		part(h, 7, 1.6, 4.5, cf.X, cf.Y, cf.Z, k % 2 == 0 and P.white or P.ice, nil, cf.Rotation)
	end
	local m = put("Hero_Narwhal", x, OUTER, z, 0, 1.45, "Hero")
	local cf, size = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(cf.Position)
	-- built pose: hidden inside the outer wall under the hole, nose toward -Z
	m:PivotTo(CFrame.new(x, OUTER - 34, z + 14))
	bob(m, 100, 11, phase, 0.4, 48, 40)
	table.insert(holes, Vector3.new(x, OUTER + 1, z))
	return m, size
end
narwhal(108, 420, 0)
narwhal(-112, 690, 0.5)

-- ---------- 3. the cargo wharf (d 640..1060): cranes swinging fish nets, cargo, anchors ----------
for i, s in ipairs({ { -1, 680 }, { 1, 760 }, { -1, 840 }, { 1, 920 } }) do
	local crane = put("HarbourCrane", s[1] * 56, INNER, at(s[2]), s[1] < 0 and 180 or 0, 1.1, "Cranes")
	swing(crane:FindFirstChild("Load"), "X", 7, 3.4 + i * 0.3)
end
for _, s in ipairs({ { 1, 700 }, { -1, 760 }, { 1, 870 }, { -1, 980 }, { -1, 40 } }) do
	put("CargoPile", s[1] * 50, INNER, at(s[2]), rng:NextNumber(0, 360), 1.2, "Cargo")
end
for _, s in ipairs({ { 1, 610 }, { -1, 940 }, { 1, 1060 } }) do
	put("Anchor", s[1] * 33.5, F + 1.2, at(s[2]), faceLane(s[1]) + 90, 1, "Cargo")
end

-- ---------- outer tops: the frozen ship, warehouses, icebergs, the lighthouse ----------
local ship = put("Hero_FrozenShip", -112, OUTER - 6.5, at(230), 0, 2.6, "Hero") -- sunk to the waterline
ship:PivotTo(ship:GetPivot() * L.R(0, 0, -4)) -- listing in the ice
for _, s in ipairs({
	{ 1, 80, "WarehouseNavy" },
	{ 1, 170, "WarehouseWhite" },
	{ 1, 260, "WarehouseYellow" },
	{ -1, 800, "WarehouseYellow" },
	{ -1, 880, "WarehouseNavy" },
	{ -1, 970, "WarehouseWhite" },
	{ 1, 640, "WarehouseNavy" },
}) do
	put(s[3], s[1] * 96, OUTER + 0.6, at(s[2]), faceLane(s[1]), 1.15, "Warehouses")
end
local bergs = PL.folder("Icebergs")
local function iceberg(x, z, s)
	for k = 1, 5 do
		local cf = CFrame.new(x + rng:NextNumber(-8, 8) * s, OUTER + 3 * s + k * 2.5 * s, z + rng:NextNumber(-8, 8) * s)
			* L.R(rng:NextNumber(-20, 20), rng:NextNumber(0, 360), rng:NextNumber(-20, 20))
		local sz = (14 - k * 2) * s
		part(bergs, sz, sz * 1.1, sz, cf.X, cf.Y, cf.Z, k % 2 == 0 and P.white or P.ice, nil, cf.Rotation)
	end
end
iceberg(150, at(470), 1.4)
iceberg(-150, at(470), 1.2)
iceberg(155, at(760), 1.6)
iceberg(-150, at(1050), 1.5)
iceberg(150, at(1060), 1.1)

-- the landmark: the lighthouse on its rock islet, its two beams sweep over the harbour
local LH = Vector3.new(124, OUTER + 0.3, at(960))
local lighthouse = put("Hero_Lighthouse", LH.X, LH.Y, LH.Z, 90, 3.6, "Hero")
local beam = lighthouse:FindFirstChild("Beam")
spin(beam, "Y", 26)
local lamp = beam:GetPivot().Position

-- gulls circling over the ship's masts and the lighthouse
local function gullRing(center, radius, n, speed)
	local ring = Instance.new("Model")
	ring.Name = "GullRing"
	ring.Parent = PL.folder("Gulls")
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		local g = kit.Gull:Clone()
		g:ScaleTo(1.6)
		local pos = center + Vector3.new(radius * math.cos(a), rng:NextNumber(-5, 5), radius * math.sin(a))
		-- fly tangentially (counter-clockwise seen from above matches a positive Y spin)
		g:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(math.sin(a), 0, -math.cos(a))) * L.R(0, 0, 14))
		for _, p in ipairs(g:GetChildren()) do
			p.Parent = ring
		end
		g:Destroy()
	end
	ring.WorldPivot = CFrame.new(center)
	spin(ring, "Y", speed)
	return ring
end
gullRing(ship:GetPivot().Position + Vector3.new(0, 112, 10), 34, 5, 22)
gullRing(lamp + Vector3.new(0, 34, 0), 46, 5, -18)

-- ---------- Gate (at the zone front): two snow-capped quay towers with big lanterns, a timber beam, flags, a ship's wheel ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local BY = F + 44
local gateLamps = {}
for side = -1, 1, 2 do
	local x = side * 34
	L.B(9, 42, 9, x, F + 21, GATE_Z, P.stone)
	L.B(10, 2, 10, x, F + 5, GATE_Z, P.deepnavy)
	L.B(9.6, 1.4, 9.6, x, F + 30, GATE_Z, P.deepnavy)
	L.B(10.4, 1.6, 10.4, x, F + 42.6, GATE_Z, P.white)
	L.W(10.4, 1.2, 3, x, F + 41.6, GATE_Z - 6.2, P.ice, nil, L.R(180, 0, 0))
	-- the lantern on top
	L.B(5, 1, 5, x, F + 44, GATE_Z, P.black)
	for _, dx in ipairs({ -2, 2 }) do
		for _, dz in ipairs({ -2, 2 }) do
			L.B(0.6, 5, 0.6, x + dx, F + 47, GATE_Z + dz, P.black)
		end
	end
	local lp = L.B(3.4, 4.4, 3.4, x, F + 47, GATE_Z, P.neon, { neon = true })
	lp.Name = "Lamp"
	CollectionService:AddTag(lp, "StormBlink")
	table.insert(gateLamps, lp)
	L.W(5.6, 2.4, 2.8, x, F + 50.7, GATE_Z - 1.4, P.navy)
	L.W(5.6, 2.4, 2.8, x, F + 50.7, GATE_Z + 1.4, P.navy, nil, L.R(0, 180, 0))
	-- a life ring on the tower face
	L.B(4.4, 4.4, 0.8, x - side * 0.2, F + 22, GATE_Z - 4.8, P.red)
	L.B(2.2, 2.2, 0.9, x - side * 0.2, F + 22, GATE_Z - 4.8, P.stone)
	L.B(4.6, 1, 0.9, x - side * 0.2, F + 22, GATE_Z - 4.85, P.white)
end
-- the timber beam across, hung with signal flags on a rope
L.B(78, 3, 3, 0, BY - 6, GATE_Z, P.darkwood)
L.B(78.4, 0.8, 3.4, 0, BY - 4.2, GATE_Z, P.white)
local FLAGS = { P.yellow, P.navy, P.white, P.red }
for k = -5, 5 do
	if k ~= 0 then
		local x = k * 5.6
		local y = BY - 9 + math.abs(k) * 0.25
		L.B(3, 3.4, 0.3, x, y, GATE_Z - 1.8, FLAGS[(k + 6) % 4 + 1], nil, L.R(0, 0, 45))
	end
end
L.B(64, 0.3, 0.3, 0, BY - 7.6, GATE_Z - 1.8, P.rope)
-- the ship's wheel standing on the beam (rocks gently)
local wheel = Instance.new("Model")
wheel.Name = "Wheel"
wheel.Parent = gate
L.cur = wheel
local WH = Vector3.new(0, BY + 8.5, GATE_Z)
for k = 0, 7 do
	local cf = CFrame.new(WH) * L.R(0, 0, k * 45) * CFrame.new(0, 7.2, 0)
	L.B(5.8, 1.4, 1.4, cf.X, cf.Y, cf.Z, P.wood, nil, cf.Rotation)
	local sp = CFrame.new(WH) * L.R(0, 0, k * 45 + 22.5) * CFrame.new(0, 6, 0)
	L.B(0.8, 7, 0.8, sp.X, sp.Y, sp.Z, P.darkwood, nil, sp.Rotation)
	local h = CFrame.new(WH) * L.R(0, 0, k * 45 + 22.5) * CFrame.new(0, 10, 0)
	L.B(1, 2.6, 1, h.X, h.Y, h.Z, P.yellow, nil, h.Rotation)
end
L.B(3.6, 3.6, 1.8, WH.X, WH.Y, WH.Z, P.yellow)
L.B(4, 2.4, 4, 0, BY - 2.6, GATE_Z, P.deepnavy)
L.cur = gate
wheel.WorldPivot = CFrame.new(WH)
swing(wheel, "Z", 28, 7, 0)
L.cur = nil

-- ---------- Ground: the wooden docks beside the ice, mooring posts, bollards, ice cracks, snow drifts ----------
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
	L.B(12, 3, glen, side * 34, F - 1.1, MID - 0.5, P.deepnavy)
	for k = 0, 2 do
		L.B(3.8, 0.8, glen, side * (30.6 + k * 4.05), F + 0.8, MID - 0.5, k == 1 and P.darkwood or P.wood)
	end
	local d = 8
	while d < LEN - 4 do
		L.B(1.4, 4, 1.4, side * 28.8, F + 1.2, at(d), P.darkwood)
		L.B(1.6, 0.4, 1.6, side * 28.8, F + 3.4, at(d), P.white)
		d += 24
	end
	d = 44
	while d < LEN - 20 do
		L.B(1.6, 1.4, 1.6, side * 38.4, F + 1.9, at(d), P.black)
		L.B(2.2, 0.5, 2.2, side * 38.4, F + 2.8, at(d), P.black)
		d += 96
	end
end
-- cracks in the harbour ice and wind-blown snow along its edges
for k = 1, 22 do
	local d = 30 + k * 46 + rng:NextNumber(-10, 10)
	if d < LEN - 10 and not nearCross(at(d), 8) then
		local x = rng:NextNumber(-20, 20)
		local cf = CFrame.new(x, F + 0.04, at(d)) * L.R(0, rng:NextNumber(-70, 70), 0)
		L.B(0.5, 0.08, rng:NextNumber(8, 18), cf.X, cf.Y, cf.Z, P.ice, { face = true }, cf.Rotation)
	end
end
for side = -1, 1, 2 do
	local d = 25 + (side > 0 and 40 or 0)
	while d < LEN - 20 do
		if not nearCross(at(d), 12) then
			local cf = CFrame.new(side * 25.5, F + 0.15, at(d)) * L.R(0, rng:NextNumber(-8, 8), 0)
			L.B(4.5, 0.3, rng:NextNumber(10, 22), cf.X, cf.Y, cf.Z, P.white, nil, cf.Rotation)
		end
		d += 80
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
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, size),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Shape = area and Enum.ParticleEmitterShape.Box or Enum.ParticleEmitterShape.Sphere,
		ShapeStyle = area and Enum.ParticleEmitterShapeStyle.Volume or Enum.ParticleEmitterShapeStyle.Surface,
	})
end
local function smoke(parent, rate, size, rise)
	return emitter(parent, {
		Name = "Smoke",
		Color = ColorSequence.new(P.white),
		LightEmission = 0.05,
		Rate = rate,
		Lifetime = NumberRange.new(3, 4.5),
		Speed = NumberRange.new(rise, rise * 1.5),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(14, 14),
		Acceleration = Vector3.new(0, 0.5, -1.5),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 3) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end
local fx = PL.folder("Fx")
local function fxPart(name, size, pos)
	local p = L.B(size.X, size.Y, size.Z, pos.X, pos.Y, pos.Z, P.white)
	p.Name = name
	p.Transparency = 1
	p.Parent = fx
	return p
end
-- the lighthouse: a strong warm lamp and glints around the lantern room
local lampFx = fxPart("LighthouseLamp", Vector3.new(26, 22, 26), lamp)
light(lampFx, P.neon, 60, 3)
sparkle(lampFx, ColorSequence.new(P.neon), 8, 4, true)
-- chimney smoke from three fish huts, a warm glow on two of them
local huts = PL.folder("Huts"):GetChildren()
local smoked = 0
for _, hut in ipairs(huts) do
	local from = hut:FindFirstChild("SmokeFrom", true)
	if from and smoked < 3 then
		smoked += 1
		smoke(from, 3, 2.5, 4)
		if smoked <= 2 then
			light(from, P.neon, 26, 1.2).Parent = hut:FindFirstChild("Window", true) or from
		end
	end
end
-- sea smoke rising from the narwhal holes (cold air over open water)
for _, hpos in ipairs(holes) do
	local p = fxPart("SeaSmoke", Vector3.new(20, 1, 32), hpos)
	local e = smoke(p, 4, 6, 2)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.5, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
end
-- harbour fog drifting low over both docks (outside the lane centre)
for side = -1, 1, 2 do
	local p = fxPart("HarbourFog", Vector3.new(10, 1, LEN - 60), Vector3.new(side * 34, F + 2.5, MID))
	emitter(p, {
		Name = "Fog",
		Color = ColorSequence.new(C(206, 218, 240)),
		LightEmission = 0,
		Rate = 5,
		Lifetime = NumberRange.new(5, 7),
		Speed = NumberRange.new(0.4, 1),
		SpreadAngle = Vector2.new(60, 60),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-8, 8),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 11) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
end
-- the ship's lanterns glow and glint
local shipFx = fxPart("ShipLanterns", Vector3.new(30, 50, 110), ship:GetPivot().Position + Vector3.new(0, 55, 0))
light(shipFx, P.neon, 50, 1.4)
sparkle(shipFx, ColorSequence.new(P.neon), 4, 3, true)
-- the gate lanterns
for _, lp in ipairs(gateLamps) do
	light(lp, P.neon, 26, 1.6)
end
sparkle(gateLamps[1], ColorSequence.new(P.neon), 4, 1.8)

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
L.trim(PL.props, 1500, { "Cargo", "Traps", "Town" })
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build Frozen Harbor zone")
return ("FrozenHarbor: props %d (%s), gate %d, ground %d, walls %d parts; emitters %d, lights %d; zfix passes %s"):format(
	count(PL.props),
	table.concat(per, ", "),
	count(gate),
	count(ground),
	count(biome.WallSegments),
	emitters,
	lights,
	table.concat(passes, ",")
)
