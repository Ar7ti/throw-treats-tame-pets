--!strict
-- Server entry: Notify, player data, then every service under Services/ (any depth), ordered by its Priority
-- (see Shared/Source/StartUp/Loader). Adding a service = adding a file; never edit this list per feature.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
Notify:Init()
require(ReplicatedStorage.Shared.Features.Services.DataService.Data) -- starts ProfileStore sessions
require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController) -- server -> client SFX remote

local Loader = require(ReplicatedStorage.Shared.Source.StartUp.Loader)
local DebugBridge = require(script.Parent.DebugBridge)

local started = os.clock()
local loaded = Loader.Load(script.Parent.Services, "Server")
for _, entry in loaded do
	DebugBridge.Register(entry.Name, entry.Module)
end
DebugBridge.Register("PetGrant", require(script.Parent.Lib.PetGrant)) -- shared helper, not a service
DebugBridge.Start()
print(string.format("[ThrowTreats] server booted: %d services in %.2f s", #loaded, os.clock() - started))
