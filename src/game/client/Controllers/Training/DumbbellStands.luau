--!strict
-- Shows the dumbbell stand of every owned plot to every player (#47). The server publishes plot attributes
-- DumbbellTier + StandCFrame (Services/Training/DumbbellStands); this controller keeps one clone of
-- Assets.Training.Stands.<StandModel> per owned plot in the client folder workspace.DumbbellStands and swaps it
-- the moment the tier changes. Stations (ring, buy pad) of other players stay hidden by PlotPresentation; only the
-- stand is public. Static models: nothing runs per frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Logic = require(ReplicatedStorage.Shared.Logic.Dumbbells)
local DumbbellModels = require(ReplicatedStorage.Shared.Training.DumbbellModels)

local DumbbellStands = {}

local FOLDER = "DumbbellStands"
local MAP_WAIT_SECONDS = 10

type Bound = { Connections: { RBXScriptConnection }, Stand: Model?, Tier: number?, Pop: RBXScriptConnection? }

local bound: { [Model]: Bound } = {}
local folder: Folder? = nil

local function standFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER
	created.Parent = workspace
	folder = created
	return created
end

-- #57: the new stand grows in with a small overshoot and a burst of sparks in its tier's colour.
local function pop(state: Bound, stand: Model, cframe: CFrame, tier: number)
	local settings = Config.StandPop
	local started = os.clock()
	stand:ScaleTo(Logic.PopScale(0))
	stand:PivotTo(cframe)
	local holder = Instance.new("Attachment")
	holder.Name = "PopSparks"
	holder.Position = Vector3.new(0, 2, 0)
	holder.Parent = stand.PrimaryPart
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.35, 0.6)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	emitter.Color = ColorSequence.new(Color3.fromHex(Config.Get(tier).Color):Lerp(Color3.new(1, 1, 1), 0.3))
	emitter.LightEmission = 0.6
	emitter.LightInfluence = 0
	emitter.Parent = holder
	emitter:Emit(settings.Sparks)
	state.Pop = RunService.Heartbeat:Connect(function()
		local t = (os.clock() - started) / settings.Seconds
		if not stand.Parent or t >= 1 then
			if state.Pop then
				state.Pop:Disconnect()
				state.Pop = nil
			end
			if stand.Parent then
				stand:ScaleTo(1)
				stand:PivotTo(cframe)
			end
			return
		end
		stand:ScaleTo(Logic.PopScale(t))
		stand:PivotTo(cframe)
	end)
end

local function clear(state: Bound)
	if state.Pop then
		state.Pop:Disconnect()
		state.Pop = nil
	end
	if state.Stand then
		state.Stand:Destroy()
	end
	state.Stand = nil
	state.Tier = nil
end

local function render(plot: Model, state: Bound)
	local tier = plot:GetAttribute("DumbbellTier")
	local cframe = plot:GetAttribute("StandCFrame")
	if type(tier) ~= "number" or typeof(cframe) ~= "CFrame" then
		clear(state)
		return
	end
	if state.Tier ~= tier or not state.Stand or not state.Stand.Parent then
		local swapped = state.Tier ~= nil and state.Tier ~= tier -- a purchase, not the first time the plot is shown
		clear(state)
		local stand = DumbbellModels.Stand(tier)
		if not stand then
			return
		end
		stand.Name = plot.Name
		stand:SetAttribute("Tier", tier)
		state.Stand = stand
		state.Tier = tier
		stand:PivotTo(cframe)
		stand.Parent = standFolder()
		if swapped then
			pop(state, stand, cframe, tier)
		end
		return
	end
	state.Stand:PivotTo(cframe)
end

local function bind(plot: Instance)
	if not plot:IsA("Model") or bound[plot] then
		return
	end
	local state: Bound = { Connections = {}, Stand = nil, Tier = nil, Pop = nil }
	bound[plot] = state
	for _, name in { "DumbbellTier", "StandCFrame" } do
		table.insert(
			state.Connections,
			plot:GetAttributeChangedSignal(name):Connect(function()
				render(plot, state)
			end)
		)
	end
	render(plot, state)
end

local function unbind(plot: Instance)
	local state = bound[plot :: Model]
	if not state then
		return
	end
	bound[plot :: Model] = nil
	for _, connection in state.Connections do
		connection:Disconnect()
	end
	clear(state)
end

function DumbbellStands:Start()
	local map = workspace:WaitForChild("Map", MAP_WAIT_SECONDS)
	local plots = map and map:WaitForChild("Plots", MAP_WAIT_SECONDS)
	if not plots or not DumbbellModels.Ready() then
		return
	end
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(unbind)
	for _, plot in plots:GetChildren() do
		bind(plot)
	end
end

return DumbbellStands
