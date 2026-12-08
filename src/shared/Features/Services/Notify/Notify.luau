-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (unchanged)
local RunService = game:GetService("RunService")
local Notifications = require(script.Parent.Notifications)

export type Notification = {
	id: number,
	kind: string,
	text: string,
	duration: number,
}

type Message = { kind: string, text: string, duration: number }
type Listener = (string, string, number) -> ()

local Notify = {
	MaxVisible = 5,
	DefaultDuration = 1, -- Seconds at full size, before fading out.
}
local Listeners: { [Listener]: boolean } = {}
local pending: { Message } = {}
local kinds = { error = true, success = true, info = true, warning = true }

local function deliver(callback: Listener, message: Message)
	local ok, messageError = pcall(callback, message.kind, message.text, message.duration)
	if not ok then
		warn("Notify subscriber failed: " .. tostring(messageError))
	end
end

local function publish(message: Message)
	if next(Listeners) == nil then
		-- The UI can mount later than a gameplay script sends its first message.
		table.insert(pending, message)
		if #pending > Notify.MaxVisible then
			table.remove(pending, 1)
		end
		return
	end

	for callback in pairs(table.clone(Listeners)) do
		if Listeners[callback] then
			deliver(callback, message)
		end
	end
end

function Notify:Init()
	Notifications:Init(function(kind, text, duration)
		publish({ kind = kind, text = text, duration = duration })
	end)
end

function Notify:Subscribe(callback: Listener): () -> ()
	assert(RunService:IsClient(), "Notify:Subscribe is for client UI only")
	Listeners[callback] = true
	self:Init()

	local queued = pending
	pending = {}
	for _, message in ipairs(queued) do
		deliver(callback, message)
	end

	return function()
		Listeners[callback] = nil
	end
end

local function makeMessage(kind: string, text: string, duration: number?): Message
	assert(kinds[kind], "Unknown notification kind: " .. tostring(kind))
	assert(type(text) == "string" and text ~= "", "Notification text must not be empty")
	local displayDuration = duration or Notify.DefaultDuration
	assert(
		type(displayDuration) == "number" and displayDuration >= 0 and displayDuration < math.huge,
		"Notification duration must be a finite, non-negative number"
	)
	return { kind = kind, text = text, duration = math.min(displayDuration, 30) }
end

-- Client: Notify:Show("error", "Message")
-- Server: Notify:Show("error", "Message", player)
function Notify:Show(kind: string, text: string, player: Player?, duration: number?)
	local message = makeMessage(kind, text, duration)
	if RunService:IsServer() then
		assert(player, "Server notifications need a player; use Notify:ShowAll to notify everyone")
		Notifications:Send(player, message.kind, message.text, message.duration)
	else
		assert(player == nil, "Client notifications are local; omit the player argument")
		self:Init()
		publish(message)
	end
end

function Notify:ShowError(text: string, player: Player?, duration: number?)
	self:Show("error", text, player, duration)
end

function Notify:ShowSuccess(text: string, player: Player?, duration: number?)
	self:Show("success", text, player, duration)
end

function Notify:ShowInfo(text: string, player: Player?, duration: number?)
	self:Show("info", text, player, duration)
end

function Notify:ShowAll(kind: string, text: string, duration: number?)
	assert(RunService:IsServer(), "Notify:ShowAll is for the server only")
	local message = makeMessage(kind, text, duration)
	Notifications:SendAll(message.kind, message.text, message.duration)
end

return Notify
