--!strict
-- The food models of the treats (#79, ), found BY NAME: ReplicatedStorage.Assets.Food.<Treat.Id>
-- (Config/Treats.Models; a Model, PrimaryPart at its centre). The owner's twelve models live only in the place; this
-- module never changes or rebuilds them, it works on clones. A treat that has no model yet gets a neutral
-- placeholder, and a model that appears under that name later is used with no code change.
-- FoodModels.Ready() waits once (Models.WaitSeconds) for the folder to replicate -> is it there
-- FoodModels.Has(treatId) is there a real model for this treat
-- FoodModels.Create(treatId) -> an unparented clone (or the placeholder): anchored, no collisions, no
-- shadows, pivot at its centre. For ViewportFrames and world props.
-- FoodModels.Dress(carrier, treatId) puts the food on a carrier part (the treat in the hand, the treat in
-- flight): the model rides the carrier, fitted to the carrier's size
-- (Models.CarrierFit), and is seen exactly when the carrier is (it follows
-- the carrier's Transparency and Size); the carrier itself is not drawn.
-- Destroying the carrier destroys the food. Client only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Treats = require(ReplicatedStorage.Shared.Config.Treats)

local FoodModels = {}

local SETTINGS = Treats.Models
local DRESS_NAME = "Food"
local FACES = { "Top", "Bottom", "Front", "Back", "Left", "Right" }

local folder: Instance? = nil
local waited = false

local function models(): Instance?
	if folder and folder.Parent then
		return folder
	end
	local seconds = if waited then 0 else SETTINGS.WaitSeconds
	waited = true
	local function child(parent: Instance?, name: string): Instance?
		if not parent then
			return nil
		end
		return if seconds > 0 then parent:WaitForChild(name, seconds) else parent:FindFirstChild(name)
	end
	folder = child(child(ReplicatedStorage, SETTINGS.Folder), SETTINGS.Models)
	return folder
end

function FoodModels.Ready(): boolean
	return models() ~= nil
end

local function template(treatId: any): Model?
	local treat = if type(treatId) == "string" then Treats.ById[treatId] else nil
	local found = treat and models()
	local model = found and found:FindFirstChild(treat.Id)
	return if model and model:IsA("Model") then model else nil
end

function FoodModels.Has(treatId: any): boolean
	return template(treatId) ~= nil
end

-- A plain studded block in a neutral colour: clearly "no model yet", never mistaken for a food.
local function placeholder(): Model
	local model = Instance.new("Model")
	model.Name = "FoodPlaceholder"
	local part = Instance.new("Part")
	part.Name = "Center"
	part.Size = Vector3.one * SETTINGS.Placeholder.Studs
	part.Color = Color3.fromHex(SETTINGS.Placeholder.Color)
	part.Material = Enum.Material.Plastic
	for _, face in FACES do
		(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
	end
	part.Parent = model
	model.PrimaryPart = part
	model:SetAttribute("Placeholder", true)
	return model
end

function FoodModels.Create(treatId: any): Model
	local source = template(treatId)
	local model = if source then source:Clone() else placeholder()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = true
		end
	end
	return model
end

function FoodModels.Dress(carrier: BasePart, treatId: any): Model?
	local shown: { [BasePart]: boolean } = {}
	local current: Model? = nil

	local function show()
		local hidden = carrier.Transparency >= 0.99
		for part in shown do
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end

	local function build()
		if current then
			current:Destroy()
			current = nil
		end
		table.clear(shown)
		local model = FoodModels.Create(treatId)
		model.Name = DRESS_NAME
		local size = model:GetExtentsSize()
		local longest = math.max(size.X, size.Y, size.Z)
		local wanted = math.max(carrier.Size.X, carrier.Size.Y, carrier.Size.Z) * SETTINGS.CarrierFit
		if longest > 0 then
			model:ScaleTo(wanted / longest)
		end
		model:PivotTo(carrier.CFrame)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = carrier
				weld.Part1 = part
				weld.Parent = part
				if part.Transparency < 1 then
					shown[part] = true
				end
			end
		end
		model.Parent = carrier
		current = model
		show()
	end

	carrier.LocalTransparencyModifier = 1 -- the carrier keeps driving position, size and visibility, undrawn
	local connections = {
		carrier:GetPropertyChangedSignal("Transparency"):Connect(show),
		carrier:GetPropertyChangedSignal("Size"):Connect(build),
	}
	carrier.Destroying:Connect(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(shown)
	end)
	build()
	return current
end

return FoodModels
