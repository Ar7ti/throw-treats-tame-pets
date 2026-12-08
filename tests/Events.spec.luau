--!strict
-- Weather events (#98) + workstream D (2026-11-25): the event / calm rotation, event mutations, the widget texts.
local T = require("./T")
local Config = require("../src/shared/Config/Events")
local Mutations = require("../src/shared/Config/Mutations")
local EventRotation = require("../src/shared/Logic/EventRotation")
local Mutation = require("../src/shared/Logic/Mutation")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local Packs = require("../src/shared/Logic/Packs")
local Ui = require("../src/shared/Source/Game/AssetsIds/Ui")

local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

T.test("Weather: defined timed modifiers, image icons and a separate Server Luck product", function()
	T.eq(#Config.Order, 6)
	for _, id in Config.Order do
		local event = Config.ById[id]
		T.ok(event, "event " .. id)
		T.eq(event.Icon, "Event" .. id) -- an AssetsIds/Ui image key, never an emoji or "?"
		local image = (Ui :: any)[event.Icon]
		T.ok(type(image) == "string" and string.sub(image, 1, 13) == "rbxassetid://", id .. " has an Ui image id")
		T.eq(string.find(event.Name, "?", 1, true), nil)
	end
	local visual = Config.Visual
	T.ok(visual.SnowRate >= 9 * 95, "blizzard snow is unmistakably denser than before (95/s)")
	local alive = visual.SnowRate * visual.SnowLifetime.Max + visual.Near.Rate * visual.Near.Lifetime.Max
	T.ok(alive <= 1600, "blizzard particles stay bounded: " .. alive)
	T.ok(visual.Calm.Rate * visual.Calm.Lifetime.Max <= 400, "calm snow bounded")
	T.ok(
		visual.Wind.Rate * visual.Wind.Lifetime.Max + visual.Calm.Rate * visual.Calm.Lifetime.Max <= 700,
		"wind bounded"
	)
	T.ok(visual.Calm.Rate < visual.SnowRate / 5, "Snowfall is calm next to the Blizzard")
	-- the Blizzard never hurts visibility: only a light, capped haze; no whiteout values exist.
	local haze = visual.BlizzardHaze
	T.ok(haze.DensityAdd > 0 and haze.DensityAdd <= 0.1, "blizzard haze is light: +" .. haze.DensityAdd)
	T.ok(haze.MaxDensity <= 0.4, "blizzard haze density capped at 0.4")
	T.ok(haze.HazeAdd <= 1 and haze.MaxHaze <= 2, "blizzard haze stays thin")
	for _, key in { "BlizzardFog", "BlizzardAtmosphere", "BlizzardTint", "BlizzardEdge" } do
		T.ok((visual :: any)[key] == nil, "no whiteout setting: " .. key)
	end
	-- 2026-11-25: every event bonus halved (Blizzard 1.25 -> 1.125, Aurora 2 -> 1.5, Golden Hour 3 -> 2, gifts 8 -> 4 s)
	T.eq(Config.ById.Blizzard.Distance, 1.125)
	T.eq(Config.ById.AuroraNight.Mutation, 1.5)
	T.eq(Config.ById.GoldenHour.Snowflake, 2)
	T.eq(Config.Gift.IncomeSeconds, 4)
	T.eq(Config.Gift.MinCash, 15)
	local normal = Mutation.Odds(1, false)
	local aurora = Mutation.Odds(Config.ById.AuroraNight.Mutation, false)
	T.near(aurora[1].Weight, normal[1].Weight * 1.5, 1e-9, "aurora x1.5 normal mutation weight")
	local base = ThrowMath.SnowflakeAppearChance()
	T.near(ThrowMath.SnowflakeAppearChance(Config.ById.GoldenHour.Snowflake), base * 2, 1e-9, "2x per throw")
	T.eq(Packs.Kind(Config.ServerLuck.Steps[1].ProductKey), "ServerLuck")
end)

T.test("EventRotation: a 30 min event, then a 60 min calm, repeating on the server clock", function()
	T.eq(Config.EventSeconds, 1800)
	T.eq(Config.CalmSeconds, 3600)
	local period = Config.EventSeconds + Config.CalmSeconds
	local cycle = #Config.Rotation
	for i, id in Config.Rotation do
		T.ok(Config.ById[id], "rotation id " .. id)
		T.ok(id ~= Config.Rotation[i % cycle + 1], "never the same event twice in a row: " .. id)
	end
	local counts: { [string]: number } = {}
	for _, id in Config.Rotation do
		counts[id] = (counts[id] or 0) + 1
	end
	for _, id in { "Snowfall", "Blizzard", "Wind", "AuroraNight" } do
		T.eq(counts[id], 2, id .. " twice per cycle")
	end
	for _, id in { "GiftSnowfall", "GoldenHour" } do
		T.eq(counts[id], 1, id .. " a rare special, once per cycle")
	end
	T.ok((24 * 3600) % (cycle * period) ~= 0, "the cycle drifts over the day")

	-- T = 0: the first event runs for 30 min
	local first = EventRotation.At(0)
	T.eq(first.Id, Config.Rotation[1])
	T.eq(first.StartsAt, 0)
	T.eq(first.EndsAt, 1800)
	T.eq(first.NextId, Config.Rotation[2])
	T.eq(first.NextStartsAt, 5400)
	T.eq(EventRotation.At(1799.99).Id, Config.Rotation[1], "still the event just before its end")
	-- T = 1800 .. 5400: calm, counting down to the next event
	for _, t in { 1800, 3000, 5399.99 } do
		local calm = EventRotation.At(t)
		T.eq(calm.Id, "", "calm at " .. t)
		T.eq(calm.StartsAt, 1800, "calm starts when the event ends")
		T.eq(calm.EndsAt, 5400, "calm ends when the next event starts")
		T.eq(calm.NextId, Config.Rotation[2], "next event during the calm")
		T.eq(calm.NextStartsAt, 5400)
	end
	T.eq(EventRotation.Left(3000, EventRotation.At(3000).NextStartsAt), 2400, "next event in 40:00")
	T.eq(EventRotation.Clock(EventRotation.Left(3000, 5400)), "40:00")
	-- T = 5400: the second event, exactly at the boundary
	local second = EventRotation.At(5400)
	T.eq(second.Id, Config.Rotation[2])
	T.eq(second.StartsAt, 5400)
	T.eq(second.EndsAt, 7200)
	T.eq(EventRotation.At(cycle * period + 5).Id, Config.Rotation[1], "wraps after a cycle")
	T.eq(EventRotation.At((cycle - 1) * period + 2000).NextId, Config.Rotation[1], "next wraps too")
	-- the share of time with an event is 1/3
	local active = 0
	for minute = 0, cycle * period / 60 - 1 do
		active += if EventRotation.At(minute * 60 + 30).Id ~= "" then 1 else 0
	end
	T.eq(active, cycle * 30, "30 event minutes per 90")
	-- Upcoming: the running event, else the next one
	T.eq(table.pack(EventRotation.Upcoming(100))[1], Config.Rotation[1])
	T.eq(table.pack(EventRotation.Upcoming(100))[2], 0)
	T.eq(table.pack(EventRotation.Upcoming(2000))[1], Config.Rotation[2])
	T.eq(table.pack(EventRotation.Upcoming(2000))[2], 5400)
	-- a custom schedule
	local custom = EventRotation.At(25, { Rotation = { "Wind", "Blizzard" }, EventSeconds = 10, CalmSeconds = 20 })
	T.eq(custom.Id, "", "custom calm")
	T.eq(custom.NextId, "Blizzard")
	T.eq(custom.NextStartsAt, 30)
	-- a real date: 2026-11-26 21:00 Europe/Tallinn = 19:00 UTC
	local t = 1795719600
	local slot = EventRotation.At(t + 600)
	T.eq(EventRotation.At(t + 600).Id, slot.Id, "deterministic")
	T.ok(slot.EndsAt - slot.StartsAt == 1800 or slot.EndsAt - slot.StartsAt == 3600, "event or calm phase")
	-- time left: whole seconds, rounded up, never negative
	T.eq(EventRotation.Left(100, 1800), 1700)
	T.eq(EventRotation.Left(100.2, 1800), 1700)
	T.eq(EventRotation.Left(1799.5, 1800), 1)
	T.eq(EventRotation.Left(1900, 1800), 0)
	T.eq(EventRotation.Clock(3600), "60:00")
	T.eq(EventRotation.Clock(1800), "30:00")
	T.eq(EventRotation.Clock(75), "1:15")
	T.eq(EventRotation.Clock(9), "0:09")
	T.eq(EventRotation.Clock(0), "0:00")
end)

T.test("Event mutations: known ids with a look, outside the normal and egg tables", function()
	T.eq(#Mutations.List, 6, "normal / snowflake / egg table unchanged")
	for _, special in Config.Mutations do
		T.ok(Config.ById[special.Event], special.Id .. " event")
		T.eq(Config.ById[special.Event].EventMutation, special.Id, special.Id .. " is that event's mutation")
		local mutation = Mutations.ById[special.Id]
		T.ok(mutation, special.Id .. " in Mutations.ById (saved pets load)")
		T.eq(mutation.IncomeMultiplier, special.IncomeMultiplier)
		T.ok(special.IncomeMultiplier > Mutations.ById.Golden.IncomeMultiplier, special.Id .. " pays more than Golden")
		T.ok(special.Chance > 0 and special.Chance <= 0.01, special.Id .. " small chance")
		T.ok(mutation.Label ~= "" and mutation.Color ~= nil, special.Id .. " card tag")
		T.ok(Mutations.Visuals.TintStrength[special.Id], special.Id .. " has a tint")
		for _, normal in Mutations.List do
			T.ok(normal.Id ~= special.Id, special.Id .. " does not reuse a normal id")
		end
	end
	for _, id in { "Snowfall", "Blizzard", "Wind", "AuroraNight" } do
		T.ok(Mutation.EventMutation(id), id .. " has an event mutation")
	end
	T.eq(Mutation.EventMutation("GiftSnowfall"), nil)
	T.eq(Mutation.EventMutation(nil), nil)
	-- 2026-11-25 odds (were 4 / 3 / 4 / 2 %); multipliers unchanged
	T.eq(Config.MutationById.Icy.Chance, 0.01)
	T.eq(Config.MutationById.Breezy.Chance, 0.01)
	T.eq(Config.MutationById.Stormy.Chance, 0.007)
	T.eq(Config.MutationById.Borealis.Chance, 0.003)
	T.eq(Config.MutationById.Icy.IncomeMultiplier, 2)
	T.eq(Config.MutationById.Breezy.IncomeMultiplier, 2.5)
	T.eq(Config.MutationById.Stormy.IncomeMultiplier, 3)
	T.eq(Config.MutationById.Borealis.IncomeMultiplier, 4)
	-- the calm publishes event id "": no event mutation in the odds
	for _, entry in Mutation.Odds(1, false, "") do
		for _, special in Config.Mutations do
			T.ok(entry.Value ~= special.Id, special.Id .. " not in the calm odds")
		end
	end
end)

T.test("Event mutations: the server roll gives the Config chance, only during its own event", function()
	local n = 40000
	for _, special in Config.Mutations do
		local luck = Config.ById[special.Event].Mutation or 1
		-- Odds: the event entry is exactly its chance, every other mutation keeps its weight, the total stays 1
		local plain = Mutation.Odds(luck, false)
		local withEvent = Mutation.Odds(luck, false, special.Event)
		local total = 0
		for _, entry in withEvent do
			total += entry.Weight
			if entry.Value == special.Id then
				T.near(entry.Weight, special.Chance, 1e-12, special.Id .. " weight")
			end
		end
		T.near(total, 1, 1e-9, special.Id .. " sum")
		for i = 1, #plain - 1 do
			T.eq(withEvent[i].Value, plain[i].Value)
			T.near(withEvent[i].Weight, plain[i].Weight, 1e-12, plain[i].Value .. " untouched")
		end
		-- seeded sample
		local rng = seeded(7)
		local hits = 0
		for _ = 1, n do
			if Mutation.Roll(rng, luck, false, special.Event) == special.Id then
				hits += 1
			end
		end
		T.near(hits / n, special.Chance, 0.002, special.Id .. " rate " .. hits / n)
		-- never outside its event
		for _, other in Config.Order do
			if other ~= special.Event then
				for _, entry in Mutation.Odds(1, false, other) do
					T.ok(entry.Value ~= special.Id or entry.Weight == 0, special.Id .. " not during " .. other)
				end
			end
		end
		local idle = seeded(11)
		for _ = 1, 2000 do
			T.ok(Mutation.Roll(idle, 1, false) ~= special.Id, special.Id .. " never without an event")
		end
		-- a golden snowflake throw always keeps its snowflake mutation
		local flake = seeded(13)
		for _ = 1, 2000 do
			T.ok(Mutation.Roll(flake, 1, true, special.Event) ~= special.Id, special.Id .. " not on a snowflake throw")
		end
	end
end)

T.test("Widget texts: description from the Config numbers, honest percent and multiplier", function()
	T.eq(EventRotation.Percent(0.04), "4%")
	T.eq(EventRotation.Percent(0.025), "2.5%")
	T.eq(EventRotation.Times(2.5), "x2.5")
	T.eq(EventRotation.Times(3), "x3")
	for _, special in Config.Mutations do
		local text = EventRotation.Describe(special.Event)
		T.ok(string.find(text, Config.ById[special.Event].Effect, 1, true), special.Event .. " effect")
		T.ok(string.find(text, EventRotation.Percent(special.Chance), 1, true), special.Event .. " chance shown")
		T.ok(string.find(text, special.Name, 1, true), special.Event .. " mutation named")
		T.ok(string.find(text, EventRotation.Times(special.IncomeMultiplier), 1, true), special.Event .. " multiplier")
	end
	T.ok(string.find(EventRotation.Describe("Snowfall"), "for an Icy pet", 1, true), "an before a vowel")
	T.ok(string.find(EventRotation.Describe("Blizzard"), "for a Stormy pet", 1, true), "a before a consonant")
	T.eq(EventRotation.Percent(0.007), "0.7%")
	T.eq(EventRotation.Percent(0.003), "0.3%")
	T.ok(string.find(Config.ById.Blizzard.Effect, "12.5%", 1, true), "Blizzard text = Distance 1.125")
	T.ok(string.find(Config.ById.AuroraNight.Effect, "1.5x", 1, true), "Aurora text = Mutation 1.5")
	T.ok(string.find(Config.ById.GoldenHour.Effect, "2x", 1, true), "Golden Hour text = Snowflake 2")
	-- the widget: during an event its name + time left; in the calm "Next event in" + the countdown + the next event
	local title, time, info, pill = EventRotation.Widget({ Id = "Wind", Left = 95, NextId = "Blizzard" })
	T.eq(title, "Wind")
	T.eq(time, "1:35")
	T.eq(pill, "1:35", "WS5: the pill shows only the time left")
	T.eq(string.sub(info, 1, 6), "Wind: ", "the name leads the description (not on the pill)")
	T.ok(string.find(info, Config.ById.Wind.Effect, 1, true), "event description")
	T.ok(string.find(info, "60 min calm, next: Blizzard", 1, true), "then calm: " .. info)
	title, time, info, pill = EventRotation.Widget({ Id = "", Left = 2400, NextId = "Blizzard" })
	T.eq(title, "Next event in")
	T.eq(time, "40:00")
	T.eq(pill, "next in 40:00", "WS5: the calm pill")
	T.ok(string.find(info, "Next: Blizzard in 40:00", 1, true), "calm names the next event: " .. info)
	T.ok(string.find(info, "12.5%", 1, true) and string.find(info, "Stormy", 1, true), "describes the next event")
	T.ok(string.find(info, "0.7%", 1, true), "with its mutation chance")
	T.eq(EventRotation.Describe("GoldenHour"), Config.ById.GoldenHour.Effect, "no mutation line for a special")
	T.eq(EventRotation.Describe("Nope"), "")
end)
