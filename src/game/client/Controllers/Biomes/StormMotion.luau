--!strict
-- Late-zone motion, client only (Config/StormMotion). Zone 14 Blizzard Realm: the snow vortex, its debris rings, the
-- turbine rotors and the anemometer turn (tag StormSpin, around the model pivot, angle from the clock so nothing
-- drifts); storm clouds strike now and then (tag StormLightning: hidden parts named Bolt flicker on, PointLights
-- flash); lamps pulse (tag StormBlink). Zone 15 Toy Factory adds StormTrack (the toy train and the conveyor presents
-- slide along their front and loop, the seam hidden in a tunnel / machine) and StormSwing (rocking horses, waddling
-- robots, swinging crane loads). Zone 16 Frozen Harbor adds StormBob (bobbing buoys, narwhals breaching out of ice
-- holes and diving back). Zone 17 North Pole Lab uses them all (radar dish, drone rings, snow cannons, cable car
-- gondolas, weather balloons, floating specimens, aurora-generator arcs). Zone 18 Snow Carnival adds StormOrbit (the
-- giant wheel turning with upright cabins and chasing rim bulbs, carousels with bobbing animals, skaters gliding round
-- the rink, the roller-coaster car round its loop) and StormFirework (a shell rises and bursts in a random colour now
-- and then, beside the lane, never over the landing spot). Zone 19 Aurora Kingdom adds StormAurora (brick aurora
-- curtains in the sky: their Neon slabs wave up and down and drift through the aurora colours). Only near the camera:
-- bounded lists of the NEAREST tagged items, rebuilt every RefreshSeconds.
-- ReducedMotion: nothing moves or flashes (every moved model goes back to its built pose, lamps stay steady, bolts
-- hidden, no fireworks).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.StormMotion)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)

local StormMotion = { Priority = 150 }

type Strike = { nextAt: number, busy: boolean }
type Rider = { model: Model, rel: CFrame, phase: number }
type Ride = {
	pivot: CFrame,
	hub: Model?,
	hubRel: CFrame?,
	riders: { Rider },
	bulbs: { { part: BasePart, phase: number } },
}

local base: { [Model]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local strikes: { [Model]: Strike } = setmetatable({}, { __mode = "k" }) :: any
local spinning: { Model } = {}
local tracking: { Model } = {}
local swinging: { Model } = {}
local bobbing: { Model } = {}
local storming: { Model } = {}
local blinking: { BasePart } = {}
local orbiting: { Model } = {}
local launchers: { BasePart } = {}
local rides: { [Model]: Ride } = setmetatable({}, { __mode = "k" }) :: any
local shots: { [BasePart]: Strike } = setmetatable({}, { __mode = "k" }) :: any
local fireColors: { Color3 } = {}
for _, hex in Config.Firework.Colors do
	table.insert(fireColors, Color3.fromHex(hex))
end
local rng = Random.new()

-- aurora curtains: each Ribbon slab's built CFrame / colour and its place along the curtain (cached on first use)
type Slab = { part: BasePart, cf: CFrame, color: Color3, along: number }
local curtains: { Model } = {}
local slabs: { [Model]: { Slab } } = setmetatable({}, { __mode = "k" }) :: any
local auroraColors: { Color3 } = {}
for _, hex in Config.Aurora.Colors do
	table.insert(auroraColors, Color3.fromHex(hex))
end

local function curtain(model: Model): { Slab }
	local list = slabs[model]
	if list then
		return list
	end
	list = {}
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Ribbon" then
			table.insert(
				list,
				{ part = d, cf = d.CFrame, color = d.Color, along = pivot:PointToObjectSpace(d.Position).X }
			)
		end
	end
	slabs[model] = list
	return list
end

-- a colour on the looping gradient Aurora.Colors at u (0..1)
local function auroraColor(u: number): Color3
	local n = #auroraColors - 1
	local x = (u % 1) * n
	local i = math.floor(x)
	return auroraColors[i + 1]:Lerp(auroraColors[math.min(i + 2, n + 1)], x - i)
end

local function attr(model: Model, name: string, default: number): number
	local v = model:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function stepCurtain(model: Model, now: number)
	local height = attr(model, "AuroraHeight", 6)
	local period = math.max(attr(model, "AuroraSeconds", 6), 0.5)
	local wave = math.max(attr(model, "AuroraWave", 120), 1)
	for _, s in curtain(model) do
		local u = s.along / wave
		s.part.CFrame = s.cf + Vector3.new(0, height * math.sin(2 * math.pi * (now / period + u)), 0)
		s.part.Color = auroraColor(now / Config.Aurora.ColorSeconds + u * 0.5)
	end
end

local function restoreCurtain(model: Model)
	for _, s in slabs[model] or {} do
		s.part.CFrame = s.cf
		s.part.Color = s.color
	end
end

local AXES = {
	X = function(a: number)
		return CFrame.Angles(a, 0, 0)
	end,
	Y = function(a: number)
		return CFrame.Angles(0, a, 0)
	end,
	Z = function(a: number)
		return CFrame.Angles(0, 0, a)
	end,
}

-- the (at most max) tagged items within studs of the camera, nearest first: the caps are shared by every zone, so the
-- zone under the camera always gets its share (zone 17 North Pole Lab)
local found: { { item: any, dist: number } } = {}
local function byDist(a: { item: any, dist: number }, b: { item: any, dist: number }): boolean
	return a.dist < b.dist
end
local function near(list: { any }, tag: string, studs: number, max: number, camera: Vector3)
	table.clear(list)
	table.clear(found)
	for _, item in CollectionService:GetTagged(tag) do
		if item:IsDescendantOf(workspace) then
			local pos = if item:IsA("Model") then item:GetPivot().Position else (item :: BasePart).Position
			local dist = (pos - camera).Magnitude
			if dist <= studs then
				table.insert(found, { item = item, dist = dist })
			end
		end
	end
	if #found > max then
		table.sort(found, byDist)
	end
	for i = 1, math.min(#found, max) do
		table.insert(list, found[i].item)
	end
end

local function num(model: Model, name: string, default: number): number
	local v = model:GetAttribute(name)
	return if type(v) == "number" then v else default
end

-- the pose a model was built in (cached the first time it is moved)
local function built(model: Model): CFrame
	local cf = base[model]
	if not cf then
		cf = model:GetPivot()
		base[model] = cf
	end
	return cf
end

-- a ride's built layout, relative to its pivot (cached the first time it turns)
local AXIS_VECTOR = { X = Vector3.xAxis, Y = Vector3.yAxis, Z = Vector3.zAxis }
local function ride(model: Model): Ride
	local r = rides[model]
	if r then
		return r
	end
	local pivot = model:GetPivot()
	local axis = AXIS_VECTOR[model:GetAttribute("OrbitAxis") or "Y"] or Vector3.yAxis
	local hub = model:FindFirstChild("Hub")
	r = {
		pivot = pivot,
		hub = if hub and hub:IsA("Model") then hub else nil,
		hubRel = if hub and hub:IsA("Model") then pivot:ToObjectSpace(hub:GetPivot()) else nil,
		riders = {},
		bulbs = {},
	}
	local list = {}
	for _, child in model:GetChildren() do
		if child:IsA("Model") and child ~= r.hub then
			table.insert(list, child)
		end
	end
	for i, child in list do
		table.insert(r.riders, { model = child, rel = pivot:ToObjectSpace(child:GetPivot()), phase = i / #list })
	end
	-- a bulb's chase phase = its angle round the axis (0..1)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Bulb" then
			local o = pivot:PointToObjectSpace(d.Position)
			local u, v
			if axis == Vector3.xAxis then
				u, v = o.Y, o.Z
			elseif axis == Vector3.zAxis then
				u, v = o.X, o.Y
			else
				u, v = o.Z, o.X
			end
			table.insert(r.bulbs, { part = d, phase = (math.atan2(v, u) / (2 * math.pi)) % 1 })
		end
	end
	rides[model] = r
	return r
end

local function restoreRide(model: Model)
	local r = rides[model]
	if not r then
		return
	end
	if r.hub and r.hubRel then
		r.hub:PivotTo(r.pivot * r.hubRel)
	end
	for _, rider in r.riders do
		rider.model:PivotTo(r.pivot * rider.rel)
	end
	for _, b in r.bulbs do
		b.part.LocalTransparencyModifier = 0
	end
end

local function stepRide(model: Model, now: number)
	local r = ride(model)
	local axisName = model:GetAttribute("OrbitAxis") or "Y"
	local turn = AXES[axisName] or AXES.Y
	local axis = AXIS_VECTOR[axisName] or Vector3.yAxis
	local speed = num(model, "OrbitSpeed", 20)
	local angle = (math.rad(speed) * now) % (2 * math.pi)
	local rot = turn(angle)
	if r.hub and r.hubRel then
		r.hub:PivotTo(r.pivot * rot * r.hubRel)
	end
	local stretch = math.max(num(model, "OrbitStretch", 1), 0.05)
	local squash = Vector3.new(1, 1, 1 / stretch)
	local unsquash = Vector3.new(1, 1, stretch)
	local upright = model:GetAttribute("OrbitUpright") == true
	local bobHeight = num(model, "OrbitBob", 0)
	local bobPeriod = math.max(num(model, "OrbitBobSeconds", 2), 0.2)
	local ahead = if stretch ~= 1 and not upright then turn(angle + (if speed >= 0 then 0.02 else -0.02)) else nil
	for _, rider in r.riders do
		local flat = rider.rel.Position * squash
		local p = (rot * flat) * unsquash
		local turned
		if upright then
			turned = rider.rel.Rotation
		elseif ahead then
			-- on an oval the rider faces the way it glides (a turned circle's tangent would be off)
			turned = CFrame.lookAt(p, (ahead * flat) * unsquash, axis).Rotation
		else
			turned = rot * rider.rel.Rotation
		end
		if bobHeight ~= 0 then
			p += axis * bobHeight * math.sin(2 * math.pi * (now / bobPeriod + rider.phase))
		end
		rider.model:PivotTo(r.pivot * CFrame.new(p) * turned)
	end
	local chase = num(model, "OrbitChase", 0)
	if chase ~= 0 and #r.bulbs > 0 then
		local waves = math.max(num(model, "OrbitChaseWaves", 3), 1)
		local dim = Config.Orbit.DimTransparency
		for _, b in r.bulbs do
			local s = 0.5 + 0.5 * math.sin(2 * math.pi * (now * chase - b.phase * waves))
			b.part.LocalTransparencyModifier = (1 - s) * dim
		end
	end
end

-- a firework: the shell climbs from the Launch attachment, then the part bursts in one random colour and flashes
local function fire(part: BasePart, state: Strike)
	state.busy = true
	local cfg = Config.Firework
	local launch = part:FindFirstChild("Launch")
	local trail = launch and launch:FindFirstChild("Trail")
	local burst = part:FindFirstChild("Burst")
	local flash = part:FindFirstChildOfClass("PointLight")
	local color = fireColors[rng:NextInteger(1, #fireColors)]
	task.spawn(function()
		if trail and trail:IsA("ParticleEmitter") then
			trail.Color = ColorSequence.new(Color3.new(1, 0.95, 0.85), color)
			trail:Emit(cfg.Trail)
		end
		task.wait(cfg.RiseSeconds)
		if burst and burst:IsA("ParticleEmitter") and not Juice.Reduced() then
			burst.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3), color)
			burst:Emit(cfg.Burst)
			if flash then
				flash.Color = color
				flash.Brightness = cfg.Brightness
				task.wait(cfg.FlashSeconds)
				flash.Brightness = 0
			end
		end
		state.busy = false
	end)
end

local function restore()
	for model, cf in base do
		if model.Parent then
			model:PivotTo(cf)
		end
	end
	for model in rides do
		if model.Parent then
			restoreRide(model)
		end
	end
	for model in slabs do
		if model.Parent then
			restoreCurtain(model)
		end
	end
	for _, lamp in blinking do
		lamp.LocalTransparencyModifier = 0
	end
end

local function setBolts(model: Model, on: boolean, brightness: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Bolt" then
			d.Transparency = if on then 0 else 1
		elseif d:IsA("PointLight") then
			d.Brightness = brightness
		end
	end
end

local function strike(model: Model, state: Strike)
	state.busy = true
	local p = Config.Lightning.Pattern
	task.spawn(function()
		setBolts(model, true, Config.Lightning.Brightness)
		task.wait(p[1])
		setBolts(model, false, Config.Lightning.Brightness * 0.3)
		task.wait(p[2])
		setBolts(model, true, Config.Lightning.Brightness)
		task.wait(p[3])
		setBolts(model, false, 0)
		state.busy = false
	end)
end

function StormMotion:Start()
	local reduced = Juice.Reduced()
	local refreshAt = 0
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local now = os.clock()
		local nowReduced = Juice.Reduced()
		if nowReduced ~= reduced then
			reduced = nowReduced
			if reduced then
				restore()
			end
		end
		if now >= refreshAt then
			refreshAt = now + Config.RefreshSeconds
			local cam = camera.CFrame.Position
			near(spinning, Config.Tags.Spin, Config.Spin.Studs, Config.Spin.Max, cam)
			near(tracking, Config.Tags.Track, Config.Track.Studs, Config.Track.Max, cam)
			near(swinging, Config.Tags.Swing, Config.Swing.Studs, Config.Swing.Max, cam)
			near(bobbing, Config.Tags.Bob, Config.Bob.Studs, Config.Bob.Max, cam)
			near(storming, Config.Tags.Lightning, Config.Lightning.Studs, Config.Lightning.Max, cam)
			near(orbiting, Config.Tags.Orbit, Config.Orbit.Studs, Config.Orbit.Max, cam)
			near(launchers, Config.Tags.Firework, Config.Firework.Studs, Config.Firework.Max, cam)
			near(curtains, Config.Tags.Aurora, Config.Aurora.Studs, Config.Aurora.Max, cam)
			for _, lamp in blinking do
				lamp.LocalTransparencyModifier = 0
			end
			near(blinking, Config.Tags.Blink, Config.Blink.Studs, Config.Blink.Max, cam)
		end
		if reduced then
			return
		end
		for _, model in spinning do
			local cf = built(model)
			local axis = AXES[model:GetAttribute("SpinAxis") or "Y"] or AXES.Y
			local speed = model:GetAttribute("SpinSpeed")
			local angle = math.rad(if type(speed) == "number" then speed else 30) * now
			model:PivotTo(cf * axis(angle % (2 * math.pi)))
		end
		for _, model in tracking do
			local cf = built(model)
			local length = math.max(num(model, "TrackLength", 1), 1)
			local phase = num(model, "TrackPhase", 0)
			local travelled = (now * num(model, "TrackSpeed", 0) + phase) % length
			model:PivotTo(cf * CFrame.new(0, 0, phase - travelled))
		end
		for _, model in swinging do
			local cf = built(model)
			local axis = AXES[model:GetAttribute("SwingAxis") or "Z"] or AXES.Z
			local period = math.max(num(model, "SwingSeconds", 2), 0.2)
			local t = now / period + num(model, "SwingPhase", 0)
			model:PivotTo(cf * axis(math.rad(num(model, "SwingAngle", 0)) * math.sin(2 * math.pi * t)))
		end
		for _, model in bobbing do
			local cf = built(model)
			local period = math.max(num(model, "BobSeconds", 3), 0.2)
			local u = (now / period + num(model, "BobPhase", 0)) % 1
			local duty = math.clamp(num(model, "BobDuty", 1), 0.05, 1)
			local height, tilt, travel =
				num(model, "BobHeight", 1), num(model, "BobTilt", 0), num(model, "BobTravel", 0)
			if duty >= 1 then
				model:PivotTo(cf * CFrame.new(0, height * math.sin(2 * math.pi * u), 0))
			elseif u < duty then
				local s = u / duty -- 0 .. 1 through one leap
				model:PivotTo(
					cf
						* CFrame.new(0, height * math.sin(math.pi * s), -travel * (s - 0.5))
						* CFrame.Angles(math.rad(tilt * math.cos(math.pi * s)), 0, 0)
				)
			else
				model:PivotTo(cf)
			end
		end
		for _, model in storming do
			local state = strikes[model]
			if not state then
				state = { nextAt = now + rng:NextNumber(0, Config.Lightning.GapMax), busy = false }
				strikes[model] = state
			end
			if not state.busy and now >= state.nextAt then
				state.nextAt = now + rng:NextNumber(Config.Lightning.GapMin, Config.Lightning.GapMax)
				strike(model, state)
			end
		end
		for _, model in curtains do
			stepCurtain(model, now)
		end
		for _, model in orbiting do
			stepRide(model, now)
		end
		for _, part in launchers do
			local state = shots[part]
			if not state then
				state = { nextAt = now + rng:NextNumber(0.5, Config.Firework.GapMax), busy = false }
				shots[part] = state
			end
			if not state.busy and now >= state.nextAt then
				state.nextAt = now + rng:NextNumber(Config.Firework.GapMin, Config.Firework.GapMax)
				fire(part, state)
			end
		end
		local pulse = 0.5 + 0.5 * math.sin(now * 2 * math.pi / Config.Blink.Seconds)
		for _, lamp in blinking do
			lamp.LocalTransparencyModifier = pulse * Config.Blink.DimTransparency
		end
	end)
end

return StormMotion
