-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (unchanged)
-- Network transport only. Local subscriptions live in Notify.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Networker = require(ReplicatedStorage.Packages.Networker)

type Message = { kind: string, text: string, duration: number }

local Notifications = {}
local started = false
local serverNetworker
local ready: { [Player]: boolean } = {}
local pending: { [Player]: { Message } } = {}
local MAX_PENDING = 5

function Notifications:Init(onReceive: ((string, string, number) -> ())?)
	if started then
		return
	end
	started = true

	if RunService:IsServer() then
		local server = {}

		function server.Ready(_, player: Player)
			if ready[player] then
				return
			end
			ready[player] = true
			local queued = pending[player]
			pending[player] = nil
			if queued then
				for _, message in ipairs(queued) do
					serverNetworker:fire(player, "Show", message.kind, message.text, message.duration)
				end
			end
		end

		-- The client can only report readiness, not send notifications to other players.
		serverNetworker = Networker.server.new("Notifications", server, { server.Ready })
		Players.PlayerRemoving:Connect(function(player)
			ready[player] = nil
			pending[player] = nil
		end)
	else
		assert(onReceive, "Notifications:Init needs a client receiver")
		local receive = onReceive
		local client = {}

		function client.Show(_, kind: string, text: string, duration: number)
			receive(kind, text, duration)
		end

		-- Networker waits for server remotes; do not block requiring/mounting the UI.
		task.spawn(function()
			local clientNetworker = Networker.client.new("Notifications", client)
			clientNetworker:fire("Ready")
		end)
	end
end

function Notifications:Send(player: Player, kind: string, text: string, duration: number)
	assert(RunService:IsServer(), "Notifications:Send is for the server only")
	assert(typeof(player) == "Instance" and player:IsA("Player"), "Notification recipient must be a Player")
	self:Init()
	if player.Parent ~= Players then
		return
	end

	if ready[player] then
		serverNetworker:fire(player, "Show", kind, text, duration)
	else
		local queued = pending[player] or {}
		pending[player] = queued
		table.insert(queued, { kind = kind, text = text, duration = duration })
		if #queued > MAX_PENDING then
			table.remove(queued, 1)
		end
	end
end

function Notifications:SendAll(kind: string, text: string, duration: number)
	assert(RunService:IsServer(), "Notifications:SendAll is for the server only")
	for _, player in ipairs(Players:GetPlayers()) do
		self:Send(player, kind, text, duration)
	end
end

return Notifications
