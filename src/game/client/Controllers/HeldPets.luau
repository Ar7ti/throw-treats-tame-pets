--!strict
-- Pet in hands:
-- renders every player's server-published attribute HeldPet = "PetId|Mutation" as a client-side model at
-- Plot.HeldScale, carried in front of the character's chest. Idle animation only near the camera.
-- Arms (#9): with Plot.HoldAnimationId set (a clip the game's owner uploaded) the local character plays it and
-- it replicates; with it empty every client poses the arms of every holding player near the camera itself
-- (Plot.HoldPose on the shoulder / elbow joints, written on PreSimulation after the Animator: AGENTS "Avatar joints").
-- Overnight 01: with Plot.HoldClip set, that pose is the owner's KeyframeSequence Assets.Animations.<HoldClip>
-- (R15_PetHold), sampled by Shared/Animation/KeyframePlayer on every client for every holder near the camera.
-- Settings: "View Your Pets" / "View Other's Pets" OFF parks those held models in the client-only
-- ReplicatedStorage.HiddenHeldPets (not moved, not animated, no arm pose); nothing changes on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KeyframePlayer = require(ReplicatedStorage.Shared.Animation.KeyframePlayer)
local PetAnimator = require(ReplicatedStorage.Shared.Pets.PetAnimator)
local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local GameSettings = require(ReplicatedStorage.Shared.Features.Services.Settings.GameSettings)
local SettingsLogic = require(ReplicatedStorage.Shared.Logic.Settings)

type Held = { model: Model, root: BasePart, anim: PetAnimator.PetAnimator, depth: number, hidden: boolean }

local HeldPets = { Priority = 75 }

local held: { [Player]: Held } = {}
local watchers: { [Player]: RBXScriptConnection } = {}
local folder: Folder
local hiddenFolder: Folder

local HOLD_HEIGHT = 0.3 -- feet are above the HumanoidRootPart, on the forearms
local HOLD_GAP = 1.0
local localPlayer = Players.LocalPlayer
local holdTrack: AnimationTrack? = nil
local holdCharacter: Model? = nil
local animationGeneration = 0
local poseWeight: { [Player]: number } = {}
local clipTracks: { [Player]: KeyframePlayer.Track } = {}
local SIDES = { { "Right", 1 }, { "Left", -1 } }

local function shown(player: Player): boolean
	return SettingsLogic.PetsShown(GameSettings.Get(), player == localPlayer)
end

-- Only a published clip id: the old Studio fallback (AnimationClipProvider:RegisterAnimationClip of
-- Assets.Animations.R15_PetHold) works in Studio only, so live games got no hold pose at all.
local function holdAnimationId(): string?
	return if Plot.HoldAnimationId ~= "" then Plot.HoldAnimationId else nil
end

local function armJoint(character: Model, part: string, name: string): any
	local p = character:FindFirstChild(part)
	local j = p and p:FindFirstChild(name)
	if j and (j:IsA("AnimationConstraint") or j:IsA("Motor6D")) then
		return j
	end
	return nil
end

-- The procedural hold pose, blended over whatever the Animator wrote this frame (weight 0..1).
local function poseArms(character: Model, weight: number)
	local pose = Plot.HoldPose
	local r = math.rad
	for _, side in SIDES do
		local name, sign = side[1], side[2]
		local shoulder = armJoint(character, name .. "UpperArm", name .. "Shoulder")
		local elbow = armJoint(character, name .. "LowerArm", name .. "Elbow")
		if shoulder then
			local target = CFrame.Angles(0, sign * r(pose.ShoulderYaw), 0) * CFrame.Angles(r(pose.ShoulderPitch), 0, 0)
			shoulder.Transform = if weight >= 1 then target else shoulder.Transform:Lerp(target, weight)
		end
		if elbow then
			local target = CFrame.Angles(r(pose.ElbowPitch), 0, 0)
			elbow.Transform = if weight >= 1 then target else elbow.Transform:Lerp(target, weight)
		end
	end
end

local function stepPoses(dt: number)
	if holdAnimationId() then
		return -- the owner's clip poses the arms (and replicates)
	end
	local pose = Plot.HoldPose
	local rate = dt / math.max(pose.BlendSeconds, 1e-3)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local item = held[player]
		local wants = item ~= nil
			and not item.hidden
			and player:GetAttribute("Throwing") ~= true
			and player:GetAttribute("Training") ~= true
			and hrp ~= nil
			and hrp:IsA("BasePart")
			and Juice.NearCamera(hrp.Position, pose.WithinStuds)
		local weight = math.clamp((poseWeight[player] or 0) + (if wants then rate else -rate), 0, 1)
		poseWeight[player] = if weight > 0 then weight else nil
		if weight > 0 and character then
			-- the owner's clip (Assets.Animations.<Plot.HoldClip>) when it is there, else the HoldPose numbers
			local clip = clipTracks[player]
			if clip and clip.character ~= character then
				clip:Destroy()
				clip = nil
				clipTracks[player] = nil
			end
			if not clip and Plot.HoldClip ~= "" then
				clip = KeyframePlayer.ForCharacter(character, Plot.HoldClip)
				clipTracks[player] = clip
			end
			if clip then
				clip:Sample(if clip.Length > 0 then os.clock() % clip.Length else 0, weight)
			else
				poseArms(character, weight)
			end
		elseif clipTracks[player] then
			clipTracks[player]:Destroy()
			clipTracks[player] = nil
		end
	end
	for player, clip in clipTracks do
		if player.Parent == nil then
			clip:Destroy()
			clipTracks[player] = nil
		end
	end
end

local function stopHoldAnimation()
	animationGeneration += 1
	local track = holdTrack
	holdTrack = nil
	holdCharacter = nil
	if track then
		track:Stop(0.12)
		task.delay(0.12, function()
			track:Destroy()
		end)
	end
end

local function refreshHoldAnimation()
	local character = localPlayer.Character
	local value = localPlayer:GetAttribute("HeldPet")
	if not character or type(value) ~= "string" or value == "" then
		stopHoldAnimation()
		return
	end
	if holdCharacter == character then
		return
	end
	stopHoldAnimation()
	holdCharacter = character
	local generation = animationGeneration
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 5)
		local animator = humanoid and humanoid:WaitForChild("Animator", 5)
		local id = holdAnimationId()
		if generation ~= animationGeneration or not id or not animator or not animator:IsA("Animator") then
			return
		end
		local animation = Instance.new("Animation")
		animation.Name = "R15_PetHold"
		animation.AnimationId = id
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		animation:Destroy()
		if not ok or not track then
			return
		end
		if generation ~= animationGeneration then
			track:Destroy()
			return
		end
		track.Name = "R15_PetHold"
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		holdTrack = track
		track:Play(0.12)
	end)
end

local function clear(player: Player)
	local current = held[player]
	held[player] = nil
	if current then
		current.anim:Destroy()
		current.model:Destroy()
	end
end

local function refresh(player: Player, popIn: boolean?)
	clear(player)
	local value = player:GetAttribute("HeldPet")
	if type(value) ~= "string" or value == "" then
		return
	end
	local petId, mutation = string.match(value, "^([^|]+)|(.+)$")
	if not petId then
		return
	end
	local ok, model = pcall(PetModels.Create, petId, mutation, Plot.HeldScale)
	if not ok then
		warn(`[HeldPets] {value}: {model}`)
		return
	end
	local _, extents = model:GetBoundingBox()
	model.Name = `Held_{player.Name}`
	local hidden = not shown(player)
	model.Parent = if hidden then hiddenFolder else folder
	held[player] = {
		model = model,
		root = model.PrimaryPart :: BasePart,
		anim = PetAnimator.new(model),
		depth = extents.Z,
		hidden = hidden,
	}
	-- #80: the pet pops into the hands (look only); the animator above has already read the held scale.
	if popIn and not hidden then
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local near = hrp ~= nil and hrp:IsA("BasePart") and Juice.NearCamera(hrp.Position, JuiceConfig.Held.WithinStuds)
		if player == localPlayer or near then
			Juice.PopModel(model, JuiceConfig.Held.From)
		end
		if player == localPlayer then
			Juice.Sound(JuiceConfig.Held.Sound, JuiceConfig.Held.SoundGap)
		end
	end
end

local function watch(player: Player)
	watchers[player] = player:GetAttributeChangedSignal("HeldPet"):Connect(function()
		refresh(player, true)
	end)
	refresh(player)
end

function HeldPets:Start()
	folder = Instance.new("Folder")
	folder.Name = "HeldPets"
	folder.Parent = workspace
	hiddenFolder = Instance.new("Folder")
	hiddenFolder.Name = "HiddenHeldPets"
	hiddenFolder.Parent = ReplicatedStorage
	GameSettings.Subscribe(function()
		for player, item in held do
			local hidden = not shown(player)
			if hidden ~= item.hidden then
				item.hidden = hidden
				if hidden then
					item.anim:Rest()
				end
				item.model.Parent = if hidden then hiddenFolder else folder
			end
		end
	end)
	localPlayer:GetAttributeChangedSignal("HeldPet"):Connect(refreshHoldAnimation)
	localPlayer.CharacterAdded:Connect(refreshHoldAnimation)
	localPlayer.CharacterRemoving:Connect(stopHoldAnimation)
	refreshHoldAnimation()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		clear(player)
		poseWeight[player] = nil
		local conn = watchers[player]
		watchers[player] = nil
		if conn then
			conn:Disconnect()
		end
	end)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	RunService.PreSimulation:Connect(stepPoses)
	RunService.RenderStepped:Connect(function(dt)
		for player, item in held do
			if item.hidden then
				continue
			end
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			if not hrp or not hrp:IsA("BasePart") then
				item.root.CFrame = CFrame.new(0, -500, 0) -- parked out of sight while respawning
				continue
			end
			item.root.CFrame = hrp.CFrame * CFrame.new(0, HOLD_HEIGHT, -(item.depth / 2 + HOLD_GAP))
			if PetAnimator.InRange(item.model) then
				item.anim:Step(dt, false)
			else
				item.anim:Rest()
			end
		end
	end)
end

return HeldPets
