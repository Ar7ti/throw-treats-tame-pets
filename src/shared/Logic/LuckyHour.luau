--!strict
-- Daily Lucky Hour schedule (Config/Events.LuckyHour), pure: every server and every client computes the same hour
-- from the server clock (Unix seconds).
-- LuckyHour.Window(day) start, end of UTC day `day`'s lucky hour
-- LuckyHour.At(now) { Active, StartsAt, EndsAt }: the running hour, else the next one
-- LuckyHour.Multiplier(now) Config Multiplier while it runs, else 1
-- LuckyHour.Clock(seconds) "1:05:09" from an hour up, else "4:09" (the tray tile's time line)
local Events = require("../Config/Events")

local LuckyHour = {}

export type Slot = { Active: boolean, StartsAt: number, EndsAt: number }

local DAY = 86400

function LuckyHour.Window(day: number): (number, number)
	local config = Events.LuckyHour
	local hour = config.Hours[day % #config.Hours + 1]
	local startsAt = day * DAY + hour * 3600
	return startsAt, startsAt + config.Seconds
end

function LuckyHour.At(now: number): Slot
	local today = math.floor(now / DAY)
	-- yesterday's hour may still run past midnight; then today's, then tomorrow's
	for day = today - 1, today + 1 do
		local startsAt, endsAt = LuckyHour.Window(day)
		if now < endsAt then
			return { Active = now >= startsAt, StartsAt = startsAt, EndsAt = endsAt }
		end
	end
	local startsAt, endsAt = LuckyHour.Window(today + 2)
	return { Active = false, StartsAt = startsAt, EndsAt = endsAt }
end

function LuckyHour.Multiplier(now: number): number
	return if LuckyHour.At(now).Active then Events.LuckyHour.Multiplier else 1
end

function LuckyHour.Clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds - 1e-9))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

return LuckyHour
