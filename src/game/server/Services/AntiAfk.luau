--!strict
-- Anti-AFK rejoin (Config/AntiAfk, ). Roblox kicks a player idle for 20 minutes and offers no API
-- to stop it; VirtualUser is not usable by game scripts. So: the client's Player.Idled (Controllers/AntiAfk) asks
-- at RejoinAfterIdleSeconds through Net "AfkRejoin"; when the player trains or stands on their own plot
-- (Logic/AntiAfk.Eligible) the server teleports them back into this game (the same server while others stay in it,
-- else any server), which starts a new session and so a new idle timer. The save is written by the normal leave
-- (ProfileStore session end); the TeleportData says "was training": the arriving server puts the character back on
-- its plot's TrainCFrame and DumbbellTraining starts the lift by itself (standing still in the ring). Nothing new
-- is saved. Studio (no teleports): Request returns "Studio" after every check (player attr AfkRejoinAsked);
-- `AntiAfk:DebugResume(player, training)` runs the arrival half.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.AntiAfk)
local Data = require(Shared.Features.Services.DataService.Data).server
local Logic = require(Shared.Logic.AntiAfk)
local Net = require(Shared.Net.Net)
local Plot = require(script.Parent.Training._DumbbellPlot)

local AntiAfk = { Priority = 120 }

local lastAsk: { [Player]: number } = {}

local function onOwnPlot(player: Player): boolean
	local plot = Plot.Of(player)
	local root = Plot.Body(player)
	if not plot or not root then
		return false
	end
	local cf, size = plot:GetBoundingBox()
	return Logic.OnPlot(root.Position, cf, size)
end

function AntiAfk:Request(player: Player): string
	local now = os.clock()
	local last = lastAsk[player]
	if last and now - last < Config.CooldownSeconds then
		return "Cooldown"
	end
	lastAsk[player] = now
	local training = player:GetAttribute("Training") == true
	if not Logic.Eligible(training, onOwnPlot(player)) then
		return "NotEligible"
	end
	if RunService:IsStudio() then
		player:SetAttribute("AfkRejoinAsked", training)
		return "Studio"
	end
	for _, instance in Logic.Plan(#Players:GetPlayers() - 1, game.JobId) do
		local options = Instance.new("TeleportOptions")
		if instance ~= "" then
			options.ServerInstanceId = instance
		end
		options:SetTeleportData(Logic.Payload(training))
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if ok then
			return "Teleporting"
		end
		warn(`[AntiAfk] teleport of {player.Name} to "{instance}" failed: {err}`)
	end
	return "Failed"
end

-- The arrival half: back on the TrainCFrame of the player's plot when they were training.
function AntiAfk:Resume(player: Player, training: boolean)
	if not training then
		return
	end
	local deadline = os.clock() + Config.ResumeWaitSeconds
	while player.Parent and os.clock() < deadline do
		local plot = Plot.Of(player)
		local spot = plot and plot:GetAttribute("TrainCFrame")
		local root = Plot.Body(player)
		local character = player.Character
		if typeof(spot) == "CFrame" and root and character and Data[player] then
			character:PivotTo(spot + Vector3.new(0, 3, 0))
			return
		end
		task.wait(0.5)
	end
end

function AntiAfk:DebugResume(player: Player, training: any): boolean
	task.spawn(self.Resume, self, player, training == true)
	return true
end

function AntiAfk:Init()
	Net.Connect("AfkRejoin", function(player)
		self:Request(player)
	end, Config.RequestsPerSecond)
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
end

function AntiAfk:Start()
	local function joined(player: Player)
		local resume = Logic.Read(player:GetJoinData(), game.PlaceId)
		if resume then
			task.spawn(self.Resume, self, player, resume.Training)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

return AntiAfk
