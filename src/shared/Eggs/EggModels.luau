--!strict
-- The shop eggs' 3D models, found BY NAME: ReplicatedStorage.Assets.Eggs.<Config/Eggs Id>
-- (built by tools/build/Eggs.luau; a model the owner saves under the same name replaces it with no code change).
-- Create(id, height) -> an unparented clone scaled to `height` studs, pivot = Root at the bottom centre, front -Z,
-- every part anchored, no collisions, no shadows; nil while the place has no model for that egg (callers keep
-- their built-in egg).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggModels = {}

function EggModels.Create(eggId: string, height: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Eggs")
	local source = folder and folder:FindFirstChild(eggId)
	if not source or not source:IsA("Model") or not source.PrimaryPart then
		return nil
	end
	local model = source:Clone()
	local own = (source:GetAttribute("Height") :: number?) or model:GetExtentsSize().Y
	if own > 0 and height > 0 then
		model:ScaleTo(height / own)
	end
	model:PivotTo(CFrame.new())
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

return EggModels
