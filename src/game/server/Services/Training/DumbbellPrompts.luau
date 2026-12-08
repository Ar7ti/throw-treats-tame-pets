--!strict
-- The hold-E prompt on the yellow BUY circle (#75, no upgrade window). The server keeps one
-- ProximityPrompt in the pad part of every plot (Map.Plots.Plot<N>.Station.<BuyPad.Model>.<BuyPad.Part>,
-- Config/Dumbbells.Prompt): ObjectText = the name of the owner's NEXT tier, ActionText = "Upgrade". It is off while
-- the plot has no owner and at the last tier (the billboard says MAX). Stations of other plots are parked outside
-- Workspace on every client (Controllers/PlotPresentation), so a player only ever sees the prompt of their own.
-- Triggered -> the plot's owner buys the next tier through Services/Training/DumbbellShop (which checks the pad,
-- the cash and the tier again); anybody else's trigger is ignored.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local DumbbellShop = require(script.Parent.DumbbellShop)
local ServerEnabled = require(ReplicatedStorage.Shared.Config.WalkIn).Rules.ServerEnabledAttribute

local DumbbellPrompts = { Priority = 62 }

local MAP_WAIT_SECONDS = 30

local bound: { [Model]: { RBXScriptConnection } } = {}

local function padPart(plot: Model): BasePart?
	local station = plot:FindFirstChild("Station")
	local model = station and station:FindFirstChild(Config.BuyPad.Model)
	local part = model and model:FindFirstChild(Config.BuyPad.Part)
	return if part and part:IsA("BasePart") then part else nil
end

local function promptOf(plot: Model): ProximityPrompt?
	local part = padPart(plot)
	if not part then
		return nil
	end
	local found = part:FindFirstChild(Config.Prompt.Name)
	if found and found:IsA("ProximityPrompt") then
		return found
	end
	local settings = Config.Prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = settings.Name
	prompt.ActionText = settings.ActionText
	prompt.HoldDuration = settings.HoldSeconds
	prompt.MaxActivationDistance = settings.MaxDistance
	prompt.KeyboardKeyCode = (Enum.KeyCode :: any)[settings.Key] or Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Enabled = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player: Player)
		DumbbellPrompts:Trigger(plot, player)
	end)
	return prompt
end

-- What a finished hold on `plot`'s pad does: only the plot's owner buys (anybody else gets NotOwner, and
-- DumbbellShop checks the buyer is over the pad of THEIR OWN plot again).
function DumbbellPrompts:Trigger(plot: Model, player: Player): (boolean, string)
	local owner = plot:GetAttribute("Owner")
	if type(owner) ~= "number" or owner == 0 or owner ~= player.UserId then
		return false, "NotOwner"
	end
	return DumbbellShop:BuyNext(player)
end

local function refresh(plot: Model)
	local prompt = promptOf(plot)
	if not prompt then
		return
	end
	local owner = plot:GetAttribute("Owner")
	local tier = plot:GetAttribute("DumbbellTier")
	local nextTier = if type(tier) == "number" then Config.Next(tier) else nil
	prompt.ObjectText = if nextTier then nextTier.Name else ""
	local on = type(owner) == "number" and owner ~= 0 and nextTier ~= nil
	-- also as an attribute: the owner's client shows the prompt only inside the BUY circle's cylinder
	-- (Controllers/UpgradeCircles writes its local Enabled from this and the cylinder, Config/WalkIn)
	prompt:SetAttribute(ServerEnabled, on)
	prompt.Enabled = on
end

local function bind(plot: Instance)
	if not plot:IsA("Model") or bound[plot] then
		return
	end
	local function update()
		refresh(plot)
	end
	bound[plot] = {
		plot:GetAttributeChangedSignal("Owner"):Connect(update),
		plot:GetAttributeChangedSignal("DumbbellTier"):Connect(update),
	}
	update()
end

local function unbind(plot: Instance)
	local connections = bound[plot :: Model]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		bound[plot :: Model] = nil
	end
end

-- Studio scenarios (DebugBridge): the prompt of a player's own plot as the server set it.
function DumbbellPrompts:DebugState(player: Player)
	for plot in bound do
		if plot:GetAttribute("Owner") == player.UserId then
			local prompt = promptOf(plot)
			return {
				Enabled = prompt ~= nil and prompt.Enabled,
				ObjectText = if prompt then prompt.ObjectText else "",
				ActionText = if prompt then prompt.ActionText else "",
				HoldSeconds = if prompt then prompt.HoldDuration else -1,
			}
		end
	end
	return nil
end

-- Studio scenarios: what a finished hold does (the engine fires Triggered with the player who held it).
function DumbbellPrompts:DebugTrigger(player: Player, plotIndex: number?)
	for plot in bound do
		local mine = plot:GetAttribute("Owner") == player.UserId
		if (plotIndex and plot:GetAttribute("PlotIndex") == plotIndex) or (not plotIndex and mine) then
			local ok, reason = DumbbellPrompts:Trigger(plot, player)
			return { Ok = ok, Reason = reason }
		end
	end
	return { Ok = false, Reason = "NoPlot" }
end

function DumbbellPrompts:Start()
	local map = workspace:WaitForChild("Map", MAP_WAIT_SECONDS)
	local plots = map and map:WaitForChild("Plots", MAP_WAIT_SECONDS)
	if not plots then
		warn("[Dumbbells] Map.Plots not found: no upgrade prompts")
		return
	end
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(unbind)
	for _, plot in plots:GetChildren() do
		bind(plot)
	end
end

return DumbbellPrompts
