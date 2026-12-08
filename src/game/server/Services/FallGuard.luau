--!strict
-- Fall guard, server safety net (Config/FallGuard, ): every CheckSeconds a character whose
-- HumanoidRootPart is under the map (Logic/FallGuard.Below) is put back on Map.Spawn.SpawnLocation (else above the
-- throw line), alive, velocity zero, at most once per CooldownSeconds per player. Normal play never goes that low
-- (the lowest floor is ~-68). Each rescue is logged with what the player was doing, to find any remaining cause.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.FallGuard)
local Logic = require(ReplicatedStorage.Shared.Logic.FallGuard)

local FallGuard = { Priority = 130 }

local last: { [Player]: number } = {}
-- the last position seen above MinY with what the player was doing (logged on a rescue: where the fall began)
local lastSafe: { [Player]: { Position: Vector3, At: number, Phase: string } } = {}

local function throwPhase(player: Player): string
	local ok, state = pcall(function()
		local Throw = require(script.Parent.Throw.Throw) :: any
		return Throw:DebugLast(player)
	end)
	return if ok and type(state) == "table" then tostring(state.Phase) else "?"
end

-- other throwers within 12 studs of a point (the multi-thrower stacking suspect, )
local function throwersNear(player: Player, at: Vector3): number
	local n = 0
	for _, other in Players:GetPlayers() do
		local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and other:GetAttribute("Throwing") == true
			and (root.Position - at).Magnitude <= 12
		then
			n += 1
		end
	end
	return n
end
local rescues = 0

local function safeSpot(): CFrame?
	local map = workspace:FindFirstChild("Map")
	local spawnFolder = map and map:FindFirstChild("Spawn")
	local spawn = spawnFolder and spawnFolder:FindFirstChild("SpawnLocation")
	if spawn and spawn:IsA("BasePart") then
		return spawn.CFrame + Vector3.new(0, spawn.Size.Y / 2 + 4, 0)
	end
	local line = map and map:FindFirstChild("ThrowOrigin")
	if line and line:IsA("BasePart") then
		return line.CFrame * CFrame.new(0, 5, 20)
	end
	return nil
end

function FallGuard:Check(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return false
	end
	if not Logic.Below(root.Position.Y) then
		if root.Position.Y > Config.MinY + 60 then
			lastSafe[player] = { Position = root.Position, At = os.clock(), Phase = throwPhase(player) }
		end
		return false
	end
	local now = os.clock()
	if not Logic.Due(now, last[player]) then
		return false
	end
	local spot = safeSpot()
	if not spot then
		return false
	end
	last[player] = now
	rescues += 1
	local safe = lastSafe[player]
	warn(
		string.format(
			"[FallGuard] %s under the map at y=%.0f (Throwing=%s Training=%s phase=%s): back on the spawn; last above at %s %.1fs ago (phase %s, other throwers near %d)",
			player.Name,
			root.Position.Y,
			tostring(player:GetAttribute("Throwing")),
			tostring(player:GetAttribute("Training")),
			throwPhase(player),
			if safe then string.format("(%.0f, %.1f, %.0f)", safe.Position.X, safe.Position.Y, safe.Position.Z) else "?",
			if safe then now - safe.At else -1,
			if safe then safe.Phase else "?",
			if safe then throwersNear(player, safe.Position) else 0
		)
	)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(spot)
	return true
end

function FallGuard:DebugRescues(): number
	return rescues
end

function FallGuard:Init()
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
		lastSafe[player] = nil
	end)
end

function FallGuard:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Config.CheckSeconds then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			self:Check(player)
		end
	end)
end

return FallGuard
