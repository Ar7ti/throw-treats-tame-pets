--!strict
-- Pure pet economy + plot rules (Lune-tested): plot income rate, the per-tick drip with a carried remainder,
-- offline earnings, and slot picking. Every pet's $/s comes from Logic/EggIncome.Rate: a throw pet = Config/Pets
-- IncomePerSec x mutation; an egg pet = % of the player's CURRENT best non-egg pet x its own mutation (live).
local EggIncome = require("./EggIncome")
local Income = require("../Config/Income")
local Plot = require("../Config/Plot")

local PetEconomy = {}

export type OwnedPet = { Uid: string, Id: string, Mutation: string, Income: number?, Level: number? }

-- $/s of one pet. Unknown ids count 0 (retired ids resolve through the Pets.ById aliases), so old saves never
-- error. `bestRate` = EggIncome.BestRate of the owner's pets (only egg pets use it; nil = the Config floor).
-- `level` = the saved OwnedPet.Level (Frosty's pet levels; nil = Lv 1).
function PetEconomy.PetRate(petId: string, mutationId: string?, bestRate: number?, level: number?): number
	return EggIncome.Rate(petId, mutationId, bestRate, level)
end

-- $/s of a whole plot: slots { [slot] = uid } over owned pets { [uid] = OwnedPet }. Missing uids count 0. The best
-- pet for egg shares is taken over ALL owned pets (inventory too), not only the plot. A saved Income is ignored.
function PetEconomy.PlotRate(slots: { [string]: string }, pets: { [string]: OwnedPet }): number
	local best = EggIncome.BestRate(pets)
	local rate = 0
	for _, uid in slots do
		local owned = pets[uid]
		if owned then
			rate += EggIncome.Rate(owned.Id, owned.Mutation, best, owned.Level)
		end
	end
	return rate
end

-- One drip: whole dollars to pay now and the fraction carried to the next tick (so x1.5 pets lose nothing).
function PetEconomy.Drip(rate: number, seconds: number, carry: number): (number, number)
	local total = rate * seconds + carry
	local whole = math.floor(total)
	return whole, total - whole
end

-- Offline earnings for an absence from `lastOnline` to `now` (os.time seconds). Returns (amount, seconds counted).
-- New players (lastOnline 0), clocks going backwards and absences under OfflineMinSeconds earn nothing.
function PetEconomy.Offline(rate: number, lastOnline: number, now: number): (number, number)
	if lastOnline <= 0 or rate <= 0 then
		return 0, 0
	end
	local away = now - lastOnline
	if away < Income.OfflineMinSeconds then
		return 0, 0
	end
	local counted = math.min(away, Income.OfflineCapHours * 3600)
	return math.floor(rate * counted * Income.OfflineMultiplier), counted
end

-- Lowest free unlocked slot ("1".."StartSlots") or nil when the plot is full.
function PetEconomy.FreeSlot(slots: { [string]: string }, unlocked: number?): string?
	for index = 1, unlocked or Plot.StartSlots do
		local key = tostring(index)
		if slots[key] == nil then
			return key
		end
	end
	return nil
end

-- Slot holding `uid`, or nil.
function PetEconomy.SlotOf(slots: { [string]: string }, uid: string): string?
	for slot, placed in slots do
		if placed == uid then
			return slot
		end
	end
	return nil
end

-- Where the `index`-th following pet (1-based) stands behind its owner, in the owner's frame (+Z = behind):
-- rows of FollowPerRow pets, `size` = the widest pet's footprint in studs. Returns (x, z).
PetEconomy.FollowPerRow = 3
function PetEconomy.FollowOffset(index: number, size: number): (number, number)
	local perRow = PetEconomy.FollowPerRow
	local row = (index - 1) // perRow
	local col = (index - 1) % perRow - (perRow - 1) / 2
	local step = size + Plot.FollowSpacingStuds
	return col * step, Plot.FollowBehindStuds + size / 2 + row * step
end

return PetEconomy
