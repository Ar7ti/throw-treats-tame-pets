--!strict
-- Client-only state shared by Controllers/Throw (writes) and Screens/Throw/ThrowHud (reads). Helper ("_"), not a
-- screen. Everything shown comes from the server's ThrowStart / ThrowLaunched / ThrowRevealed (invariant 5);
-- the only local value is the marker animation, drawn with the same Logic/Meter the server validates against.
-- Phase: "Idle" -> "Starting" (asking the server) -> "Meter" (cutscene, marker moving) -> "Spin" (tapped) -> "Flying"
-- -> "Landed" -> "Gift" (the treat pops into a gift box) -> "Guess" (the box shakes, letters open; then the
-- box opens) -> "Reveal" (the pet jumps out, tap to continue) -> "Idle"
local Store = {}

export type State = {
	Phase: string,
	CanThrow: boolean, -- the player stands on the throw line
	OpenedAt: number, -- os.clock() when the server opened the meter (client receive time)
	Stopped: number?, -- marker position at the tap (client)
	Launch: { [string]: any }?, -- ThrowLaunched payload (own throw)
	Reveal: { [string]: any }?, -- ThrowRevealed payload (own throw)
	FlakeHit: boolean, -- the treat just flew through a golden snowflake (server said Hit)
	FlakeHits: number, -- golden snowflakes passed this flight (luck counter)
	Cutscene: boolean, -- own throw cutscene: RootUI renders only ThrowHud
	SpinEnd: number, -- os.clock() when the spin ends (the treat leaves the hand)
	SpeedUntil: number, -- speed lines visible until this os.clock()
	FlightStart: number, -- os.clock() when the treat left the hand (0 = not flying)
	RevealAt: number, -- os.clock() when the reveal started
	GuessAt: number, -- os.clock() when the gift shakes / letter guess started
	HoldAt: number, -- Spin input (Config/Throw.Input): os.clock() when the press started, 0 = not held
	SuperAt: number, -- os.clock() when the server's launch said SUPER PERFECT (0 = not this throw)
}

local state: State = {
	Phase = "Idle",
	CanThrow = false,
	OpenedAt = 0,
	Stopped = nil,
	Launch = nil,
	Reveal = nil,
	FlakeHit = false,
	FlakeHits = 0,
	Cutscene = false,
	SpinEnd = 0,
	SpeedUntil = 0,
	FlightStart = 0,
	RevealAt = 0,
	GuessAt = 0,
	HoldAt = 0,
	SuperAt = 0,
}
local listeners: { [number]: (State) -> () } = {}
local nextId = 0

-- Set by the controller: what the HUD buttons do.
Store.Actions = {
	Begin = function() end,
	Release = function() end,
	CloseReveal = function() end,
	-- Spin input: the press (with its InputObject, so the controller can match its end) and the release
	SpinHold = function(_input: InputObject?) end,
	SpinRelease = function() end,
}

function Store.Get(): State
	return state
end

function Store.Set(patch: { [string]: any })
	local nextState = table.clone(state) :: any
	for key, value in patch do
		nextState[key] = value
	end
	-- `false` sentinel clears optional tables (nil can't be passed through a table literal).
	for _, key in { "Stopped", "Launch", "Reveal" } do
		if patch[key] == false then
			nextState[key] = nil
		end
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
