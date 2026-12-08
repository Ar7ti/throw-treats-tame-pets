--!strict
-- Weather event rotation (workstream D, 2026-11-25; an event, then a calm): pure schedule
-- maths on the server clock (Unix seconds), so every server, and every client reading the published attributes,
-- agrees on the event (or calm) and its time left. Period n = floor(t / (EventSeconds + CalmSeconds)) plays
-- Rotation[n % #Rotation + 1] for EventSeconds, then a calm until the next period (Config/Events). Plus the widget's
-- texts, built from the Config numbers so the description can never disagree with the server's roll.
local Events = require("../Config/Events")

local EventRotation = {}

export type Slot = {
	Id: string, -- the running event, "" during the calm
	Index: number, -- period number since the epoch
	StartsAt: number, -- this phase (event or calm)
	EndsAt: number,
	NextId: string, -- the event of the next period
	NextStartsAt: number, -- when it starts
}

export type Schedule = { Rotation: { string }?, EventSeconds: number?, CalmSeconds: number? }

function EventRotation.At(t: number, schedule: Schedule?): Slot
	local list = schedule and schedule.Rotation or Events.Rotation
	local eventLength = schedule and schedule.EventSeconds or Events.EventSeconds
	local calmLength = schedule and schedule.CalmSeconds or Events.CalmSeconds
	local period = eventLength + calmLength
	local index = math.floor(t / period)
	local count = #list
	local start = index * period
	local nextStart = start + period
	local running = t < start + eventLength
	return {
		Id = if running then list[index % count + 1] else "",
		Index = index,
		StartsAt = if running then start else start + eventLength,
		EndsAt = if running then start + eventLength else nextStart,
		NextId = list[(index + 1) % count + 1],
		NextStartsAt = nextStart,
	}
end

-- The event running at `t`, else the next one to start: its id and start (<= t when it is already running).
function EventRotation.Upcoming(t: number, schedule: Schedule?): (string, number)
	local slot = EventRotation.At(t, schedule)
	if slot.Id ~= "" then
		return slot.Id, slot.StartsAt
	end
	return slot.NextId, slot.NextStartsAt
end

-- Whole seconds left until `endsAt` (never negative), rounded up so the widget never shows 0:00 while it runs.
function EventRotation.Left(now: number, endsAt: number): number
	return math.max(0, math.ceil(endsAt - now - 1e-9))
end

-- "mm:ss" (minutes keep counting past 59: a debug event may be longer than an hour).
function EventRotation.Clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- "4%", "2.5%", "0.25%": a chance as the widget prints it.
function EventRotation.Percent(chance: number): string
	local percent = math.floor(chance * 10000 + 0.5) / 100
	if percent == math.floor(percent) then
		return string.format("%d%%", percent)
	end
	return (string.gsub(string.format("%.2f", percent), "0$", "")) .. "%"
end

-- "x2.5": an income multiplier as the widget prints it.
function EventRotation.Times(multiplier: number): string
	if multiplier == math.floor(multiplier) then
		return string.format("x%d", multiplier)
	end
	return "x" .. (string.gsub(string.format("%.2f", multiplier), "0+$", ""))
end

-- The description shown on hover / tap: the event's effect + its mutation and chance, from Config.
function EventRotation.Describe(eventId: string): string
	local event = Events.ById[eventId]
	if not event then
		return ""
	end
	local text = event.Effect
	local mutation = if event.EventMutation then Events.MutationById[event.EventMutation] else nil
	if mutation then
		local article = if string.find(mutation.Name, "^[AEIOUaeiou]") then "an" else "a"
		text ..= ` {EventRotation.Percent(mutation.Chance)} chance per throw for {article} {mutation.Name} pet ({EventRotation.Times(
			mutation.IncomeMultiplier
		)} cash).`
	end
	return text
end

-- The widget's texts. `shown.Id` = the running event ("" = calm); `shown.Left` = seconds left of the event, or until
-- the next event during the calm. Returns the title (event name / "Next event in"), the clock, the description (the
-- name comes first: since the pill shows no name) and the pill's one line (event: the clock; calm: "next in" +
-- the clock).
function EventRotation.Widget(shown: { Id: string, Left: number, NextId: string }): (string, string, string, string)
	local nextEvent = Events.ById[shown.NextId]
	local calmMinutes = Events.CalmSeconds // 60
	local clock = EventRotation.Clock(shown.Left)
	if shown.Id == "" then
		local info = if nextEvent
			then `Next: {nextEvent.Name} in {clock}. {EventRotation.Describe(shown.NextId)}`
			else ""
		return "Next event in", clock, info, `{Events.Widget.CalmPrefix} {clock}`
	end
	local event = Events.ById[shown.Id]
	local title = if event then event.Name else shown.Id
	local info = `{title}: {EventRotation.Describe(shown.Id)}`
	if nextEvent then
		info ..= `\nThen {calmMinutes} min calm, next: {nextEvent.Name}`
	end
	return title, clock, info, clock
end

return EventRotation
