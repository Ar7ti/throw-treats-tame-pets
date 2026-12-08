--!strict
-- Sky booster ring (Config/SkyBoosters.Look), client-only presentation of a ring the SERVER placed on this flight
-- (payload Boost.Rings, Logic/SkyBoost). Helper ("_"), driven by Controllers/Throw/ThrowController every frame:
-- SkyRing.new(ring, forward, parent) a brick ring (Plastic, studs, no shadows; invariant 8) with a thin neon
-- aurora band inside and a light, facing down the lane
-- ring:Update(elapsed, seconds, offset, right) aurora hues + slow turn; in its last MagnetSeconds the ring drifts
-- sideways onto the treat's offset (steering never changes the distance,
-- so a ring the server placed is always flown through)
-- ring:Pass(own) flare + widen, sparkle burst, whoosh; on the thrower's screen also the
-- "BOOST!" popup on the camera's horizon line (Logic/FlightLayout) + chime
-- ring:Destroy()
-- ReducedMotion: no turn, no pulse, no widen, no particles; colours, fade, popup and sounds stay.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local SkyBoosters = require(Shared.Config.SkyBoosters)
local FlightLayout = require(Shared.Logic.FlightLayout)
local Juice = require(Shared.Features.Services.Juice.Juice)
local soundController = require(Shared.Features.Services.SoundController.soundController)

local LOOK = SkyBoosters.Look
local COLORS: { Color3 } = {}
for i, hex in LOOK.Colors do
	COLORS[i] = Color3.fromHex(hex)
end

local SkyRing = {}
SkyRing.__index = SkyRing

export type Ring = {
	S: number,
	Position: Vector3,
	Model: Model,
	Blocks: { BasePart },
	Band: { BasePart },
	Light: PointLight,
	Sparks: ParticleEmitter,
	Forward: Vector3,
	Lateral: number,
	Passed: boolean,
	Spin: number,
}

-- Aurora colour at phase p (0..1 around the ring / over time), blended between the Config hues.
local function hue(p: number): Color3
	local n = #COLORS
	local x = (p % 1) * n
	local i = math.floor(x)
	local a, b = COLORS[i % n + 1], COLORS[(i + 1) % n + 1]
	return a:Lerp(b, x - i)
end

local function block(size: Vector3, neon: boolean, parent: Instance): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	if neon then
		part.Material = Enum.Material.Neon
		part.Transparency = 0.25
	else
		part.Material = Enum.Material.Plastic
		for _, face in { "Top", "Bottom", "Front", "Back", "Left", "Right" } do
			(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	part.Parent = parent
	return part
end

function SkyRing.new(ring: { [string]: any }, forward: Vector3, parent: Instance): Ring
	local model = Instance.new("Model")
	model.Name = "SkyRing"
	local count = math.max(6, LOOK.Segments)
	local radius, tube = LOOK.RadiusStuds, LOOK.TubeStuds
	local length = 2 * math.pi * radius / count + 0.15
	local blocks, band = {}, {}
	for i = 1, count do
		local outer = block(Vector3.new(length, tube, tube), false, model)
		outer.Name = "Block" .. i
		table.insert(blocks, outer)
		local inner = block(Vector3.new(length, tube * 0.35, tube * 0.35), true, model)
		inner.Name = "Glow" .. i
		table.insert(band, inner)
	end
	local core = block(Vector3.new(0.2, 0.2, 0.2), false, model)
	core.Name = "Core"
	core.Transparency = 1
	model.PrimaryPart = core
	local light = Instance.new("PointLight")
	light.Range = LOOK.LightRange
	light.Brightness = LOOK.LightBrightness
	light.Color = COLORS[1]
	light.Parent = core
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.5, 0.9)
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.7, 0)
	sparks.Transparency = NumberSequence.new(0, 1)
	sparks.Color = ColorSequence.new(COLORS[1], COLORS[#COLORS])
	sparks.Parent = core
	-- a dark outline so the ring reads on white snow (the treat has the same kind of outline)
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.fromHex(LOOK.Outline)
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model
	model.Parent = parent
	local self = setmetatable({
		S = ring.S,
		Position = ring.Position,
		Model = model,
		Blocks = blocks,
		Band = band,
		Light = light,
		Sparks = sparks,
		Forward = forward,
		Lateral = 0,
		Passed = false,
		Spin = 0,
	}, SkyRing)
	self:Place(0)
	return (self :: any) :: Ring
end

-- Lays the blocks round the ring centre (+ the sideways drift), facing down the lane.
function SkyRing.Place(self: Ring, time: number)
	local reduced = Juice.Reduced()
	local centre = CFrame.lookAt(self.Position, self.Position + self.Forward)
	local right = centre.RightVector
	centre = CFrame.new(self.Position + right * self.Lateral) * centre.Rotation
	local spin = if reduced then 0 else time * 2 * math.pi / LOOK.SpinSeconds
	local pulse = if reduced then 0 else 0.15 * math.sin(time * 2 * math.pi * LOOK.PulseHz)
	local count = #self.Blocks
	for i, part in self.Blocks do
		local angle = (i - 1) / count * 2 * math.pi + spin
		local at = centre * CFrame.Angles(0, 0, angle) * CFrame.new(0, LOOK.RadiusStuds, 0)
		part.CFrame = at
		self.Band[i].CFrame = at * CFrame.new(0, -LOOK.TubeStuds * 0.55, -LOOK.TubeStuds * 0.2)
		local color = hue((i - 1) / count + time / LOOK.HueSeconds)
		part.Color = color
		self.Band[i].Color = color
		self.Band[i].Transparency = math.clamp(0.25 - pulse, 0, 1)
	end
	if self.Model.PrimaryPart then
		self.Model.PrimaryPart.CFrame = centre
	end
	self.Light.Color = hue(time / LOOK.HueSeconds)
end

function SkyRing.Update(self: Ring, elapsed: number, seconds: number, offset: number)
	if self.Passed then
		return
	end
	local left = self.S * seconds - elapsed
	local magnet = math.max(0.05, LOOK.MagnetSeconds)
	if left <= magnet then
		-- smoothstep onto the treat: exactly on it when it arrives
		local k = math.clamp(1 - left / magnet, 0, 1)
		k = k * k * (3 - 2 * k)
		self.Lateral += (offset - self.Lateral) * k
	end
	self:Place(elapsed)
end

-- The treat flew through: flare, widen and fade the ring, sparks, whoosh (+ popup and chime for the thrower).
function SkyRing.Pass(self: Ring, own: boolean)
	if self.Passed then
		return
	end
	self.Passed = true
	local reduced = Juice.Reduced()
	local burst = LOOK.Burst
	local info = TweenInfo.new(burst.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local centre = self.Model.PrimaryPart
	if not reduced and centre then
		self.Sparks:Emit(burst.Particles)
		Juice.Animate(burst.Seconds, function(alpha)
			if self.Model.Parent then
				self.Model:ScaleTo(1 + (burst.Scale - 1) * alpha)
			end
		end)
	end
	for _, part in self.Model:GetDescendants() do
		if part:IsA("BasePart") and part ~= centre then
			TweenService:Create(part, info, { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(self.Light, info, { Brightness = 0 }):Play()
	local outline = self.Model:FindFirstChildOfClass("Highlight")
	if outline then
		TweenService:Create(outline, info, { OutlineTransparency = 1 }):Play()
	end
	soundController:PlaySFXCopy(LOOK.Sound, LOOK.SoundPitch, 1)
	if own then
		Juice.Sound(LOOK.ChimeSound, 0.2)
		if centre then
			local popup = LOOK.Popup
			local gui = Instance.new("BillboardGui")
			gui.Name = "BoostPopup"
			gui.Adornee = centre
			gui.Size = UDim2.fromOffset(popup.W, popup.H)
			-- lifted to the flight camera's height: on its horizon line, high above the treat (Logic/FlightLayout)
			gui.StudsOffsetWorldSpace = Vector3.yAxis * FlightLayout.PopupLift()
			gui.AlwaysOnTop = true
			gui.Parent = self.Model.Parent
			local text = Instance.new("TextLabel")
			text.BackgroundTransparency = 1
			text.Size = UDim2.fromScale(1, 1)
			text.Font = Enum.Font.FredokaOne
			text.TextScaled = true
			text.Text = popup.Text
			text.TextColor3 = Color3.fromHex(popup.Color)
			text.Parent = gui
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromHex(popup.Stroke)
			stroke.Thickness = 3
			stroke.Parent = text
			local rise = TweenInfo.new(popup.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(text, rise, {
				Position = UDim2.fromOffset(0, -popup.RisePixels),
				TextTransparency = 1,
			}):Play()
			TweenService:Create(stroke, rise, { Transparency = 1 }):Play()
			Debris:AddItem(gui, popup.Seconds)
		end
	end
	-- the popup rides the ring's centre: the ring (faded out) stays until the popup is gone
	Debris:AddItem(self.Model, math.max(burst.Seconds, if own then LOOK.Popup.Seconds else 0) + 0.1)
end

function SkyRing.Destroy(self: Ring)
	self.Model:Destroy()
end

return SkyRing
