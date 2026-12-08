--!strict
-- The camera punch and the sound of the LEVEL UP moment (#74, ): when the server says the local
-- trainer gained a level (player attribute TrainLevelUps changes) the field of view snaps in, swings a little past
-- normal and settles (Config/Dumbbells.LevelUp: like a sprint FOV kick), and the level-up sound plays. The text and
-- the screen flash are in Screens/Training/LevelUp. The field of view always ends where it started.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local LevelUpPunch = { Priority = 84 }

local SETTINGS = Config.LevelUp

local running = 0
local restFov: number? = nil -- the field of view before the first punch of a burst

local function punch()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	running += 1
	local mine = running
	local rest = restFov or camera.FieldOfView
	restFov = rest
	local function to(fov: number, seconds: number, style: Enum.EasingStyle): boolean
		local tween = TweenService:Create(camera, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), {
			FieldOfView = fov,
		})
		tween:Play()
		tween.Completed:Wait()
		return mine == running and workspace.CurrentCamera == camera
	end
	task.spawn(function()
		local alive = to(rest + SETTINGS.PunchFov, SETTINGS.PunchSeconds, Enum.EasingStyle.Quad)
			and to(rest + SETTINGS.ReboundFov, SETTINGS.ReboundSeconds, Enum.EasingStyle.Quad)
			and to(rest, SETTINGS.SettleSeconds, Enum.EasingStyle.Sine)
		if alive then
			camera.FieldOfView = rest
			restFov = nil
		end
	end)
end

function LevelUpPunch:Start()
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("TrainLevelUps"):Connect(function()
		local gain = player:GetAttribute("TrainLevelGain")
		if type(gain) ~= "number" or gain <= 0 then
			return
		end
		punch()
		if SETTINGS.Sound ~= "" then
			soundController:PlaySFX(SETTINGS.Sound)
		end
	end)
end

return LevelUpPunch
