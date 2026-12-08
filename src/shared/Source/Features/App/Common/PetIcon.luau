--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels)

local FOV = 30
-- Block C: 3/4 front angle, slightly from above, the pet's silhouette fills ~88%
-- of the frame, a bright white key light from the camera side plus a light ambient.
local YAW, PITCH = math.rad(30), math.rad(18)
local LIGHT = Color3.fromRGB(255, 255, 255)
local AMBIENT = Color3.fromRGB(196, 206, 226)
local LIGHT_DIRECTION = Vector3.new(-math.sin(YAW) * 0.6, -1, math.cos(YAW) * 0.6)
local FILL = 0.88 -- fraction of the frame the silhouette may use

-- Silhouette: the pet drawn as a dark shape (not discovered yet).
type Props =
	{ PetId: string, Mutation: string, Size: UDim2?, Position: UDim2?, Hovered: boolean?, Silhouette: boolean? }

-- Corners of every visible part (world space), so the fit follows the pet's real silhouette instead of its
-- bounding box (block C: a box fit left long pets small in their card).
local function corners(model: Model): { Vector3 }
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local half = part.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						table.insert(
							list,
							part.CFrame:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))
						)
					end
				end
			end
		end
	end
	return list
end

-- Camera at the yaw/pitch angle, centred on the silhouette, as close as FILL of the frame allows.
local function frame(camera: Camera, points: { Vector3 }, centre: Vector3, aspect: number, yaw: number)
	local towardCamera = Vector3.new(math.sin(yaw) * math.cos(PITCH), math.sin(PITCH), -math.cos(yaw) * math.cos(PITCH))
	local axes = CFrame.lookAt(Vector3.zero, -towardCamera)
	local tanV = math.tan(math.rad(FOV / 2)) * FILL
	local tanH = tanV * aspect
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local local_ = {}
	for index, point in points do
		local p = axes:VectorToObjectSpace(point - centre)
		local_[index] = p
		minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
		minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
	end
	local cx, cy = (minX + maxX) / 2, (minY + maxY) / 2
	local required = 0
	for _, p in local_ do
		required = math.max(required, p.Z + math.max(math.abs(p.X - cx) / tanH, math.abs(p.Y - cy) / tanV))
	end
	local target = centre + axes.RightVector * cx + axes.UpVector * cy
	camera.CFrame = CFrame.lookAt(target + towardCamera * required, target)
end

local function PetIcon(props: Props)
	local ref = React.useRef(nil :: ViewportFrame?)
	local update = React.useRef(nil :: ((number) -> ())?)
	React.useEffect(function()
		local viewport = ref.current
		if not viewport or not Pets.ById[props.PetId] then
			return
		end
		local cancelled = false
		local camera = Instance.new("Camera")
		camera.FieldOfView = FOV
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		local model: Model? = nil
		local resize: RBXScriptConnection? = nil
		task.spawn(function()
			local created = PetModels.Create(props.PetId, props.Mutation)
			if cancelled then
				created:Destroy()
				return
			end
			model = created
			created.Parent = viewport
			local bounds = created:GetBoundingBox()
			local points = corners(created)
			local yaw = YAW
			local function aim(nextYaw: number)
				yaw = nextYaw
				local pixels = viewport.AbsoluteSize
				if pixels.X > 0 and pixels.Y > 0 then
					frame(camera, points, bounds.Position, pixels.X / pixels.Y, yaw)
				end
			end
			update.current = aim
			aim(YAW)
			resize = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				aim(yaw)
			end)
		end)
		return function()
			cancelled = true
			update.current = nil
			if resize then
				resize:Disconnect()
			end
			if model then
				model:Destroy()
			end
			camera:Destroy()
		end
	end, { props.PetId, props.Mutation })

	React.useEffect(function()
		if not props.Hovered then
			return
		end
		local elapsed = 0
		local connection = RunService.RenderStepped:Connect(function(dt)
			local aim = update.current
			if aim then
				elapsed += dt
				aim(YAW + elapsed * math.rad(55))
			end
		end)
		return function()
			connection:Disconnect()
			local aim = update.current
			if aim then
				aim(YAW)
			end
		end
	end, { props.Hovered })

	return React.createElement("ViewportFrame", {
		ref = ref,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		BackgroundTransparency = 1,
		LightColor = LIGHT,
		Ambient = AMBIENT,
		LightDirection = LIGHT_DIRECTION,
		ImageColor3 = if props.Silhouette then Color3.fromRGB(8, 10, 22) else Color3.new(1, 1, 1),
		ImageTransparency = if props.Silhouette then 0.15 else 0,
	})
end

return PetIcon
