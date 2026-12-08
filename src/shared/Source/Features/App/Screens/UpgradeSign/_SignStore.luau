--!strict
-- Client-only state shared by Controllers/_UpgradeSignCard (writes) and Screens/UpgradeSign/UpgradeSignPill (reads):
-- the owner's nearest upgrade sign while they stand within Config/UpgradeSigns.Pill.Studs of it (fix
-- round: on a phone the in-world BUY button is too small to tap, so a >= 44 px BUY pill mirrors it on the screen).
-- Helper ("_"), not a screen. Everything shown is the card's own sign (Logic/UpgradeSigns from server attributes).
-- Store.Get() -> State Store.Set(patch) Store.Subscribe(fn) -> unsubscribe
-- Store.Actions.Press() the same press the card's own button runs (set by the card helper)
local Store = {}

export type State = {
	Shown: boolean, -- the owner stands near one of their signs
	Kind: string, -- "Slots" | "Dumbbell"
	State: string, -- "Buy" | "Short" | "Max"
	Title: string,
	LevelLine: string,
	Price: string,
	PoppedAt: number, -- os.clock() of the last level bought through a sign (0 = none): the pill pops "+1 LEVEL"
}

local state: State = {
	Shown = false,
	Kind = "",
	State = "Buy",
	Title = "",
	LevelLine = "",
	Price = "",
	PoppedAt = 0,
}
local listeners: { [number]: (State) -> () } = {}
local nextId = 0

Store.Actions = {
	Press = function() end,
}

function Store.Get(): State
	return state
end

-- Only a real change notifies (the card helper calls this a few times a second).
function Store.Set(patch: { [string]: any })
	local changed = false
	local nextState = table.clone(state) :: any
	for key, value in patch do
		if nextState[key] ~= value then
			nextState[key] = value
			changed = true
		end
	end
	if not changed then
		return
	end
	state = nextState
	for _, listener in listeners do
		task.spawn(listener, state)
	end
end

function Store.Subscribe(listener: (State) -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

return Store
