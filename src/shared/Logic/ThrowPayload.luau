--!strict
-- What each client may see of a throw, and when (#22, #26). The server keeps the whole result; clients get copies
-- built from whitelists, so a new result field never leaks by accident:
-- ThrowPayload.Launch(result, own) at launch: the flight only (arc, treat, the pickups to catch and the
-- steering limit, #96; SUPER PERFECT and the sky booster rings, which
-- are already in To / Distance); the thrower also gets the meter outcome for the HUD
-- (band, X multiplier, distance, zone). Never the roll: PetId / Rarity /
-- Mutation / Luck / Uid wait for the landing.
-- ThrowPayload.Reveal(result) at landing (server-timed): the launch fields + the roll, the new pet uid and
-- what the SERVER counted as caught (Caught by pickup index, GiftCash, the
-- final Lateral offset; To is the steered landing point).
-- ThrowPayload.RevealDeadline(seconds) seconds after launch the client waits for ThrowRevealed before it gives
-- the camera and controls back by itself (flight, clamped, + Config margin).
local Throw = require("../Config/Throw")

local ThrowPayload = {}

-- stylua: ignore
ThrowPayload.FlightKeys = { "UserId", "FlightId", "TreatId", "From", "To", "Apex", "Seconds", "Right", "SteerLimit", "Pickups", "Super", "Boost" }
-- stylua: ignore
ThrowPayload.OwnKeys = { "Ok", "ThrowCount", "FirstThrow", "Clamped", "Meter", "Band", "Multiplier", "Distance", "ZoneIndex", "ZoneName", "LuckBoost" }
-- stylua: ignore
ThrowPayload.RollKeys = { "PetId", "Rarity", "Mutation", "Luck", "SnowflakeLuck", "Uid", "New", "Odds", "Caught", "GiftCash", "Lateral" }

local function copy(into: { [string]: any }, from: { [string]: any }, keys: { string })
	for _, key in keys do
		into[key] = from[key]
	end
end

function ThrowPayload.Launch(result: { [string]: any }, own: boolean): { [string]: any }
	local payload = {}
	copy(payload, result, ThrowPayload.FlightKeys)
	if own then
		copy(payload, result, ThrowPayload.OwnKeys)
	end
	return payload
end

function ThrowPayload.Reveal(result: { [string]: any }): { [string]: any }
	local payload = {}
	copy(payload, result, ThrowPayload.FlightKeys)
	copy(payload, result, ThrowPayload.OwnKeys)
	copy(payload, result, ThrowPayload.RollKeys)
	return payload
end

function ThrowPayload.RevealDeadline(seconds: any): number
	local flight = Throw.Flight
	local s = if type(seconds) == "number" and seconds == seconds then seconds else flight.MaxSeconds
	return math.clamp(s, flight.MinSeconds, flight.MaxSeconds) + Throw.RevealTimeoutMargin
end

return ThrowPayload
