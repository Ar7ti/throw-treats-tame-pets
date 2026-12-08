-- Crystal Palace (zone 13) hero models: the Blender stud-style meshes (assets/biomes/CrystalPalace/heroes.py ->
-- build/biomes/CrystalPalace/<Name>/<Name>.glb, uploaded once as Model assets) loaded by id into
-- ServerStorage.MapKit.CrystalPalace.Hero_<Name>: anchored, no collisions / touch / query / shadows, the gem part
-- switched to Neon, pivot at the bottom centre with the front = -Z. Run in Studio Edit mode.
local InsertService = game:GetService("InsertService")
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local kit = folder(folder(game.ServerStorage, "MapKit"), "CrystalPalace")

local HEROES = {
	CrystalThrone = 97230291075036,
	IceSwan = 87990708432900,
	RoyalCrown = 75597644293893,
}
local NEON = Color3.fromRGB(110, 230, 255)

local report = {}
for name, id in pairs(HEROES) do
	local ok, container = pcall(InsertService.LoadAsset, InsertService, id)
	if not ok then
		table.insert(report, `{name}: LoadAsset {id} failed: {container}`)
		continue
	end
	local m = Instance.new("Model")
	m.Name = "Hero_" .. name
	m:SetAttribute("Asset", id)
	m:SetAttribute("Source", "Blender")
	local parts = 0
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d.Name:match("_Neon$") then
				d.Material = Enum.Material.Neon
				d.Color = NEON
			else
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.new(1, 1, 1)
			end
			d.Parent = m
			parts += 1
		end
	end
	container:Destroy()
	local cf, size = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	m:PivotTo(CFrame.new())
	local old = kit:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.Parent = kit
	table.insert(report, `{m.Name}: {parts} meshes, {math.floor(size.Y * 10) / 10} studs tall`)
end
return table.concat(report, "\n")
