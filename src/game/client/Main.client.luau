--!strict
-- Client entry: Notify, the React UI (RootUI renders App/Screens/), then every controller under Controllers/
-- (any depth) ordered by Priority (Shared/Source/StartUp/Loader). Adding a controller = adding a file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
Notify:Init()

-- Requiring the UI waits for the player's data (Data.client yields until the server sends it), so it mounts in
-- its own thread and the controllers start meanwhile.
task.spawn(function()
	local ok, err = pcall(function()
		require(ReplicatedStorage.Shared.Source.StartUp.MountUI)()
	end)
	if not ok then
		warn(`[Client] UI mount failed: {err}`)
	end
end)

local Loader = require(ReplicatedStorage.Shared.Source.StartUp.Loader)
Loader.Load(script.Parent.Controllers, "Client")
