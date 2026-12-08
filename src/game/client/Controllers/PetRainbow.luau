--!strict
-- Rainbow mutation look.
-- Recolours every model tagged PetModels.RainbowTag (server- or client-made) at Mutations.Visuals.RainbowUpdateHz,
-- only within Plot.AnimateWithinStuds of the camera (models outside Workspace, e.g. in a ViewportFrame, always),
-- nearest RainbowMaxPets first. Face plates (SmoothPlastic) and Neon glints keep their colours.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local PetLook = require(ReplicatedStorage.Shared.Logic.PetLook)
local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)

type Block = { part: BasePart, height: number, value: number }

local PetRainbow = { Priority = 80 }

local cache: { [Model]: { Block } } = setmetatable({}, { __mode = "k" }) :: any

local function blocksOf(model: Model): { Block }?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local blocks: { Block } = {}
	for _, part in model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 1
			and part.Material ~= Enum.Material.SmoothPlastic
			and part.Material ~= Enum.Material.Neon
		then
			local _, _, value = part.Color:ToHSV()
			local height = root.CFrame:PointToObjectSpace(part.Position).Y
			table.insert(blocks, { part = part, height = height, value = value })
		end
	end
	return blocks
end

local function update(now: number)
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero
	local near: { { model: Model, d: number } } = {}
	for _, item in CollectionService:GetTagged(PetModels.RainbowTag) do
		if item:IsA("Model") and item.PrimaryPart then
			local d = if item:IsDescendantOf(workspace) then (item.PrimaryPart.Position - camPos).Magnitude else 0
			if d <= Plot.AnimateWithinStuds then
				table.insert(near, { model = item, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#near, Mutations.Visuals.RainbowMaxPets) do
		local model = near[i].model
		local blocks = cache[model] or blocksOf(model)
		if blocks then
			cache[model] = blocks
			for _, block in blocks do
				block.part.Color = Color3.fromHSV(PetLook.Rainbow(now, block.height, block.value))
			end
		end
	end
end

function PetRainbow:Start()
	local interval = 1 / Mutations.Visuals.RainbowUpdateHz
	local elapsed = 0
	CollectionService:GetInstanceRemovedSignal(PetModels.RainbowTag):Connect(function(item)
		cache[item :: Model] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < interval then
			return
		end
		elapsed = 0
		update(os.clock())
	end)
end

return PetRainbow
