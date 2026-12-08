--!strict
-- First-time tutorial: the guide beam ("no arrows; a beam from the character that shows where to
-- go"). While the current step (player attribute TutorialStep, set by the server) names a world place
-- (Config/Tutorial step `World`), this client draws, only for itself (Config/Tutorial.World):
-- a Beam from an Attachment on its HumanoidRootPart (about the waist) to an Attachment just
-- above the target, FaceCamera, bright gold over a wider dark under-beam; bright dashes (animated Transparency) run
-- toward the target (an uploaded texture scrolls instead); it follows the player, goes within HideWithin studs,
-- a subtle pulsing ground ring at the target and a Highlight on the target model.
-- Targets by the Map contract / Config names: "ThrowLine" = Map.ThrowOrigin, "Plot" = Map.Plots.Plot<PlotIndex>.Base,
-- "Station" = the own plot's Station[Dumbbells.TrainPad.Anchor], "FoodStall" = Config/Treats.Stall zone pad. Missing
-- target = nothing drawn. Look only: no remotes, no input.
-- Bounded: ONE set of instances per step (folder workspace.TutorialGuide + the start Attachment), made when the step
-- (or its target) appears and destroyed on the next step, the end or a skip; during the throw cutscene and while
-- training it is only switched off. One poll every World.PollSeconds; RenderStepped only while a guide exists.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Tutorial)
local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local Logic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Hud = require(ReplicatedStorage.Shared.Source.Features.App.Common.Hud)

local TutorialGuide = { Priority = 120 }

local player = Players.LocalPlayer
local WORLD = Config.World
local COLOR = Color3.fromHex(WORLD.Color)

local function ownPlot(): Instance?
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local index = player:GetAttribute("PlotIndex")
	return plots and index and plots:FindFirstChild(`Plot{index}`)
end

-- The target part (where the beam ends and the ring lies) and the model to highlight, for a step's World name.
local function target(name: string): (BasePart?, Instance?)
	local map = workspace:FindFirstChild("Map")
	local part: Instance? = nil
	local model: Instance? = nil
	if name == "ThrowLine" then
		part = map and map:FindFirstChild("ThrowOrigin")
	elseif name == "Plot" then
		local plot = ownPlot()
		part = plot and plot:FindFirstChild("Base")
	elseif name == "Station" then
		local plot = ownPlot()
		model = plot and plot:FindFirstChild("Station")
		part = model and model:FindFirstChild(Dumbbells.TrainPad.Anchor)
	elseif name == "FoodStall" then
		local folder = workspace:FindFirstChild(Treats.Stall.Folder)
		model = folder and folder:FindFirstChild(Treats.Stall.Model)
		part = model and model:FindFirstChild(Treats.Stall.Zone)
	end
	return if part and part:IsA("BasePart") then part else nil, model
end

local function hidden(): boolean
	return Hud.ThrowPhase() ~= "Idle"
		or player:GetAttribute("Throwing") == true
		or player:GetAttribute("Training") == true
end

type Guide = { Folder: Folder, Start: Attachment, Update: (number, boolean) -> () }

-- Builds the beam, ring and highlight for one target; Update(t, off) animates them and follows the player.
local function build(part: BasePart, model: Instance?): Guide
	local folder = Instance.new("Folder")
	folder.Name = "TutorialGuide"
	folder.Archivable = false

	local top = part.Position.Y + part.Size.Y / 2
	local ground = Vector3.new(part.Position.X, top, part.Position.Z)

	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(ground + Vector3.yAxis * WORLD.EndHeight)
	anchor.Parent = folder
	local finish = Instance.new("Attachment")
	finish.Name = "BeamEnd"
	finish.Parent = anchor

	local start = Instance.new("Attachment")
	start.Name = "TutorialBeamStart"
	start.Position = Vector3.yAxis * WORLD.StartHeight

	local textured = WORLD.Texture ~= ""
	local function newBeam(name: string, color: Color3, width: number, light: number, transparency: number, z: number)
		local b = Instance.new("Beam")
		b.Name = name
		b.Attachment0 = start -- the player
		b.Attachment1 = finish -- the target: texture scroll and dashes run from 0 to 1, toward the target
		b.Color = ColorSequence.new(color)
		b.LightEmission = light
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(transparency)
		b.FaceCamera = true
		b.Width0 = width
		b.Width1 = width
		b.Segments = 10
		b.ZOffset = z
		b.Enabled = false
		b.Parent = anchor
		return b
	end
	-- a wider dark under-beam first, so the bright beam reads on white snow (Studio pass 2026-11-27)
	local under = newBeam(
		"UnderBeam",
		Color3.fromHex(WORLD.Under.Color),
		WORLD.Under.Width,
		WORLD.Under.LightEmission,
		WORLD.Under.Transparency,
		0
	)
	local beam = newBeam("Beam", COLOR, WORLD.Width, WORLD.LightEmission, WORLD.Transparency, 0.2)
	if textured then
		beam.Texture = WORLD.Texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = WORLD.TextureLength
		beam.TextureSpeed = WORLD.TextureSpeed
	end
	local dashAt = 0 -- os.clock of the last Transparency update (bounded to Dashes.Hz)

	local ring = Instance.new("Part")
	ring.Name = "Ring"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = COLOR
	ring.Transparency = WORLD.RingTransparency
	ring.Parent = folder
	local ringCFrame = CFrame.new(ground + Vector3.yAxis * 0.08) * CFrame.Angles(0, 0, math.rad(90))

	local highlight: Highlight? = nil
	if WORLD.Highlight and model then
		local h = Instance.new("Highlight")
		h.Name = "TutorialHighlight"
		h.FillColor = COLOR
		h.FillTransparency = 0.85
		h.OutlineColor = COLOR
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Adornee = model
		h.Parent = folder
		highlight = h
	end

	folder.Parent = workspace

	local function update(t: number, off: boolean)
		local wave = if Juice.Reduced() then 0 else math.abs(math.sin(t / WORLD.Period * math.pi))
		local side = WORLD.RingStuds * (1 + wave * WORLD.RingPulse)
		ring.Size = Vector3.new(0.12, side, side)
		ring.CFrame = ringCFrame
		ring.Transparency = if off then 1 else WORLD.RingTransparency
		if highlight then
			highlight.Enabled = not off
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if off or not root or not root:IsA("BasePart") then
			beam.Enabled, under.Enabled = false, false
			return
		end
		if start.Parent ~= root then
			start.Parent = root -- follows the player; a respawn gets a new root
		end
		local flat = Vector3.new(root.Position.X - ground.X, 0, root.Position.Z - ground.Z)
		local on = flat.Magnitude > WORLD.HideWithin
		beam.Enabled, under.Enabled = on, on
		-- no texture: bright dashes run toward the target (Logic/Tutorial.Dashes), only while on, at most Dashes.Hz
		local now = os.clock()
		if on and not textured and not Juice.Reduced() and now - dashAt >= 1 / WORLD.Dashes.Hz then
			dashAt = now
			local length = (finish.WorldPosition - start.WorldPosition).Magnitude
			local keypoints = {}
			for _, p in Logic.Dashes(length, t, WORLD.Dashes) do
				table.insert(keypoints, NumberSequenceKeypoint.new(p[1], p[2]))
			end
			beam.Transparency = NumberSequence.new(keypoints)
		end
	end
	update(0, hidden())
	return { Folder = folder, Start = start, Update = update }
end

function TutorialGuide:Start()
	local guide: Guide? = nil
	local key = ""
	local started = os.clock()
	local render: RBXScriptConnection? = nil

	local function clear()
		if render then
			render:Disconnect()
			render = nil
		end
		if guide then
			guide.Start:Destroy()
			guide.Folder:Destroy()
			guide = nil
		end
		key = ""
	end

	task.spawn(function()
		while true do
			local ok, err = pcall(function()
				local stepId = player:GetAttribute("TutorialStep")
				local index = if type(stepId) == "string" then Logic.Index(stepId) else nil
				local step = if index then Config.Steps[index] else nil
				local world = step and step.World
				local part, model = nil, nil
				if world then
					part, model = target(world)
				end
				local nextKey = if part then `{stepId}|{part:GetFullName()}` else ""
				if nextKey ~= key then
					clear()
					if part then
						guide = build(part, model)
						key = nextKey
						started = os.clock()
						render = RunService.RenderStepped:Connect(function()
							if guide then
								guide.Update(os.clock() - started, hidden())
							end
						end)
					end
				end
			end)
			if not ok then
				warn(`[TutorialGuide] {err}`)
				clear()
			end
			task.wait(WORLD.PollSeconds)
		end
	end)
end

return TutorialGuide
