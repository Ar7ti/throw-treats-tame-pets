--!strict
-- Inventory actions on owned pets (data.Pets, only ever created by Lib/PetGrant). Server-authoritative (invariant 1):
-- PetHold(uid | "") -> data.HeldPet (cosmetic, one pet; "" puts it away). A pet on the plot leaves the plot.
-- PetPlace(uid) -> a free slot while fewer pets than the player's slots stand there (Services/PlotSlots:Total,
-- B2: bought with cash at the plot sign); leaves the hands.
-- PetRemove(uid) -> takes it off the plot back to the inventory.
-- PetSell(uid) -> removes the pet for Logic/Animals.SellPrice of its current $/s (block C; never undone).
-- PetEquipBest() -> the plot holds the player's slot count of best-earning pets (Logic/Animals.BestPlot).
-- PetHotbar(uid, slot) -> data.Hotbar: slot "1".."10" puts it there (swaps inside the bar),
-- "" sends it back to the backpack. Pets leaving the plot land in the first free slot; pets
-- going onto the plot or sold leave the bar (Lib/HotbarData, Logic/Hotbar).
-- Publishes player attribute HeldPet = "PetId|Mutation" ("" = none) so every client renders it (Controllers/HeldPets).
-- The same actions are `:` methods for the DebugBridge.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Animals = require(ReplicatedStorage.Shared.Config.Animals)
local AnimalsLogic = require(ReplicatedStorage.Shared.Logic.Animals)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local EggIncome = require(ReplicatedStorage.Shared.Logic.EggIncome)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local PetEconomy = require(ReplicatedStorage.Shared.Logic.PetEconomy)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local SlotRules = require(ReplicatedStorage.Shared.Logic.PlotSlots)
local PlotPlacement = require(ReplicatedStorage.Shared.Pets.PlotPlacement)
local SellStall = require(ReplicatedStorage.Shared.Pets.SellStall)
local PlotService = require(script.Parent.PlotService)
local PlotSlots = require(script.Parent.PlotSlots)
local HotbarData = require(script.Parent.Parent.Lib.HotbarData)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local PetInventory = { Priority = 45 }

local MAX_UID_LENGTH = 16
local unsubscribeRates: { [Player]: () -> () } = {}

local function validUid(uid: any): boolean
	return type(uid) == "string" and #uid > 0 and #uid <= MAX_UID_LENGTH
end

local function publishHeld(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local owned = data.Pets()[data.HeldPet()]
	player:SetAttribute("HeldPet", if owned then `{owned.Id}|{owned.Mutation}` else "")
end

function PetInventory:Hold(player: Player, uid: any): boolean
	local data = Data[player]
	if not data or not (uid == "" or validUid(uid)) then
		return false
	end
	if uid ~= "" then
		-- #73: no tools while training (the hands hold the dumbbells); putting a pet away is always allowed
		if not data.Pets()[uid] or player:GetAttribute("Training") == true then
			return false
		end
		local slot = PetEconomy.SlotOf(data.Plot(), uid)
		if slot then
			data.Plot[slot](nil)
			PlotService:Publish(player)
			HotbarData.Add(player, uid)
		end
	end
	data.HeldPet(uid)
	publishHeld(player)
	return true
end

function PetInventory:Place(player: Player, uid: any, point: any): boolean
	local data = Data[player]
	if not data or not validUid(uid) or not data.Pets()[uid] then
		return false
	end
	local plot = PlotService:PlotOf(player)
	if not plot or plot:GetAttribute("Owner") ~= player.UserId then
		return false
	end
	if point ~= nil then
		local base = plot:FindFirstChild("Base")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			typeof(point) ~= "Vector3"
			or data.HeldPet() ~= uid
			or not base
			or not base:IsA("BasePart")
			or not root
			or not root:IsA("BasePart")
			or not PlotPlacement.Contains(base, point)
			or (root.Position - point).Magnitude > Plot.PlacementMaxDistance
		then
			return false
		end
	end
	if PetEconomy.SlotOf(data.Plot(), uid) then
		return true
	end
	local slot = SlotRules.FreeKey(data.Plot(), PlotSlots:Total(player))
	if not slot then
		Notify:ShowError(Plot.SlotShop.Messages.Full, player)
		return false
	end
	if data.HeldPet() == uid then
		data.HeldPet("")
		publishHeld(player)
	end
	data.Plot[slot](uid)
	PlotService:Publish(player, uid, point)
	HotbarData.Clean(player)
	return true
end

function PetInventory:Remove(player: Player, uid: any): boolean
	local data = Data[player]
	if not data or not validUid(uid) then
		return false
	end
	local slot = PetEconomy.SlotOf(data.Plot(), uid)
	if not slot then
		return false
	end
	data.Plot[slot](nil)
	PlotService:Publish(player)
	HotbarData.Add(player, uid)
	return true
end

function PetInventory:SetHotbar(player: Player, uid: any, slot: any): boolean
	if not validUid(uid) or type(slot) ~= "string" or #slot > 2 then
		return false
	end
	return HotbarData.Move(player, uid, slot)
end

local function ratesOf(pets: { [string]: PetEconomy.OwnedPet }): { [string]: number }
	local bestRate = EggIncome.BestRate(pets)
	local rates: { [string]: number } = {}
	for uid, pet in pets do
		rates[uid] = PetEconomy.PetRate(pet.Id, pet.Mutation, bestRate, pet.Level)
	end
	return rates
end

-- Check, pay and remove in one step (no yields between).
function PetInventory:Sell(player: Player, uid: any): number?
	local data = Data[player]
	if not data or not validUid(uid) then
		return nil
	end
	local pets = data.Pets()
	if not pets[uid] then
		return nil
	end
	local price = AnimalsLogic.SellPrice(ratesOf(pets)[uid])
	local slot = PetEconomy.SlotOf(data.Plot(), uid)
	if slot then
		data.Plot[slot](nil)
	end
	if data.HeldPet() == uid then
		data.HeldPet("")
	end
	data.Pets[uid](nil)
	data.Cash(CashCap.Add(data.Cash(), price))
	if slot then
		PlotService:Publish(player)
	end
	HotbarData.Clean(player)
	publishHeld(player)
	return price
end

function PetInventory:SellAtStall(
	player: Player,
	target: any,
	expectedPrice: any,
	expectedUids: any
): (boolean, string, number?)
	local data = Data[player]
	if not data or not SellStall.ServerContains(player) then
		return false, "Walk up to the Sell tent"
	end
	if not validUid(target) or type(expectedPrice) ~= "number" then
		return false, "Invalid sale"
	end

	local pets = data.Pets()
	local rates = ratesOf(pets)
	if target ~= "Unused" then
		local price = AnimalsLogic.SellPrice(rates[target])
		if PetEconomy.SlotOf(data.Plot(), target) then
			return false, "Pick this pet up from your plot first"
		end
		if price <= 0 or price ~= expectedPrice then
			return false, "Price changed. Try again."
		end
		self:Sell(player, target)
		return true, "Sold", price
	end

	local used = AnimalsLogic.InUse(data.Plot(), data.Hotbar(), data.HeldPet())
	local uids, total, quote = AnimalsLogic.UnusedQuote(rates, used)
	if #uids == 0 or total ~= expectedPrice or quote ~= expectedUids then
		return false, "Your unused pets changed. Review the new total."
	end

	local remaining = table.clone(pets)
	for _, uid in uids do
		remaining[uid] = nil
	end
	data.Pets(remaining)
	data.Cash(CashCap.Add(data.Cash(), total))
	HotbarData.Clean(player)
	return true, "Sold", total
end

function PetInventory:EquipBest(player: Player): boolean
	local data = Data[player]
	if not data then
		return false
	end
	local total = PlotSlots:Total(player)
	local remove, place = AnimalsLogic.BestPlot(ratesOf(data.Pets()), data.Plot(), total)
	if not remove or not place then
		Notify:ShowInfo("Your best animals are already on your plot!", player)
		return false
	end
	for _, uid in remove do
		local slot = PetEconomy.SlotOf(data.Plot(), uid)
		if slot then
			data.Plot[slot](nil)
		end
	end
	HotbarData.Clean(player)
	for _, uid in place do
		local slot = SlotRules.FreeKey(data.Plot(), total)
		if not slot then
			break
		end
		if data.HeldPet() == uid then
			data.HeldPet("")
		end
		data.Plot[slot](uid)
	end
	PlotService:Publish(player)
	HotbarData.Clean(player)
	for _, uid in remove do
		HotbarData.Add(player, uid)
	end
	publishHeld(player)
	return true
end

local function publishRates(player: Player, pets: { [string]: PetEconomy.OwnedPet })
	player:SetAttribute("PetRates", HttpService:JSONEncode(ratesOf(pets)))
end

-- Drop references to pets that no longer exist (never touches the pets themselves).
local function tidy(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	local pets = data.Pets()
	publishRates(player, pets)
	unsubscribeRates[player] = data.Pets.Changed(function()
		publishRates(player, data.Pets())
	end)
	for slot, uid in table.clone(data.Plot()) do
		if not pets[uid] then
			data.Plot[slot](nil)
		end
	end
	if data.HeldPet() ~= "" and not pets[data.HeldPet()] then
		data.HeldPet("")
	end
	HotbarData.SeedOnce(player)
	publishHeld(player)
end

function PetInventory:Init()
	Net.Connect("PetHold", function(player, uid)
		self:Hold(player, uid)
	end)
	Net.Connect("PetPlace", function(player, uid, point)
		self:Place(player, uid, point)
	end)
	Net.Connect("PetRemove", function(player, uid)
		self:Remove(player, uid)
	end)
	Net.Connect("PetSell", function(player, uid)
		self:Sell(player, uid)
	end, Animals.SellPerSecond)
	Net.Handle("PetSellAtStall", function(player, target, expectedPrice, expectedUids)
		return self:SellAtStall(player, target, expectedPrice, expectedUids)
	end, Animals.SellPerSecond)
	Net.Connect("PetEquipBest", function(player)
		self:EquipBest(player)
	end, Animals.SellPerSecond)
	Net.Connect("PetHotbar", function(player, uid, slot)
		self:SetHotbar(player, uid, slot)
	end, Animals.HotbarPerSecond)
end

function PetInventory:Start()
	Players.PlayerRemoving:Connect(function(player)
		local unsubscribe = unsubscribeRates[player]
		if unsubscribe then
			unsubscribe()
			unsubscribeRates[player] = nil
		end
	end)
	Players.PlayerAdded:Connect(tidy)
	for _, player in Players:GetPlayers() do
		task.spawn(tidy, player)
	end
end

return PetInventory
