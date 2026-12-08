--!strict
-- Dumbbell training on the plot: the player stands on the blue ring of their own plot
-- and lifts AFK; the server grants PowerPerRep every RepInterval seconds from its own clock. Buying the next tier
-- on the BUY pad makes reps bigger and faster and swaps the dumbbells in hand and the stand on the plot.
-- The trained stat is the saved `Power` (the plan calls it Strength); the saved tier is `DumbbellTier` = list index.
-- [placeholder numbers] the owner tunes them later. They follow the treadmill power curve (Config/Treadmills:
-- 2 -> 1000 power/s for $0 -> $2T), so the pacing of still holds.
-- Models are found by name: Assets.<Assets.Folder>.<Assets.Dumbbells | Assets.Stands>.<DumbbellModel | StandModel>.
-- A real model with the same name replaces a placeholder with no code change.

export type Tier = {
	Id: string,
	Name: string,
	Price: number, -- cash to move up to this tier (the first one is owned from the start)
	PowerPerRep: number,
	RepInterval: number, -- seconds per rep before the x2 boost
	DumbbellModel: string,
	StandModel: string,
	Color: string,
	-- economy v3: the training level this dumbbell trains up to; from it on a rep gives only
	-- Cap.OverShare of PowerPerRep (Logic/Dumbbells.Gain). nil = no cap (the last tier: TopTier floor instead).
	MaxLevel: number?,
}

local Dumbbells = {}

-- stylua: ignore
-- ): every RepInterval / 0.65 (= x0.65 power per second; pacing sim:
-- last zone ~3.8 h -> ~5.1 h); Config/Treadmills.PowerPerStep (what the sim trains on) moved the same way.
-- Economy v2: prices of tiers 5-8 x2, from tier 9 up a rising factor capped at
-- x5 (Infinity $7.5Qa, still an exact whole number < 2^53); power per rep unchanged. The pacing sim lifts these tiers.
-- Economy v3:
-- * MaxLevel on every tier but the last (Cap below): a dumbbell trains up to that training level, so lifting AFK
-- for days on one dumbbell no longer outgrows the cash ladder. Zones need (PERFECT, Galaxy Cake / Golden Star
-- Cookie) training level 187/207 (zone 6) .. 276/302 (zone 12): Moon 210 opens Santa's Village, Celestial 270
-- stops just short of Frost Giant Ruins (Infinity, uncapped, is the way in).
-- * Nebula .. Infinity are the late cash gate, compressed under 2^53: $60T / $800T / $3Qa / $5Qa / $7.5Qa / $9Qa
-- (were $2.2T / $10T / $50T / $300T / $1.5Qa / $7.5Qa).
-- * Power per rep of Comet .. Infinity x1.15 .. x2.8 (237 / 363 / 567 / 913 / 1407 / 2172 / 3299 / 4872 / 6100,
-- were 206 / 279 / 378 / 507 / 670 / 905 / 1269 / 1740 / 2346): a 2.5 h session fills a fresh dumbbell.
Dumbbells.Tiers = {
	-- 24 tiers, themes rising
	-- wood -> iron -> candy -> ice crystal -> sun / ember -> glacier -> aurora -> stars -> rainbow -> galaxy. Price
	-- about x3-x5 a step from $75 to $1.5Qa (the treat ladder ends at $5.5Qa). Power per second (PowerPerRep /
	-- RepInterval) follows the treadmill power curve of the pacing simulation (Config/Treadmills: 2/s at $0, 10/s
	-- at $300, 50/s at $200K, 150/s at $200M, 1000/s at $2T, log-log in between, the last slope past $2T), so the
	-- pacing tests still hold; the rep gets faster from 1 s to 0.6 s. The eight tiers of 2026-11-24 keep their Id,
	-- Name, price, models and (within 12%) power per second; the saved DumbbellTier is an index, so a Version 2 save moves to
	-- the new index of the same Id (Dumbbells.Legacy, DataService/Migrations 2 -> 3).
	-- Models: Wooden / Candy / Crystal / Sun / Cosmic are the approved Blender models (place only); every other
	-- one is built by tools/build/Training.luau (Tier6..Tier8 and the 16 new themes).
	{ Id = "Wood", Name = "Wooden Dumbbells", Price = 0, PowerPerRep = 2, RepInterval = 1.538, DumbbellModel = "Wooden", StandModel = "Wooden", Color = "#C2843F", MaxLevel = 40 },
	{ Id = "Iron", Name = "Iron Dumbbells", Price = 75, PowerPerRep = 4, RepInterval = 1.508, DumbbellModel = "Iron", StandModel = "Iron", Color = "#7C8598", MaxLevel = 50 },
	{ Id = "Ice", Name = "Candy Dumbbells", Price = 300, PowerPerRep = 10, RepInterval = 1.492, DumbbellModel = "Candy", StandModel = "Candy", Color = "#FF7EB6", MaxLevel = 60 },
	{ Id = "Peppermint", Name = "Peppermint Dumbbells", Price = 1500, PowerPerRep = 14, RepInterval = 1.462, DumbbellModel = "Peppermint", StandModel = "Peppermint", Color = "#FF3B4E", MaxLevel = 70 },
	{ Id = "Gumdrop", Name = "Gumdrop Dumbbells", Price = 7500, PowerPerRep = 19, RepInterval = 1.431, DumbbellModel = "Gumdrop", StandModel = "Gumdrop", Color = "#7BE25A", MaxLevel = 80 },
	{ Id = "Steel", Name = "Crystal Dumbbells", Price = 30000, PowerPerRep = 24, RepInterval = 1.4, DumbbellModel = "Crystal", StandModel = "Crystal", Color = "#9A74FF", MaxLevel = 90 },
	{ Id = "Frost", Name = "Frost Dumbbells", Price = 100000, PowerPerRep = 32, RepInterval = 1.385, DumbbellModel = "Frost", StandModel = "Frost", Color = "#7FD8FF", MaxLevel = 100 },
	{ Id = "Crystal", Name = "Sun Dumbbells", Price = 400000, PowerPerRep = 44, RepInterval = 1.354, DumbbellModel = "Sun", StandModel = "Sun", Color = "#FFC93C", MaxLevel = 110 },
	{ Id = "Ember", Name = "Ember Dumbbells", Price = 1900000, PowerPerRep = 52, RepInterval = 1.323, DumbbellModel = "Ember", StandModel = "Ember", Color = "#FF6A1E", MaxLevel = 120 },
	{ Id = "Glacier", Name = "Glacier Dumbbells", Price = 9100000, PowerPerRep = 63, RepInterval = 1.292, DumbbellModel = "Glacier", StandModel = "Glacier", Color = "#46B4FF", MaxLevel = 130 },
	{ Id = "Gold", Name = "Cosmic Dumbbells", Price = 39000000, PowerPerRep = 75, RepInterval = 1.277, DumbbellModel = "Cosmic", StandModel = "Cosmic", Color = "#8E4DFF", MaxLevel = 140 },
	{ Id = "Polar", Name = "Polar Dumbbells", Price = 120000000, PowerPerRep = 87, RepInterval = 1.246, DumbbellModel = "Polar", StandModel = "Polar", Color = "#BFF2FF", MaxLevel = 150 },
	{ Id = "Borealis", Name = "Borealis Dumbbells", Price = 350000000, PowerPerRep = 100, RepInterval = 1.215, DumbbellModel = "Borealis", StandModel = "Borealis", Color = "#3EE89A", MaxLevel = 160 },
	{ Id = "Aurora", Name = "Aurora Dumbbells", Price = 1000000000, PowerPerRep = 116, RepInterval = 1.185, DumbbellModel = "Tier6", StandModel = "Tier6", Color = "#6FF5C0", MaxLevel = 170 },
	{ Id = "Prism", Name = "Prism Dumbbells", Price = 4000000000, PowerPerRep = 152, RepInterval = 1.169, DumbbellModel = "Prism", StandModel = "Prism", Color = "#FF9CF2", MaxLevel = 180 },
	{ Id = "Comet", Name = "Comet Dumbbells", Price = 20000000000, PowerPerRep = 237, RepInterval = 1.138, DumbbellModel = "Comet", StandModel = "Comet", Color = "#5CC8FF", MaxLevel = 190 },
	{ Id = "Star", Name = "Star Dumbbells", Price = 100000000000, PowerPerRep = 363, RepInterval = 1.108, DumbbellModel = "Tier7", StandModel = "Tier7", Color = "#FFE15A", MaxLevel = 200 },
	{ Id = "Moon", Name = "Moon Dumbbells", Price = 500000000000, PowerPerRep = 567, RepInterval = 1.077, DumbbellModel = "Moon", StandModel = "Moon", Color = "#D8E2FF", MaxLevel = 210 },
	{ Id = "Nebula", Name = "Nebula Dumbbells", Price = 60000000000000, PowerPerRep = 913, RepInterval = 1.062, DumbbellModel = "Nebula", StandModel = "Nebula", Color = "#C04DFF", MaxLevel = 220 },
	{ Id = "Rainbow", Name = "Rainbow Dumbbells", Price = 800000000000000, PowerPerRep = 1407, RepInterval = 1.031, DumbbellModel = "Tier8", StandModel = "Tier8", Color = "#FF78C8", MaxLevel = 232 },
	{ Id = "Galaxy", Name = "Galaxy Dumbbells", Price = 3000000000000000, PowerPerRep = 2172, RepInterval = 1, DumbbellModel = "Galaxy", StandModel = "Galaxy", Color = "#5B3BFF", MaxLevel = 245 },
	{ Id = "Supernova", Name = "Supernova Dumbbells", Price = 5000000000000000, PowerPerRep = 3299, RepInterval = 0.9692, DumbbellModel = "Supernova", StandModel = "Supernova", Color = "#FF4FA0", MaxLevel = 260 },
	{ Id = "Celestial", Name = "Celestial Dumbbells", Price = 7500000000000000, PowerPerRep = 4872, RepInterval = 0.9538, DumbbellModel = "Celestial", StandModel = "Celestial", Color = "#FFF1A8", MaxLevel = 270 },
	{ Id = "Infinity", Name = "Infinity Dumbbells", Price = 9000000000000000, PowerPerRep = 6100, RepInterval = 0.9231, DumbbellModel = "Infinity", StandModel = "Infinity", Color = "#FFFFFF" },
} :: { Tier }

Dumbbells.StartTier = 1 -- default of the saved DumbbellTier

-- The tier Ids of saved data Version <= 2, by the index a save of that version holds (DataService/Migrations).
Dumbbells.Legacy = { "Wood", "Ice", "Steel", "Crystal", "Gold", "Aurora", "Star", "Rainbow" }

Dumbbells.Index = {} :: { [string]: number } -- tier Id -> its index today
for index, tier in Dumbbells.Tiers do
	Dumbbells.Index[tier.Id] = index
end

-- Where the tier models live under ReplicatedStorage.Assets.
Dumbbells.Assets = {
	Folder = "Training",
	Dumbbells = "Dumbbells",
	Stands = "Stands",
}

-- The stand on the plot (#47): at the part Station.<Anchor> when the map has one, else Offset studs from
-- Station.<FallbackAnchor> in that part's own axes. The default puts it at the back of the blue ring on the plot
-- side and to the trainer's right (judge round 1: straight ahead the trainer's own body hid it from the training
-- camera), clear of the yellow pad and the fence. Stand models pivot on the floor, front = -Z.
Dumbbells.Stand = {
	Anchor = "StandAnchor",
	FallbackAnchor = "Equipment", -- the ring centre, 0.1 above the floor (tools/build/Plots.luau)
	-- #73: behind the trainer (who now faces the lobby), a little to their right; far enough for the biggest stand
	-- (Cosmic, 5.6 studs deep) to clear the long dumbbells in the trainer's hands and the plot fence behind it.
	Offset = { X = -1.2, Y = -0.1, Z = 3.9 },
}

-- BUY circle (#48, #75; ): the yellow pad of the player's own plot, Station.<Model>.<Part>. There is
-- NO upgrade window: a billboard over the circle shows the next tier's price and XP per rep, and standing on the
-- circle shows a hold-E prompt (Prompt below). the circle is the cylinder Config/WalkIn.Zones.BuyPad
-- standing on the part (radius, height, the server's slack: Config/WalkIn); the prompt shows only inside it and the
-- server sells only to the plot's owner inside it.
Dumbbells.BuyPad = {
	Model = "BuyPad",
	Part = "Touch",
}
-- The hold-E prompt on the circle: a ProximityPrompt the server keeps in the pad's Part (name Name; ObjectText =
-- the next tier's name, ActionText). No prompt at the last tier. On a touch screen the client sets the hold to
-- TouchHoldSeconds (a tap) for a prompt shown to touch input (Controllers/UpgradeCircles). (
-- "the circle does not react right away"): it shows when the player steps on the pad (MaxDistance, was 5.5) and the
-- pad top lights up in Signs.ActiveTop while it is shown.
Dumbbells.Prompt = {
	Name = "UpgradePrompt",
	ActionText = "Upgrade",
	HoldSeconds = 0.6,
	TouchHoldSeconds = 0,
	MaxDistance = 12, -- gated by the cylinder (Controllers/UpgradeCircles); reaches its rim and a jump
	Key = "E",
}
-- What the player is told (Notify toasts).
Dumbbells.Messages = {
	NotEnough = "Not enough money",
	NotOnPad = "Stand on the yellow circle of your plot to upgrade",
}
-- The dumbbell rack ("many more dumbbells"; with 24 tiers the player must SEE the
-- ladder): standing on the BUY circle of your own plot opens a window with EVERY tier in one row that scrolls
-- sideways, opened at the next tier (Screens/Training/DumbbellRack, Controllers/DumbbellRack). A card = the tier's
-- name, "Tier N", its 3D hand dumbbell, its XP per rep and one button (Logic/Dumbbells.CardState): OWNED (tiers
-- below yours), EQUIPPED (yours), the next tier's price in GREEN when your cash covers it (a tap buys it) or RED
-- when it does not (a tap says how much is missing), and every tier after that greyed out with its price (a tap
-- says which tier comes first). Walking off the circle or the X closes it; the X keeps it closed until you step
-- off and back on. Buying from it is the "Pad" sale (Services/Training/DumbbellShop): the server checks again
-- that you stand on your own BUY pad, and tiers are bought one by one. Sizes in 1080p reference pixels.
Dumbbells.Rack = {
	Window = "Dumbbells", -- Shop/_State window name (one window at a time)
	Remote = "BuyDumbbellsPad", -- Net function (wantedTier) -> (ok, reason)
	Title = "Dumbbells",
	HeaderTop = "#FFB23D",
	HeaderBottom = "#F0700F",
	Body = "#0B0D14",
	Width = 1300,
	Height = 760,
	HeaderHeight = 110,
	CardWidth = 330,
	CardGap = 22,
	TierText = "Tier %d",
	GainText = "+%s XP / rep",
	GainColor = "#4FD8FF",
	TierColor = "#6CF04A",
	Owned = "OWNED",
	Current = "EQUIPPED",
	Bought = "%s bought!",
	NeedText = "Need %s more",
	LockedText = "Buy %s first",
	LockedTransparency = 0.55, -- a black veil over a tier you cannot buy yet
	PollSeconds = 0.2, -- how often the client looks whether it stands on its BUY circle
}
-- NEW EQUIPMENT! banner (#75): the first time the cash covers the next tier a small banner comes down at the top
-- (icon, "YOU CAN NOW BUY", the tier's name, price + XP / rep, a green UPGRADE button that buys like the prompt, X,
-- a thin timer bar) and hides by itself after Seconds. A notification, not a menu. Sizes in 1080p reference pixels.
Dumbbells.Banner = {
	Seconds = 9,
	Title = "NEW EQUIPMENT!",
	Line = "YOU CAN NOW BUY",
	Button = "UPGRADE",
	Bought = "UPGRADED!",
	BoughtSeconds = 1.2, -- the banner stays this long after a purchase from it
	SlideSeconds = 0.25,
	Sound = "StarDing", -- SFX name when it appears, "" = silent
	PriceColor = "#7CFF52",
	GainColor = "#4FD8FF",
	TimerColor = "#FFA51E",
}

-- Signs of the station. Over the BUY circle (#75, owner reference 2026-11-24;
-- "the dumbbell upgrade price is unclear"): no plate; the NEXT tier's name, the cash icon + its big price (green,
-- NoCashColor when the owner's cash does not cover it), "+now -> +next XP / rep" (GainFormat, words from
-- Logic/UpgradeSigns) and an arrow pointing down at the circle; MaxText at the last tier. Over the ring: what the
-- ring is for. Both hide while the owner trains.
Dumbbells.Signs = {
	Studs = { X = 9, Y = 4.6 }, -- size of the BUY billboard
	Up = 2.6, -- studs above Station.PriceAnchor: the arrow ends over the head of a player standing on the circle
	NameColor = "#FFFFFF",
	PriceColor = "#7CFF52",
	NoCashColor = "#FF5A5A",
	GainColor = "#4FD8FF",
	GainFormat = "+{now} -> +{next} XP / rep",
	ArrowColor = "#FFD21E",
	ActiveTop = "#FFF7B0", -- BuyPad.Top while the local owner stands on the pad (prompt shown)
	MaxText = "MAX",
	MaxDistance = 90,
	TrainText = "TRAIN",
	TrainStuds = { X = 4.4, Y = 1.5 },
	TrainHeight = 6.5, -- studs above the ring centre
}
Dumbbells.RequestsPerSecond = { Buy = 3, Stop = 5 }
-- Progress (#74, rebalanced 2026-11-25): a rep adds the tier's PowerPerRep to the saved Power and
-- SHOWS it as XP x XpPerPower; levels come from the saved Power (Logic/TrainLevel, curve in Config/Throw.Level).
-- Level k -> k+1 takes max(MinStuds, FirstStuds x StepDecay^(k-1)) studs of the throw's exact Throw Power
-- (Throw.Distance.StudsPerLevel per throw level): finer than a throw level (5 studs) and a little finer every
-- level, so a LEVEL UP comes every ~6 s at the start and at most ~80 s by 75 min, while the throw distance over
-- playtime is unchanged (the Power earned per second and the distance formula did not change). StepDecay must
-- stay above 1 / 1.0253^MinStuds (tests): then every level still needs more XP than the last. The HUD shows the
-- whole studs (floor), so "Throw Power +N" is +3/+2 early and +2/+1 late. Table: `lune run tests/pacing/levels`.
Dumbbells.Progress = {
	FirstStuds = 2.5,
	StepDecay = 0.997,
	MinStuds = 1.5,
	XpPerPower = 10,
}

-- The top dumbbell keeps up ("once you are strong, with the top dumbbell, training brings nothing;
-- even overnight ~4 levels"). Every level needs ~3.8% more XP than the last (Logic/TrainLevel), but a dumbbell's XP
-- per rep is fixed, so on the LAST tier (nothing left to buy) the level-ups slowed down for ever: ~4.7 levels an
-- hour at the first landing in Frost Giant Ruins (Power ~4.7e7), ~2.6 at 20 h of play, ~0.5 at Power 4.5e8 (= 4 in
-- an 8 h night). On the last tier only, a rep now gives at least 1 / RepsPerLevel of the XP the player's current
-- level needs (Logic/Dumbbells.Gain), so a level never takes more than RepsPerLevel reps: 600 x 0.92 s = ~9 min AFK
-- (~6.5 levels an hour, ~10 with the x2 taps) at any Power. The floor starts only around Frost Giant Ruins (below
-- it the tier's own PowerPerRep is bigger) and a throw there is already near Throw.Distance.MaxDistance, so the zone
-- pacing does not move (tests/Pacing.spec, `lune run tests/pacing/training`). Lower tiers keep their fixed XP up to
-- their MaxLevel (Cap below): the upgrade stays the way to train faster. Economy v3: Infinity is 6100 / rep, so the
-- floor starts at ~Power 1e8 (training level ~300), past Frost Giant Ruins.
Dumbbells.TopTier = {
	RepsPerLevel = 600,
}

-- Economy v3: every dumbbell but the
-- last trains up to its MaxLevel; past it a rep gives OverShare of the tier's PowerPerRep (at least 1). Lifting
-- AFK still fills a fresh dumbbell overnight, then the next tier is the way on (cash, so pets and throws matter).
Dumbbells.Cap = {
	OverShare = 0.02,
	-- the cap on screen (Logic/Dumbbells.CapText / HudLevel): the rack card's tier line and the training level bar
	RackText = "Tier %d - up to Lv %d",
	RackMaxed = "Tier %d - MAXED",
	RackNoCap = "Tier %d - no max",
	HudText = "Level %s / %s",
	HudMaxed = "Level %s MAX",
	MaxedColor = "#FFB23D",
}

-- XP shown for an amount of saved Power (popups "+N XP", "+N XP / rep" on the BUY sign and the banner, the bar).
function Dumbbells.Xp(power: number): number
	return power * Dumbbells.Progress.XpPerPower
end

-- The level bar under STOP (Screens/Training/TrainingHud): dark rim and track, a blue fill that glides to the new
-- share of the level, gold while the x2 boost runs.
Dumbbells.LevelBar = {
	Rim = "#0B1630",
	Track = "#16284F",
	FillTop = "#5CC8FF",
	FillBottom = "#2A7BE8",
	BoostTop = "#FFE066",
	BoostBottom = "#FF9A1E",
	FillSeconds = 0.25,
}

-- The LEVEL UP moment (#74), on the training player's own screen: the camera punches in and back out (field of
-- view, like a sprint kick), the screen flashes light blue, and a big yellow "LEVEL UP!" with "Throw Power +N"
-- under it pops in, holds, then fades while it floats up.
Dumbbells.LevelUp = {
	Title = "LEVEL UP!",
	TitleColor = "#FFE23D",
	GainColor = "#3FC8FF",
	TitleHeight = 150, -- 1080p reference pixels
	GainHeight = 78,
	Top = 0.07, -- of the screen height: where the title starts
	PopSeconds = 0.16,
	HoldSeconds = 0.75,
	FadeSeconds = 0.4,
	RisePixels = 80, -- it floats up this far while it fades
	TintColor = "#8FDBFF",
	TintTransparency = 0.5, -- at the peak of the flash
	TintSeconds = 0.45,
	PunchFov = -10, -- degrees: zoom in ...
	PunchSeconds = 0.1,
	ReboundFov = 3, -- ... a little past normal on the way back ...
	ReboundSeconds = 0.14,
	SettleSeconds = 0.2, -- ... and settle
	Sound = "LevelUp", -- SFX name, "" = silent
	-- level-ups within MergeSeconds of the last one join ONE banner "LEVEL UP x N" with the Throw
	-- Power summed (Logic/LevelUpLayout.Merge); each merge pops the banner again and restarts its hold.
	MergeSeconds = 1.5,
	MultiTitle = "LEVEL UP", -- + " xN" when merged
	MergePopFrom = 0.8, -- a merge re-pops from this scale (a new banner pops from 0.4)
	-- Placement. Logic/LevelUpLayout.Place
	-- keeps the banner's whole life (Overshoot of the pop, RisePixels of the float) and every child in it (icon,
	-- title, gain line, outlines) clear of the trainer's HeadArea and of every OwnerBillboard on screen: the top
	-- centre at full size if it is clear, else smaller and / or beside them. The x2 circle keeps out of the same rect.
	Width = 6, -- of TitleHeight: the banner box (the icon takes the first TitleHeight of it, the title the rest)
	StrokePad = 8, -- reference px of text outline kept inside the box on every side
	OwnerBillboard = "PlotOwnerBillboard", -- Controllers/PlotPresentation: headshot + name + $/s over each plot
	Overshoot = 1.1, -- peak scale of the Back pop-in
	MinShrink = 0.55,
	GutterPixels = 10, -- screen px kept from the head area and the screen edges
	-- The trainer's head + Roblox's overhead name on screen: from the head's bottom to UpStuds above its top and
	-- NamePixels more (the name is drawn in screen px), at least NameHalfPixels each side of the head's centre.
	HeadArea = { UpStuds = 2.2, HalfWidthStuds = 1.6, NamePixels = 26, NameHalfPixels = 80 },
}

-- TRAIN pad (#49, #73): the blue ring of the player's own plot, a circle of Radius studs around Station.<Anchor>
-- (tools/build/Plots.luau draws the dashes at the same radius). The SERVER starts training when it sees the owner
-- standing still inside the ring for EnterSeconds, counts the reps on its own clock (every tier.RepInterval) and
-- stops when the player asks (STOP -> Event "TrainStop"), dies, leaves, or is no longer in the ring (ServerMargin
-- of slack: a teleport or a fling). While training the player has NO control: the client snaps
-- the character on Snap (from the anchor, in its axes; Y takes it down to the floor) and locks walking, jumping
-- and turning; only the camera and STOP work. After a stop the player has to step out of the ring before
-- training can start again.
Dumbbells.TrainPad = {
	Anchor = "Equipment",
	Radius = 5.6, -- 4.2 felt cramped
	Height = 8, -- studs above the anchor that still count as inside
	ServerMargin = 1.5,
	StillSpeed = 4, -- studs/s: slower than this is "standing" (2 missed players still settling after a step)
	EnterSeconds = 0.2,
	TickSeconds = 0.1,
	MaxCatchUpReps = 3, -- reps granted in one tick at most (a long server stall is dropped, not paid)
	-- Where the trainer stands, from the anchor in its axes, and which way they face (degrees about the vertical,
	-- from the anchor's own look direction): a step in front of the ring centre, back to the plot, so the camera
	-- in front shows the trainer with the stand and the plot behind.
	Snap = { X = 0, Y = -0.1, Z = -1.6, Yaw = 0 },
	-- After the player asked to stop, the client does not re-enter training for this long even though the server
	-- still says "training" (its answer is on the way: on a slow connection the retry pulled the player back).
	StopGraceSeconds = 2,
}

-- Black fade on entering and leaving training (the style of the throw-line cutscene,
-- Config/Throw.Cutscene.FadeSeconds). Out = to black, Hold = black while the character is placed, In = back.
Dumbbells.Fade = {
	OutSeconds = 0.22,
	HoldSeconds = 0.1,
	InSeconds = 0.3,
}

-- Training camera: in front of the trainer at three quarters, like the reference. It stays the
-- player's own orbit camera: they can turn and zoom it (ZoomMin..ZoomMax studs), the character cannot turn.
-- Front / Side / Up = where it starts, in studs from the trainer's feet in the trainer's own axes; Side is on the
-- side away from the stand. LookUp = height of the point it looks at.
Dumbbells.Camera = {
	Front = 11,
	Side = 6.5,
	Up = 5.6,
	LookUp = 3,
	ZoomMin = 8,
	ZoomMax = 26,
}

-- Dumbbells in hand and the lift (#50, #73). The server welds one dumbbell of the saved tier to each hand while
-- the player trains (Hands). GripYaw turns the dumbbell about the arm: 90 = the bar points front-to-back (a hammer
-- grip), so the long bars of the big tiers lie beside the body and never cross each other or the chest.
-- The lift is ONE shared procedural BICEPS CURL for every tier: the
-- shoulder holds the upper arm almost still (ShoulderTilt, Abduct) and the elbow bends from ElbowRest to ElbowTop,
-- so the fist rises from beside the hip to in front of the shoulder. The joints are turned directly (their
-- Transform, written before every simulation step, after the Animator). The only thing that depends on the
-- dumbbell is how far the arms are turned OUT: a wide model turns them out just enough for its upper end to clear
-- the head at the top (Logic/Dumbbells.CurlYaw). Every client plays it for every training character near its
-- camera, one curl per rep interval, the top on the server's rep.
-- When the owner uploads a real loop, put its id in AnimationId: the client that trains plays it instead (speed =
-- AnimationSeconds / rep interval) and the procedural curl is skipped.
Dumbbells.Hands = {
	Right = "RightHand",
	Left = "LeftHand",
	GripAttachment = { Right = "RightGripAttachment", Left = "LeftGripAttachment" },
	FallbackGripY = -0.2, -- studs from the hand centre when the avatar has no grip attachment
	GripYaw = 90, -- degrees about the arm
}
Dumbbells.Lift = {
	AnimationId = "", -- empty = the procedural curl below
	AnimationSeconds = 1, -- length of one curl in the uploaded loop
	TopAt = 0.45, -- share of the rep interval at which the dumbbells are highest (the rep lands here)
	AnimateWithinStuds = 140, -- characters farther than this from the camera are not animated
	Curl = {
		ShoulderTilt = 9, -- degrees the upper arm leans forward (the elbow stays in front of the ribs)
		Abduct = 3, -- degrees the arm leans away from the body
		ElbowRest = 8, -- degrees the elbow is bent at the bottom (a relaxed arm, not a locked one)
		-- at the top: the forearm just past horizontal, the fist in front of the shoulder and the bar almost upright
		-- in it (bent further, the upper end of a long bar comes back onto the shoulder and the head)
		ElbowTop = 87,
		HeadHalf = 0.62, -- studs from the middle of the body that the head takes
		Gap = 0.12, -- studs kept between a dumbbell and the head
		MinYaw = 3, -- degrees the arm is turned out at least
		MaxYaw = 38, -- and at most (a huge model may then touch the head)
	},
}

-- x2 button: while training the server offers it at a random moment; a tap on the active offer doubles the rep
-- speed and the gain for DurationSeconds. The next offer comes CooldownMin..CooldownMax seconds after the boost
-- ends, or after an untapped offer disappears (ButtonLifetime seconds).
Dumbbells.Boost = {
	Multiplier = 2,
	DurationSeconds = 2.5,
	CooldownMin = 4,
	CooldownMax = 10,
	ButtonLifetime = 3,
	TapGraceSeconds = 0.35, -- a tap that left the client just before the button expired still counts
	MaxTapsPerSecond = 6, -- taps above this are dropped by the server
	ButtonSize = 150, -- reference pixels (1080p); never under 64 screen px
	Color = "#FFD34D",
	Hint = "TAP!", -- under the x2 in the circle
	SparkMultiplier = 2, -- sparks per rep are multiplied by this while the boost runs (and turn gold)
	EffectColor = "#FF9A00", -- sparks, floor pulse and ring while boosted: a deep orange gold that reads on snow
	RingStuds = 8.4, -- the standing ring on the ground during the boost
	RingTransparency = { Min = 0.1, Max = 0.4 },
}

-- "+N XP" popup per rep (#51, #74): the server's gain appears over the trainer, falls FallPixels (1080p reference
-- pixels, scaled like the HUD) and fades over FadeSeconds; at most MaxAtOnce on screen.
Dumbbells.Popup = {
	FallPixels = 210, -- judge round 2: 90 px read as a fade, not a fall
	FadeSeconds = 1.0, -- life of one popup
	HoldShare = 0.55, -- it stays fully opaque for this share of its life, then fades
	FanPixels = 54, -- popups drift left / straight / right in turn, so boosted ones do not stack
	MaxAtOnce = 6,
	Height = 76, -- reference pixels: the text is this tall
	Width = 6.2, -- of the height
	JitterPixels = 56, -- each popup starts up to this far left / right of the spawn point
	-- Studs from the head to the spawn point: Right along the camera's right, Up above the head (
	-- the popups float above the player).
	HeadOffset = { Right = 0, Up = 2.4 },
	Stroke = 4.5, -- outline thickness: the popup must read on snow
	Suffix = " XP",
	Color = "#3FD0FF",
	BoostColor = "#FFD34D", -- popups paid while the x2 boost runs
}

-- Per-rep effect and HUD bump (#51): a few small sparks from each dumbbell at the top of the lift, in the tier's
-- colour, and the HUD power number swells for a moment. Deliberately small: enough to feel every rep.
Dumbbells.Effect = {
	Sparks = 12,
	SparkSeconds = 0.6,
	SparkSize = 1.0, -- judge round 1: 0.32 could not be seen from the training camera; round 2: 0.6 neither
	SparkSpeed = 9,
	-- Sparks are drawn in the tier's own saturated colour with little glow: pale glowing sparks vanish on snow.
	SparkWhiten = 0,
	MinSaturation = 0.85, -- sparks and the floor pulse: pale tier colours (ice, steel, crystal) are made vivid
	MaxValue = 0.92,
	FloorLift = 0.45, -- studs above the feet: rings on the ground must clear the snow floor
	SparkGlow = 0.15,
	-- A ring on the ground that grows out from the trainer's feet on every rep (studs across, seconds).
	-- (#74: fainter, the camera in front now looks straight at it)
	Pulse = { From = 3.2, To = 8, Seconds = 0.3, Thickness = 0.12, Transparency = 0.6 },
}
-- Sounds (#57), names from Source/Game/AssetsIds/Sounds SFX; "" = silent. Purchase: for the buyer, from the server.
-- OfferAppears / BoostStarts: for the training player, on their client.
Dumbbells.Sounds = {
	Purchase = "UpgradeBuy",
	OfferAppears = "StarDing",
	BoostStarts = "MaxUpgrade",
	Rep = "DumbbellRep", -- a soft clank per own server rep (Controllers/Training/DumbbellLift)
}

-- The stand pops when its model changes to another tier (#57): it starts at From of its size, overshoots to Over and
-- settles at 1 within Seconds, with a burst of Sparks in the new tier's colour. For everyone who sees the plot.
Dumbbells.StandPop = {
	Seconds = 0.35,
	From = 0.6,
	Over = 1.14,
	Sparks = 14,
}

Dumbbells.Bump = {
	Scale = 1.14, -- more than this and the number runs into the gear button beside it
	Seconds = 0.22,
}

-- The tier a saved DumbbellTier stands for: a missing, broken or out-of-range value falls back into the list, so a
-- save never breaks when the list changes.
function Dumbbells.Get(tier: any): (Tier, number)
	local index = Dumbbells.StartTier
	if type(tier) == "number" and tier == tier then
		index = math.clamp(math.floor(tier), 1, #Dumbbells.Tiers)
	end
	return Dumbbells.Tiers[index], index
end

-- The tier bought next, nil at the last one (the panel shows MAX).
function Dumbbells.Next(tier: any): Tier?
	local _, index = Dumbbells.Get(tier)
	return Dumbbells.Tiers[index + 1]
end

return Dumbbells
