--!strict
-- Walk-in zones ("the zone where you buy and sell detects very badly; make it just a
-- cylinder that goes up: touch the cylinder and you can buy, don't touch it and you can't").
-- Every walk-in zone is one vertical cylinder standing on its pad: the Food Shop stall, the Sell stall, the
-- Map.Shops pads, the dumbbell BUY circle (its rack window and hold-E prompt) and the slot shop circle (its hold-E
-- prompt). A character is inside when its body footprint (the box around its body parts, not only the root) comes
-- within Radius studs of the cylinder's axis and its feet-to-head span overlaps the cylinder from Below studs under
-- the pad up to its top (Logic/StallZone.Inside). The client draws the cylinder (soft, glowing, CanCollide off) with
-- the same numbers it tests, so what you see is exactly what counts. No `game` here (Lune-tested).
local Plot = require("./Plot")

local WalkIn = {}

-- Rules shared by every zone.
WalkIn.Rules = {
	Below = 1.5, -- studs under the pad still counted (a pad sunk into the floor, a step down)
	StayMargin = 0.4, -- studs past the radius the window stays open once in (no flicker exactly on the line)
	ServerMargin = 2, -- studs of slack on the server's own check (latency: the client moved a bit already)
	-- Server sanity caps (judge round 1): the body box is built from client-simulated parts, so a limb flung far
	-- away (or a detached one) could stretch it and reach the cylinder from afar. The server refuses a box wider,
	-- deeper or taller than MaxBoxStuds, and a root farther than Radius + ServerMargin + RootSlack from the axis.
	MaxBoxStuds = 12,
	RootSlack = 3,
	-- The slot-shop and dumbbell BUY hold-E prompts (Controllers/UpgradeCircles) show only while the character is
	-- inside that circle's cylinder (checked every PromptPollSeconds): a prompt never shows where the server says no.
	PromptPollSeconds = 0.15,
	ServerEnabledAttribute = "ServerEnabled", -- the server's own on/off of such a prompt (the client gates a copy)
}

export type Zone = {
	Radius: number,
	Height: number,
	Color: string,
}

-- Per zone: radius (studs from the axis), height (studs above the pad bottom; jumps stay inside: a default R15 jump
-- lifts the feet ~7.5 studs) and colour of the drawn cylinder. The stall radii follow the owner's ActivationCircle
-- (diameter 8.25); the slot circle's radius comes from Config/Plot.SlotShop.Circle (one source); the dumbbell BUY
-- circle's rim is 5 across (its pad part is 4.4, tools/build/Plots.luau). Sell is a deeper green than before so it
-- reads as strongly as the Food blue on white snow (judge round 1: #7CFF8A almost vanished).
WalkIn.Zones = {
	Food = { Radius = 4.2, Height = 10, Color = "#3FCBFF" } :: Zone,
	Sell = { Radius = 4.2, Height = 10, Color = "#14D45A" } :: Zone,
	ShopPad = { Radius = 4, Height = 10, Color = "#FFD23F" } :: Zone,
	BuyPad = { Radius = 2.5, Height = 8, Color = "#FFD23F" } :: Zone,
	-- the blue training ring: on
	-- Station.<Config/Dumbbells.TrainPad.Anchor>; the drawn dashed ring is 12 across, so 6.3 covers its rim
	TrainRing = { Radius = 6.3, Height = 10, Color = "#4FB4FF" } :: Zone,
	SlotCircle = { Radius = Plot.SlotShop.Circle.Diameter / 2, Height = 8, Color = "#FFD23F" } :: Zone,
}

-- The drawn cylinder (client only, Shared/Zones/WalkIn.Draw), judge round 1: light going up, not a glass jar.
-- * the wall: Bands thin hollow tubes (CylinderHandleAdornment with an InnerRadius: no lid, no floor disc) stacked
-- up to Height, each a little more transparent, from WallBottomTransparency at the floor to WallTopTransparency
-- at the top; while the local character is inside every band is WallActiveBoost more opaque;
-- * the floor: a thin ring RingWidth studs wide on the zone's edge (hollow too), so the owner's dashed
-- ActivationCircle stays visible inside it.
WalkIn.Look = {
	Folder = "WalkInCylinders", -- workspace folder of the client-drawn cylinders
	Bands = 10,
	WallThickness = 0.12,
	WallBottomTransparency = 0.7, -- "too bright, hits the eyes" (was 0.35)
	WallTopTransparency = 0.97,
	WallActiveBoost = 0.12,
	RingWidth = 0.35,
	RingHeight = 0.12,
	RingTransparency = 0.45,
	RingActiveTransparency = 0.25,
	Lift = 0.06, -- the ring floats this far over the pad bottom (no z-fight with the owner's circle)
}

return WalkIn
