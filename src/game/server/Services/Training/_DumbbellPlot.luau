--!strict
-- Helper (not a service): the plot and station parts of a player by the Map contract
-- (Map.Plots.Plot<N>, attr Owner = UserId; Station inside it). Used by the dumbbell services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)

local DumbbellPlot = {}

function DumbbellPlot.Of(player: Player): Model?
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("Owner") == player.UserId then
			return plot
		end
	end
	return nil
end

-- Station.<name> or Station.<name>.<child> of the player's own plot.
function DumbbellPlot.Part(player: Player, name: string, child: string?): BasePart?
	local plot = DumbbellPlot.Of(player)
	local station = plot and plot:FindFirstChild("Station")
	local found = station and station:FindFirstChild(name)
	if found and child then
		found = found:FindFirstChild(child)
	end
	return if found and found:IsA("BasePart") then found else nil
end

-- The character's root part and humanoid while it is alive.
function DumbbellPlot.Body(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

-- Does the server see the player inside the BUY circle's cylinder of their own plot (
-- Config/WalkIn.Zones.BuyPad on Config/Dumbbells.BuyPad, + WalkIn.Rules.ServerMargin)?
function DumbbellPlot.OnBuyPad(player: Player): boolean
	local pad = DumbbellPlot.Part(player, Config.BuyPad.Model, Config.BuyPad.Part)
	return WalkIn.ServerContains(player, pad, WalkInConfig.Zones.BuyPad)
end

return DumbbellPlot
