--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Steer)
local Pickups = require(Shared.Config.Pickups)
local Snowflakes = require(Shared.Config.Snowflakes)
local Format = require(Shared.Logic.Format)
local FlightLayout = require(Shared.Logic.FlightLayout)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local FlightHint = require(Shared.Source.Features.App.Screens.Throw._FlightHint)

local Flight = {}

local function label(parent: Instance, text: string): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Text = text
	item.TextColor3 = Color3.new(1, 1, 1)
	item.TextStrokeTransparency = 0.25
	item.Font = Enum.Font.GothamBold
	item.TextScaled = true
	item.Parent = parent
	return item
end

-- The flight controls hint (Screens/Throw/_FlightHint) in its own ScreenGui: it outlives `stop` (which hides the
-- controls at the landing) to fade out, then unmounts itself. Bounded: gone at the latest FadeSeconds after the
-- controls are destroyed.
local function mountHint(controls: ScreenGui)
	local hintGui = Instance.new("ScreenGui")
	hintGui.Name = "FlightHint"
	hintGui.DisplayOrder = controls.DisplayOrder + 1
	hintGui.ResetOnSpawn = false
	hintGui.Parent = controls.Parent
	local root = ReactRoblox.createRoot(hintGui)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		root:unmount()
		hintGui:Destroy()
	end
	root:render(React.createElement(FlightHint, {
		OnClosed = function()
			task.defer(close)
		end,
	}))
	controls.Destroying:Once(function()
		task.delay(Config.Hint.FadeSeconds + 0.1, close)
	end)
end

-- `_showHint` is unused since the React hint (every own flight shows it; full or small by Stats.Throws).
function Flight.controls(_showHint: boolean): (() -> number, () -> (), () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlightControls"
	gui.DisplayOrder = 20
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer.PlayerGui
	mountHint(gui)

	local held: { [InputObject]: number } = {}
	local connections: { RBXScriptConnection } = {}
	local drag: InputObject? = nil
	local origin = 0
	local delta = 0
	if UserInputService.TouchEnabled then
		for _, direction in { -1, 1 } do
			local side = if direction == -1 then 0 else 1
			local button = Instance.new("TextButton")
			button.Name = if side == 0 then "SteerLeft" else "SteerRight"
			button.AnchorPoint = Vector2.new(side, 1)
			button.Position = UDim2.new(side, -direction * Config.Buttons.Margin, 1, -Config.Buttons.Margin)
			button.Size = UDim2.fromOffset(Config.Buttons.Size, Config.Buttons.Size)
			button.BackgroundColor3 = Color3.fromRGB(23, 54, 83)
			button.BackgroundTransparency = Config.Buttons.Transparency
			button.Font = Enum.Font.GothamBold
			button.TextColor3 = Color3.new(1, 1, 1)
			button.TextScaled = true
			button.Text = if side == 0 then "◀" else "▶"
			button.Parent = gui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.25, 0)
			corner.Parent = button
			table.insert(
				connections,
				button.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.Touch then
						held[input] = direction
						button.BackgroundTransparency = Config.Buttons.PressedTransparency
					end
				end)
			)
			table.insert(
				connections,
				UserInputService.InputEnded:Connect(function(input)
					if held[input] == direction then
						held[input] = nil
						button.BackgroundTransparency = Config.Buttons.Transparency
					end
				end)
			)
		end
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			local kind = input.UserInputType
			if
				not processed
				and not drag
				and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1)
			then
				drag, origin, delta = input, input.Position.X, 0
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input)
			if
				drag
				and (
					input == drag
					or (
						drag.UserInputType == Enum.UserInputType.MouseButton1
						and input.UserInputType == Enum.UserInputType.MouseMovement
					)
				)
			then
				delta = input.Position.X - origin
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if input == drag then
				drag, delta = nil, 0
			end
		end)
	)

	local function read(): number
		local left = UserInputService:IsKeyDown(Enum.KeyCode.Left) or UserInputService:IsKeyDown(Enum.KeyCode.A)
		local right = UserInputService:IsKeyDown(Enum.KeyCode.Right) or UserInputService:IsKeyDown(Enum.KeyCode.D)
		for _, side in held do
			left = left or side == -1
			right = right or side == 1
		end
		local digital = (if right then 1 else 0) - (if left then 1 else 0)
		if digital ~= 0 then
			return digital
		end
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) >= Config.StickDeadzone then
				return input.Position.X
			end
		end
		return math.clamp(delta / Config.DragPixels, -1, 1)
	end

	local function stop()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		gui.Enabled = false
	end

	return read, stop, function()
		stop()
		gui:Destroy()
	end
end

function Flight.pickup(kind: string, pose: CFrame, parent: Instance): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(Pickups.Folder)
	local source = folder and folder:FindFirstChild(Pickups.Models[kind])
	local model = if source and source:IsA("Model") then source:Clone() else Instance.new("Model")
	if not source or not source:IsA("Model") then
		local isFlake = kind == "Flake"
		for i = 1, if isFlake then 3 else 1 do
			local part = Instance.new("Part")
			part.Size = if isFlake then Vector3.new(1.4, 10, 1.4) else Vector3.new(3, 3, 3)
			part.Color = if isFlake then Color3.fromHex(Config.Popup.LuckColor) else Color3.fromRGB(225, 40, 64)
			part.CFrame = CFrame.Angles(0, 0, math.rad(60 * (i - 1)))
			part.Material = Enum.Material.Plastic
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Studs
			part.CastShadow = false
			part.Parent = model
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		end
	end
	model:PivotTo(pose)
	model.Parent = parent
	return model
end

function Flight.pose(kind: string, position: Vector3, forward: Vector3, time: number): CFrame
	if kind == "Flake" then
		return CFrame.lookAt(position, position - forward)
			* CFrame.Angles(0, 0, time * 2 * math.pi / Snowflakes.SpinSeconds)
	end
	local spin = time * 2 * math.pi / Pickups.Gift.SpinSeconds
	return CFrame.new(position + Vector3.yAxis * math.sin(spin) * Pickups.Gift.BobStuds) * CFrame.Angles(0, spin, 0)
end

function Flight.resolve(model: Model, kind: string, caught: boolean, cash: number?, own: boolean)
	local seconds = if caught then Pickups.Burst.Seconds else Pickups.MissFadeSeconds
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			TweenService:Create(part, TweenInfo.new(seconds), {
				Transparency = 1,
				Size = if caught then part.Size * Pickups.Burst.Scale else part.Size,
			}):Play()
		end
	end
	if caught and own then
		local icon = Instance.new("BillboardGui")
		icon.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		icon.Size = UDim2.fromOffset(150, 30)
		-- lifted to the flight camera's height: on its horizon line, high above the treat (Logic/FlightLayout)
		icon.StudsOffsetWorldSpace = Vector3.yAxis * FlightLayout.PopupLift()
		icon.AlwaysOnTop = true
		icon.Parent = model.Parent
		local isFlake = kind == "Flake"
		local text = label(icon, if isFlake then Config.Popup.LuckText else "+" .. Format.Cash(cash or 0))
		text.Size = UDim2.fromScale(1, 1)
		text.TextColor3 = Color3.fromHex(if isFlake then Config.Popup.LuckColor else Config.Popup.CashColor)
		TweenService:Create(text, TweenInfo.new(Config.Popup.Seconds), {
			Position = UDim2.fromOffset(0, -Config.Popup.RisePixels),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		Debris:AddItem(icon, Config.Popup.Seconds)
	end
	Debris:AddItem(model, if caught and own then math.max(seconds, Config.Popup.Seconds) else seconds)
end

return Flight
