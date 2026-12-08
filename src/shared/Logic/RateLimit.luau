--!strict
-- Fixed-window rate limiter with an injected clock (pure, testable): Allow(now) -> true while under the cap.
-- Net.Allow keeps one per player per remote.

local RateLimit = {}
RateLimit.__index = RateLimit

export type RateLimit = typeof(setmetatable(
	{} :: { max: number, window: number, start: number, count: number },
	RateLimit
))

function RateLimit.new(maxPerWindow: number, windowSeconds: number): RateLimit
	return setmetatable({ max = maxPerWindow, window = windowSeconds, start = -math.huge, count = 0 }, RateLimit)
end

function RateLimit.Allow(self: RateLimit, now: number): boolean
	if now - self.start >= self.window then
		self.start = now
		self.count = 0
	end
	if self.count >= self.max then
		return false
	end
	self.count += 1
	return true
end

return RateLimit
