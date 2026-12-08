-- Toy Factory (zone 15): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.ToyFactory from the kit in
-- ServerStorage.MapKit.ToyFactory (built first by the kit scripts in this folder, see build.sh). Idempotent: clears and
-- refills only Props / Gate / Ground. The template left this zone with no walls: the lane walls (WallSegments, the
-- same 30 / 105-stud inner / outer blocks as zone 14, three studs lower like the floor) and the front step (Wall) are
-- created ONLY when missing, never rebuilt or moved; FloorSegments are never touched, the biome folder never deleted.
-- Moving parts (client, Controllers/Biomes/StormMotion, near the camera only, never under ReducedMotion): StormSpin
-- (pyramid tiers, gate cog, press cogs, wind-up keys, spinning tops), StormTrack (the toy train on the left wall top,
-- presents riding the conveyors), StormSwing (rocking horses, waddling robots, crane loads), StormBlink (lamps).
-- Run in Studio Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/biomes/ToyFactory/Build.luau
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "ToyFactory"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(kit and kit:FindFirstChild("Loco") and kit:FindFirstChild("Hero_ToyPyramid"), "build the kit first (build.sh)")

local C = L.C
local P = {
	red = C(214, 50, 54),
	darkred = C(158, 32, 42),
	green = C(38, 140, 82),
	darkgreen = C(28, 96, 60),
	wall = C(46, 122, 78),
	wallOuter = C(36, 100, 64),
	roof = C(30, 84, 56),
	yellow = C(252, 202, 44),
	gold = C(232, 172, 46),
	wood = C(206, 156, 100),
	white = C(246, 240, 228),
	black = C(44, 44, 54),
	steel = C(128, 136, 150),
	glass = C(255, 228, 150),
	neon = C(255, 212, 96),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1515)
local biome = workspace.Biomes[BIOME]
biome:SetAttribute("Theme", "Santa's toy factory on a bright working day (Seiffen wooden toys, a toy train, conveyors)")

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
			wallPart(seg, 30, 42, 24, side * 55, bottom + 21, z, P.wall)
			wallPart(seg, 105, 77, 24, side * 122.5, bottom + 38.5, z, P.wallOuter)
		end
		seg.Parent = ws
	end
	ws.Parent = biome
end
if not biome:FindFirstChild("Wall") then
	wallPart(biome, 80, 3, 10, 0, floorTop + 0.5, frontZ + 5, P.wall)
end

local PL = L.placer(BIOME)
local I = PL.I
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-56.5), zone front (-4130), zone end (-5210)
local INNER, OUTER = I.inner, I.outer -- wall tops (-15.5, 19.5)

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
local function track(m, length, speed, phase)
	m:SetAttribute("TrackLength", length)
	m:SetAttribute("TrackSpeed", speed)
	m:SetAttribute("TrackPhase", phase)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormTrack")
end
local function swing(m, axis, angle, seconds, phase)
	m:SetAttribute("SwingAxis", axis)
	m:SetAttribute("SwingAngle", angle)
	m:SetAttribute("SwingSeconds", seconds)
	m:SetAttribute("SwingPhase", phase or rng:NextNumber())
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormSwing")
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

-- ---------- 1. the assembly hall (d 20..280): two conveyor lines carrying presents from a toy press to a wrapper ----------
local LINES = {
	{ side = -1, from = 30, to = 250, gifts = 9, speed = 9 },
	{ side = 1, from = 50, to = 270, gifts = 9, speed = 8 },
}
local GIFTS = { "GiftRed", "GiftGreen", "GiftYellow", "GiftWhite" }
local machines = {}
for li, line in ipairs(LINES) do
	local x = line.side * 30
	local press = put("ToyPress", x, F, at(line.from), 0, 1, "Machines")
	spin(press:FindFirstChild("Cog"), "X", line.side * 90)
	local wrap = put("WrapMachine", x, F, at(line.to), 0, 1, "Machines")
	blink(wrap)
	table.insert(machines, wrap)
	local len = line.to - line.from
	local belt = len - 14
	local sections = math.floor(belt / 40)
	local start = line.from + 7 + (belt - sections * 40) / 2
	for k = 0, sections - 1 do
		put("Conveyor", x, F, at(start + 20 + k * 40), 0, 1, "Conveyors")
	end
	for k = 0, line.gifts - 1 do
		local phase = (k + 0.5) * len / line.gifts
		-- yaw 0: the presents ride along their own front (-Z), toward the far end
		local g = put(GIFTS[(k + li) % #GIFTS + 1], x, F + 3.7, at(line.from + phase), 0, 1, "Gifts")
		track(g, len, line.speed, phase)
	end
end
-- present piles and block stacks beside the machines
local function pile(x, z, n)
	for k = 1, n do
		local a = math.rad(k * 137)
		local r = k == 1 and 0 or 3.6
		local s = k == 1 and 1.5 or rng:NextNumber(0.9, 1.2)
		local y = (k <= 3) and F or F + 5.6
		if k > 3 then
			r = 1.2
		end
		put(GIFTS[(k % #GIFTS) + 1], x + r * math.cos(a), y, z + r * math.sin(a), rng:NextNumber(0, 90), s, "Piles")
	end
end
pile(-22, at(268), 4)
pile(22, at(32), 4)
put("ToyBlockStack", 33, F, at(150), rng:NextNumber(0, 360), 1, "Blocks")
put("ToyBlockTower", -34, F, at(285), rng:NextNumber(0, 360), 1, "Blocks")

-- ---------- 2. the toy testing floor (d 300..640): wind-up robots, rocking horses, spinning tops, block towers ----------
for i, d in ipairs({ 330, 460, 590 }) do
	local robot = put("Hero_WindUpRobot", -30, F, at(d), faceLane(-1) + rng:NextNumber(-20, 20), 1.15, "Toys")
	spin(robot:FindFirstChild("Rotor"), "Z", 160 + i * 20)
	swing(robot, "Z", 4, 1.1)
	local top = put(i % 2 == 0 and "SpinningTopGreen" or "SpinningTop", -24, F, at(d + 55), 0, 1.4, "Toys")
	spin(top, "Y", 240)
end
for i, d in ipairs({ 360, 500, 625 }) do
	local horse = put("Hero_RockingHorse", 29, F, at(d), 0, 1.15, "Toys")
	horse.WorldPivot = horse:GetPivot() * CFrame.new(0, 26 * 1.15, 0) -- rock around the runners' arc centre
	swing(horse, "X", 9, 2.4)
	if i < 3 then
		local top = put(i % 2 == 0 and "SpinningTop" or "SpinningTopGreen", 22, F, at(d + 70), 0, 1.2, "Toys")
		spin(top, "Y", 260)
	end
end
put("ToyBlockTower", 35, F, at(430), rng:NextNumber(0, 360), 1.1, "Blocks")
for _, s in ipairs({ { -1, 300 }, { 1, 395 }, { -1, 495 }, { 1, 545 }, { -1, 640 } }) do
	pile(s[1] * 25, at(s[2]), 3)
end
for _, s in ipairs({ { 1, 300, "SpinningTopGreen" }, { -1, 430, "SpinningTop" } }) do
	spin(put(s[3], s[1] * 21, F, at(s[2]), 0, 1, "Toys"), "Y", 280)
end
put("ToyBlockStack", -35, F, at(400), rng:NextNumber(0, 360), 1, "Blocks")
put("ToyBlockStack", 34, F, at(570), rng:NextNumber(0, 360), 1, "Blocks")
put("ToyBlockTower", -35, F, at(530), rng:NextNumber(0, 360), 1, "Blocks")

-- ---------- 3. the Christmas hall (d 660..1060): a nutcracker honour guard leading to the pyramid ----------
for k, d in ipairs({ 680, 770, 860, 950, 1040 }) do
	for side = -1, 1, 2 do
		put("Hero_Nutcracker", side * 32, F, at(d + (side > 0 and 20 or 0)), faceLane(side), 1.05, "Guard")
	end
	if k < 5 then
		pile(-26, at(d + 45), 5)
		pile(26, at(d + 60), 3)
	end
end

-- ---------- wall tops ----------
-- inner tops: cranes swinging presents over the conveyors, giant nutcrackers, block towers, a hazard edge
local crane = put("Crane", -55, INNER, at(150), 180, 1, "WallTop")
swing(crane:FindFirstChild("Load"), "X", 7, 3.6)
local crane2 = put("Crane", 55, INNER, at(205), 0, 1, "WallTop")
swing(crane2:FindFirstChild("Load"), "X", 7, 4.1)
for _, s in ipairs({ { -1, 720 }, { 1, 800 }, { -1, 900 }, { 1, 980 } }) do
	put("Hero_Nutcracker", s[1] * 56, INNER, at(s[2]), faceLane(s[1]), 1.7, "WallTop")
end
for _, s in ipairs({ { -1, 60 }, { 1, 330 }, { -1, 420 }, { 1, 620 }, { -1, 1050 } }) do
	put(
		s[2] % 2 == 0 and "ToyBlockTower" or "ToyBlockStack",
		s[1] * 57,
		INNER,
		at(s[2]),
		rng:NextNumber(0, 360),
		1.3,
		"WallTop"
	)
end
for _, s in ipairs({ { -1, 560 }, { 1, 450 } }) do
	local robot = put("Hero_WindUpRobot", s[1] * 56, INNER, at(s[2]), faceLane(s[1]), 1.8, "WallTop")
	spin(robot:FindFirstChild("Rotor"), "Z", 150)
end
local edge = PL.folder("WallTop")
for side = -1, 1, 2 do
	local len = Z0 - Z1
	-- a red cornice along the top of the lane-facing wall, a dark wainscot band at its foot, snow on the outer edge
	local c1 = L.B(1.6, 2, len, side * 39.4, INNER - 1.4, (Z0 + Z1) / 2, P.darkred)
	c1.Parent = edge
	local c2 = L.B(1.2, 7, len, side * 39.55, F + 3.5, (Z0 + Z1) / 2, P.darkgreen)
	c2.Parent = edge
	local c3 = L.B(5, 0.8, len, side * 67.4, INNER + 0.4, (Z0 + Z1) / 2, P.white)
	c3.Parent = edge
	local p1 = L.B(1.6, 0.6, len, side * 41.2, INNER + 0.3, (Z0 + Z1) / 2, P.yellow)
	p1.Parent = edge
	local p2 = L.B(1, 0.6, len, side * 42.6, INNER + 0.3, (Z0 + Z1) / 2, P.black)
	p2.Parent = edge
end

-- inner wall faces: tall warm factory windows between red brick pilasters
local windows = PL.folder("Windows")
for side = -1, 1, 2 do
	local d = 20
	while d < 1070 do
		local z = at(d)
		local f = L.B(0.6, 20, 16, side * 39.7, F + 23, z, P.darkgreen)
		f.Parent = windows
		local g = L.B(0.3, 17, 13, side * 39.3, F + 23, z, P.glass, { face = true })
		g.Parent = windows
		local pil = L.B(1.4, 41, 4.4, side * 39.3, F + 20, z - 18, P.darkred)
		pil.Parent = windows
		d += 36
	end
end

-- the upper (outer) wall faces over the inner tops: a red band with a gold trim and a row of wide lit windows
for side = -1, 1, 2 do
	local len = Z0 - Z1
	local b = L.B(0.8, 5, len, side * 69.6, OUTER - 3, (Z0 + Z1) / 2, P.red)
	b.Parent = windows
	local t = L.B(1, 1, len, side * 69.5, OUTER - 6, (Z0 + Z1) / 2, P.gold)
	t.Parent = windows
	local d = 30
	while d < 1060 do
		local g = L.B(0.4, 13, 24, side * 69.8, INNER + 15, at(d), P.glass, { face = true })
		g.Parent = windows
		d += 44
	end
end

-- outer tops: sawtooth factory roofs (north-light glass) and candy-striped chimneys; the train runs on the left
local roofs = PL.folder("Roofs")
local function roofRow(x, fromD, toD, skip)
	local d = fromD
	while d + 40 <= toD do
		local ok = true
		for _, s in ipairs(skip) do
			if d + 40 > s[1] and d < s[2] then
				ok = false
			end
		end
		if ok then
			local z = at(d + 20)
			-- the slope rises toward the throw line (+Z); the glass wall at its high end faces the throw line
			local w = L.W(62, 14, 40, x, OUTER + 7, z, P.roof)
			w.Parent = roofs
			local cap = L.B(62.4, 1, 3, x, OUTER + 14.5, z + 18.6, P.white)
			cap.Parent = roofs
			local g = L.B(60, 12, 0.5, x, OUTER + 7, z + 20.2, P.glass, { face = true })
			g.Parent = roofs
		end
		d += 44
	end
end
roofRow(-138, 10, 1075, { { 830, 900 } })
roofRow(138, 10, 1075, { { 690, 870 } })
local chimneys = {}
for _, s in ipairs({ { -1, 300 }, { -1, 640 }, { 1, 200 }, { 1, 520 }, { 1, 960 } }) do
	local ch = put("Chimney", s[1] * 152, OUTER + 14, at(s[2] + 30), 0, 1, "Roofs")
	table.insert(chimneys, ch)
end
put("Hero_Nutcracker", -140, OUTER, at(865), faceLane(-1), 2.8, "Hero")

-- the landmark: a giant turning Christmas pyramid on the right outer wall
local PYR = Vector3.new(124, OUTER, at(780))
local pyramid = put("Hero_ToyPyramid", PYR.X, PYR.Y, PYR.Z, 0, 3.5, "Hero")
spin(pyramid:FindFirstChild("Rotor"), "Y", 16)

-- the toy train: track on the left outer wall top between two gift-box tunnels, the train loops through them
local TRAIN_X = -86
local T0, T1 = 40, 1040 -- tunnel centres (distance from the front)
local rail = PL.folder("Train")
do
	local len, mid = T1 - T0, at((T0 + T1) / 2)
	local bed = L.B(9, 1, len, TRAIN_X, OUTER + 0.5, mid, P.wood)
	bed.Parent = rail
	for _, dx in ipairs({ -2.6, 2.6 }) do
		local r = L.B(0.6, 0.6, len, TRAIN_X + dx, OUTER + 1.6, mid, P.steel)
		r.Parent = rail
	end
	local d = T0 + 34
	while d < T1 - 30 do
		local s = L.B(8, 0.5, 1.4, TRAIN_X, OUTER + 1.15, at(d), P.darkred)
		s.Parent = rail
		d += 18
	end
end
put("TrainTunnel", TRAIN_X, OUTER, at(T0), 0, 1, "Train")
put("TrainTunnel", TRAIN_X, OUTER, at(T1), 0, 1, "Train")
local train = Instance.new("Model")
train.Name = "ToyTrain"
train.Parent = PL.folder("Train")
local TRAIN_D = 520 -- built pose: mid-track (the client loops it tunnel to tunnel)
local pieces = { { "Loco", 0 }, { "Wagon", 15.5 }, { "Wagon", 28 }, { "Wagon", 40.5 } }
for _, pc in ipairs(pieces) do
	local m = kit[pc[1]]:Clone()
	m:PivotTo(CFrame.new(TRAIN_X, OUTER + 1.9, at(TRAIN_D) + pc[2] - 20))
	for _, p in ipairs(m:GetChildren()) do
		p.Parent = train
	end
	m:Destroy()
end
train.WorldPivot = CFrame.new(TRAIN_X, OUTER + 1.9, at(TRAIN_D))
track(train, T1 - T0, 22, TRAIN_D - T0)

-- ---------- Gate (at the zone front): two toy-block towers, a hazard-striped beam, a turning cog, nutcracker guards ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local COLS = { { P.red, P.yellow }, { P.green, P.white }, { P.yellow, P.red } }
for side = -1, 1, 2 do
	for k = 0, 4 do
		local c = COLS[(k + (side > 0 and 1 or 0)) % 3 + 1]
		local cf = CFrame.new(side * 34, F + 4 + k * 8.02, GATE_Z) * L.R(0, k * 11 * side, 0)
		L.B(8, 8, 8, cf.X, cf.Y, cf.Z, c[1], nil, cf.Rotation)
		L.B(5.8, 5.8, 8.5, cf.X, cf.Y, cf.Z, c[2], nil, cf.Rotation)
		L.B(8.5, 5.8, 5.8, cf.X, cf.Y, cf.Z, c[2], nil, cf.Rotation)
	end
	L.B(9, 1.4, 9, side * 34, F + 40.7, GATE_Z, P.gold)
	local guard = kit.Hero_Nutcracker:Clone()
	guard:ScaleTo(0.8)
	guard:PivotTo(CFrame.new(side * 25, F, GATE_Z + 4) * L.R(0, 180, 0))
	guard.Parent = gate
end
-- hazard beam: yellow with black diagonal stripes
local BY = F + 45
L.B(80, 4, 4, 0, BY, GATE_Z, P.yellow)
for k = -4, 4 do
	L.B(1.6, 4.6, 4.2, k * 8.4, BY, GATE_Z, P.black, nil, L.R(0, 0, 35))
end
L.B(80.4, 0.8, 4.4, 0, BY + 2.4, GATE_Z, P.darkred)
-- cog on top of the beam (turned by the client)
local cog = Instance.new("Model")
cog.Name = "Cog"
cog.Parent = gate
L.cur = cog
local COG = Vector3.new(0, BY + 14, GATE_Z)
L.B(18, 18, 2, COG.X, COG.Y, COG.Z, P.red)
L.B(18, 18, 2.02, COG.X, COG.Y, COG.Z, P.red, nil, L.R(0, 0, 45))
for k = 0, 11 do
	local cf = CFrame.new(COG) * L.R(0, 0, k * 30) * CFrame.new(0, 10.4, 0)
	L.B(3, 3, 2.4, cf.X, cf.Y, cf.Z, P.yellow, nil, cf.Rotation)
end
L.B(7, 7, 2.6, COG.X, COG.Y, COG.Z, P.gold)
L.B(3, 3, 3, COG.X, COG.Y, COG.Z, P.darkred)
L.cur = gate
cog.WorldPivot = CFrame.new(COG)
spin(cog, "Z", 35)
L.B(4, 2, 4, 0, BY + 3, GATE_Z, P.steel) -- cog stand
L.B(2.4, 9, 2.4, 0, BY + 6.5, GATE_Z - 1.6, P.steel)
-- lamps hanging under the beam
for _, x in ipairs({ -18, 18 }) do
	L.B(0.4, 4, 0.4, x, BY - 4, GATE_Z, P.black)
	L.B(3.4, 1.4, 3.4, x, BY - 6.6, GATE_Z, P.green)
	local lamp = L.B(2, 1.6, 2, x, BY - 8, GATE_Z, P.neon, { neon = true })
	lamp.Name = "Lamp"
	CollectionService:AddTag(lamp, "StormBlink")
end
local key = L.B(1, 1, 1, 0, COG.Y, GATE_Z + 2, P.neon)
key.Name = "CogFx"
key.Transparency = 1
L.cur = nil

-- ---------- Ground: yellow safety lines, painted chevrons, hazard hatching by the machines ----------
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
local glen = Z0 - Z1 - 16
for _, x in ipairs({ -17, 17 }) do
	L.B(1, 0.08, glen, x, F + 0.04, (Z0 + Z1) / 2 - 4, P.yellow, { face = true })
end
for d = 90, 1050, 120 do
	if not nearCross(at(d), 8) then
		for _, s in ipairs({ -1, 1 }) do
			local cf = CFrame.new(s * 3.4, F + 0.05, at(d)) * L.R(0, s * -40, 0)
			L.B(1.4, 0.08, 9, cf.X, cf.Y, cf.Z, P.white, { face = true }, cf.Rotation)
		end
	end
end
local function hatch(x, z)
	L.B(6, 0.08, 14, x, F + 0.04, z, P.yellow, { face = true })
	for k = -2, 2 do
		local cf = CFrame.new(x, F + 0.07, z + k * 2.8) * L.R(0, 45, 0)
		L.B(0.9, 0.06, 5.4, cf.X, cf.Y, cf.Z, P.black, { face = true }, cf.Rotation)
	end
end
for _, line in ipairs(LINES) do
	hatch(line.side * 22.5, at(line.from))
	hatch(line.side * 22.5, at(line.to))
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
local fx = PL.folder("Fx")
local function fxPart(name, size, pos)
	local p = L.B(size.X, size.Y, size.Z, pos.X, pos.Y, pos.Z, P.white)
	p.Name = name
	p.Transparency = 1
	p.Parent = fx
	return p
end
local CONFETTI = ColorSequence.new({
	ColorSequenceKeypoint.new(0, P.red),
	ColorSequenceKeypoint.new(0.33, P.yellow),
	ColorSequenceKeypoint.new(0.66, P.green),
	ColorSequenceKeypoint.new(1, P.white),
})
-- confetti puffing out of both wrapping machines' chimneys + a warm work light on each
for _, wrap in ipairs(machines) do
	local cf = wrap:GetPivot()
	local p = fxPart("Confetti", Vector3.new(2, 1, 2), (cf * CFrame.new(-4, 19.5, 5)).Position)
	emitter(p, {
		Name = "Confetti",
		Color = CONFETTI,
		LightEmission = 0.2,
		Rate = 8,
		Lifetime = NumberRange.new(1.6, 2.4),
		Speed = NumberRange.new(10, 16),
		SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 1.5,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-260, 260),
		Size = NumberSequence.new(0.6),
		Squash = NumberSequence.new(0.6),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	light(p, P.neon, 22, 1.3)
end
-- steam from two chimneys
for i, ch in ipairs(chimneys) do
	if i == 2 or i == 4 then
		local from = ch:FindFirstChild("SteamFrom", true)
		emitter(from, {
			Name = "Steam",
			Color = ColorSequence.new(P.white),
			LightEmission = 0.1,
			Rate = 3,
			Lifetime = NumberRange.new(3, 4.5),
			Speed = NumberRange.new(6, 9),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(12, 12),
			Acceleration = Vector3.new(2, 1, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 12) }),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.5),
				NumberSequenceKeypoint.new(0.5, 0.65),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
end
-- the train: smoke from the chimney, a headlamp (both ride along with the train)
for _, p in ipairs(train:GetChildren()) do
	if p.Name == "Smoke" then
		emitter(p, {
			Name = "Smoke",
			Color = ColorSequence.new(P.white),
			Rate = 6,
			Lifetime = NumberRange.new(1.4, 2),
			Speed = NumberRange.new(4, 6),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(15, 15),
			Acceleration = Vector3.new(0, 2, 6),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 4.5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		})
	elseif p.Name == "Headlamp" then
		light(p, P.neon, 18, 1.5)
	end
end
-- the pyramid: gold glints around the propeller, a warm candle glow at its base
local prop = fxPart("PyramidTop", Vector3.new(80, 14, 80), PYR + Vector3.new(0, 188, 0))
sparkle(prop, ColorSequence.new(P.gold), 10, 4, true)
local candles = fxPart("PyramidCandles", Vector3.new(96, 2, 96), PYR + Vector3.new(0, 31, 0))
sparkle(candles, ColorSequence.new(P.neon), 6, 3, true)
light(candles, P.neon, 60, 2)
-- gate cog sparks + light
sparkle(key, ColorSequence.new(P.yellow), 5, 1.6)
light(key, P.neon, 24, 1.5)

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
L.trim(PL.props, 1500, { "Piles", "Blocks" })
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build Toy Factory zone")
return ("ToyFactory: props %d (%s), gate %d, ground %d, walls %d parts; emitters %d, lights %d; zfix passes %s"):format(
	count(PL.props),
	table.concat(per, ", "),
	count(gate),
	count(ground),
	count(biome.WallSegments),
	emitters,
	lights,
	table.concat(passes, ",")
)
