--!strict
-- Weather world effects on this client (#98; workstream D 2026-11-25: one per rotation event). Reads only the
-- server-published workspace attributes (WeatherId / WeatherStartsAt / WeatherEndsAt). Snowfall and Gift Snowfall:
-- calm snow; Blizzard: dense two-layer snow + a light capped haze + wind sound; Wind: blowing snow streaks along a swaying
-- gust + calm snow + wind sound + props tagged WindSway lean; Aurora Night: night sky ribbons; Golden Hour: a warm
-- wash. Every emitter is created once and only switched on / off; every look is restored when its event ends.
-- Bounded particles (Config/Events.Visual). ReducedMotion: no near-camera rush layer, no gust sway, no swaying props.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Events)
local Sound = require(Shared.Features.Services.SoundController.soundController)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Flight = require(script.Parent.Throw._Flight)
local Weather = {}
local visual = Config.Visual

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function handleGifts(parent: Folder)
	local giftFolder = workspace:WaitForChild(Config.Folder, 10)
	if not giftFolder then
		return
	end
	local models: { [Instance]: Model } = {}
	local function remove(child: Instance)
		local model = models[child]
		if model then
			models[child] = nil
			model:Destroy()
		end
	end
	local function add(child: Instance)
		if not child:IsA("BasePart") or models[child] then
			return
		end
		local settings = Config.Gift
		local arrives = child:GetAttribute("Arrives")
		if type(arrives) ~= "number" then
			return
		end
		local remaining = math.clamp(arrives - workspace:GetServerTimeNow(), 0, settings.FallSeconds)
		local finish = child.CFrame
		local start = finish + Vector3.yAxis * (remaining / settings.FallSeconds * settings.FallHeight)
		local model = Flight.pickup("Gift", start, parent)
		models[child] = model
		if remaining > 0 then
			local pose = Instance.new("CFrameValue")
			pose.Value = start
			pose.Parent = model
			local move =
				TweenService:Create(pose, TweenInfo.new(remaining, Enum.EasingStyle.Linear), { Value = finish })
			pose.Changed:Connect(function(cf)
				model:PivotTo(cf)
			end)
			move:Play()
		end
	end
	giftFolder.ChildAdded:Connect(add)
	giftFolder.ChildRemoved:Connect(remove)
	for _, child in giftFolder:GetChildren() do
		add(child)
	end
end

local function emitter(
	parent: Instance,
	name: string,
	area: number,
	rate: number,
	size: { Start: number, End: number },
	lifetime: { Min: number, Max: number },
	speed: { Min: number, Max: number },
	wind: { X: number, Y: number, Z: number }?
): (BasePart, ParticleEmitter)
	local volume = Instance.new("Part")
	volume.Name = name
	volume.Anchored = true
	volume.CanCollide, volume.CanQuery, volume.CanTouch = false, false, false
	volume.Transparency = 1
	volume.Size = Vector3.new(area, 1, area)
	volume.Parent = parent
	local snow = Instance.new("ParticleEmitter")
	snow.Enabled = false
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Shape = Enum.ParticleEmitterShape.Box
	snow.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	snow.Texture = visual.SnowTexture
	snow.Rate = rate
	snow.Size = NumberSequence.new(size.Start, size.End)
	snow.Lifetime = NumberRange.new(lifetime.Min, lifetime.Max)
	snow.Speed = NumberRange.new(speed.Min, speed.Max)
	snow.Transparency = NumberSequence.new(0.2, 0.6)
	snow.SpreadAngle = Vector2.new(10, 30)
	local slant = wind or visual.SnowWind
	snow.Acceleration = Vector3.new(slant.X, slant.Y, slant.Z)
	snow.Drag = visual.SnowDrag
	snow.Parent = volume
	return volume, snow
end

-- The Blizzard's two snow layers (far: big flakes over SnowArea; near: fast streaks around the camera) and wind.
local function snowPool(parent: Folder): (BasePart, ParticleEmitter, BasePart, ParticleEmitter)
	local volume, snow = emitter(
		parent,
		"WeatherSnowVolume",
		visual.SnowArea,
		visual.SnowRate,
		visual.SnowSize,
		visual.SnowLifetime,
		visual.SnowSpeed
	)
	local near = visual.Near
	local nearVolume, nearSnow =
		emitter(parent, "WeatherSnowNear", near.Area, near.Rate, near.Size, near.Lifetime, near.Speed)
	-- The wind sound is soundController's BlizzardWind / BreezeWind loop.
	return volume, snow, nearVolume, nearSnow
end
-- Light haze for the Blizzard only (the Blizzard never hurts visibility; the whole lane to the far
-- zones and the landing spot stay clearly visible). Nothing here writes the Atmosphere: the place's ZoneAtmosphere
-- (src/game/place) is its only writer and fades in this small, capped Density / Haze lift published as Lighting
-- attributes. No fog, no colour wash, no screen overlay. The returned function takes the lift away.
local HAZE_KEYS = { "WeatherDensityAdd", "WeatherDensityMax", "WeatherHazeAdd", "WeatherHazeMax" }
local function startHaze(): () -> ()
	local look = visual.BlizzardHaze
	Lighting:SetAttribute("WeatherDensityAdd", look.DensityAdd)
	Lighting:SetAttribute("WeatherDensityMax", look.MaxDensity)
	Lighting:SetAttribute("WeatherHazeAdd", look.HazeAdd)
	Lighting:SetAttribute("WeatherHazeMax", look.MaxHaze)
	return function()
		for _, key in HAZE_KEYS do
			Lighting:SetAttribute(key, nil)
		end
	end
end

-- Calm snow (Snowfall, Gift Snowfall, under the Wind streaks): slow flakes over a wide area around the camera.
local function calmPool(parent: Folder): (BasePart, ParticleEmitter)
	local calm = visual.Calm
	local volume, snow =
		emitter(parent, "WeatherSnowCalm", calm.Area, calm.Rate, calm.Size, calm.Lifetime, calm.Speed, calm.Wind)
	snow.Drag = 0
	snow.Transparency = NumberSequence.new(0.15, 0.5)
	return volume, snow
end

-- Wind: thin streaks blown sideways (the volume's +X face emits; the loop turns the volume with the gust).
local function windPool(parent: Folder): (BasePart, ParticleEmitter)
	local wind = visual.Wind
	local volume, streaks = emitter(
		parent,
		"WeatherWindStreaks",
		wind.Area,
		wind.Rate,
		wind.Size,
		wind.Lifetime,
		wind.Speed,
		{ X = 0, Y = 0, Z = 0 }
	)
	volume.Size = Vector3.new(4, wind.Area / 3, wind.Area)
	streaks.EmissionDirection = Enum.NormalId.Right
	streaks.SpreadAngle = Vector2.new(4, 4)
	streaks.Drag = 0
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = NumberSequence.new(wind.Squash)
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35),
		NumberSequenceKeypoint.new(0.8, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	return volume, streaks
end

-- The gust direction now (a slow sway around Wind.Yaw; fixed under ReducedMotion).
local function gustYaw(now: number, reduced: boolean): number
	local wind = visual.Wind
	if reduced then
		return math.rad(wind.Yaw)
	end
	return math.rad(wind.Yaw + math.sin(now * 2 * math.pi / wind.GustSeconds) * wind.GustDegrees)
end

-- Props tagged Wind.SwayTag near the camera lean with the wind (at most SwayMax, list refreshed each second); the
-- returned function puts every one back exactly where it was.
local function startSway(): () -> ()
	local wind = visual.Wind
	local originals: { [Instance]: CFrame } = {}
	local swaying: { Instance } = {}
	local nextScan = 0
	local function restore(item: Instance)
		local original = originals[item]
		if original and item.Parent then
			if item:IsA("Model") then
				item:PivotTo(original)
			elseif item:IsA("BasePart") then
				item.CFrame = original
			end
		end
		originals[item] = nil
	end
	local connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + 1
			local camera = cameraPosition()
			local keep: { [Instance]: boolean } = {}
			table.clear(swaying)
			for _, item in CollectionService:GetTagged(wind.SwayTag) do
				if #swaying >= wind.SwayMax then
					break
				end
				local pivot = if item:IsA("Model") or item:IsA("BasePart") then (item :: any):GetPivot() else nil
				if pivot and (pivot.Position - camera).Magnitude <= wind.SwayStuds then
					table.insert(swaying, item)
					keep[item] = true
					originals[item] = originals[item] or pivot
				end
			end
			for item in originals do
				if not keep[item] then
					restore(item)
				end
			end
		end
		local angle = math.rad(wind.SwayDegrees) * math.sin(now * 2 * math.pi / wind.SwaySeconds)
		for _, item in swaying do
			local original = originals[item]
			if original and item.Parent then
				if item:IsA("Model") then
					item:PivotTo(original * CFrame.Angles(0, 0, angle)) -- a model leans around its pivot (its foot)
				elseif item:IsA("BasePart") then
					local foot = CFrame.new(0, -item.Size.Y / 2, 0)
					item.CFrame = original * foot * CFrame.Angles(0, 0, angle) * foot:Inverse()
				end
			end
		end
	end)
	return function()
		connection:Disconnect()
		for item in originals do
			restore(item)
		end
	end
end

-- Golden Hour: a warm colour wash over the whole view, removed when it ends.
local function startGolden(): () -> ()
	local filter = Instance.new("ColorCorrectionEffect")
	filter.Name = "GoldenHourColor"
	filter.Parent = Lighting
	TweenService:Create(filter, TweenInfo.new(visual.TweenSeconds), {
		TintColor = Color3.fromHex(visual.GoldenTint),
		Brightness = visual.GoldenBrightness,
	}):Play()
	return function()
		filter:Destroy()
	end
end

local function ribbons(position: Vector3, parent: Folder): Folder
	local folder = Instance.new("Folder")
	folder.Name = "AuroraRibbons"
	folder.Parent = parent
	for index, ribbon in visual.Ribbons do
		local anchor = Instance.new("Part")
		anchor.Anchored = true
		anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
		anchor.Transparency = 1
		anchor.Position = position + Vector3.new(0, ribbon.Height, visual.RibbonDepth + index * 8)
		anchor.Parent = folder
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(-visual.RibbonHalfWidth, 0, 0)
		a1.Position = Vector3.new(visual.RibbonHalfWidth, 0, 0)
		a0.Orientation = Vector3.new(0, 0, 28)
		a1.Orientation = Vector3.new(0, 0, -24)
		a0.Parent, a1.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = ribbon.Width, ribbon.Width
		beam.CurveSize0, beam.CurveSize1 = visual.RibbonCurve, visual.RibbonCurve
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Color = ColorSequence.new(Color3.fromHex(ribbon.Color))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.3),
			NumberSequenceKeypoint.new(0.7, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = anchor
	end
	return folder
end

local function startAurora(parent: Folder): () -> ()
	local map = workspace:FindFirstChild("Map")
	local origin = map and map:FindFirstChild("ThrowOrigin")
	local point = if origin and origin:IsA("BasePart") then origin.Position else cameraPosition()
	local sky = ribbons(point, parent)
	local time, brightness, fog = Lighting.ClockTime, Lighting.Brightness, Lighting.FogColor
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local originalColor = atmosphere and atmosphere.Color
	local tweenInfo = TweenInfo.new(visual.TweenSeconds)
	local lighting = TweenService:Create(Lighting, tweenInfo, {
		ClockTime = visual.AuroraClock,
		Brightness = visual.AuroraBrightness,
		FogColor = Color3.fromHex(visual.AuroraFog),
	})
	lighting:Play()
	if atmosphere then
		TweenService:Create(atmosphere, tweenInfo, { Color = Color3.fromHex(visual.AuroraAtmosphere) }):Play()
	end
	local filter = Instance.new("ColorCorrectionEffect")
	filter.Name = "AuroraColor"
	filter.Parent = Lighting
	TweenService:Create(filter, tweenInfo, { TintColor = Color3.fromHex(visual.AuroraTint) }):Play()
	local sting = Sound:PlaySFXCopy(visual.AuroraSound) -- levelled in Config/Audio

	return function()
		sky:Destroy()
		filter:Destroy()
		if sting then
			sting:Stop()
		end
		TweenService:Create(Lighting, tweenInfo, { ClockTime = time, Brightness = brightness, FogColor = fog }):Play()
		if atmosphere and originalColor then
			TweenService:Create(atmosphere, tweenInfo, { Color = originalColor }):Play()
		end
	end
end

function Weather:Start()
	local parent = Instance.new("Folder")
	parent.Name = "LocalWeather"
	parent.Parent = workspace
	task.spawn(handleGifts, parent)
	local volume, snow, nearVolume, nearSnow = snowPool(parent)
	local calmVolume, calmSnow = calmPool(parent)
	local windVolume, streaks = windPool(parent)
	local stopAurora: (() -> ())? = nil
	local stopHaze: (() -> ())? = nil
	local stopSway: (() -> ())? = nil
	local stopGolden: (() -> ())? = nil
	local previous = ""
	local joinedAt = os.clock()
	local wasReduced = Juice.Reduced()
	while true do
		local id = workspace:GetAttribute("WeatherId")
		local startAt = workspace:GetAttribute("WeatherStartsAt")
		local endAt = workspace:GetAttribute("WeatherEndsAt")
		local now = workspace:GetServerTimeNow()
		local active = if type(id) == "string"
				and type(startAt) == "number"
				and type(endAt) == "number"
				and now >= startAt
				and now < endAt
			then id
			else ""
		local reduced = Juice.Reduced()
		if (active ~= previous or reduced ~= wasReduced) and stopSway then
			stopSway()
			stopSway = nil
		end
		wasReduced = reduced
		if active ~= previous and stopGolden then
			stopGolden()
			stopGolden = nil
		end
		if active ~= previous then
			if stopAurora then
				stopAurora()
				stopAurora = nil
			end
			if stopHaze then
				stopHaze()
				stopHaze = nil
			end
			snow.Enabled = active == "Blizzard"
			calmSnow.Enabled = active == "Snowfall" or active == "GiftSnowfall" or active == "Wind"
			streaks.Enabled = active == "Wind"
			if snow.Enabled then
				stopHaze = startHaze()
			end
			Sound:SetLoop(visual.BlizzardWindSound, snow.Enabled)
			Sound:SetLoop(visual.BreezeWindSound, streaks.Enabled)
			-- A weather event begins: sleigh bells. Not for the event already running when the player joins.
			if active ~= "" and os.clock() - joinedAt >= visual.StartStingAfterJoin then
				Sound:PlaySFX(visual.StartSound)
			end
			if active == "AuroraNight" then
				stopAurora = startAurora(parent)
			end
			previous = active
		end
		-- ReducedMotion can change at any time: the rush layer and the sway follow it.
		nearSnow.Enabled = snow.Enabled and not reduced
		if active == "Wind" and not reduced and not stopSway then
			stopSway = startSway()
		end
		if active == "GoldenHour" and not stopGolden then
			stopGolden = startGolden()
		end
		local camera = cameraPosition()
		if snow.Enabled then
			volume.Position = camera + Vector3.yAxis * visual.SnowHeight
			nearVolume.Position = camera + Vector3.yAxis * visual.Near.Height
		end
		if calmSnow.Enabled then
			calmVolume.Position = camera + Vector3.yAxis * visual.Calm.Height
		end
		if streaks.Enabled then
			-- upwind of the camera, turned to the gust: streaks blow past the player along +X of the volume
			local yaw = gustYaw(os.clock(), reduced)
			local turn = CFrame.Angles(0, yaw, 0)
			local upwind = turn:VectorToWorldSpace(Vector3.new(-visual.Wind.Area / 2, 0, 0))
			windVolume.CFrame = CFrame.new(camera + upwind + Vector3.yAxis * visual.Wind.Height) * turn
		end
		task.wait(visual.PollSeconds)
	end
end

return Weather
