--!strict
-- Boost items (friends' playtest: "new items in the shop that sit in the inventory; more things to
-- spend cash on"). Bought with IN-GAME CASH only (never Robux) in the shop's Boosts section, kept in the saved item
-- inventory (data.Items: item id -> count, at most MaxCount each), used from the Inventory panel's Items tab. Using one
-- starts its timer or adds its Seconds to the running one (os.time, so it runs down offline too), never past
-- MaxSeconds of time left (Logic/Boosts.CanUse refuses a use that would overflow it: no item is ever wasted).
--
-- Price = max(MinPrice, PriceSeconds x the player's income $/s) (Logic/Boosts.Price; income = Services/IncomeService
-- Rate = plot x pass x zone bonus, never the Cash Potion itself), rounded UP to 3 significant digits: a real cash
-- sink at every stage. The client shows the price from the server-published player attribute BoostRate; the server
-- re-prices on buy and refuses when its price is above the one the window showed ("PriceChanged").
--
-- Stacking (decided 2026-11-27):
-- * Luck Potion (x1.5) IS the existing luck potion: the same saved LuckPotionUntil as the flight gift potion, the
-- daily streak and zone mastery rewards, the same x1.5 (tests check it equals Config/FlightRewards.Potion).
-- * Super Luck Potion (x3) has its own timer. Luck potions never multiply with each other: while both run, the
-- strongest counts (x3, not x4.5) (Logic/Boosts.PotionLuck). Potions DO multiply with the treat, Advent luck,
-- Server Luck and the Lucky Hour, like the gift potion always did (odds stay bounded by Pets.RankCap).
-- * Cash Potion (x2) multiplies the LIVE plot income only (drips; IncomeRate shows it): offline income and every
-- "seconds of income" reward (daily, mastery, gifts, packs, these prices) use the rate without it.
-- * XP Potion (x2) multiplies training power from dumbbells and treadmills, on top of the x2 Training pass.

export type Kind = "Luck" | "SuperLuck" | "Cash" | "Xp"
export type Item = {
	Id: string, -- the saved key in data.Items
	Kind: Kind,
	Name: string,
	Effect: string, -- one line on the shop card / items card
	Short: string, -- the tray tile badge ("x2")
	Multiplier: number,
	Seconds: number, -- time one use adds
	PriceSeconds: number, -- seconds of the player's income one costs
	MinPrice: number, -- cash floor (a new player with no income)
	Icon: string, -- AssetsIds/Ui key ("" id = a coloured disc with Short)
	Color: string,
}

local Boosts = {}

-- "the shop is purely a Robux donation shop; postpone the potions". OFF = no Boosts shop section, no
-- Items tab, no boost tile in the event tray, BoostShop refuses buy / use, zone rewards give no potion, and no item
-- timer (Cash / XP / Super Luck) counts; the flight gift / daily / mastery luck potion (LuckPotionUntil) works as
-- before. Saved keys Items / BoostUntil stay (additive) but nothing grants or reads them. true brings it all back.
Boosts.Enabled = false

-- stylua: ignore
Boosts.List = {
	{ Id = "LuckPotion", Kind = "Luck", Name = "Luck Potion", Effect = "x1.5 pet luck for 10 min", Short = "x1.5",
		Multiplier = 1.5, Seconds = 600, PriceSeconds = 240, MinPrice = 2500, Icon = "AdventLuck", Color = "#B86BFF" },
	{ Id = "CashPotion", Kind = "Cash", Name = "Cash Potion", Effect = "x2 plot income for 10 min", Short = "x2",
		Multiplier = 2, Seconds = 600, PriceSeconds = 360, MinPrice = 5000, Icon = "CashPotion", Color = "#3FCB5A" },
	{ Id = "XpPotion", Kind = "Xp", Name = "XP Potion", Effect = "x2 training power for 10 min", Short = "x2",
		Multiplier = 2, Seconds = 600, PriceSeconds = 300, MinPrice = 4000, Icon = "XpPotion", Color = "#4FA8FF" },
	{ Id = "SuperLuckPotion", Kind = "SuperLuck", Name = "Super Luck Potion", Effect = "x3 pet luck for 5 min",
		Short = "x3", Multiplier = 3, Seconds = 300, PriceSeconds = 900, MinPrice = 25000, Icon = "SuperLuckPotion",
		Color = "#FFB020" },
} :: { Item }

Boosts.ById = {} :: { [string]: Item }
Boosts.ByKind = {} :: { [string]: Item }
for _, item in Boosts.List do
	Boosts.ById[item.Id] = item
	Boosts.ByKind[item.Kind] = item
end

Boosts.MaxSeconds = 3600 -- time left on one boost never goes past this (1 h)
Boosts.MaxCount = 99 -- items of one kind in the item inventory
Boosts.PriceDigits = 3 -- prices rounded up to this many significant digits

-- Saved timers: Luck uses data.LuckPotionUntil (shared with the gift potion); the others data.BoostUntil[Kind].
-- Player attributes (os.time the boost ends, 0 = none): LuckPotionUntil, BoostUntil_<Kind>.
Boosts.AttributePrefix = "BoostUntil_"
Boosts.RateAttribute = "BoostRate" -- player attribute: the $/s the prices are computed from
Boosts.PublishSeconds = 1 -- how often the server refreshes BoostRate / the timer attributes

Boosts.RequestsPerSecond = { Buy = 4, Use = 4 } -- Net rate per player
Boosts.Sounds = { Buy = "Purchase", Use = "MaxUpgrade" } -- SoundController SFX for the player

-- Shop section (Screens/Shop/_BoostCards) + Inventory Items tab (Screens/Boosts/_ItemsGrid) + tray tile.
Boosts.Look = {
	Owned = "You have %d",
	Use = "USE",
	Full = "Max %d min",
	ItemsTab = "Items",
	PetsTab = "Pets",
	Bought = "%s bought! Find it in your Inventory > Items",
	Used = "%s active: %s left",
	TrayInfo = "Your boosts",
	CycleSeconds = 2.5, -- the tray tile shows one running boost at a time, in turn
	CashColor = "#FFE14A",
}

return Boosts
