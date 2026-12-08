--!strict
-- Which window is open (client only, one at a time): "Treats" | "Dumbbells" (the rack) | "Eggs" | "Packs" | "Daily" | "Animals" (My Animals)
-- | "ThrowPower" (THROW POWER popup) | nil. Opening one closes the others.
-- Screens read it with State.useCurrent(); the map pads (Controllers/ShopPads) and HUD buttons call Open/Toggle.
-- State.Odds = egg id whose ODDS list is shown in the egg window (nil = none); State.useOdds().
-- Studio only: scenarios (own module cache) drive it through LocalPlayer attributes DebugShopWindow / DebugEggOdds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local React = require(ReplicatedStorage.Packages.React)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local State = { Current = nil :: string?, Odds = nil :: string? }

local listeners: { [number]: (string?) -> () } = {}
local nextId = 0

local function fire()
	for _, listener in listeners do
		task.spawn(listener, State.Current)
	end
end

function State.Open(name: string)
	if State.Current ~= name then
		State.Current = name
		soundController:PlaySFX(JuiceConfig.PopIn.OpenSound) -- every window whooshes open
		fire()
	end
end

function State.Close(name: string?)
	if State.Current ~= nil and (name == nil or State.Current == name) then
		State.Current = nil
		soundController:PlaySFX(JuiceConfig.PopIn.CloseSound)
		State.Odds = nil
		fire()
	end
end

function State.ShowOdds(eggId: string?)
	if State.Odds ~= eggId then
		State.Odds = eggId
		fire()
	end
end

function State.Toggle(name: string)
	if State.Current == name then
		State.Close()
	else
		State.Open(name)
	end
end

function State.Subscribe(listener: (string?) -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

function State.useCurrent(): string?
	local current, setCurrent = React.useState(State.Current)
	React.useEffect(function()
		setCurrent(State.Current)
		return State.Subscribe(setCurrent)
	end, {})
	return current
end

function State.useOdds(): string?
	local odds, setOdds = React.useState(State.Odds)
	React.useEffect(function()
		setOdds(State.Odds)
		return State.Subscribe(function()
			setOdds(State.Odds)
		end)
	end, {})
	return odds
end

if RunService:IsStudio() and RunService:IsClient() then
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("DebugShopWindow"):Connect(function()
		local name = player:GetAttribute("DebugShopWindow")
		if type(name) == "string" and name ~= "" then
			State.Open(name)
		else
			State.Close()
		end
	end)
	player:GetAttributeChangedSignal("DebugEggOdds"):Connect(function()
		local eggId = player:GetAttribute("DebugEggOdds")
		State.ShowOdds(if type(eggId) == "string" and eggId ~= "" then eggId else nil)
	end)
end

return State
