--!strict
-- The one way to get a dumbbell or stand model of a tier (#47). Models are found BY NAME from Config/Dumbbells:
-- ReplicatedStorage.Assets.<Assets.Folder>.<Assets.Stands>.<tier.StandModel> the rack on the plot
-- ReplicatedStorage.Assets.<Assets.Folder>.<Assets.Dumbbells>.<tier.DumbbellModel> one hand dumbbell
-- so the owner's real models replace the placeholders (tools/build/Training.luau) with no code change.
-- local stand = DumbbellModels.Stand(tier) -- unparented clone or nil; stand:PivotTo(floorCFrame)
-- local dumbbell = DumbbellModels.Dumbbell(tier) -- unparented clone or nil; PrimaryPart = the grip
-- `tier` is a saved DumbbellTier (clamped by Dumbbells.Get). A missing model warns once and returns nil.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)

local DumbbellModels = {}

local WAIT_SECONDS = 10

local groups: { [string]: Instance } = {}
local missing: { [string]: boolean } = {} -- folders already waited for in vain: later calls look once, no waiting
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, text: string)
	if not warned[key] then
		warned[key] = true
		warn(text)
	end
end

local function group(kind: string): Instance?
	local cached = groups[kind]
	if cached and cached.Parent then
		return cached
	end
	local seconds = if missing[kind] then 0 else WAIT_SECONDS
	local function child(parent: Instance?, name: string): Instance?
		if not parent then
			return nil
		end
		return if seconds > 0 then parent:WaitForChild(name, seconds) else parent:FindFirstChild(name)
	end
	local found = child(child(child(ReplicatedStorage, "Assets"), Dumbbells.Assets.Folder), kind)
	if not found then
		missing[kind] = true
		warnOnce(kind, `[Dumbbells] Assets.{Dumbbells.Assets.Folder}.{kind} is missing (run tools/build/Training.luau)`)
		return nil
	end
	missing[kind] = nil
	groups[kind] = found
	return found
end

local function clone(kind: string, name: string): Model?
	local folder = group(kind)
	local template = folder and folder:FindFirstChild(name)
	if not template or not template:IsA("Model") then
		if folder then
			warnOnce(kind .. "/" .. name, `[Dumbbells] model {kind}.{name} is missing`)
		end
		return nil
	end
	-- The model contract is applied to the CLONE, so a model the owner made keeps working whatever its parts were
	-- saved with (the approved Blender models of 2026-11-24 came anchored, solid and with shadows): a stand is
	-- anchored scenery nobody bumps into, a hand dumbbell is a loose weightless prop; neither casts a shadow
	-- (invariant 8). The model in ReplicatedStorage is never changed.
	local copy = template:Clone()
	local stand = kind == Dumbbells.Assets.Stands
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = stand
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = not stand
		end
	end
	return copy
end

-- Yields (at most WAIT_SECONDS per folder) until the asset folders have replicated; later calls don't yield.
function DumbbellModels.Ready(): boolean
	return group(Dumbbells.Assets.Stands) ~= nil and group(Dumbbells.Assets.Dumbbells) ~= nil
end

function DumbbellModels.Stand(tier: any): Model?
	return clone(Dumbbells.Assets.Stands, Dumbbells.Get(tier).StandModel)
end

function DumbbellModels.Dumbbell(tier: any): Model?
	return clone(Dumbbells.Assets.Dumbbells, Dumbbells.Get(tier).DumbbellModel)
end

return DumbbellModels
