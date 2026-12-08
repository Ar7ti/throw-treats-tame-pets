--!strict
-- Plot income: drips into the balance by itself every tick (no collect button), with
-- a "+$12" coin animation in a bottom corner. Offline income from plot pets, capped at OfflineCapHours, shown in a
-- "While you were away" window once per session.

local Income = {
	TickSeconds = 1,
	-- Economy v3: a full day away counts (was 8 h), so a player who logs
	-- out between daily sessions is not left far behind one who leaves the character training AFK.
	OfflineCapHours = 24,
	OfflineMultiplier = 0.5, -- offline earns half the live rate
	OfflineMinSeconds = 60, -- shorter absences show no window
	-- 2026-11-27: cash stops growing at 2^53 - 1 (exact whole numbers; every price is far below). Logic/CashCap.
	MaxCash = 2 ^ 53 - 1,
	PopupMinAmount = 1, -- the coin animation shows ticks of at least this much
	StampSeconds = 60, -- LastOnline is stamped this often while playing, so a server crash can't overpay offline
	-- "While you were away" (Screens/OfflineIncome; owner reference 2026-11-24): big white outlined text, the
	-- money in green, one button. Shown once per session, on join. Sizes in 1080p reference pixels.
	OfflineWindow = {
		Title = "While you were away " .. utf8.char(0x1F634), -- sleeping face
		Detail = "your pets kept earning for %s!", -- %s = the time counted ("2h 14m")
		DetailShort = "your pets kept earning!",
		Button = "COLLECT",
		MoneyColor = "#3DFF4E",
		BackColor = "#0C1220",
		BackTransparency = 0.3,
		Width = 780,
		Height = 420,
		MinWidth = 320,
		MinHeight = 216,
		ButtonWidth = 320,
		ButtonHeight = 96,
		CentreY = 0.45, -- of the screen height
		PopSeconds = 0.3,
	},
}

return Income
