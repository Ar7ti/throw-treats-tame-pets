-- Per-zone lighting: each biome gets its own time of day, outdoor ambient, atmosphere and tint.
-- Blends over BLEND studs around every zone border, driven by the camera Z (follows the treat on a throw).
-- Exported from the place (it lived only there) to src/game/place; mapped to StarterPlayerScripts.ZoneAtmosphere.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local BLEND = 24
local C = Color3.fromRGB
local ZONES = {
	SnowyMeadow = {
		clock = 14,
		out = C(128, 140, 165),
		bright = 3.4,
		atm = C(186, 224, 255),
		decay = C(96, 156, 235),
		dens = 0.24,
		haze = 0,
		tint = C(255, 255, 255),
	}, -- lobby + plots: bright, saturated
	PineForest = {
		clock = 15.5,
		out = C(80, 96, 84),
		bright = 2.8,
		atm = C(196, 222, 204),
		decay = C(92, 120, 100),
		dens = 0.32,
		haze = 0.5,
		tint = C(246, 255, 246),
	},
	FrozenLake = {
		clock = 13,
		out = C(96, 112, 140),
		bright = 3.2,
		atm = C(206, 236, 255),
		decay = C(120, 160, 210),
		dens = 0.30,
		haze = 0.3,
		tint = C(236, 248, 255),
	},
	IceCaves = {
		clock = 17,
		out = C(70, 100, 150),
		bright = 1.6,
		atm = C(110, 160, 215),
		decay = C(50, 80, 140),
		dens = 0.42,
		haze = 1,
		tint = C(205, 230, 255),
	},
	AuroraPeak = {
		clock = 18,
		out = C(120, 96, 150),
		bright = 2,
		atm = C(196, 164, 230),
		decay = C(120, 80, 170),
		dens = 0.36,
		haze = 1.2,
		tint = C(240, 226, 255),
	},
	SantasVillage = {
		clock = 16.6,
		out = C(130, 96, 80),
		bright = 2.6,
		atm = C(255, 214, 196),
		decay = C(200, 120, 100),
		dens = 0.30,
		haze = 0.8,
		tint = C(255, 242, 228),
	},
	PolarNight = {
		clock = 24.5,
		out = C(110, 125, 175),
		bright = 2,
		atm = C(40, 52, 96),
		decay = C(30, 36, 70),
		dens = 0.35,
		haze = 1,
		tint = C(210, 224, 255),
	},
	GingerbreadTown = {
		clock = 17.2,
		out = C(140, 100, 90),
		bright = 2.6,
		atm = C(255, 206, 196),
		decay = C(210, 120, 110),
		dens = 0.30,
		haze = 1,
		tint = C(255, 238, 230),
	},
	IceAgeValley = {
		clock = 12,
		out = C(110, 118, 132),
		bright = 2.4,
		atm = C(214, 222, 232),
		decay = C(150, 160, 180),
		dens = 0.42,
		haze = 1.6,
		tint = C(232, 240, 250),
	},
	UnderIceSea = {
		clock = 14,
		out = C(60, 120, 190),
		bright = 1.6,
		atm = C(40, 110, 180),
		decay = C(20, 70, 140),
		dens = 0.55,
		haze = 2.2,
		tint = C(170, 212, 255),
	},
	HotSprings = {
		clock = 15,
		out = C(120, 110, 104),
		bright = 2.6,
		atm = C(234, 230, 224),
		decay = C(190, 170, 150),
		dens = 0.48,
		haze = 2.6,
		tint = C(255, 246, 236),
	},
	FrostGiantRuins = {
		clock = 17.8,
		out = C(90, 110, 150),
		bright = 2.2,
		atm = C(170, 190, 225),
		decay = C(90, 110, 160),
		dens = 0.40,
		haze = 1.5,
		tint = C(225, 235, 255),
	},
	CrystalPalace = {
		clock = 17.9,
		out = C(185, 185, 220),
		bright = 2.6,
		atm = C(220, 205, 255),
		decay = C(140, 120, 215),
		dens = 0.30,
		haze = 0.9,
		tint = C(248, 246, 255),
	}, -- ice-festival blue hour: lilac haze so the neon crystals glow (zone 13)
	BlizzardRealm = {
		clock = 16.6,
		out = C(116, 124, 146),
		bright = 1.6,
		atm = C(166, 172, 186),
		decay = C(78, 88, 110),
		dens = 0.33,
		haze = 3.2,
		tint = C(228, 232, 242),
	}, -- thundersnow storm: a high grey haze greys the sky (Haze), low Density keeps the lane clear (zone 14)
	ToyFactory = {
		clock = 13.2,
		out = C(156, 124, 96),
		bright = 3.1,
		atm = C(255, 228, 188),
		decay = C(236, 150, 86),
		dens = 0.26,
		haze = 0.4,
		tint = C(255, 244, 226),
	}, -- Santa's toy factory at midday: warm golden light, the opposite of the cold storm before it (zone 15)
	FrozenHarbor = {
		clock = 18.3,
		out = C(118, 136, 186),
		bright = 1.7,
		atm = C(84, 106, 160),
		decay = C(255, 172, 104),
		dens = 0.3,
		haze = 1.4,
		tint = C(226, 234, 255),
	}, -- a frozen fishing harbour at dusk: navy blue hour with a last orange glow so the lanterns shine (zone 16)
	NorthPoleLab = {
		clock = 11.4,
		out = C(150, 176, 184),
		bright = 3.5,
		atm = C(214, 246, 236),
		decay = C(120, 214, 182),
		dens = 0.24,
		haze = 0.5,
		tint = C(240, 255, 248),
	}, -- a polar research base on a bright clear day: crisp white light with a cool mint cast for the green neon (zone 17)
	SnowCarnival = {
		clock = 20.9,
		out = C(158, 118, 200),
		bright = 2.3,
		atm = C(112, 66, 150),
		decay = C(255, 128, 200),
		dens = 0.3,
		haze = 1.3,
		tint = C(255, 236, 252),
	}, -- a winter funfair at night: violet sky with a pink glow on the horizon so the bulbs and fireworks shine (zone 18)
	AuroraKingdom = {
		clock = 23.6,
		out = C(110, 140, 200),
		bright = 2.2,
		atm = C(36, 64, 120),
		decay = C(90, 230, 170),
		dens = 0.28,
		haze = 1.1,
		tint = C(236, 248, 255),
	}, -- a royal kingdom at midnight: deep blue night, an aurora-green glow on the horizon, moonlit snow (zone 19)
}
-- zone order by front edge (Biome attribute FrontZ; models replicate even when their parts are streamed out)
local list = {}
local function rebuild()
	local l = {}
	for _, b in ipairs(workspace:WaitForChild("Biomes"):GetChildren()) do
		local cfg, z = ZONES[b.Name], b:GetAttribute("FrontZ")
		if cfg and z then
			table.insert(l, { z = z, cfg = cfg })
		end
	end
	table.sort(l, function(x, y)
		return x.z > y.z
	end)
	list = l
end
rebuild()
task.spawn(function()
	for _ = 1, 30 do
		task.wait(2)
		rebuild()
	end -- bounded: catch late-replicating biomes
end)
local atm = Lighting:FindFirstChildOfClass("Atmosphere")
if not atm then
	atm = Instance.new("Atmosphere")
	atm.Parent = Lighting
end
local cc = Lighting:FindFirstChild("ZoneTint") or Instance.new("ColorCorrectionEffect")
cc.Name = "ZoneTint"
cc.Parent = Lighting
local function lerp(a, b, t)
	return a + (b - a) * t
end
local function mix(a, b, t)
	return {
		clock = lerp(a.clock, b.clock, t),
		out = a.out:Lerp(b.out, t),
		bright = lerp(a.bright, b.bright, t),
		atm = a.atm:Lerp(b.atm, t),
		decay = a.decay:Lerp(b.decay, t),
		dens = lerp(a.dens, b.dens, t),
		haze = lerp(a.haze, b.haze, t),
		tint = a.tint:Lerp(b.tint, t),
	}
end
local function sample(z)
	if #list == 0 then
		return nil
	end
	local cur = list[1].cfg
	for i = 2, #list do
		local e = list[i]
		if z <= e.z + BLEND / 2 then
			local t = math.clamp((e.z + BLEND / 2 - z) / BLEND, 0, 1)
			cur = (t >= 1) and e.cfg or mix(cur, e.cfg, t)
			if t < 1 then
				return cur
			end
		else
			break
		end
	end
	return cur
end
-- This script is the ONLY writer of the Atmosphere (it writes every frame). A weather event never writes it: the
-- client Weather controller publishes a light lift as Lighting attributes (Blizzard: Config/Events.Visual.BlizzardHaze)
-- and it is faded in / out here and added, capped: never below the zone's own value, never above the cap
--.
local LIFT_FADE_SECONDS = 1.4
local lift = { t = 0, dens = 0, densMax = 0, haze = 0, hazeMax = 0 }
local function stepLift(dt)
	local dens, densMax = Lighting:GetAttribute("WeatherDensityAdd"), Lighting:GetAttribute("WeatherDensityMax")
	local haze, hazeMax = Lighting:GetAttribute("WeatherHazeAdd"), Lighting:GetAttribute("WeatherHazeMax")
	local on = type(dens) == "number"
		and type(densMax) == "number"
		and type(haze) == "number"
		and type(hazeMax) == "number"
	if on then
		lift.dens, lift.densMax, lift.haze, lift.hazeMax = dens, densMax, haze, hazeMax
	end
	local step = dt / LIFT_FADE_SECONDS
	lift.t = math.clamp(lift.t + (if on then step else -step), 0, 1)
end
local function lifted(value, add, cap)
	if lift.t <= 0 then
		return value
	end
	return math.max(value, math.min(value + add * lift.t, cap))
end
local smooth
RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local target = sample(cam.CFrame.Position.Z)
	if not target then
		return
	end
	smooth = smooth and mix(smooth, target, math.clamp(dt * 4, 0, 1)) or target
	Lighting.ClockTime = smooth.clock % 24
	Lighting.OutdoorAmbient = smooth.out
	Lighting.Brightness = smooth.bright
	atm.Color = smooth.atm
	atm.Decay = smooth.decay
	stepLift(dt)
	-- a giant's far reveal shot asks for less haze (Lighting attr RevealHazeKeep 0..1, set and cleared by
	-- Controllers/Throw/_GiftReveal)
	local keep = Lighting:GetAttribute("RevealHazeKeep")
	keep = if type(keep) == "number" then math.clamp(keep, 0, 1) else 1
	atm.Density = lifted(smooth.dens, lift.dens, lift.densMax) * keep
	atm.Haze = lifted(smooth.haze, lift.haze, lift.hazeMax) * keep
	cc.TintColor = smooth.tint
end)

-- Zone gates: always pass-through (no collision); fade out while the camera flies through so they never block the view.
local FADE_NEAR, FADE_FAR, MAX_FADE = 6, 36, 0.85
local gates = {} -- [Model] = { z = number, parts = {BasePart}, value = number }
local function track(gate)
	if gates[gate] or not gate:GetAttribute("GateZ") then
		return
	end
	local g = { z = gate:GetAttribute("GateZ"), parts = {}, value = 0 }
	for _, d in ipairs(gate:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(g.parts, d)
		end
	end
	gate.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			table.insert(g.parts, d)
			d.LocalTransparencyModifier = g.value
		end
	end)
	gates[gate] = g
end
local function scanGates()
	for _, b in ipairs(workspace.Biomes:GetChildren()) do
		local gate = b:FindFirstChild("Gate")
		if gate then
			track(gate)
		end
	end
end
scanGates()
task.spawn(function()
	for _ = 1, 30 do
		task.wait(2)
		scanGates()
	end
end)
RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local p = cam.CFrame.Position
	for _, g in pairs(gates) do
		local d = math.abs(p.Z - g.z)
		local t = (math.abs(p.X) < 50) and math.clamp(1 - (d - FADE_NEAR) / (FADE_FAR - FADE_NEAR), 0, 1) * MAX_FADE
			or 0
		if math.abs(t - g.value) > 0.02 or (t == 0 and g.value ~= 0) then
			g.value = t
			for _, part in ipairs(g.parts) do
				part.LocalTransparencyModifier = t
			end
		end
	end
end)
