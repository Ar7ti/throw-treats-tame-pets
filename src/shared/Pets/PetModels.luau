--!strict
-- The one way to make a pet model (server or client): throw reveal, egg opening, hands, plot.
-- local model = PetModels.Create("GlacierShark", "Rainbow") -- Config size, Rainbow cycles colours
-- local held = PetModels.Create(petId, mutation, Plot.HeldScale) -- extra size factor (in hands: smaller)
-- model:PivotTo(CFrame.new(position)) -- pivot = Root at the pet's feet
-- Pets with Config `Model` clone ReplicatedStorage.Assets.Pets.<Model> (tools/build/pets/Pets.luau); the rest get a
-- brick placeholder (TODO model). Every model: PrimaryPart "Root" (anchored, invisible, at the feet), Motor6D rig
-- for Shared/Pets/PetAnimator, attributes PetId, Mutation, PetModel, AnimScale, VisibleHeight. Rainbow pets are
-- tagged PetModels.RainbowTag; the client Controllers/PetRainbow recolours them (near the camera only).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local PetLook = require(ReplicatedStorage.Shared.Logic.PetLook)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)

local PetModels = {}

PetModels.RainbowTag = "RainbowPet"
PetModels.Placeholder = "Placeholder"

local SURFACES = { "TopSurface", "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface" }

local assetFolder: Instance? = nil
local function assets(): Instance?
	if not assetFolder then
		local root = ReplicatedStorage:WaitForChild("Assets", 10)
		assetFolder = root and root:WaitForChild("Pets", 10)
	end
	return assetFolder
end

-- Brick rule (invariant 8): Plastic + Studs on every face, no shadows, no physics.
local function brick(part: BasePart)
	part.Material = Enum.Material.Plastic
	for _, face in SURFACES do
		(part :: any)[face] = Enum.SurfaceType.Studs
	end
end

local function newPart(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function darker(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

-- Height (studs) of the visible blocks above the Root (the feet).
function PetModels.VisibleHeight(model: Model): number
	local root = assert(model.PrimaryPart, "pet model needs a PrimaryPart")
	local top = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf = root.CFrame:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			local extent = math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z
			top = math.max(top, cf.Y + extent)
		end
	end
	return top
end

-- TODO model: a brick quadruped in the pet's Config colour with its name above, rigged like the real pets
-- (body, head, leg_FL/FR/BL/BR) so the generic walk/idle works. Built ~7 studs tall, then scaled by Create.
local function placeholder(pet: Pets.Pet): Model
	local model = Instance.new("Model")
	local color = Color3.fromHex(pet.Color)
	local root = newPart("Root", Vector3.one, CFrame.identity, model)
	root.Anchored = true
	root.Transparency = 1
	model.PrimaryPart = root

	local joints: { [string]: BasePart } = {}
	local function joint(name: string, at: Vector3, parentName: string?)
		local j = newPart(name, Vector3.one * 0.2, CFrame.new(at), model)
		j.Transparency = 1
		joints[name] = j
		local parent: BasePart = if parentName then joints[parentName] else root
		local motor = Instance.new("Motor6D")
		motor.Name = name
		motor.Part0 = parent
		motor.Part1 = j
		motor.C0 = parent.CFrame:Inverse() * j.CFrame
		motor.Parent = parent
	end
	local function block(group: string, name: string, size: Vector3, at: Vector3, tone: Color3, face: boolean?)
		local part = newPart(name, size, CFrame.new(at), model)
		part.Color = tone
		if face then
			part.Material = Enum.Material.SmoothPlastic
		else
			brick(part)
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = joints[group]
		weld.Part1 = part
		weld.Parent = part
	end

	joint("body", Vector3.new(0, 1.5, 0))
	joint("head", Vector3.new(0, 4, -2), "body")
	local legs = { leg_FL = Vector3.new(1.3, 1.5, -1.8), leg_FR = Vector3.new(-1.3, 1.5, -1.8) }
	legs.leg_BL = Vector3.new(1.3, 1.5, 1.8)
	legs.leg_BR = Vector3.new(-1.3, 1.5, 1.8)
	for name, at in legs do
		joint(name, at, "body")
	end
	block("body", "body_blk", Vector3.new(4, 3, 5), Vector3.new(0, 3, 0), color)
	block("body", "belly_blk", Vector3.new(3, 1, 4), Vector3.new(0, 1.7, 0), darker(color, 0.85))
	block("body", "tail_blk", Vector3.new(1, 1, 1.4), Vector3.new(0, 4, 3), darker(color, 0.8))
	block("head", "head_blk", Vector3.new(3.4, 3, 3), Vector3.new(0, 4.8, -2.6), color)
	for _, side in { -1, 1 } do
		local eye = Vector3.new(0.75 * side, 5.1, -4.2)
		block("head", "eye_blk", Vector3.new(0.8, 0.8, 0.2), eye, Color3.fromHex("#1E2233"), true)
		block(
			"head",
			"glint_blk",
			Vector3.new(0.3, 0.3, 0.2),
			eye + Vector3.new(0.15, 0.15, -0.15),
			Color3.new(1, 1, 1),
			true
		)
		block("head", "ear_blk", Vector3.new(0.8, 1, 0.8), Vector3.new(1.1 * side, 6.8, -2.4), darker(color, 0.9))
	end
	for name, at in legs do
		block(name, name .. "_blk", Vector3.new(1, 1.5, 1), Vector3.new(at.X, 0.75, at.Z), darker(color, 0.75))
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			part.Anchored = false
		end
	end

	local label = Instance.new("BillboardGui")
	label.Name = "NameTag"
	label.Size = UDim2.fromOffset(160, 28)
	label.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	label.MaxDistance = 80
	label.LightInfluence = 0
	label.Adornee = joints.head
	-- Dark rounded plate under the name so it reads on white snow (same look as the plot owner sign).
	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(0, 1)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.BackgroundColor3 = Color3.fromRGB(8, 16, 36)
	text.BackgroundTransparency = 0.25
	text.Font = Enum.Font.FredokaOne
	text.TextSize = 20
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = pet.Name
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = text
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = text
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Thickness = 1.5
	stroke.Parent = text
	text.Parent = label
	label.Parent = model

	model:SetAttribute("AnimScale", 1)
	return model
end

-- Shiny (fusion-only, Config/Fusion): ONE soft sparkle emitter on the pet's PrimaryPart (bounded rate, no shadows).
local function sparkle(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local look = Mutations.Visuals.ShinySparkle
	local height = model:GetAttribute("VisibleHeight")
	local size = look.Size * math.max(1, (if type(height) == "number" then height else 4) / 4)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ShinySparkle"
	emitter.Texture = look.Texture
	emitter.Rate = look.Rate
	emitter.Lifetime = NumberRange.new(look.Lifetime * 0.7, look.Lifetime)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(Color3.fromHex(look.Color))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = root
end

-- Mutation look. Face plates (SmoothPlastic) and Neon glints keep their colours.
local function applyMutation(model: Model, mutationId: string)
	if mutationId == "Rainbow" then
		CollectionService:AddTag(model, PetModels.RainbowTag)
		return
	end
	if not Mutations.Visuals.TintStrength[mutationId] then
		return
	end
	local reflectance = Mutations.Visuals.Reflectance[mutationId]
	for _, part in model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 1
			and part.Material ~= Enum.Material.SmoothPlastic
			and part.Material ~= Enum.Material.Neon
		then
			local c = part.Color
			local tinted = PetLook.Tint({ c.R, c.G, c.B }, mutationId)
			part.Color = Color3.new(tinted[1], tinted[2], tinted[3])
			if reflectance then
				part.Reflectance = reflectance
			end
		end
	end
	if mutationId == "Shiny" then
		sparkle(model)
	end
end

-- A new, unparented pet model at its Config size (times `scale`, default 1), with the mutation look applied.
function PetModels.Create(petId: string, mutationId: string?, scale: number?): Model
	local pet = assert(Pets.ById[petId], `PetModels: unknown pet {petId}`)
	local mutation = mutationId or "None"
	assert(Mutations.ById[mutation], `PetModels: unknown mutation {mutation}`)
	local folder = if pet.Model then assets() else nil
	local source = if folder and pet.Model then folder:FindFirstChild(pet.Model) else nil
	local model: Model
	if source and source:IsA("Model") then
		model = source:Clone()
		model:SetAttribute("PetModel", pet.Model)
	else
		if pet.Model then
			warn(`PetModels: Assets.Pets.{pet.Model} missing, using a placeholder for {petId}`)
		end
		model = placeholder(pet)
		model:SetAttribute("PetModel", PetModels.Placeholder)
	end
	model.Name = petId
	model:SetAttribute("PetId", petId)
	model:SetAttribute("Mutation", mutation)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CastShadow = false
		end
	end
	local height = PetModels.VisibleHeight(model) -- top of the visible blocks above the feet
	model:ScaleTo(model:GetScale() * PetLook.ScaleFactor(petId, height, scale))
	model:SetAttribute("VisibleHeight", PetLook.TargetHeight(petId, scale))
	applyMutation(model, mutation)
	return model
end

return PetModels
