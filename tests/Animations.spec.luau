--!strict
-- Overnight 01: character animations must play in the LIVE game. Every AnimationId in Config is either a published
-- rbxassetid:// or empty with a KeyframeSequence fallback that the live KeyframePlayer can play (committed under
-- assets/animations/<Name>.rbxm, the same sequence as ReplicatedStorage.Assets.Animations.<Name> in the place).
local fs = require("@lune/fs")
local T = require("./T")
local KeyframeClip = require("../src/shared/Logic/KeyframeClip")
local Throw = require("../src/shared/Config/Throw")
local Plot = require("../src/shared/Config/Plot")
local Dumbbells = require("../src/shared/Config/Dumbbells")

local function validId(id: string): boolean
	return string.match(id, "^rbxassetid://%d+$") ~= nil
end

local function hasClip(name: string): boolean
	return fs.isFile(`assets/animations/{name}.rbxm`)
end

T.test("Animations: every Config AnimationId is a published rbxassetid:// or has a live KeyframeSequence", function()
	for name, id in (Throw :: any).AnimationIds do
		T.eq(type(id), "string", name)
		T.ok(id == "" or validId(id), `Throw.AnimationIds.{name} = {id}`)
		T.ok(id ~= "" or hasClip(name), `Throw.AnimationIds.{name} is empty and has no assets/animations/{name}.rbxm`)
	end
	local hold = (Plot :: any).HoldAnimationId :: string
	T.ok(hold == "" or validId(hold), `Plot.HoldAnimationId = {hold}`)
	local holdClip = (Plot :: any).HoldClip :: string
	T.ok(hold ~= "" or (holdClip ~= "" and hasClip(holdClip)), "Plot hold: no id and no KeyframeSequence clip")
	local lift = (Dumbbells :: any).Lift
	T.ok(lift.AnimationId == "" or validId(lift.AnimationId), `Dumbbells.Lift.AnimationId = {lift.AnimationId}`)
	T.ok(lift.AnimationSeconds > 0, "Dumbbells.Lift.AnimationSeconds")
end)

-- The committed .rbxm must be a real, playable sequence (not just a file): a KeyframeSequence with Keyframes and
-- Poses, and the throw clip's Release marker where the client cuts the treat loose (Config/Throw Cutscene.ReleaseAt).
-- NOT checked here: the place's own copy ReplicatedStorage.Assets.Animations.<Name> (what KeyframePlayer plays live);
-- tools/anims/dump.luau rebuilds these files from it, so a drift shows up as a diff after a re-dump.
T.test("Animations: each committed .rbxm round-trips to a KeyframeSequence; TreatThrow Release = ReleaseAt", function()
	local roblox = require("@lune/roblox")
	local names = { "R15_TreatThrow", "R15_TreatHold", (Plot :: any).HoldClip :: string }
	for _, name in names do
		T.ok(hasClip(name), `assets/animations/{name}.rbxm is committed`)
		local roots = roblox.deserializeModel(fs.readFile(`assets/animations/{name}.rbxm`))
		T.eq(#roots, 1, `{name}: one root`)
		local sequence = roots[1]
		T.eq(sequence.ClassName, "KeyframeSequence", name)
		local keyframes, poses = 0, 0
		for _, item in sequence:GetChildren() do
			if item.ClassName == "Keyframe" then
				keyframes += 1
				for _, d in item:GetDescendants() do
					if d.ClassName == "Pose" then
						poses += 1
					end
				end
			end
		end
		T.ok(keyframes >= 2, `{name}: {keyframes} keyframes`)
		T.ok(poses > 0, `{name}: {poses} poses`)
		if name == "R15_TreatThrow" then
			local releaseAt: number? = nil
			for _, item in sequence:GetChildren() do
				if item.ClassName == "Keyframe" then
					for _, marker in item:GetChildren() do
						if marker.ClassName == "KeyframeMarker" and marker.Name == "Release" then
							releaseAt = (item :: any).Time
						end
					end
				end
			end
			T.ok(releaseAt ~= nil, "R15_TreatThrow has a Release marker")
			T.near(releaseAt :: number, (Throw :: any).Cutscene.ReleaseAt, 0.02, "Release marker = Cutscene.ReleaseAt")
		end
	end
end)

-- RELEASE gate (default since the owner published the three clips, #157): every character clip id is a published
-- rbxassetid://. The dumbbell curl has no clip (procedural by the owner's 2026-11-24 decision), so its "" is allowed.
T.test("Animations [RELEASE gate]: every character clip id is a non-empty rbxassetid://", function()
	local empty = {}
	for name, id in (Throw :: any).AnimationIds do
		if not validId(id) then
			table.insert(empty, `Throw.AnimationIds.{name}`)
		end
	end
	if not validId((Plot :: any).HoldAnimationId) then
		table.insert(empty, "Plot.HoldAnimationId")
	end
	table.sort(empty)
	T.ok(#empty == 0, `RELEASE gate: unpublished {table.concat(empty, ", ")}`)
end)

T.test("KeyframeClip: easing ends, legacy Cubic swaps In/Out, Constant steps", function()
	for _, style in { "Linear", "Cubic", "CubicV2", "Elastic", "Bounce" } do
		for _, dir in { "In", "Out", "InOut" } do
			T.near(KeyframeClip.Ease(style, dir, 0), 0, 1e-6, `{style} {dir} 0`)
			T.near(KeyframeClip.Ease(style, dir, 1), 1, 1e-6, `{style} {dir} 1`)
		end
	end
	T.near(KeyframeClip.Ease("CubicV2", "In", 0.5), 0.125, 1e-6)
	T.near(KeyframeClip.Ease("CubicV2", "Out", 0.5), 0.875, 1e-6)
	T.near(KeyframeClip.Ease("Cubic", "In", 0.5), 0.875, 1e-6, "legacy Cubic In = TweenService Out")
	T.near(KeyframeClip.Ease("CubicV2", "InOut", 0.25), 0.0625, 1e-6)
	T.eq(KeyframeClip.Ease("Constant", "In", 0.99), 0)
	T.near(KeyframeClip.Ease("Linear", "In", 0.3), 0.3, 1e-9)
end)

local function pose(v: number, w: number?): KeyframeClip.Pose
	return { v = v, w = w or 1, style = "Linear", dir = "In" }
end

T.test("KeyframeClip: weight-0 poses are skipped, missing joints interpolate between neighbours, markers", function()
	local clip = KeyframeClip.Compile({
		{ time = 1, poses = { Arm = pose(10), Root = pose(0, 0) }, markers = { "Release" } },
		{ time = 0, poses = { Arm = pose(0), Leg = pose(5), Root = pose(0, 0) } },
		{ time = 2, poses = { Arm = pose(20), Leg = pose(7) } },
	})
	T.eq(clip.length, 2)
	T.eq(clip.tracks.Root, nil, "weight 0 never animates")
	T.eq(#clip.tracks.Arm, 3)
	T.eq(#clip.tracks.Leg, 2)
	local a, b, alpha = KeyframeClip.Locate(clip.tracks.Arm, 1.5)
	T.eq(a.v, 10)
	T.eq((b :: any).v, 20)
	T.near(alpha, 0.5, 1e-9)
	local la, lb, lalpha = KeyframeClip.Locate(clip.tracks.Leg, 1)
	T.eq(la.v, 5)
	T.eq((lb :: any).v, 7)
	T.near(lalpha, 0.5, 1e-9, "Leg has no key at 1: halfway 0 -> 2")
	local last, none = KeyframeClip.Locate(clip.tracks.Arm, 5)
	T.eq(last.v, 20)
	T.eq(none, nil)
	T.eq(clip.markers[1].name, "Release")
	T.eq(#KeyframeClip.Crossed(clip.markers, 0.9, 1.0), 1)
	T.eq(#KeyframeClip.Crossed(clip.markers, 1.0, 1.2), 0, "a marker fires once")
	T.eq(#KeyframeClip.Crossed(clip.markers, 1.8, 0.1), 0)
	T.eq(#KeyframeClip.Crossed(clip.markers, 1.8, 1.1), 1, "loop wrap past the marker")
end)

T.test("KeyframeClip: time position loops or ends", function()
	local t, done = KeyframeClip.Position(1.5, 2, true)
	T.near(t, 0.5, 1e-9)
	T.eq(done, false)
	t, done = KeyframeClip.Position(1.833, 2, false)
	T.near(t, 1.833, 1e-9)
	T.eq(done, true)
	t, done = KeyframeClip.Position(1.833, 0.5, false, 2)
	T.near(t, 1, 1e-9)
	T.eq(done, false)
end)
