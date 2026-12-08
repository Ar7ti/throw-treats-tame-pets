--!strict
-- Pure rules of the Robux shop: real timers (the Server Luck ladder is Logic/ServerLuck), the motion curves of the
-- window (bob / wiggle / shine, Config/Shop.Motion) and the gift checks the server applies before a prompt.
local Products = require("../Config/Products")
local ShopConfig = require("../Config/Shop")

local Shop = {}

-- Seconds left (never negative) and the clock text: "14:59", "1:02:03"; "" when nothing is left.
function Shop.TimeLeft(endsAt: number?, now: number): (number, string)
	local left = math.max(0, math.floor((endsAt or 0) - now))
	if left <= 0 then
		return 0, ""
	end
	local h, m, s = left // 3600, (left % 3600) // 60, left % 60
	if h > 0 then
		return left, string.format("%d:%02d:%02d", h, m, s)
	end
	return left, string.format("%d:%02d", m, s)
end

-- Motion at time t (seconds since the window opened): bob offset (reference px), wiggle angle (degrees), shine
-- position (0..1 while sweeping, -1 = hidden) and the title breathe scale. Pure so the curves are tested.
function Shop.Motion(t: number, reduced: boolean): { Bob: number, Wiggle: number, Shine: number, Breathe: number }
	if reduced then
		return { Bob = 0, Wiggle = 0, Shine = -1, Breathe = 1 }
	end
	local m = ShopConfig.Motion
	local bob = math.sin(t / m.BobSeconds * 2 * math.pi) * m.BobStuds
	local wiggleAt = t % m.WiggleEverySeconds
	local wiggle = 0
	if wiggleAt < m.WiggleSeconds then
		local a = wiggleAt / m.WiggleSeconds
		wiggle = math.sin(a * 4 * math.pi) * (1 - a) * m.WiggleDegrees
	end
	local shineAt = t % m.ShineEverySeconds
	local shine = if shineAt < m.ShineSeconds then shineAt / m.ShineSeconds else -1
	local breathe = 1 + math.sin(t * 2) * m.TitlePulse
	return { Bob = bob, Wiggle = wiggle, Shine = shine, Breathe = breathe }
end

-- The cash / power pack tag at a position (Config/Shop.PackTags), nil = none.
function Shop.Tag(position: number): string?
	return ShopConfig.PackTags[position]
end

export type GiftCheck = {
	ProductKey: string,
	BuyerId: number,
	RecipientId: number,
	RecipientLoaded: boolean, -- on this server and its data loaded
	RecipientOwnsPass: boolean, -- gift pass products: the recipient owns that pass already
	RecipientRestricted: boolean, -- paid random items restricted for the recipient (PolicyService)
	BuyerRestricted: boolean,
	RandomEgg: boolean, -- the product is a random egg
}

-- nil = allowed, else the reason shown to the buyer. Order: product, self, recipient, policy, pass.
function Shop.GiftRefusal(check: GiftCheck): string?
	local product = Products.Products[check.ProductKey]
	if not product or not Products.Giftable[check.ProductKey] then
		return "This can't be gifted"
	end
	if product.Id == 0 then
		return "SOON"
	end
	if check.RecipientId == check.BuyerId then
		return "Pick another player"
	end
	if not check.RecipientLoaded then
		return "That player is not here"
	end
	if check.RandomEgg and (check.BuyerRestricted or check.RecipientRestricted) then
		return "Not available in your region"
	end
	if product.GiftPass and check.RecipientOwnsPass then
		return "They already own it"
	end
	return nil
end

export type PendingGift = { Key: string, Recipient: number, Expires: number }
export type GiftFacts = {
	Pending: PendingGift?, -- the buyer's remembered gift choice (Monetization pendingGift), nil = none
	ProductKey: string, -- the receipt's product
	Now: number, -- os.clock()
	RecipientHere: boolean, -- the chosen recipient is on this server and loaded
	RecipientOwnsPass: boolean, -- gift pass products: the recipient owns that pass by now
	BuyerOwnsPass: boolean, -- gift pass products: the buyer owns that pass
}
-- Who a receipt is for: "Recipient" (the chosen player gets it), "Buyer" (no gift choice for this product, or the
-- recipient left: the buyer gets it, nothing paid is lost) or "Credit" (a pass gift nobody can use: the recipient
-- left or got the pass meanwhile and the buyer owns it too, so the buyer keeps a saved gift credit to send later
-- for free instead of a pass they already own). Also returns whether the pending choice is used up by this receipt.
function Shop.GiftTarget(facts: GiftFacts): ("Recipient" | "Buyer" | "Credit", boolean)
	local product = Products.Products[facts.ProductKey]
	local passGift = product ~= nil and product.GiftPass ~= nil
	local pending = facts.Pending
	local matches = pending ~= nil and pending.Key == facts.ProductKey and pending.Expires >= facts.Now
	if matches and facts.RecipientHere and not (passGift and facts.RecipientOwnsPass) then
		return "Recipient", true
	end
	if passGift and facts.BuyerOwnsPass then
		return "Credit", matches
	end
	return "Buyer", matches
end

-- A second gift while one is waiting for its receipt is refused (one pending choice per buyer, so a receipt never
-- reaches the wrong player). nil = allowed.
function Shop.PendingRefusal(pending: PendingGift?, now: number): string?
	if pending and pending.Expires >= now then
		return "Finish your other gift first"
	end
	return nil
end

-- A pass key -> its gift product key (Products.GiftPasses); nil = not giftable.
function Shop.GiftProductFor(key: string): string?
	if Products.Passes[key] then
		return Products.GiftPasses[key]
	end
	return if Products.Giftable[key] then key else nil
end

return Shop
