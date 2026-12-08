--!strict
-- The dumbbell lift (#50, #73), for every training character this client can see: ONE shared procedural BICEPS CURL
-- of both arms for every tier. The shoulder holds the upper arm almost still and the elbow bends,
-- so the fist rises from beside the hip to in front of the shoulder (angles: Logic/Dumbbells.CurlFlex / CurlYaw,
-- Config/Dumbbells.Lift.Curl). The joints are turned directly through their Transform, written on every
-- PreSimulation step: the Animator has already posed the character for the frame, so the write wins and nothing has
-- to be restored when training ends (learned 2026-11-24: this works for the AnimationConstraint joints of today's
-- avatars and for Motor6D; a write on RenderStepped is overwritten). No animation asset or upload is needed and it
-- works in the live game. A wide dumbbell only turns the arms further out, so its upper end clears the head.
-- one curl per rep interval (Logic/Dumbbells.RepInterval of the trainer's published DumbbellTier, x2 while the
-- player attribute TrainBoost is true), looping for as long as the server says Training;
-- every server rep (player attribute TrainReps changes) pulls the loop to the top of the curl, so the "+N" of the
-- rep and the highest point of the dumbbells land together.
-- A real loop: Config/Dumbbells.Lift.AnimationId. The training player's own client then plays that track (it
-- replicates to the others) and the procedural curl is skipped everywhere.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Logic = require(ReplicatedStorage.Shared.Logic.Dumbbells)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local DumbbellLift = { Priority = 83 }

type Arm = {
	Shoulder: any, -- AnimationConstraint or Motor6D: both have Transform
	Elbow: any,
	Sign: number, -- +1 = the arm on the torso's +X side
	ArmX: number, -- the arm's line from the middle of the body, studs
	Upper: number, -- shoulder -> elbow
	Fore: number, -- elbow -> fist
}

type Lifter = {
	Phase: number, -- 0..1 of the current rep interval
	Track: AnimationTrack?,
	Connections: { RBXScriptConnection },
	Character: Model?, -- the character the rig below was built for
	Rig: { Instance }, -- the spark emitters, destroyed on stop
	Arms: { Arm },
	Sparks: { ParticleEmitter }, -- one per hand: a few sparks at the top of every lift (#51)
	Colour: Color3, -- the tier's colour the rig was built with
	Tier: any, -- the DumbbellTier attribute value Colour belongs to
	Aura: BasePart?, -- gold ring on the ground while the x2 boost runs (#68)
}

local IS_STUDIO = RunService:IsStudio()
local SIDES = { "Right", "Left" }
local RIG_NAME = "DumbbellLift"
local BELL_NAMES = { "TrainDumbbellRight", "TrainDumbbellLeft" }
local BOOST_COLOUR = Color3.fromHex(Config.Boost.EffectColor)
local AURA_STUDS = Config.Boost.RingStuds -- diameter of the boost ring on the ground
local WHITE = Color3.new(1, 1, 1)

-- The tier colour made vivid enough to read on white snow.
local function vivid(colour: Color3): Color3
	local hue, saturation, value = colour:ToHSV()
	return Color3.fromHSV(
		hue,
		math.max(saturation, Config.Effect.MinSaturation),
		math.min(value, Config.Effect.MaxValue)
	)
end

local function flatRing(name: string, colour: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Material = Enum.Material.Neon
	part.Color = colour
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function feetOf(root: BasePart): number
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	return root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
end

-- One ring on the ground that grows out from the trainer's feet and fades: every rep is seen on the floor too
-- (judge round 2: the sparks alone could not be seen). One part per rep, gone after Pulse.Seconds.
local function pulse(character: Model?, colour: Color3)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera then
		return
	end
	if (camera.CFrame.Position - root.Position).Magnitude > Config.Lift.AnimateWithinStuds then
		return
	end
	local settings = Config.Effect.Pulse
	local part = flatRing(RIG_NAME .. "Pulse", colour)
	part.Transparency = settings.Transparency
	part.Size = Vector3.new(settings.Thickness, settings.From, settings.From)
	part.CFrame = CFrame.new(root.Position.X, feetOf(root) + Config.Effect.FloorLift, root.Position.Z)
		* CFrame.Angles(0, 0, math.rad(90))
	part.Parent = workspace
	local tween =
		TweenService:Create(part, TweenInfo.new(settings.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(settings.Thickness, settings.To, settings.To),
			Transparency = 1,
		})
	tween:Play()
	Debris:AddItem(part, settings.Seconds + 0.1)
end

local lifters: { [Player]: Lifter } = {}

local function interval(player: Player): number
	return Logic.RepInterval(player:GetAttribute("DumbbellTier"), player:GetAttribute("TrainBoost") == true)
end

local function stopTrack(lifter: Lifter)
	if lifter.Track then
		lifter.Track:Stop(0.15)
		lifter.Track:Destroy()
		lifter.Track = nil
	end
end

local function clearAura(lifter: Lifter)
	if lifter.Aura then
		lifter.Aura:Destroy()
		lifter.Aura = nil
	end
end

local function clearRig(lifter: Lifter)
	clearAura(lifter)
	for _, instance in lifter.Rig do
		instance:Destroy()
	end
	table.clear(lifter.Rig)
	table.clear(lifter.Arms)
	table.clear(lifter.Sparks)
	lifter.Character = nil
end

-- The uploaded loop, on the training player's own client only (Animator replication shows it to everyone).
local function playTrack(player: Player, lifter: Lifter)
	if Config.Lift.AnimationId == "" or player ~= Players.LocalPlayer or lifter.Track then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = Config.Lift.AnimationId
	local ok, track = pcall(animator.LoadAnimation, animator, animation)
	animation:Destroy()
	if ok and track then
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.15)
		lifter.Track = track
	end
end

local function begin(player: Player)
	if lifters[player] then
		return
	end
	local lifter: Lifter = {
		Phase = 0,
		Track = nil,
		Connections = {},
		Character = nil,
		Rig = {},
		Arms = {},
		Sparks = {},
		Colour = Color3.new(1, 1, 1),
		Tier = false,
		Aura = nil,
	}
	lifters[player] = lifter
	table.insert(
		lifter.Connections,
		player:GetAttributeChangedSignal("TrainReps"):Connect(function()
			lifter.Phase = Config.Lift.TopAt -- the rep lands at the top of the lift
			if player == Players.LocalPlayer then
				soundController:PlaySFX(Config.Sounds.Rep) -- own reps only (others would spam)
			end
			-- gold and more of them while the x2 boost runs: the boost is visible on the character itself
			local boosted = player:GetAttribute("TrainBoost") == true
			local colour = if boosted then BOOST_COLOUR else vivid(lifter.Colour):Lerp(WHITE, Config.Effect.SparkWhiten)
			for _, emitter in lifter.Sparks do
				emitter.Color = ColorSequence.new(colour)
				emitter:Emit(Config.Effect.Sparks * (if boosted then Config.Boost.SparkMultiplier else 1))
			end
			if #lifter.Sparks > 0 then -- only for characters this client animates
				pulse(player.Character, colour)
			end
		end)
	)
	playTrack(player, lifter)
end

local function finish(player: Player)
	local lifter = lifters[player]
	if not lifter then
		return
	end
	lifters[player] = nil
	for _, connection in lifter.Connections do
		connection:Disconnect()
	end
	stopTrack(lifter)
	clearRig(lifter)
end

-- A small burst emitter on the hand (Rate 0: it only fires on a rep), in the tier's colour.
local function sparks(hand: BasePart, colour: Color3): ParticleEmitter
	local effect = Config.Effect
	local holder = Instance.new("Attachment")
	holder.Name = RIG_NAME .. "Sparks"
	holder.Parent = hand
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Sparks"
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(effect.SparkSeconds * 0.6, effect.SparkSeconds)
	emitter.Speed = NumberRange.new(effect.SparkSpeed * 0.6, effect.SparkSpeed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, effect.SparkSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(vivid(colour):Lerp(WHITE, effect.SparkWhiten))
	emitter.LightEmission = effect.SparkGlow
	emitter.LightInfluence = 0
	emitter.Parent = holder
	return emitter
end

-- A joint of the character by name: an AnimationConstraint on today's avatars, a Motor6D on older rigs. Returns
-- it with where it sits in its two parts (the first part's space, the second part's space).
local function joint(part: Instance?, name: string): (any, Vector3, Vector3)
	local found = part and part:FindFirstChild(name)
	if found and found:IsA("AnimationConstraint") then
		local a0, a1 = found.Attachment0, found.Attachment1
		if a0 and a1 then
			return found, a0.Position, a1.Position
		end
	elseif found and found:IsA("Motor6D") then
		return found, found.C0.Position, found.C1.Position
	end
	return nil, Vector3.zero, Vector3.zero
end

-- The joints and bone lengths of both arms, and one spark emitter per hand.
local function buildRig(lifter: Lifter, character: Model, colour: Color3): boolean
	clearRig(lifter)
	for _, side in SIDES do
		local upper = character:FindFirstChild(side .. "UpperArm")
		local lower = character:FindFirstChild(side .. "LowerArm")
		local hand = character:FindFirstChild(side .. "Hand")
		local shoulder, shoulderInTorso, shoulderInArm = joint(upper, side .. "Shoulder")
		local elbow, elbowInUpper, elbowInLower = joint(lower, side .. "Elbow")
		local wrist, wristInLower, wristInHand = joint(hand, side .. "Wrist")
		if not (shoulder and elbow and wrist) or not hand or not hand:IsA("BasePart") then
			continue
		end
		local emitter = sparks(hand, colour)
		table.insert(lifter.Rig, emitter.Parent :: Instance)
		table.insert(lifter.Sparks, emitter)
		local armX = shoulderInTorso.X - shoulderInArm.X
		table.insert(lifter.Arms, {
			Shoulder = shoulder,
			Elbow = elbow,
			Sign = if armX >= 0 then 1 else -1,
			ArmX = math.abs(armX),
			Upper = math.abs(shoulderInArm.Y - elbowInUpper.Y),
			Fore = math.abs(elbowInLower.Y - wristInLower.Y) + math.abs(wristInHand.Y),
		})
	end
	lifter.Character = character
	return #lifter.Arms > 0
end

-- The dumbbell in the character's hand: half its width across the bar and half its length along it (the bar is the
-- model's X): what decides how far the arms are turned out. Server-made model (Services/Training/DumbbellHands);
-- 0, 0 until it has replicated.
local function bellSize(character: Model): (number, number)
	local radius, half = 0, 0
	for _, name in BELL_NAMES do
		local bell = character:FindFirstChild(name)
		if bell and bell:IsA("Model") then
			local size = bell:GetExtentsSize()
			radius = math.max(radius, size.Y / 2, size.Z / 2)
			half = math.max(half, size.X / 2)
		end
	end
	return radius, half
end

local function pose(lifter: Lifter, character: Model, colour: Color3, amount: number)
	if lifter.Character ~= character or #lifter.Arms == 0 then
		if not buildRig(lifter, character, colour) then
			return
		end
	end
	local curl = Config.Lift.Curl
	local radius, half = bellSize(character)
	local flex = CFrame.Angles(math.rad(Logic.CurlFlex(amount)), 0, 0)
	local tilt = CFrame.Angles(math.rad(curl.ShoulderTilt), 0, 0)
	for _, arm in lifter.Arms do
		local yaw = math.rad(Logic.CurlYaw(arm.ArmX, arm.Upper, arm.Fore, radius, half))
		-- lean the arm forward, then away from the body, then turn it out about the vertical
		arm.Shoulder.Transform = CFrame.Angles(0, -arm.Sign * yaw, 0)
			* CFrame.Angles(0, 0, arm.Sign * math.rad(curl.Abduct))
			* tilt
		arm.Elbow.Transform = flex
	end
end

-- A thin gold ring on the ground around the trainer while the boost runs, breathing with the lift.
local function aura(lifter: Lifter, root: BasePart, boosted: boolean)
	if not boosted then
		clearAura(lifter)
		return
	end
	local ring = lifter.Aura
	if not ring then
		local part = flatRing(RIG_NAME .. "Aura", BOOST_COLOUR)
		part.Parent = workspace
		lifter.Aura = part
		ring = part
	end
	local wave = 0.5 + 0.5 * math.sin(lifter.Phase * math.pi * 2)
	local size = AURA_STUDS * (0.9 + 0.1 * wave)
	local see = Config.Boost.RingTransparency
	ring.Size = Vector3.new(0.12, size, size)
	ring.Transparency = see.Min + (see.Max - see.Min) * wave
	ring.CFrame = CFrame.new(root.Position.X, feetOf(root) + Config.Effect.FloorLift - 0.05, root.Position.Z)
		* CFrame.Angles(0, 0, math.rad(90))
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	for player, lifter in lifters do
		local seconds = interval(player)
		lifter.Phase = (lifter.Phase + dt / seconds) % 1
		if lifter.Track then
			lifter.Track:AdjustSpeed(Config.Lift.AnimationSeconds / seconds)
			continue
		end
		if Config.Lift.AnimationId ~= "" then
			continue -- the trainer's own client plays the uploaded loop
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") or not camera then
			continue
		end
		if (camera.CFrame.Position - root.Position).Magnitude > Config.Lift.AnimateWithinStuds then
			clearRig(lifter) -- too far to see: no joint work for this character
			continue
		end
		local tier = player:GetAttribute("DumbbellTier")
		if lifter.Tier ~= tier then
			lifter.Tier = tier
			lifter.Colour = Color3.fromHex(Config.Get(tier).Color)
		end
		-- Studio scenarios and screenshots: player attribute DebugLiftPhase (0..1) holds the curl at that point
		local pinned = if IS_STUDIO then player:GetAttribute("DebugLiftPhase") else nil
		if type(pinned) == "number" then
			lifter.Phase = pinned % 1
		end
		pose(lifter, character, lifter.Colour, Logic.LiftAmount(lifter.Phase))
		aura(lifter, root, player:GetAttribute("TrainBoost") == true)
	end
end

local function watch(player: Player)
	local function update()
		if player:GetAttribute("Training") == true then
			begin(player)
		else
			finish(player)
		end
	end
	player:GetAttributeChangedSignal("Training"):Connect(update)
	update()
end

function DumbbellLift:Start()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(finish)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- after the Animator has posed the characters for this frame, before they are drawn
	RunService.PreSimulation:Connect(step)
end

return DumbbellLift
