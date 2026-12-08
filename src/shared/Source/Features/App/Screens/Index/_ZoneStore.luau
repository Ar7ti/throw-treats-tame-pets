--!strict
-- Client-only queue of zone complete moments (Config/ZoneComplete.Remote from Services/IndexRewards). Helper ("_"), not
-- a screen: the 8th pet of a zone is found at a throw's landing, while RootUI shows only the cutscene (the banner is
-- unmounted then), so the connection lives here, made once, and ZoneCompleteBanner pops the oldest when it can show.
-- Store.Peek() -> Moment? Store.Pop() Store.Subscribe(fn) -> unsubscribe
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.ZoneComplete)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local Store = {}

export type Moment = { Kind: string, Zone: number, Cash: number, Bonus: number }

local MAX_QUEUE = 4 -- bounded
local queue: { Moment } = {}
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
			if type(payload) ~= "table" or (payload.Kind ~= "Found" and payload.Kind ~= "Claimed") then
				return
			end
			table.insert(queue, {
				Kind = payload.Kind,
				Zone = tonumber(payload.Zone) or 0,
				Cash = tonumber(payload.Cash) or 0,
				Bonus = tonumber(payload.Bonus) or 0,
			})
			while #queue > MAX_QUEUE do
				table.remove(queue, 1)
			end
			fire()
		end)
	end)
end

function Store.Peek(): Moment?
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

-- connect at require time (RootUI requires every screen on startup), so nothing sent early is lost
connect()

return Store
