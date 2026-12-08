--!strict
-- Spin-throw, client side. Stepping onto Map.ThrowOrigin: a short black fade
-- places the avatar on the centre of the line, then the cutscene: HUD, core UI and other players hidden, camera
-- behind with a slow sway, the avatar holds the treat, the heavy meter climbs slowly and drops fast, TAP TO THROW!.
-- Tap -> a real throw pose (wind-up behind the head, fast swing with a swoosh, follow-through); the treat leaves the
-- hand at the end of the swing and flies far and low. Landing -> snow puff + bounce, the treat pops into a gift box
-- that shakes (rarer = more) while the HUD opens the name letter by letter with "1 in N" climbing; the ribbon
-- unties, the lid flies off in a burst of the rarity colour and the pet jumps out (_GiftReveal), LUCKY! for rare
-- ones, tap to continue -> the avatar steps back off the line with the pet in its hands (the server holds it).
-- Everything shown comes from the server (ThrowLaunched / ThrowRevealed); the client only times the presentation.
-- Config/Throw.Input = "Spin": instead of the tap, HOLD spins the treat overhead (it
-- circles with the ring's spark, Logic/SpinRing) with rising whooshes, RELEASE throws through the same release()
-- and the same Meter.At value; "Meter" keeps the tap exactly as before.
-- SUPER PERFECT / sky boosters (2026-11-27): a launch the server marked Super gets a long golden trail with sparkles
-- (+ the gold flash / word / sound in ThrowHud on the thrower's screen); the server's Boost rings hang on the path
-- (Controllers/Throw/_SkyRing) and the treat follows Logic/SkyBoost.Point, so it lands on the server's To.
-- Studio only: BindableFunction LocalPlayer.ThrowDebug ("begin" | "release" | "perfect" | "close" | "dropReveal" |
-- "spinHold" | "spinRelease" | "super"; "state" returns Super / Rings / RingsPassed / Landed / Reveal too).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local Meter = require(Shared.Logic.Meter)
local ThrowConfig = require(Shared.Config.Throw)
local FallConfig = require(Shared.Config.FallGuard)
local FallLogic = require(Shared.Logic.FallGuard)
local ThrowSlots = require(Shared.Logic.ThrowSlots)
local SteerConfig = require(Shared.Config.Steer)
local Steer = require(Shared.Logic.Steer)
local Flight = require(script.Parent._Flight)
local SkyRing = require(script.Parent._SkyRing)
local SkyBoost = require(Shared.Logic.SkyBoost)
local SkyBoosters = require(Shared.Config.SkyBoosters)
local Treats = require(Shared.Config.Treats)
local FoodModels = require(ReplicatedStorage.Shared.Food.FoodModels)
local KeyframePlayer = require(ReplicatedStorage.Shared.Animation.KeyframePlayer)
local Pets = require(Shared.Config.Pets)
local ThrowPayload = require(Shared.Logic.ThrowPayload)
local Store = require(Shared.Source.Features.App.Screens.Throw._ThrowStore)
local Juice = require(Shared.Features.Services.Juice.Juice)
local JuiceConfig = require(Shared.Config.Juice)
local GiftReveal = require(script.Parent._GiftReveal)
local SpinRing = require(Shared.Logic.SpinRing)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local ThrowController = { Priority = 60 }

local CUT = (ThrowConfig :: any).Cutscene
local SPIN = ThrowConfig.Spin
local SPIN_INPUT = (ThrowConfig :: any).Input == "Spin"
local SNOW = Color3.fromRGB(246, 250, 255)
local SPACE_ACTION = "ThrowTap"
local FADE_GUI = "ThrowFade"
local CORE_TYPES = {
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Health,
}

local effects = Instance.new("Folder")
effects.Name = "ThrowEffects"

local saved: { WalkSpeed: number, JumpPower: number, JumpHeight: number, AutoRotate: boolean }? = nil
local throwToken = 0
local dropNextReveal = false
local armed = true
local cutscene = false
local hiddenGuis: { ScreenGui } = {}
local coreSaved: { [Enum.CoreGuiType]: boolean } = {}
local displaySaved: { [Humanoid]: Enum.HumanoidDisplayDistanceType } = {}
local cameraConnection: RBXScriptConnection? = nil
local poseConnection: RBXScriptConnection? = nil
local handConnection: RBXScriptConnection? = nil
local handTreat: BasePart? = nil
local spinConnections: { RBXScriptConnection } = {}
local spinTrail: { Instance }? = nil
local groundTreat: BasePart? = nil
local revealParts: { Instance } = {}
local landing = { Landed = false, Ready = false, Pending = nil :: { [string]: any }? }
local fadeFrame: Frame? = nil
local stopOwnFlight: (() -> ())? = nil
type FlightView = {
	Id: number,
	Offset: number,
	Catch: (number, boolean, number) -> (),
}
local flights: { [number]: FlightView } = {}
-- Studio scenarios (ThrowDebug "state"): the own flight's sky rings and where its treat came down (sky_boost_*).
local debugFlight = { Rings = 0, Passed = 0, Landed = nil :: Vector3?, Super = false }

local function brick(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Plastic
	for _, face in { "Top", "Bottom", "Front", "Back", "Left", "Right" } do
		(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
	end
	for key, value in props do
		(part :: any)[key] = value
	end
	return part
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end

local function humanoidAndRoot(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

-- Fall guard: the cutscene snaps the
-- avatar onto the line and back off it, onto a 1-stud floor at the lip of a drop. A snap now stands the avatar ON
-- the floor a ray finds under the target (Logic/FallGuard.StandY), never inside it, with no velocity; nil = no
-- collidable floor under the target (the caller does not move the avatar there).
local function standOn(root: BasePart, humanoid: Humanoid?, at: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, effects }
	params.RespectCanCollide = true
	local offset = (if humanoid then humanoid.HipHeight else 2) + root.Size.Y / 2
	local feet = at.Y - offset
	local hit = workspace:Raycast(
		Vector3.new(at.X, feet + FallConfig.RayUp, at.Z),
		Vector3.new(0, -(FallConfig.RayUp + FallConfig.RayDown), 0),
		params
	)
	if not hit then
		return nil
	end
	return Vector3.new(at.X, FallLogic.StandY(hit.Position.Y, offset), at.Z)
end

local function throwLine(): BasePart?
	local map = workspace:FindFirstChild("Map")
	local part = map and map:FindFirstChild("ThrowOrigin")
	return if part and part:IsA("BasePart") then part else nil
end

-- The treat the player has equipped (server-published player attribute EquippedTreat, Services/Shop/TreatShop).
local function equippedTreat(): Treats.Treat
	local id = player:GetAttribute("EquippedTreat")
	return Treats.ById[if type(id) == "string" then id else Treats.Default] or Treats.ById[Treats.Default]
end

local function treatColor(): Color3
	return Color3.fromHex(equippedTreat().Color)
end

-- Black fade (own ScreenGui above everything, kept through the cutscene).
local function fade(to: number, seconds: number)
	if not fadeFrame then
		local gui = Instance.new("ScreenGui")
		gui.Name = FADE_GUI
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 1000
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		fadeFrame = frame
	end
	TweenService
		:Create(fadeFrame :: Frame, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 - to })
		:Play()
end

local function lockMovement()
	local humanoid = humanoidAndRoot()
	if not humanoid or saved then
		return
	end
	saved = {
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
	}
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false
end

local function unlockMovement()
	local humanoid = humanoidAndRoot()
	if humanoid and saved then
		humanoid.WalkSpeed = saved.WalkSpeed
		humanoid.JumpPower = saved.JumpPower
		humanoid.JumpHeight = saved.JumpHeight
		humanoid.AutoRotate = saved.AutoRotate
	end
	saved = nil
end

local function setCharacterHidden(other: Player, hidden: boolean)
	local character = other.Character
	if not character then
		return
	end
	local value = if hidden then 1 else 0
	for _, d in character:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and d.LocalTransparencyModifier ~= value then
			d.LocalTransparencyModifier = value
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if hidden and displaySaved[humanoid] == nil then
			displaySaved[humanoid] = humanoid.DisplayDistanceType
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		elseif not hidden and displaySaved[humanoid] ~= nil then
			humanoid.DisplayDistanceType = displaySaved[humanoid]
			displaySaved[humanoid] = nil
		end
	end
	local held = workspace:FindFirstChild("Held_" .. other.Name, true)
	if held then
		for _, d in held:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = value
			end
		end
	end
end

local function refreshHidden()
	local own = workspace:FindFirstChild("Held_" .. player.Name, true)
	if own then
		for _, d in own:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = if cutscene then 1 else 0
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			setCharacterHidden(other, cutscene or other:GetAttribute("Throwing") == true)
		end
	end
end

local function enterCutscene()
	if cutscene then
		return
	end
	cutscene = true
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui then
		for _, screen in gui:GetChildren() do
			if screen:IsA("ScreenGui") and screen.Enabled and screen.Name ~= "React" and screen.Name ~= FADE_GUI then
				screen.Enabled = false
				table.insert(hiddenGuis, screen)
			end
		end
	end
	for _, kind in CORE_TYPES do
		local ok, on = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
		if ok then
			coreSaved[kind] = on
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
		end
	end
	Store.Set({ Cutscene = true })
	refreshHidden()
end

local function exitCutscene()
	if not cutscene then
		return
	end
	cutscene = false
	for _, screen in hiddenGuis do
		if screen.Parent then
			screen.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	for kind, on in coreSaved do
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, on)
	end
	table.clear(coreSaved)
	Store.Set({ Cutscene = false })
	refreshHidden()
end

local function stopCamera()
	if cameraConnection then
		cameraConnection:Disconnect()
		cameraConnection = nil
	end
end

local FOLLOW_BLEND = 0.35
local function driveCamera(target: (number) -> CFrame?, follow: boolean?, snap: boolean?)
	stopCamera()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local started = os.clock()
	if snap then
		local first = target(0)
		if first then
			camera.CFrame = first
		end
	end
	cameraConnection = RunService.RenderStepped:Connect(function(dt)
		-- the shot keeps the camera even if something swaps workspace.CurrentCamera or sets it back to Custom
		-- (Studio's screen capture did, #113): the cutscene camera is ours until resetCamera
		camera = workspace.CurrentCamera
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		local t = os.clock() - started
		local wanted = target(t)
		if wanted then
			local alpha = math.min(1, dt * CUT.CameraLerp)
			if follow then
				alpha = if t >= FOLLOW_BLEND then 1 else math.max(alpha, t / FOLLOW_BLEND)
			end
			camera.CFrame = camera.CFrame:Lerp(wanted, alpha)
		end
	end)
end

local function resetCamera()
	stopCamera()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = humanoidAndRoot()
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

local function meterShot()
	local line = throwLine()
	local _, root = humanoidAndRoot()
	if not line or not root then
		return
	end
	local look, right = flat(line.CFrame.LookVector), line.CFrame.RightVector
	local anchor = root.Position
	driveCamera(function(t)
		local sway = right * math.sin(t * 0.8) * CUT.SwayStuds
			+ Vector3.yAxis * math.sin(t * 1.25) * CUT.SwayStuds * 0.5
		local eye = anchor - look * CUT.MeterBack + Vector3.yAxis * CUT.MeterUp + right * CUT.MeterSide + sway
		return CFrame.lookAt(eye, anchor + look * 40 + Vector3.yAxis * 2)
	end, false, true)
end

------------------------------------------------------------------------------------------------------------------
-- Throw pose (procedural R15 Motor6D.Transform, written after the Animator each Stepped; no animation asset).
type Pose = { wy: number, wx: number, rsx: number, rsz: number, rex: number, lsx: number, lsz: number, cr: number }
local POSES: { [string]: Pose } = {
	rest = { wy = 0, wx = 0, rsx = 0, rsz = 0, rex = 0, lsx = 0, lsz = 0, cr = 0 },
	ready = { wy = -8, wx = 0, rsx = 40, rsz = 0, rex = 70, lsx = 12, lsz = 0, cr = 0 },
	wind = { wy = -48, wx = 14, rsx = 205, rsz = -12, rex = 85, lsx = 85, lsz = 12, cr = -0.35 },
	release = { wy = 32, wx = -20, rsx = 88, rsz = 0, rex = 6, lsx = -15, lsz = 0, cr = -0.55 },
	follow = { wy = 48, wx = -26, rsx = 25, rsz = 8, rex = 20, lsx = -35, lsz = 0, cr = -0.45 },
}

local function mix(a: Pose, b: Pose, t: number): Pose
	local out = {} :: any
	for key, value in a :: any do
		out[key] = value + ((b :: any)[key] - value) * t
	end
	return out
end

-- The pose is written on the joint Transform (Motor6D or AnimationConstraint; this place uses the avatar joint
-- upgrade) every Stepped, right after the Animator wrote its own Transform for the frame; when the pose ends the
-- Animator takes the joints back by itself.
local function joint(character: Model, part: string, name: string): Instance?
	local p = character:FindFirstChild(part)
	local m = p and p:FindFirstChild(name)
	if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then
		return m
	end
	return nil
end

local function setJoint(m: Instance?, offset: CFrame)
	if m then
		(m :: any).Transform = offset
	end
end

local function applyPose(pose: Pose)
	local character = player.Character
	if not character then
		return
	end
	local r = math.rad
	setJoint(joint(character, "UpperTorso", "Waist"), CFrame.Angles(r(pose.wx), r(pose.wy), 0))
	setJoint(joint(character, "RightUpperArm", "RightShoulder"), CFrame.Angles(r(pose.rsx), 0, r(pose.rsz)))
	setJoint(joint(character, "RightLowerArm", "RightElbow"), CFrame.Angles(r(pose.rex), 0, 0))
	setJoint(joint(character, "LeftUpperArm", "LeftShoulder"), CFrame.Angles(r(pose.lsx), 0, r(pose.lsz)))
	setJoint(joint(character, "LowerTorso", "Root"), CFrame.new(0, pose.cr, 0))
	for _, side in { "Right", "Left" } do
		setJoint(joint(character, side .. "UpperLeg", side .. "Hip"), CFrame.Angles(r(-pose.cr * 57), 0, 0))
		setJoint(joint(character, side .. "LowerLeg", side .. "Knee"), CFrame.Angles(r(pose.cr * 114), 0, 0))
	end
end

local function stopPose()
	if poseConnection then
		poseConnection:Disconnect()
		poseConnection = nil
	end
end

local function drivePose(fn: (number) -> Pose?)
	stopPose()
	local started = os.clock()
	poseConnection = RunService.Stepped:Connect(function()
		local pose = fn(os.clock() - started)
		if pose then
			applyPose(pose)
		else
			stopPose()
		end
	end)
end

-- Character animations: a published id in Config/Throw.AnimationIds plays through the Animator (and replicates);
-- an empty id plays the KeyframeSequence in Assets.Animations through Shared/Animation/KeyframePlayer, in Studio
-- and live alike.
local tracks: { [string]: any } = {}
local tracksFor: Model? = nil
local function track(name: string): any
	local character = player.Character
	if not character then
		return nil
	end
	if tracksFor ~= character then
		for _, old in tracks do
			old:Destroy()
		end
		table.clear(tracks)
		tracksFor = character
	end
	if tracks[name] then
		return tracks[name]
	end
	local ids = (ThrowConfig :: any).AnimationIds or {}
	local id = ids[name]
	if not id or id == "" then
		local clip = KeyframePlayer.ForCharacter(character, name)
		tracks[name] = clip
		return clip
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, loaded = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if ok and loaded then
		tracks[name] = loaded
		return loaded
	end
	-- an id that does not load (moderation, wrong owner): the KeyframeSequence still plays
	local clip = KeyframePlayer.ForCharacter(character, name)
	tracks[name] = clip
	return clip
end

local function stopTracks()
	for _, t in tracks do
		t:Stop(0.2)
	end
end

local function releaseHandTreat()
	if handConnection then
		handConnection:Disconnect()
		handConnection = nil
	end
	if handTreat then
		handTreat:Destroy()
		handTreat = nil
	end
end

local function holdTreat()
	releaseHandTreat()
	local treat = brick({ Name = "HandTreat", Size = Vector3.new(1.3, 1.3, 1.3), Color = treatColor() })
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(0, 0, 0)
	outline.Parent = treat
	-- #79: the treat in the hand is the food's own model; the brick only carries it
	FoodModels.Dress(treat, equippedTreat().Id)
	treat.Parent = effects
	handTreat = treat
	handConnection = RunService.RenderStepped:Connect(function()
		local character = player.Character
		local state = Store.Get()
		if SPIN_INPUT and state.HoldAt > 0 and state.Phase == "Meter" then
			-- Spin input: the treat circles overhead in step with the ring's spark (the top of the ring = in front)
			local _, root = humanoidAndRoot()
			if root then
				local x, y = SpinRing.Point(SpinRing.Angle(os.clock() - state.OpenedAt), SPIN.Orbit.RadiusStuds)
				local look, right = flat(root.CFrame.LookVector), flat(root.CFrame.RightVector)
				local at = root.Position + Vector3.yAxis * SPIN.Orbit.HeightStuds + right * x - look * y
				treat.CFrame = CFrame.lookAt(at, at + look)
				return
			end
		end
		local hand = character and character:FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			treat.CFrame = hand.CFrame * CFrame.new(0, -0.75, -0.15)
		end
	end)
	local hold = track("R15_TreatHold")
	if hold then
		hold:Play(0.25)
	else
		drivePose(function(t)
			return mix(POSES.rest, POSES.ready, math.min(1, t / 0.3))
		end)
	end
end

-- Swoosh trail on the throwing hand, on for the swing only.
local function swoosh(seconds: number)
	local character = player.Character
	local hand = character and character:FindFirstChild("RightHand")
	if not hand then
		return
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, -1.4, 0)
	a0.Parent, a1.Parent = hand, hand
	Juice.Sound(JuiceConfig.ThrowSounds.Whoosh, 0.2) -- #80: sound only, the swing is unchanged
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.28
	trail.LightEmission = 0.4
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.FaceCamera = true
	trail.Parent = hand
	task.delay(seconds, function()
		trail.Enabled = false
	end)
	task.delay(seconds + 0.4, function()
		trail:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

-- Wind-up -> swing -> follow-through -> back to rest. Returns seconds until the treat leaves the hand.
local function orbitShot(seconds: number)
	local _, root = humanoidAndRoot()
	if not root then
		return
	end
	local center = root.Position
	local look = flat(root.CFrame.LookVector)
	local base = math.atan2(look.X, look.Z)
	driveCamera(function(t)
		-- from behind-right round the throwing side to the front-right, then back behind for the release
		local u = math.clamp(t / seconds, 0, 1)
		local swing = math.sin(u * math.pi) -- 0 -> 1 -> 0
		local a = base + math.pi + math.rad(35) + math.rad(150) * swing
		local r = CUT.OrbitRadius - 2 * swing
		local eye = center + Vector3.new(math.sin(a) * r, 2.2 + 0.8 * swing, math.cos(a) * r)
		return CFrame.lookAt(eye, center + Vector3.new(0, 1.2, 0) + look * (2 * (1 - swing)))
	end)
end

local function playThrow(): number
	local throwTrack = track("R15_TreatThrow")
	if throwTrack then
		local hold = tracks["R15_TreatHold"]
		if hold then
			hold:Stop(0.1)
		end
		stopPose()
		throwTrack:Play(0.08)
		local released = false
		local connection
		connection = throwTrack:GetMarkerReachedSignal("Release"):Connect(function()
			released = true
			connection:Disconnect()
			releaseHandTreat()
		end)
		task.delay(CUT.ReleaseAt + 0.25, function()
			if not released then
				connection:Disconnect()
				releaseHandTreat()
			end
		end)
		task.delay(CUT.ReleaseAt - 0.18, function()
			swoosh(0.3)
		end)
		orbitShot(CUT.ReleaseAt)
		return CUT.ReleaseAt
	end
	local W, S, F, R = CUT.WindupSeconds, CUT.SwingSeconds, CUT.FollowSeconds, CUT.ReturnSeconds
	drivePose(function(t)
		if t < W then
			local u = t / W
			return mix(POSES.ready, POSES.wind, 1 - (1 - u) ^ 3)
		elseif t < W + S then
			local u = (t - W) / S
			return mix(POSES.wind, POSES.release, u * u)
		elseif t < W + S + F then
			local u = (t - W - S) / F
			return mix(POSES.release, POSES.follow, 1 - (1 - u) ^ 2)
		elseif t < W + S + F + R then
			local u = (t - W - S - F) / R
			return mix(POSES.follow, POSES.rest, u * u * (3 - 2 * u))
		end
		return nil
	end)
	task.delay(W - 0.04, function()
		swoosh(S + 0.12)
	end)
	task.delay(W + S, releaseHandTreat)
	return W + S
end

------------------------------------------------------------------------------------------------------------------
local function cleanReveal()
	GiftReveal.Stop()
	for _, item in revealParts do
		if item.Parent then
			item:Destroy()
		end
	end
	table.clear(revealParts)
	if groundTreat then
		groundTreat:Destroy()
		groundTreat = nil
	end
end

-- Spin input: ends the hold's sound watch, input watch and the treat's trail (the hold state is the Store's HoldAt).
local function stopSpin()
	for _, connection in spinConnections do
		connection:Disconnect()
	end
	table.clear(spinConnections)
	if spinTrail then
		for _, item in spinTrail do
			item:Destroy()
		end
		spinTrail = nil
	end
end

local function finish()
	throwToken += 1
	stopSpin()
	if stopOwnFlight then
		stopOwnFlight()
		stopOwnFlight = nil
	end
	landing.Landed, landing.Ready, landing.Pending = false, false, nil
	cleanReveal()
	stopPose()
	stopTracks()
	releaseHandTreat()
	local wasCutscene = cutscene
	exitCutscene()
	resetCamera()
	unlockMovement()
	if fadeFrame then
		fade(0, 0.01)
	end
	if wasCutscene then
		local line = throwLine()
		local humanoid, root = humanoidAndRoot()
		if line and root then
			local look = flat(line.CFrame.LookVector)
			local along = (root.Position - line.Position):Dot(line.CFrame.LookVector)
			local target = standOn(root, humanoid, root.Position - look * CUT.StepBackStuds)
			if target and math.abs(along) <= ThrowConfig.Start.MaxAlongStuds + 1 then
				root.CFrame = CFrame.lookAt(target, target - look)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
	armed = false
	Store.Set({
		Phase = "Idle",
		Stopped = false,
		Launch = false,
		Reveal = false,
		FlakeHit = false,
		FlakeHits = 0,
		SpinEnd = 0,
		SpeedUntil = 0,
		FlightStart = 0,
		RevealAt = 0,
		GuessAt = 0,
		HoldAt = 0,
		SuperAt = 0,
	})
end

local function makePet(petId: string, mutation: string, at: Vector3): Model
	local petsFolder = Shared:FindFirstChild("Pets")
	local factory = petsFolder and petsFolder:FindFirstChild("PetModels")
	if factory and factory:IsA("ModuleScript") then
		local ok, model = pcall(function()
			return (require(factory) :: any).Create(petId, mutation)
		end)
		if ok and typeof(model) == "Instance" and model:IsA("Model") then
			local box, size = model:GetBoundingBox()
			local lift = model:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
			model:PivotTo(CFrame.new(at + Vector3.new(0, lift, 0)))
			model.Parent = effects
			return model
		end
	end
	local pet = Pets.ById[petId]
	local size = 4 * (pet and pet.Size or 1)
	local model = Instance.new("Model")
	model.Name = "PetPlaceholder_" .. petId
	local body = brick({
		Name = "Body",
		Size = Vector3.new(size, size, size),
		Color = if pet then Color3.fromHex(pet.Color) else Color3.new(1, 1, 1),
		CFrame = CFrame.new(at + Vector3.new(0, size / 2, 0)),
	})
	body.Parent = model
	model.PrimaryPart = body
	model.Parent = effects
	return model
end

local function snowPuff(at: Vector3, count: number, radius: number)
	for i = 1, count do
		local a = i / count * 2 * math.pi
		local puff =
			brick({ Size = Vector3.new(1.2, 1.2, 1.2), Color = SNOW, CFrame = CFrame.new(at + Vector3.new(0, 0.6, 0)) })
		puff.Parent = effects
		TweenService:Create(puff, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(at + Vector3.new(math.cos(a) * radius, 2.5, math.sin(a) * radius)),
			Transparency = 1,
		}):Play()
		task.delay(0.7, function()
			puff:Destroy()
		end)
	end
end

-- Reveal: a black fade to the gift box, it shakes, light leaks, the lid pops, the pet rises
-- out, then the HUD name letters (Controllers/Throw/_GiftReveal; a tap skips to the end state); then tap to continue,
-- or it closes by itself after RevealAutoClose.
local function showReveal(result: { [string]: any })
	landing.Pending = nil
	local token = throwToken
	GiftReveal.Play({
		Result = result,
		Parent = effects,
		Treat = groundTreat,
		Track = function(item: Instance)
			table.insert(revealParts, item)
		end,
		Alive = function()
			return token == throwToken
		end,
		Camera = driveCamera,
		MakePet = makePet,
	})
	if token ~= throwToken then
		return
	end
	task.delay(CUT.RevealAutoClose, function()
		if token == throwToken and Store.Get().Phase == "Reveal" then
			finish()
		end
	end)
end

local function onLaunched(result: { [string]: any })
	if typeof(result) ~= "table" or typeof(result.From) ~= "Vector3" or typeof(result.To) ~= "Vector3" then
		return
	end
	local own = result.UserId == player.UserId
	local token = throwToken
	local from: Vector3, to: Vector3 = result.From, result.To
	local seconds: number = result.Seconds
	local apex: number = result.Apex
	local forward = flat(to - from)
	local startAt = os.clock()
	local boost = SkyBoost.Read(result.Boost)
	local super = result.Super == true

	if own then
		startAt = math.max(os.clock(), Store.Get().SpinEnd or 0)
		landing.Landed, landing.Ready, landing.Pending = false, false, nil
		-- The flight HUD starts when the treat leaves the hand (end of the swing), not when the server answers.
		Store.Set({
			Launch = result,
			FlakeHits = 0,
			FlakeHit = false,
			FlightStart = startAt,
			SuperAt = if super then os.clock() else 0,
		})
		if super then
			-- the server confirmed SUPER PERFECT (its validated meter value): sting + sparkle now, while the arm swings
			Juice.Sound(ThrowConfig.Super.Sound)
			Juice.Sound(ThrowConfig.Super.StarSound)
		end
		task.delay(math.max(0, startAt - os.clock()), function()
			if token == throwToken and Store.Get().Phase == "Spin" then
				Store.Set({ Phase = "Flying" })
			end
		end)
		task.delay(startAt - os.clock() + ThrowPayload.RevealDeadline(seconds), function()
			local phase = Store.Get().Phase
			if token == throwToken and (phase == "Flying" or phase == "Landed") then
				finish()
			end
		end)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Flight_" .. tostring(result.UserId)
	folder.Parent = effects
	local treat = Treats.ById[result.TreatId]
	local ball = brick({
		Name = "Treat",
		Size = Vector3.new(2.4, 2.4, 2.4),
		Color = if treat then Color3.fromHex(treat.Color) else Color3.new(1, 1, 1),
		CFrame = CFrame.new(from),
		Transparency = 1,
	})
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.new(0, 0, 0)
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = ball
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.9, 0), Vector3.new(0, -0.9, 0)
	a0.Parent, a1.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.35
	trail.LightEmission = 0.6
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = ball
	-- SUPER PERFECT: a long, wide golden trail (+ sparkles unless ReducedMotion) for everyone who sees the flight
	local SUPER = ThrowConfig.Super
	local trailColor = ColorSequence.new(Color3.new(1, 1, 1))
	if super then
		local half = SUPER.Trail.Width / 2
		a0.Position, a1.Position = Vector3.new(0, half, 0), Vector3.new(0, -half, 0)
		local stops = {}
		for i, hex in SUPER.Trail.Colors do
			stops[i] = ColorSequenceKeypoint.new((i - 1) / math.max(1, #SUPER.Trail.Colors - 1), Color3.fromHex(hex))
		end
		trailColor = ColorSequence.new(stops)
		trail.Lifetime = SUPER.Trail.Lifetime
		trail.LightEmission = 1
		trail.Transparency = NumberSequence.new(0, 1)
		if not Juice.Reduced() then
			local sparkles = Instance.new("ParticleEmitter")
			sparkles.Rate = SUPER.Trail.Sparkles
			sparkles.Lifetime = NumberRange.new(0.4, 0.8)
			sparkles.Speed = NumberRange.new(1, 3)
			sparkles.SpreadAngle = Vector2.new(180, 180)
			sparkles.LightEmission = 1
			sparkles.Size = NumberSequence.new(0.6, 0)
			sparkles.Color = trailColor
			sparkles.Parent = ball
		end
	end
	trail.Color = trailColor
	local auroraTrail = ColorSequence.new(
		Color3.fromHex(SkyBoosters.Look.Trail.Colors[1]),
		Color3.fromHex(SkyBoosters.Look.Trail.Colors[#SkyBoosters.Look.Trail.Colors])
	)
	local auroraUntil = 0
	-- #79: the treat in flight (and at rest on the snow) is the food's own model
	FoodModels.Dress(ball, if treat then treat.Id else Treats.Default)
	ball.Parent = folder
	local steerRemote = Net.Event("ThrowSteer")
	local right: Vector3 = result.Right
	local limit: number = result.SteerLimit
	local offset, velocity, time, lastSent, bank = 0, 0, 0, 0, 0
	local lastInput = 0
	local readInput, stopInput, destroyInput
	local pickups = {}
	local assist
	for index, pickup in result.Pickups do
		pickup.Model = Flight.pickup(pickup.Kind, Flight.pose(pickup.Kind, pickup.Position, forward, 0), folder)
		pickups[index] = pickup
		if pickup.Assist then
			assist = pickup
		end
	end
	-- Sky booster rings the server put on this flight (Logic/SkyBoost; passed for sure, see _SkyRing)
	local rings = {}
	if own then
		debugFlight.Rings, debugFlight.Passed, debugFlight.Landed, debugFlight.Super = 0, 0, nil, super
	end
	if boost then
		for i, ring in boost.Rings do
			local sent = result.Boost.Rings[i]
			local along, height = ring.Along, ring.Height
			local at = if sent and typeof(sent.Position) == "Vector3"
				then sent.Position
				else from:Lerp(to, along / math.max(boost.Distance, 1e-6)) + Vector3.yAxis * height
			rings[i] = SkyRing.new({ S = ring.S, Position = at }, forward, folder)
		end
		if own then
			debugFlight.Rings = #rings
		end
	end
	local view: FlightView = {
		Id = result.FlightId,
		Offset = 0,
		Catch = function(index, caught, cash)
			local pickup = pickups[index]
			if not pickup or pickup.Done then
				return
			end
			pickup.Done = true
			local current = own and token == throwToken
			Flight.resolve(pickup.Model, pickup.Kind, caught, cash, current)
			if caught and pickup.Kind == "Flake" and current then
				Juice.Sound(JuiceConfig.ThrowSounds.Flake, JuiceConfig.ThrowSounds.FlakeGap) -- #80
				Store.Set({ FlakeHit = true, FlakeHits = (Store.Get().FlakeHits or 0) + 1 })
			end
		end,
	}
	flights[result.UserId] = view
	local following = false
	local connection: RBXScriptConnection
	local function cleanup()
		if flights[result.UserId] == view then
			flights[result.UserId] = nil
		end
		if destroyInput then
			destroyInput()
		end
		connection:Disconnect()
		folder:Destroy()
	end
	if own then
		stopOwnFlight = cleanup
	end
	connection = RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		if now < startAt then
			return
		end
		ball.Transparency = 0
		local elapsed = math.min(now - startAt, seconds)
		local s = elapsed / seconds
		if own then
			if not readInput then
				readInput, stopInput, destroyInput = Flight.controls(result.ThrowCount <= SteerConfig.Hint.Throws)
			end
			local input = readInput()
			if input ~= 0 then
				lastInput = elapsed
			end
			if assist and s <= assist.S then
				local left = assist.S * seconds - elapsed
				local need = Steer.LatestStart(offset, assist.Lateral, 0)
				if
					elapsed >= lastInput + SteerConfig.Assist.IdleSeconds
					or left <= need + SteerConfig.Assist.MarginSeconds
				then
					input = Steer.Seek(offset, velocity, assist.Lateral, limit)
				end
			end
			offset, velocity = Steer.Step(offset, velocity, input, elapsed - time, limit)
			local interval = 1 / SteerConfig.SampleHz
			if elapsed == seconds or (elapsed - lastSent >= interval and seconds - elapsed >= interval) then
				steerRemote:FireServer(view.Id, elapsed, offset)
				lastSent = elapsed
			end
		else
			local nextOffset = offset + (view.Offset - offset) * math.min(1, dt * SteerConfig.BankSmoothing)
			velocity = (nextOffset - offset) / math.max(dt, 1e-6)
			offset = nextOffset
		end
		time = elapsed
		local wantedBank = math.clamp(velocity / SteerConfig.MaxSpeed, -1, 1)
		bank += (wantedBank - bank) * math.min(1, dt * SteerConfig.BankSmoothing)
		local along, height = SkyBoost.Point(s, 1, apex, boost) -- no boost: along = s (the straight arc as before)
		local share = if boost then along / math.max(boost.Distance, 1e-6) else along
		local position = from:Lerp(to, share) + Vector3.yAxis * height + right * offset
		for _, ring in rings do
			if not ring.Passed then
				if s >= ring.S then
					ring:Update(ring.S * seconds, seconds, offset) -- centred on the treat as it flies through
					ring:Pass(own and token == throwToken)
					if own then
						debugFlight.Passed += 1
					end
					if own and token == throwToken and not Juice.Reduced() then
						Store.Set({ SpeedUntil = now + SkyBoosters.Look.SpeedLinesSeconds })
					end
					auroraUntil = now + SkyBoosters.Look.Trail.Seconds
				else
					ring:Update(elapsed, seconds, offset)
				end
			end
		end
		trail.Color = if now < auroraUntil then auroraTrail else trailColor
		ball.CFrame = CFrame.new(position)
			* CFrame.Angles(s * 20, s * 13, -bank * math.rad(SteerConfig.TreatBankDegrees))
		for _, pickup in pickups do
			if not pickup.Done then
				pickup.Model:PivotTo(Flight.pose(pickup.Kind, pickup.Position, forward, elapsed))
			end
		end
		if own and token == throwToken and not following then
			following = true
			driveCamera(function()
				local p = ball.Position - right * offset * (1 - SteerConfig.CameraFollow)
				return CFrame.lookAt(p - forward * CUT.FollowBack + Vector3.yAxis * CUT.FollowUp, p + forward * 10)
					* CFrame.Angles(0, 0, -bank * math.rad(SteerConfig.CameraRollDegrees))
			end, true)
		end
		if s >= 1 then
			connection:Disconnect()
			if stopInput then
				stopInput()
			end
			local landedAt = if own and landing.Pending then landing.Pending.To else to + right * offset
			if own then
				debugFlight.Landed = position -- the treat's own last point (s = 1) on Logic/SkyBoost.Point
			end
			if own and token == throwToken then
				-- The treat rests on the snow where it landed until the reveal ends.
				trail.Enabled = false
				ball.Size = Vector3.new(1.6, 1.6, 1.6)
				ball.CFrame = CFrame.new(landedAt + Vector3.yAxis * 0.8)
				ball.Parent = effects
				groundTreat = ball
				task.delay(SteerConfig.LandGraceSeconds + SteerConfig.Popup.Seconds, cleanup)
				landing.Landed = true
				Store.Set({ Phase = "Landed" })
				-- bounce, thud, snow burst, sparkles and a shockwave ring, bigger for better treats
				local landFx = GiftReveal.Land(ball, landedAt, treat and treat.Grade, ball.Color, effects)
				snowPuff(landedAt, landFx.Puffs, landFx.PuffRadius)
				local focus = landedAt + Vector3.yAxis * 2
				driveCamera(function(t)
					return CFrame.lookAt(focus - forward * (16 - t * 2) + Vector3.yAxis * 6, focus + forward * 6)
				end)
				task.delay(CUT.LandPause, function()
					if token ~= throwToken then
						return
					end
					landing.Ready = true
					if landing.Pending then
						task.spawn(showReveal, landing.Pending)
					end
				end)
			else
				ball:Destroy()
				task.delay(SteerConfig.LandGraceSeconds + SteerConfig.Popup.Seconds, cleanup)
			end
		end
	end)
end

local function onRevealed(result: { [string]: any })
	if typeof(result) ~= "table" or typeof(result.To) ~= "Vector3" or type(result.PetId) ~= "string" then
		return
	end
	if result.UserId ~= player.UserId then
		local pet = makePet(result.PetId, result.Mutation, result.To)
		task.delay(ThrowConfig.RevealPetSeconds, function()
			pet:Destroy()
		end)
		return
	end
	if dropNextReveal then
		dropNextReveal = false
		return
	end
	if groundTreat then
		groundTreat.CFrame = CFrame.new(result.To + Vector3.yAxis * 0.8)
	end
	if landing.Landed and landing.Ready then
		task.spawn(showReveal, result)
	else
		landing.Pending = result
	end
end

local function begin()
	if Store.Get().Phase ~= "Idle" then
		return
	end
	armed = false
	Store.Set({ Phase = "Starting" })
	debugFlight.Rings, debugFlight.Passed, debugFlight.Landed, debugFlight.Super = 0, 0, nil, false
	lockMovement()
	-- Black fade, then the avatar is placed on the centre of the line facing down the lane.
	fade(1, CUT.FadeSeconds)
	task.wait(CUT.FadeSeconds + 0.02)
	local line = throwLine()
	local humanoid, root = humanoidAndRoot()
	if line and root then
		local look = flat(line.CFrame.LookVector)
		-- own spot on the line (Logic/ThrowSlots: by plot index), so simultaneous throwers never stack
		local right = line.CFrame.RightVector
		local lateral = ThrowSlots.Lateral(
			player:GetAttribute("PlotIndex"),
			(root.Position - line.Position):Dot(right),
			line.Size.X / 2
		)
		local spot = line.Position + right * lateral
		local center = Vector3.new(spot.X, root.Position.Y, spot.Z)
		center = standOn(root, humanoid, center) or center
		root.CFrame = CFrame.lookAt(center, center + look)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	task.wait(0.2) -- the server sees the new position before it checks the line
	local ok, response = pcall(function()
		return Net.Function("ThrowStart"):InvokeServer()
	end)
	if not ok or type(response) ~= "table" or not response.Ok then
		unlockMovement()
		fade(0, 0.25)
		Store.Set({ Phase = "Idle" })
		if type(response) == "table" and (response.Reason == "NotAtLine" or response.Reason == "Cooldown") then
			armed = true
		end
		return
	end
	throwToken += 1
	enterCutscene()
	meterShot()
	holdTreat()
	Store.Set({ Phase = "Meter", OpenedAt = os.clock(), Stopped = false, FlakeHits = 0, FlakeHit = false, HoldAt = 0 })
	Juice.Sound(JuiceConfig.ThrowSounds.Charge) -- the power meter opens
	fade(0, 0.35)
end

local function release(): number?
	local state = Store.Get()
	if state.Phase ~= "Meter" then
		return nil
	end
	local elapsed = os.clock() - state.OpenedAt
	if elapsed < ThrowConfig.Accept.MinHoldSeconds then
		return nil
	end
	local position = Meter.At(elapsed)
	local releaseIn = playThrow()
	local spinEnd = os.clock() + releaseIn
	Store.Set({ Phase = "Spin", Stopped = position, SpinEnd = spinEnd, SpeedUntil = spinEnd + 0.35 })
	Net.Event("ThrowRelease"):FireServer(position)
	local token = throwToken
	task.delay(ThrowConfig.Accept.MaxLatencySeconds + 4, function()
		if token == throwToken and Store.Get().Phase == "Spin" then
			finish()
		end
	end)
	return position
end

-- Spin input: the press. The server opened the throw when the cutscene began (same ThrowStart as the meter), so the
-- spark already runs on that clock; holding only shows it and spins the treat. `input` (mouse / touch) is matched
-- on its end; keys and gamepad buttons end through the ContextAction binding.
local function spinCancel()
	stopSpin()
	if Store.Get().HoldAt > 0 then
		Store.Set({ HoldAt = 0 })
	end
end

local spinRelease: () -> ()

local function spinHold(input: InputObject?)
	local state = Store.Get()
	if not SPIN_INPUT or state.Phase ~= "Meter" or state.HoldAt > 0 then
		return
	end
	stopSpin()
	local heldAt = os.clock()
	Store.Set({ HoldAt = heldAt })
	if handTreat then
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.5, 0), Vector3.new(0, -0.5, 0)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Lifetime = SPIN.Orbit.TrailLifetime
		trail.LightEmission = 0.8
		trail.Color = ColorSequence.new(Color3.fromHex(SPIN.Ring.Cold), Color3.fromHex(SPIN.Ring.Hot))
		trail.Transparency = NumberSequence.new(0.1, 1)
		trail.FaceCamera = true
		a0.Parent, a1.Parent, trail.Parent = handTreat, handTreat, handTreat
		spinTrail = { a0, a1, trail }
	end
	local firstLap = SpinRing.Laps(heldAt - state.OpenedAt)
	local lastLap = -1
	table.insert(
		spinConnections,
		RunService.Heartbeat:Connect(function()
			local st = Store.Get()
			if st.Phase ~= "Meter" or st.HoldAt ~= heldAt then
				spinCancel()
				return
			end
			local lap = SpinRing.Laps(os.clock() - st.OpenedAt) - firstLap
			if lap ~= lastLap then
				lastLap = lap
				soundController:PlaySFXCopy(SPIN.Sounds.Whoosh, SpinRing.Pitch(lap), SPIN.Sounds.Volume)
			end
		end)
	)
	if input then
		local kind = input.UserInputType
		table.insert(
			spinConnections,
			UserInputService.InputEnded:Connect(function(ended)
				if ended == input or (kind ~= Enum.UserInputType.Touch and ended.UserInputType == kind) then
					spinRelease()
				end
			end)
		)
	end
end

-- Spin input: the release. A short tap stops the spin without a throw; otherwise the usual release() sends the
-- Meter.At value of this moment (the spark's place on the ring).
spinRelease = function()
	local state = Store.Get()
	if state.HoldAt <= 0 then
		return
	end
	local held = os.clock() - state.HoldAt
	if state.Phase ~= "Meter" or not SpinRing.IsThrow(held) then
		spinCancel()
		return
	end
	stopSpin()
	local position = release()
	Store.Set({ HoldAt = 0 })
	if position and Meter.Band(position).Id == "Perfect" and SPIN.Sounds.Perfect ~= "" then
		Juice.Sound(SPIN.Sounds.Perfect)
	end
end

local function closeReveal()
	local state = Store.Get()
	if state.Phase == "Reveal" and os.clock() - (state.RevealAt or 0) >= CUT.RevealMinSeconds then
		finish()
	end
end

local ENTER_MARGIN = 3
local ENTER_DELAY = 0.3

local function watchLine()
	local nextCheck = 0
	local enteredAt = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.2
		refreshHidden()
		local line = throwLine()
		local _, root = humanoidAndRoot()
		local can = false
		if line and root then
			local delta = root.Position - line.Position
			local along = delta:Dot(line.CFrame.LookVector)
			local lateral = delta:Dot(line.CFrame.RightVector)
			can = math.abs(along) <= ThrowConfig.Start.MaxAlongStuds - ENTER_MARGIN
				and math.abs(lateral) <= line.Size.X / 2 - ThrowConfig.Start.LaneMargin
		end
		if can ~= Store.Get().CanThrow then
			Store.Set({ CanThrow = can })
			enteredAt = now
		end
		if not can then
			armed = true
		elseif armed and Store.Get().Phase == "Idle" and now - enteredAt >= ENTER_DELAY then
			task.spawn(begin)
		end
	end)
end

local function debugHook()
	if not RunService:IsStudio() then
		return
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "ThrowDebug"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: string)
		if command == "begin" then
			begin()
		elseif command == "release" then
			release()
		elseif command == "perfect" then
			local deadline = os.clock() + 5
			while Store.Get().Phase == "Meter" and os.clock() < deadline do
				if Meter.At(os.clock() - Store.Get().OpenedAt) >= 0.96 then
					break
				end
				task.wait()
			end
			release()
		elseif command == "super" then
			-- release inside the SUPER band (Config/Throw.Super.From) on the client's meter clock
			local deadline = os.clock() + 6
			while Store.Get().Phase == "Meter" and os.clock() < deadline do
				if Meter.At(os.clock() - Store.Get().OpenedAt) >= ThrowConfig.Super.From then
					break
				end
				RunService.Heartbeat:Wait()
			end
			release()
		elseif command == "close" then
			if Store.Get().Phase == "Reveal" then
				finish()
			end
		elseif command == "dropReveal" then
			dropNextReveal = true
		elseif command == "spinHold" then
			spinHold(nil)
		elseif command == "spinRelease" then
			spinRelease()
		end
		local state = Store.Get()
		return {
			Phase = state.Phase,
			CanThrow = state.CanThrow,
			Stopped = state.Stopped,
			FlakeHit = state.FlakeHit,
			Super = debugFlight.Super,
			Rings = debugFlight.Rings,
			RingsPassed = debugFlight.Passed,
			Landed = debugFlight.Landed,
			Reveal = state.Reveal and state.Reveal.To,
		}
	end
	bindable.Parent = player
end

function ThrowController:Start()
	effects.Parent = workspace
	Store.Actions.Begin = function()
		task.spawn(begin)
	end
	Store.Actions.Release = release
	Store.Actions.CloseReveal = closeReveal
	Store.Actions.SpinHold = spinHold
	Store.Actions.SpinRelease = spinRelease
	ContextActionService:BindAction(SPACE_ACTION, function(_, inputState)
		local phase = Store.Get().Phase
		if SPIN_INPUT and phase == "Meter" then
			-- Spin input: Space / ButtonA / R2 down = spin, up = throw
			if inputState == Enum.UserInputState.Begin then
				spinHold(nil)
			elseif inputState == Enum.UserInputState.End then
				spinRelease()
			elseif inputState == Enum.UserInputState.Cancel then
				spinCancel()
			end
			return Enum.ContextActionResult.Sink
		end
		if inputState ~= Enum.UserInputState.Begin or (phase ~= "Meter" and phase ~= "Reveal") then
			return Enum.ContextActionResult.Pass
		end
		if phase == "Meter" then
			release()
		else
			closeReveal()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Space, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonA)
	Net.Event("ThrowPickup").OnClientEvent:Connect(function(userId, id, index, caught, cash)
		local view = flights[userId]
		if view and view.Id == id then
			view.Catch(index, caught, cash)
		end
	end)
	Net.Event("ThrowPath").OnClientEvent:Connect(function(userId, id, offset)
		local view = flights[userId]
		if view and view.Id == id then
			view.Offset = offset
		end
	end)
	Net.Event("ThrowLaunched").OnClientEvent:Connect(onLaunched)
	Net.Event("ThrowRevealed").OnClientEvent:Connect(onRevealed)
	Net.Event("ThrowCancelled").OnClientEvent:Connect(function()
		finish()
	end)
	player.CharacterAdded:Connect(function()
		saved = nil
		finish()
	end)
	watchLine()
	debugHook()
end

return ThrowController
