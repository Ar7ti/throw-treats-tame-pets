--!strict
-- Anti-AFK (Config/AntiAfk): Player.Idled fires about every 2 minutes of idling with the idle seconds; once they pass
-- RejoinAfterIdleSeconds this client asks the server (Net "AfkRejoin") to move it into a new session of the game
-- before Roblox's 20-minute idle kick. The server decides (Services/AntiAfk). Any input starts a new idle stretch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Logic = require(ReplicatedStorage.Shared.Logic.AntiAfk)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local AntiAfk = { Priority = 100 }

function AntiAfk:Start()
	local asked = false
	UserInputService.InputBegan:Connect(function()
		asked = false
	end)
	Players.LocalPlayer.Idled:Connect(function(seconds: number)
		if Logic.ShouldAsk(seconds, asked) then
			asked = true
			Net.Event("AfkRejoin"):FireServer()
		end
	end)
end

return AntiAfk
