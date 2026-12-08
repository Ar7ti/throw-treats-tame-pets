--!strict
-- UTC day index from a unix time (daily rewards, daily resets). Pure: pass os.time().

local Day = {}

function Day.Index(unixTime: number): number
	return math.floor(unixTime / 86400)
end

-- Daily streak after a claim today: next day = +1, same day = unchanged (already claimed), gap = back to 1.
-- Returns the new streak and whether the claim is allowed.
function Day.NextStreak(lastClaimDay: number, streak: number, today: number): (number, boolean)
	if lastClaimDay == today then
		return streak, false
	end
	if lastClaimDay == today - 1 then
		return streak + 1, true
	end
	return 1, true
end

return Day
