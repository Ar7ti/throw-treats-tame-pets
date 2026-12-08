--!strict
-- My Animals panel (block C, 2026-11-21; Screens/PetInventory + Services/PetInventory).

local Animals = {
	-- A pet sells for this many seconds of its current income (the
	-- reference sells a $373/s pet for $7.46K = 20 s). Selling is never undone.
	SellIncomeSeconds = 20,
	-- Size tag on a row (Config/Pets Size, 1 = 8 studs tall), checked from the top.
	SizeTags = {
		{ MinSize = 4, Label = "HUGE" },
		{ MinSize = 2.4, Label = "LARGE" },
		{ MinSize = 1.6, Label = "BIG" },
	},
	-- Selling (#105, ): the owner's own model Workspace.SellPlace (Tent Roof, Wood,
	-- ActivationCircle, ZonePad, BillboardGui), found BY NAME and never changed, moved or rebuilt by code. Night task
	-- 05: the zone is the cylinder Config/WalkIn.Zones.Sell standing on the ZonePad: touching it opens the Sell window,
	-- leaving it closes it, exactly like the Food Shop. The server sells only to a character inside it.
	SellPlace = {
		Model = "SellPlace", -- a child of Workspace
		Zone = "ZonePad",
		PollSeconds = 0.2,
		Window = "Sell", -- the window name in Screens/Shop/_State
	},
	-- The Sell window (Screens/Shop/SellWindow). Sizes in 1080p reference pixels.
	SellWindow = {
		Title = "Sell Pets",
		Width = 1180,
		Height = 820,
		HeaderHeight = 110,
		ValueHeight = 170,
		RowHeight = 170,
		ButtonWidth = 300,
		ButtonHeight = 104, -- 44 px and more on a phone
		MaxRows = 60, -- rows drawn (each has a 3D picture); the rest show as "+N more"
		SureSeconds = 3, -- an unanswered "SURE?" goes back to SELL
		GainSeconds = 0.9, -- the "+$N" that rises after a sale
		GainRise = 90,
		Sound = "MoneySound",
		HeaderTop = "#5FE3D6",
		HeaderBottom = "#1E9FB4",
		Body = "#0B1220",
		Row = "#16233A",
		Snow = "#F4FBFF",
		Ice = "#A6F6EB",
		Money = "#7CFF52",
		Dim = "#B9C7DC",
		Used = "#FFE29B",
		ValueLabel = "SPARE PETS VALUE",
		ListLabel = "YOUR PETS",
		Hint = "Sell all keeps plot, hand and hotbar pets",
		Empty = "You have no pets to sell.",
		Sell = "SELL",
		Sure = "SURE?",
		OnPlot = "ON PLOT",
		SellAll = "SELL ALL",
		NoSpare = "NO SPARE PETS",
		Cancel = "CANCEL",
		Confirm = "CONFIRM",
	},
	SellPerSecond = 4, -- Net rate limit for PetSell / PetEquipBest
	-- ten hotbar slots (keys 1-9 and 0); every other pet off the plot sits in the backpack (`).
	HotbarSlots = 10,
	HotbarPerSecond = 8, -- Net rate limit for PetHotbar
	MaxBackpackRows = 40, -- rows drawn in BACKPACK (each has a 3D portrait); the rest show as "+N more"
}

return Animals
