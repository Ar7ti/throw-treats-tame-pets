--!strict
-- The gift box of the throw reveal. The model lives in the place at
-- ReplicatedStorage.Assets.Reveal.Gift (built by tools/build/RevealGift.luau with GiftModel.Build, the same
-- placeholder the client builds itself when the asset is missing). The owner's final model swaps in by being put
-- there under the same name with the same contract; no code change.
--
-- CONTRACT (ReplicatedStorage.Assets.Reveal.Gift):
-- Model "Gift", PrimaryPart = "Box". Pivot (Box.PivotOffset) = the BOTTOM CENTRE of the box, on the floor.
-- Front = -Z of the pivot (the client turns -Z toward the camera). Every BasePart anchored, no collisions, no
-- shadows, Plastic + Studs (invariant 8). Placeholder sizes: Box 4 x 3.2 x 4, Lid 4.6 x 1 x 4.6 on top
-- (top at 4.2 studs), Ribbon straps 0.8 wide over the box and the lid + a bow up to ~5.6 studs.
-- Children (each a BasePart or a Model; decorations of one piece go INSIDE it so they move with it):
-- Box stays; the whole Gift tilts round the pivot when it shakes, scales from small when it pops in.
-- Lid flies up (Config/Throw.Gift.LidFly), spins (LidSpinTurns) and fades to Transparency 1.
-- Ribbon every BasePart in it flies outward from the box centre (RibbonFly) and fades: "unties".
-- Optional Attachment "Burst" inside Box: where the light burst and the pet start (default: top of the Box).
-- Optional Attachment "Seam" inside Box: the height of the seam the rarity light leaks from (default: Box top);
-- the client adds 4 thin neon slits around the Box there + a PointLight in the Box ("SeamGlow", "SeamLight").
-- Any size works: the reveal (v2) measures the clone (camera framing, seam, the pet's rise); Config/Throw.Gift.Scale
-- scales it.
-- The client never edits the asset: it clones it (GiftModel.Get) and destroys the clone after the reveal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GiftModel = {}

local FACES = { "Top", "Bottom", "Left", "Right", "Front", "Back" }
local BOX = Vector3.new(4, 3.2, 4)
local LID = Vector3.new(4.6, 1, 4.6)
local STRAP = 0.8
local PAPER = Color3.fromRGB(226, 52, 64)
local PAPER_DARK = Color3.fromRGB(196, 34, 48)
local GOLD = Color3.fromRGB(255, 206, 64)

local function brick(name: string, size: Vector3, color: Color3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Plastic
	for _, face in FACES do
		(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
	end
	part.Parent = parent
	return part
end

-- The placeholder gift at the origin (pivot = bottom centre at (0, 0, 0)), unparented.
function GiftModel.Build(): Model
	local model = Instance.new("Model")
	model.Name = "Gift"
	local boxY = BOX.Y / 2
	local lidY = BOX.Y + LID.Y / 2
	local box = brick("Box", BOX, PAPER, CFrame.new(0, boxY, 0), model)
	box.PivotOffset = CFrame.new(0, -boxY, 0)
	local burst = Instance.new("Attachment")
	burst.Name = "Burst"
	burst.Position = Vector3.new(0, boxY, 0)
	burst.Parent = box
	brick("Lid", LID, PAPER_DARK, CFrame.new(0, lidY, 0), model)

	local ribbon = Instance.new("Model")
	ribbon.Name = "Ribbon"
	local wrap = 0.06 -- straps sit just outside the paper
	brick("BoxStrapX", Vector3.new(BOX.X + wrap, BOX.Y + wrap, STRAP), GOLD, CFrame.new(0, boxY, 0), ribbon)
	brick("BoxStrapZ", Vector3.new(STRAP, BOX.Y + wrap, BOX.Z + wrap), GOLD, CFrame.new(0, boxY, 0), ribbon)
	brick("LidStrapX", Vector3.new(LID.X + wrap, LID.Y + wrap, STRAP), GOLD, CFrame.new(0, lidY, 0), ribbon)
	brick("LidStrapZ", Vector3.new(STRAP, LID.Y + wrap, LID.Z + wrap), GOLD, CFrame.new(0, lidY, 0), ribbon)
	local top = BOX.Y + LID.Y
	local knot = brick("Knot", Vector3.new(1, 0.8, 1), GOLD, CFrame.new(0, top + 0.4, 0), ribbon)
	for side = -1, 1, 2 do
		brick(
			if side < 0 then "LoopL" else "LoopR",
			Vector3.new(1.6, 1.2, 0.6),
			GOLD,
			CFrame.new(side * 0.95, top + 0.85, 0) * CFrame.Angles(0, 0, math.rad(-side * 30)),
			ribbon
		)
	end
	ribbon.PrimaryPart = knot
	ribbon.Parent = model

	model.PrimaryPart = box
	model:SetAttribute("Placeholder", true)
	return model
end

-- True when `model` keeps the contract above (Box BasePart as PrimaryPart, Lid and Ribbon present).
function GiftModel.Valid(model: Instance?): boolean
	if not model or not model:IsA("Model") then
		return false
	end
	local box = model:FindFirstChild("Box")
	local lid = model:FindFirstChild("Lid")
	local ribbon = model:FindFirstChild("Ribbon")
	return box ~= nil
		and box:IsA("BasePart")
		and model.PrimaryPart == box
		and lid ~= nil
		and lid:IsA("PVInstance")
		and ribbon ~= nil
		and ribbon:IsA("PVInstance")
end

-- An unparented gift for one reveal: a clone of the place's asset, or the placeholder when it is missing/broken.
function GiftModel.Get(): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Reveal")
	local source = folder and folder:FindFirstChild("Gift")
	local model = if GiftModel.Valid(source) then (source :: Model):Clone() else GiftModel.Build()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		end
	end
	return model
end

return GiftModel
