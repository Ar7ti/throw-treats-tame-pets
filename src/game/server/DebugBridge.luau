--!strict
-- Studio-only door for tools/studio scenarios (execute_luau in the Server datamodel runs in its own module
-- cache, so it talks to the live game through a BindableFunction, never through require).
--
-- local bridge = game:GetService("ServerScriptService"):WaitForChild("DebugBridge", 10)
-- bridge:Invoke("services") -> { "DataProbe", ... } (loaded service names)
-- bridge:Invoke("call", "Monetization", "TestReceipt", userId, "CashPack1") -> service:TestReceipt(...)
-- bridge:Invoke("data", userId) -> deep copy of the player's saved data
-- bridge:Invoke("set", userId, { "Cash" }, 500) -> Data[player].Cash(500) (replicates)
-- bridge:Invoke("notify", userId, "success", "Hello", 5) -> Notify toast (optional seconds)
-- bridge:Invoke("grant", userId, "GoldenEagle", "None") -> PetGrant:Grant (uid), lands in hotbar/backpack
--
-- In-process code can use DebugBridge.Services.<Name> directly. Live servers never create the bindable.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)

local DebugBridge = {
	Services = {} :: { [string]: any },
	Enabled = RunService:IsStudio(),
}

function DebugBridge.Register(name: string, service: any)
	DebugBridge.Services[name] = service
end

local function playerBy(userId: number): Player
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player
	end
	-- Studio test players can have negative / zero ids; fall back to the first player.
	local first = Players:GetPlayers()[1]
	assert(first, "DebugBridge: no players")
	return first
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

local function dataNode(player: Player, path: { string }): any
	local node: any = Data[player]
	assert(node, `DebugBridge: data for {player.Name} not loaded`)
	for _, key in path do
		node = node[key]
	end
	return node
end

local commands = {}

function commands.services(): { string }
	local names = {}
	for name in DebugBridge.Services do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

function commands.call(serviceName: string, method: string, ...: any): ...any
	local service = DebugBridge.Services[serviceName]
	assert(service, `DebugBridge: no service {serviceName}`)
	assert(type(service[method]) == "function", `DebugBridge: {serviceName} has no method {method}`)
	return service[method](service, ...)
end

function commands.data(userId: number): any
	return deepCopy(dataNode(playerBy(userId), {})())
end

function commands.set(userId: number, path: { string }, value: any): any
	local node = dataNode(playerBy(userId), path)
	node(value)
	return deepCopy(node())
end

function commands.notify(userId: number, kind: string, text: string, duration: number?): boolean
	Notify:Show(kind, text, playerBy(userId), duration)
	return true
end

function commands.grant(userId: number, petId: string, mutationId: string?): string?
	local PetGrant = require(ServerScriptService.Game.Lib.PetGrant) :: any
	return PetGrant:Grant(playerBy(userId), petId, mutationId)
end

-- Studio playtests use a mock profile (nothing saved), so these pets are granted on every Studio join if missing.
-- "выдай мне её" (Golden Eagle).
DebugBridge.StudioGrants = { "GoldenEagle" }

local function studioGrants(player: Player)
	for _ = 1, 60 do
		if Data[player] or not player.Parent then
			break
		end
		task.wait(0.5)
	end
	local data = Data[player]
	if not data then
		return
	end
	for _, petId in DebugBridge.StudioGrants do
		local owned = false
		for _, pet in data.Pets() do
			if pet.Id == petId then
				owned = true
				break
			end
		end
		if not owned then
			commands.grant(player.UserId, petId, "None")
			print(`[DebugBridge] Studio grant: {petId} -> {player.Name}`)
		end
	end
end

function DebugBridge.Start()
	if not DebugBridge.Enabled then
		return
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(studioGrants, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(studioGrants, player)
	end
	local old = ServerScriptService:FindFirstChild("DebugBridge")
	if old then
		old:Destroy()
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "DebugBridge"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: string, ...: any)
		local handler = (commands :: any)[command]
		assert(handler, `DebugBridge: unknown command {command}`)
		return handler(...)
	end
	bindable.Parent = ServerScriptService
	print("[DebugBridge] Studio debug bridge ready (ServerScriptService.DebugBridge)")
end

return DebugBridge
