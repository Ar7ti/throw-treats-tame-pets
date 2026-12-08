-- One-off cleanup after Pets.luau + Verify.luau pass (2026-11-20): moves the owner's demo pets out of play into
-- ServerStorage.ParkedByPetsBuild (reversible, not replicated): ReplicatedStorage.DemoPets (now rebuilt as
-- Assets.Pets), the demo pets standing in Workspace in front of the spawn (they boxed the camera in), and the
-- StarterPlayerScripts.PetFollowDemo script (replaced by Shared/Pets/PetAnimator). Idempotent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayerScripts = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")

assert(
	ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Pets"),
	"run Pets.luau first"
)
local park = ServerStorage:FindFirstChild("ParkedByPetsBuild")
if not park then
	park = Instance.new("Folder")
	park.Name = "ParkedByPetsBuild"
	park.Parent = ServerStorage
end
local moved = {}
local function move(instance, label)
	if instance then
		instance.Parent = park
		table.insert(moved, label)
	end
end
move(ReplicatedStorage:FindFirstChild("DemoPets"), "ReplicatedStorage.DemoPets")
for _, name in { "FrostFox", "FrostFox_Studs", "GlacierShark", "ScarfPenguin" } do
	local model = workspace:FindFirstChild(name)
	if model and model:IsA("Model") then
		model.Name = "Workspace_" .. name
		move(model, "Workspace." .. name)
	end
end
move(StarterPlayerScripts:FindFirstChild("PetFollowDemo"), "StarterPlayerScripts.PetFollowDemo")
return "parked: " .. (#moved > 0 and table.concat(moved, ", ") or "nothing (already parked)")
