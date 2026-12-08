-- Frozen Harbor (zone 16) hero models: the Blender stud-style meshes with baked soft light
-- (assets/biomes/FrozenHarbor/heroes.py -> build/biomes/FrozenHarbor/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.FrozenHarbor.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- the *_Neon mesh switched to Neon, pivot at the bottom centre. The lighthouse's *_Beam mesh (two light cones) becomes
-- its own Model "Beam": Neon, mostly transparent, pivot on the lamp (50.1 studs over the base at scale 1), turned by the
-- client (tag StormSpin). Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "FrozenHarbor")

local HEROES = {
	FrozenShip = 72941116798498,
	Lighthouse = 72198076172018,
	Narwhal = 74295982477359,
	FisherBear = 117073206839233,
}
local NEON = Color3.fromRGB(255, 214, 110)
local BEAM = Color3.fromRGB(255, 196, 118)
local LAMP_HEIGHT = 50.1 -- heroes.py META Lighthouse.lamp_blender z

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
	local beam = nil
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d.Name:match("_Beam$") then
				d.Material = Enum.Material.Neon
				d.Color = BEAM
				d.Transparency = 0.86
				beam = d
			elseif d.Name:match("_Neon$") then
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
	local bottom = cf.Position.Y - size.Y / 2
	m.WorldPivot = CFrame.new(cf.Position.X, bottom, cf.Position.Z)
	if beam then
		-- the beams are symmetric around the tower axis: their box centre is on it; the pivot sits on the lamp
		m.WorldPivot = CFrame.new(beam.Position.X, bottom, beam.Position.Z)
		local r = Instance.new("Model")
		r.Name = "Beam"
		r.WorldPivot = CFrame.new(beam.Position.X, bottom + LAMP_HEIGHT, beam.Position.Z)
		beam.Parent = r
		r.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		r.Parent = m
	end
	m:PivotTo(CFrame.new())
	local old = kit:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.Parent = kit
	table.insert(
		report,
		`{m.Name}: {parts} meshes, size {math.floor(size.X * 10) / 10} x {math.floor(size.Y * 10) / 10} x {math.floor(
			size.Z * 10
		) / 10}`
	)
end
return table.concat(report, "\n")
