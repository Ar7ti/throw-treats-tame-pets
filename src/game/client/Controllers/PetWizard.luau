--!strict
-- Frosty the Pet Wizard, client side: finds workspace.<Model> (built by
-- tools/build/PetWizard.luau) and gives it
-- * a local "Talk" ProximityPrompt (E / gamepad / tap on its button) and a ClickDetector (tap or click on him):
-- both open the dialogue window (Shop/_State "Wizard"), only while the HUD can show it;
-- * a name tag ("Frosty" / "the Pet Wizard") and a speech bubble with a random Config line every EverySeconds
-- while the player is within Bubble.Within (hidden while one of his windows is open);
-- * an idle bob of the Frosty model (client only, within Bob.AnimateWithin of the camera, off under ReducedMotion);
-- * closing: his windows (dialogue, Fusion, PetLevels) close once the player is CloseStuds away.
-- The server never trusts any of this (Services/PetWizard checks the reach itself). One bounded poll loop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.PetWizard)
local Hud = require(Shared.Source.Features.App.Common.Hud)
local Juice = require(Shared.Features.Services.Juice.Juice)
local State = require(Shared.Source.Features.App.Screens.Shop._State)
local Theme = require(Shared.Source.Features.App.Common.Theme)
local soundController = require(Shared.Features.Services.SoundController.soundController)

local Controller = { Priority = 85 }

local WINDOWS: { [string]: boolean } = {}
for _, name in Config.Windows do
	WINDOWS[name] = true
end

local function canShow(player: Player): boolean
	return Hud.ThrowPhase() == "Idle"
		and player:GetAttribute("Training") ~= true
		and not Hud.HasOverlay("Offline")
		and not Hud.HasOverlay("Egg")
end

local function talk(player: Player)
	if canShow(player) and not WINDOWS[State.Current or ""] then
		soundController:PlaySFX(Config.Sounds.Talk)
		State.Open(Config.Windows.Dialogue)
	end
end

type Rig = {
	model: Model,
	frosty: Model,
	head: BasePart,
	base: CFrame,
	bubble: TextLabel,
	bubbleFrame: Frame,
	prompt: ProximityPrompt,
	connections: { RBXScriptConnection },
	instances: { Instance },
}

local function label(parent: Instance, name: string, text: string, color: string, size: UDim2, position: UDim2)
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = name
	textLabel.BackgroundTransparency = 1
	textLabel.Size = size
	textLabel.Position = position
	textLabel.Font = Theme.Font
	textLabel.TextScaled = true
	textLabel.Text = text
	textLabel.TextColor3 = Color3.fromHex(color)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Theme.Style.Stroke.Color
	stroke.Parent = textLabel
	textLabel.Parent = parent
	return textLabel
end

local function build(player: Player, model: Model): Rig?
	local frosty = model:FindFirstChild(Config.Body)
	local head = frosty and frosty:FindFirstChild(Config.Head)
	if not frosty or not frosty:IsA("Model") or not head or not head:IsA("BasePart") then
		return nil
	end
	local rig: Rig = {
		model = model,
		frosty = frosty,
		head = head,
		base = frosty:GetPivot(),
		bubble = nil :: any,
		bubbleFrame = nil :: any,
		prompt = nil :: any,
		connections = {},
		instances = {},
	}

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TalkPrompt"
	prompt.ActionText = "Talk"
	prompt.ObjectText = Config.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = head
	rig.prompt = prompt
	table.insert(rig.instances, prompt)
	table.insert(
		rig.connections,
		prompt.Triggered:Connect(function()
			talk(player)
		end)
	)
	local click = Instance.new("ClickDetector")
	click.Name = "TalkClick"
	click.MaxActivationDistance = Config.PromptDistance
	click.Parent = frosty
	table.insert(rig.instances, click)
	table.insert(
		rig.connections,
		click.MouseClick:Connect(function(who: Player)
			if who == player then
				talk(player)
			end
		end)
	)

	local tag = Instance.new("BillboardGui")
	tag.Name = "WizardTag"
	tag.Adornee = head
	tag.Size = UDim2.fromOffset(260, 160)
	tag.StudsOffsetWorldSpace = Vector3.new(0, Config.Tag.Up, 0)
	tag.MaxDistance = Config.Tag.MaxDistance
	tag.LightInfluence = 0
	tag.ResetOnSpawn = false
	label(tag, "Name", Config.Name, Config.Tag.Color, UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 1, -58))
	label(tag, "Title", Config.Title, Config.Tag.TitleColor, UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 1, -24))
	local bubbleFrame = Instance.new("Frame")
	bubbleFrame.Name = "Bubble"
	bubbleFrame.Size = UDim2.new(1, 0, 0, 86)
	bubbleFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	bubbleFrame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = bubbleFrame
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.Style.Stroke.Color
	edge.Thickness = 3
	edge.Parent = bubbleFrame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = bubbleFrame
	local bubble = Instance.new("TextLabel")
	bubble.Name = "Text"
	bubble.BackgroundTransparency = 1
	bubble.Size = UDim2.fromScale(1, 1)
	bubble.Font = Theme.Font
	bubble.TextScaled = true
	bubble.TextWrapped = true
	bubble.TextColor3 = Theme.Panel.FaceBottom
	bubble.Parent = bubbleFrame
	bubbleFrame.Parent = tag
	tag.Parent = player:WaitForChild("PlayerGui")
	table.insert(rig.instances, tag)
	rig.bubble = bubble
	rig.bubbleFrame = bubbleFrame

	-- idle bob: only near the camera, never under ReducedMotion; back to the rest pose otherwise
	local resting = true
	table.insert(
		rig.connections,
		RunService.Heartbeat:Connect(function()
			local camera = workspace.CurrentCamera
			local near = camera ~= nil
				and (camera.CFrame.Position - rig.base.Position).Magnitude <= Config.Bob.AnimateWithin
			if not near or Juice.Reduced() then
				if not resting then
					resting = true
					frosty:PivotTo(rig.base)
				end
				return
			end
			resting = false
			local phase = os.clock() / Config.Bob.Seconds * 2 * math.pi
			local lift = (math.sin(phase) + 1) / 2 * Config.Bob.Studs
			local sway = math.rad(Config.Bob.SwayDegrees) * math.sin(phase / 2)
			frosty:PivotTo(rig.base * CFrame.new(0, lift, 0) * CFrame.Angles(0, sway, math.rad(1.5) * math.sin(phase)))
		end)
	)
	return rig
end

local function release(rig: Rig)
	for _, connection in rig.connections do
		connection:Disconnect()
	end
	for _, instance in rig.instances do
		instance:Destroy()
	end
	if rig.frosty.Parent then
		rig.frosty:PivotTo(rig.base)
	end
end

function Controller:Start()
	local player = Players.LocalPlayer
	local rig: Rig? = nil
	local nextBubble = os.clock() + 2
	local bubbleUntil = 0
	local lastLine = 0
	local rng = Random.new()
	if RunService:IsStudio() then
		-- Studio scenarios (own module cache): set LocalPlayer attr DebugWizardTalk = true to "press" Talk
		player:GetAttributeChangedSignal("DebugWizardTalk"):Connect(function()
			if player:GetAttribute("DebugWizardTalk") == true then
				player:SetAttribute("DebugWizardTalk", nil)
				talk(player)
			end
		end)
	end
	local function poll()
		local model = workspace:FindFirstChild(Config.Model)
		if rig and (rig.model ~= model or not rig.frosty.Parent) then
			release(rig)
			rig = nil
		end
		if not rig and model and model:IsA("Model") then
			rig = build(player, model)
		end
		local current = rig
		if not current then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local distance = if root and root:IsA("BasePart")
			then (root.Position - current.base.Position).Magnitude
			else math.huge
		player:SetAttribute("WizardDistance", math.floor(distance * 10) / 10) -- read by Studio scenarios
		local open = WINDOWS[State.Current or ""] == true
		if open and distance > Config.CloseStuds then
			State.Close()
			open = false
		end
		current.prompt.Enabled = not open -- no "Talk" over his own windows
		-- speech bubble
		local now = os.clock()
		if current.bubbleFrame.Visible and (now >= bubbleUntil or open) then
			current.bubbleFrame.Visible = false
		end
		if now >= nextBubble then
			nextBubble = now + Config.Bubble.EverySeconds
			local lines = Config.Bubble.Lines
			if not open and distance <= Config.Bubble.Within and #lines > 0 then
				local index = rng:NextInteger(1, #lines)
				if index == lastLine and #lines > 1 then
					index = index % #lines + 1
				end
				lastLine = index
				current.bubble.Text = lines[index]
				current.bubbleFrame.Visible = true
				bubbleUntil = now + Config.Bubble.ShowSeconds
			end
		end
	end
	while true do
		task.wait(Config.PollSeconds)
		local ok, err = pcall(poll)
		if not ok then
			warn(`[PetWizard] check failed: {err}`)
		end
	end
end

return Controller
