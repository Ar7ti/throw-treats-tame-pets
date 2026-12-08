--!strict
-- Juice (#80): the one client-side feedback module. Looks and sounds only: it never calls a remote, never changes
-- gameplay or saved data. Every effect respects ReducedMotion and is bounded (each animation is one short
-- Heartbeat connection that disconnects itself; nothing loops).
--
-- Juice.Reduced() true -> skip big motion (scale pops, flights, camera); keep sounds
-- Juice.Animate(seconds, step) step(alpha 0..1) every frame, last call with 1; returns cancel()
-- Juice.useCountUp(value, format) React binding of the formatted number counting up to `value`
-- Juice.usePopIn() binding 0.85 -> 1 (Back) played once when the component mounts
-- Juice.Pulse(name) / Juice.usePulse(name) a named swell: any script pulses "Cash", the cash row's UIScale swells
-- Juice.Sound(name, gap?) soundController SFX, at most once per `gap` seconds per name
-- Juice.NearCamera(position, studs) true when `position` is within `studs` of the camera
-- Juice.PopModel(model, from?) a world model drops in (Config/Juice.WorldPop), feet stay planted
-- Juice.Puff(position, count?, color?) one burst of snow at `position` (self-destroying, bounded)
-- Juice.Shake(gui) a refused action: `gui` swings sideways and returns to its place
-- Juice.Kick() small FOV swell for big moments; skipped under a scripted camera
--
-- Timings: Config/Juice. Pure maths: Logic/Juice (tested). Button press squash stays in Common/usePressAnimation
-- and toasts stay in Notify: Juice does not duplicate them.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Juice)
local JuiceLogic = require(ReplicatedStorage.Shared.Logic.Juice)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local Juice = {}

local ATTRIBUTE = Config.ReducedMotionAttribute

-- ReducedMotion: a LocalPlayer attribute (client only, never saved). Follows Roblox's own Reduce Motion setting
-- unless something on this client set the attribute itself.
local function robloxReducedMotion(): boolean
	local ok, value = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and value == true
end

local followsRoblox = false
if RunService:IsClient() then
	local player = Players.LocalPlayer
	if player and player:GetAttribute(ATTRIBUTE) == nil then
		followsRoblox = true
		player:SetAttribute(ATTRIBUTE, robloxReducedMotion())
		pcall(function()
			GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
				if followsRoblox then
					player:SetAttribute(ATTRIBUTE, robloxReducedMotion())
				end
			end)
		end)
	end
end

function Juice.Reduced(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute(ATTRIBUTE) == true
end

-- Runs step(alpha) every frame for `seconds` (alpha 0..1, the last call is exactly 1). Returns a cancel function.
function Juice.Animate(seconds: number, step: (number) -> ()): () -> ()
	if seconds <= 0 then
		step(1)
		return function() end
	end
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		local alpha = math.min((os.clock() - started) / seconds, 1)
		step(alpha)
		if alpha >= 1 and connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	return function()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end
end

-- A binding of format(shown) where `shown` counts up to `value` over Config.CountUp.Seconds (drops show at once,
-- the first render shows the value as is). The binding updates only when the formatted text changes, so React does
-- not re-render: cheap on weak phones.
function Juice.useCountUp(value: number, format: (number) -> string): any
	local text, setText = React.useBinding(format(value))
	local shown = React.useRef(value)
	React.useEffect(function()
		local from = shown.current :: number
		if value <= from or Juice.Reduced() then
			shown.current = value
			setText(format(value))
			return
		end
		local last = ""
		local cancel = Juice.Animate(Config.CountUp.Seconds, function(alpha)
			local current = JuiceLogic.CountUp(from, value, alpha)
			shown.current = current
			local formatted = format(current)
			if formatted ~= last then
				last = formatted
				setText(formatted)
			end
		end)
		return function()
			cancel()
		end
	end, { value })
	return text
end

-- A window opening: a binding that goes Config.PopIn.From -> 1 once, when the component mounts. Multiply it into the
-- window's UIScale. ReducedMotion: 1 at once.
function Juice.usePopIn(): any
	local reduced = React.useRef(Juice.Reduced())
	local scale, setScale = React.useBinding(if reduced.current then 1 else Config.PopIn.From)
	React.useEffect(function()
		if reduced.current then
			return
		end
		local cancel = Juice.Animate(Config.PopIn.Seconds, function(alpha)
			setScale(JuiceLogic.PopIn(alpha, Config.PopIn.From))
		end)
		return function()
			cancel()
		end
	end, {})
	return scale
end

-- Named pulses: Juice.Pulse("Cash") swells every Juice.usePulse("Cash") binding (a UIScale Scale).
local pulseListeners: { [string]: { [number]: () -> () } } = {}
local nextListener = 0

function Juice.Pulse(name: string)
	for _, listener in pulseListeners[name] or {} do
		task.spawn(listener)
	end
end

function Juice.usePulse(name: string): any
	local scale, setScale = React.useBinding(1)
	React.useEffect(function()
		nextListener += 1
		local id = nextListener
		local cancel: (() -> ())? = nil
		local listeners = pulseListeners[name] or {}
		pulseListeners[name] = listeners
		listeners[id] = function()
			if cancel then
				cancel()
			end
			if Juice.Reduced() then
				setScale(1)
				return
			end
			cancel = Juice.Animate(Config.Bump.Seconds, function(alpha)
				setScale(JuiceLogic.Bump(alpha, Config.Bump.Scale))
			end)
		end
		return function()
			listeners[id] = nil
			if cancel then
				cancel()
			end
		end
	end, { name })
	return scale
end

-- SFX through the shared soundController, at most once per `gap` seconds per name (default: no limit).
local soundTimes: { [string]: number } = {}
function Juice.Sound(name: string, gap: number?)
	if name == "" then
		return
	end
	if gap and not JuiceLogic.Allow(soundTimes, name, os.clock(), gap) then
		return
	end
	soundController:PlaySFX(name)
end

function Juice.NearCamera(position: Vector3, studs: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= studs
end

-- Scales `model` (pivot at its feet) from WorldPop.From through WorldPop.Over to its own scale. ReducedMotion: no-op.
function Juice.PopModel(model: Model, from: number?)
	if Juice.Reduced() then
		return
	end
	local pop = Config.WorldPop
	local start = from or pop.From
	local base = model:GetScale()
	local ok = pcall(model.ScaleTo, model, base * start)
	if not ok then
		return
	end
	Juice.Animate(pop.Seconds, function(alpha)
		if model.Parent then
			pcall(model.ScaleTo, model, base * JuiceLogic.PopScale(alpha, start, pop.Over))
		end
	end)
end

-- One burst of soft snow (the effect lives 1.5 s at most, then its part is destroyed).
local puffFolder: Folder? = nil
function Juice.Puff(position: Vector3, count: number?, color: Color3?)
	if Juice.Reduced() then
		return
	end
	if not puffFolder or not puffFolder.Parent then
		local folder = Instance.new("Folder")
		folder.Name = "JuiceEffects"
		folder.Parent = workspace
		puffFolder = folder
	end
	local part = Instance.new("Part")
	part.Name = "Puff"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(6, 11)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Acceleration = Vector3.new(0, -12, 0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rate = 0
	emitter.Parent = part
	part.Parent = puffFolder
	emitter:Emit(count or Config.WorldPop.Puff)
	task.delay(1.5, function()
		part:Destroy()
	end)
end

-- Shakes a GuiObject sideways (Config/Juice.Shake) and puts it back exactly where it was. ReducedMotion: no-op.
local shaking: { [GuiObject]: () -> () } = {}
function Juice.Shake(gui: GuiObject)
	if Juice.Reduced() or shaking[gui] then
		return
	end
	local shake = Config.Shake
	local base = gui.Position
	shaking[gui] = Juice.Animate(shake.Seconds, function(alpha)
		local dx = JuiceLogic.ShakeOffset(alpha, shake.Pixels, shake.Cycles)
		gui.Position = base + UDim2.fromOffset(dx, 0)
		if alpha >= 1 then
			gui.Position = base
			shaking[gui] = nil
		end
	end)
end

-- True while a scripted camera owns the view: the throw cutscene, dumbbell training, any Scriptable camera.
local function cameraBusy(camera: Camera): boolean
	local player = Players.LocalPlayer
	return camera.CameraType ~= Enum.CameraType.Custom or (player ~= nil and player:GetAttribute("Training") == true)
end

-- Small FOV swell (Config/Juice.Kick) that lands back on the FOV it started from. One at a time.
local kicking = false
function Juice.Kick()
	local camera = workspace.CurrentCamera
	if kicking or not camera or Juice.Reduced() or cameraBusy(camera) then
		return
	end
	kicking = true
	local kick = Config.Kick
	local base = camera.FieldOfView
	local done = false
	Juice.Animate(kick.Seconds, function(alpha)
		if done then
			return
		end
		-- A cutscene taking over mid-kick gets the FOV back once and is never touched again.
		if alpha >= 1 or cameraBusy(camera) then
			done = true
			kicking = false
			camera.FieldOfView = base
			return
		end
		camera.FieldOfView = base + kick.Fov * (JuiceLogic.Bump(alpha, 2) - 1)
	end)
end

return Juice
