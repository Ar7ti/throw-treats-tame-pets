-- Toy Factory (zone 15) hero models: the Blender stud-style meshes with baked soft light
-- (assets/biomes/ToyFactory/heroes.py -> build/biomes/ToyFactory/<Name>/<Name>.glb, uploaded once as Model assets)
-- loaded by id into ServerStorage.MapKit.ToyFactory.Hero_<Name>: anchored, no collisions / touch / query / shadows,
-- the *_Neon mesh switched to Neon, pivot at the bottom centre. A *_Rotor mesh becomes its own Model "Rotor" (spun on
-- the client, tag StormSpin): the pyramid's tiers + propeller turn around the vertical axis of its base, the robot's
-- wind-up key around its own shaft. Run in Studio Edit mode.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "ToyFactory")

local HEROES = {
	ToyPyramid = 107563258862255,
	Nutcracker = 74193242472877,
	WindUpRobot = 82847625778892,
	RockingHorse = 102441375646926,
}
local NEON = Color3.fromRGB(255, 212, 96)
-- rotor spin: axis in the rotor's own frame + speed (deg/s)
local ROTOR = {
	ToyPyramid = { axis = "Y", speed = 22 },
	WindUpRobot = { axis = "Z", speed = 160 },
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
	local rotor, body = nil, nil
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
			if d.Name:match("_Rotor$") then
				rotor = d
			elseif d.Name:match("_Body$") then
				body = d
			end
			d.Parent = m
			parts += 1
		end
	end
	container:Destroy()
	local cf, size = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(cf.Position - Vector3.new(0, size.Y / 2, 0))
	m:PivotTo(CFrame.new())
	local note = ""
	if rotor and ROTOR[name] then
		local r = Instance.new("Model")
		r.Name = "Rotor"
		-- the pyramid turns around its base's centre line; the key around its own bounding-box centre (symmetric)
		local at = rotor.Position
		if name == "ToyPyramid" and body then
			at = Vector3.new(body.Position.X, rotor.Position.Y, body.Position.Z)
		end
		r.WorldPivot = CFrame.new(at)
		rotor.Parent = r
		r:SetAttribute("SpinAxis", ROTOR[name].axis)
		r:SetAttribute("SpinSpeed", ROTOR[name].speed)
		r.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		r.Parent = m
		if body then
			local off = rotor.Position - body.Position
			note = (" rotor offset (%.1f, %.1f, %.1f)"):format(off.X, off.Y, off.Z)
		end
	end
	local old = kit:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.Parent = kit
	table.insert(
		report,
		`{m.Name}: {parts} meshes, size {math.floor(size.X * 10) / 10} x {math.floor(size.Y * 10) / 10} x {math.floor(
			size.Z * 10
		) / 10}{note}`
	)
end
return table.concat(report, "\n")
