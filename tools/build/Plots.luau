--!nocheck
-- tools/build/Plots.luau — rebuilds the lobby plots, their stations, the snowy lobby floor and snow-coloured walls (Throw Treats, 2026-11-21).
-- Run in the Edit datamodel (studio_mcp.py luau / execute_luau). Idempotent: replaces what it built before.
--
-- Contract (read by Services/PlotService and Controllers/PlotPets):
-- workspace.Map.Plots.Plot1..5 Model, attrs PlotIndex = n, Owner = 0, OwnerName = "", PetsJson = "{}"
-- Base Part, invisible, the walkable rectangle; its top face is the floor height
-- Pads.Pad1..12 invisible slot markers, attrs SlotIndex, Locked (slot > Config/Plot.StartSlots)
-- OwnerSign invisible anchor over the plot centre for the owner billboard (avatar, name, $/s)
-- Station in front of the plot, shown ONLY to the plot owner (client hides the others):
-- Ring (dashed circle, stand here to train), Equipment (anchor: the bought dumbbell tier model goes here),
-- BuyPad (yellow pad: buy the next tier), PriceAnchor (billboard: price, +power / rep)
-- ReplicatedStorage.Assets.Stations.Tier1..5 dumbbell models (Wood, Ice, Crystal, Gold, Rainbow),
-- PrimaryPart = Root at the floor centre; clone and PivotTo(Station.Equipment.CFrame).
-- workspace.Map.Ground snow checker floor of the lobby; the template grass goes to
-- ServerStorage._TemplateLobby, the spawn sits 0.1 higher so its top doesn't share the floor plane.
-- Style: stud style (Plastic + Studs on every face), SmoothPlastic only for thin details, Neon only for glow.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GROUND_Y = 2.5 -- lobby floor top
local PLOT_SIZE = 45
-- 5 plots exactly on the template lobby spots; entrance faces -Z
local PLOT_CENTERS = {
	Vector2.new(1, 22.5),
	Vector2.new(-50, 23.5),
	Vector2.new(50, 22.5),
	Vector2.new(100, 22.5),
	Vector2.new(-100, 22.5),
} -- (x, z), Plot1..5 = template plots 1..5
local FLOOR_TOP = GROUND_Y + 0.5
local START_SLOTS = 6

local FACES = { "Top", "Bottom", "Left", "Right", "Front", "Back" }
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function part(parent, name, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts.shape then
		p.Shape = opts.shape
	end
	if opts.neon then
		p.Material = Enum.Material.Neon
	elseif opts.smooth then
		p.Material = Enum.Material.SmoothPlastic
	else
		p.Material = Enum.Material.Plastic
		for _, f in FACES do
			p[f .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	if opts.hidden then
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	if opts.ghost then -- visible but not solid
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	if math.min(size.X, size.Y, size.Z) < 1 then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Palette (bright and saturated: owner wants the high-contrast "brainrot" look)
local SNOW = C(244, 250, 255)
local ICE = C(112, 190, 255)
local SNOW_TILE = C(255, 255, 255)
local CANDY = C(236, 38, 64)
local WHITE = C(255, 255, 255)
local PINE = C(28, 150, 90)
local PINE_DARK = C(18, 112, 70)
local TRUNK = C(122, 74, 40)

-- ---------------------------------------------------------------- dumbbell tiers
local TIERS = {
	{
		name = "Tier1",
		label = "Wood",
		scale = 1.0,
		rack = C(156, 98, 52),
		rackTop = C(120, 72, 36),
		plates = { C(88, 92, 104) },
		handle = C(200, 205, 215),
	},
	{
		name = "Tier2",
		label = "Ice",
		scale = 1.1,
		rack = C(176, 226, 255),
		rackTop = WHITE,
		plates = { C(90, 190, 255) },
		handle = WHITE,
		icicles = true,
	},
	{
		name = "Tier3",
		label = "Crystal",
		scale = 1.2,
		rack = C(104, 60, 190),
		rackTop = C(150, 100, 235),
		plates = { C(200, 120, 255) },
		handle = C(235, 220, 255),
		neonPlates = true,
	},
	{
		name = "Tier4",
		label = "Gold",
		scale = 1.3,
		rack = C(70, 44, 26),
		rackTop = C(255, 196, 36),
		plates = { C(255, 200, 30) },
		handle = C(255, 236, 150),
		shine = true,
	},
	{
		name = "Tier5",
		label = "Rainbow",
		scale = 1.45,
		rack = WHITE,
		rackTop = C(255, 120, 200),
		plates = { C(255, 60, 70), C(255, 160, 40), C(255, 230, 50), C(70, 220, 110), C(60, 150, 255), C(170, 90, 255) },
		handle = WHITE,
		neonPlates = true,
	},
}

local function buildTier(parent, t)
	local m = model(parent, t.name)
	m:SetAttribute("Label", t.label)
	local k = t.scale
	local function v(x, y, z)
		return Vector3.new(x, y, z) * k
	end
	local root = part(m, "Root", Vector3.one * 0.2, CFrame.new(0, 0.1, 0), WHITE, { hidden = true })
	m.PrimaryPart = root
	part(m, "Base", v(7, 0.6, 3.2), CFrame.new(v(0, 0.3, 0)), t.rack)
	for _, s in { -1, 1 } do
		part(m, "Upright", v(0.8, 3.2, 0.8), CFrame.new(v(2.4 * s, 2.2, 0)), t.rack)
		part(m, "Cradle", v(1.4, 0.4, 1.4), CFrame.new(v(2.4 * s, 4.0, 0)), t.rackTop)
	end
	local hy = 4.45
	part(m, "Handle", v(7.6, 0.5, 0.5), CFrame.new(v(0, hy, 0)), t.handle)
	-- plates, inner to outer, each side
	local sizes = { 2.8, 2.4, 2.0 }
	local count = if #t.plates > 1 then 3 else 2
	for _, s in { -1, 1 } do
		local x = 3.0
		for i = 1, count do
			local d = sizes[i]
			local w = 0.55
			local color = t.plates[((i - 1) + (s > 0 and 3 or 0)) % #t.plates + 1]
			part(m, "Plate", v(w, d, d), CFrame.new(v((x + w / 2) * s, hy, 0)), color, { neon = t.neonPlates })
			x += w
		end
		part(m, "Collar", v(0.35, 0.9, 0.9), CFrame.new(v((x + 0.175) * s, hy, 0)), t.handle)
	end
	if t.icicles then
		for _, x in { -1.6, -0.6, 0.6, 1.6 } do
			part(
				m,
				"Icicle",
				v(0.3, 0.7, 0.3),
				CFrame.new(v(x, -0.05, 1.45)) + Vector3.new(0, 0, 0),
				WHITE,
				{ smooth = true }
			)
		end
	end
	if t.shine then
		for _, s in { -1, 1 } do
			part(
				m,
				"Shine",
				v(0.12, 0.9, 0.25),
				CFrame.new(v(3.6 * s, hy + 0.7, -1.38)),
				C(255, 255, 220),
				{ neon = true }
			)
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	return m
end

-- ---------------------------------------------------------------- props
local function pine(parent, at, h)
	local m = model(parent, "Pine")
	part(m, "Trunk", Vector3.new(1.2, 2, 1.2), CFrame.new(at + Vector3.new(0, 1, 0)), TRUNK)
	local y = 2
	local w = 5
	for i = 1, 3 do
		local th = h / 3.4
		part(
			m,
			"Leaves",
			Vector3.new(w, th, w),
			CFrame.new(at + Vector3.new(0, y + th / 2, 0)),
			if i % 2 == 1 then PINE else PINE_DARK
		)
		part(m, "Snow", Vector3.new(w - 1, 0.5, w - 1), CFrame.new(at + Vector3.new(0, y + th + 0.25, 0)), SNOW)
		y += th + 0.5
		w -= 1.4
	end
	part(
		m,
		"Star",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(at + Vector3.new(0, y + 0.4, 0)),
		C(255, 220, 60),
		{ neon = true }
	)
	return m
end

local function candyPillar(parent, at, h)
	local m = model(parent, "CandyPillar")
	part(m, "Pillar", Vector3.new(1.6, h, 1.6), CFrame.new(at + Vector3.new(0, h / 2, 0)), WHITE)
	for y = 0.9, h - 0.6, 1.8 do
		part(m, "Band", Vector3.new(1.8, 0.7, 1.8), CFrame.new(at + Vector3.new(0, y, 0)), CANDY)
	end
	part(
		m,
		"Ball",
		Vector3.new(2.4, 2.4, 2.4),
		CFrame.new(at + Vector3.new(0, h + 1.1, 0)),
		CANDY,
		{ shape = Enum.PartType.Ball }
	)
	return m
end

-- ---------------------------------------------------------------- one plot
-- Station layout. RingRadius must equal Config/Dumbbells.TrainPad.Radius (the server's ring);
-- the ring is wider (was 4.2, 14 dashes of 0.6 x 1.3) with slightly thicker dashes, still made of blocks.
-- Front = how far the ring centre is in front of the plot's fence: far enough for the biggest stand (Cosmic, 5.6
-- studs deep) to stand behind the trainer without touching the fence.
local STATION = {
	Side = 18.5, -- ring centre, studs right of the plot centre
	Front = 7.5,
	RingRadius = 5.6,
	Dashes = 18,
	Dash = Vector3.new(0.8, 0.16, 1.4),
	PadAway = 9, -- buy pad centre, studs from the ring centre towards the plot entrance
}

-- station just in front of the plot's front-right corner (seen from the spawn): ring outside, pad towards the entrance
local function buildStation(plot, cx, PLOT_Z)
	local half = PLOT_SIZE / 2
	local station = model(plot, "Station")
	local sc = Vector3.new(cx + STATION.Side, GROUND_Y, PLOT_Z - half - STATION.Front)
	local ring = model(station, "Ring")
	local R = STATION.RingRadius
	for i = 0, STATION.Dashes - 1 do
		local a = i / STATION.Dashes * math.pi * 2
		local p = sc + Vector3.new(math.cos(a) * R, 0.08, math.sin(a) * R)
		part(
			ring,
			"Dash",
			STATION.Dash,
			CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a))),
			C(30, 90, 235),
			{ smooth = true, ghost = true }
		)
	end
	part(station, "Equipment", Vector3.one * 0.4, CFrame.new(sc + Vector3.new(0, 0.1, 0)), WHITE, { hidden = true })
	local pc = sc + Vector3.new(-STATION.PadAway, 0, 0) -- buy pad, beside the ring
	local pad = model(station, "BuyPad")
	local cyl = CFrame.Angles(0, 0, math.rad(90))
	part(
		pad,
		"Rim",
		Vector3.new(0.4, 5, 5),
		CFrame.new(pc + Vector3.new(0, 0.2, 0)) * cyl,
		C(40, 96, 220),
		{ shape = Enum.PartType.Cylinder }
	)
	part(
		pad,
		"Top",
		Vector3.new(0.5, 4.2, 4.2),
		CFrame.new(pc + Vector3.new(0, 0.3, 0)) * cyl,
		C(255, 212, 36),
		{ shape = Enum.PartType.Cylinder }
	)
	local touch =
		part(pad, "Touch", Vector3.new(4.4, 2, 4.4), CFrame.new(pc + Vector3.new(0, 1, 0)), WHITE, { hidden = true })
	touch.CanTouch = true -- the pad trigger (server checks the owner and the price)
	part(station, "PriceAnchor", Vector3.one * 0.4, CFrame.new(pc + Vector3.new(0, 5.5, 0)), WHITE, { hidden = true })
	return station
end

local function buildPlot(parent, index, cx, PLOT_Z)
	local plot = model(parent, "Plot" .. index)
	plot:SetAttribute("PlotIndex", index)
	plot:SetAttribute("Owner", 0)
	plot:SetAttribute("OwnerName", "")
	plot:SetAttribute("PetsJson", "{}")
	local half = PLOT_SIZE / 2

	local base = part(
		plot,
		"Base",
		Vector3.new(PLOT_SIZE, 1, PLOT_SIZE),
		CFrame.new(cx, FLOOR_TOP - 0.5, PLOT_Z),
		SNOW,
		{ hidden = true }
	)
	plot.PrimaryPart = base

	-- floor: 4 x 4 checker tiles, raised 0.5 above the lobby
	local floor = model(plot, "Floor")
	local tile = PLOT_SIZE / 4
	for i = 0, 3 do
		for j = 0, 3 do
			local x = cx - half + tile * (i + 0.5)
			local z = PLOT_Z - half + tile * (j + 0.5)
			part(
				floor,
				"Tile",
				Vector3.new(tile, 1, tile),
				CFrame.new(x, FLOOR_TOP - 0.5, z),
				if (i + j) % 2 == 0 then SNOW_TILE else ICE
			)
		end
	end

	-- fence: candy posts with snow caps, two white rails; 10-stud entrance in the middle of the front (-Z) side
	local fence = model(plot, "Fence")
	local postH = 3.6
	local gap = 4 -- about half of the entrance width
	local function post(x, z)
		part(fence, "Post", Vector3.new(1.2, postH, 1.2), CFrame.new(x, FLOOR_TOP + postH / 2, z), CANDY)
		part(fence, "Cap", Vector3.new(1.6, 0.7, 1.6), CFrame.new(x, FLOOR_TOP + postH + 0.35, z), SNOW)
	end
	local function rails(a, b) -- along a straight line from a to b (Vector3 on the floor)
		local d = b - a
		local len = d.Magnitude
		local mid = (a + b) / 2
		for _, y in { 1.2, 2.6 } do
			part(
				fence,
				"Rail",
				Vector3.new(0.5, 0.5, len),
				CFrame.lookAt(mid, b) + Vector3.new(0, FLOOR_TOP + y, 0),
				WHITE
			)
		end
	end
	local e = half - 0.6
	local steps = 10
	for s = 0, steps do
		local t = -e + 2 * e * s / steps
		post(cx + t, PLOT_Z + e) -- back
		if s > 0 and s < steps then
			post(cx - e, PLOT_Z + t) -- left
			post(cx + e, PLOT_Z + t) -- right
		end
		if math.abs(t) > gap + 1 then
			post(cx + t, PLOT_Z - e) -- front, skipping the entrance (candy pillars stand at the inner posts)
		end
	end
	rails(Vector3.new(cx - e, 0, PLOT_Z + e), Vector3.new(cx + e, 0, PLOT_Z + e))
	rails(Vector3.new(cx - e, 0, PLOT_Z - e), Vector3.new(cx - e, 0, PLOT_Z + e))
	rails(Vector3.new(cx + e, 0, PLOT_Z - e), Vector3.new(cx + e, 0, PLOT_Z + e))
	local lastFront = -e + 2 * e * math.floor(steps / 2 - 1) / steps -- last post left of the entrance
	rails(Vector3.new(cx - e, 0, PLOT_Z - e), Vector3.new(cx + lastFront, 0, PLOT_Z - e))
	rails(Vector3.new(cx - lastFront, 0, PLOT_Z - e), Vector3.new(cx + e, 0, PLOT_Z - e))
	-- entrance: two candy pillars
	candyPillar(fence, Vector3.new(cx + lastFront, FLOOR_TOP, PLOT_Z - e), 7)
	candyPillar(fence, Vector3.new(cx - lastFront, FLOOR_TOP, PLOT_Z - e), 7)

	-- two pines behind the back corners
	pine(plot, Vector3.new(cx - half + 3, GROUND_Y, PLOT_Z + half + 3.5), 9)
	pine(plot, Vector3.new(cx + half - 3, GROUND_Y, PLOT_Z + half + 3.5), 9)

	-- slot pads: 4 columns x 3 rows inside the fence (invisible markers, pets wander from them)
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = plot
	local n = 0
	for row = 0, 2 do
		for col = 0, 3 do
			n += 1
			local x = cx + (col - 1.5) * 9
			local z = PLOT_Z + (row - 1) * 10
			local pad = part(
				pads,
				"Pad" .. n,
				Vector3.new(2, 0.2, 2),
				CFrame.new(x, FLOOR_TOP + 0.1, z),
				WHITE,
				{ hidden = true }
			)
			pad:SetAttribute("SlotIndex", n)
			pad:SetAttribute("Locked", n > START_SLOTS)
		end
	end

	part(plot, "OwnerSign", Vector3.one, CFrame.new(cx, FLOOR_TOP + 14, PLOT_Z), WHITE, { hidden = true })

	buildStation(plot, cx, PLOT_Z)
	return plot
end

-- ---------------------------------------------------------------- lobby snow floor
local function buildGround(parent)
	local g = model(parent, "Ground")
	local size = 10
	for x = -125, 115, size do
		for z = -39.5, 90.5, size do -- starts at the throw-line platform's back edge (no shared top faces)
			local i, j = (x + 125) / size, (z + 39.5) / size
			part(
				g,
				"Snow",
				Vector3.new(size, 3, size),
				CFrame.new(x + size / 2, GROUND_Y - 1.5, z + size / 2),
				if (i + j) % 2 == 0 then C(226, 238, 252) else C(198, 220, 246)
			)
		end
		task.wait()
	end
	return g
end

-- lobby walls in snow colours: template textures parked per wall, grass tops -> snow, dirt -> ice rock
local function snowWalls(backup)
	local walls = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("Walls")
	if not walls then
		return
	end
	local parked = backup:FindFirstChild("WallTextures") or Instance.new("Folder")
	parked.Name = "WallTextures"
	parked.Parent = backup
	local rock = { C(104, 140, 200), C(88, 122, 184) }
	local i = 0
	for _, w in walls:GetDescendants() do
		if w:IsA("BasePart") then
			i += 1
			local holder
			for _, t in w:GetChildren() do
				if t:IsA("Texture") or t:IsA("Decal") then
					if not holder then
						holder = Instance.new("ObjectValue")
						holder.Name = ("Wall%02d"):format(i)
						holder.Value = w
						holder.Parent = parked
					end
					t.Parent = holder
				end
			end
			if w.BrickColor.Name == "Lime green" then
				w.Color = C(246, 251, 255)
			elseif w.BrickColor.Name == "Dark orange" then
				w.Color = rock[i % 2 + 1]
			end
			w.Material = Enum.Material.Plastic
			for _, f in FACES do
				w[f .. "Surface"] = Enum.SurfaceType.Studs
			end
		end
	end
end

-- ---------------------------------------------------------------- run
local map = workspace:FindFirstChild("Map") or Instance.new("Folder")
map.Name = "Map"
map.Parent = workspace

-- Stations only (#73): set ServerStorage attribute PlotsBuildOnly = "Stations" before running to rebuild just
-- Map.Plots.Plot<N>.Station (ring, Equipment, BuyPad, PriceAnchor) of the plots that exist, and nothing else: the
-- owner's map, the plots, the ground and the assets stay exactly as they are. The attribute is cleared afterwards.
if ServerStorage:GetAttribute("PlotsBuildOnly") == "Stations" then
	ServerStorage:SetAttribute("PlotsBuildOnly", nil)
	local existing = map:FindFirstChild("Plots")
	if not existing then
		return "stations only: Map.Plots is missing, nothing built"
	end
	local built = {}
	for i, c in PLOT_CENTERS do
		local plot = existing:FindFirstChild("Plot" .. i)
		if plot then
			local old = plot:FindFirstChild("Station")
			if old then
				old:Destroy()
			end
			buildStation(plot, c.X, c.Y)
			table.insert(built, plot.Name)
		end
	end
	return ("stations only: rebuilt %s (ring radius %.1f, %d dashes)"):format(
		table.concat(built, ", "),
		STATION.RingRadius,
		STATION.Dashes
	)
end
for _, name in { "Plots", "Ground" } do
	local old = map:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local oldStations = assets:FindFirstChild("Stations")
if oldStations then
	oldStations:Destroy()
end
local stations = Instance.new("Folder")
stations.Name = "Stations"
for _, t in TIERS do
	buildTier(stations, t)
end
stations.Parent = assets

-- the template plots and grass (replaced by these) go to ServerStorage; the walls get snow colours
local backup = ServerStorage:FindFirstChild("_TemplateLobby") or Instance.new("Folder")
backup.Name = "_TemplateLobby"
backup.Parent = ServerStorage
local templatePlots = workspace:FindFirstChild("Plots")
if templatePlots then
	templatePlots.Parent = backup
end
local lobby = workspace:FindFirstChild("Lobby")
local grass = lobby and lobby:FindFirstChild("Grass")
if grass then
	grass.Parent = backup
end
local spawnLocation = lobby and lobby:FindFirstChild("SpawnLocation")
if spawnLocation and math.abs(spawnLocation.Position.Y + spawnLocation.Size.Y / 2 - GROUND_Y) < 0.01 then
	spawnLocation.Position += Vector3.new(0, 0.1, 0)
end
buildGround(map)
snowWalls(backup)
local plots = Instance.new("Folder")
plots.Name = "Plots"
plots.Parent = map
for i, c in PLOT_CENTERS do
	local holder = Instance.new("Folder") -- build off the DataModel, then parent once per plot
	local p = buildPlot(holder, i, c.X, c.Y)
	p.Parent = plots
	holder:Destroy()
	task.wait()
end

-- stations show Tier1 in the editor preview only (the client places the owner's tier in play)
return ("plots %d, station tiers %d"):format(#plots:GetChildren(), #stations:GetChildren())
