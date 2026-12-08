--!strict
-- Walk-in zones as vertical cylinders. Shared by the client
-- (opens / closes windows, gates the hold-E prompts, draws the cylinder) and the server (sells / buys only to a
-- character inside).
-- WalkIn.Cylinder(part, zone) the cylinder standing on `part`: its axis through the part's centre,
-- its base at the part's lowest point, Radius / Height from Config
-- WalkIn.Box(character) the living character's world box (its body parts, not accessories or
-- held pets), nil when it is dead or has no body
-- WalkIn.Contains(player, part, zone, margin) (client) is the player's character inside the cylinder (+ margin)
-- WalkIn.ServerContains(player, part, zone) (server) the same with Rules.ServerMargin, and only for a believable
-- box (Logic/StallZone.Sane: no stretched box, root near the axis)
-- WalkIn.Draw(part, zone) (client) the glowing cylinder on that part, made once
-- WalkIn.SetActive(part, on) (client) brighter while the local character is inside
-- Bounded: one box from <= ~20 body parts per check; one drawn cylinder (one anchor part + Bands + 1 adornments) per
-- zone part, dropped with its part.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.WalkIn)
local StallZone = require(ReplicatedStorage.Shared.Logic.StallZone)

local WalkIn = {}

local LOOK = Config.Look
local RULES = Config.Rules

type Drawn = { Model: Model, Bands: { CylinderHandleAdornment }, Ring: CylinderHandleAdornment, Active: boolean }
local drawn: { [BasePart]: Drawn } = {}

function WalkIn.Cylinder(part: BasePart, zone: Config.Zone): StallZone.Cylinder
	local cf = part.CFrame
	local _, hy = StallZone.Extent(cf.RightVector :: any, cf.UpVector :: any, cf.LookVector :: any, part.Size :: any)
	return {
		X = part.Position.X,
		Z = part.Position.Z,
		Base = part.Position.Y - hy,
		Radius = zone.Radius,
		Height = zone.Height,
	}
end

function WalkIn.Box(character: Model?): StallZone.Box?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local box: StallZone.Box? = nil
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			local cf = part.CFrame
			local hx, hy, hz =
				StallZone.Extent(cf.RightVector :: any, cf.UpVector :: any, cf.LookVector :: any, part.Size :: any)
			local p = part.Position
			box = StallZone.Grow(box, p.X, p.Y, p.Z, hx, hy, hz)
		end
	end
	return box
end

function WalkIn.Contains(player: Player, part: BasePart?, zone: Config.Zone, margin: number): boolean
	if not part then
		return false
	end
	local box = WalkIn.Box(player.Character)
	return box ~= nil and StallZone.Inside(WalkIn.Cylinder(part, zone), box, margin, RULES.Below)
end

function WalkIn.ServerContains(player: Player, part: BasePart?, zone: Config.Zone): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not part or not root or not root:IsA("BasePart") then
		return false
	end
	local box = WalkIn.Box(character)
	if not box then
		return false
	end
	local cylinder = WalkIn.Cylinder(part, zone)
	local margin = RULES.ServerMargin
	return StallZone.Sane(cylinder, box, root.Position.X, root.Position.Z, margin, RULES.MaxBoxStuds, RULES.RootSlack)
		and StallZone.Inside(cylinder, box, margin, RULES.Below)
end

local function folder(): Folder
	local found = workspace:FindFirstChild(LOOK.Folder)
	if found and found:IsA("Folder") then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = LOOK.Folder
	made.Parent = workspace
	return made
end

-- the transparency of wall band `i` (1 = at the floor) when idle / lit
local function bandTransparency(i: number, active: boolean): number
	local t = if LOOK.Bands > 1 then (i - 1) / (LOOK.Bands - 1) else 0
	local value = LOOK.WallBottomTransparency + (LOOK.WallTopTransparency - LOOK.WallBottomTransparency) * t
	return if active then math.max(value - LOOK.WallActiveBoost, 0) else value
end

-- a hollow tube standing up (a CylinderHandleAdornment's axis is its Z: turned to Y), `y` = its centre over the anchor
local function tube(
	anchor: BasePart,
	name: string,
	color: Color3,
	radius: number,
	inner: number,
	height: number,
	y: number
)
	local item = Instance.new("CylinderHandleAdornment")
	item.Name = name
	item.Adornee = anchor
	item.AlwaysOnTop = false
	item.ZIndex = 0
	item.Color3 = color
	item.Radius = radius
	item.InnerRadius = math.max(inner, 0)
	item.Height = height
	item.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(math.pi / 2, 0, 0)
	item.Parent = anchor
	return item
end

function WalkIn.Draw(part: BasePart, zone: Config.Zone): Model
	for other, item in drawn do
		if not other:IsDescendantOf(workspace) then -- its stall was removed or its plot parked: drop the drawing
			drawn[other] = nil
			item.Model:Destroy()
		end
	end
	local existing = drawn[part]
	if existing and existing.Model.Parent then
		return existing.Model
	end
	local c = WalkIn.Cylinder(part, zone)
	local color = Color3.fromHex(zone.Color)
	local model = Instance.new("Model")
	model.Name = part.Parent and part.Parent.Name or part.Name
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(c.X, c.Base, c.Z)
	anchor.Parent = model
	local bands = {}
	local step = c.Height / LOOK.Bands
	for i = 1, LOOK.Bands do
		local band = tube(anchor, `Band{i}`, color, c.Radius, c.Radius - LOOK.WallThickness, step, step * (i - 0.5))
		band.Transparency = bandTransparency(i, false)
		table.insert(bands, band)
	end
	local ring = tube(
		anchor,
		"Ring",
		color,
		c.Radius,
		c.Radius - LOOK.RingWidth,
		LOOK.RingHeight,
		LOOK.Lift + LOOK.RingHeight / 2
	)
	ring.Transparency = LOOK.RingTransparency
	model.PrimaryPart = anchor
	model.Parent = folder()
	drawn[part] = { Model = model, Bands = bands, Ring = ring, Active = false }
	return model
end

-- (client) show / hide a drawn cylinder (the training ring hides while its owner trains: )
function WalkIn.SetVisible(part: BasePart?, on: boolean)
	local item = part and drawn[part]
	if not item then
		return
	end
	for _, band in item.Bands do
		band.Visible = on
	end
	item.Ring.Visible = on
end

function WalkIn.SetActive(part: BasePart?, on: boolean)
	local item = part and drawn[part]
	if not item or item.Active == on then
		return
	end
	item.Active = on
	for i, band in item.Bands do
		band.Transparency = bandTransparency(i, on)
	end
	item.Ring.Transparency = if on then LOOK.RingActiveTransparency else LOOK.RingTransparency
end

return WalkIn
