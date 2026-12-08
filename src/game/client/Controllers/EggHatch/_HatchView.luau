--!strict
-- Helper of Controllers/EggHatch: 3D things in ViewportFrames.
-- Templates: one PetModels.Create per pet id + mutation of an opening, pivoted to the origin; pooled reel cards show
-- Clone()s of them (cheap), so a strip of 44 cards never builds 44 models.
-- Fit: the PetIcon camera (30 deg yaw, 18 deg pitch, FOV 30) fitted to the corners of the VISIBLE parts, so a
-- giant (CometDragon, 4x) and a tiny pet fill their card the same way (giants are framed by their silhouette).
-- Egg: a glossy egg shell built from two sphere meshes and a few stud blocks in the egg's colours.
-- Everything here is unparented or parented by the caller; the caller destroys it (the stage frame) after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EggModels = require(ReplicatedStorage.Shared.Eggs.EggModels)

local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels)

local View = {}

local FOV = 30
local YAW, PITCH = math.rad(30), math.rad(18)
local FILL = 0.86
View.Light = Color3.fromRGB(255, 255, 255)
View.Ambient = Color3.fromRGB(196, 206, 226)
View.LightDirection = Vector3.new(-math.sin(YAW) * 0.6, -1, math.cos(YAW) * 0.6)

export type Template = { Model: Model, Points: { Vector3 }, Centre: Vector3, Cameras: { [number]: CFrame } }

local function corners(model: Model): { Vector3 }
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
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

-- Camera CFrame at the yaw / pitch angle that fits every point into FILL of a frame of this aspect (w / h).
function View.Fit(points: { Vector3 }, centre: Vector3, aspect: number, yaw: number?, fill: number?): CFrame
	local a = yaw or YAW
	local towardCamera = Vector3.new(math.sin(a) * math.cos(PITCH), math.sin(PITCH), -math.cos(a) * math.cos(PITCH))
	local axes = CFrame.lookAt(Vector3.zero, -towardCamera)
	local tanV = math.tan(math.rad(FOV / 2)) * (fill or FILL)
	local tanH = tanV * math.max(aspect, 0.05)
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	local projected = table.create(#points)
	for index, point in points do
		local p = axes:VectorToObjectSpace(point - centre)
		projected[index] = p
		minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
		minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
	end
	if #points == 0 then
		return CFrame.lookAt(centre + towardCamera * 10, centre)
	end
	local cx, cy = (minX + maxX) / 2, (minY + maxY) / 2
	local required = 0
	for _, p in projected do
		required = math.max(required, p.Z + math.max(math.abs(p.X - cx) / tanH, math.abs(p.Y - cy) / tanV))
	end
	local target = centre + axes.RightVector * cx + axes.UpVector * cy
	return CFrame.lookAt(target + towardCamera * required, target)
end

function View.Key(petId: string, mutation: string?): string
	return petId .. "|" .. (mutation or "None")
end

-- Builds a template (may yield the first time: PetModels waits for ReplicatedStorage.Assets). nil on failure.
function View.Template(petId: string, mutation: string?): Template?
	local ok, model = pcall(PetModels.Create, petId, mutation)
	if not ok or not model then
		warn(`[EggHatch] pet model {petId}: {model}`)
		return nil
	end
	model:PivotTo(CFrame.identity)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		elseif part:IsA("Script") or part:IsA("LocalScript") then
			part:Destroy()
		end
	end
	local points = corners(model)
	local box = model:GetBoundingBox()
	local centre = box.Position
	if #points > 0 then
		local lo, hi = points[1], points[1]
		for _, p in points do
			lo, hi = lo:Min(p), hi:Max(p)
		end
		centre = (lo + hi) / 2 -- the visible silhouette's centre, not the root / hitbox
	end
	return { Model = model, Points = points, Centre = centre, Cameras = {} }
end

-- Camera for a template in a viewport of this aspect (cached per aspect, 2 decimals).
function View.CameraFor(template: Template, aspect: number): CFrame
	local key = math.floor(aspect * 100 + 0.5)
	local cached = template.Cameras[key]
	if not cached then
		cached = View.Fit(template.Points, template.Centre, aspect)
		template.Cameras[key] = cached
	end
	return cached
end

function View.Viewport(name: string): (ViewportFrame, Camera)
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = name
	viewport.BackgroundTransparency = 1
	viewport.LightColor = View.Light
	viewport.Ambient = View.Ambient
	viewport.LightDirection = View.LightDirection
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport, camera
end

-- The egg: shell + belly spheres in the egg colour and chunky blocks pressed into the front. Height 2.2 studs.
function View.Egg(color: string, spot: string, eggId: string?): (Model, { Vector3 }, Vector3)
	local height, width = 2.2, 1.6
	-- the brick egg from Assets.Eggs when the place has it
	local brick = if eggId then EggModels.Create(eggId, height) else nil
	if brick then
		brick.Name = "HatchEgg"
		local points = {}
		for _, x in { -1, 1 } do
			for _, y in { 0, 1 } do
				for _, z in { -1, 1 } do
					table.insert(points, Vector3.new(x * width * 0.56, y * height, z * width * 0.56))
				end
			end
		end
		return brick, points, Vector3.new(0, height / 2, 0)
	end
	local model = Instance.new("Model")
	model.Name = "HatchEgg"
	local function ball(name: string, size: Vector3, y: number, tint: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = CFrame.new(0, y, 0)
		part.Color = tint
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0.06
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = model
		return part
	end
	local shell = Color3.fromHex(color)
	ball("Shell", Vector3.new(width, height, width), height / 2, shell)
	ball("Belly", Vector3.new(width * 1.08, height * 0.72, width * 1.08), height * 0.36, shell)
	local blocks = Color3.fromHex(spot)
	-- a ring of blocks around the egg's waist, facing the camera side (-Z)
	for index = 0, 6 do
		local a = math.rad(-75 + index * 25)
		local y = height * (0.42 + 0.1 * math.sin(index * 1.7))
		local r = width * 0.5
		local block = Instance.new("Part")
		block.Name = "Spot"
		block.Anchored = true
		block.Size = Vector3.new(0.34, 0.34, 0.18)
		block.CFrame = CFrame.new(math.sin(a) * r, y, -math.cos(a) * r) * CFrame.Angles(0, -a, 0)
		block.Color = blocks
		block.Material = Enum.Material.SmoothPlastic
		block.TopSurface = Enum.SurfaceType.Studs
		block.Parent = model
	end
	local points = {}
	for _, x in { -1, 1 } do
		for _, y in { 0, 1 } do
			for _, z in { -1, 1 } do
				table.insert(points, Vector3.new(x * width * 0.56, y * height, z * width * 0.56))
			end
		end
	end
	return model, points, Vector3.new(0, height / 2, 0)
end

return View
