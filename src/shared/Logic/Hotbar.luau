--!strict
-- Pure hotbar rules. The hotbar is ten saved slots "1".."10" (keys 1-9 and 0) that
-- point at owned pets which are not on the plot; every other owned pet off the plot lives in the backpack (opened
-- with ` or the BACKPACK button). Services/PetInventory applies the returned changes to data.Hotbar.
-- Hotbar.Count slots (Config/Animals.HotbarSlots)
-- Hotbar.SlotOf(bar, uid) -> slot key or nil
-- Hotbar.Free(bar) -> lowest empty slot key or nil
-- Hotbar.Assign(bar, uid, slot?) -> changes { [slot] = uid | false } that put uid into slot (nil = first free
-- slot; "" = back to the backpack). A slot taken by another pet swaps with
-- uid's old slot (or sends that pet to the backpack).
-- Hotbar.Clean(bar, pets, placed) -> changes that clear slots pointing at missing or plotted pets
-- Hotbar.Seed(bar, pets, placed) -> changes that fill empty slots with the newest free pets (first join after
-- the hotbar was added, so existing players keep their pets on the bar)
-- Hotbar.KeySlot(keyName) -> slot index of a number key ("One".."Nine", "Zero" = 10) or nil
local Animals = require("../Config/Animals")

local Hotbar = {}

Hotbar.Count = Animals.HotbarSlots

export type Bar = { [string]: string }
export type Changes = { [string]: string | false }

local function validSlot(slot: string): boolean
	local index = tonumber(slot)
	return index ~= nil
		and index == math.floor(index)
		and index >= 1
		and index <= Hotbar.Count
		and tostring(index) == slot
end

function Hotbar.SlotOf(bar: Bar, uid: string): string?
	for slot, value in bar do
		if value == uid and validSlot(slot) then
			return slot
		end
	end
	return nil
end

function Hotbar.Free(bar: Bar): string?
	for index = 1, Hotbar.Count do
		local key = tostring(index)
		if bar[key] == nil then
			return key
		end
	end
	return nil
end

function Hotbar.Assign(bar: Bar, uid: string, slot: string?): Changes?
	local current = Hotbar.SlotOf(bar, uid)
	if slot == "" then
		return if current then { [current] = false } else {}
	end
	local target = slot or current or Hotbar.Free(bar)
	if not target or not validSlot(target) then
		return nil -- bar full (or a junk slot)
	end
	if target == current then
		return {}
	end
	local changes: Changes = { [target] = uid }
	local occupant = bar[target]
	if current then
		changes[current] = if occupant then occupant else false
	end
	return changes
end

function Hotbar.Clean(bar: Bar, pets: { [string]: any }, placed: { [string]: boolean }): Changes
	local changes: Changes = {}
	local seen: { [string]: boolean } = {}
	for slot, uid in bar do
		if not validSlot(slot) or not pets[uid] or placed[uid] or seen[uid] then
			changes[slot] = false
		else
			seen[uid] = true
		end
	end
	return changes
end

local function newestFirst(a: string, b: string): boolean
	return (tonumber(a) or 0) > (tonumber(b) or 0)
end

function Hotbar.Seed(bar: Bar, pets: { [string]: any }, placed: { [string]: boolean }): Changes
	local onBar: { [string]: boolean } = {}
	for _, uid in bar do
		onBar[uid] = true
	end
	local free = {}
	for uid in pets do
		if not placed[uid] and not onBar[uid] then
			table.insert(free, uid)
		end
	end
	table.sort(free, newestFirst)
	local changes: Changes = {}
	local next = 1
	for index = 1, Hotbar.Count do
		local key = tostring(index)
		if bar[key] == nil and free[next] then
			changes[key] = free[next]
			next += 1
		end
	end
	return changes
end

-- Applies changes to a copy (tests, client previews).
function Hotbar.Apply(bar: Bar, changes: Changes): Bar
	local out = table.clone(bar)
	for slot, value in changes do
		out[slot] = if value == false then nil else value :: string
	end
	return out
end

local KEY_SLOTS = {
	One = 1,
	Two = 2,
	Three = 3,
	Four = 4,
	Five = 5,
	Six = 6,
	Seven = 7,
	Eight = 8,
	Nine = 9,
	Zero = 10,
}

function Hotbar.KeySlot(keyName: string): number?
	local index = KEY_SLOTS[keyName]
	return if index and index <= Hotbar.Count then index else nil
end

-- Label on a slot: 1..9, then 0 for the tenth.
function Hotbar.KeyLabel(index: number): string
	return if index == 10 then "0" else tostring(index)
end

return Hotbar
