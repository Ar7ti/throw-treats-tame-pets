--!strict
-- Prints the training HUD layout of a touch screen as JSON (pure Logic/HudLayout + Config/Dumbbells), for phone
-- layout evidence without a device: `lune run tools/layout_dump -- 667 375`. Rects are screen pixels.
local process = require("@lune/process")
local serde = require("@lune/serde")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Dumbbells = require("../src/shared/Config/Dumbbells")

local numbers = {}
for _, arg in process.args do
	local value = tonumber(arg)
	if value then
		table.insert(numbers, value)
	end
end
local width = numbers[1] or 667
local height = numbers[2] or 375
-- The UI scale of a touch screen, default "Interface size" (Logic/HudLayout.Scale, the one App/Common/UiScale uses).
local scale = HudLayout.Scale(width, height, true)
local slots = HudLayout.Compute(width, height, scale, true)

local seed = 20261123
local function rng(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local size = math.max(64, Dumbbells.Boost.ButtonSize * scale)
local spots = {}
for _ = 1, 12 do
	table.insert(spots, HudLayout.BoostSpot(slots, width, height, size, rng(), rng()))
end
print(serde.encode("json", {
	Width = width,
	Height = height,
	Scale = scale,
	Slots = {
		Menu = slots.Menu,
		Pets = slots.Pets,
		Stats = slots.Stats,
		Hotbar = slots.Hotbar,
		Backpack = slots.BackpackButton,
		Jump = slots.Jump,
		Thumbstick = slots.Thumbstick,
		Training = slots.Training,
		Stop = slots.TrainingStop,
		Level = slots.TrainingLevel,
		Banner = slots.Banner,
	},
	BoostSpots = spots,
	StopButtonPx = slots.TrainingStop.H,
	BoostButtonPx = size,
}))
