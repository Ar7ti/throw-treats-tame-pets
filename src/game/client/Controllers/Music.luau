--!strict
-- Background music through the ported SoundController: the calm winter playlist, and an upbeat one
-- while a weather event runs (server-published WeatherId / WeatherStartsAt / WeatherEndsAt, the same rule as
-- Controllers/Weather). A change crossfades (Config/Audio.Music). One bounded poll loop, nothing else.
-- Controllers follow the service shape: a table with Priority, Init, Start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local AudioLogic = require(ReplicatedStorage.Shared.Logic.Audio)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local Music = { Priority = 90 }

local function wanted(): string
	local active = AudioLogic.ActiveWeather(
		workspace:GetAttribute("WeatherId"),
		workspace:GetAttribute("WeatherStartsAt"),
		workspace:GetAttribute("WeatherEndsAt"),
		workspace:GetServerTimeNow()
	)
	return AudioLogic.Playlist(Audio, active)
end

function Music:Start()
	soundController:PlayPlaylist(wanted())
	task.spawn(function()
		while true do
			task.wait(Audio.Music.PollSeconds)
			local playlist = wanted()
			if soundController:GetCurrentPlaylist() ~= playlist then
				soundController:PlayPlaylist(playlist)
			end
		end
	end)
end

return Music
