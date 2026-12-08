--!strict
-- Every Roblox game pass and developer product. Id = 0 means SOON: the UI shows the offer as "SOON" and never
-- prompts. Robux prices match the real products. Ids: created on Roblox through Studio's Open Cloud ("create
-- the products yourself"); a price change on Roblox must change Robux here too.
-- Cash packs scale with income: grant = max(MinCash, IncomeMinutes * 60 * current $/s), so they never go stale.
-- Power packs scale with level: grant = max(Power, PowerPercent * current power) (Logic/Packs).

export type Pass = {
	Id: number,
	Name: string,
	Robux: number,
	Multiplier: number?, -- x2 Cash: plot income x this; x2 Training: training power x this
}
export type Product = {
	Id: number,
	Name: string,
	Robux: number,
	IncomeMinutes: number?, -- cash packs
	MinCash: number?, -- cash packs
	Power: number?, -- power packs: minimum grant
	PowerPercent: number?, -- power packs: share of the player's current power (scales with level)
	GiftPass: string?, -- gift products: the Passes key the RECIPIENT gets (saved GiftedPasses)
}

local Products = {}

Products.Passes = {
	DoubleCash = { Id = 2100024666, Name = "x2 Cash", Robux = 99, Multiplier = 2 },
	DoubleTraining = { Id = 2098584543, Name = "x2 Training", Robux = 149, Multiplier = 2 },
	ExtraSlots = { Id = 2098734659, Name = "+4 Plot Slots", Robux = 79 },
	VIP = { Id = 0, Name = "VIP", Robux = 299 },
} :: { [string]: Pass }

-- stylua: ignore
Products.Products = {
	-- Cash packs (scale with income)
	CashPack1 = { Id = 3736572873, Name = "Pile of Cash", Robux = 24, IncomeMinutes = 10, MinCash = 500 },
	CashPack2 = { Id = 3736572969, Name = "Sack of Cash", Robux = 59, IncomeMinutes = 60, MinCash = 3000 },
	CashPack3 = { Id = 3736572984, Name = "Chest of Cash", Robux = 79, IncomeMinutes = 120, MinCash = 7000 },
	CashPack4 = { Id = 3736572997, Name = "Vault of Cash", Robux = 199, IncomeMinutes = 400, MinCash = 25000 },
	-- Power packs
	PowerPack1 = { Id = 3736573008, Name = "Power Snack", Robux = 25, Power = 500, PowerPercent = 0.25 },
	PowerPack2 = { Id = 3736573018, Name = "Power Meal", Robux = 69, Power = 2000, PowerPercent = 1 },
	PowerPack3 = { Id = 3736573034, Name = "Power Feast", Robux = 199, Power = 8000, PowerPercent = 4 },
	-- Eggs (Config/Eggs)
	RegularEgg1 = { Id = 3736582049, Name = "Regular Egg", Robux = 49 },
	RegularEgg3 = { Id = 3736582055, Name = "3 Regular Eggs", Robux = 129 },
	RegularEgg10 = { Id = 3736582068, Name = "10 Regular Eggs", Robux = 399 },
	PremiumEgg1 = { Id = 3736582081, Name = "Premium Egg", Robux = 79 },
	PremiumEgg3 = { Id = 3736582088, Name = "3 Premium Eggs", Robux = 199 },
	PremiumEgg10 = { Id = 3736582098, Name = "10 Premium Eggs", Robux = 649 },
	-- paste the Server Luck Developer Product id here. While it is 0 the card is HIDDEN (no SOON).
	-- Server Luck ladder: one product per step, Config/Events.ServerLuck.Steps
	ServerLuck2 = { Id = 3736573048, Name = "Server Luck x2", Robux = 49 },
	ServerLuck4 = { Id = 3736573058, Name = "Server Luck x4", Robux = 99 },
	ServerLuck8 = { Id = 3736573069, Name = "Server Luck x8", Robux = 179 },
	ServerLuck16 = { Id = 3736573089, Name = "Server Luck x16", Robux = 299 },
	ServerLuck32 = { Id = 3736573094, Name = "Server Luck x32", Robux = 499 },
	ServerLuck64 = { Id = 3736573106, Name = "Server Luck x64", Robux = 799 },
	ServerLuck128 = { Id = 3736573120, Name = "Server Luck x128", Robux = 1299 },
	-- gifting a game pass needs its own developer product (Roblox passes cannot be bought for someone
	-- else); the receipt grants the pass to the chosen player (saved GiftedPasses). Same price as the pass.
	GiftDoubleCash = { Id = 3736573132, Name = "Gift: x2 Cash", Robux = 99, GiftPass = "DoubleCash" },
	GiftDoubleTraining = { Id = 3736573145, Name = "Gift: x2 Training", Robux = 149, GiftPass = "DoubleTraining" },
	GiftExtraSlots = { Id = 3736573161, Name = "Gift: +4 Plot Slots", Robux = 79, GiftPass = "ExtraSlots" },
	-- Non-random alternatives, offered where PolicyService restricts paid random items
	RegularEggDirect = { Id = 3736582112, Name = "Sled Husky", Robux = 99 },
	PremiumEggDirect = { Id = 3736582121, Name = "Polar Griffin", Robux = 249 },
} :: { [string]: Product }

-- Shop windows list offers in this order.
Products.CashPacks = { "CashPack1", "CashPack2", "CashPack3", "CashPack4" }
Products.PowerPacks = { "PowerPack1", "PowerPack2", "PowerPack3" }

-- Gamepasses the shop sells, in order. VIP is left out: it has no perk in the game yet.
Products.ShopPasses = { "DoubleCash", "DoubleTraining", "ExtraSlots" }
-- Pass key -> the developer product that gifts it.
Products.GiftPasses =
	{ DoubleCash = "GiftDoubleCash", DoubleTraining = "GiftDoubleTraining", ExtraSlots = "GiftExtraSlots" }
-- Developer products that can be bought for another player on the server (GIFT button). Server Luck is for the whole
-- server already. Eggs are back; a random egg gift still follows the PolicyService rule
-- (Logic/Shop.GiftRefusal), the non-random alternatives are not giftable.
Products.Giftable = {
	RegularEgg1 = true,
	RegularEgg3 = true,
	RegularEgg10 = true,
	PremiumEgg1 = true,
	PremiumEgg3 = true,
	PremiumEgg10 = true,
	CashPack1 = true,
	CashPack2 = true,
	CashPack3 = true,
	CashPack4 = true,
	PowerPack1 = true,
	PowerPack2 = true,
	PowerPack3 = true,
	GiftDoubleCash = true,
	GiftDoubleTraining = true,
	GiftExtraSlots = true,
}
-- A chosen gift recipient is forgotten after this long without a receipt (the next purchase is for yourself again).
Products.GiftPendingSeconds = 120

-- ProcessReceipt: after granting, wait at most this long for ProfileStore to confirm the save before answering
-- PurchaseGranted (else NotProcessedYet; Roblox retries and the recorded purchase id is never granted twice).
Products.ReceiptSaveSeconds = 15
-- Toast while a bought egg waits for its confirmed save (the hatch reel plays only after it, Monetization).
Products.ReceiptSavingText = "Saving your egg... it hatches as soon as it is saved!"
-- Remote rate (per player per second) of the purchase prompt guard.
Products.PromptRequestsPerSecond = 2
-- PolicyService lookups: tries before treating the player as restricted (safe default: no paid random items).
Products.PolicyTries = 3

return Products
