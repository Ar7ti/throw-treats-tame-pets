--!strict
-- Pure rules of "tap outside a window closes it" (Config/TapOutside, Controllers/TapOutsideClose).
-- TapOutside.IsTap(seconds, movedPx) -> a short, still press (not a camera drag)?
-- TapOutside.ShouldClose(openAtDown, openNow, hitsUi, gameProcessed)
-- -> close the window: the same window was open when the press began (the tap that OPENED a window never
-- closes it), the press did not land on any of our drawn UI, and Roblox did not take it (buttons,
-- thumbstick, prompts), and the window is not in Config Keep.
local Config = require("../Config/TapOutside")

local TapOutside = {}

function TapOutside.IsTap(seconds: number, movedPx: number): boolean
	return seconds >= 0 and seconds <= Config.MaxSeconds and movedPx <= Config.MaxMovePx
end

function TapOutside.ShouldClose(openAtDown: string?, openNow: string?, hitsUi: boolean, gameProcessed: boolean): boolean
	if not Config.Enabled or openNow == nil or openAtDown ~= openNow or hitsUi or gameProcessed then
		return false
	end
	return table.find(Config.Keep, openNow) == nil
end

return TapOutside
