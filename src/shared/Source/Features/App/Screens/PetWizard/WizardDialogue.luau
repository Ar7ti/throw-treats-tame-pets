--!strict
-- Frosty's dialogue box: the "talk to an NPC" box of other Roblox games, at the
-- bottom of the screen just above the hotbar: his portrait (Ui.WizardPortrait, else a live 3D Frosty in a
-- viewport), his name, the line typed out letter by letter (tap the text to show it all; ReducedMotion: at once) and
-- 2-4 chunky choice buttons (>= 44 px on a phone). "Fuse pets" / "Level up pets" open those windows (Shop/_State),
-- "Bye" or the X closes, any other choice goes to that dialogue node. Opened by Controllers/PetWizard (Talk prompt or
-- a tap on him), closed by it when the player walks CloseStuds away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local Panel = require(Common.Panel)
local Theme = require(Common.Theme)
local useUiScale = require(Common.useUiScale)
local Config = require(Shared.Config.PetWizard)
local HudLayout = require(Shared.Logic.HudLayout)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Ui = require(Shared.Source.Game.AssetsIds.Ui)
local State = require(script.Parent.Parent.Shop._State)

local e = React.createElement
local LOOK = Config.Look
local CHOICE_COLOURS = { Theme.Colors.Green, Theme.Colors.Purple, Theme.Colors.Blue, Theme.Colors.Gray }

-- A live 3D Frosty (clone of workspace.<Model>.<Body>) looking out of a round frame; nothing while he is missing.
local function Portrait3D()
	local ref = React.useRef(nil :: ViewportFrame?)
	React.useEffect(function()
		local frame = ref.current
		local model = workspace:FindFirstChild(Config.Model)
		local body = model and model:FindFirstChild(Config.Body)
		if not frame or not body or not body:IsA("Model") then
			return
		end
		local clone = body:Clone()
		local head = clone:FindFirstChild(Config.Head)
		clone:PivotTo(CFrame.new())
		clone.Parent = frame
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		local focus = if head and head:IsA("BasePart") then head.Position else clone:GetPivot().Position
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, 0.6, -14), focus + Vector3.new(0, 0.2, 0))
		camera.Parent = frame
		frame.CurrentCamera = camera
		return function()
			clone:Destroy()
			camera:Destroy()
		end
	end, {})
	return e("ViewportFrame", {
		ref = ref,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 210, 230),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, 0.6),
	})
end

local function OpenBox()
	local slots = Hud.useSlots()
	local uiScale = useUiScale()
	local pop = Juice.usePopIn()
	local nodeId, setNodeId = React.useState(Config.Start)
	local node = Config.Nodes[nodeId] or Config.Nodes[Config.Start]
	local shown, setShown = React.useBinding(0)
	local typing = React.useRef(true)

	React.useEffect(function()
		local total = utf8.len(node.Text) or #node.Text
		if Juice.Reduced() then
			setShown(total)
			typing.current = false
			return
		end
		typing.current = true
		setShown(0)
		local started = os.clock()
		local connection: RBXScriptConnection? = nil
		connection = RunService.Heartbeat:Connect(function()
			local count = math.floor((os.clock() - started) * Config.TypeCharsPerSecond)
			if count >= total or not typing.current then
				setShown(total)
				typing.current = false
				if connection then
					connection:Disconnect()
					connection = nil
				end
			else
				setShown(count)
			end
		end)
		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end, { nodeId })

	local function choose(id: string)
		if id == "Fuse" then
			State.Open(Config.Windows.Fusion)
		elseif id == "Levels" then
			State.Open(Config.Windows.Levels)
		elseif id == "Bye" then
			State.Close(Config.Windows.Dialogue)
		elseif Config.Nodes[id] then
			setNodeId(id)
		end
	end

	-- fit the screen width (16 px gutters) and sit just above the hotbar
	local screen = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local scale = math.min(uiScale, (screen.X - 32) / LOOK.BoxWidth)
	local choiceHeight = HudLayout.TouchRef(LOOK.ChoiceHeight, scale)
	local boxHeight = LOOK.BoxHeight + (choiceHeight - LOOK.ChoiceHeight)
	local bottom = math.max(0, slots.Hotbar.Y - LOOK.GapAboveHotbar)
	local art = Ui.WizardDialogue ~= ""

	local choices: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	local count = #node.Choices
	local textWidth = LOOK.BoxWidth - LOOK.Portrait - 80
	local buttonWidth = math.floor((textWidth - 14 * (count - 1)) / count)
	for index, choice in node.Choices do
		choices["Choice" .. index] = e(GameButton, {
			Colors = if choice.Id == "Bye" then Theme.Colors.Gray else CHOICE_COLOURS[math.min(index, #CHOICE_COLOURS)],
			Size = UDim2.fromOffset(buttonWidth, choiceHeight),
			LayoutOrder = index,
			CornerRadius = Theme.Style.Corner.Button,
			OnClick = function()
				choose(choice.Id)
			end,
		}, {
			Label = e(OutlinedText, {
				Text = choice.Text,
				Size = UDim2.fromScale(0.88, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 3,
			}),
		})
	end

	local inside = {
		Portrait = e("Frame", {
			Size = UDim2.fromOffset(LOOK.Portrait, LOOK.Portrait),
			Position = UDim2.new(0, 26, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromHex(LOOK.Face),
			BackgroundTransparency = 0.2,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Rim = e("UIStroke", { Color = Color3.fromHex(LOOK.Rim), Thickness = 5 }),
			Picture = if Ui.WizardPortrait ~= ""
				then e("ImageLabel", {
					Image = Ui.WizardPortrait,
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1.08, 1.08),
					Position = UDim2.fromScale(0.5, 0.48),
					AnchorPoint = Vector2.new(0.5, 0.5),
					ScaleType = Enum.ScaleType.Fit,
				})
				else e(Portrait3D),
		}),
		Name = e(OutlinedText, {
			Text = `{Config.Name} {Config.Title}`,
			Color = Color3.fromHex(LOOK.NameColor),
			Size = UDim2.fromOffset(textWidth, 50),
			Position = UDim2.fromOffset(LOOK.Portrait + 50, 30),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 4,
		}),
		Text = e("TextButton", {
			Text = node.Text,
			AutoButtonColor = false,
			MaxVisibleGraphemes = shown,
			BackgroundTransparency = 1,
			Font = Theme.Font,
			TextScaled = true,
			TextWrapped = true,
			TextColor3 = Color3.fromHex(LOOK.TextColor),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Size = UDim2.new(0, textWidth, 1, -(choiceHeight + 112)),
			Position = UDim2.fromOffset(LOOK.Portrait + 50, 86),
			[React.Event.Activated] = function()
				typing.current = false -- tap: show the whole line
			end,
		}, {
			Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Color, Thickness = 2 }),
			Max = e("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 10 }),
		}),
		Choices = e("Frame", {
			Size = UDim2.fromOffset(textWidth, choiceHeight),
			Position = UDim2.new(0, LOOK.Portrait + 50, 1, -22),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 1,
		}, choices),
	}
	local close = math.max(96, HudLayout.TouchRef(96, scale))
	return e("Frame", {
		Size = UDim2.fromOffset(LOOK.BoxWidth, boxHeight),
		Position = UDim2.new(0.5, 0, 0, bottom),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = pop:map(function(p: number)
				return scale * p
			end),
		}),
		Panel = if art
			then e("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = Ui.WizardDialogue,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = Rect.new(LOOK.Slice[1], LOOK.Slice[2], LOOK.Slice[3], LOOK.Slice[4]),
				SliceScale = LOOK.SliceScale,
			}, inside)
			else e(Panel, { Size = UDim2.fromScale(1, 1) }, inside),
		Close = e(IconButton, {
			Icon = "Close",
			Size = UDim2.fromOffset(close, close),
			Position = UDim2.new(1, 18, 0, -18),
			AnchorPoint = Vector2.new(1, 0),
			OnClick = function()
				State.Close(Config.Windows.Dialogue)
			end,
		}),
	})
end

local function WizardDialogue()
	if State.useCurrent() == Config.Windows.Dialogue then
		return e(OpenBox)
	end
	return nil
end

return WizardDialogue
