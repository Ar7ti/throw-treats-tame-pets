--!strict
-- Where a thrower stands on the throw line (Config/Throw.Start.SlotOffsets, two players throwing at
-- once stacked inside each other on the line centre). Pure.
-- ThrowSlots.Lateral(plotIndex, currentLateral, halfWidth) -> studs along ThrowOrigin.RightVector: the plot's own
-- slot (plot indexes are unique per server, so two throwers never share one); without a plot index, the player's
-- current lateral; always inside the lane (halfWidth - Start.LaneMargin).
local Throw = require("../Config/Throw")

local ThrowSlots = {}

function ThrowSlots.Lateral(plotIndex: any, currentLateral: number, halfWidth: number): number
	local limit = math.max(0, halfWidth - Throw.Start.LaneMargin)
	local offsets = Throw.Start.SlotOffsets
	local slot = if type(plotIndex) == "number" then offsets[plotIndex] else nil
	return math.clamp(if slot then slot else currentLateral, -limit, limit)
end

return ThrowSlots
