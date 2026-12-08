--!strict
-- Writes Logic/Hotbar changes into a player's saved data.Hotbar. Not a service (Lib/ is not
-- auto-loaded): Services/PetInventory and Lib/PetGrant call it after every change to Pets / Plot. No yields.
-- HotbarData.Clean(player) drop slots pointing at sold or plotted pets
-- HotbarData.Add(player, uid) put a pet into the first free slot (no-op when it is there or the bar is full)
-- HotbarData.Move(player, uid, slot) -> boolean slot "1".."10", or "" = back to the backpack
-- HotbarData.SeedOnce(player) first join after the hotbar was added: newest pets fill the bar once
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Hotbar = require(ReplicatedStorage.Shared.Logic.Hotbar)

local HotbarData = {}

local function placedOf(data: any): { [string]: boolean }
	local placed: { [string]: boolean } = {}
	for _, uid in data.Plot() do
		placed[uid] = true
	end
	return placed
end

local function apply(data: any, changes: Hotbar.Changes)
	for slot, value in changes do
		data.Hotbar[slot](if value == false then nil else value)
	end
end

function HotbarData.Clean(player: Player)
	local data = Data[player]
	if data then
		apply(data, Hotbar.Clean(data.Hotbar(), data.Pets(), placedOf(data)))
	end
end

function HotbarData.Add(player: Player, uid: string)
	local data = Data[player]
	if not data or not data.Pets()[uid] or placedOf(data)[uid] or Hotbar.SlotOf(data.Hotbar(), uid) then
		return
	end
	local changes = Hotbar.Assign(data.Hotbar(), uid, nil)
	if changes then
		apply(data, changes)
	end
end

function HotbarData.Move(player: Player, uid: string, slot: string): boolean
	local data = Data[player]
	if not data or not data.Pets()[uid] or placedOf(data)[uid] then
		return false
	end
	local changes = Hotbar.Assign(data.Hotbar(), uid, slot)
	if not changes then
		return false
	end
	apply(data, changes)
	return true
end

function HotbarData.SeedOnce(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	HotbarData.Clean(player)
	if data.HotbarSeeded() then
		return
	end
	apply(data, Hotbar.Seed(data.Hotbar(), data.Pets(), placedOf(data)))
	data.HotbarSeeded(true)
end

return HotbarData
