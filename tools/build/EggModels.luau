--!nocheck
-- Puts the two Rodin eggs
-- into ReplicatedStorage.Assets.Eggs.<Config/Eggs Id>: Root (invisible, anchored) at the bottom centre, the meshes
-- welded, anchored clones are made by Shared/Eggs/EggModels. Attr Height. Edit mode:
-- py -I tools/studio/studio_mcp.py luau tools/build/EggModels.luau
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ASSETS = { Premium = 108352873617229, Regular = 79036328257451 }
local HEIGHT = 6 -- studs in the place (callers scale)
local YAW = { Premium = 0, Regular = 0 } -- turn so the art's front faces -Z

local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local folder = assets:FindFirstChild("Eggs") or Instance.new("Folder")
folder.Name = "Eggs"
folder.Parent = assets

local out = {}
for id, assetId in ASSETS do
	local container = InsertService:LoadAsset(assetId)
	local model = Instance.new("Model")
	model.Name = id
	for _, child in container:GetChildren() do
		child.Parent = model
	end
	container:Destroy()
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			table.insert(parts, d)
		end
	end
	model:PivotTo(CFrame.Angles(0, math.rad(YAW[id]), 0))
	local cf, size = model:GetBoundingBox()
	model:ScaleTo(HEIGHT / size.Y)
	cf, size = model:GetBoundingBox()
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
	root.Parent = model
	model.PrimaryPart = root
	model:PivotTo(CFrame.new())
	model:SetAttribute("Height", HEIGHT)
	model:SetAttribute("Source", "Hyper3D")
	local old = folder:FindFirstChild(id)
	if old then
		old:Destroy()
	end
	model.Parent = folder
	table.insert(
		out,
		`{id}: {#parts} parts, {math.floor(size.X * 10) / 10}x{math.floor(size.Y * 10) / 10}x{math.floor(size.Z * 10) / 10}`
	)
end
return table.concat(out, " | ")
