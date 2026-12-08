--!strict
-- Pet icon stage: every Config/Pets pet in an 8x5 grid high above the map, each turned to the
-- Common/PetIcon angle (yaw 30, pitch 18 from the front), scaled to fill 84% of a 12-stud cell and centred on its
-- silhouette, in front of a magenta neon backdrop. Atmosphere and sun rays are switched off while the stage exists.
-- 1. Run this in Edit mode (execute_luau). It returns the pet ids in grid order.
-- 2. screen_capture with camera_position {400 * page, 3000, 255}, look_at {400 * page, 3000, 0} for page 0, 1, ...
-- (set `Page` below to move the backdrop behind that page, run again).
-- 3. python3 tools/build/pet_icons.py <page0.jpg> <page1.jpg> ... keys the backdrop out and writes
-- assets/pets/icons/<PetId>.png (256 px, transparent).
-- 4. Run with `Cleanup = true` (edit the flag below) to remove the stage and restore the lighting.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cleanup = false
local Page = 0 -- which page the backdrop sits behind

local stageName = "_IconStage"
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local rays = Lighting:FindFirstChild("SunRays")

local old = workspace:FindFirstChild(stageName)
if old then
	old:Destroy()
end
if Cleanup then
	if atmosphere and atmosphere:GetAttribute("IconStageDensity") ~= nil then
		atmosphere.Density = atmosphere:GetAttribute("IconStageDensity")
		atmosphere:SetAttribute("IconStageDensity", nil)
	end
	if rays and rays:IsA("SunRaysEffect") then
		rays.Enabled = true
	end
	workspace.CurrentCamera.FieldOfView = 70
	return "stage removed, lighting and camera restored"
end

local Pets = require(ReplicatedStorage.Shared.Config.Pets) :: any
local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels) :: any

if atmosphere then
	if atmosphere:GetAttribute("IconStageDensity") == nil then
		atmosphere:SetAttribute("IconStageDensity", atmosphere.Density)
	end
	atmosphere.Density = 0
end
if rays and rays:IsA("SunRaysEffect") then
	rays.Enabled = false
end

local ORIGIN = Vector3.new(0, 3000, 0)
local CELL, COLS, ROWS = 12, 8, 5
local FIT = 0.84 * CELL
local PITCH, YAW = math.rad(18), math.rad(30)
local towardCamera = Vector3.new(math.sin(YAW) * math.cos(PITCH), math.sin(PITCH), -math.cos(YAW) * math.cos(PITCH))
local turn = CFrame.lookAt(Vector3.zero, -towardCamera):Inverse()

local stage = Instance.new("Folder")
stage.Name = stageName
local backdrop = Instance.new("Part")
backdrop.Name = "Backdrop"
backdrop.Anchored = true
backdrop.CastShadow = false
backdrop.Material = Enum.Material.Neon
backdrop.Color = Color3.fromRGB(255, 0, 255)
backdrop.Size = Vector3.new(800, 800, 1)
backdrop.CFrame = CFrame.new(ORIGIN + Vector3.new(400 * Page, 0, -40))
backdrop.Parent = stage

local function extents(model: Model): (number, number, number, number)
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local half = part.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local p = part.CFrame:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))
						minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
						minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
					end
				end
			end
		end
	end
	return minX, maxX, minY, maxY
end

local ids = {}
for index, pet in Pets.List do
	local page = (index - 1) // (COLS * ROWS)
	local k = (index - 1) % (COLS * ROWS)
	local col, row = k % COLS, k // COLS
	local centre = ORIGIN + Vector3.new((col - (COLS - 1) / 2) * CELL + page * 400, ((ROWS - 1) / 2 - row) * CELL, 0)
	local model = PetModels.Create(pet.Id, "None")
	model:PivotTo(CFrame.new(centre) * turn)
	local a, b, c, d = extents(model)
	model:ScaleTo(model:GetScale() * FIT / math.max(b - a, d - c))
	model:PivotTo(CFrame.new(centre) * turn)
	a, b, c, d = extents(model)
	model:PivotTo(model:GetPivot() + Vector3.new(centre.X - (a + b) / 2, centre.Y - (c + d) / 2, 0))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = stage
	table.insert(ids, pet.Id)
	if index % 10 == 0 then
		task.wait()
	end
end
stage.Parent = workspace
workspace.CurrentCamera.FieldOfView = 15 -- the capture math in pet_icons.py assumes 15
return table.concat(ids, ",")
