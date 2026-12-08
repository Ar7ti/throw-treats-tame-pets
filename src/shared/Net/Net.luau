--!strict
-- Remotes by name, no central list. The server creates them on demand under ReplicatedStorage.Remotes; the
-- client waits for them (bounded by Config/Limits.RemoteWaitSeconds).
--
-- Server: Net.Connect("ThrowRelease", function(player, meter) ... end) -- rate-limited OnServerEvent
-- Net.Handle("BuyTreat", function(player, treatId) return ok end) -- rate-limited OnServerInvoke
-- Net.Event("PetRevealed"):FireClient(player, ...) -- raw RemoteEvent
-- Client: Net.Event("ThrowRelease"):FireServer(0.93)
-- Net.Function("BuyTreat"):InvokeServer("Tangerine")
--
-- Rate limit per player per remote: the optional `perSecond` argument (pass a Config value, e.g.
-- Net.Connect("TreadmillTap", fn, Treadmills.Dash.MaxTapsPerSecond)), else Config/Limits.RequestsPerSecond[name],
-- else .Default; excess calls are dropped (Handle returns nil). Handlers must still validate argument types
-- (invariant 1).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Limits = require(ReplicatedStorage.Shared.Config.Limits)
local RateLimit = require(ReplicatedStorage.Shared.Logic.RateLimit)

local Net = {}

local IS_SERVER = RunService:IsServer()
local FOLDER_NAME = "Remotes"

local function folder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		return existing :: Folder
	end
	if IS_SERVER then
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = ReplicatedStorage
		return created
	end
	local found = ReplicatedStorage:WaitForChild(FOLDER_NAME, Limits.RemoteWaitSeconds)
	assert(found, "Net: ReplicatedStorage.Remotes never appeared")
	return found :: Folder
end

local function get(name: string, className: string): Instance
	assert(type(name) == "string" and name ~= "", "Net: remote name must be a non-empty string")
	local parent = folder()
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing.ClassName == className, `Net: {name} is a {existing.ClassName}, not a {className}`)
		return existing
	end
	if IS_SERVER then
		local remote = Instance.new(className)
		remote.Name = name
		remote.Parent = parent
		return remote
	end
	local found = parent:WaitForChild(name, Limits.RemoteWaitSeconds)
	assert(found, `Net: remote {name} was not created by the server within {Limits.RemoteWaitSeconds}s`)
	return found
end

function Net.Event(name: string): RemoteEvent
	return get(name, "RemoteEvent") :: RemoteEvent
end

function Net.Function(name: string): RemoteFunction
	return get(name, "RemoteFunction") :: RemoteFunction
end

-- Server: per-player, per-remote limiter. Returns true when this request may run.
local limiters: { [Player]: { [string]: RateLimit.RateLimit } } = {}
local customRates: { [string]: number } = {}

function Net.Allow(player: Player, name: string): boolean
	local perPlayer = limiters[player]
	if not perPlayer then
		if player.Parent ~= Players then
			return false
		end
		perPlayer = {}
		limiters[player] = perPlayer
	end
	local limiter = perPlayer[name]
	if not limiter then
		limiter =
			RateLimit.new(customRates[name] or Limits.RequestsPerSecond[name] or Limits.RequestsPerSecond.Default, 1)
		perPlayer[name] = limiter
	end
	return limiter:Allow(os.clock())
end

function Net.Connect(name: string, handler: (Player, ...any) -> (), perSecond: number?): RBXScriptConnection
	assert(IS_SERVER, "Net.Connect is server-only")
	customRates[name] = perSecond
	return Net.Event(name).OnServerEvent:Connect(function(player: Player, ...)
		if not Net.Allow(player, name) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Net] {name} from {player.Name} failed: {err}`)
		end
	end)
end

function Net.Handle(name: string, handler: (Player, ...any) -> ...any, perSecond: number?)
	assert(IS_SERVER, "Net.Handle is server-only")
	customRates[name] = perSecond
	Net.Function(name).OnServerInvoke = function(player: Player, ...)
		if not Net.Allow(player, name) then
			return nil
		end
		local result = table.pack(pcall(handler, player, ...))
		if not result[1] then
			warn(`[Net] {name} from {player.Name} failed: {result[2]}`)
			return nil
		end
		return table.unpack(result, 2, result.n)
	end
end

if IS_SERVER then
	Players.PlayerRemoving:Connect(function(player)
		limiters[player] = nil
	end)
end

return Net
