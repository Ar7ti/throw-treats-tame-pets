--!strict
-- Helper (not a screen): the size of the HUD power number right now (#51, #74). It swells to
-- Config/Dumbbells.Bump.Scale and settles back every time the local player's Throw Power goes up: on a training
-- level-up (attribute TrainLevelUps), 1 otherwise. (Before #74 the number was the raw power and bumped on every rep.)
-- local bump = usePowerBump() -- a React binding: e("UIScale", { Scale = bump })
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)

local function usePowerBump(): any
	local scale, setScale = React.useBinding(1)
	React.useEffect(function()
		local player = Players.LocalPlayer
		local stepping: RBXScriptConnection? = nil
		local function stop()
			if stepping then
				stepping:Disconnect()
				stepping = nil
			end
			setScale(1)
		end
		local changed = player:GetAttributeChangedSignal("TrainLevelUps"):Connect(function()
			stop()
			local started = os.clock()
			stepping = RunService.RenderStepped:Connect(function()
				local t = (os.clock() - started) / Config.Bump.Seconds
				if t >= 1 then
					stop()
				else
					setScale(1 + (Config.Bump.Scale - 1) * math.sin(math.pi * t)) -- up and back down
				end
			end)
		end)
		return function()
			changed:Disconnect()
			stop()
		end
	end, {})
	return scale
end

return usePowerBump
