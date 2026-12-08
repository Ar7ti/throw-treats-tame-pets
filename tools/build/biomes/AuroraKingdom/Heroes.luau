-- Aurora Kingdom (zone 19) hero models: the Blender stud-style meshes with baked soft moonlight
-- (assets/biomes/AuroraKingdom/heroes.py -> build/biomes/AuroraKingdom/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.AuroraKingdom.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- pivot at the bottom centre. Mesh groups (heroes.py): *Neon<L> -> Neon in the colour of letter L (W warm gold, A aurora
-- green, C cyan, V violet, P pink); *_Crown (+ *_CrownNeon<L>) -> its own Model "Crown" (the castle's rainbow crown,
-- pivot at its centre: Build.luau turns it). Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "AuroraKingdom")

local HEROES = {
	AuroraCastle = 84766299388298,
	IceDragon = 89267904227743,
	RoyalSleigh = 127116938874779,
	IceKnight = 97395765014391,
}
local NEON = {
	W = Color3.fromRGB(255, 214, 120),
	A = Color3.fromRGB(90, 255, 170),
	C = Color3.fromRGB(100, 236, 255),
	V = Color3.fromRGB(176, 120, 255),
	P = Color3.fromRGB(255, 120, 210),
}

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
			local letter = grp:match("Neon(%u)$")
			if letter then
				d.Material = Enum.Material.Neon
				d.Color = NEON[letter] or NEON.W
				d.Name = "Glow"
			else
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.new(1, 1, 1)
			end
			local base = grp:gsub("Neon%u$", "")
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
	for gname, list in pairs(groups) do
		local g = Instance.new("Model")
		g.Name = gname
		for _, d in ipairs(list) do
			d.Parent = g
		end
		g.WorldPivot = CFrame.new((g:GetBoundingBox()).Position)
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
		) / 10}`
	)
end
return table.concat(report, "\n")
