--!strict
-- Applies the player's settings on this client: the Music / SFX sliders are the volumes of the two
-- SoundGroups every sound plays through (soundController puts its own sounds there). Sounds made elsewhere (character
-- footsteps, place scripts, models) join the SFX group when they appear: one pass at start, then the DescendantAdded
-- events of Workspace and SoundService (no per-frame scan). Pet visibility is applied by PlotPets / HeldPets.
-- Sounds inside a pet model (attr PetId: the Rodin pets' jingle / step loops) join Config/Audio.PetSounds' group,
-- nested under the SFX group so the SFX slider still scales it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local GameSettings = require(ReplicatedStorage.Shared.Features.Services.Settings.GameSettings)
local Logic = require(ReplicatedStorage.Shared.Logic.Settings)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local SettingsApply = { Priority = 20 }

local petGroup: SoundGroup? = nil

local function petSounds(): SoundGroup
	local sfx = soundController:Group("SFX")
	if petGroup and petGroup.Parent == sfx then
		return petGroup
	end
	local found = sfx:FindFirstChild(Audio.PetSounds.GroupName)
	local made = if found and found:IsA("SoundGroup") then found else Instance.new("SoundGroup")
	made.Name = Audio.PetSounds.GroupName
	made.Volume = Audio.PetSounds.Volume
	made.Archivable = false
	made.Parent = sfx
	petGroup = made
	return made
end

local function inPet(instance: Instance): boolean
	local model = instance:FindFirstAncestorOfClass("Model")
	while model do
		if model:GetAttribute("PetId") ~= nil then
			return true
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return false
end

local function adopt(instance: Instance)
	if not instance:IsA("Sound") then
		return
	end
	if inPet(instance) then
		instance.SoundGroup = petSounds()
	elseif instance.SoundGroup == nil then
		instance.SoundGroup = soundController:Group("SFX")
	end
end

local function apply(values: Logic.Values)
	soundController:Group("Music").Volume = Logic.Gain(values.MusicVolume)
	soundController:Group("SFX").Volume = Logic.Gain(values.SfxVolume)
end

function SettingsApply:Start()
	apply(GameSettings.Get())
	GameSettings.Subscribe(apply)
	for _, root in { Workspace :: Instance, SoundService } do
		for _, descendant in root:GetDescendants() do
			adopt(descendant)
		end
		root.DescendantAdded:Connect(adopt)
	end
end

return SettingsApply
