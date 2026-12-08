--!strict
-- Plays a character KeyframeSequence (ReplicatedStorage.Assets.Animations.<Name>) in a LIVE game by writing the
-- joint Transforms itself, every PreSimulation, after the Animator (the same way HeldPets / DumbbellLift pose the
-- avatar; works for Motor6D and the avatar joint upgrade's AnimationConstraint).
-- Why: the new throw / hold clips played only in Studio, because
-- AnimationClipProvider:RegisterAnimationClip is Studio-only and no Animation asset was ever published, so the live
-- game fell back to the old procedural pose. A published id (Config/Throw.AnimationIds, Config/Plot.HoldAnimationId)
-- still wins when it is set: it plays through the Animator and replicates. This player is the fallback for an empty
-- id, in Studio and live alike (one code path, so a Studio playtest shows exactly what the live game shows).
-- The track mimics the AnimationTrack calls the controllers use:
-- local track = KeyframePlayer.ForCharacter(character, "R15_TreatThrow") -- nil if the clip is missing
-- track:Play(0.08); track:GetMarkerReachedSignal("Release"):Connect(fn); track:Stop(0.2); track:Destroy()
-- Or driven by the caller (HeldPets poses many characters from one loop): track:Sample(t, weight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KeyframeClip = require(ReplicatedStorage.Shared.Logic.KeyframeClip)

local KeyframePlayer = {}

type Clip = KeyframeClip.Clip & { looped: boolean }
local compiled: { [KeyframeSequence]: Clip } = {}

local function collect(instance: Instance, keyframe: KeyframeClip.Keyframe)
	for _, child in instance:GetChildren() do
		if child:IsA("Pose") then
			keyframe.poses[child.Name] = {
				v = child.CFrame,
				w = child.Weight,
				style = child.EasingStyle.Name,
				dir = child.EasingDirection.Name,
			}
			collect(child, keyframe)
		end
	end
end

-- Compiled once per KeyframeSequence (the sequences in Assets never change at runtime).
function KeyframePlayer.Compile(sequence: KeyframeSequence): Clip
	local cached = compiled[sequence]
	if cached then
		return cached
	end
	local keyframes: { KeyframeClip.Keyframe } = {}
	for _, item in sequence:GetChildren() do
		if item:IsA("Keyframe") then
			local keyframe: KeyframeClip.Keyframe = { time = item.Time, poses = {}, markers = {} }
			collect(item, keyframe)
			for _, marker in item:GetMarkers() do
				table.insert(keyframe.markers :: { string }, marker.Name)
			end
			table.insert(keyframes, keyframe)
		end
	end
	local clip = KeyframeClip.Compile(keyframes) :: Clip
	clip.looped = sequence.Loop
	compiled[sequence] = clip
	return clip
end

function KeyframePlayer.Sequence(name: string): KeyframeSequence?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Animations")
	local sequence = folder and folder:FindFirstChild(name)
	return if sequence and sequence:IsA("KeyframeSequence") then sequence else nil
end

-- Part name -> the joint that moves it (Motor6D.Part1, or AnimationConstraint.Attachment1's part).
local function joints(character: Model): { [string]: Instance }
	local out: { [string]: Instance } = {}
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") then
			local part = item.Part1
			if part then
				out[part.Name] = item
			end
		elseif item:IsA("AnimationConstraint") then
			local attachment = item.Attachment1
			local part = attachment and attachment.Parent
			if part then
				out[part.Name] = item
			end
		end
	end
	return out
end

local Track = {}
Track.__index = Track

export type Track = typeof(setmetatable(
	{} :: {
		Name: string,
		Looped: boolean,
		Length: number,
		Speed: number,
		TimePosition: number,
		IsPlaying: boolean,
		character: Model,
		clip: Clip,
		joints: { [string]: Instance },
		weight: number,
		target: number,
		fadeRate: number,
		elapsed: number,
		connection: RBXScriptConnection?,
		listeners: { [string]: { (string) -> () } },
	},
	Track
))

function KeyframePlayer.new(character: Model, sequence: KeyframeSequence): Track
	local clip = KeyframePlayer.Compile(sequence)
	return setmetatable({
		Name = sequence.Name,
		Looped = clip.looped,
		Length = clip.length,
		Speed = 1,
		TimePosition = 0,
		IsPlaying = false,
		character = character,
		clip = clip,
		joints = joints(character),
		weight = 0,
		target = 0,
		fadeRate = math.huge,
		elapsed = 0,
		connection = nil,
		listeners = {},
	}, Track)
end

function KeyframePlayer.ForCharacter(character: Model, name: string): Track?
	local sequence = KeyframePlayer.Sequence(name)
	return if sequence then KeyframePlayer.new(character, sequence) else nil
end

-- Writes the clip's pose at clip time `t`, blended over what the Animator wrote this frame (weight 0..1).
function Track.Sample(self: Track, t: number, weight: number)
	if weight <= 0 then
		return
	end
	for name, keys in self.clip.tracks do
		local joint = self.joints[name]
		if joint and joint.Parent == nil then
			self.joints = joints(self.character) -- the avatar was rebuilt (a re-dress): look the joints up again
			joint = self.joints[name]
		end
		if joint then
			local a, b, alpha = KeyframeClip.Locate(keys, t)
			local target: CFrame = if b then (a.v :: CFrame):Lerp(b.v :: CFrame, alpha) else a.v :: CFrame
			local j = joint :: any
			j.Transform = if weight >= 1 then target else (j.Transform :: CFrame):Lerp(target, weight)
		end
	end
end

local function fire(self: Track, names: { string })
	for _, name in names do
		for _, listener in table.clone(self.listeners[name] or {}) do
			task.spawn(listener, name)
		end
	end
end

local function disconnect(self: Track)
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	self.IsPlaying = false
end

local function step(self: Track, dt: number)
	if self.character.Parent == nil then
		disconnect(self)
		return
	end
	-- fade in / out
	if self.weight < self.target then
		self.weight = math.min(self.target, self.weight + dt * self.fadeRate)
	elseif self.weight > self.target then
		self.weight = math.max(self.target, self.weight - dt * self.fadeRate)
	end
	if self.target <= 0 and self.weight <= 0 then
		disconnect(self)
		return
	end
	local before = self.TimePosition
	self.elapsed += dt
	local t, finished = KeyframeClip.Position(self.Length, self.elapsed, self.Looped, self.Speed)
	self.TimePosition = t
	if self.target > 0 then
		fire(self, KeyframeClip.Crossed(self.clip.markers, before, t))
	end
	self:Sample(t, self.weight)
	if finished and self.target > 0 then
		-- a non-looped clip ends like an AnimationTrack: it lets go of the joints over a short fade
		self.target = 0
		self.fadeRate = 1 / 0.15
	end
end

local function rate(fade: number?): number
	local seconds = fade or 0.1
	return if seconds <= 0 then math.huge else 1 / seconds
end

function Track.Play(self: Track, fade: number?, weight: number?, speed: number?)
	self.elapsed = 0
	self.Speed = speed or self.Speed
	self.target = math.clamp(weight or 1, 0, 1)
	self.fadeRate = rate(fade)
	self.IsPlaying = true
	-- markers at time 0 fire on the first step
	self.TimePosition = -1e-6
	if not self.connection then
		self.connection = RunService.PreSimulation:Connect(function(dt)
			step(self, dt)
		end)
	end
end

function Track.Stop(self: Track, fade: number?)
	self.target = 0
	self.fadeRate = rate(fade)
	if self.fadeRate == math.huge then
		self.weight = 0
		disconnect(self)
	end
end

function Track.AdjustSpeed(self: Track, speed: number)
	self.Speed = speed
end

-- Same shape as AnimationTrack:GetMarkerReachedSignal(name):Connect(fn) -> connection:Disconnect().
function Track.GetMarkerReachedSignal(self: Track, name: string)
	local track = self
	return {
		Connect = function(_, fn: (string) -> ())
			local list = track.listeners[name]
			if not list then
				list = {}
				track.listeners[name] = list
			end
			table.insert(list, fn)
			return {
				Disconnect = function()
					local index = table.find(list, fn)
					if index then
						table.remove(list, index)
					end
				end,
			}
		end,
	}
end

function Track.Destroy(self: Track)
	disconnect(self)
	table.clear(self.listeners)
end

return KeyframePlayer
