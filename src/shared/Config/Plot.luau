--!strict
-- Player plot: place pets from inventory into slots / take back. Slots are bought one
-- at a time with cash (B2, below: SlotPrices, SlotShop). Pets wander; when the owner enters the plot they walk SLOWLY to him and stand behind him,
-- and sometimes wander off again. Animation only near the camera (Motor6D.Transform on the client).

local Plot = {
	-- Pet slots (B2, 2026-11-25): every player starts with StartSlots and buys one more at a time with cash up to
	-- MaxSlots (saved PlotSlots = slots bought with cash, Logic/PlotSlots). SlotPrices[i] = price of slot
	-- StartSlots + i. Each slot costs ~1-3 min of the plot income a player has when it becomes the next one
	-- (tests/pacing buys them too). The ExtraSlots pass (Config/Products) adds PassSlots on top, past MaxSlots.
	StartSlots = 5,
	MaxSlots = 15,
	-- Economy v2 (2026-11-27): slots 10-15 x1.2 .. x2.5.
	-- Economy v3: slots 11-15 are late goals: $2B / $200B / $20T / $2Qa /
	-- $6Qa (were $17M / $130M / $1B / $7.5B / $50B).
	SlotPrices = {
		1_000, -- 6
		8_000, -- 7
		50_000, -- 8
		300_000, -- 9
		2_400_000, -- 10
		2_000_000_000, -- 11
		200_000_000_000, -- 12
		20_000_000_000_000, -- 13
		2_000_000_000_000_000, -- 14
		6_000_000_000_000_000, -- 15
	},
	PassSlots = 4, -- Products.Passes.ExtraSlots ("+4 Plot Slots")
	PlotCount = 5, -- Map.Plots.Plot1..5, one per player in a server

	-- Behaviour (client visuals)
	WanderSpeed = 4, -- studs/s
	FollowSpeed = 3, -- studs/s, slow walk to the owner
	FollowBehindStuds = 6,
	WanderPauseSeconds = { 3, 8 }, -- min, max idle between wander steps
	-- while the owner is on the plot each pet switches between walking on its own and coming to him.
	VisitChance = 0.5, -- at each switch: chance the pet goes to the owner (else it walks on its own)
	VisitSeconds = { 6, 14 }, -- how long a visit lasts (walk there + stand behind the owner, facing him)
	SoloSeconds = { 8, 18 }, -- how long it walks on its own before deciding again
	AnimateWithinStuds = 150, -- pets farther than this from the camera don't animate
	MaxAnimatedPets = 70, -- map-wide budget

	EdgeInsetStuds = 6, -- pets stay this far inside the plot edge
	MaxInsetFootprint = 8, -- footprint counted for the edge inset at most (wider pets may overhang)
	FollowSpacingStuds = 2, -- gap between pets standing behind the owner (plus their own width)
	ArriveStuds = 1, -- close enough to a walk target

	-- A hold clip uploaded BY THE GAME'S OWNER (an animation owned by anyone else never loads in a live game). Empty =
	-- the procedural HoldPose below (#9: the old Studio-only clip fallback left the arms hanging in live games).
	HoldAnimationId = "rbxassetid://98284932274888",
	-- With no published id: the KeyframeSequence ReplicatedStorage.Assets.Animations.<HoldClip> is sampled on the
	-- arms of every holder near the camera (Shared/Animation/KeyframePlayer; live and Studio). "" = HoldPose below.
	HoldClip = "R15_PetHold",
	-- Arms of every player holding a pet (Controllers/HeldPets, written on the joints every PreSimulation, near the
	-- camera only; not while Throwing / Training, which pose the arms themselves). Degrees: ShoulderPitch lifts the
	-- upper arm forward, ShoulderYaw turns it in toward the chest, ElbowPitch lifts the forearm so the two forearms
	-- make a cradle under the pet.
	HoldPose = { ShoulderPitch = 40, ShoulderYaw = 14, ElbowPitch = 58, BlendSeconds = 0.15, WithinStuds = 150 },
	PlacementForwardStuds = 6,
	PlacementMaxDistance = 500,
	PlacementFootprintPadding = 1, -- unused since 2026-11-22 (the ring no longer follows the pet size)
	PlacementRingStuds = 3, -- placement ring diameter, the same for every pet
	PlacementHeightTolerance = 2, -- allows the visible floor above the invisible plot Base
	HeldScale = 0.7,
	-- Plot owner sign (Controllers/PlotPresentation): Size studs across; closer than FullSizeStuds to the camera it
	-- shrinks so its on-screen size stays as it is at that distance (it used to fill the screen up close).
	OwnerSign = { Studs = 8, FullSizeStuds = 45, MaxDistance = 250 }, -- pet in hands is cosmetic only, shown slightly smaller than its real size

	-- The slot shop by each plot (B2; same flow as the dumbbell BUY circle, #75): a sign "PETS N/M" (N = the owner's
	-- slots now, M = the most they can have: MaxSlots, + PassSlots with the pass) and a yellow circle under a price
	-- billboard; hold E on the circle buys +1 slot. Services/PlotSlots builds Plot<N>.<Model> in code (no map edit) at
	-- these offsets from the plot's Base centre (front = -Z, the spawn side; the dumbbell station mirrors it on +X).
	SlotShop = {
		Model = "SlotShop",
		Circle = { X = -8.5, Z = -30, Diameter = 5 }, -- studs from the Base centre
		-- The board stands on the circle's line, beside it, so a player on the circle (camera behind them, looking at
		-- the plot) has both in frame; text on both faces. Raise = board bottom above the ground. The board turns so
		-- its front (text) faces a point FaceFrom studs behind the circle, away from the plot: readable from the
		-- circle; its back text faces the plot.
		-- 7 x 4.2 (was 6 x 3.4) so the tap-to-buy card (title, level line, a big BUY button) reads from ~40 studs.
		Sign = { X = -15, Z = -30, Width = 7, Height = 4.2, Raise = 1.6, FaceFrom = 8 },
		-- Shop spots tried in order (studs added to both Circle and Sign): the first one where no visible part of the
		-- place (a spawn pad, a prop) pokes into the circle or the board wins. Bounded: these few only.
		Shifts = { { 0, 0 }, { -3, 0 }, { -6, 0 }, { 0, -5 }, { -3, -5 }, { -6, -5 } },
		-- The circle sits on the HIGHEST visible surface under its whole footprint (the lobby snow is uneven blocks: a
		-- higher block must never cover part of it). Ground hits farther than GroundRange studs from the plot floor are
		-- ignored. Clearance = the box over the circle (centre Up studs above the yellow Top part, Size x Height x Size)
		-- that must hold no visible part: the builder and the Studio scenario use exactly this box.
		GroundRange = 4,
		Clearance = { Up = 1.5, Size = 4, Height = 3 },
		-- the prompt shows when the player steps on
		-- the circle (MaxDistance, was 5.5: it showed 3 studs before the circle and could fire where lag made the
		-- server refuse the buyer); the hold follows the input that shows it (a tap on touch, Controllers/
		-- UpgradeCircles) and the circle top lights up in Look.ActiveTop while it is shown.
		Prompt = {
			Name = "SlotPrompt",
			ActionText = "Buy Slot",
			ObjectText = "+1 Pet Slot",
			HoldSeconds = 0.6,
			TouchHoldSeconds = 0, -- a tap on touch screens
			-- the prompt shows only inside the circle's cylinder (Config/WalkIn.Zones.SlotCircle,
			-- Controllers/UpgradeCircles), so MaxDistance only has to reach every spot of it (the rim, a jump)
			MaxDistance = 12,
			Key = "E",
		},
		Messages = {
			NotEnough = "Not enough money",
			NotOnCircle = "Stand on the yellow circle by your plot sign",
			Bought = "+1 pet slot!",
			Full = "Your plot is full! Buy a slot at your plot sign or take a pet off.",
		},
		Sound = "UpgradeBuy", -- SFX for the buyer (Source/Game/AssetsIds/Sounds), "" = silent
		-- the board reads Title / a big "N / M" / Offer + the cash
		-- icon + the price (NoCashColor when the owner's cash does not cover it; MaxText in its place at the cap) / the
		-- key hint (Hint: {key} = Prompt.Key; Touch on touch screens). Only the owner sees it (Controllers/PlotSlotShop).
		Look = {
			Title = "PET SLOTS",
			MaxText = "MAX",
			Line = "+1 Pet Slot",
			Offer = "+1 SLOT \u{2014}",
			Hint = { Hold = "HOLD {key}", Press = "PRESS {key}", Touch = "TAP TO BUY" },
			OfferColor = "#FFFFFF",
			HintColor = "#FFE58A",
			NoCashColor = "#FF5A5A",
			PriceColor = "#7CFF52",
			CountColor = "#FFFFFF",
			TitleColor = "#8FD8FF",
			LineColor = "#4FD8FF",
			ArrowColor = "#FFD21E",
			Board = "#2B5FAF",
			Post = "#F4F8FF",
			Rim = "#2860DC",
			Top = "#FFD424",
			ActiveTop = "#FFF7B0", -- the circle top while the local owner stands on it (prompt shown)
			-- the arrow over the circle (fix round: arrow only, the card on the board is the one price); studs, Up =
			-- above the circle centre
			Billboard = { X = 2.6, Y = 1.4, Up = 3.6 },
			MaxDistance = 90,
		},
	},
}

return Plot
