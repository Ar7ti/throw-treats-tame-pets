--!strict
-- Grey CONTRACT greybox (the owner builds the real map; everything works only through
-- the names/attributes below, so his map can replace this one). Idempotent: deletes and rebuilds workspace.Map
-- only. Brick rule (invariant 8): Plastic, Studs on all faces, CastShadow = false.
-- Run in Edit mode after tools/studio/sync.sh (Config must be in the place):
-- py -I tools/studio/studio_mcp.py luau tools/build/Map.luau
--
-- Contract (gameplay code finds things ONLY through these):
-- Map.ThrowOrigin Part; distance = (pos - ThrowOrigin.Position):Dot(ThrowOrigin.CFrame.LookVector) (+Z)
-- Map.Lane lane floor segments (Lane1..N), top surface at Y = LANE_TOP
-- Map.Zones.Zone<i> Model, attrs ZoneIndex, ZoneId, From, To (last: To = LaneLength, OpenEnded = true);
-- Band part at the zone start + Sign (SurfaceGui) beside the lane
-- Map.Plots.Plot<i> Model, attrs PlotIndex, Owner (0 = free, UserId when claimed); Base part, Fence,
-- Pads.Pad<k> parts with attrs SlotIndex, Locked (k > Config.Plot.StartSlots)
-- Map.Spawn.SpawnLocation SpawnLocation behind the throw line
-- Map.Treadmills.Treadmill<t> Model, attr Tier (Config.Treadmills index), TreadmillId; parts Belt (stand here), Sign
-- Map.Shops.TreatShop / EggShop Model, attr Shop; parts Pad (touch / proximity area), Sign
-- Map.SnowflakeLane Part (invisible, CanCollide false) marking the flight corridor for golden snowflakes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Zones = require(Config:WaitForChild("Zones")) :: any
local Plot = require(Config:WaitForChild("Plot")) :: any
local Treadmills = require(Config:WaitForChild("Treadmills")) :: any

local started = os.clock()

local LANE_WIDTH = 120
local LANE_TOP = 0
local LANE_LENGTH = Zones.LaneLength
local SEGMENT = 500
local PLOT_SIZE = 60
local PLOT_X = 130
local PLOT_ROWS_Z = { -70, -150, -230 }
local PAD_SIZE = 8

local COLORS = {
	Ground = Color3.fromRGB(226, 234, 244),
	Lane = Color3.fromRGB(200, 210, 222),
	Origin = Color3.fromRGB(255, 92, 92),
	Plot = Color3.fromRGB(190, 200, 212),
	Fence = Color3.fromRGB(150, 160, 175),
	Pad = Color3.fromRGB(140, 200, 160),
	PadLocked = Color3.fromRGB(150, 156, 168),
	Treadmill = Color3.fromRGB(110, 118, 132),
	Shop = Color3.fromRGB(176, 186, 200),
	Sign = Color3.fromRGB(250, 250, 250),
}

local old = workspace:FindFirstChild("Map")
if old then
	old:Destroy()
end

-- The template Baseplate/SpawnLocation would overlap the map: park them in ServerStorage (reversible).
local parked = ServerStorage:FindFirstChild("ParkedByMapBuild") or Instance.new("Folder")
parked.Name = "ParkedByMapBuild"
parked.Parent = ServerStorage
for _, name in { "Baseplate", "SpawnLocation" } do
	local default = workspace:FindFirstChild(name)
	if default and default:IsA("BasePart") then
		default.Parent = parked
	end
end

local partCount = 0

local function brick(props: { [string]: any }, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Material = Enum.Material.Plastic
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Studs
	part.FrontSurface = Enum.SurfaceType.Studs
	part.BackSurface = Enum.SurfaceType.Studs
	part.LeftSurface = Enum.SurfaceType.Studs
	part.RightSurface = Enum.SurfaceType.Studs
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	partCount += 1
	return part
end

local function folder(name: string, parent: Instance, className: string?): Instance
	local f = Instance.new(className or "Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- A sign board whose readable face looks toward -Z (back at the thrower) unless rotated.
local function sign(parent: Instance, text: string, cframe: CFrame, size: Vector2, color: Color3?): Part
	local board = brick({
		Name = "Sign",
		Size = Vector3.new(size.X, size.Y, 1),
		CFrame = cframe,
		Color = color or COLORS.Sign,
	}, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 20
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(30, 40, 60)
	label.Text = text
	label.Parent = gui
	return board
end

local map = Instance.new("Model")
map.Name = "Map"
map:SetAttribute("Greybox", true)

-- Throw origin: the red line players throw from, looking down +Z.
local origin = brick({
	Name = "ThrowOrigin",
	Size = Vector3.new(LANE_WIDTH, 1, 2),
	CFrame = CFrame.lookAt(Vector3.new(0, LANE_TOP + 0.5, 0), Vector3.new(0, LANE_TOP + 0.5, 1)),
	Color = COLORS.Origin,
}, map)
origin:SetAttribute("LaneLength", LANE_LENGTH)

-- Ground around spawn / plots, then the lane in segments (a part is at most 2048 studs).
brick({
	Name = "Ground",
	Size = Vector3.new(2 * PLOT_X + PLOT_SIZE + 80, 2, 340),
	CFrame = CFrame.new(0, LANE_TOP - 1, -170),
	Color = COLORS.Ground,
}, map)
local lane = folder("Lane", map)
local segments = math.ceil(LANE_LENGTH / SEGMENT)
for i = 1, segments do
	brick({
		Name = "Lane" .. i,
		Size = Vector3.new(LANE_WIDTH, 2, SEGMENT),
		CFrame = CFrame.new(0, LANE_TOP - 1, (i - 0.5) * SEGMENT),
		Color = if i % 2 == 0 then COLORS.Lane else COLORS.Ground,
	}, lane)
end

-- Zone bands + signs from Config.Zones.
local zones = folder("Zones", map)
for _, zone in Zones.List do
	local model = folder("Zone" .. zone.Index, zones, "Model")
	local to = math.min(zone.To, LANE_LENGTH)
	model:SetAttribute("ZoneIndex", zone.Index)
	model:SetAttribute("ZoneId", zone.Id)
	model:SetAttribute("From", zone.From)
	model:SetAttribute("To", to)
	model:SetAttribute("OpenEnded", zone.To == math.huge)
	local color = Color3.fromHex(zone.Color)
	brick({
		Name = "Band",
		Size = Vector3.new(LANE_WIDTH, 0.4, 6),
		CFrame = CFrame.new(0, LANE_TOP + 0.2, math.max(zone.From, 3)),
		Color = color,
		CanCollide = false,
	}, model)
	local range = if zone.To == math.huge then `{zone.From}+` else `{zone.From}-{zone.To}`
	for _, side in { -1, 1 } do
		sign(
			model,
			`ZONE {zone.Index}\n{zone.Name}\n{range} studs`,
			CFrame.new(side * (LANE_WIDTH / 2 + 12), LANE_TOP + 14, math.max(zone.From, 3)),
			Vector2.new(22, 14),
			color
		)
	end
end

-- Flight corridor for golden snowflakes (server places flakes inside it).
brick({
	Name = "SnowflakeLane",
	Size = Vector3.new(LANE_WIDTH, 300, LANE_LENGTH),
	CFrame = CFrame.new(0, LANE_TOP + 150, LANE_LENGTH / 2),
	Transparency = 1,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
}, map)

-- Spawn behind the throw line.
local spawnFolder = folder("Spawn", map)
local spawn = Instance.new("SpawnLocation")
spawn.Name = "SpawnLocation"
spawn.Anchored = true
spawn.Size = Vector3.new(12, 1, 12)
spawn.CFrame = CFrame.lookAt(Vector3.new(0, LANE_TOP + 0.5, -30), Vector3.new(0, LANE_TOP + 0.5, 0))
spawn.Material = Enum.Material.Plastic
spawn.TopSurface = Enum.SurfaceType.Studs
spawn.CastShadow = false
spawn.Color = Color3.fromRGB(120, 200, 255)
spawn.Duration = 0
spawn.Parent = spawnFolder
partCount += 1

-- Plots: 3 left, 3 right, fenced, with a grid of slot pads (MaxSlots; first StartSlots unlocked).
local plots = folder("Plots", map)
for index = 1, Plot.PlotCount do
	local side = if index % 2 == 1 then -1 else 1
	local row = math.ceil(index / 2)
	local center = Vector3.new(side * PLOT_X, LANE_TOP, PLOT_ROWS_Z[row])
	local model = folder("Plot" .. index, plots, "Model")
	model:SetAttribute("PlotIndex", index)
	model:SetAttribute("Owner", 0)
	brick({
		Name = "Base",
		Size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE),
		CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0)),
		Color = COLORS.Plot,
	}, model)
	local fence = folder("Fence", model)
	local half = PLOT_SIZE / 2
	-- Fence with a gate gap on the side facing the lane.
	for _, spec in
		{
			{ Vector3.new(0, 0, -half), Vector3.new(PLOT_SIZE, 4, 1) },
			{ Vector3.new(0, 0, half), Vector3.new(PLOT_SIZE, 4, 1) },
			{ Vector3.new(side * half, 0, 0), Vector3.new(1, 4, PLOT_SIZE) },
			{ Vector3.new(-side * half, 0, -half / 2 - 5), Vector3.new(1, 4, half - 10) },
			{ Vector3.new(-side * half, 0, half / 2 + 5), Vector3.new(1, 4, half - 10) },
		}
	do
		brick({
			Name = "Rail",
			Size = spec[2],
			CFrame = CFrame.new(center + spec[1] + Vector3.new(0, 3, 0)),
			Color = COLORS.Fence,
		}, fence)
	end
	local pads = folder("Pads", model)
	local columns = 4
	for slot = 1, Plot.MaxSlots do
		local col = (slot - 1) % columns
		local rowIndex = math.floor((slot - 1) / columns)
		local offset = Vector3.new((col - (columns - 1) / 2) * 12, 1.1, (rowIndex - 1) * 14)
		local locked = slot > Plot.StartSlots
		local pad = brick({
			Name = "Pad" .. slot,
			Size = Vector3.new(PAD_SIZE, 0.4, PAD_SIZE),
			CFrame = CFrame.new(center + offset),
			Color = if locked then COLORS.PadLocked else COLORS.Pad,
			CanCollide = false,
		}, pads)
		pad:SetAttribute("SlotIndex", slot)
		pad:SetAttribute("Locked", locked)
	end
	sign(
		model,
		`PLOT {index}`,
		CFrame.new(center + Vector3.new(0, 9, -half - 1)) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(16, 5)
	)
end

-- Treadmills: one placeholder per tier in a row behind the spawn.
local treadmills = folder("Treadmills", map)
for tier, treadmill in Treadmills.List do
	local x = (tier - (#Treadmills.List + 1) / 2) * 16
	local model = folder("Treadmill" .. tier, treadmills, "Model")
	model:SetAttribute("Tier", tier)
	model:SetAttribute("TreadmillId", treadmill.Id)
	brick({
		Name = "Frame",
		Size = Vector3.new(10, 1, 16),
		CFrame = CFrame.new(x, LANE_TOP + 0.5, -110),
		Color = COLORS.Treadmill,
	}, model)
	brick({
		Name = "Belt",
		Size = Vector3.new(6, 0.4, 13),
		CFrame = CFrame.new(x, LANE_TOP + 1.2, -110),
		Color = Color3.fromHex(treadmill.Color),
	}, model)
	sign(
		model,
		`{treadmill.Name}\n${treadmill.Price}`,
		CFrame.new(x, LANE_TOP + 7, -119) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(10, 5)
	)
end

-- Shops: treat shop and egg shop pads near the spawn.
local shops = folder("Shops", map)
for _, spec in { { "TreatShop", "TREATS", -36 }, { "EggShop", "EGGS", 36 } } do
	local model = folder(spec[1], shops, "Model")
	model:SetAttribute("Shop", spec[1])
	brick({
		Name = "Pad",
		Size = Vector3.new(14, 0.6, 14),
		CFrame = CFrame.new(spec[3], LANE_TOP + 0.3, -50),
		Color = COLORS.Shop,
	}, model)
	sign(model, spec[2], CFrame.new(spec[3], LANE_TOP + 10, -58) * CFrame.Angles(0, math.pi, 0), Vector2.new(14, 5))
end

map.Parent = workspace
return string.format("Map rebuilt: %d parts in %.2f s", partCount, os.clock() - started)
