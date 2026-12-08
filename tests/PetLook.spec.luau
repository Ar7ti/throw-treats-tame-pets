--!strict
-- Logic/PetLook: pet scale from Config size, mutation tints, rainbow hue.
local T = require("./T")
local Mutations = require("../src/shared/Config/Mutations")
local PetLook = require("../src/shared/Logic/PetLook")
local Pets = require("../src/shared/Config/Pets")

T.test("PetLook: shown height = StudsPerSize * Size * ShownScale, scale factor fits the model to it", function()
	local k = Pets.ShownScale
	T.near(PetLook.TargetHeight("ScarfPenguin"), Pets.StudsPerSize * 1.0 * k, 1e-9, "penguin")
	T.near(PetLook.TargetHeight("GlacierShark", 0.5), Pets.StudsPerSize * 2.5 * k * 0.5, 1e-9, "held factor")
	-- A 55.5-stud model scaled for a 20 * ShownScale stud pet.
	T.near(PetLook.ScaleFactor("GlacierShark", 55.5), 20 * k / 55.5, 1e-9, "shark factor")
	T.ok(not pcall(PetLook.TargetHeight, "Nope"), "unknown pet errors")
end)

T.test("PetLook: the global ShownScale (WS3 #8) is applied exactly once and keeps the ratios", function()
	local k = Pets.ShownScale
	T.ok(k > 0.6 and k < 0.8, `pets ~30% smaller (ShownScale {k})`)
	local penguin, shark = PetLook.TargetHeight("ScarfPenguin"), PetLook.TargetHeight("GlacierShark")
	T.near(shark / penguin, 2.5, 1e-9, "shark : penguin ratio unchanged")
	T.ok(shark >= 12, `the Mythic shark still towers over an R15 ({shark} studs)`)
	-- A model already at its shown height is not scaled again (Create scales once from the model's own height).
	T.near(PetLook.ScaleFactor("GlacierShark", shark), 1, 1e-9, "no second application")
	-- The held factor multiplies on top of the global scale, not instead of it, and never squares it.
	local held = PetLook.TargetHeight("GlacierShark", 0.7)
	T.near(held, Pets.StudsPerSize * 2.5 * k * 0.7, 1e-9, "held = size x ShownScale x HeldScale")
end)

T.test("PetLook: Frost/Golden tint toward their colour, None and Rainbow keep it", function()
	local red = { 1, 0, 0 }
	T.eq(PetLook.Tint(red, "None"), red, "None unchanged")
	T.eq(PetLook.Tint(red, "Rainbow"), red, "Rainbow is animated, not tinted")
	local gold = PetLook.Tint(red, "Golden")
	local target = PetLook.Hex(Mutations.ById.Golden.Color :: string)
	local s = Mutations.Visuals.TintStrength.Golden
	T.near(gold[2], target[2] * s, 1e-9, "golden green channel")
	T.ok(gold[2] > 0.4, "golden is clearly yellow")
	local frost = PetLook.Tint({ 0, 0, 0 }, "Frost")
	T.ok(frost[3] > frost[1], "frost is bluish")
end)

T.test("PetLook: rainbow hue cycles once per RainbowCycleSeconds and runs up the pet", function()
	local h0 = PetLook.Rainbow(0, 0, 0.2)
	local h1, sat, value = PetLook.Rainbow(Mutations.RainbowCycleSeconds, 0, 0.2)
	T.near(h0, h1, 1e-9, "full cycle")
	T.near(sat, Mutations.Visuals.RainbowSaturation, 1e-9, "saturation")
	T.eq(value, Mutations.Visuals.RainbowMinValue, "dark blocks lifted")
	local hUp = PetLook.Rainbow(0, Mutations.Visuals.RainbowWaveStuds / 2, 1)
	T.near(hUp, 0.5, 1e-9, "half a wave up = half the hue circle")
	local hHalf = PetLook.Rainbow(Mutations.RainbowCycleSeconds / 4, 0, 1)
	T.near(hHalf, 0.25, 1e-9, "quarter cycle")
end)
