-- North Pole Lab (zone 17) hero models: the Blender stud-style meshes with baked soft light
-- (assets/biomes/NorthPoleLab/heroes.py -> build/biomes/NorthPoleLab/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.NorthPoleLab.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- pivot at the bottom centre. Mesh groups (heroes.py): *_Neon -> Neon green; *_Glass -> Glass, see-through;
-- *_Liquid -> Neon green, mostly transparent; *_Rotor (+ *_RotorNeon) -> its own Model "Rotor" (the radar dish head,
-- pivot on the turntable axis, turned by the client: tag StormSpin); *_Spec (+ *_SpecNeon) -> its own Model "Spec"
-- (the frozen mammoth, pivot at its centre, bobbed by the client: tag StormBob). Hero_SnowCannon gets an invisible
-- part "Muzzle" at the nozzle ring (the snow emitter, it swings with the cannon). Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "NorthPoleLab")

local HEROES = {
	AuroraCoil = 89964873290936,
	RadarDish = 108660311166993,
	SnowCannon = 115962309092715,
	SpecimenTank = 84027006155641,
}
-- points from heroes.py META, as offsets from the model's bottom centre at scale 1 (Blender x, z, y -> Roblox x, y, z;
-- the importer turns Blender -Y into Roblox -Z)
local AXIS = {
	RadarDish = Vector3.new(0, 19.4, 2.99), -- turntable axis (META axis_blender, bbox centre y -2.99)
}
local POINT = {
	SnowCannon = { Muzzle = Vector3.new(0, 9.81, -8.41) }, -- META muzzle_blender
	AuroraCoil = { Top = Vector3.new(0, 50.5, 0) }, -- the toroid centre (META top_blender)
}
local SPEC = Vector3.new(0, 11.6, 0) -- SpecimenTank: the mammoth's centre (META spec_centre_blender)
local NEON = Color3.fromRGB(48, 255, 110)
local GLASS = Color3.fromRGB(210, 240, 236)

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
	local groups = { Rotor = {}, Spec = {} }
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			local grp = d.Name:match("_(%a+)$") or "Body"
			if grp:match("Neon$") then
				d.Material = Enum.Material.Neon
				d.Color = NEON
			elseif grp == "Glass" then
				d.Material = Enum.Material.Glass
				d.Color = GLASS
				d.Transparency = 0.55
			elseif grp == "Liquid" then
				d.Material = Enum.Material.Neon
				d.Color = NEON
				d.Transparency = 0.78
			else
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.new(1, 1, 1)
			end
			local base = grp:gsub("Neon$", "")
			if groups[base] then
				table.insert(groups[base], d)
			end
			d.Parent = m
			parts += 1
		end
	end
	container:Destroy()
	local cf, size = m:GetBoundingBox()
	local foot = CFrame.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
	m.WorldPivot = foot
	local probe = {}
	for gname, list in pairs(groups) do
		if #list > 0 then
			local g = Instance.new("Model")
			g.Name = gname
			for _, d in ipairs(list) do
				d.Parent = g
			end
			local gcf = g:GetBoundingBox()
			table.insert(probe, `{gname} centre offset {tostring(gcf.Position - foot.Position)}`)
			if gname == "Rotor" then
				g.WorldPivot = foot * CFrame.new(AXIS[name])
			else
				g.WorldPivot = foot * CFrame.new(SPEC)
			end
			g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			g.Parent = m
		end
	end
	for pname, offset in pairs(POINT[name] or {}) do
		local p = Instance.new("Part")
		p.Name = pname
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = foot * CFrame.new(offset)
		p.Parent = m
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
		) / 10} {table.concat(probe, "; ")}`
	)
end
return table.concat(report, "\n")
