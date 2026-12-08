-- Snow Carnival (zone 18) hero models: the Blender stud-style meshes with baked soft light
-- (assets/biomes/SnowCarnival/heroes.py -> build/biomes/SnowCarnival/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.SnowCarnival.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- pivot at the bottom centre. Mesh groups (heroes.py): *Neon -> Neon (warm gold; the wheel's rim rings pink);
-- *_Hub (+ *_HubNeon) -> its own Model "Hub" (the turning wheel / carousel top; pivot on the turning axis: the giant
-- wheel turns round its pivot's Z, the carousel round its Y); *_CabinA..C -> Models "CabinA".."CabinC" (pivot = the
-- hanging point on the wheel's bottom bar); *_RiderA..C -> Models "RiderA".."RiderC" (the carousel animals, pivot on
-- their pole). Build.luau clones the cabins / riders round the wheel / poles and tags the whole thing StormOrbit.
-- Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "SnowCarnival")

local HEROES = {
	FerrisWheel = 125049260297341,
	Carousel = 73423479877990,
	CircusTent = 128929222238330,
}
-- points from heroes.py META as offsets from the model's bottom centre at scale 1 (Blender x, z, y -> Roblox x, y, z;
-- the bounding-box centre is at Blender y -1.15 for the wheel and -1.02 for the carousel, meta.json min / max)
local PIVOT = {
	FerrisWheel = {
		Hub = Vector3.new(0, 40, 1.15), -- the axle (META axle_blender)
		Cabin = Vector3.new(0, 13, 1.15), -- the bottom bar's hanging point (META cabin_hang_blender)
	},
	Carousel = {
		Hub = Vector3.new(0, 0, 1.02), -- the centre column axis
		Rider = Vector3.new(-9.5, 6.6, 1.02), -- the riders' pole at angle 0 (META rider_blender; Blender +X = Roblox -X)
	},
}
local GOLD = Color3.fromRGB(255, 210, 120)
local PINK = Color3.fromRGB(255, 120, 205)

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
	local groups = {}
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
				d.Color = if grp == "HubNeon" and name == "FerrisWheel" then PINK else GOLD
				d.Name = "Glow"
			else
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.new(1, 1, 1)
			end
			local base = grp:gsub("Neon$", "")
			if base ~= "Body" and base ~= "" then
				groups[base] = groups[base] or {}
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
		local g = Instance.new("Model")
		g.Name = gname
		for _, d in ipairs(list) do
			d.Parent = g
		end
		local gcf = g:GetBoundingBox()
		table.insert(probe, `{gname} centre {tostring(gcf.Position - foot.Position)}`)
		local pv = PIVOT[name] or {}
		local offset = pv[gname] or pv[gname:gsub("%u$", "")] or (gcf.Position - foot.Position)
		g.WorldPivot = foot * CFrame.new(offset)
		g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		g.Parent = m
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
