--!strict
-- Saved player data template (ProfileStore, reconciled on load). Invariant 2: keys are ADDITIVE ONLY. Feature PRs
-- add new keys with defaults (old saves get them via Reconcile); never rename or remove a key, never change the
-- meaning of a stored value. JSON-safe values only (no Instances, Vector3, math.huge; string keys in maps).
-- Pure module (Lune-testable): Data.luau wraps it with DataServiceTyped.

local Treats = require("../../../Config/Treats")
local Treadmills = require("../../../Config/Treadmills")
local Dumbbells = require("../../../Config/Dumbbells")
local Plot = require("../../../Config/Plot")
local SettingsConfig = require("../../../Config/Settings")

export type OwnedPet = {
	Uid: string, -- same as its key in Pets
	Id: string, -- Config/Pets id
	Mutation: string, -- Config/Mutations id ("None" if none)
	-- #32 (additive, optional, UNUSED): an early #32 draft stored an egg pet's income here. Egg income is now live
	-- (Logic/EggIncome.Rate, % of the current best pet), so nothing writes or reads it; old values are tolerated.
	Income: number?,
	-- optional): Frosty's pet level 1..Config/PetLevels.Max; missing = Lv 1 (read it
	-- through Logic/PetLevel.Read). Written only by Services/PetWizard (level up) and Lib/PetGrant (a fused pet).
	Level: number?,
}

local Template = {
	-- Bump only with a migration step in DataService/Migrations (a brand-new profile starts at the latest version;
	-- an older save is brought up on load). 2 = the food treat ids of 2026-11-24 (#79); 3 = the 24 dumbbell tiers
	--. 5 = the first-time tutorial (players who played
	-- before it are marked Done).
	Version = 5,
	Cash = 0,
	Power = 0,

	-- Pets owned: uid -> OwnedPet. Uids are tostring(NextPetUid) at creation time.
	Pets = {} :: { [string]: OwnedPet },
	NextPetUid = 1,
	-- Plot slots: tostring(slot index) -> pet uid. A pet on the plot is still in Pets.
	Plot = {} :: { [string]: string },
	-- Pet slots from cash (B2, 2026-11-25): StartSlots..MaxSlots, +1 per purchase (Services/PlotSlots). On every load
	-- it becomes max(saved, pets placed) (Logic/PlotSlots.Migrate), so an older save never loses a placed pet.
	PlotSlots = Plot.StartSlots,
	-- Uid of the pet held in hands (cosmetic only), "" = none.
	HeldPet = "",
	-- Hotbar: tostring(slot 1..10) -> pet uid (keys 1-9 and 0). Only pets off the plot; the rest of
	-- them sit in the backpack. Logic/Hotbar, Lib/HotbarData.
	Hotbar = {} :: { [string]: string },
	-- The first join after the hotbar was added fills it with the newest pets once (Logic/Hotbar.Seed).
	HotbarSeeded = false,

	OwnedTreats = { [Treats.Default] = true } :: { [string]: boolean },
	EquippedTreat = Treats.Default,
	OwnedTreadmills = { [Treadmills.Default] = true } :: { [string]: boolean },
	-- Dumbbell tier owned (#45): index into Config/Dumbbells.Tiers; read it through Dumbbells.Get (clamped).
	DumbbellTier = Dumbbells.StartTier,
	-- Highest tier the "you can buy it" toast was shown for (#58): the toast shows once per tier, also after a rejoin.
	DumbbellAnnounced = Dumbbells.StartTier,
	-- Highest Config/Treats.List index the NEW FOOD! card was shown for: once per treat, ever.
	TreatAnnounced = 1,

	BestDistance = 0,
	-- Zone mastery: zone Id ->
	-- { Throws = landings counted for that best zone, Claimed = milestones already paid }.
	Mastery = {} :: { [string]: { Throws: number, Claimed: number } },
	Stats = {
		Throws = 0,
		PetsFound = 0,
		CashEarned = 0,
		Steps = 0,
	},
	-- Pet ids ever found (Index); additive map.
	Index = {} :: { [string]: boolean },
	-- (additive): Index pets whose one-time reward was claimed (Logic/IndexRewards, Services/IndexRewards).
	IndexClaimed = {} :: { [string]: boolean },
	-- (additive): game passes received as a GIFT (Config/Products.GiftPasses): pass key -> true. Counts
	-- as owning the pass (Services/Monetization/Passes).
	GiftedPasses = {} :: { [string]: boolean },
	-- ): one-time owner gifts already granted (Config/OwnerGifts id -> true).
	OwnerGiftsClaimed = {} :: { [string]: boolean },
	-- ): unopened eggs the player owns (egg id -> count), opened by the player from the
	-- shop's egg card (Remote OpenEggCredit, Services/Eggs/EggShop).
	EggCredits = {} :: { [string]: number },
	-- fix (additive): pass gifts paid for but not deliverable (recipient left, buyer owns the pass):
	-- pass key -> count, sent later for free from the GIFT button (Logic/Shop.GiftTarget "Credit").
	GiftCredits = {} :: { [string]: number },

	LastOnline = 0, -- os.time() of the last save while playing (offline income)
	Daily = { Streak = 0, LastClaimDay = 0 }, -- Logic/Day
	AdventClaimed = { Year = 0, Mask = 0 },
	AdventCredits = 0, -- unused since 2026-11-25 (paid missed-door unlock removed), kept for saved data
	AdventLuckUntil = 0,
	-- Luck potion from a gift caught in flight (Config/FlightRewards.Potion): os.time() it runs out, 0 = none.
	LuckPotionUntil = 0,
	-- Zone complete bonus (2026-11-27, additive; Config/ZoneComplete, Logic/ZoneComplete): zone Id -> true once its
	-- ZONE COMPLETE reward was claimed (cash once + a permanent income bonus per zone).
	ZoneComplete = {} :: { [string]: boolean },
	-- Boost items (2026-11-27, additive; Config/Boosts, Logic/Boosts, Services/Boosts/BoostShop): item id -> count in the
	-- item inventory, and boost Kind -> os.time it ends (Cash / Xp / SuperLuck; the Luck Potion uses LuckPotionUntil).
	Items = {} :: { [string]: number },
	BoostUntil = {} :: { [string]: number },
	ReceiptIds = {} :: { string }, -- Logic/Receipts, bounded by Config/Limits.ReceiptHistory
	EggsOpened = 0,
	-- Player settings: MusicVolume / SfxVolume 0..100, ShowOtherPets / ShowOwnPets. Read it through
	-- Logic/Settings.Read (fills a missing or junk value with the default); written only by Services/Settings.
	Settings = table.clone(SettingsConfig.Defaults),
	-- First-time tutorial: Step = current step index,
	-- Done = finished or skipped, Mark = Stats.PetsFound when a "Throw" step began, Paid = highest step whose reward was
	-- paid (once per profile). Saves from before it got Done = true in DataService/Migrations 4 -> 5.
	Tutorial = { Step = 1, Done = false, Mark = 0, Paid = 0 },
}

export type Data = typeof(Template)

-- Deep copy (Lune tests, Studio debug resets); the live store copies the template itself.
local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

return {
	Template = Template,
	New = function(): Data
		return deepCopy(Template)
	end,
}
