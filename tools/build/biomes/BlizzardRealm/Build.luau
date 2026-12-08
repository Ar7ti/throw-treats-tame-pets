-- Blizzard Realm (zone 14): rebuilds the zone's Props, Gate and Ground in workspace.Biomes.BlizzardRealm from the kit
-- in ServerStorage.MapKit.BlizzardRealm (built first by the kit scripts in this folder, see build.sh). Idempotent:
-- clears and refills only Props / Gate / Ground (and drops the empty template ShadowRealmDecor folder); never touches
-- FloorSegments, WallSegments or the biome folder.
-- Moving parts: models tagged StormSpin (attrs SpinAxis "X"/"Y"/"Z", SpinSpeed deg/s) turn around their pivot,
-- models tagged StormLightning flash their hidden parts named Bolt + their PointLights, parts tagged StormBlink pulse;
-- all on the client (Controllers/Biomes/StormMotion), near the camera only, never under ReducedMotion.
-- Run in Studio Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/biomes/BlizzardRealm/Build.luau
local CollectionService = game:GetService("CollectionService")
local L = require(game:GetService("ServerStorage").MapKitLib)
local BIOME = "BlizzardRealm"
local kit = game.ServerStorage:FindFirstChild("MapKit") and game.ServerStorage.MapKit:FindFirstChild(BIOME)
assert(
	kit and kit:FindFirstChild("Station") and kit:FindFirstChild("Hero_SnowVortex"),
	"build the kit first (build.sh)"
)

local C = L.C
local P = {
	snow = C(242, 246, 252),
	rime = C(220, 230, 242),
	storm = C(140, 150, 168),
	slate = C(60, 68, 86),
	steel = C(90, 130, 180),
	ice = C(160, 200, 235),
	neon = C(90, 200, 255),
	track = C(176, 184, 198),
	white = C(230, 242, 255),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local rng = Random.new(1414)

local old = workspace.Biomes[BIOME]:FindFirstChild("ShadowRealmDecor")
if old then
	old:Destroy()
end
local PL = L.placer(BIOME)
local I = PL.I
local F, Z0, Z1 = I.fy, I.z0, I.z1 -- floor top (-53.5), zone front (-3290), zone end (-4130)
local INNER, OUTER = I.inner, I.outer -- wall tops (-12.5, 22.5)
local biome = I.b
biome:SetAttribute("Theme", "Storm-chaser outpost on a frozen tundra in a thundersnow blizzard")

local function put(name, x, y, z, yaw, scale, fold)
	return PL.place(name, Vector3.new(x, y, z), yaw or 0, scale or 1, fold, 1, true)
end
local function spin(m, axis, speed)
	m:SetAttribute("SpinAxis", axis)
	m:SetAttribute("SpinSpeed", speed)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "StormSpin")
end
local function blink(m)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Lamp" then
			CollectionService:AddTag(d, "StormBlink")
		end
	end
end

-- ---------- Props along the lane edges (the centre 30 studs stay clear) ----------
local STATION_D, TRUCK_D = 335, 318 -- distance from the zone front
local patterns = {
	{ upTo = 260, kinds = { "SnowFence", "Hero_RimeTree", "Beacon", "BentTreeSmall", "IceSpikes" } },
	{ upTo = 420, kinds = { "Beacon" } },
	{ upTo = 640, kinds = { "IceSpikesTall", "IceSpikes", "BentTreeSmall", "IceSpikes", "Hero_RimeTree" } },
	{ upTo = 820, kinds = { "IceSpikes", "Hero_RimeTree", "IceSpikesTall", "BentTree" } },
}
-- x per kind: |x| on the left (-) and right (+) edge (trees grow downwind to +X, so the right trunk stands further in;
-- the mesh tree's pivot is the middle of its crown, its trunk ~9 studs to -X once turned to lean +X)
local X = {
	Hero_RimeTree = { 27, 30 },
	SnowFence = { 35, 35 },
	BentTree = { 35, 27 },
	BentTreeSmall = { 34, 29 },
	Beacon = { 30, 30 },
	IceSpikes = { 31, 31 },
	IceSpikesTall = { 33, 33 },
}
local FOLDER = {
	SnowFence = "Fences",
	BentTree = "Trees",
	BentTreeSmall = "Trees",
	Hero_RimeTree = "Trees",
	Beacon = "Beacons",
	IceSpikes = "Spikes",
	IceSpikesTall = "Spikes",
}
for side = -1, 1, 2 do
	local n = side > 0 and 2 or 0
	local d = side > 0 and 30 or 16
	while d < 820 do
		local pat
		for _, p in ipairs(patterns) do
			if d < p.upTo then
				pat = p
				break
			end
		end
		local skip = math.abs(d - (side < 0 and STATION_D or TRUCK_D)) < 26
		if not skip then
			n += 1
			local kind = pat.kinds[(n - 1) % #pat.kinds + 1]
			local x = side * X[kind][side < 0 and 1 or 2]
			local yaw = (kind == "SnowFence" or kind:match("Tree")) and rng:NextNumber(-8, 8) or rng:NextNumber(0, 360)
			local scale = kind:match("Tree") and rng:NextNumber(1.15, 1.4) or rng:NextNumber(0.9, 1.15)
			if kind == "Hero_RimeTree" then -- the mesh leans -X as imported: turn it to lean downwind (+X)
				yaw += 180
				scale = rng:NextNumber(0.72, 0.85)
			end
			local m = put(kind, x, F, Z0 - d, yaw, scale, FOLDER[kind])
			if kind:match("Tree") then
				CollectionService:AddTag(m, "WindSway")
			elseif kind == "Beacon" then
				blink(m)
			end
		end
		d += rng:NextNumber(28, 36)
	end
end
-- the observatory (left, door to the lane) and the intercept truck (right, nose to the throw line)
local station = put("Station", -32, F, Z0 - STATION_D, -90, 1.35, "Station")
spin(station:FindFirstChild("Anemometer"), "Y", 300)
blink(station)
local truck = put("ChaserTruck", 29, F, Z0 - TRUCK_D, 172, 1, "Truck")
put("IceSpikes", 31, F, Z0 - TRUCK_D - 24, 40, 0.8, "Spikes")
put("SnowFence", 35, F, Z0 - TRUCK_D + 26, 4, 1, "Fences")

-- wall tops: snow cornices over the inner edges, small trees + spikes on the inner tops
for k = 0, 13 do
	local z = Z0 - 30 - k * 60
	put("Cornice", 40, INNER, z, 0, 1, "WallTop")
	put("Cornice", -40, INNER, z - 30, 180, 1, "WallTop")
end
for k = 0, 4 do
	local z = Z0 - 70 - k * 160
	local kindL = k % 2 == 0 and "BentTreeSmall" or "IceSpikesTall"
	local kindR = k % 2 == 0 and "IceSpikesTall" or "BentTreeSmall"
	local mL = put(
		kindL,
		-rng:NextNumber(52, 62),
		INNER,
		z,
		kindL == "BentTreeSmall" and 0 or rng:NextNumber(0, 360),
		1.2,
		"WallTop"
	)
	local mR = put(
		kindR,
		rng:NextNumber(48, 56),
		INNER,
		z - 50,
		kindR == "BentTreeSmall" and 0 or rng:NextNumber(0, 360),
		1.2,
		"WallTop"
	)
	for _, m in ipairs({ mL, mR }) do
		if m.Name:match("Tree") then
			CollectionService:AddTag(m, "WindSway")
		end
	end
end

-- blizzard-plastered inner wall faces: rime streaks driven onto the walls, and drifts climbing their feet
local plaster = PL.folder("WallRime")
for side = -1, 1, 2 do
	local z = Z0 - rng:NextNumber(8, 30)
	while z > Z1 + 30 do
		local len = rng:NextNumber(18, 40)
		local y = F + rng:NextNumber(10, 34)
		local p1 = L.B(0.5, rng:NextNumber(1.2, 2.6), len, side * 39.9, y, z - len / 2, P.rime)
		p1.Parent = plaster
		local p2 =
			L.B(0.4, rng:NextNumber(0.8, 1.6), len * 0.6, side * 39.85, y - rng:NextNumber(3, 6), z - len * 0.4, P.snow)
		p2.Parent = plaster
		z -= len + rng:NextNumber(10, 26)
	end
end

-- left ridge: iced power line (pylons + sagging cables) under storm clouds
local pylons = {}
for k = 0, 6 do
	local m = put("Pylon", -100, OUTER, Z0 - 40 - k * 120, 0, 1.2, "PowerLine")
	blink(m)
	table.insert(pylons, m)
end
local cables = PL.folder("PowerLine")
for k = 1, #pylons - 1 do
	local a, b = {}, {}
	for _, d in ipairs(pylons[k]:GetDescendants()) do
		if d.Name == "Cable" then
			table.insert(a, d)
		end
	end
	for _, d in ipairs(pylons[k + 1]:GetDescendants()) do
		if d.Name == "Cable" then
			table.insert(b, d)
		end
	end
	table.sort(a, function(p, q)
		return p.WorldPosition.X + p.WorldPosition.Y * 100 < q.WorldPosition.X + q.WorldPosition.Y * 100
	end)
	table.sort(b, function(p, q)
		return p.WorldPosition.X + p.WorldPosition.Y * 100 < q.WorldPosition.X + q.WorldPosition.Y * 100
	end)
	for i = 1, math.min(#a, #b) do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a[i], b[i]
		beam.Width0, beam.Width1 = 0.35, 0.35
		beam.Color = ColorSequence.new(P.slate)
		beam.LightInfluence = 1
		beam.Transparency = NumberSequence.new(0)
		beam.CurveSize0, beam.CurveSize1 = -14, 14
		beam.Segments = 12
		beam.FaceCamera = true
		beam.Parent = cables
	end
end

-- right ridge: frozen wind turbines, rotors facing the throw line (spin on the client)
for k, d in ipairs({ 70, 230, 400, 560 }) do
	local m = put("Hero_WindTurbine", 96 + (k % 2) * 34, OUTER, Z0 - d, 0, 1.25, "Hero")
	spin(m:FindFirstChild("Rotor"), "Z", k % 2 == 0 and 60 or 75)
end
-- hero rime trees: lane edges and the wall tops
-- big mesh rime trees on the wall tops (turned 180: the imported mesh leans -X, the wind blows +X)
put("Hero_RimeTree", 56, INNER, Z0 - 250, 180, 1.2, "Hero")
put("Hero_RimeTree", -50, INNER, Z0 - 520, 180, 1.1, "Hero")
put("Hero_RimeTree", -140, OUTER, Z0 - 700, 180, 2.6, "Hero")
put("IceSpikesTall", -110, OUTER, Z0 - 770, 20, 3, "Spikes")
put("IceSpikesTall", -128, OUTER, Z0 - 590, 200, 2.4, "Spikes")

-- the landmark: the Snow Vortex (Storm Eye) on the right ridge near the end, with debris rings turning around it
local VORTEX = Vector3.new(122, OUTER, Z0 - 735)
local vortex = put("Hero_SnowVortex", VORTEX.X, VORTEX.Y, VORTEX.Z, 0, 4, "Hero")
spin(vortex, "Y", 28)
local debris = PL.folder("Debris")
for i, r in ipairs({ { 18, 30, 46 }, { 70, 44, -34 }, { 140, 62, 24 } }) do
	local ring = Instance.new("Model")
	ring.Name = "DebrisRing" .. i
	ring.Parent = debris
	L.cur = ring
	local y, rad = VORTEX.Y + r[1], r[2]
	for k = 0, 7 do
		local a = math.rad(45 * k + i * 17)
		local s = rng:NextNumber(2.5, 5) * (1 + i * 0.3)
		local col = k % 3 == 0 and P.ice or (k % 3 == 1 and P.snow or P.rime)
		L.B(
			s,
			s * 0.7,
			s * 0.9,
			VORTEX.X + rad * math.cos(a),
			y + rng:NextNumber(-4, 4),
			VORTEX.Z + rad * math.sin(a),
			col,
			nil,
			L.R(rng:NextNumber(0, 90), rng:NextNumber(0, 90), rng:NextNumber(0, 90))
		)
	end
	L.cur = nil
	ring.WorldPivot = CFrame.new(VORTEX.X, y, VORTEX.Z)
	spin(ring, "Y", r[3])
end

-- storm clouds over both ridges, lightning bolts hidden under them (flashed by the client)
local clouds = {
	{ -118, Z0 - 120, 1 },
	{ -112, Z0 - 380, 2 },
	{ -124, Z0 - 640, 1 },
	{ 128, Z0 - 300, 2 },
	{ 112, Z0 - 520, 1 },
}
local storms = {}
for i, c in ipairs(clouds) do
	local y = OUTER + 98 + (i % 2) * 14
	local cloud = put("Hero_StormCloud", c[1], y, c[2], rng:NextNumber(0, 360), 2.2, "Clouds")
	local strike = Instance.new("Model")
	strike.Name = "Lightning"
	strike.Parent = PL.folder("Clouds")
	for b = 1, c[3] do
		local bolt = kit[b == 1 and "Bolt" or "BoltB"]:Clone()
		bolt:ScaleTo(1.7)
		bolt:PivotTo(
			CFrame.new(c[1] + (b - 1.5) * 16, y + 1, c[2] + rng:NextNumber(-6, 6)) * L.R(0, rng:NextNumber(0, 360), 0)
		)
		for _, p in ipairs(bolt:GetChildren()) do
			p.Transparency = 1
			p.Parent = strike
		end
		bolt:Destroy()
	end
	strike.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(strike, "StormLightning")
	table.insert(storms, { cloud = cloud, strike = strike, y = y, x = c[1], z = c[2] })
end

-- ---------- Gate (at the zone front): a storm-station gate of two iced radio masts and a truss ----------
local GATE_Z = Z0 - 6
local gate = L.zoneFolder(BIOME, "Gate")
gate:SetAttribute("GateZ", GATE_Z)
local MAST_H = 58
for side = -1, 1, 2 do
	local x = side * 34
	L.B(9, 3, 9, x, F + 1.5, GATE_Z, P.slate)
	L.B(7, 1, 7, x, F + 3.5, GATE_Z, P.snow)
	L.B(2.4, MAST_H, 2.4, x, F + 3 + MAST_H / 2, GATE_Z, P.slate)
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		L.B(0.7, MAST_H, 0.7, x + c[1] * 1.6, F + 3 + MAST_H / 2, GATE_Z + c[2] * 1.6, P.steel)
	end
	for k = 1, 6 do
		L.B(4.4, 0.5, 4.4, x, F + 3 + k * 8, GATE_Z, k % 2 == 0 and P.snow or P.storm)
	end
	-- rime feathers on the windward (-X) side
	for k = 1, 4 do
		L.W(1, 1.6, 4, x - 4, F + 6 + k * 11, GATE_Z, P.rime, nil, L.R(0, 90, 0))
	end
	-- mast-top beacon
	L.B(3.4, 1, 3.4, x, F + 3.5 + MAST_H, GATE_Z, P.slate)
	local lamp = L.B(2, 2, 2, x, F + 5 + MAST_H, GATE_Z, P.neon, { neon = true })
	lamp.Name = "Lamp"
	CollectionService:AddTag(lamp, "StormBlink")
	L.B(2.8, 0.6, 2.8, x, F + 6.3 + MAST_H, GATE_Z, P.snow)
	-- iced spikes on the inner wall top beside the gate
	local wing = kit.IceSpikesTall:Clone()
	wing:ScaleTo(1.3)
	wing:PivotTo(CFrame.new(side * 55, INNER, GATE_Z) * L.R(0, side * 30, 0))
	wing.Parent = gate
end
-- truss between the masts
local TY = F + 46
L.B(66, 1.2, 1.4, 0, TY, GATE_Z, P.steel)
L.B(66, 1.2, 1.4, 0, TY + 5, GATE_Z, P.steel)
L.B(64, 0.7, 2, 0, TY + 5.95, GATE_Z, P.snow)
for k = -3, 3 do
	local cf = CFrame.new(k * 8.4, TY + 2.5, GATE_Z) * L.R(0, 0, (k % 2 == 0) and 40 or -40)
	L.B(0.6, 6.4, 0.6, cf.X, cf.Y, cf.Z, P.steel, nil, cf.Rotation)
end
-- the storm-warning emblem: navy diamond plate with a neon lightning bolt, hung under the truss
L.B(0.4, 3, 0.4, -3, TY - 2, GATE_Z, P.steel)
L.B(0.4, 3, 0.4, 3, TY - 2, GATE_Z, P.steel)
local plate = CFrame.new(0, TY - 10, GATE_Z) * L.R(0, 0, 45)
L.B(11, 11, 1, plate.X, plate.Y, plate.Z, P.white, nil, plate.Rotation)
L.B(9.4, 9.4, 1.3, plate.X, plate.Y, plate.Z, P.slate, nil, plate.Rotation)
for _, s in ipairs({ { 1.4, 3.6, 18 }, { -0.4, 0, -40 }, { -1.4, -3.4, 18 } }) do
	local cf = CFrame.new(s[1], TY - 10 + s[2], GATE_Z + 0.8) * L.R(0, 0, s[3])
	L.B(1.3, 4.6, 0.3, cf.X, cf.Y, cf.Z, P.neon, { neon = true }, cf.Rotation)
end
-- wind sock streaming downwind (+X) from the right end of the truss
L.B(0.5, 4, 0.5, 26, TY - 2.6, GATE_Z, P.steel)
for k = 0, 3 do
	local s = 3 - k * 0.45
	L.B(3, s, s, 27.6 + k * 3, TY - 5 - k * 0.6, GATE_Z, k % 2 == 0 and P.white or P.steel)
end
-- icicles under the truss
for k = -5, 5, 2 do
	local h = 2.4 + (k % 4 == 1 and 1.4 or 0)
	L.B(1, h, 1, k * 5.2, TY - 0.6 - h / 2, GATE_Z, P.ice)
	L.B(0.5, 1.4, 0.5, k * 5.2, TY - 1.3 - h, GATE_Z, P.white)
end
local key = L.B(1, 1, 1, 0, TY - 10, GATE_Z + 2, P.neon)
key.Name = "EmblemFx"
key.Transparency = 1

-- ---------- Ground: chase-truck tyre tracks, sastrugi ridges, iced patches with lightning cracks, wall-foot drifts ----------
local ground = L.zoneFolder(BIOME, "Ground")
local len = Z0 - Z1 - 4
local midZ = (Z0 + Z1) / 2
for _, x in ipairs({ -4.6, 4.6 }) do
	L.B(2.4, 0.08, len, x, F + 0.04, midZ, P.track, { face = true })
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
local zz = Z0 - 14
local sideFlip = 1
while zz > Z1 + 12 do
	if not nearCross(zz, 6) then
		local x = sideFlip * rng:NextNumber(17, 26)
		L.W(3, 1, rng:NextNumber(7, 11), x, F + 0.5, zz, P.snow, nil, L.R(0, -90 + rng:NextNumber(-14, 14), 0))
	end
	sideFlip = -sideFlip
	zz -= rng:NextNumber(11, 16)
end
for k = 0, 6 do
	local z = Z0 - 60 - k * 118
	if not nearCross(z, 10) then
		local x = (k % 2 == 0 and -1 or 1) * 21
		L.B(10, 0.1, 15, x, F + 0.05, z, P.ice, { face = true }, L.R(0, rng:NextNumber(-20, 20), 0))
		local cf = CFrame.new(x - 3, F + 0.07, z + 5)
		for s = 1, 3 do
			local ang = (s % 2 == 0) and 35 or -25
			local seg = cf * L.R(0, ang, 0) * CFrame.new(0, 0, -2.2)
			L.B(0.35, 0.16, 4.4, seg.X, seg.Y + 0.02 * s, seg.Z, P.neon, { neon = true }, seg.Rotation)
			cf = cf * L.R(0, ang, 0) * CFrame.new(0, 0, -4.4) * L.R(0, -ang, 0)
		end
	end
end
for side = -1, 1, 2 do
	for k = 0, 5 do
		local z = Z0 - 70 - k * 140
		L.W(120, 3.2, 5, side * 37.6, F + 1.6, z, P.snow, nil, L.R(0, side * 90, 0))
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
local function sparkle(parent, color, rate, size, area)
	return emitter(parent, {
		Name = "Glints",
		Texture = SPARKLE,
		Color = ColorSequence.new(color),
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
local function light(parent, color, range, bright)
	local l = L.light(parent, color, range, bright)
	lights += 1
	return l
end
local fx = PL.folder("Fx")
local function fxPart(name, size, pos)
	local p = L.B(size.X, size.Y, size.Z, pos.X, pos.Y, pos.Z, P.white)
	p.Name = name
	p.Transparency = 1
	p.Parent = fx
	return p
end
-- spindrift: snow blown off both inner wall tops downwind (+X), thin streaks, high above the lane
for side = -1, 1, 2 do
	for half = 0, 1 do
		local z = Z0 - 210 - half * 420
		local p = fxPart("Spindrift", Vector3.new(26, 4, 400), Vector3.new(side * 55, INNER + 3, z))
		emitter(p, {
			Name = "Spindrift",
			Color = ColorSequence.new(P.white),
			LightEmission = 0.4,
			Rate = 9,
			Lifetime = NumberRange.new(1.2, 1.8),
			Speed = NumberRange.new(18, 26),
			EmissionDirection = Enum.NormalId.Right,
			SpreadAngle = Vector2.new(8, 8),
			Acceleration = Vector3.new(0, -3, 0),
			Squash = NumberSequence.new(-1.5),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.4) }),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
end
-- the vortex: snow swirling up around its foot, lightning glints inside, a light in its core, a beam from its eye
local foot = fxPart("VortexFoot", Vector3.new(30, 6, 30), VORTEX + Vector3.new(0, 8, 0))
emitter(foot, {
	Name = "Swirl",
	Color = ColorSequence.new(P.snow),
	LightEmission = 0.3,
	Rate = 12,
	Lifetime = NumberRange.new(2.5, 3.5),
	Speed = NumberRange.new(10, 16),
	EmissionDirection = Enum.NormalId.Top,
	SpreadAngle = Vector2.new(25, 25),
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) }),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	}),
	RotSpeed = NumberRange.new(-120, 120),
	Rotation = NumberRange.new(0, 360),
	Shape = Enum.ParticleEmitterShape.Cylinder,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
})
local core = fxPart("VortexCore", Vector3.new(20, 120, 20), VORTEX + Vector3.new(0, 110, 0))
sparkle(core, P.neon, 10, 6, true)
light(core, P.neon, 60, 3)
local eye = fxPart("VortexEye", Vector3.new(1, 1, 1), VORTEX + Vector3.new(0, 262, 0))
do
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = eye, eye
	a1.Position = Vector3.new(0, 300, 0)
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = 24, 70
	b.Color = ColorSequence.new(P.neon)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 1
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	b.Parent = eye
end
-- gate emblem sparks + mast beacon light
sparkle(key, P.neon, 6, 1.4)
light(key, P.neon, 22, 1.6)
-- observatory windows + truck light bar
local st = Instance.new("Attachment")
st.Name = "FxAnchor"
st.Parent = station:FindFirstChildWhichIsA("BasePart", true)
st.WorldCFrame = station:GetPivot() * CFrame.new(0, 30, 0)
sparkle(st, P.ice, 5, 1)
light(st, P.neon, 24, 1.4)
local tr = Instance.new("Attachment")
tr.Name = "FxAnchor"
tr.Parent = truck:FindFirstChildWhichIsA("BasePart", true)
tr.WorldCFrame = truck:GetPivot() * CFrame.new(0, 13, 0)
light(tr, P.neon, 18, 1.2)
-- storm clouds: snow falling from two of them, a flash light in three (off until the client flashes)
for i, s in ipairs(storms) do
	if i <= 3 then
		local lp = L.B(1, 1, 1, s.x, s.y - 6, s.z, P.neon)
		lp.Name = "FlashLight"
		lp.Transparency = 1
		lp.Parent = s.strike
		local l = light(lp, P.neon, 90, 0)
		l.Shadows = false
	end
	if i == 2 or i == 4 then
		local p = fxPart("CloudSnow", Vector3.new(50, 2, 30), Vector3.new(s.x, s.y - 4, s.z))
		emitter(p, {
			Name = "CloudSnow",
			Color = ColorSequence.new(P.white),
			Rate = 10,
			Lifetime = NumberRange.new(3, 4),
			Speed = NumberRange.new(12, 18),
			EmissionDirection = Enum.NormalId.Bottom,
			SpreadAngle = Vector2.new(10, 10),
			Acceleration = Vector3.new(8, 0, 0),
			Size = NumberSequence.new(0.8),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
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
-- part budget (<= 1500): thin out every other beacon / spike cluster if needed
L.trim(PL.props, 1500, { "Beacons", "Spikes" })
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build Blizzard Realm zone")
return ("BlizzardRealm: props %d (%s), gate %d, ground %d parts; emitters %d, lights %d; zfix passes %s"):format(
	count(PL.props),
	table.concat(per, ", "),
	count(gate),
	count(ground),
	emitters,
	lights,
	table.concat(passes, ",")
)
