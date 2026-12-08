-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (src/shared/Features/Services/Settings/GameSettings.luau; keys and
-- checks moved to Config/Settings + Logic/Settings, Net "SetSetting" instead of Networker, a throttled send for
-- dragged sliders with an echo grace, and the saved values load in the background so a controller can require it
-- before the player's data arrived)
-- Client settings shared by the Settings window and everything that reacts to it (Controllers/SettingsApply,
-- PlotPets, HeldPets). Changes apply locally right away; the server saves them (Services/Settings) and replicates the
-- same value back. Client only.
-- GameSettings.Get() -> Logic/Settings.Values GameSettings.Set(key, value)
-- GameSettings.Subscribe(fn(values)) -> unsubscribe (fn is called on every change, not on subscribe)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Settings)
local Logic = require(ReplicatedStorage.Shared.Logic.Settings)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local GameSettings = {}

local listeners: { [(Logic.Values) -> ()]: boolean } = {}
local current: Logic.Values = Logic.Defaults()
local changedAt: { [string]: number } = {} -- os.clock() of the last local change per key (echo grace)
local sentAt: { [string]: number } = {}
local pending: { [string]: boolean } = {} -- a trailing send is scheduled for this key

local function notify()
	for listener in listeners do
		task.spawn(listener, current)
	end
end

local function send(key: string)
	sentAt[key] = os.clock()
	pending[key] = nil
	Net.Event("SetSetting"):FireServer(key, (current :: any)[key])
end

-- At most Client.SendPerSecond per key; the last value always goes out (trailing send).
local function queueSend(key: string)
	local gap = 1 / Config.Client.SendPerSecond
	local since = os.clock() - (sentAt[key] or -math.huge)
	if since >= gap then
		send(key)
	elseif not pending[key] then
		pending[key] = true
		task.delay(gap - since, function()
			if pending[key] then
				send(key)
			end
		end)
	end
end

local function readSaved(saved: any)
	local values = Logic.Read(saved)
	local now = os.clock()
	local updated = table.clone(current) :: any
	local changed = false
	for key in Config.Defaults do
		local recent = changedAt[key] and now - changedAt[key] < Config.Client.EchoGraceSeconds
		if not recent and updated[key] ~= (values :: any)[key] then
			updated[key] = (values :: any)[key]
			changed = true
		end
	end
	if changed then
		current = updated
		notify()
	end
end

function GameSettings.Get(): Logic.Values
	return current
end

function GameSettings.Set(key: string, value: any)
	local ok, cleaned = Logic.Accept(key, value)
	if not ok then
		warn("[GameSettings] unknown setting or wrong type: " .. tostring(key))
		return
	end
	changedAt[key] = os.clock()
	if (current :: any)[key] == cleaned then
		return
	end
	local updated = table.clone(current) :: any
	updated[key] = cleaned
	current = updated
	notify()
	queueSend(key)
end

function GameSettings.Subscribe(listener: (Logic.Values) -> ()): () -> ()
	listeners[listener] = true
	return function()
		listeners[listener] = nil
	end
end

-- Saved values: Data.client yields until the player's data arrived, so it loads in its own thread.
task.spawn(function()
	local ok, err = pcall(function()
		local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).client
		local node = (Data :: any).Settings
		local function refresh()
			readSaved(node())
		end
		node.Changed(refresh)
		for key in Config.Defaults do
			local child = node[key]
			if child then
				child.Changed(refresh)
			end
		end
		refresh()
	end)
	if not ok then
		warn(`[GameSettings] saved settings not loaded: {err}`)
	end
end)

return GameSettings
