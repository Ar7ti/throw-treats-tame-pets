--!strict
-- First-time tutorial: Config/Tutorial is sound, Logic/Tutorial advances only on what the server
-- sees, pays each reward once, the pointer never covers its button, and the 4 -> 5 migration hides the tutorial from
-- everyone who already played.
local T = require("./T")
local Config = require("../src/shared/Config/Tutorial")
local Pets = require("../src/shared/Config/Pets")
local Treats = require("../src/shared/Config/Treats")
local Tutorial = require("../src/shared/Logic/Tutorial")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Migrations = require("../src/shared/Features/Services/DataService/Migrations")

local function facts(over: { [string]: any }?): Tutorial.Facts
	local f: any = {
		PetsFound = 0,
		Placed = 0,
		IncomeRate = 0,
		StepSeconds = 0,
		Reps = 0,
		Treats = 1,
		Acked = false,
	}
	for k, v in over or {} do
		f[k] = v
	end
	return f
end

T.test("Tutorial config: steps are known kinds, short texts, unique ids, a zone-1 gift pet with a model", function()
	local kinds = { Throw = true, Place = true, Earn = true, Train = true, Buy = true, Ack = true }
	local worlds = { ThrowLine = true, Plot = true, Station = true, FoodStall = true }
	local seen = {}
	T.ok(#Config.Steps >= 5, "a real loop")
	for index, step in Config.Steps do
		T.ok(kinds[step.Kind], `step {index}: known kind`)
		T.ok(type(step.Id) == "string" and not seen[step.Id], `step {index}: unique id`)
		seen[step.Id] = true
		local words = select(2, string.gsub(step.Text, "%S+", ""))
		T.ok(words >= 2 and words <= 5, `step {step.Id}: 2-5 words ({words})`)
		T.ok(type(step.Cash) == "number" and step.Cash >= 0, `step {step.Id}: cash`)
		T.ok(step.World == nil or worlds[step.World], `step {step.Id}: known world target`)
		T.ok(step.World ~= nil or step.Gui ~= nil, `step {step.Id}: points at something`)
	end
	T.eq(Config.Steps[1].Kind, "Throw", "the first step is the throw")
	local pet = Pets.ById[Config.FirstPet]
	T.ok(pet ~= nil, "the gift pet exists")
	T.eq(pet.Zone, 1, "the gift pet is a zone-1 pet (a first throw lands there)")
	T.ok(pet.Model ~= nil, "the gift pet has a real model")
	T.ok(Config.Complete.Cash > 0, "a complete reward")
end)

T.test("Tutorial: Read sanitizes junk and clamps the step", function()
	local s = Tutorial.Read(nil)
	T.ok(s.Step == 1 and not s.Done and s.Mark == 0 and s.Paid == 0, "defaults")
	s = Tutorial.Read({ Step = 99, Done = "yes", Mark = -5, Paid = 0 / 0 })
	T.eq(s.Step, Tutorial.Count + 1, "clamped")
	T.ok(not s.Done and s.Mark == 0 and s.Paid == 0, "junk -> defaults")
	T.ok(Tutorial.Current(s) == nil, "past the end = over")
	T.ok(Tutorial.Current(Tutorial.Read({ Step = 2, Done = true })) == nil, "done = over")
end)

T.test("Tutorial: each kind completes only on its server fact", function()
	local state = Tutorial.Read({ Step = 1, Mark = 3 })
	local function done(id: string, f: Tutorial.Facts): boolean
		return Tutorial.Complete(Config.Steps[Tutorial.Index(id) :: number], state, f)
	end
	T.ok(not done("Throw", facts({ PetsFound = 3 })), "throw: no new pet yet")
	T.ok(done("Throw", facts({ PetsFound = 4 })), "throw: a pet landed")
	T.ok(not done("Place", facts()), "place: nothing on the plot")
	T.ok(done("Place", facts({ Placed = 1 })), "place: on the plot")
	local earn = Config.Steps[Tutorial.Index("Earn") :: number]
	T.ok(not done("Earn", facts({ IncomeRate = 0, StepSeconds = 99 })), "earn: no income")
	T.ok(not done("Earn", facts({ IncomeRate = 5, StepSeconds = earn.Seconds - 0.1 })), "earn: too soon")
	T.ok(done("Earn", facts({ IncomeRate = 5, StepSeconds = earn.Seconds })), "earn: paid a while")
	local train = Config.Steps[Tutorial.Index("Train") :: number]
	T.ok(not done("Train", facts({ Reps = train.Reps - 1 })), "train: not enough reps")
	T.ok(done("Train", facts({ Reps = train.Reps })), "train: reps done")
	T.ok(not done("Buy", facts({ Treats = 1 })), "buy: only the free treat")
	T.ok(done("Buy", facts({ Treats = 2 })), "buy: a second treat")
	local ack = Config.Steps[Tutorial.Index("Index") :: number]
	T.ok(not done("Index", facts()), "ack: not yet")
	T.ok(done("Index", facts({ Acked = true })), "ack: the client opened it")
	T.ok(done("Index", facts({ StepSeconds = ack.AutoSeconds })), "ack: never stuck")
end)

T.test("Tutorial: walking the whole loop pays every step once and the complete reward once", function()
	local state = Tutorial.Read(nil)
	local total, complete, steps = 0, 0, 0
	local cash = 0
	while true do
		local advance = Tutorial.Advance(state, facts({ PetsFound = steps }), cash, Treats.List[2].Price)
		if not advance then
			break
		end
		steps += 1
		total += advance.Cash
		complete += advance.CompleteCash
		cash += advance.Cash + advance.CompleteCash
		state = advance.State
		T.ok(advance.Finished == (steps == Tutorial.Count), "finished only on the last step")
	end
	T.eq(steps, Tutorial.Count, "every step once")
	T.ok(state.Done, "done at the end")
	T.eq(complete, Config.Complete.Cash, "complete reward once")
	local fixed = 0
	for _, step in Config.Steps do
		fixed += step.Cash
	end
	T.ok(total >= fixed, "every step paid at least its cash")
	-- a debug replay from step 1 with Paid kept pays nothing again
	local replay = Tutorial.Read({ Step = 1, Paid = state.Paid })
	local again = Tutorial.Advance(replay, facts(), 0, nil) :: Tutorial.Advance
	T.eq(again.Cash, 0, "a replayed step pays nothing")
	T.eq(Tutorial.Advance(state, facts(), 0, nil), nil, "nothing after the end")
end)

T.test("Tutorial: the Train step tops up the cash for the next treat; the next Throw step marks PetsFound", function()
	local train = Config.Steps[Tutorial.Index("Train") :: number]
	T.ok(train.TopUpNextTreat, "the train step tops up")
	local price = Treats.List[2].Price
	T.eq(Tutorial.Reward(train, 0, price), math.max(train.Cash, price), "covers the next treat")
	T.eq(Tutorial.Reward(train, price * 10, price), train.Cash, "already rich: just its cash")
	T.eq(Tutorial.Reward(train, 0, nil), train.Cash, "every treat owned: just its cash")
	local beforeThrow2 = Tutorial.Index("Throw2") :: number - 1
	local advance = Tutorial.Advance(Tutorial.Read({ Step = beforeThrow2 }), facts({ PetsFound = 7 }), 0, nil)
	T.eq((advance :: Tutorial.Advance).State.Mark, 7, "the second throw counts from now")
end)

T.test("Tutorial: no arrows; world steps get a scrolling beam, HUD steps a glow rim outside the button", function()
	local world = Config.World
	T.ok(Config.Pointer == nil, "no screen arrow config")
	T.ok(world.ArrowHeight == nil and world.ArrowPixels == nil, "no world arrow config")
	T.ok(world.TextureSpeed > 0 and world.Dashes.Speed > 0, "texture or dashes move from the player toward the target")
	T.ok(world.FallbackTexture == nil, "no faint built-in texture: animated dashes until a texture is uploaded")
	T.ok(world.Width >= 1 and world.Width <= 4, "a sensible beam width")
	T.ok(world.StartHeight < 0 and world.EndHeight > 0, "the beam runs low: near the feet to just above the target")
	local target = { X = 100, Y = 200, W = 60, H = 44 }
	for _, grow in { 0, Config.Glow.Grow, Config.Glow.Grow * 2 } do
		local rect = Tutorial.GlowRect(target, grow)
		T.ok(rect.X <= target.X and rect.Y <= target.Y, "the rim starts outside the button")
		T.ok(rect.X + rect.W >= target.X + target.W and rect.Y + rect.H >= target.Y + target.H, "and ends outside it")
	end
	T.eq(Tutorial.GlowRect(target, -5).W, target.W, "never inside the button")
end)

T.test("Tutorial: the card slot is at the top centre, clear of the HUD, under the top bar", function()
	local screens = { { 667, 330 }, { 724, 354 }, { 844, 390 }, { 1024, 768 }, { 1920, 1080 }, { 1280, 720 } }
	for _, screen in screens do
		for _, touch in { true, false } do
			local w, h = screen[1], screen[2]
			local slots = HudLayout.Compute(w, h, HudLayout.Scale(w, h, touch), touch)
			local card = slots.Tutorial
			T.ok(card.X >= 0 and card.X + card.W <= w, `{w}x{h}: on screen`)
			T.ok(card.Y >= (58 + 44) / 2, `{w}x{h}: under the top-bar icons`)
			T.ok(card.H >= HudLayout.MinTouch, `{w}x{h}: SKIP is a 44 px target`)
			for name, rect in { Menu = slots.Menu, Pets = slots.Pets, Stats = slots.Stats, Hotbar = slots.Hotbar } do
				T.ok(not HudLayout.Overlaps(card, rect), `{w}x{h} touch={touch}: the card clears {name}`)
			end
		end
	end
end)

T.test("Migrations 4 -> 5: anyone who already played skips the tutorial; an untouched save gets it", function()
	T.eq(Template.Template.Version, Migrations.Latest, "template = latest")
	local fresh = Template.New()
	Migrations.Run(fresh)
	T.ok(fresh.Tutorial.Done == false and fresh.Tutorial.Step == 1, "a brand-new profile gets the tutorial")

	local played = {
		{ Stats = { Throws = 1 } },
		{ Stats = { PetsFound = 2 } },
		{ Stats = { CashEarned = 10 } },
		{ Pets = { ["1"] = { Uid = "1", Id = "SnowMouse", Mutation = "None" } } },
		{ Cash = 5 },
		{ Power = 3 },
		{ OwnedTreats = { Carrot = true, Apple = true } },
	}
	for i, over in played do
		local save: any = Template.New()
		save.Version = 4
		for k, v in over do
			save[k] = v
		end
		local applied = Migrations.Run(save)
		T.eq(applied[#applied], 5, `save {i}: the step ran`)
		T.ok(save.Tutorial.Done == true, `save {i}: a veteran never sees the tutorial`)
		T.eq(save.Version, 5, `save {i}: stamped`)
	end

	local untouched: any = Template.New()
	untouched.Version = 4
	Migrations.Run(untouched)
	T.ok(untouched.Tutorial.Done == false, "a v4 save that never played gets the tutorial")

	local noKey: any = { Version = 4, Stats = { Throws = 9 } }
	Migrations.Run(noKey)
	T.ok(type(noKey.Tutorial) == "table" and noKey.Tutorial.Done == true, "a save without the key is safe")

	local done: any = Template.New()
	done.Tutorial.Step = 3
	Migrations.Run(done)
	T.eq(done.Tutorial.Step, 3, "a v5 save is left alone")
end)

T.test(
	"Tutorial.Dashes: <= 20 keypoints from the player (0) to the target (1), dashes run toward the target",
	function()
		local d = Config.World.Dashes
		for _, length in { 0, 5, 40, 400 } do
			local points = Tutorial.Dashes(length, 0.3, d)
			T.ok(#points >= 2 and #points <= 20, `{length} studs: keypoint count {#points}`)
			T.eq(points[1][1], 0, "starts at the player")
			T.eq(points[#points][1], 1, "ends at the target")
			for i, p in points do
				T.ok(
					p[2] >= math.min(d.Bright, d.Dim) - 1e-9 and p[2] <= math.max(d.Bright, d.Dim) + 1e-9,
					"transparency in range"
				)
				T.ok(i == 1 or p[1] > points[i - 1][1], "times increase")
			end
		end
		-- the brightest keypoint (lowest transparency) of a one-dash beam moves toward the target as time passes
		local one = { Studs = 1000, Min = 1, Max = 1, Keypoints = 20, Speed = 1, Bright = 0, Dim = 1 }
		local function brightest(seconds: number): number
			local best, at = math.huge, 0
			for _, p in Tutorial.Dashes(10, seconds, one) do
				if p[2] < best then
					best, at = p[2], p[1]
				end
			end
			return at
		end
		T.ok(brightest(0.3) > brightest(0.1), "the dash moves from the player toward the target")
		T.ok(
			Config.World.Width >= 2 and Config.World.Under.Width > Config.World.Width,
			"wide, with a wider dark under-beam"
		)
	end
)
