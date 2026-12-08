--!strict
-- Dumbbell stands (#47): publishes on every plot what its stand shows, for every client to render:
-- plot attribute DumbbellTier = the owner's tier (index into Config/Dumbbells.Tiers); nil while the plot has no
-- owner or the owner's data is not loaded yet;
-- plot attribute StandCFrame = where the stand goes on the floor: Station.<Stand.Anchor> if the map has that
-- part, else Stand.Offset from Station.<Stand.FallbackAnchor>;
-- plot attribute TrainCFrame = where the owner stands while training (#49): TrainPad.Snap from
-- Station.<TrainPad.Anchor>, on the floor, turned by Snap.Yaw (towards the plot; the stand is ahead on the right).
-- Clients (Controllers/Training/DumbbellStands) build the model themselves. This service only reads saved data and
-- the Map contract (Map.Plots.Plot<N>, attr Owner set by PlotService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Dumbbells = require(Shared.Config.Dumbbells)

local DumbbellStands = { Priority = 57 }

local MAP_WAIT_SECONDS = 30

local bound: { [Model]: RBXScriptConnection } = {}

local function ownerOf(plot: Model): Player?
	local owner = plot:GetAttribute("Owner")
	if type(owner) ~= "number" or owner == 0 then
		return nil
	end
	for _, player in Players:GetPlayers() do
		if player.UserId == owner then
			return player
		end
	end
	return nil
end

local function standCFrame(plot: Model): CFrame?
	local station = plot:FindFirstChild("Station")
	if not station then
		return nil
	end
	local stand = Dumbbells.Stand
	local anchor = station:FindFirstChild(stand.Anchor)
	if anchor and anchor:IsA("BasePart") then
		return anchor.CFrame
	end
	local fallback = station:FindFirstChild(stand.FallbackAnchor)
	if fallback and fallback:IsA("BasePart") then
		return fallback.CFrame * CFrame.new(stand.Offset.X, stand.Offset.Y, stand.Offset.Z)
	end
	return nil
end

local function trainCFrame(plot: Model): CFrame?
	local station = plot:FindFirstChild("Station")
	local anchor = station and station:FindFirstChild(Dumbbells.TrainPad.Anchor)
	if not anchor or not anchor:IsA("BasePart") then
		return nil
	end
	local snap = Dumbbells.TrainPad.Snap
	return anchor.CFrame * CFrame.new(snap.X, snap.Y, snap.Z) * CFrame.Angles(0, math.rad(snap.Yaw), 0)
end

local function publish(plot: Model)
	local player = ownerOf(plot)
	local data = player and Data[player]
	local tier: number? = nil
	if data then
		local _, index = Dumbbells.Get(data.DumbbellTier())
		tier = index
	end
	local stand = standCFrame(plot)
	plot:SetAttribute("StandCFrame", stand)
	plot:SetAttribute("TrainCFrame", trainCFrame(plot))
	plot:SetAttribute("DumbbellTier", tier)
	if player then
		player:SetAttribute("DumbbellTier", tier) -- everyone needs the trainer's tier (rep speed of the lift)
	end
end

local function publishFor(player: Player)
	for plot in bound do
		if plot:GetAttribute("Owner") == player.UserId then
			publish(plot)
		end
	end
end

local function bind(plot: Instance)
	if not plot:IsA("Model") or bound[plot] then
		return
	end
	bound[plot] = plot:GetAttributeChangedSignal("Owner"):Connect(function()
		publish(plot)
	end)
	publish(plot)
end

local function unbind(plot: Instance)
	local connection = bound[plot :: Model]
	if connection then
		connection:Disconnect()
		bound[plot :: Model] = nil
	end
end

local function watch(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	data.DumbbellTier.Changed(function()
		publishFor(player)
	end)
	publishFor(player)
end

-- The stand of a player's plot right now (Studio scenarios through the DebugBridge).
function DumbbellStands:DebugState(player: Player)
	for plot in bound do
		if plot:GetAttribute("Owner") == player.UserId then
			return {
				Plot = plot.Name,
				Tier = plot:GetAttribute("DumbbellTier"),
				HasCFrame = plot:GetAttribute("StandCFrame") ~= nil,
			}
		end
	end
	return nil
end

function DumbbellStands:Start()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end

	local map = workspace:WaitForChild("Map", MAP_WAIT_SECONDS)
	local plots = map and map:WaitForChild("Plots", MAP_WAIT_SECONDS)
	if not plots then
		warn("[Dumbbells] Map.Plots not found: no stands are published")
		return
	end
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(unbind)
	for _, plot in plots:GetChildren() do
		bind(plot)
	end
end

return DumbbellStands
