--!strict
-- Pure sampling of a KeyframeSequence-shaped clip (no Roblox types: values are opaque, the caller lerps them).
-- Used by Shared/Animation/KeyframePlayer, which plays the character clips in ReplicatedStorage.Assets.Animations
-- in a live game without a published Animation asset (AnimationClipProvider:RegisterAnimationClip is Studio only).
-- local clip = KeyframeClip.Compile({ { time = 0, poses = { RightUpperArm = { v = cf, w = 1, style = "Linear",
-- dir = "In" } }, markers = { "Release" } }, ... })
-- local a, b, alpha = KeyframeClip.Locate(clip.tracks.RightUpperArm, t) -- value = a.v:Lerp(b.v, alpha)
-- Semantics follow the Animation Editor: a pose with weight 0 does not animate its joint at that keyframe (it only
-- holds the hierarchy), a joint missing from a keyframe is interpolated between its neighbours, and the easing of a
-- pose shapes the way FROM that keyframe to the next one. Legacy Cubic / Elastic / Bounce swap In and Out (the
-- Animation Editor's old convention); CubicV2 matches TweenService.
local KeyframeClip = {}

export type Pose = { v: any, w: number, style: string, dir: string }
export type Keyframe = { time: number, poses: { [string]: Pose }, markers: { string }? }
export type Key = { t: number, v: any, style: string, dir: string }
export type Marker = { name: string, t: number }
export type Clip = { length: number, tracks: { [string]: { Key } }, markers: { Marker } }

local LEGACY_SWAP = { Cubic = true, Elastic = true, Bounce = true }

local function bounceOut(u: number): number
	if u < 1 / 2.75 then
		return 7.5625 * u * u
	elseif u < 2 / 2.75 then
		u -= 1.5 / 2.75
		return 7.5625 * u * u + 0.75
	elseif u < 2.5 / 2.75 then
		u -= 2.25 / 2.75
		return 7.5625 * u * u + 0.9375
	end
	u -= 2.625 / 2.75
	return 7.5625 * u * u + 0.984375
end

local function elasticOut(u: number): number
	if u <= 0 or u >= 1 then
		return u
	end
	return 2 ^ (-10 * u) * math.sin((u * 10 - 0.75) * (2 * math.pi / 3)) + 1
end

local OUT: { [string]: (number) -> number } = {
	Cubic = function(u)
		return 1 - (1 - u) ^ 3
	end,
	Elastic = elasticOut,
	Bounce = bounceOut,
}
OUT.CubicV2 = OUT.Cubic

-- Eased progress 0..1 of `u` (0..1) for a PoseEasingStyle / PoseEasingDirection name.
function KeyframeClip.Ease(style: string, dir: string, u: number): number
	u = math.clamp(u, 0, 1)
	if style == "Constant" then
		return if u >= 1 then 1 else 0
	end
	local out = OUT[style]
	if not out then
		return u -- Linear and anything unknown
	end
	if LEGACY_SWAP[style] then
		dir = if dir == "In" then "Out" elseif dir == "Out" then "In" else dir
	end
	if dir == "Out" then
		return out(u)
	elseif dir == "In" then
		return 1 - out(1 - u)
	end
	if u < 0.5 then
		return (1 - out(1 - 2 * u)) / 2
	end
	return (1 + out(2 * u - 1)) / 2
end

function KeyframeClip.Compile(keyframes: { Keyframe }): Clip
	local sorted = table.clone(keyframes)
	table.sort(sorted, function(a, b)
		return a.time < b.time
	end)
	local tracks: { [string]: { Key } } = {}
	local markers: { Marker } = {}
	local length = 0
	for _, keyframe in sorted do
		length = math.max(length, keyframe.time)
		for name, pose in keyframe.poses do
			if pose.w > 0 then
				local list = tracks[name]
				if not list then
					list = {}
					tracks[name] = list
				end
				table.insert(list, { t = keyframe.time, v = pose.v, style = pose.style, dir = pose.dir })
			end
		end
		for _, name in keyframe.markers or {} do
			table.insert(markers, { name = name, t = keyframe.time })
		end
	end
	return { length = length, tracks = tracks, markers = markers }
end

-- The two keys around `t` and the eased share of the way from the first to the second (b is nil: hold a).
function KeyframeClip.Locate(keys: { Key }, t: number): (Key, Key?, number)
	local first = keys[1]
	if #keys == 1 or t <= first.t then
		return first, nil, 0
	end
	local last = keys[#keys]
	if t >= last.t then
		return last, nil, 0
	end
	-- binary search: the last key with key.t <= t
	local lo, hi = 1, #keys
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if keys[mid].t <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = keys[lo], keys[lo + 1]
	local span = b.t - a.t
	local u = if span > 0 then (t - a.t) / span else 1
	return a, b, KeyframeClip.Ease(a.style, a.dir, u)
end

-- Time position after `elapsed` seconds at `speed`, and whether a non-looped clip has finished.
function KeyframeClip.Position(length: number, elapsed: number, looped: boolean, speed: number?): (number, boolean)
	local t = elapsed * (speed or 1)
	if length <= 0 then
		return 0, not looped
	end
	if looped then
		return t % length, false
	end
	if t >= length then
		return length, true
	end
	return math.max(t, 0), false
end

-- Marker names passed while the clip moved from `from` to `to` (seconds of clip time; a loop wraps when to < from).
-- A marker exactly at `from` was already reported by the previous step.
function KeyframeClip.Crossed(markers: { Marker }, from: number, to: number): { string }
	local out = {}
	for _, marker in markers do
		local hit = if to >= from then marker.t > from and marker.t <= to else marker.t > from or marker.t <= to
		if hit then
			table.insert(out, marker.name)
		end
	end
	return out
end

return KeyframeClip
