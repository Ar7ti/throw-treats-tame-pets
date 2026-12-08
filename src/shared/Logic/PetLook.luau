--!strict
-- Pure pet-look maths shared by Shared/Pets/PetModels (scale, mutation tint) and the client rainbow loop.
-- Colours are { r, g, b } in 0..1 so Lune can test without Color3.
local Mutations = require("../Config/Mutations")
local Pets = require("../Config/Pets")

local PetLook = {}

export type RGB = { number }

function PetLook.Hex(hex: string): RGB
	local h = string.gsub(hex, "#", "")
	return {
		(tonumber(string.sub(h, 1, 2), 16) :: number) / 255,
		(tonumber(string.sub(h, 3, 4), 16) :: number) / 255,
		(tonumber(string.sub(h, 5, 6), 16) :: number) / 255,
	}
end

-- Shown height in studs for a pet (Config Size x the global Pets.ShownScale, applied here and nowhere else), times an
-- extra factor (e.g. Plot.HeldScale).
function PetLook.TargetHeight(petId: string, factor: number?): number
	local pet = assert(Pets.ById[petId], `unknown pet {petId}`)
	return Pets.StudsPerSize * pet.Size * Pets.ShownScale * (factor or 1)
end

-- Uniform scale to apply to a model whose visible blocks are `visibleHeight` studs tall.
function PetLook.ScaleFactor(petId: string, visibleHeight: number, factor: number?): number
	assert(visibleHeight > 0, "visibleHeight must be > 0")
	return PetLook.TargetHeight(petId, factor) / visibleHeight
end

-- Static tint (Frost, Golden): lerp toward the mutation colour. None / Rainbow / unknown -> unchanged.
function PetLook.Tint(color: RGB, mutationId: string): RGB
	local mutation = Mutations.ById[mutationId]
	local strength = Mutations.Visuals.TintStrength[mutationId]
	if not mutation or not mutation.Color or not strength then
		return color
	end
	local target = PetLook.Hex(mutation.Color)
	return {
		color[1] + (target[1] - color[1]) * strength,
		color[2] + (target[2] - color[2]) * strength,
		color[3] + (target[3] - color[3]) * strength,
	}
end

-- Rainbow colour (HSV) of a block at `height` studs above the pet's feet at time `now` (seconds).
-- `value` is the block's own brightness (HSV V), lifted to RainbowMinValue so dark blocks still show colour.
function PetLook.Rainbow(now: number, height: number, value: number): (number, number, number)
	local visuals = Mutations.Visuals
	local hue = (now / Mutations.RainbowCycleSeconds + height / visuals.RainbowWaveStuds) % 1
	return hue, visuals.RainbowSaturation, math.max(visuals.RainbowMinValue, value)
end

return PetLook
