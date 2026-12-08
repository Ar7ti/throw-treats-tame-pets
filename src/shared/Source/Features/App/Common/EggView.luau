--!strict
-- A live 3D egg in a ViewportFrame:
-- a glossy egg shell (Config/Eggs Color) with chunky stud-style blocks pressed into it (SpotColor), lit from the
-- camera side like Common/PetIcon. Built once per egg id (the same blocks every time, seeded by the id), destroyed on
-- unmount. Motion (bob / wiggle / shake) is the caller's: move or rotate this frame, the 3D scene stays still.
-- The same shape is rendered to PNG by tools/build/render/eggs_render.py (store / thumbnails art).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local EggModels = require(ReplicatedStorage.Shared.Eggs.EggModels)

local e = React.createElement

local HEIGHT, WIDTH = 2.2, 1.6
local FOV = 30
local SPOTS = 11

-- Shell radius at height share t (0 = bottom, 1 = top): wider below the middle, like an egg.
local function radius(t: number): number
	return (WIDTH / 2) * math.sqrt(math.max(0, 1 - (2 * t - 1) ^ 2)) * (1.1 - 0.25 * t)
end

local function seedOf(id: string): number
	local seed = 7
	for i = 1, #id do
		seed = (seed * 31 + string.byte(id, i)) % 2147483647
	end
	return seed
end

local function build(egg: Eggs.Egg): Model
	local model = Instance.new("Model")
	model.Name = "Egg" .. egg.Id
	local shell = Instance.new("Part")
	shell.Name = "Shell"
	shell.Anchored = true
	shell.Size = Vector3.new(WIDTH * 1.04, HEIGHT, WIDTH * 1.04)
	shell.CFrame = CFrame.new(0, HEIGHT / 2, 0)
	shell.Color = Color3.fromHex(egg.Color)
	shell.Material = Enum.Material.SmoothPlastic
	shell.Reflectance = 0.08
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = shell
	-- an egg is wider below: a second, lower ball fills the belly
	local belly = shell:Clone()
	belly.Name = "Belly"
	belly.Size = Vector3.new(WIDTH * 1.1, HEIGHT * 0.74, WIDTH * 1.1)
	belly.CFrame = CFrame.new(0, HEIGHT * 0.37, 0)
	belly.Parent = model
	shell.Parent = model
	local rng = Random.new(seedOf(egg.Id))
	local spot = Color3.fromHex(egg.SpotColor or "#2E8CFF")
	local placed: { { number } } = {}
	local tries = 0
	while #placed < SPOTS and tries < 400 do
		tries += 1
		local t = rng:NextNumber(0.16, 0.86)
		local a = rng:NextNumber(-1.25, 1.25) -- around the side facing the camera (-Z)
		local free = true
		for _, other in placed do
			if math.abs(t - other[1]) < 0.12 and math.abs(a - other[2]) < 0.42 then
				free = false
				break
			end
		end
		if free then
			table.insert(placed, { t, a })
			local r = radius(t) * 1.02
			local position = Vector3.new(math.sin(a) * r, t * HEIGHT, -math.cos(a) * r)
			local size = rng:NextNumber(0.15, 0.24)
			local block = Instance.new("Part")
			block.Name = "Spot"
			block.Anchored = true
			block.Size = Vector3.new(size, size, 0.1)
			block.Color = spot
			block.Material = Enum.Material.SmoothPlastic
			block.CFrame = CFrame.lookAt(position, position + Vector3.new(position.X, 0, position.Z))
				* CFrame.Angles(0, 0, rng:NextNumber(-0.4, 0.4))
			block.Parent = model
		end
	end
	return model
end

type Props = {
	EggId: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Rotation: any?,
	ZIndex: number?,
	children: any?,
}

local function EggView(props: Props)
	local ref = React.useRef(nil :: ViewportFrame?)
	React.useEffect(function()
		local viewport = ref.current
		local egg = Eggs.ById[props.EggId]
		if not viewport or not egg then
			return
		end
		local camera = Instance.new("Camera")
		camera.FieldOfView = FOV
		local distance = (HEIGHT * 0.62) / math.tan(math.rad(FOV / 2))
		local target = Vector3.new(0, HEIGHT / 2, 0)
		local from = target + Vector3.new(0.35, 0.28, -1).Unit * distance
		camera.CFrame = CFrame.lookAt(from, target)
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		-- the brick model from Assets.Eggs when the place has one, else the built-in shell
		local model = EggModels.Create(egg.Id, HEIGHT) or build(egg)
		model.Parent = viewport
		return function()
			model:Destroy()
			camera:Destroy()
		end
	end, { props.EggId })
	return e("ViewportFrame", {
		ref = ref,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Rotation = props.Rotation,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 160, 185),
		LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-0.5, -1, 0.6),
		ZIndex = props.ZIndex,
	}, props.children)
end

return EggView
