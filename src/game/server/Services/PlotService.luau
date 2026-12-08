--!strict
-- Gives every player a plot on join (the lowest free workspace.Map.Plots.PlotN, by the Map contract: attrs PlotIndex,
-- Owner = 0 | UserId) and frees it on leave. Publishes what stands on each plot for every client to render:
-- plot attribute PetsJson = JSON { [slot] = { Uid, Id, Mutation, At?, Rate, Level } }, OwnerName = display name,
-- player attribute PlotIndex. Clients (Controllers/PlotPets) build, move and animate the pets themselves.
-- Rate = that pet's $/s as IncomeService pays it (Logic/PetEconomy.PetRate with the owner's best pet),
-- shown on its name tag and in its "+$N" popups. An egg pet's rate follows the owner's best pet, so the plot is
-- re-published whenever the owner's pets change (a new best pet raises every egg pet on the plot).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local EggIncome = require(ReplicatedStorage.Shared.Logic.EggIncome)
local PetEconomy = require(ReplicatedStorage.Shared.Logic.PetEconomy)
local PetLevel = require(ReplicatedStorage.Shared.Logic.PetLevel)

local PlotService = { Priority = 40 }

local plotOf: { [Player]: Model } = {}
local petPositions: { [Model]: { [string]: Vector3 } } = {}
local unsubscribePets: { [Player]: () -> () } = {}

local function plots(): { Model }
	local map = workspace:WaitForChild("Map", 30)
	local folder = map and map:WaitForChild("Plots", 30)
	local list: { Model } = {}
	if folder then
		for _, plot in folder:GetChildren() do
			if plot:IsA("Model") and type(plot:GetAttribute("PlotIndex")) == "number" then
				table.insert(list, plot)
			end
		end
	end
	table.sort(list, function(a, b)
		return (a:GetAttribute("PlotIndex") :: number) < (b:GetAttribute("PlotIndex") :: number)
	end)
	return list
end

function PlotService:PlotOf(player: Player): Model?
	return plotOf[player]
end

-- Re-publish the player's plot contents (call after any change to data.Plot).
function PlotService:Publish(player: Player, placedUid: string?, point: Vector3?)
	local plot = plotOf[player]
	local data = Data[player]
	if not plot or not data then
		return
	end
	local pets = data.Pets()
	local positions = petPositions[plot] or {}
	local active = {}
	if placedUid then
		positions[placedUid] = point
	end
	local best = EggIncome.BestRate(pets)
	local out: { [string]: any } = {}
	for slot, uid in data.Plot() do
		local owned = pets[uid]
		if owned then
			local position = positions[uid]
			out[slot] = {
				Uid = uid,
				Id = owned.Id,
				Mutation = owned.Mutation,
				At = if position then { position.X, position.Z } else nil,
				Rate = PetEconomy.PetRate(owned.Id, owned.Mutation, best, owned.Level),
				Level = PetLevel.Read(owned.Level), -- Frosty's pet level (the tag shows "Lv N" past 1)
			}
			active[uid] = true
		end
	end
	for uid in positions do
		if not active[uid] then
			positions[uid] = nil
		end
	end
	petPositions[plot] = positions
	local encoded = HttpService:JSONEncode(out)
	if plot:GetAttribute("PetsJson") ~= encoded then
		plot:SetAttribute("PetsJson", encoded)
	end
end

local function assign(player: Player)
	if plotOf[player] then
		return
	end
	for _, plot in plots() do
		if plot:GetAttribute("Owner") == 0 or plot:GetAttribute("Owner") == nil then
			plot:SetAttribute("Owner", player.UserId)
			plot:SetAttribute("OwnerName", player.DisplayName)
			plot:SetAttribute("PetsJson", "{}")
			plot:SetAttribute("IncomeRate", 0)
			plotOf[player] = plot
			player:SetAttribute("PlotIndex", plot:GetAttribute("PlotIndex"))
			break
		end
	end
	if not plotOf[player] then
		warn(`[Plot] no free plot for {player.Name}`)
		return
	end
	local data = Data.Service:waitForData(player)
	if data and player.Parent == Players and plotOf[player] then
		PlotService:Publish(player)
		if not unsubscribePets[player] then
			unsubscribePets[player] = data.Pets.Changed(function()
				PlotService:Publish(player)
			end)
		end
	end
end

local function release(player: Player)
	local plot = plotOf[player]
	plotOf[player] = nil
	local unsubscribe = unsubscribePets[player]
	unsubscribePets[player] = nil
	if unsubscribe then
		unsubscribe()
	end
	if plot then
		petPositions[plot] = nil
		plot:SetAttribute("Owner", 0)
		plot:SetAttribute("OwnerName", "")
		plot:SetAttribute("PetsJson", "{}")
		plot:SetAttribute("IncomeRate", 0)
	end
end

function PlotService:Start()
	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(assign, player)
	end
end

return PlotService
