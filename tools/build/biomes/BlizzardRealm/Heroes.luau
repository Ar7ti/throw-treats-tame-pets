-- Blizzard Realm (zone 14) hero models: the Blender stud-style meshes with baked soft light
-- (assets/biomes/BlizzardRealm/heroes.py -> build/biomes/BlizzardRealm/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.BlizzardRealm.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- the *_Neon mesh switched to Neon, pivot at the bottom centre, front = -Z. The turbine's rotor becomes its own Model
-- "Rotor" pivoted on the hub (spun by the client, tag StormSpin). Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "BlizzardRealm")

local HEROES = {
	SnowVortex = 107295469146715,
	RimeTree = 104616958482969,
	StormCloud = 80909694185792,
	WindTurbine = 130325656269899,
}
local NEON = Color3.fromRGB(90, 200, 255)
-- the cloud's underside is not lit (a glowing one looked like a hole in the cloud from below): storm blue plastic
local PLAIN = { StormCloud = Color3.fromRGB(96, 116, 150) }
-- heroes.py meta.json: the rotor's bounding-box centre sits this far above the hub (Blender z 54.0 vs hub 49.0)
local ROTOR_HUB_BELOW = 5.0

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
	local rotor = nil
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d.Name:match("_Neon$") and PLAIN[name] then
				d.Material = Enum.Material.SmoothPlastic
				d.Color = PLAIN[name]
			elseif d.Name:match("_Neon$") then
				d.Material = Enum.Material.Neon
				d.Color = NEON
			else
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.new(1, 1, 1)
			end
			if d.Name:match("_Rotor$") then
				rotor = d
			end
			d.Parent = m
			parts += 1
		end
	end
	container:Destroy()
	local cf, size = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	m:PivotTo(CFrame.new())
	if rotor then
		local r = Instance.new("Model")
		r.Name = "Rotor"
		r.WorldPivot = CFrame.new(rotor.Position - Vector3.new(0, ROTOR_HUB_BELOW, 0))
		rotor.Parent = r
		r:SetAttribute("SpinAxis", "Z")
		r:SetAttribute("SpinSpeed", 70)
		r.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		r.Parent = m
	end
	local old = kit:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.Parent = kit
	table.insert(report, `{m.Name}: {parts} meshes, {math.floor(size.Y * 10) / 10} studs tall`)
end
return table.concat(report, "\n")
