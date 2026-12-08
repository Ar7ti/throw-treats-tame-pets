--!strict
-- Shared HUD glue (#20, #27, #28), client only: the layout slots for the current safe area (Logic/HudLayout), the
-- throw phase (read-only from Screens/Throw/_ThrowStore), and overlay flags that screens raise while they cover
-- the middle of the screen ("Offline" window, "Egg" opening), so others can step aside.
-- Hud.useSlots() -> (slots, scale) Hud.useThrowPhase() -> phase Hud.useRightHidden() -> bool
-- Hud.SetOverlay(name, on) Hud.HasOverlay() Hud.useOverlay(name?) -> bool
-- Hud.useSideSlide() -> binding 0..1: the side buttons slide off while the Inventory panel is open (#76)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local UiScale = require(script.Parent.UiScale)
local IsTouch = require(script.Parent.useIsTouch)
local useUiScale = require(script.Parent.useUiScale)
local ThrowStore = require(script.Parent.Parent.Screens.Throw._ThrowStore)
local ShopState = require(script.Parent.Parent.Screens.Shop._State)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)

local Hud = {}

local overlays: { [string]: boolean } = {}
local listeners: { [number]: () -> () } = {}
local nextId = 0

local function fire()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

local function subscribe(listener: () -> ()): () -> ()
	nextId += 1
	local id = nextId
	listeners[id] = listener
	return function()
		listeners[id] = nil
	end
end

function Hud.SetOverlay(name: string, on: boolean)
	if (overlays[name] == true) ~= on then
		overlays[name] = if on then true else nil
		fire()
	end
end

-- Any overlay (or the named one) on screen.
function Hud.HasOverlay(name: string?): boolean
	if name then
		return overlays[name] == true
	end
	return next(overlays) ~= nil
end

function Hud.useOverlay(name: string?): boolean
	local value, setValue = React.useState(Hud.HasOverlay(name))
	React.useEffect(function()
		setValue(Hud.HasOverlay(name))
		return subscribe(function()
			setValue(Hud.HasOverlay(name))
		end)
	end, { name })
	return value
end

-- Screens raise a flag while mounted-and-shown; this keeps it in sync and clears it on unmount.
function Hud.useOverlayFlag(name: string, shown: boolean)
	React.useEffect(function()
		Hud.SetOverlay(name, shown)
		return function()
			Hud.SetOverlay(name, false)
		end
	end, { shown })
end

function Hud.ThrowPhase(): string
	return ThrowStore.Get().Phase
end

function Hud.OnThrowLine(): boolean
	return ThrowStore.Get().CanThrow == true
end

function Hud.useThrowPhase(): string
	local phase, setPhase = React.useState(ThrowStore.Get().Phase)
	React.useEffect(function()
		setPhase(ThrowStore.Get().Phase)
		return ThrowStore.Subscribe(function(state)
			setPhase(state.Phase)
		end)
	end, {})
	return phase
end

-- The right column (PETS, POWER, $/s) steps aside while the vertical throw meter is up.
function Hud.useRightHidden(): boolean
	return HudLayout.RightColumnHidden(Hud.useThrowPhase())
end

-- Size of the HUD's ScreenGui (safe area), else the viewport.
local function screenSize(): Vector2
	local player = Players.LocalPlayer
	local gui = player and player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("React")
	if gui and gui:IsA("ScreenGui") and gui.AbsoluteSize.X > 0 then
		return gui.AbsoluteSize
	end
	return UiScale.viewport()
end

function Hud.useSlots(): (HudLayout.Slots, number)
	local scale = useUiScale()
	local touch = IsTouch.use()
	local size, setSize = React.useState(screenSize())
	React.useEffect(function()
		local player = Players.LocalPlayer
		local gui = player:WaitForChild("PlayerGui"):FindFirstChild("React")
		setSize(screenSize())
		if not gui then
			return
		end
		local connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			setSize(screenSize())
		end)
		return function()
			connection:Disconnect()
		end
	end, {})
	return HudLayout.Compute(size.X, size.Y, scale, touch), scale
end

-- How far the side buttons have slid off the screen (#76): a binding from 0 (in place) to 1 (gone) that glides
-- while the Inventory panel opens and back when it closes (Config/Hud.Inventory.SlideSeconds). The left column
-- moves out to the left, the Animals button out to the right; each screen maps the value to its own offset.
function Hud.useSideSlide(): any
	local open = ShopState.useCurrent() == HudConfig.Inventory.Window
	local value, setValue = React.useBinding(if open then 1 else 0)
	local current = React.useRef(if open then 1 else 0)
	React.useEffect(function()
		local goal = if open then 1 else 0
		if current.current == goal then
			return
		end
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt: number)
			local step = dt / math.max(HudConfig.Inventory.SlideSeconds, 0.01)
			local now = current.current
			now = if goal > now then math.min(goal, now + step) else math.max(goal, now - step)
			current.current = now
			-- ease out: fast off the mark, soft at the end
			local eased = if goal == 1 then 1 - (1 - now) ^ 2 else now ^ 2
			setValue(eased)
			if now == goal then
				connection:Disconnect()
			end
		end)
		return function()
			connection:Disconnect()
		end
	end, { open })
	return value
end

return Hud
