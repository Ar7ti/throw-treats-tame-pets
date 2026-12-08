--!strict
-- Tap-to-buy upgrade signs, server side. The owner's client draws the cards
-- (Controllers/PlotSlotShop: the PET SLOTS board; Controllers/PlotPresentation: the dumbbell BUY sign) and a tap on
-- the BUY button asks Net function Config.Remote(kind) -> (ok, reason). The server never trusts the colour the
-- client showed (invariant 1): it finds the plot the caller OWNS, checks their character is within ReachStuds of
-- that plot's sign, then sells exactly one level through the same code as the hold-E circles:
-- "Slots" -> Services/PlotSlots:Buy(player, "Sign") (price, cap, pay-then-apply there)
-- "Dumbbell" -> Services/Training/DumbbellShop:BuyNext(player, "Sign") (the next tier only, price there)
-- Not enough cash -> a "Need $X more" toast with the server's own numbers. Reasons: Bought, BadKind, NoPlot,
-- NoSign, TooFar, plus whatever the sale returns (Max, NotEnoughCash, NoData ...).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.UpgradeSigns)
local Net = require(Shared.Net.Net)
local Plot = require(Shared.Config.Plot)
local DumbbellShop = require(script.Parent.Training.DumbbellShop)
local PlotSlots = require(script.Parent.PlotSlots)

local UpgradeSignsService = { Priority = 70 }

local function ownPlot(player: Player): Model?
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

-- The part the sign of `kind` is drawn on (the server's copy: clients only park other plots' signs locally).
local function signPart(plot: Model, kind: string): BasePart?
	local found: Instance? = nil
	if kind == "Slots" then
		local shop = plot:FindFirstChild(Plot.SlotShop.Model)
		found = shop and shop:FindFirstChild("Board")
	elseif kind == "Dumbbell" then
		local station = plot:FindFirstChild("Station")
		found = station and station:FindFirstChild("PriceAnchor")
	end
	return if found and found:IsA("BasePart") then found else nil
end

local function inReach(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end
	return (root.Position - part.Position).Magnitude <= Config.ReachStuds
end

function UpgradeSignsService:Buy(player: Player, kind: any): (boolean, string)
	if kind ~= "Slots" and kind ~= "Dumbbell" then
		return false, "BadKind"
	end
	local plot = ownPlot(player)
	if not plot then
		return false, "NoPlot"
	end
	local part = signPart(plot, kind)
	if not part then
		return false, "NoSign"
	end
	if not inReach(player, part) then
		return false, "TooFar"
	end
	if kind == "Slots" then
		return PlotSlots:Buy(player, "Sign")
	end
	return DumbbellShop:BuyNext(player, "Sign")
end

-- Studio scenarios (DebugBridge): the same path a tap takes.
function UpgradeSignsService:DebugBuy(player: Player, kind: any)
	local ok, reason = self:Buy(player, kind)
	return { Ok = ok, Reason = reason }
end

function UpgradeSignsService:Init()
	Net.Handle(Config.Remote, function(player: Player, kind: any)
		return self:Buy(player, kind)
	end, Config.RequestsPerSecond)
end

return UpgradeSignsService
