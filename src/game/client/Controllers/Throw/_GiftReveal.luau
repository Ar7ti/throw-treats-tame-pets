--!strict
-- Gift reveal of the own throw (helper "_", not auto-loaded). v3 "pop-out" (2026-11-26; owner: "make
-- a proper effect of taking a pet out of a gift"), replacing v2's black cut and the pet hopping off beside a red cube:
-- the treat lands (snow puff + Bounce + land sound, GiftReveal.Land called by ThrowController) -> the gift DROPS from
-- the sky onto the treat while the camera glides over (no black fade) -> impact squash-and-spring + thud -> it
-- shakes 2-7 times, each stronger (Config/Throw.Gift.Shakes; commons in a random variant) while rarity light leaks
-- from the seam (Rainbow cycles hues), rarer boxes throw beams + sparks, the camera creeps in -> one last squash
-- down (anticipation); Mythic / Secret / Rainbow freeze white-hot for an extra beat -> POP: lid off, the ribbon
-- snaps, the four walls flop open like petals (then fade), a short light burst + confetti pieces, the rarity
-- sting; Rare+ kick the camera (FOV punch + shake), Mythic+ flash the screen white and burst an aura ring -> the
-- pet shoots out of the box in an arc, growing past full size, and lands ON the open box (centre of the shot) with
-- a squash bounce; light rays turn behind it (Rare+) -> its signature beat (a happy hop with a spin) while the HUD
-- opens the name letter by letter + "1 in N" with the rarity banner (phase Guess, Cutscene.GuessSeconds) ->
-- Reveal (tap to continue: ThrowController). The camera frames the box, then the pet by its VisibleHeight
-- (Logic/GiftReveal.FrameDistance), so a giant (Size 45-70, ~250-400 studs) is pulled back to while it grows.
-- Timing / tiers / framing are pure Logic/GiftReveal (Timeline, Tier, Squash, PopOut, LandBounce, Signature,
-- FrameDistance; tests/GiftRevealPopOut.spec.luau); numbers in Config/Throw.Gift.
-- A tap (or Studio attr DebugGiftSkip) skips straight to the end state: the box open and flat, the pet on it and
-- idling, rays / aura on, phase Reveal; nothing is left half-done.
-- Presentation only: everything shown comes from the server's ThrowRevealed payload. Bounded: every animation is one
-- Juice.Animate (self-disconnecting), every wait is a deadline, the input listeners, the camera loop, the rays / aura
-- loop and the idle loop are disconnected by Stop (ThrowController's cleanReveal), every instance goes to ctx.Track
-- (or lives inside the tracked gift / pet) and is destroyed there; the FOV is put back by Stop. ReducedMotion: no
-- drop, squash, shaking, flying lid/ribbon, jump, flash, punch, burst growth, confetti or turning rays; the light,
-- the rays, the aura and the sounds stay.
-- Model: Shared/Reveal/GiftModel (ReplicatedStorage.Assets.Reveal.Gift or the same placeholder built here).
-- Gift attrs Variant / Beams / Celebrate / Celebrated / Rarity / Tier / ShownPetId / PetOutAt / Opened / PetOut are for the Studio
-- scenarios (gift_*).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local ThrowConfig = require(Shared.Config.Throw)
local Rarities = require(Shared.Config.Rarities)
local JuiceConfig = require(Shared.Config.Juice)
local JuiceLogic = require(Shared.Logic.Juice)
local Logic = require(Shared.Logic.GiftReveal)
local Juice = require(Shared.Features.Services.Juice.Juice)
local GiftModel = require(Shared.Reveal.GiftModel)
local Theme = require(Shared.Source.Features.App.Common.Theme)
local PetAnimator = require(Shared.Pets.PetAnimator)
local Store = require(Shared.Source.Features.App.Screens.Throw._ThrowStore)
local Pets = require(Shared.Config.Pets)

local CUT = (ThrowConfig :: any).Cutscene
local GIFT = (ThrowConfig :: any).Gift
local GLOW = GIFT.Glow
local LAND = GIFT.Landing
local SKIP_ATTRIBUTE = "DebugGiftSkip" -- Studio scenarios: set true on LocalPlayer = a tap
local LOOK_ATTRIBUTE = "DebugGiftLook" -- Studio scenarios: "<Rarity>|<Mutation>|New|<PetId>" dresses the next reveal
local CEL = GIFT.Celebrate
local UNFOLD = GIFT.Unfold
local RAYS = GIFT.Rays
local AURA = GIFT.Aura
local FRAME = GIFT.Frame

export type Ctx = {
	Result: { [string]: any }, -- ThrowRevealed payload (own throw)
	Parent: Instance, -- where world effects live (workspace.ThrowEffects)
	Treat: BasePart?, -- the treat resting on the snow (hidden when the gift appears)
	Track: (Instance) -> (), -- hand every temporary instance over for cleanup
	Alive: () -> boolean, -- false once the throw was finished / replaced
	Camera: (target: (number) -> CFrame?, follow: boolean?, snap: boolean?) -> (),
	MakePet: (petId: string, mutation: string, at: Vector3) -> Model,
}

local GiftReveal = {}

local cancels: { () -> () } = {}
local connections: { RBXScriptConnection } = {}
local fovBase: number? = nil -- the FOV when the reveal started, put back by Stop
local hazeBack: (() -> ())? = nil -- puts the Atmosphere back after a giant's far shot (Stop)

local function animate(seconds: number, step: (number) -> ())
	table.insert(cancels, Juice.Animate(seconds, step))
end

local function cancelAnimations()
	for _, cancel in cancels do
		cancel()
	end
	table.clear(cancels)
end

local function restoreFov()
	local base = fovBase
	fovBase = nil
	local camera = workspace.CurrentCamera
	if base and camera then
		camera.FieldOfView = base
	end
end

-- Cancels every running reveal animation, the input listeners, the camera / rays / idle loops and puts the FOV back
-- (instances are destroyed by the controller's cleanup).
function GiftReveal.Stop()
	cancelAnimations()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	restoreFov()
	local back = hazeBack
	hazeBack = nil
	if back then
		back()
	end
end

-- A giant is shot from hundreds of studs away, where the Atmosphere haze washes it out: while its reveal runs the
-- Lighting attr RevealHazeKeep (read by StarterPlayerScripts.ZoneAtmosphere, the Atmosphere's only writer) fades the
-- density / haze down to FRAME.HazeKeep; Stop clears it (client-only).
local function clearHaze()
	if hazeBack then
		return
	end
	local Lighting = game:GetService("Lighting")
	hazeBack = function()
		Lighting:SetAttribute("RevealHazeKeep", nil)
	end
	animate(FRAME.HazeFadeSeconds, function(u)
		if hazeBack then
			Lighting:SetAttribute("RevealHazeKeep", 1 - (1 - FRAME.HazeKeep) * u)
		end
	end)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end

local function partsOf(item: Instance?): { BasePart }
	local list: { BasePart } = {}
	if item then
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
		for _, d in item:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(list, d)
			end
		end
	end
	return list
end

local function easeOut(u: number): number
	return 1 - (1 - u) ^ 2
end

-- The treat hits the snow: a hop and a smaller one (ReducedMotion: none).
function GiftReveal.Bounce(treat: BasePart, studs: number?)
	if Juice.Reduced() then
		return
	end
	local height = studs or GIFT.BounceStuds
	-- the controller may move the resting treat to the server's landing point (ThrowRevealed) mid-bounce: that
	-- new spot becomes the rest
	local rest = treat.CFrame
	local written = rest
	animate(GIFT.BounceSeconds, function(u)
		if treat.Parent then
			if treat.CFrame ~= written then
				rest = treat.CFrame
			end
			written = rest + Vector3.yAxis * Logic.Bounce(u, height)
			treat.CFrame = written
		end
	end)
end

local function neon(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function emitter(name: string, texture: string, color: ColorSequence, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture
	e.Color = color
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end

local SNOW_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

-- the treat hits the snow. Bounce (by grade) + thud (+ BigSound from BigFromGrade) + a snow burst, sparkles in
-- the treat's colour and a shockwave ring on the snow, all sized by the treat's Grade (Config/Throw.Gift.Landing,
-- Logic/GiftReveal.LandingFx). Everything lives in one Model "LandingFx" under `parent`, destroyed after
-- Landing.Seconds. ReducedMotion: no bounce, ring or particles; the sounds stay. Returns the numbers used (the
-- controller sizes its brick snow puffs with Puffs / PuffRadius).
function GiftReveal.Land(treat: BasePart, at: Vector3, grade: number?, color: Color3, parent: Instance): Logic.LandingFx
	local fx = Logic.LandingFx(LAND, grade)
	local reduced = Juice.Reduced()
	GiftReveal.Bounce(treat, fx.Bounce)
	Juice.Sound(JuiceConfig.ThrowSounds.Land)
	if fx.Big then
		Juice.Sound(LAND.BigSound)
	end
	local holder = Instance.new("Model")
	holder.Name = "LandingFx"
	holder:SetAttribute("Grade", fx.Grade)
	holder.Parent = parent
	task.delay(LAND.Seconds, function()
		holder:Destroy()
	end)
	if reduced then
		return fx
	end
	-- snow burst + sparkles from one invisible anchor
	local anchor = neon("Burst", Vector3.one, CFrame.new(at + Vector3.yAxis * 0.5), color, holder)
	local snow = emitter("Snow", SNOW_TEXTURE, ColorSequence.new(Color3.new(1, 1, 1)), anchor)
	snow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0.3) })
	snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	snow.Lifetime = NumberRange.new(0.5, 0.9)
	snow.Speed = NumberRange.new(8, 12 + fx.Grade * 1.5)
	snow.SpreadAngle = Vector2.new(75, 75)
	snow.Acceleration = Vector3.new(0, -20, 0)
	snow:Emit(fx.Snow)
	local sparkles =
		emitter("Sparkles", SPARKLE_TEXTURE, ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.5)), anchor)
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.1) })
	sparkles.Lifetime = NumberRange.new(0.5, 1)
	sparkles.Speed = NumberRange.new(6, 10 + fx.Grade)
	sparkles.SpreadAngle = Vector2.new(60, 60)
	sparkles.Acceleration = Vector3.new(0, -8, 0)
	sparkles.LightEmission = 0.8
	sparkles:Emit(fx.Sparkles)
	-- the shockwave ring: thin neon blocks in a circle, flying out and fading
	local ringColor = Color3.new(0.92, 0.97, 1):Lerp(color, 0.25)
	local count = LAND.RingSegments
	local segments: { BasePart } = {}
	for _ = 1, count do
		table.insert(segments, neon("Ring", Vector3.one, CFrame.new(at), ringColor, holder))
	end
	local centre = at + Vector3.yAxis * (LAND.RingHeight / 2 + 0.05)
	animate(LAND.RingSeconds, function(u)
		local radius = 0.5 + (fx.Ring / 2 - 0.5) * easeOut(u)
		local arc = 2 * math.pi * radius / count * 1.08
		for i, part in segments do
			if part.Parent then
				local a = (i - 1) / count * 2 * math.pi
				part.Size = Vector3.new(arc, LAND.RingHeight, 0.35)
				part.CFrame = CFrame.new(centre) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -radius)
				part.Transparency = 0.1 + 0.9 * u
			end
		end
	end)
	return fx
end

type Beams = { Count: number, Set: (level: number, color: Color3, t: number) -> () }

-- rarer gifts send coloured light beams up from the box (rule.Beams, capped by Beams.Max) and throw sparks
-- (rule.Sparks per second at full glow, capped by Sparks.MaxRate) while they build up. Both live in the gift model
-- (destroyed with it). ReducedMotion: the beams stand still, no sparks.
local function makeBeams(gift: Model, rule: any, color: Color3, reduced: boolean, scale: number): Beams
	local spec = GIFT.Beams
	local count = math.clamp(rule.Beams or 0, 0, spec.Max)
	local rate = if reduced then 0 else math.clamp(rule.Sparks or 0, 0, GIFT.Sparks.MaxRate)
	local box = gift.PrimaryPart
	if not box or (count == 0 and rate == 0) then
		return { Count = 0, Set = function() end }
	end
	local holder = Instance.new("Model")
	holder.Name = "Beams"
	local beams: { BasePart } = {}
	for _ = 1, count do
		local size = Vector3.new(spec.Width, spec.Studs, spec.Width) * scale
		table.insert(beams, neon("Beam", size, box.CFrame, color, holder))
	end
	holder.Parent = gift
	local sparks: ParticleEmitter? = nil
	if rate > 0 then
		local e = emitter("Sparks", SPARKLE_TEXTURE, ColorSequence.new(color), box)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
		e.Lifetime = NumberRange.new(GIFT.Sparks.Lifetime * 0.6, GIFT.Sparks.Lifetime)
		e.Speed = NumberRange.new(GIFT.Sparks.Speed * 0.6, GIFT.Sparks.Speed)
		e.SpreadAngle = Vector2.new(70, 70)
		e.LightEmission = 0.8
		sparks = e
	end
	local function set(level: number, c: Color3, t: number)
		local k = math.clamp(level, 0, 1)
		-- fix round 2026-11-26: the beams start at the box top, never inside it (their glow washed the box out)
		local centre = box.Position + box.CFrame.UpVector * box.Size.Y / 2
		local turn = if reduced then 0 else math.rad(spec.TurnDegrees) * t
		for i, beam in beams do
			if beam.Parent then
				local yaw = (i - 1) / count * 2 * math.pi + turn
				beam.CFrame = CFrame.new(centre)
					* CFrame.Angles(0, yaw, 0)
					* CFrame.Angles(math.rad(spec.Lean), 0, 0)
					* CFrame.new(0, spec.Studs * scale / 2, 0)
				beam.Transparency = 1 - (1 - spec.Transparency) * k
				beam.Color = c
			end
		end
		if sparks then
			sparks.Rate = rate * k
			sparks.Color = ColorSequence.new(c)
		end
	end
	return { Count = count, Set = set }
end

type Glow = { Slits: { BasePart }, Light: PointLight?, Set: (level: number, color: Color3) -> () }

-- Light leaking from the seam under the lid: 4 thin neon slits just outside the Box's top edge (inside the Gift
-- model, so they shake with it) + one PointLight in the Box. Starts dark.
local function makeGlow(gift: Model, color: Color3): Glow
	local box = gift.PrimaryPart
	local slits: { BasePart } = {}
	local light: PointLight? = nil
	if box then
		local s = box.Size
		local h = math.min(GLOW.SlitStuds, s.Y * 0.3)
		local seam = box:FindFirstChild("Seam")
		local y = if seam and seam:IsA("Attachment") then seam.Position.Y - h / 2 else s.Y / 2 - h / 2
		local out = 0.06
		local holder = Instance.new("Model")
		holder.Name = "SeamGlow"
		for side = -1, 1, 2 do
			local alongX = CFrame.new(0, y, side * (s.Z / 2 + out / 2))
			local alongZ = CFrame.new(side * (s.X / 2 + out / 2), y, 0)
			table.insert(slits, neon("SlitX", Vector3.new(s.X + out * 2, h, out), box.CFrame * alongX, color, holder))
			table.insert(slits, neon("SlitZ", Vector3.new(out, h, s.Z + out * 2), box.CFrame * alongZ, color, holder))
		end
		holder.Parent = gift
		local point = Instance.new("PointLight")
		point.Name = "SeamLight"
		point.Color = color
		point.Range = GLOW.LightRange
		point.Brightness = 0
		point.Shadows = false
		-- above the lid (an Attachment), not inside the box: the box keeps its own colour
		local over = Instance.new("Attachment")
		over.Name = "SeamLightAt"
		over.Position = Vector3.new(0, s.Y / 2 + s.Y * 0.6, 0)
		over.Parent = box
		point.Parent = over
		light = point
	end
	local function set(level: number, c: Color3)
		for _, slit in slits do
			slit.Transparency = 1 - 0.7 * math.clamp(level, 0, 1)
			slit.Color = c
		end
		if light then
			light.Brightness = GLOW.Light * math.clamp(level, 0, 1)
			light.Color = c
		end
	end
	return { Slits = slits, Light = light, Set = set }
end

-- The palette of the pop's confetti pieces: the rarity colour, a lighter and a deeper shade of it and white (Rainbow:
-- six hues).
local function confettiColors(color: Color3, rainbow: boolean): { Color3 }
	if rainbow then
		local list = {}
		for i = 0, 5 do
			table.insert(list, Color3.fromHSV(i / 6, 0.85, 1))
		end
		return list
	end
	return {
		color,
		color:Lerp(Color3.new(1, 1, 1), 0.45),
		color:Lerp(Color3.new(0, 0, 0), 0.25),
		Color3.new(1, 1, 1),
	}
end

-- Fix round 2026-11-26: real confetti PIECES (little blocks in the rarity colours) fly out of the open box, tumble
-- and fall, then fade (Config ConfettiPieces, bounded Count, one Juice.Animate; they live in the tracked holder).
local function confettiPieces(at: Vector3, color: Color3, rainbow: boolean, scale: number, holder: Instance)
	local spec = GIFT.ConfettiPieces
	local palette = confettiColors(color, rainbow)
	local size = Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3]) * scale
	local pieces = {}
	for i = 1, spec.Count do
		local part = Instance.new("Part")
		part.Name = "ConfettiPiece"
		part.Size = size
		part.Color = palette[(i - 1) % #palette + 1]
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = CFrame.new(at)
		part.Parent = holder
		local yaw = math.random() * 2 * math.pi
		local out = Vector3.new(math.cos(yaw), 0, math.sin(yaw)) * (1 - spec.Up)
		local speed = spec.Speed * scale * (0.55 + 0.45 * math.random())
		table.insert(pieces, {
			Part = part,
			Velocity = (out + Vector3.yAxis * spec.Up).Unit * speed,
			Spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30,
		})
	end
	local floor = at.Y - 0.2 * scale
	animate(spec.Seconds, function(u)
		local t = u * spec.Seconds
		for _, p in pieces do
			local part = p.Part
			if part.Parent then
				local v = p.Velocity
				local pos = at + Vector3.new(v.X * t, v.Y * t - spec.Gravity * scale * t * t / 2, v.Z * t)
				pos = Vector3.new(pos.X, math.max(pos.Y, floor), pos.Z)
				local r = p.Spin * t
				part.CFrame = CFrame.new(pos) * CFrame.Angles(r.X, r.Y, r.Z)
				part.Transparency = if u < 0.7 then 0 else (u - 0.7) / 0.3
			end
		end
	end)
end

-- The POP (fix round 2026-11-26): a short, sharp light ball in the rarity colour (starts see-through, BurstSeconds
-- long, capped size) so the lid and walls stay visible flying off, plus confetti pieces, sparkle confetti and snow.
local function burst(at: Vector3, colorAt: () -> Color3, rainbow: boolean, ctx: Ctx, reduced: boolean, scale: number)
	local color = colorAt()
	local holder = Instance.new("Model")
	holder.Name = "GiftBurst"
	local ball = Instance.new("Part")
	ball.Name = "Ball"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	local full = GIFT.BurstStuds * scale
	ball.Size = Vector3.one * (if reduced then full * 0.5 else full * 0.3)
	ball.Transparency = GIFT.BurstAlpha
	ball.CFrame = CFrame.new(at)
	ball.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = full * 2
	light.Brightness = GIFT.BurstLight
	light.Parent = ball
	holder.Parent = ctx.Parent
	ctx.Track(holder)
	if not reduced then
		confettiPieces(at, color, rainbow, scale, holder)
		local confettiColor = if rainbow
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0.85, 1)),
				ColorSequenceKeypoint.new(0.25, Color3.fromHSV(0.2, 0.85, 1)),
				ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.45, 0.85, 1)),
				ColorSequenceKeypoint.new(0.75, Color3.fromHSV(0.7, 0.85, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromHSV(0.9, 0.85, 1)),
			})
			else ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.35))
		local confetti = Instance.new("ParticleEmitter")
		confetti.Name = "Confetti"
		confetti.Texture = SPARKLE_TEXTURE
		confetti.Color = confettiColor
		confetti.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8 * scale),
			NumberSequenceKeypoint.new(1, 0.25 * scale),
		})
		confetti.Lifetime = NumberRange.new(0.8, 1.3)
		confetti.Speed = NumberRange.new(14 * scale, 22 * scale)
		confetti.SpreadAngle = Vector2.new(55, 55)
		confetti.EmissionDirection = Enum.NormalId.Top
		confetti.Acceleration = Vector3.new(0, -30 * scale, 0)
		confetti.Drag = 1.5
		confetti.Rotation = NumberRange.new(0, 360)
		confetti.RotSpeed = NumberRange.new(-360, 360)
		confetti.LightEmission = 0.3
		confetti.Rate = 0
		confetti.Parent = ball
		local snow = Instance.new("ParticleEmitter")
		snow.Name = "Snow"
		snow.Texture = SNOW_TEXTURE
		snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
		snow.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.3 * scale),
			NumberSequenceKeypoint.new(1, 0.2 * scale),
		})
		snow.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		snow.Lifetime = NumberRange.new(0.6, 1.1)
		snow.Speed = NumberRange.new(8 * scale, 15 * scale)
		snow.SpreadAngle = Vector2.new(80, 80)
		snow.EmissionDirection = Enum.NormalId.Top
		snow.Acceleration = Vector3.new(0, -14 * scale, 0)
		snow.Rate = 0
		snow.Parent = ball
		confetti:Emit(GIFT.Confetti)
		snow:Emit(GIFT.Snow)
	end
	local from = ball.Size
	animate(GIFT.BurstSeconds, function(u)
		if not ball.Parent then
			return
		end
		if not reduced then
			ball.Size = from:Lerp(Vector3.one * full, easeOut(u))
		end
		if rainbow then
			local c = colorAt()
			ball.Color = c
			light.Color = c
		end
		ball.Transparency = GIFT.BurstAlpha + (1 - GIFT.BurstAlpha) * u
		light.Brightness = GIFT.BurstLight * (1 - u)
	end)
	task.delay(GIFT.BurstSeconds + GIFT.BurstLinger, function()
		holder:Destroy()
	end)
end

-- Ribbon unties: every piece flies outward from the box centre and fades.
local function untie(gift: Model, centre: Vector3, seconds: number, reduced: boolean, scale: number)
	local pieces = {}
	for _, part in partsOf(gift:FindFirstChild("Ribbon")) do
		local away = part.Position - centre
		local dir = if away.Magnitude > 0.05 then away.Unit else Vector3.yAxis
		table.insert(pieces, { Part = part, Start = part.CFrame, Dir = dir, Alpha = part.Transparency })
	end
	animate(seconds, function(u)
		for _, p in pieces do
			if p.Part.Parent then
				if not reduced then
					p.Part.CFrame = p.Start + p.Dir * GIFT.RibbonFly * scale * easeOut(u)
				end
				p.Part.Transparency = p.Alpha + (1 - p.Alpha) * u
			end
		end
	end)
end

-- Lid pops off: up and a little back, spinning, fading.
local function lidOff(gift: Model, back: Vector3, seconds: number, reduced: boolean, scale: number)
	local lid = gift:FindFirstChild("Lid")
	if not lid or not lid:IsA("PVInstance") then
		return
	end
	local start = lid:GetPivot()
	local fades = {}
	for _, part in partsOf(lid) do
		table.insert(fades, { Part = part, Alpha = part.Transparency })
	end
	animate(seconds, function(u)
		if not lid.Parent then
			return
		end
		if not reduced then
			local e = easeOut(u)
			local fly = GIFT.LidFly * scale
			local offset = Vector3.yAxis * fly * e + back * fly * 0.35 * e
			local spin = u * GIFT.LidSpinTurns * 2 * math.pi
			lid:PivotTo((start + offset) * CFrame.Angles(math.rad(-35) * e, spin, 0))
		end
		for _, f in fades do
			f.Part.Transparency = f.Alpha + (1 - f.Alpha) * u
		end
	end)
end

-- The opened state without motion: lid, ribbon, seam glow and beams invisible (used by the pop end and a skip).
local function hideOpened(gift: Model)
	for _, name in { "Lid", "Ribbon", "SeamGlow", "Beams" } do
		for _, part in partsOf(gift:FindFirstChild(name)) do
			part.Transparency = 1
		end
	end
	local box = gift.PrimaryPart
	local light = box and box:FindFirstChild("SeamLight", true)
	if light and light:IsA("PointLight") then
		light.Brightness = 0
	end
	local sparks = box and box:FindFirstChild("Sparks")
	if sparks and sparks:IsA("ParticleEmitter") then
		sparks.Rate = 0
	end
end

local function isTap(input: InputObject): boolean
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
		return true
	end
	local key = input.KeyCode
	return key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.ButtonR2
end

type Pose = (cf: CFrame, xz: number, y: number) -> ()

-- v3: squash-and-stretch of the whole gift round its pivot (the bottom centre). Every BasePart of the gift except the
-- beams (they follow the box by themselves) keeps its offset from the pivot; pose(cf, xz, y) puts the gift at `cf`
-- scaled by xz across and y up, each part sized along its own axes (works for the owner's model too).
local function makePose(gift: Model): Pose
	local pivot = gift:GetPivot()
	local beams = gift:FindFirstChild("Beams")
	local items = {}
	for _, part in partsOf(gift) do
		if not (beams and part:IsDescendantOf(beams)) then
			table.insert(items, { Part = part, Rel = pivot:ToObjectSpace(part.CFrame), Size = part.Size })
		end
	end
	return function(cf: CFrame, xz: number, y: number)
		for _, item in items do
			local part = item.Part
			if part.Parent then
				local rel = item.Rel
				local function along(axis: Vector3): number
					return math.abs(axis.X) * xz + math.abs(axis.Y) * y + math.abs(axis.Z) * xz
				end
				part.Size = Vector3.new(
					item.Size.X * along(rel.XVector),
					item.Size.Y * along(rel.YVector),
					item.Size.Z * along(rel.ZVector)
				)
				part.CFrame = cf * CFrame.new(rel.X * xz, rel.Y * y, rel.Z * xz) * rel.Rotation
			end
		end
	end
end

type Unfold = { Step: (u: number) -> (), Fade: (u: number) -> () }

-- v3: the box bursts open. The Box part hides and four walls + a floor of the same paper take its place; the walls
-- flop outward round their bottom edges to Unfold.OpenDegrees, petals leaning out (Step 0..1; fix round 2026-11-26:
-- no longer flat, they filled half the screen like a floor mat), soon after the land they fade (Fade 0..1).
-- They live in the gift model "Unfolded" (destroyed with it).
local function makeUnfold(gift: Model): Unfold
	local box = gift.PrimaryPart
	if not box then
		return { Step = function() end, Fade = function() end }
	end
	local s = box.Size
	local th = math.min(UNFOLD.Thickness, s.X * 0.2, s.Z * 0.2)
	local cf = box.CFrame
	local holder = Instance.new("Model")
	holder.Name = "Unfolded"
	local panels: { { Part: BasePart, Hinge: CFrame, Axis: string, Side: number, Off: CFrame } } = {}
	local function panel(name: string, size: Vector3, hinge: CFrame, axis: string, side: number, off: CFrame)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = box.Color
		part.Material = box.Material
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		for _, face in { "Top", "Bottom", "Left", "Right", "Front", "Back" } do
			(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
		end
		part.CFrame = hinge * off
		part.Parent = holder
		table.insert(panels, { Part = part, Hinge = hinge, Axis = axis, Side = side, Off = off })
	end
	for side = -1, 1, 2 do
		panel(
			"WallZ",
			Vector3.new(s.X, s.Y, th),
			cf * CFrame.new(0, -s.Y / 2, side * (s.Z / 2 - th / 2)),
			"X",
			side,
			CFrame.new(0, s.Y / 2, 0)
		)
		panel(
			"WallX",
			Vector3.new(th, s.Y, s.Z - th * 2),
			cf * CFrame.new(side * (s.X / 2 - th / 2), -s.Y / 2, 0),
			"Z",
			side,
			CFrame.new(0, s.Y / 2, 0)
		)
	end
	panel(
		"Floor",
		Vector3.new(s.X - th * 2, th, s.Z - th * 2),
		cf * CFrame.new(0, -s.Y / 2, 0),
		"",
		0,
		CFrame.new(0, th / 2, 0)
	)
	holder.Parent = gift
	box.Transparency = 1
	local function step(u: number)
		local a = math.rad(UNFOLD.OpenDegrees) * math.clamp(u, 0, 1) ^ 2 -- falls like a hinged flap (gravity)
		for _, p in panels do
			if p.Part.Parent then
				local turn = if p.Axis == "X"
					then CFrame.Angles(p.Side * a, 0, 0)
					elseif p.Axis == "Z" then CFrame.Angles(0, 0, -p.Side * a)
					else CFrame.identity
				p.Part.CFrame = p.Hinge * turn * p.Off
			end
		end
	end
	local level = 0 -- never fades back in (the land fade and the Reveal fade may both run)
	local function fade(u: number)
		level = math.max(level, math.clamp(u, 0, 1))
		for _, p in panels do
			p.Part.Transparency = level
		end
	end
	return { Step = step, Fade = fade }
end

type Rays = {
	Gui: BillboardGui,
	Step: (dt: number, size: number, alpha: number) -> (),
	SetColor: (color: Color3) -> (),
}

-- v3: light rays turning behind the pet in the rarity colour (tier.Rays of them, capped by Rays.Max) + a soft core,
-- drawn as UI frames in one BillboardGui on the pet (no images, no text). It sits behind the pet (StudsOffset away
-- from the camera). Fix round 2026-11-26: solid at the base (Rays.Alpha), on a backdrop disc of the darkened rarity
-- colour so they read on white snow; the Ray frames are cached here, so SetColor (Rainbow) walks a fixed list.
-- ReducedMotion: they do not turn.
local function makeRays(
	count: number,
	color: Color3,
	adornee: BasePart,
	up: number,
	back: number,
	reduced: boolean
): Rays
	local gui = Instance.new("BillboardGui")
	gui.Name = "RevealRays"
	gui.Adornee = adornee
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
	gui.StudsOffset = Vector3.new(0, 0, -back)
	gui.ResetOnSpawn = false
	local fades: { { Item: GuiObject, Alpha: number } } = {}
	local function disc(name: string, scale: number, fill: Color3, alpha: number, order: number): Frame
		local item = Instance.new("Frame")
		item.Name = name
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Position = UDim2.fromScale(0.5, 0.5)
		item.Size = UDim2.fromScale(scale, scale)
		item.BackgroundColor3 = fill
		item.BorderSizePixel = 0
		item.ZIndex = order
		item.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = item
		table.insert(fades, { Item = item, Alpha = alpha })
		return item
	end
	local dark = color:Lerp(Color3.new(0, 0, 0), RAYS.BackdropDark)
	local backdrop = disc("Backdrop", RAYS.Backdrop, dark, RAYS.BackdropAlpha, 1)
	disc("Halo", RAYS.Backdrop * 1.18, dark, (1 + RAYS.BackdropAlpha) / 2, 0)
	local root = Instance.new("Frame")
	root.Name = "Spin"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = 2
	root.Parent = gui
	local core = disc("Core", 0.42, color:Lerp(Color3.new(1, 1, 1), 0.55), 0.4, 3)
	local rayFrames: { Frame } = {}
	local n = math.clamp(count, 0, RAYS.Max)
	for i = 1, n do
		local arm = Instance.new("Frame")
		arm.Name = "Arm"
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromScale(1, 1)
		arm.Rotation = (i - 1) / n * 360
		arm.BackgroundTransparency = 1
		arm.ZIndex = 2
		arm.Parent = root
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 1)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(RAYS.Width * (if i % 2 == 0 then 0.7 else 1), if i % 2 == 0 then 0.36 else 0.5)
		ray.BackgroundColor3 = color
		ray.BorderSizePixel = 0
		ray.ZIndex = 2
		ray.Parent = arm
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90 -- top (the tip) clear, bottom (the centre) solid
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		gradient.Parent = ray
		table.insert(fades, { Item = ray, Alpha = RAYS.Alpha })
		table.insert(rayFrames, ray)
	end
	local angle = 0
	local function step(dt: number, size: number, alpha: number)
		if not reduced then
			angle = (angle + RAYS.TurnDegrees * dt) % 360
			root.Rotation = angle
		end
		gui.Size = UDim2.fromScale(size, size)
		for _, f in fades do
			f.Item.BackgroundTransparency = 1 - (1 - f.Alpha) * math.clamp(alpha, 0, 1)
		end
	end
	local function setColor(c: Color3)
		for _, ray in rayFrames do
			ray.BackgroundColor3 = c
		end
		backdrop.BackgroundColor3 = c:Lerp(Color3.new(0, 0, 0), RAYS.BackdropDark)
		core.BackgroundColor3 = c:Lerp(Color3.new(1, 1, 1), 0.55)
	end
	step(0, 1, 0)
	return { Gui = gui, Step = step, SetColor = setColor }
end

-- Fix round 2026-11-26: the screen edges tinted in the darkened rarity colour while a Rare+ pet is shown (4 edge
-- bands with UIGradient fades, below the HUD). The ScreenGui is tracked (destroyed by the controller's cleanup).
local function vignette(color: Color3, ctx: Ctx, reduced: boolean)
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local spec = GIFT.Vignette
	local gui = Instance.new("ScreenGui")
	gui.Name = "RevealVignette"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -5 -- under the HUD
	local tint = color:Lerp(Color3.new(0, 0, 0), spec.Dark)
	local bands: { UIGradient } = {}
	local edges = {
		{ Size = UDim2.fromScale(1, spec.Depth), Pos = UDim2.fromScale(0, 0), Rot = 90 },
		{ Size = UDim2.fromScale(1, spec.Depth), Pos = UDim2.fromScale(0, 1 - spec.Depth), Rot = -90 },
		{ Size = UDim2.fromScale(spec.Depth, 1), Pos = UDim2.fromScale(0, 0), Rot = 0 },
		{ Size = UDim2.fromScale(spec.Depth, 1), Pos = UDim2.fromScale(1 - spec.Depth, 0), Rot = 180 },
	}
	for _, edge in edges do
		local band = Instance.new("Frame")
		band.Name = "Edge"
		band.Size = edge.Size
		band.Position = edge.Pos
		band.BackgroundColor3 = tint
		band.BackgroundTransparency = 0
		band.BorderSizePixel = 0
		band.Active = false
		band.Parent = gui
		local fade = Instance.new("UIGradient")
		fade.Rotation = edge.Rot -- the screen edge side solid-ish, the inner side clear
		fade.Parent = band
		table.insert(bands, fade)
	end
	local function set(k: number)
		local edgeAlpha = 1 - (1 - spec.Alpha) * math.clamp(k, 0, 1)
		for _, fade in bands do
			fade.Transparency =
				NumberSequence.new({ NumberSequenceKeypoint.new(0, edgeAlpha), NumberSequenceKeypoint.new(1, 1) })
		end
	end
	set(if reduced then 1 else 0)
	gui.Parent = playerGui
	ctx.Track(gui)
	if not reduced then
		animate(spec.Seconds, set)
	end
end

type Ring = { Holder: Model, Set: (centre: Vector3, radius: number, alpha: number, turn: number) -> () }

-- A flat ring of thin neon blocks on the snow (the aura).
local function makeRing(color: Color3, segments: number, height: number, parent: Instance): Ring
	local holder = Instance.new("Model")
	holder.Name = "AuraRing"
	local parts: { BasePart } = {}
	for _ = 1, segments do
		table.insert(parts, neon("Aura", Vector3.one, CFrame.identity, color, holder))
	end
	holder.Parent = parent
	local function set(centre: Vector3, radius: number, alpha: number, turn: number)
		local arc = 2 * math.pi * radius / segments * 0.7
		for i, part in parts do
			if part.Parent then
				local a = (i - 1) / segments * 2 * math.pi + turn
				part.Size = Vector3.new(arc, height, 0.4)
				part.CFrame = CFrame.new(centre) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -radius)
				part.Transparency = 1 - math.clamp(alpha, 0, 1)
			end
		end
	end
	return { Holder = holder, Set = set }
end

-- A white flash over the whole screen (Flash tiers, never under ReducedMotion); its ScreenGui is tracked and also
-- destroyed by itself.
local function flash(ctx: Ctx)
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "RevealFlash"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	local white = Instance.new("Frame")
	white.Size = UDim2.fromScale(1, 1)
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BackgroundTransparency = 1
	white.BorderSizePixel = 0
	white.Active = false
	white.Parent = gui
	gui.Parent = playerGui
	ctx.Track(gui)
	local spec = GIFT.Flash
	animate(spec.In + spec.Out, function(u)
		local t = u * (spec.In + spec.Out)
		local k = if t < spec.In then t / spec.In else 1 - (t - spec.In) / spec.Out
		white.BackgroundTransparency = 1 - spec.Peak * math.clamp(k, 0, 1)
	end)
	task.delay(spec.In + spec.Out + 0.1, function()
		gui:Destroy()
	end)
end

-- Fix round 2026-11-26: the world box of the pet's VISIBLE parts (Transparency < 0.9). GetBoundingBox also counts
-- invisible root / hit parts, so a pet framed by it came out ~30% of the screen instead of Frame.Fill.
local function visibleBox(model: Model): (Vector3?, Vector3?)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local any = false
	for _, part in partsOf(model) do
		if part.Transparency < 0.9 then
			any = true
			local cf, half = part.CFrame, part.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = cf:PointToWorldSpace(Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						lo, hi = lo:Min(p), hi:Max(p)
					end
				end
			end
		end
	end
	if not any then
		return nil, nil
	end
	return lo, hi
end

-- Runs the whole reveal (yields). Returns when the Reveal phase is on, or early when the throw ended.
function GiftReveal.Play(ctx: Ctx)
	if not ctx.Alive() then
		return
	end
	local result = ctx.Result
	local shown = result -- what the HUD shows (a Studio look override dresses a copy)
	local reduced = Juice.Reduced()
	local at: Vector3 = result.To
	local forward = flat(at - result.From)
	local right = forward:Cross(Vector3.yAxis).Unit
	local rarityId = result.Rarity
	local mutation = if type(result.Mutation) == "string" then result.Mutation else nil
	local isNew = result.New == true
	local petId = result.PetId
	-- Studio scenarios: LocalPlayer attr DebugGiftLook = "<Rarity>|<Mutation>|New|<PetId>" dresses this one reveal as
	-- that rarity / mutation / a new pet / another pet's model (the look only: the grant stays the server's).
	local localPlayer = Players.LocalPlayer
	local look = if RunService:IsStudio() and localPlayer then localPlayer:GetAttribute(LOOK_ATTRIBUTE) else nil
	if type(look) == "string" then
		localPlayer:SetAttribute(LOOK_ATTRIBUTE, nil)
		local parts = string.split(look, "|")
		rarityId = if Rarities.ById[parts[1]] then parts[1] else rarityId
		mutation = if parts[2] and parts[2] ~= "" then parts[2] else mutation
		isNew = parts[3] == "New"
		petId = if parts[4] and Pets.ById[parts[4]] then parts[4] else petId
		local copy = table.clone(result)
		copy.Rarity, copy.Mutation, copy.New, copy.PetId = rarityId, mutation or "None", isNew, petId
		shown = copy
	end
	local rank = Rarities.Order[rarityId]
	local rarity = Rarities.ById[rarityId]
	local glowHex = Logic.GlowColor(GIFT, rarityId, mutation, if rarity then rarity.Color else "#FFFFFF")
	local rainbow = glowHex == "Rainbow"
	local baseColor = if rainbow then Color3.new(1, 1, 1) else Color3.fromHex(glowHex)
	local started = os.clock()
	local function colorAt(): Color3
		if rainbow then
			return Color3.fromHSV(Logic.Hue(os.clock() - started, GLOW.HueSeconds), 0.85, 1)
		end
		return baseColor
	end
	local rule = Logic.ShakeRule(GIFT, rank, mutation)
	local tier = Logic.Tier(GIFT, rank, mutation)
	local tl = Logic.Timeline(GIFT, rank, mutation)
	local shakes = rule.Count
	local build = rule.BuildSeconds
	local bigMoment = (rank or 1) >= GIFT.Sounds.OpenFromRank or rainbow
	local variant = Logic.PickVariant(GIFT, rank, mutation, math.random())
	local celebrate = Logic.Celebrate(GIFT, rank, mutation, isNew)

	-- The pet is made now (unparented) so its size is known for the framing.
	local pet = ctx.MakePet(petId, if shown == result then result.Mutation else (mutation or "None"), at)
	ctx.Track(pet)
	for _, d in pet:GetDescendants() do
		if d:IsA("BillboardGui") then
			d.Enabled = false
		end
	end
	pet.Parent = nil
	-- framing box: the pet's VISIBLE parts (fix round 2026-11-26; ears / crystals included, invisible root / hit
	-- parts not); falls back to the bounding box, then to the VisibleHeight attr PetModels sets
	local petBox, fullSize = pet:GetBoundingBox()
	local lo, hi = visibleBox(pet)
	local bottomY = if lo then lo.Y else petBox.Position.Y - fullSize.Y / 2
	local size = if lo and hi then hi - lo else fullSize
	local topY = bottomY + size.Y
	local lift = pet:GetPivot().Position.Y - bottomY
	local depth = math.max(size.X, size.Z)
	local visible = pet:GetAttribute("VisibleHeight")
	local h = if size.Y > 0.1 then size.Y elseif type(visible) == "number" and visible > 0 then visible else 1
	pet:SetAttribute("FramedHeight", h) -- Studio scenarios measure the framing by the same height
	local petPart = pet.PrimaryPart or pet:FindFirstChildWhichIsA("BasePart", true)
	local partToTop = if petPart then topY - petPart.Position.Y else size.Y
	local partToMid = partToTop - size.Y / 2
	-- the camera looks back up the lane (-forward); the pet turns 3/4 toward it
	local facing = CFrame.lookAt(Vector3.zero, forward + right * 0.5)
	local petScale = pet:GetScale()

	Store.Set({ Phase = "Gift", Reveal = shown })

	local gift = GiftModel.Get()
	-- a giant gets a bigger gift (Config Giant.BoxOfHeight of its height), so the box it pops out of stays in the shot
	local scale = Logic.GiftScale(GIFT, h, gift:GetExtentsSize().Y / math.max(gift:GetScale(), 0.01))
	local giant = scale > GIFT.Scale + 1e-6
	local base = CFrame.lookAt(at, at + forward) -- front (-Z) toward the camera
	gift:PivotTo(base)
	gift:ScaleTo(scale)
	local giftH = gift:GetExtentsSize().Y
	local half = gift:GetExtentsSize().X / 2
	gift.Name = "RevealGift"
	gift:SetAttribute("Shakes", shakes)
	gift:SetAttribute("ShakesDone", 0)
	gift:SetAttribute("Opened", false)
	gift:SetAttribute("Variant", variant.Id)
	gift:SetAttribute("Celebrate", celebrate)
	gift:SetAttribute("Rarity", rarityId)
	gift:SetAttribute("Tier", tier.Id)
	gift:SetAttribute("ShownPetId", petId)
	gift:SetAttribute("PetOutAt", tl.Land) -- seconds from the gift appearing (Logic/GiftReveal.Timeline)
	gift:SetAttribute("GiftScale", scale)
	local glow = makeGlow(gift, baseColor)
	local beams = makeBeams(gift, rule, baseColor, reduced, scale)
	gift:SetAttribute("Beams", beams.Count)
	local pose = makePose(gift)
	local boxPart = gift.PrimaryPart
	local mark = boxPart and boxPart:FindFirstChild("Burst")
	local top = if mark and mark:IsA("Attachment")
		then mark.WorldPosition
		elseif boxPart then boxPart.Position + Vector3.yAxis * boxPart.Size.Y / 2
		else at + Vector3.yAxis * 3.2 * scale
	local topH = math.max(0, top.Y - at.Y)
	if not reduced then
		pose(base * CFrame.new(0, GIFT.Drop.From * scale, 0), 1, 1)
	end
	if Logic.FrameDistance(h, workspace.CurrentCamera.FieldOfView, FRAME.Fill, FRAME.MinStuds) > FRAME.HazeFrom then
		clearHaze()
	end
	gift.Parent = ctx.Parent
	ctx.Track(gift)

	-- Camera (v3): ours from now (ctx.Camera with no target only takes the camera over); one RenderStepped glides
	-- from the flight shot to the box, pushes in while it shakes and pulls back to frame the pet as it grows
	-- (Logic/GiftReveal.FrameDistance by the pet's VisibleHeight: giants get a far shot), plus the punch shake.
	ctx.Camera(function(_t: number): CFrame?
		return nil
	end, false, false)
	local camera = workspace.CurrentCamera
	local fov = if camera then camera.FieldOfView else 70
	fovBase = fov
	local view = (forward - right * FRAME.Side + Vector3.yAxis * FRAME.Up).Unit
	local petShown = 0 -- the pet's shown height (studs) above the snow while it is out, for the framing
	local landed = false -- the pet stands on the snow: the (fading) box no longer counts for the framing
	local prePull = false -- a giant: the camera pulls back to the final shot from the anticipation on
	local push = 0 -- 0..PushIn: the camera creeps in while the box shakes
	local shake: { At: number, Studs: number, Seconds: number, Hz: number }? = nil
	local fovKick: { At: number, Fov: number, Seconds: number }? = nil
	local snapCamera = reduced
	local eye: Vector3? = nil
	local focus: Vector3? = nil
	local function wanted(): (Vector3, Vector3)
		local tall, fill = giftH, FRAME.BoxFill
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(16, 9)
		local aspect = math.max(vp.X, 1) / math.max(vp.Y, 1)
		if prePull then
			-- a giant: from the anticipation on the camera already heads for the final shot of the full-size pet, one
			-- continuous pull-back with the (scaled-up) box staying in frame, so the giant grows out of it on screen
			tall, fill = math.max(topH, h, depth / aspect, petShown), FRAME.Fill
		elseif petShown > 0 then
			-- the pet's height, or its width on a narrow (phone portrait / Studio) screen, whichever needs more room
			local width = depth * petShown / math.max(h, 0.1)
			tall, fill = math.max(if landed then 0 else topH, petShown, width / aspect), FRAME.Fill
		end
		local dist = Logic.FrameDistance(tall, fov, fill, FRAME.MinStuds) * (1 - push)
		local f = at + Vector3.yAxis * tall * FRAME.FocusAt
		return f + view * dist, f
	end
	table.insert(
		connections,
		RunService.RenderStepped:Connect(function(dt)
			local cam = workspace.CurrentCamera
			if not cam or not ctx.Alive() then
				return
			end
			if cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CameraType = Enum.CameraType.Scriptable
			end
			local wantEye, wantFocus = wanted()
			-- glide from wherever the camera is (the flight shot); a skip / ReducedMotion snaps
			local fromEye = eye or cam.CFrame.Position
			local fromFocus = focus or (cam.CFrame.Position + cam.CFrame.LookVector * 10)
			-- a giant's pull-back is one slow continuous move (Giant.PullLerp), not a jump behind the flash
			local pulling = giant and (wantEye - wantFocus).Magnitude > (fromEye - fromFocus).Magnitude + 1
			local rate = if pulling then GIFT.Giant.PullLerp else FRAME.Lerp
			local k = if snapCamera then 1 else 1 - math.exp(-dt * rate)
			local newEye, newFocus = fromEye:Lerp(wantEye, k), fromFocus:Lerp(wantFocus, k)
			eye, focus = newEye, newFocus
			local cf = CFrame.lookAt(newEye, newFocus)
			if shake then
				local x, y = Logic.CameraShake(os.clock() - shake.At, shake.Seconds, shake.Studs, shake.Hz)
				cf *= CFrame.new(x, y, 0)
			end
			cam.CFrame = cf
			if fovKick then
				local u = (os.clock() - fovKick.At) / fovKick.Seconds
				cam.FieldOfView = fov + Logic.FovPulse(u, fovKick.Fov)
				if u >= 1 then
					fovKick = nil
					cam.FieldOfView = fov
				end
			end
		end)
	)

	-- A tap skips to the end state (after SkipAfter, so the tap that ended the flight does not count).
	local skipped = false
	local skipFrom = os.clock() + GIFT.SkipAfter
	local inputs: { RBXScriptConnection } = {}
	local function listen(connection: RBXScriptConnection)
		table.insert(inputs, connection)
		table.insert(connections, connection)
	end
	local function wantSkip()
		if os.clock() >= skipFrom then
			skipped = true
		end
	end
	listen(UserInputService.InputBegan:Connect(function(input)
		if isTap(input) then
			wantSkip()
		end
	end))
	local player = Players.LocalPlayer
	if RunService:IsStudio() and player then
		player:SetAttribute(SKIP_ATTRIBUTE, nil)
		listen(player:GetAttributeChangedSignal(SKIP_ATTRIBUTE):Connect(function()
			if player:GetAttribute(SKIP_ATTRIBUTE) == true then
				player:SetAttribute(SKIP_ATTRIBUTE, nil)
				wantSkip()
			end
		end))
	end
	-- Waits `seconds` unless a skip comes first; false once the throw ended.
	local function hold(seconds: number): boolean
		local deadline = os.clock() + seconds
		while os.clock() < deadline do
			if not ctx.Alive() then
				return false
			end
			if skipped then
				return true
			end
			task.wait()
		end
		return ctx.Alive()
	end

	-- `keepFrame`: the framing stays (the signature hop must not bob the camera)
	local function placePet(feet: number, k: number, turn: number, keepFrame: boolean?)
		pet:ScaleTo(petScale * k)
		pet:PivotTo(CFrame.new(at + Vector3.yAxis * (feet + lift * k)) * CFrame.Angles(0, turn, 0) * facing)
		if not keepFrame then
			petShown = feet + h * k
		end
	end
	local idling = false
	local function idle()
		if idling then
			return
		end
		idling = true
		local animator = PetAnimator.new(pet)
		local connection: RBXScriptConnection? = nil
		connection = RunService.RenderStepped:Connect(function(dt)
			if not pet.Parent or not ctx.Alive() then
				if connection then
					connection:Disconnect()
				end
				animator:Destroy()
				return
			end
			if PetAnimator.InRange(pet) then
				animator:Step(dt, false)
			else
				animator:Rest()
			end
		end)
		table.insert(connections, connection :: RBXScriptConnection)
	end

	local stung = false
	local function sting()
		if stung then
			return
		end
		stung = true
		Juice.Sound(JuiceLogic.RevealSound(JuiceConfig.ThrowSounds, rank, mutation))
		if bigMoment then
			Juice.Sound(GIFT.Sounds.Open)
		end
	end

	-- Rays behind the pet + the aura ring (by tier), driven by one Heartbeat until Stop.
	local rays: Rays? = nil
	local raysAt = 0
	local aura: Ring? = nil
	local auraAt = 0
	local auraRadius = math.max(AURA.MinStuds, depth * AURA.OfFootprint) / 2
	local function dressUp(animated: boolean)
		if rays or aura then
			return
		end
		local now = os.clock()
		if tier.Rays > 0 and petPart then
			rays = makeRays(tier.Rays, baseColor, petPart, partToMid, depth * 0.6 + 1, reduced)
			raysAt = if animated then now else now - RAYS.Seconds
			local gui = (rays :: Rays).Gui
			gui.Parent = pet
		end
		if tier.Aura then
			aura = makeRing(baseColor, AURA.Segments, AURA.Height, ctx.Parent)
			ctx.Track((aura :: Ring).Holder)
			auraAt = if animated and not reduced then now else now - AURA.Seconds
		end
		-- fix round 2026-11-26: Rare+ tint the screen edges and burst stars round the pet, so a Legendary clearly
		-- feels bigger than a Common
		if tier.Vignette then
			vignette(baseColor, ctx, reduced or not animated)
		end
		local starCount = tier.Stars or 0
		if starCount > 0 and animated and not reduced then
			local anchor =
				neon("TierStars", Vector3.one, CFrame.new(at + Vector3.yAxis * h * 0.55), baseColor, ctx.Parent)
			ctx.Track(anchor)
			local k = math.max(1, h / 4)
			local stars = emitter(
				"Stars",
				SPARKLE_TEXTURE,
				if rainbow
					then ColorSequence.new(Color3.fromHSV(0.1, 0.8, 1), Color3.fromHSV(0.75, 0.8, 1))
					else ColorSequence.new(Color3.new(1, 1, 1), baseColor),
				anchor
			)
			stars.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.1 * k),
				NumberSequenceKeypoint.new(0.6, 0.8 * k),
				NumberSequenceKeypoint.new(1, 0),
			})
			stars.Lifetime = NumberRange.new(0.6, 1.1)
			stars.Speed = NumberRange.new(10 * k, 18 * k)
			stars.SpreadAngle = Vector2.new(180, 180)
			stars.Drag = 3
			stars.LightEmission = 0.6
			stars.RotSpeed = NumberRange.new(-180, 180)
			stars:Emit(starCount)
			task.delay(CEL.StarsSeconds, function()
				anchor:Destroy()
			end)
		end
		if not rays and not aura then
			return
		end
		table.insert(
			connections,
			RunService.Heartbeat:Connect(function(dt)
				if not ctx.Alive() then
					return
				end
				local t = os.clock()
				local c = colorAt()
				if rays then
					local studs = math.max(RAYS.MinStuds, h * RAYS.OfHeight)
						* math.max(0.2, petShown / math.max(h, 0.1))
					rays.Step(dt, studs, (t - raysAt) / RAYS.Seconds)
					if rainbow then
						rays.SetColor(c)
					end
				end
				if aura then
					local u = math.clamp((t - auraAt) / AURA.Seconds, 0, 1)
					local spin = if reduced then 0 else math.rad(AURA.TurnDegrees) * (t - auraAt)
					aura.Set(
						at + Vector3.yAxis * (AURA.Height / 2 + 0.08),
						auraRadius * (0.3 + 0.7 * easeOut(u)),
						0.15 + 0.6 * easeOut(u),
						spin
					)
				end
			end)
		)
	end

	-- a new or rare pet is celebrated once at the pop (or at a skip): the celebration shake (never under
	-- ReducedMotion), a star burst (not under ReducedMotion), the celebration sound and, for a pet new to the Index,
	-- a NEW! badge over it. Everything goes to ctx.Track.
	local celebrated = false
	local function celebrateNow(withShake: boolean)
		if celebrated or not celebrate then
			return
		end
		celebrated = true
		gift:SetAttribute("Celebrated", true)
		Juice.Sound(CEL.Sound)
		if not reduced then
			if withShake and not shake then
				shake = { At = os.clock(), Studs = CEL.ShakeStuds, Seconds = CEL.ShakeSeconds, Hz = CEL.ShakeHz }
			end
			local anchor = neon("CelebrateStars", Vector3.one, CFrame.new(top), baseColor, ctx.Parent)
			ctx.Track(anchor)
			local stars = emitter(
				"Stars",
				SPARKLE_TEXTURE,
				if rainbow
					then ColorSequence.new(Color3.fromHSV(0, 0.8, 1), Color3.fromHSV(0.6, 0.8, 1))
					else ColorSequence.new(Color3.new(1, 0.95, 0.6), baseColor),
				anchor
			)
			stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
			stars.Lifetime = NumberRange.new(0.8, 1.3)
			stars.Speed = NumberRange.new(14, 24)
			stars.SpreadAngle = Vector2.new(180, 180)
			stars.Drag = 2
			stars.LightEmission = 1
			stars.RotSpeed = NumberRange.new(-200, 200)
			stars:Emit(CEL.Stars)
			task.delay(CEL.StarsSeconds, function()
				anchor:Destroy()
			end)
		end
		if isNew and petPart then
			local spec = CEL.Badge
			local badge = Instance.new("BillboardGui")
			badge.Name = "NewBadge"
			badge.Adornee = petPart
			badge.Size = UDim2.fromScale(spec.Width, spec.Height)
			badge.StudsOffsetWorldSpace = Vector3.new(0, partToTop + spec.Above, 0)
			badge.AlwaysOnTop = true
			badge.LightInfluence = 0
			local card = Instance.new("Frame")
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			card.Position = UDim2.fromScale(0.5, 0.5)
			card.Size = UDim2.fromScale(1, 1)
			card.Rotation = -8
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.BorderSizePixel = 0
			card.Parent = badge
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.3, 0)
			corner.Parent = card
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 4
			stroke.Color = Color3.fromRGB(20, 24, 48)
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = card
			local fill = Instance.new("UIGradient")
			fill.Rotation = 90
			fill.Color = ColorSequence.new(Color3.fromRGB(255, 186, 60), Color3.fromRGB(240, 110, 20))
			fill.Parent = card
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale(0.85, 0.75)
			label.Font = Theme.Font
			label.Text = spec.Text
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.Parent = card
			local outline = Instance.new("UIStroke")
			outline.Thickness = 3
			outline.Color = Color3.fromRGB(20, 24, 48)
			outline.Parent = label
			local pop = Instance.new("UIScale")
			pop.Scale = if reduced then 1 else 0.2
			pop.Parent = card
			badge.Parent = pet
			if not reduced then
				animate(spec.PopSeconds, function(u)
					pop.Scale = JuiceLogic.PopScale(u, 0.2, 1.25)
				end)
			end
		end
	end

	local opened = false
	local unfold: Unfold? = nil
	local function openBox(animated: boolean)
		if opened then
			return
		end
		opened = true
		pose(base, 1, 1)
		gift:SetAttribute("ShakesDone", shakes)
		gift:SetAttribute("Opened", true)
		local box = makeUnfold(gift)
		unfold = box
		if animated and not reduced then
			animate(UNFOLD.Seconds, box.Step)
		else
			box.Step(1)
		end
	end

	-- The whole box + pop part of the reveal; returns early on a skip or when the throw ended.
	local function sequence()
		-- 1) The gift drops in from the sky onto the treat (whoosh) while the camera glides over.
		if not reduced then
			Juice.Sound(JuiceConfig.ThrowSounds.Whoosh)
			animate(GIFT.Drop.Seconds, function(u)
				local turn = math.rad(90) * GIFT.Drop.Turns * 4 * (1 - u)
				local y = Logic.DropHeight(u, GIFT.Drop.From * scale)
				pose(base * CFrame.new(0, y, 0) * CFrame.Angles(0, turn, 0), 1, 1)
			end)
		end
		if not hold(tl.Impact - tl.Drop) or skipped then
			return
		end
		-- 2) Impact: thud, the treat is gone under the box, snow puffs, the box squashes and springs back.
		if ctx.Treat then
			ctx.Treat.Transparency = 1
		end
		Juice.Sound(JuiceConfig.ThrowSounds.Land)
		if not reduced then
			Juice.Puff(at + Vector3.yAxis * 0.4, 10)
			animate(GIFT.Impact.Seconds, function(u)
				local xz, y = Logic.Squash(Logic.SquashSpring(u, GIFT.Impact.Squash))
				pose(base, xz, y)
			end)
		end
		if not hold(tl.Shake - tl.Impact) or skipped then
			return
		end

		-- 3) Shakes, each stronger and sooner, while the seam light grows in the rarity colour and the camera
		-- creeps in.
		local starts = Logic.ShakeStarts(shakes, build, GIFT.ShakeSeconds, GIFT.ShakeEase)
		local done = 0
		animate(build, function(u)
			if not gift.Parent then
				return
			end
			local t = u * build
			push = if reduced then 0 else FRAME.PushIn * easeOut(u)
			local tilt, hop, twist = 0, 0, 0
			for i, start in starts do
				if i > done and t >= start then
					done = i
					gift:SetAttribute("ShakesDone", done)
					Juice.Sound(GIFT.Sounds.Shake)
				end
				local peak = Logic.ShakeDegrees(i, shakes, GIFT.ShakeDegrees, GIFT.ShakeSoftest)
				local ramp = peak / GIFT.ShakeDegrees
				tilt += Logic.ShakeTilt(t - start, GIFT.ShakeSeconds, peak * variant.Tilt, GIFT.ShakeWobbles)
				twist += Logic.ShakeTilt(
					t - start,
					GIFT.ShakeSeconds,
					GIFT.TwistDegrees * ramp * variant.Twist,
					GIFT.ShakeWobbles
				)
				hop += Logic.ShakeHop(t - start, GIFT.ShakeSeconds, GIFT.ShakeHop * ramp * variant.Hop)
			end
			local level = Logic.GlowLevel(t, starts, GIFT.ShakeSeconds)
			local flicker = level * (0.85 + 0.15 * math.sin(t * 37))
			local color = colorAt()
			glow.Set(flicker, color)
			beams.Set(flicker, color, t)
			if reduced then
				return
			end
			local a = math.rad(tilt)
			pose(
				base * CFrame.new(0, half * math.sin(math.abs(a)) + hop, 0) * CFrame.Angles(0, math.rad(twist), a),
				1,
				1
			)
		end)
		if not hold(tl.Anticipate - tl.Shake) or skipped then
			return
		end

		-- 4) Anticipation: the box squashes down once more, the light at full; Flash tiers freeze white-hot.
		gift:SetAttribute("ShakesDone", shakes)
		prePull = giant
		local antic = GIFT.Anticipation
		if not reduced then
			animate(antic.Seconds, function(u)
				local xz, y = Logic.Squash(antic.Squash * u * u)
				pose(base, xz, y)
			end)
		end
		glow.Set(1, colorAt())
		if not hold(tl.Beat - tl.Anticipate) or skipped then
			return
		end
		if tier.Flash then
			local hot = Instance.new("Highlight")
			hot.Name = "WhiteHot"
			-- fix round 2026-11-26: tinted, capped at WhiteHot.FillPeak: the box stays opaque and saturated
			hot.FillColor = baseColor:Lerp(Color3.new(1, 1, 1), 0.5)
			hot.OutlineColor = Color3.new(1, 1, 1)
			hot.FillTransparency = 1
			hot.DepthMode = Enum.HighlightDepthMode.Occluded
			hot.Parent = gift
			animate(GIFT.ExtraBeat, function(u)
				hot.FillTransparency = 1 - GIFT.WhiteHot.FillPeak * u
				beams.Set(1, Color3.new(1, 1, 1):Lerp(colorAt(), 1 - u), build + u)
			end)
			if not hold(tl.Pop - tl.Beat) or skipped then
				return
			end
			hot:Destroy()
		end

		-- 5) POP: stretch up, lid off, the ribbon snaps, the walls flop open, burst + confetti, the sting; Punch
		-- tiers kick the camera, Flash tiers flash the screen; the pet shoots out growing past full size.
		Juice.Sound(GIFT.Sounds.Pop)
		sting()
		untie(gift, if boxPart then boxPart.Position else at, GIFT.OpenSeconds, reduced, scale)
		lidOff(gift, forward, GIFT.OpenSeconds, reduced, scale)
		openBox(true)
		burst(top, colorAt, rainbow, ctx, reduced, scale)
		animate(GIFT.OpenSeconds, function(u)
			local color = colorAt()
			glow.Set(1 - u, color)
			beams.Set(1 - u, color, build + u * GIFT.OpenSeconds)
		end)
		if not reduced then
			if tier.Punch then
				local p = GIFT.Punch
				fovKick = { At = os.clock(), Fov = p.Fov, Seconds = p.Seconds }
				shake = { At = os.clock(), Studs = p.ShakeStuds, Seconds = p.ShakeSeconds, Hz = p.ShakeHz }
			end
			if tier.Flash then
				flash(ctx)
			end
		end
		celebrateNow(true)
		dressUp(true)
		pet.Parent = ctx.Parent
		local P = GIFT.PopOut
		local startScale = math.clamp(math.min(P.StartScale, topH * 0.8 / math.max(h, 0.1)), 0.01, 1)
		local apex = P.Apex + h * 0.1
		if reduced then
			placePet(0, 1, 0)
		else
			animate(P.Seconds, function(u)
				if pet.Parent then
					local feet, k = Logic.PopOut(u, topH, apex, startScale, P.Overshoot, P.Share)
					placePet(feet, k, math.rad(360) * (1 - u) * 0.5)
				end
			end)
		end
		if not hold(tl.Land - tl.Pop) or skipped then
			return
		end

		-- 6) Landing: squash bounce, puff, idle starts; then the signature beat (a happy hop with a spin).
		landed = true
		placePet(0, 1, 0)
		idle()
		if not reduced then
			Juice.Puff(at + Vector3.yAxis * 0.5, 8)
			local L = GIFT.LandSquash
			animate(L.Seconds, function(u)
				placePet(0, Logic.LandBounce(u, L.Amount), 0)
			end)
		end
		-- the open box fades soon after the land (fix round 2026-11-26): the pet, not the paper, is the hero
		local walls = unfold
		if walls and not reduced then
			local wait, long = UNFOLD.FadeAfterLand, UNFOLD.FadeSeconds
			animate(wait + long, function(u)
				walls.Fade((u * (wait + long) - wait) / long)
			end)
		end
	end
	sequence()
	if not ctx.Alive() then
		return
	end

	-- End state (also what a skip jumps to): the box open and flat, the pet on it, idling, rays / aura on, the camera
	-- on the final shot, the FOV back.
	if skipped then
		cancelAnimations()
		fovKick = nil
		shake = nil
		if camera then
			camera.FieldOfView = fov
		end
		for _, name in { "WhiteHot" } do
			local item = gift:FindFirstChild(name)
			if item then
				item:Destroy()
			end
		end
		if not opened then
			Juice.Sound(GIFT.Sounds.Pop)
			burst(top, colorAt, rainbow, ctx, true, scale) -- the light in place, no confetti: a skip is quick
		end
		openBox(false)
		if unfold then
			unfold.Step(1)
		end
		sting()
		celebrateNow(false)
		dressUp(false)
		landed = true
		placePet(0, 1, 0)
		snapCamera = true
	end
	hideOpened(gift)
	pet.Parent = ctx.Parent
	if not skipped and petShown <= 0 then
		placePet(0, 1, 0)
	end
	idle()
	gift:SetAttribute("PetOut", true)

	-- 7) The approved HUD reveal: the name letter by letter + "1 in N" (phase Guess) while the pet does its
	-- signature beat, then Reveal. A tap during the letters (or the skip above) goes straight to Reveal.
	if not skipped then
		Store.Set({ Phase = "Guess", GuessAt = os.clock() })
		if not reduced then
			local S = GIFT.Signature
			local hop = math.min(S.HopMax, h * S.HopOfHeight)
			hold(GIFT.LandSquash.Seconds)
			if ctx.Alive() and not skipped then
				animate(S.Seconds, function(u)
					local up, turn = Logic.Signature(u)
					placePet(hop * up, 1, math.rad(360) * S.Turns * turn, true)
				end)
			end
		end
		snapCamera = false
		if not hold(CUT.GuessSeconds - (if reduced then 0 else GIFT.LandSquash.Seconds)) then
			return
		end
		if skipped then
			cancelAnimations()
			placePet(0, 1, 0)
		end
	end
	-- the unfolded box fades away under the pet
	local box = unfold
	if box and not reduced then
		animate(UNFOLD.FadeSeconds, box.Fade)
	elseif box then
		box.Fade(1)
	end
	-- the tap listeners are done (the idle loop, camera and rays stay until Stop; Reveal's own tap closes it in
	-- ThrowController)
	for _, connection in inputs do
		connection:Disconnect()
	end
	Store.Set({ Phase = "Reveal", RevealAt = os.clock() })
end

return GiftReveal
