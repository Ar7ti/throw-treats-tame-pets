--!strict
-- Placing the held pet: a ring on the floor under the cursor (touch: in front of the player) shows where it goes,
-- green = allowed on your plot, red = not. a plain thin ring, no fill or effects, much smaller and
-- always the same size (Config/Plot.PlacementRingStuds), whatever pet is held. Click / PLACE asks PetPlace.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local Plot = require(Shared.Config.Plot)
local PlotPlacement = require(Shared.Pets.PlotPlacement)
local Net = require(Shared.Net.Net)
local Notify = require(Shared.Features.Services.Notify.Notify)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Common = script.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local useIsTouch = require(Common.useIsTouch)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Shop._State)

local e = React.createElement
local player = Players.LocalPlayer

local ALLOWED = Color3.fromHex("#3DDC4A") -- green: reads on white snow and on cyan ice
local BLOCKED = Color3.fromHex("#FF3B47")

local function ownBase(map: Instance?, plotIndex: any): BasePart?
	local plots = map and map:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(`Plot{plotIndex}`)
	local base = plot and plot:FindFirstChild("Base")
	if plot and base and base:IsA("BasePart") and plot:GetAttribute("Owner") == player.UserId then
		return base
	end
	return nil
end

local function floorFilter(map: Instance?): { Instance }
	local floors: { Instance } = { workspace.Terrain }
	local ground = map and map:FindFirstChild("Ground")
	if ground then
		table.insert(floors, ground)
	end
	local plots = map and map:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			local floor = plot:FindFirstChild("Floor")
			if floor then
				table.insert(floors, floor)
			end
		end
	end
	return floors
end

local function raycast(touch: boolean, params: RaycastParams): RaycastResult?
	if touch then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local inFront = root.Position + root.CFrame.LookVector * Plot.PlacementForwardStuds
			return workspace:Raycast(inFront + Vector3.yAxis * 4, -Vector3.yAxis * 24, params)
		end
		return nil
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local cursor = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(cursor.X, cursor.Y)
	return workspace:Raycast(ray.Origin, ray.Direction * Plot.PlacementMaxDistance, params)
end

local function PetPlacement()
	local slots = Hud.useSlots()
	local touch = useIsTouch.use()
	local overlay = Hud.useOverlay()
	local phase = Hud.useThrowPhase()
	local window = ShopState.useCurrent()
	local uid = useDataValue({ "HeldPet" }) or ""
	local plotIndex = usePlayerAttribute("PlotIndex")
	local treadmill = usePlayerAttribute("OnTreadmill")
	local enabled = uid ~= "" and not overlay and not window and phase == "Idle" and (not treadmill or treadmill == "")
	local valid, setValid = React.useState(false)
	local place = React.useRef(nil :: (() -> ())?)

	React.useEffect(function()
		setValid(false)
		if not enabled then
			return
		end
		local disc = Instance.new("Part")
		disc.Name = "PetPlacementDisc"
		disc.CastShadow = false
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanTouch = false
		disc.CanQuery = false
		disc.Transparency = 1

		local side = Plot.PlacementRingStuds
		disc.Size = Vector3.new(side, 0.06, side)
		local surface = Instance.new("SurfaceGui")
		surface.Name = "PlacementSurface"
		surface.Face = Enum.NormalId.Top
		surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		surface.CanvasSize = Vector2.new(128, 128)
		surface.LightInfluence = 0
		surface.AlwaysOnTop = false
		surface.Enabled = false
		surface.Parent = disc
		local ring = Instance.new("Frame")
		ring.Name = "Ring"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.86, 0.86)
		ring.BackgroundTransparency = 1
		ring.Parent = surface
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local rim = Instance.new("UIStroke")
		rim.Thickness = 10
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Parent = ring

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local point: Vector3? = nil
		local allowed = false
		local refreshAt = 0

		local function commit()
			if allowed and point then
				local selected = point
				task.spawn(function()
					Net.Event("PetPlace"):FireServer(uid, selected)
				end)
			else
				Notify:ShowError("Place it on your plot!")
				Juice.Shake(ring) -- #80: the red ring shakes "no" (look only)
			end
		end
		place.current = commit
		local input = if not touch
			then UserInputService.InputBegan:Connect(function(event, processed)
				if not processed and event.UserInputType == Enum.UserInputType.MouseButton1 then
					commit()
				end
			end)
			else nil
		local update = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local map = workspace:FindFirstChild("Map")
			if now >= refreshAt then
				params.FilterDescendantsInstances = floorFilter(map)
				refreshAt = now + 0.4
			end
			local hit = raycast(touch, params)
			point = if hit then hit.Position else nil
			local base = ownBase(map, plotIndex)
			local nextAllowed = point ~= nil and base ~= nil and PlotPlacement.Contains(base, point)
			if nextAllowed ~= allowed then
				allowed = nextAllowed
				setValid(allowed)
			end
			surface.Enabled = point ~= nil
			if point then
				rim.Color = if allowed then ALLOWED else BLOCKED
				disc.CFrame = CFrame.new(point + Vector3.new(0, 0.06, 0))
			end
		end)
		disc.Parent = workspace
		return function()
			update:Disconnect()
			if input then
				input:Disconnect()
			end
			disc:Destroy()
			place.current = nil
		end
	end, { enabled, uid, touch, plotIndex })

	local slot = slots.Placement
	if not enabled or not touch or not slot then
		return nil
	end
	return e(GameButton, {
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, slot.H),
		Colors = if valid then Theme.Colors.Green else Theme.Colors.Red,
		OnClick = function()
			if place.current then
				place.current()
			end
		end,
	}, {
		Label = e(
			OutlinedText,
			{ Text = "PLACE", Size = UDim2.fromScale(0.8, 0.65), Position = UDim2.fromScale(0.1, 0.175) }
		),
	})
end

return PetPlacement
