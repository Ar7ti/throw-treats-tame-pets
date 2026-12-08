--!strict
-- One-time changes of saved data, by profile Version (pure, Lune-tested; DataService/Data runs it on every profile
-- right after it loads, before anything reads it). The template's Version is the latest, so a brand-new profile
-- needs none; an older save is brought up step by step and stamped. A step only rewrites VALUES of keys that
-- exist (invariant 2: keys are never renamed or removed) and must be safe to run on any save of its version.
--
-- Version 1 -> 2: the twelve treat slots got new ids (the food models). OwnedTreats and
-- EquippedTreat written with the old ids move to the new id of the SAME slot (Config/Treats.Legacy by index), so
-- nobody loses a treat or its place in the buy order. The first treat is always owned and the equipped treat is
-- always an owned one.
-- Version 2 -> 3: new dumbbell tiers went in BETWEEN the
-- eight old ones. DumbbellTier and DumbbellAnnounced are list indexes, so each moves to today's index of the tier
-- Id it pointed at (Config/Dumbbells.Legacy): nobody loses a tier, the tiers added below it count as passed.
-- DumbbellAnnounced ("highest index told", only ever the next tier) is capped at the new tier, plus one only when
-- that next tier is an old one it had already told: the tiers inserted right above the player are announced.
-- Version 3 -> 4 (release fix 2026-11-26): a save the first 2 -> 3 step mapped with DumbbellAnnounced past the next
-- tier (the told old tier jumped over the inserted ones) gets DumbbellAnnounced = DumbbellTier, so NEW EQUIPMENT
-- announces the next tier again. In normal play DumbbellAnnounced <= DumbbellTier + 1, so nothing else moves.
-- Version 4 -> 5: a save from before the tutorial existed that already
-- played (Logic/Tutorial.Veteran: a throw, a pet, cash, power, a bought treat...) gets Tutorial.Done = true, so a
-- returning player never sees it; an untouched save keeps the default and gets the tutorial like a new player.
local Treats = require("../../../Config/Treats")
local Dumbbells = require("../../../Config/Dumbbells")
local TutorialRules = require("../../../Logic/Tutorial")

local Migrations = {}

Migrations.Latest = 5

-- A legacy treat id -> the id of the same slot today; nil for an id that was never a treat.
local function current(id: any): string?
	if type(id) ~= "string" then
		return nil
	end
	local slot = Treats.LegacySlot[id]
	local treat = slot and Treats.List[slot]
	return if treat then treat.Id else nil
end

local function treatIds(data: any)
	local owned: { [string]: boolean } = {}
	if type(data.OwnedTreats) == "table" then
		for id, has in data.OwnedTreats do
			if has then
				-- a Version 1 save holds only old ids; anything else is kept as it is rather than dropped
				owned[current(id) or id] = true
			end
		end
	end
	owned[Treats.Default] = true
	local equipped = current(data.EquippedTreat)
	if not equipped or not owned[equipped] then
		equipped = Treats.Default
	end
	data.OwnedTreats = owned
	data.EquippedTreat = equipped
end

-- A Version 2 tier index -> today's index of the same tier; a broken value falls back to the start tier, an index
-- past the old list to the last old tier.
local function dumbbellIndex(old: any): number
	if type(old) ~= "number" or old ~= old then
		return Dumbbells.StartTier
	end
	local slot = math.clamp(math.floor(old), 1, #Dumbbells.Legacy)
	return Dumbbells.Index[Dumbbells.Legacy[slot]] or Dumbbells.StartTier
end

local legacySlot: { [string]: number } = {}
for slot, id in Dumbbells.Legacy do
	legacySlot[id] = slot
end

local function dumbbellTiers(data: any)
	if data.DumbbellTier ~= nil then
		data.DumbbellTier = dumbbellIndex(data.DumbbellTier)
	end
	if data.DumbbellAnnounced ~= nil then
		local told = dumbbellIndex(data.DumbbellAnnounced)
		local tier = if type(data.DumbbellTier) == "number" then data.DumbbellTier else Dumbbells.StartTier
		local nextTier = Dumbbells.Tiers[tier + 1]
		local cap = if nextTier and legacySlot[nextTier.Id] then tier + 1 else tier
		data.DumbbellAnnounced = math.min(told, cap)
	end
end

local function announcedCap(data: any)
	local tier, told = data.DumbbellTier, data.DumbbellAnnounced
	if type(tier) == "number" and type(told) == "number" and told > tier + 1 then
		data.DumbbellAnnounced = tier
	end
end

local function tutorialVeterans(data: any)
	if not TutorialRules.Veteran(data) then
		return
	end
	if type(data.Tutorial) ~= "table" then
		data.Tutorial = { Step = 1, Done = false, Mark = 0, Paid = 0 } -- reconciled already; a Lune save may lack it
	end
	data.Tutorial.Done = true
end

-- Brings `data` (the profile's table) up to Migrations.Latest in place. Returns the versions it went through.
function Migrations.Run(data: any): { number }
	local applied = {}
	if type(data) ~= "table" then
		return applied
	end
	local version = if type(data.Version) == "number" and data.Version == data.Version then data.Version else 1
	if version < 2 then
		treatIds(data)
		version = 2
		table.insert(applied, version)
	end
	if version < 3 then
		dumbbellTiers(data)
		version = 3
		table.insert(applied, version)
	end
	if version < 4 then
		announcedCap(data)
		version = 4
		table.insert(applied, version)
	end
	if version < 5 then
		tutorialVeterans(data)
		version = 5
		table.insert(applied, version)
	end
	data.Version = math.max(version, Migrations.Latest)
	return applied
end

return Migrations
