--!strict
-- Tap outside a window closes it ("don't make me reach for the X: a click anywhere off the menu
-- closes it", My Animals, Index, Shop and every other window of Screens/Shop/_State). Controllers/TapOutsideClose.
local TapOutside = {
	Enabled = true,
	-- a tap, not a camera drag: released within MaxSeconds and MaxMovePx of where it went down
	MaxSeconds = 0.4,
	MaxMovePx = 14,
	-- windows that stay open on an outside tap (the player is busy inside them); _State names
	Keep = {} :: { string },
}

return TapOutside
