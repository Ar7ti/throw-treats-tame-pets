--!strict
-- What a catch in flight gives (task D, 2026-11-25). Every number of the flight rewards lives here; the pure rules are
-- in Logic/FlightRewards, the server decides and grants in Services/Throw/Throw (on the server's own steering path,
-- never on a client report), the client shows it in Controllers/Throw/FlightRewardsFx.
-- Golden snowflake: x2 pet luck for this throw (Config/Snowflakes.LuckMultiplier, unchanged); the client adds the
-- "x2 LUCK" badge beside the flight distance counter.
-- Gift: one server roll per caught gift (Gift.Weights). Every kind pays the coin gift
-- (Logic/ThrowMath.GiftCash = Config/Pickups.Gift.IncomeSeconds of plot income), so the existing
-- "+$N" catch popup is always true:
-- Coins = the coin gift.
-- Food = "food money": Food.PriceShare of the price of the next food the player does not own yet
-- (Logic/TreatOrder.Next), never under the coin gift, at most Food.MaxGifts coin gifts; a player who owns
-- every food gets Food.AllOwnedGifts coin gifts. Foods are owned forever, so a "free food" is cash
-- towards the next one (simple and honest: the popup names that food and the real amount).
-- Potion = the coin gift + a luck potion: every throw's pet luck x Potion.Multiplier until the saved
-- LuckPotionUntil (os.time, so it also runs down while the player is offline). A new potion while one
-- runs restarts the full Potion.Seconds (never stacks past it).
-- Boost: the forward push of a regular snowflake. NOT wired (Enabled = false): the client arc of a throw is
-- fixed at the launch (Controllers/Throw/ThrowController), so a landing moved mid-flight would
-- make the treat jump at the landing. Logic/FlightRewards.Boost is the maths for when it is.
-- The sky booster rings (Config/SkyBoosters, 2026-11-27) are the forward push that works: decided
-- before the launch, so the launch already carries the final landing.

local FlightRewards = {}

FlightRewards.Gift = {
	-- Server roll per caught gift (relative weights).
	Weights = { Coins = 70, Food = 25, Potion = 5 },
	Food = {
		PriceShare = 0.05, -- of the next unowned food's price
		MinGifts = 1, -- never less than one coin gift
		MaxGifts = 3, -- never more than this many coin gifts
		AllOwnedGifts = 2, -- every food owned: this many coin gifts
	},
}

FlightRewards.Potion = {
	Multiplier = 1.5,
	Seconds = 300,
	Attribute = "LuckPotionUntil", -- player attribute (os.time) the client reads; 0 = none
}

FlightRewards.Boost = {
	Enabled = false, -- see the header: needs a client hook before it can move the landing
	Share = 0.10, -- of the distance still to fly at the catch
}

-- Client look (Controllers/Throw/FlightRewardsFx). Sizes are 1080p reference px x the HUD UiScale, laid out by
-- Logic/FlightRewards.Layout next to Logic/FlightLayout's flight text (tests/FlightRewards.spec: never over the
-- treat's path or the other flight text).
FlightRewards.Look = {
	-- Text: %d = Snowflakes.LuckMultiplier
	Badge = { Gap = 10, W = 150, H = 32, Text = "x%d LUCK", Color = "#FFD84A", Stroke = "#5A3A00" },
	Popup = { Gap = 8, W = 460, H = 40, Seconds = 2.2, FadeSeconds = 0.4, Color = "#FFFFFF", Stroke = "#0E1A33" },
	Colors = { Coins = "#7CFF52", Food = "#FFB24A", Potion = "#C69BFF" },
	Sounds = { Coins = "CoinCollect", Food = "CoinCollect", Potion = "MaxUpgrade", Gap = 0.15 },
}

return FlightRewards
