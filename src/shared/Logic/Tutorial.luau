--!strict
-- First-time tutorial rules (Config/Tutorial), pure: the server service (Services/Tutorial/Tutorial) applies them,
-- DataService/Migrations uses Veteran, the glow uses GlowRect. Tested in tests/Tutorial.spec.luau.
--
-- Saved state (data.Tutorial, additive): Step = index of the current step (1..#Steps), Done = finished or skipped,
-- Mark = the counter a "Throw" step compares against (Stats.PetsFound when the step began), Paid = the highest step
-- whose reward was paid (a reward is paid once per profile even if a step is replayed by a debug reset).
local Config = require("../Config/Tutorial")

local Tutorial = {}

export type State = { Step: number, Done: boolean, Mark: number, Paid: number }
-- What the server sees right now (Services/Tutorial builds it from saved data, attributes and its session clock).
export type Facts = {
	PetsFound: number, -- saved Stats.PetsFound
	Placed: number, -- pets on the own plot (saved Plot entries)
	IncomeRate: number, -- player attribute IncomeRate ($/s)
	StepSeconds: number, -- seconds since this step began in this session
	Reps: number, -- player attribute TrainReps (reps of the running training)
	Treats: number, -- owned treats
	Acked: boolean, -- the client acknowledged this step (Kind "Ack")
}
export type Advance = {
	State: State,
	StepId: string, -- the step that was done
	Cash: number, -- the step's reward (0 when it was already paid)
	Finished: boolean, -- that was the last step
	CompleteCash: number, -- the tutorial-complete reward (0 unless Finished and not paid before)
}

Tutorial.Count = #Config.Steps

local function int(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return math.floor(value)
end

-- A sanitized copy of the saved table (a missing or junk value = the default).
function Tutorial.Read(saved: any): State
	local t = if type(saved) == "table" then saved else {}
	return {
		Step = math.clamp(int(t.Step, 1), 1, Tutorial.Count + 1),
		Done = t.Done == true,
		Mark = math.max(0, int(t.Mark, 0)),
		Paid = math.max(0, int(t.Paid, 0)),
	}
end

-- The current step (def, index), or nil when the tutorial is over.
function Tutorial.Current(state: State): ({ [string]: any }?, number)
	if state.Done or state.Step > Tutorial.Count then
		return nil, 0
	end
	return Config.Steps[state.Step], state.Step
end

function Tutorial.Index(stepId: string): number?
	for index, step in Config.Steps do
		if step.Id == stepId then
			return index
		end
	end
	return nil
end

-- Is this step done, from what the server sees?
function Tutorial.Complete(step: { [string]: any }, state: State, facts: Facts): boolean
	local kind = step.Kind
	if kind == "Throw" then
		return facts.PetsFound > state.Mark
	elseif kind == "Place" then
		return facts.Placed >= 1
	elseif kind == "Earn" then
		return facts.IncomeRate > 0 and facts.StepSeconds >= (step.Seconds or 0)
	elseif kind == "Train" then
		return facts.Reps >= (step.Reps or 1)
	elseif kind == "Buy" then
		return facts.Treats >= 2
	elseif kind == "Ack" then
		return facts.Acked or facts.StepSeconds >= (step.AutoSeconds or math.huge)
	end
	return false
end

-- The Mark a step starts with (only "Throw" steps use it).
function Tutorial.MarkFor(step: { [string]: any }?, facts: Facts): number
	return if step and step.Kind == "Throw" then facts.PetsFound else 0
end

-- Cash of a done step: its own Cash, plus (TopUpNextTreat) what is still missing for the next treat after that gift.
function Tutorial.Reward(step: { [string]: any }, cash: number, nextTreatPrice: number?): number
	local reward = math.max(0, int(step.Cash, 0))
	if step.TopUpNextTreat and nextTreatPrice then
		reward += math.max(0, math.ceil(nextTreatPrice - (cash + reward)))
	end
	return reward
end

-- The transition when the current step is done: next step (its Mark from `facts`), the rewards to pay. Rewards are
-- paid once per profile: a step index <= Paid pays nothing again; the complete reward is index Count + 1.
function Tutorial.Advance(state: State, facts: Facts, cash: number, nextTreatPrice: number?): Advance?
	local step, index = Tutorial.Current(state)
	if not step then
		return nil
	end
	local paid = state.Paid
	local reward = 0
	if index > paid then
		reward = Tutorial.Reward(step, cash, nextTreatPrice)
		paid = index
	end
	local nextIndex = index + 1
	local finished = nextIndex > Tutorial.Count
	local complete = 0
	if finished and paid < Tutorial.Count + 1 then
		complete = math.max(0, int(Config.Complete.Cash, 0))
		paid = Tutorial.Count + 1
	end
	return {
		State = {
			Step = nextIndex,
			Done = finished,
			Mark = Tutorial.MarkFor(Config.Steps[nextIndex], facts),
			Paid = paid,
		},
		StepId = step.Id,
		Cash = reward,
		Finished = finished,
		CompleteCash = complete,
	}
end

-- A save made before the tutorial existed belongs to someone who already played: they never see it
-- (DataService/Migrations 4 -> 5). Anything earned counts: a throw, a pet, cash, power, a bought treat.
function Tutorial.Veteran(data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	local stats = if type(data.Stats) == "table" then data.Stats else {}
	if int(stats.Throws, 0) > 0 or int(stats.PetsFound, 0) > 0 or int(stats.CashEarned, 0) > 0 then
		return true
	end
	if type(data.Pets) == "table" and next(data.Pets) ~= nil then
		return true
	end
	if int(data.Cash, 0) > 0 or int(data.Power, 0) > 0 then
		return true
	end
	local treats = 0
	if type(data.OwnedTreats) == "table" then
		for _, has in data.OwnedTreats do
			if has then
				treats += 1
			end
		end
	end
	return treats > 1
end

export type Rect = { X: number, Y: number, W: number, H: number }

-- The glow rim around a HUD button (Screens/Tutorial/TutorialGlow): the button's rect grown by `grow` px on every
-- side, so the rim (a stroke on this rect's border) sits just OUTSIDE the button and never covers it.
function Tutorial.GlowRect(target: Rect, grow: number): Rect
	local g = math.max(0, grow)
	return { X = target.X - g, Y = target.Y - g, W = target.W + 2 * g, H = target.H + 2 * g }
end

-- The guide beam's moving dashes (Controllers/TutorialGuide, no texture): `count` keypoints (<= 20, Roblox's cap) of
-- a NumberSequence along the beam (t 0 = the player, 1 = the target) at `seconds`. Dashes = beam length / Studs,
-- clamped to Min..Max; they move toward the target at Speed dashes per second. Returns { {Time, Value} } (Value =
-- transparency, Bright at a dash centre, Dim between).
function Tutorial.Dashes(length: number, seconds: number, d: { [string]: number }): { { number } }
	local count = math.clamp(math.floor(d.Keypoints), 2, 20)
	local dashes = math.clamp(math.floor(math.max(0, length) / d.Studs + 0.5), d.Min, d.Max)
	local phase = seconds * d.Speed
	local points = {}
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local lit = 0.5 + 0.5 * math.cos(2 * math.pi * (t * dashes - phase)) -- 1 at a dash centre
		table.insert(points, { t, d.Dim + (d.Bright - d.Dim) * lit })
	end
	return points
end

return Tutorial
