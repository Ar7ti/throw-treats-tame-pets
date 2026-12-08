--!strict
-- Client-only queue of zone mastery rewards (Config/Mastery.Remote from Services/Mastery). Helper ("_"), not a screen:
-- the reward arrives at the landing, while RootUI shows only the throw cutscene (MasteryPill is unmounted then), so the
-- connection lives here, made once, and the pill pops the oldest reward when the HUD is back.
-- Store.Peek() -> Reward? Store.Pop() Store.Subscribe(fn) -> unsubscribe
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Mastery)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local Store = {}

export type Reward = {
	Zone: string,
	Milestone: number,
	Cash: number,
	PotionLuck: number,
	PotionSeconds: number,
	Power: number,
}

local MAX_QUEUE = 4 -- bounded: older ones are dropped (a Studio DebugAdd can pay many at once)
local queue: { Reward } = {}
local listeners: { [number]: () -> () } = {}
local nextId = 0
local connected = false

local function fire()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

local function connect()
	if connected then
		return
	end
	connected = true
	task.spawn(function()
		Net.Event(Config.Remote).OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" or type(payload.Milestone) ~= "number" then
				return
			end
			table.insert(queue, {
				Zone = tostring(payload.Zone or ""),
				Milestone = payload.Milestone,
				Cash = tonumber(payload.Cash) or 0,
				PotionLuck = tonumber(payload.PotionLuck) or 0,
				PotionSeconds = tonumber(payload.PotionSeconds) or 0,
				Power = tonumber(payload.Power) or 0,
			})
			while #queue > MAX_QUEUE do
				table.remove(queue, 1)
			end
			fire()
		end)
	end)
end

function Store.Peek(): Reward?
	connect()
	return queue[1]
end

function Store.Pop()
	if table.remove(queue, 1) then
		fire()
	end
end

function Store.Subscribe(listener: () -> ()): () -> ()
	connect()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

-- Connect at require time (the HUD mounts after the player's data arrived, before any throw).
connect()

return Store
