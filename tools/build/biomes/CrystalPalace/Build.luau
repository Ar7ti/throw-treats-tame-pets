-- Crystal Palace (zone 13): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.CrystalPalace from the kit
-- in ServerStorage.MapKit.CrystalPalace (built first by the kit scripts in this folder, see build.sh). Idempotent:
-- clears and refills only Props / Gate / Ground; never touches FloorSegments, WallSegments or the biome folder.
-- Run in Studio Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/biomes/CrystalPalace/Build.luau
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "CrystalPalace"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(
	kit and kit:FindFirstChild("Palace") and kit:FindFirstChild("Hero_CrystalThrone"),
	"build the kit first (build.sh)"
)

local C = L.C
local P = {
	ice = C(238, 244, 255),
	frost = C(200, 180, 245),
	trim = C(140, 120, 210),
	cyan = C(159, 231, 255),
	neon = C(110, 230, 255),
	lilacNeon = C(205, 160, 255),
	carpet = C(128, 98, 220),
	tile = C(214, 240, 255),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1313)

local PL = L.placer(BIOME)
local I = PL.I
local F, Z0 = I.fy, I.z0 -- floor top (-50.5), zone front (-2810)
local INNER, OUTER = I.inner, I.outer -- wall tops (-9.5, 25.5)
local biome = I.b
biome:SetAttribute("Theme", "Frozen royal ice palace (ice-festival night)")

local function crystal(base, w, h, col, tip, neonTip)
	local steps = { { 1, 0.62, 0 }, { 0.72, 0.18, 0.6 }, { 0.46, 0.14, 0.76 }, { 0.22, 0.12, 0.88 } }
	for i, s in ipairs(steps) do
		local cf = base * CFrame.Angles(0, math.rad(45), 0) * CFrame.new(0, h * (s[3] + s[2] / 2), 0)
		local sw = w * s[1]
		L.B(
			sw,
			h * s[2],
			sw,
			cf.X,
			cf.Y,
			cf.Z,
			i <= 2 and col or tip,
			(i > 2 and neonTip) and { neon = true } or nil,
			cf.Rotation
		)
	end
end

-- ---------- Props ----------
local function put(name, x, y, z, yaw, scale, fold)
	return PL.place(name, Vector3.new(x, y, z), yaw or 0, scale or 1, fold, 1, true)
end
-- palace colonnade on both lane edges: section A (gate -> court) and B (court -> palace)
local arcades = {}
local sections = {
	{ z = Z0 - 26, kinds = { "Arcade", "ArcadePlain", "Arcade", "ArcadePlain", "Arcade" } },
	{ z = Z0 - 330, kinds = { "ArcadePlain", "Arcade", "ArcadePlain" } },
}
for _, sec in ipairs(sections) do
	for side = -1, 1, 2 do
		for i, kind in ipairs(sec.kinds) do
			local z = sec.z - (i - 1) * 24
			local m = put(kind, side * 34, F, side > 0 and z or z - 24, side > 0 and 0 or 180, 1, "Colonnade")
			if kind == "Arcade" then
				table.insert(arcades, m)
			end
		end
		put("ArcadeEnd", side * 34, F, sec.z - #sec.kinds * 24, 0, 1, "Colonnade")
	end
end
-- battlements on the inner wall tops (turret on every other segment)
for i = 0, 19 do
	local z = Z0 - 24 * i
	local kind = (i % 2 == 1) and "PalaceWall" or "PalaceWallPlain"
	put(kind, 40, INNER, z, 0, 1, "WallTop")
	put(kind, -40, INNER, z - 24, 180, 1, "WallTop")
end
-- crystal spires on the outer wall tops
for k = 0, 4 do
	local a = k % 2 == 0 and "CrystalTower" or "CrystalTowerLilac"
	local b = k % 2 == 0 and "CrystalTowerLilac" or "CrystalTower"
	put(
		a,
		rng:NextNumber(88, 150),
		OUTER,
		Z0 - 34 - k * 80,
		rng:NextNumber(0, 360),
		rng:NextNumber(1.7, 2.4),
		"WallTopFar"
	)
	put(
		b,
		-rng:NextNumber(88, 150),
		OUTER,
		Z0 - 72 - k * 78,
		rng:NextNumber(0, 360),
		rng:NextNumber(1.7, 2.4),
		"WallTopFar"
	)
end
-- the landmark: the palace (left) and its wing (right) at the far end
put("Palace", -114, OUTER, Z0 - 435, 180, 1, "Palace")
put("PalaceWing", 114, OUTER, Z0 - 435, 0, 1, "Palace")
-- throne court: tall crystal towers frame it, throne left, fountain + swans right
for _, z in ipairs({ Z0 - 182, Z0 - 318 }) do
	put("CrystalTower", -32, F, z, 20, 0.85, "CourtTowers")
	put("CrystalTowerLilac", 32, F, z, 70, 0.85, "CourtTowers")
end
local courtZ = Z0 - 250
local throne = put("Hero_CrystalThrone", -29, F, courtZ, -90, 1.3, "Hero")
local crownM = put("Hero_RoyalCrown", -114, OUTER + 111.5, Z0 - 435, -90, 1.6, "Hero")
local fountain = put("Fountain", 27, F, courtZ, 0, 0.9, "Fountain")
put("Hero_IceSwan", 28, F, courtZ + 28, 90, 1, "Hero")
put("Hero_IceSwan", 28, F, courtZ - 28, 90, 1, "Hero")
-- crystal clusters: court corners, beside the throne and the palace approach
local spots = {
	{ -30, courtZ + 22 },
	{ -30, courtZ - 22 },
	{ -26, Z0 - 420 },
	{ 26, Z0 - 438 },
	{ -22, Z0 - 462 },
	{ 30, Z0 - 12 },
	{ -30, Z0 - 14 },
}
for n, s in ipairs(spots) do
	local kind = n % 2 == 0 and "CrystalCluster" or "CrystalClusterLilac"
	put(kind, s[1], F, s[2], rng:NextNumber(0, 360), rng:NextNumber(0.9, 1.3), "Clusters")
end

-- ---------- Gate (at the zone front) ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
for side = -1, 1, 2 do
	local x = side * 34
	L.B(10, 3, 10, x, F + 1.5, GATE_Z, P.trim)
	L.B(8, 40, 8, x, F + 23, GATE_Z, P.ice)
	for _, dz in ipairs({ -2, 2 }) do
		L.B(0.4, 34, 1, x - side * 4.05, F + 22, GATE_Z + dz, P.neon, { neon = true })
	end
	L.B(10, 2, 10, x, F + 44, GATE_Z, P.trim)
	crystal(CFrame.new(x, F + 45, GATE_Z), 7, 26, P.cyan, P.neon, true)
	-- pointed arch beam from the tower to the apex
	local cf = CFrame.new(side * 15.5, F + 37, GATE_Z) * CFrame.Angles(0, 0, math.rad(side * -25))
	L.B(34, 3.5, 4, cf.X, cf.Y, cf.Z, P.ice, nil, cf.Rotation)
	local top = cf * CFrame.new(0, 2.35, 0)
	L.B(34, 1.2, 4.6, top.X, top.Y, top.Z, P.trim, nil, top.Rotation)
	for k = 0, 3 do
		local p = cf * CFrame.new((-0.35 + k * 0.7 / 3) * 34, -1.75, 0)
		L.B(1, 2.4, 1, p.X, p.Y - 1, p.Z, P.cyan, nil, L.R(0, 45, 0))
		L.B(0.5, 1.6, 0.5, p.X, p.Y - 2.9, p.Z, P.neon, { neon = true }, L.R(0, 45, 0))
	end
	-- wings on the inner wall top
	L.B(22, 2, 8, side * 55, INNER + 1, GATE_Z, P.trim)
	crystal(CFrame.new(side * 50, INNER + 2, GATE_Z), 5, 28, P.frost, P.lilacNeon, true)
	crystal(CFrame.new(side * 61, INNER + 2, GATE_Z) * L.R(0, 0, -side * 10), 3.6, 18, P.cyan, P.neon, true)
end
crystal(CFrame.new(0, F + 43.5, GATE_Z), 4.5, 11, P.cyan, P.neon, true)
crystal(CFrame.new(-2.6, F + 43, GATE_Z) * L.R(0, 0, 28), 2.6, 7, P.frost, P.lilacNeon, true)
crystal(CFrame.new(2.6, F + 43, GATE_Z) * L.R(0, 0, -28), 2.6, 7, P.frost, P.lilacNeon, true)
local key = L.B(1, 1, 1, 0, F + 49, GATE_Z, P.neon)
key.Name = "KeystoneFx"
key.Transparency = 1

-- ---------- Ground (royal runner, crystal veins, medallions, ice tiles) ----------
local ground = L.zoneFolder(BIOME, "Ground")
local len = Z0 - I.z1 - 4
local midZ = (Z0 + I.z1) / 2
L.B(14, 0.1, len, 0, F + 0.05, midZ, P.carpet, { face = true })
for side = -1, 1, 2 do
	L.B(1, 0.14, len, side * 7.5, F + 0.07, midZ, P.trim, { face = true })
	L.B(0.3, 0.17, len, side * 8.4, F + 0.085, midZ, P.neon, { neon = true })
end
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
for z = Z0 - 40, I.z1 + 30, -80 do
	if not nearCross(z, 8) then
		L.B(9, 0.14, 9, 0, F + 0.07, z, P.frost, { face = true }, L.R(0, 45, 0))
		L.B(5, 0.18, 5, 0, F + 0.09, z, P.cyan, { face = true })
		L.B(2, 0.21, 2, 0, F + 0.105, z, P.neon, { neon = true }, L.R(0, 45, 0))
	end
end
for z = Z0 - 12, I.z1 + 8, -20 do
	if not nearCross(z, 6) then
		for side = -1, 1, 2 do
			L.B(6, 0.1, 6, side * 24, F + 0.05, z, P.tile, { face = true }, L.R(0, 45, 0))
		end
	end
end
L.cur = nil

-- ---------- VFX: <= 12 emitters, <= 8 lights ----------
local emitters, lights = 0, 0
local function glints(parent, color, rate, size, area)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Glints"
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8, 1.8)
	e.Speed = NumberRange.new(0.4, 1.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	if area then
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end
	e.Parent = parent
	emitters += 1
	return e
end
local function light(parent, color, range, bright)
	L.light(parent, color, range, bright)
	lights += 1
end
local function anchor(model, offset)
	local a = Instance.new("Attachment")
	a.Name = "FxAnchor"
	a.Parent = model:FindFirstChildWhichIsA("BasePart", true)
	a.WorldCFrame = model:GetPivot() * CFrame.new(offset)
	return a
end
-- throne gem (the throne faces +X: its back, where the gem is, is at -X)
local tg = anchor(throne, Vector3.new(0, 27, 5.6) * 1.3)
glints(tg, P.neon, 6, 1.2)
light(tg, P.neon, 18, 1.6)
-- fountain jet
local fj = anchor(fountain, Vector3.new(0, 20, 0))
glints(fj, P.neon, 8, 1)
light(fj, P.neon, 16, 1.4)
-- every other chandelier
for n, m in ipairs(arcades) do
	if n % 2 == 1 and lights < 7 then
		local a = anchor(m, Vector3.new(0, 23, -12))
		glints(a, P.ice, 5, 0.8)
		light(a, P.cyan, 14, 1.2)
	end
end
-- gate keystone
glints(key, P.neon, 6, 1.4)
light(key, P.neon, 20, 1.4)
-- crown + light beams from the palace spire and the wing
local cr = anchor(crownM, Vector3.new(0, 10, 0))
glints(cr, P.neon, 10, 4)
local beamRoot = L.B(1, 1, 1, -114, OUTER + 175, Z0 - 435, P.neon)
beamRoot.Transparency = 1
beamRoot.Name = "BeamRoot"
beamRoot.Parent = PL.folder("Beams")
local function beam(from, to, w0, col)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = beamRoot, beamRoot
	a0.WorldPosition, a1.WorldPosition = from, to
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = w0, w0 * 3
	b.Color = ColorSequence.new(col)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 1
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	b.Parent = beamRoot
end
local spireTop = Vector3.new(-114, OUTER + 176, Z0 - 435)
beam(spireTop, spireTop + Vector3.new(0, 260, 0), 7, P.neon)
beam(spireTop - Vector3.new(0, 40, 0), spireTop + Vector3.new(-70, 220, 30), 5, P.lilacNeon)
beam(spireTop - Vector3.new(0, 40, 0), spireTop + Vector3.new(60, 220, -40), 5, P.lilacNeon)
local wingTop = Vector3.new(114, OUTER + 118, Z0 - 435)
beam(wingTop, wingTop + Vector3.new(0, 220, 0), 5, P.lilacNeon)
-- slow sparkle drift over the throne court
for side = -1, 1, 2 do
	local p = L.B(20, 14, 90, side * 27, F + 9, courtZ, P.ice)
	p.Transparency = 1
	p.Name = "SparkleField"
	p.Parent = PL.folder("Sparkles")
	glints(p, P.ice, 10, 0.7, true)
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build Crystal Palace zone")
return ("CrystalPalace: props %d, gate %d, ground %d parts; emitters %d, lights %d; zfix passes %s"):format(
	count(PL.props),
	count(gate),
	count(ground),
	emitters,
	lights,
	table.concat(passes, ",")
)
