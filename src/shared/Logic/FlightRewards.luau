--!strict
-- Pure rules of the flight rewards (Config/FlightRewards). The server rolls and grants with them; Lune tests pin them.
-- FlightRewards.RollGift(rng) "Coins" | "Food" | "Potion" (one rng draw)
-- FlightRewards.GiftCash(kind, coinGift, nextPrice?) cash this gift pays (every kind pays at least the coin gift)
-- FlightRewards.PotionUntil(now, current) the saved expiry after a potion is caught
-- FlightRewards.PotionLuck(untilTime, now) pet luck multiplier of a running potion (1 = none)
-- FlightRewards.Boost(distance, s) studs a regular snowflake caught at flight fraction s adds
-- FlightRewards.Layout(width, height, scale) screen rects of the "x2 LUCK" badge and the reward popup
local Config = require("../Config/FlightRewards")
local FlightLayout = require("./FlightLayout")
local Weighted = require("./Weighted")

local FlightRewards = {}

export type Kind = "Coins" | "Food" | "Potion"

-- Fixed order, so a seed always gives the same kind.
FlightRewards.Kinds = { "Coins", "Food", "Potion" } :: { Kind }

function FlightRewards.Odds(): { Weighted.Entry<Kind> }
	local entries: { Weighted.Entry<Kind> } = {}
	for _, kind in FlightRewards.Kinds do
		table.insert(entries, { Value = kind, Weight = (Config.Gift.Weights :: any)[kind] or 0 })
	end
	return Weighted.Normalize(entries)
end

function FlightRewards.RollGift(rng: () -> number): Kind
	return Weighted.Pick(FlightRewards.Odds(), rng)
end

-- `nextPrice` = price of the next food the player does not own (nil = owns them all).
function FlightRewards.GiftCash(kind: Kind, coinGift: number, nextPrice: number?): number
	local coin = math.max(0, math.floor(coinGift))
	if kind ~= "Food" then
		return coin
	end
	local food = Config.Gift.Food
	if not nextPrice then
		return coin * food.AllOwnedGifts
	end
	local cash = math.floor(math.max(0, nextPrice) * food.PriceShare)
	return math.clamp(cash, coin * food.MinGifts, coin * food.MaxGifts)
end

function FlightRewards.PotionUntil(now: number, current: number?): number
	return math.max(tonumber(current) or 0, now + Config.Potion.Seconds)
end

function FlightRewards.PotionLuck(untilTime: number?, now: number): number
	return if (tonumber(untilTime) or 0) > now then Config.Potion.Multiplier else 1
end

function FlightRewards.Boost(distance: number, s: number): number
	return math.max(0, distance) * (1 - math.clamp(s, 0, 1)) * Config.Boost.Share
end

-- Badge: right of the "123 m" counter, same row (the counter row already shares the screen band of the world catch
-- popups by design, Logic/FlightLayout). Popup: centred under the counter AND under the catch popup band (so the
-- "+$N" world popup and this one never stack), above the treat's path. Same reference px and UiScale as
-- Screens/Throw/ThrowHud's flight stack (Logic/FlightLayout.Ref), clamped inside the screen with a 16 px gutter.
function FlightRewards.Layout(width: number, height: number, scale: number): { [string]: FlightLayout.Rect }
	local catch = FlightLayout.CatchPopup(width, height)
	local meters = FlightLayout.Ref.Meters
	local look = Config.Look
	local gutter = 16
	local badgeW = look.Badge.W * scale
	local badgeX = math.min(width / 2 + (meters.W / 2 + look.Badge.Gap) * scale, width - gutter - badgeW)
	local popupW = math.min(look.Popup.W * scale, width - 2 * gutter)
	return {
		Badge = { X = badgeX, Y = meters.Top * scale, W = badgeW, H = look.Badge.H * scale },
		Popup = {
			X = (width - popupW) / 2,
			Y = math.max((meters.Top + meters.H) * scale, catch.Y + catch.H) + look.Popup.Gap * scale,
			W = popupW,
			H = look.Popup.H * scale,
		},
	}
end

return FlightRewards
