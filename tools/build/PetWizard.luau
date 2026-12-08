--!nocheck
-- tools/build/PetWizard.luau — builds Frosty the Pet Wizard: a brick snowman wizard (pointy purple
-- hat with stars, striped scarf, stick arms, a staff with a glowing orb) on a small icy stand with a PET WIZARD sign.
-- Run in the Edit datamodel after the code is synced (Config/PetWizard must be in the place):
-- py -I tools/studio/studio_mcp.py luau tools/build/PetWizard.luau
-- Idempotent: replaces only workspace.<Config/PetWizard.Model>. Nothing else in the place is changed.
--
-- Where: the first Config/PetWizard.Spots entry (lobby x, z) whose clearance box (Clearance.Size x Clearance.Height,
-- from Clearance.Lift over the floor found by a ray) holds nothing but floor, and that is at least SpawnGap studs
-- from every SpawnLocation. Parts bigger than IgnoreLargerThan on an axis (lane corridors, zone volumes) and parts
-- whose top is under the box (floor tiles) do not count. He faces the nearest SpawnLocation (else -Z). The returned
-- text names the spot and what blocked the spots before it (attribute Avoided on the model too).
--
-- Contract (read by Controllers/PetWizard and Services/PetWizard/PetWizard; names from Config/PetWizard):
-- workspace.PetWizard Model, pivot = Frosty's feet on the stand, front (-Z) = where he looks;
-- attrs Spot (index into Spots), Avoided
-- Stand Model: base, top, snow corners, the sign (SurfaceGui "PET WIZARD")
-- Frosty Model, PrimaryPart "Root" (invisible, at his feet): bobbed by the client
-- Head Ball part: the name tag and the speech bubble sit over it
-- Style (invariant 8): Plastic + Studs on every face, CastShadow false; Neon only for the orb and the hat stars.
-- Part budget: ~45 parts, all anchored, CanCollide only on the stand.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InsertService = game:GetService("InsertService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("PetWizard"))

-- Frosty's generated model (Open Cloud Model asset uploaded from build/npc/frosty/Frosty.glb); 0 = the brick fallback
local FROSTY_ASSET = 94806492742398
local FROSTY_HEIGHT = 11.5 -- studs, feet to hat tip (the brick one was ~11.4)
local FROSTY_YAW = 0 -- degrees, so the model's face looks along -Z
local FROSTY_HEAD = 0.6 -- the head centre, as a share of the height
local FACES = { "Top", "Bottom", "Left", "Right", "Front", "Back" }
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local SNOW = C(245, 250, 255)
local SNOW_SHADE = C(214, 232, 250)
local ICE = C(110, 190, 240)
local PURPLE = C(104, 62, 196)
local PURPLE_DARK = C(70, 38, 150)
local GOLD = C(255, 206, 60)
local BLACK = C(28, 30, 40)
local CARROT = C(255, 132, 30)
local RED = C(220, 40, 50)
local WOOD = C(120, 76, 40)
local ORB = C(120, 230, 255)

local function part(parent, name, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = opts.collide == true
	p.CanTouch = false
	p.CastShadow = false
	if opts.shape then
		p.Shape = opts.shape
	end
	if opts.neon then
		p.Material = Enum.Material.Neon
	else
		p.Material = Enum.Material.Plastic
		for _, face in FACES do
			p[face .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	if opts.hidden then
		p.Transparency = 1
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

-- ---------------------------------------------------------------------------------------------------- the spot
local function spawns()
	local out = {}
	for _, item in workspace:GetDescendants() do
		if item:IsA("SpawnLocation") then
			table.insert(out, item.Position)
		end
	end
	return out
end

local function blockersAt(x, z, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), params)
	if not hit then
		return nil, { "no floor" }
	end
	local floor = hit.Position.Y
	local box = Config.Clearance
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	local centre = CFrame.new(x, floor + box.Lift + box.Height / 2, z)
	local blockers = {}
	for _, p in workspace:GetPartBoundsInBox(centre, Vector3.new(box.Size, box.Height, box.Size), overlap) do
		local big = math.max(p.Size.X, p.Size.Y, p.Size.Z) > Config.IgnoreLargerThan
		local top = p.Position.Y + p.Size.Y / 2
		if not p:IsA("Terrain") and not big and top > floor + box.Lift then
			table.insert(blockers, p:GetFullName())
		end
	end
	for _, s in spawns() do
		if Vector2.new(s.X - x, s.Z - z).Magnitude < Config.SpawnGap then
			table.insert(blockers, "SpawnLocation")
		end
	end
	return floor, blockers
end

local old = workspace:FindFirstChild(Config.Model)
if old then
	old:Destroy()
end
local ignore = {}
for _, plr in game:GetService("Players"):GetPlayers() do
	if plr.Character then
		table.insert(ignore, plr.Character)
	end
end

local chosen, floorY, avoided = nil, nil, {}
for index, spot in Config.Spots do
	local floor, blockers = blockersAt(spot[1], spot[2], ignore)
	if floor and #blockers == 0 then
		chosen, floorY = index, floor
		break
	end
	table.insert(
		avoided,
		("#%d (%d, %d): %s"):format(index, spot[1], spot[2], table.concat(blockers, ", ", 1, math.min(3, #blockers)))
	)
end
if not chosen then
	return "PetWizard NOT built: no clear spot. Add a free (x, z) to Config/PetWizard.Spots.\n"
		.. table.concat(avoided, "\n")
end
local spot = Config.Spots[chosen]
local origin = Vector3.new(spot[1], floorY, spot[2])
local look = origin + Vector3.new(0, 0, -1)
local nearest = math.huge
for _, s in spawns() do
	local d = (Vector3.new(s.X, floorY, s.Z) - origin).Magnitude
	if d < nearest and d > 1 then
		nearest = d
		look = Vector3.new(s.X, floorY, s.Z)
	end
end

-- ---------------------------------------------------------------------------------------------------- the model
-- Built at the origin facing -Z, then pivoted into place in one go.
local root = model(nil, Config.Model)
local stand = model(root, "Stand")
local STAND_TOP = 1.6
part(stand, "Base", Vector3.new(10, 1, 10), CFrame.new(0, 0.5, 0), ICE, { collide = true })
part(stand, "Top", Vector3.new(8.4, 0.6, 8.4), CFrame.new(0, 1.3, 0), PURPLE, { collide = true })
for _, corner in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
	-- the snow corner tops sit 0.1 above the purple Top (1.6): equal tops z-fought
	part(stand, "Snow", Vector3.new(1.8, 1.0, 1.8), CFrame.new(corner[1] * 4.2, 1.2, corner[2] * 4.2), SNOW)
	part(
		stand,
		"Star",
		Vector3.new(0.5, 0.5, 0.2),
		CFrame.new(corner[1] * 4.2, 1.9, corner[2] * 4.2) * CFrame.Angles(0, 0, math.rad(45)),
		GOLD,
		{ neon = true }
	)
end
part(stand, "Step", Vector3.new(4, 0.5, 1.6), CFrame.new(0, 0.25, -5.6), SNOW_SHADE, { collide = true })
local sign = part(stand, "Sign", Vector3.new(6.4, 1.8, 0.4), CFrame.new(0, 2.1, -4.9), PURPLE_DARK)
part(stand, "SignTrim", Vector3.new(6.8, 0.3, 0.5), CFrame.new(0, 3.1, -4.9), SNOW)
local gui = Instance.new("SurfaceGui")
gui.Name = "Label"
gui.Face = Enum.NormalId.Front
gui.CanvasSize = Vector2.new(640, 180)
gui.LightInfluence = 0
gui.Parent = sign
local text = Instance.new("TextLabel")
text.Size = UDim2.fromScale(1, 1)
text.BackgroundTransparency = 1
text.Font = Enum.Font.FredokaOne
text.TextScaled = true
text.Text = "PET WIZARD"
text.TextColor3 = GOLD
text.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Thickness = 4
stroke.Color = C(20, 10, 50)
stroke.Parent = text

local y0 = STAND_TOP

-- The old brick snowman: only a fallback while FROSTY_ASSET is 0 or cannot be loaded.
local function brickFrosty(): (Model, BasePart)
	local frosty = model(root, Config.Body)
	local feet = part(frosty, "Root", Vector3.new(1, 0.2, 1), CFrame.new(0, y0 + 0.1, 0), SNOW, { hidden = true })
	frosty.PrimaryPart = feet
	local BALL = Enum.PartType.Ball
	part(frosty, "Bottom", Vector3.new(4.6, 4.6, 4.6), CFrame.new(0, y0 + 2.1, 0), SNOW, { shape = BALL })
	part(frosty, "Middle", Vector3.new(3.5, 3.5, 3.5), CFrame.new(0, y0 + 5.1, 0), SNOW, { shape = BALL })
	part(frosty, Config.Head, Vector3.new(2.7, 2.7, 2.7), CFrame.new(0, y0 + 7.7, 0), SNOW, { shape = BALL })
	-- face (front = -Z)
	for _, side in { -1, 1 } do
		part(frosty, "Eye", Vector3.new(0.4, 0.45, 0.3), CFrame.new(side * 0.5, y0 + 8.05, -1.2), BLACK)
	end
	part(
		frosty,
		"Nose",
		Vector3.new(0.4, 0.4, 1.3),
		CFrame.new(0, y0 + 7.65, -1.75) * CFrame.Angles(math.rad(-6), 0, 0),
		CARROT
	)
	part(frosty, "NoseTip", Vector3.new(0.25, 0.25, 0.4), CFrame.new(0, y0 + 7.6, -2.55), CARROT)
	for i = -2, 2 do
		part(
			frosty,
			"Mouth",
			Vector3.new(0.22, 0.22, 0.2),
			CFrame.new(i * 0.28, y0 + 7.15 + math.abs(i) * 0.1, -1.22),
			BLACK
		)
	end
	for i = 0, 2 do
		part(
			frosty,
			"Button",
			Vector3.new(0.35, 0.35, 0.25),
			CFrame.new(0, y0 + 4.4 + i * 0.6, -1.72 + math.abs(i - 1) * 0.06),
			BLACK
		)
	end
	-- scarf: a striped collar and a hanging tail
	part(frosty, "Scarf", Vector3.new(3, 0.7, 3), CFrame.new(0, y0 + 6.45, 0), RED)
	part(frosty, "ScarfStripe", Vector3.new(3.06, 0.22, 3.06), CFrame.new(0, y0 + 6.45, 0), SNOW)
	part(
		frosty,
		"ScarfTail",
		Vector3.new(0.75, 1.8, 0.3),
		CFrame.new(0.8, y0 + 5.5, -1.62) * CFrame.Angles(0, 0, math.rad(8)),
		RED
	)
	part(
		frosty,
		"ScarfTailStripe",
		Vector3.new(0.8, 0.2, 0.34),
		CFrame.new(0.76, y0 + 5.3, -1.62) * CFrame.Angles(0, 0, math.rad(8)),
		SNOW
	)
	-- hat: brim, gold band, a stepped cone that bends back, stars
	part(frosty, "HatBrim", Vector3.new(3.8, 0.4, 3.8), CFrame.new(0, y0 + 8.95, 0), PURPLE)
	part(frosty, "HatBand", Vector3.new(2.7, 0.35, 2.7), CFrame.new(0, y0 + 9.3, 0), GOLD)
	local cone = { { 2.5, 0.9, 0 }, { 1.9, 0.9, 0.15 }, { 1.4, 0.9, 0.35 }, { 0.9, 0.8, 0.6 }, { 0.5, 0.6, 0.9 } }
	local cy = y0 + 9.6
	for i, step in cone do
		part(
			frosty,
			"Hat" .. i,
			Vector3.new(step[1], step[2], step[1]),
			CFrame.new(0, cy + step[2] / 2, step[3]),
			if i % 2 == 0 then PURPLE_DARK else PURPLE
		)
		cy += step[2]
	end
	part(frosty, "HatTip", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, cy + 0.1, 1.2), SNOW, { shape = BALL })
	for _, star in { { -0.6, 10.2, -1.22 }, { 0.5, 10.7, -0.98 }, { -0.1, 11.4, -0.75 } } do
		part(
			frosty,
			"HatStar",
			Vector3.new(0.4, 0.4, 0.15),
			CFrame.new(star[1], y0 + star[2], star[3]) * CFrame.Angles(0, 0, math.rad(45)),
			GOLD,
			{ neon = true }
		)
	end
	-- arms: sticks with twig fingers; the right hand holds the staff
	local function stick(name, from, to, thickness)
		local mid = (from + to) / 2
		part(frosty, name, Vector3.new(thickness, thickness, (to - from).Magnitude), CFrame.lookAt(mid, to), WOOD)
	end
	local leftHand = Vector3.new(-3.3, y0 + 6.3, -0.4)
	stick("ArmL", Vector3.new(-1.5, y0 + 5.3, 0), leftHand, 0.3)
	stick("TwigL1", leftHand, leftHand + Vector3.new(-0.5, 0.6, 0), 0.2)
	stick("TwigL2", leftHand, leftHand + Vector3.new(-0.7, -0.1, -0.2), 0.2)
	local rightHand = Vector3.new(2.9, y0 + 5.4, -0.6)
	stick("ArmR", Vector3.new(1.5, y0 + 5.3, 0), rightHand, 0.3)
	part(frosty, "Staff", Vector3.new(0.4, 7.2, 0.4), CFrame.new(3.1, y0 + 3.9, -0.6), WOOD)
	part(frosty, "StaffRing", Vector3.new(0.8, 0.3, 0.8), CFrame.new(3.1, y0 + 7.4, -0.6), GOLD)
	part(frosty, "Orb", Vector3.new(1.2, 1.2, 1.2), CFrame.new(3.1, y0 + 8.1, -0.6), ORB, { shape = BALL, neon = true })
	local light = Instance.new("PointLight")
	light.Color = ORB
	light.Range = 10
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = frosty:FindFirstChild("Orb")
	return frosty, feet
end

-- The generated snowman: Rodin Gen-2.5 mesh from the Codex
-- concept assets/npc/frosty/hero.png, base colour only (no PBR maps: phones failed to load them), one MeshPart.
-- Scaled to FROSTY_HEIGHT studs, bottom centre on the stand, front turned to -Z by FROSTY_YAW. Root (invisible) at
-- his feet and Head (invisible ball) at his head carry the Talk prompt, the name tag and the bubble.
local function generatedFrosty(): (Model?, BasePart?)
	if FROSTY_ASSET == 0 then
		return nil, nil
	end
	local ok, container = pcall(function()
		return InsertService:LoadAsset(FROSTY_ASSET)
	end)
	if not ok or not container then
		warn(`[PetWizard] asset {FROSTY_ASSET} failed to load: {container}; using the brick snowman`)
		return nil, nil
	end
	local frosty = Instance.new("Model")
	frosty.Name = Config.Body
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = true -- the ClickDetector (tap on him) needs it
			d.CastShadow = false
			d.Name = "Body"
			d.Parent = frosty
		end
	end
	container:Destroy()
	if not frosty:FindFirstChildWhichIsA("BasePart") then
		frosty:Destroy()
		return nil, nil
	end
	frosty:PivotTo(CFrame.Angles(0, math.rad(FROSTY_YAW), 0))
	local _, size = frosty:GetBoundingBox()
	frosty:ScaleTo(FROSTY_HEIGHT / size.Y)
	local cf, box = frosty:GetBoundingBox()
	frosty:PivotTo(frosty:GetPivot() + Vector3.new(-cf.Position.X, y0 + box.Y / 2 - cf.Position.Y, -cf.Position.Z))
	local feet = part(frosty, "Root", Vector3.new(1, 0.2, 1), CFrame.new(0, y0 + 0.1, 0), SNOW, { hidden = true })
	feet.CanQuery = false
	frosty.PrimaryPart = feet
	local head =
		part(frosty, Config.Head, Vector3.new(2, 2, 2), CFrame.new(0, y0 + FROSTY_HEIGHT * FROSTY_HEAD, 0), SNOW, {
			hidden = true,
			shape = Enum.PartType.Ball,
		})
	head.CanQuery = false
	local light = Instance.new("PointLight")
	light.Color = ORB
	light.Range = 12
	light.Brightness = 0.8
	light.Shadows = false
	light.Parent = head
	frosty:SetAttribute("Source", "Hyper3D")
	frosty:SetAttribute("Asset", FROSTY_ASSET)
	return frosty, feet
end

local generated, generatedFeet = generatedFrosty()
local feet: BasePart
if generated and generatedFeet then
	generated.Parent = root
	feet = generatedFeet
else
	_, feet = brickFrosty()
end

root.WorldPivot = CFrame.new(0, y0, 0) -- the model's pivot: Frosty's feet, facing -Z
root:SetAttribute("Spot", chosen)
root:SetAttribute("Avoided", table.concat(avoided, " | "))
root:PivotTo(CFrame.lookAt(origin + Vector3.new(0, y0, 0), Vector3.new(look.X, floorY + y0, look.Z)))
-- the pivot is the feet: keep it there after the move
root.WorldPivot = feet.CFrame
root.Parent = workspace
local count = 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		count += 1
	end
end
return ("PetWizard built at spot #%d (%.1f, %.1f, %.1f), %d parts, facing (%.0f, %.0f)%s"):format(
	chosen,
	origin.X,
	floorY,
	origin.Z,
	count,
	look.X,
	look.Z,
	if #avoided > 0 then "; avoided " .. table.concat(avoided, " | ") else ""
)
