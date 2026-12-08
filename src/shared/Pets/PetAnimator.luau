--!strict
-- Client-side procedural pet animation through Motor6D.Transform (no animation assets), replacing the owner's
-- StarterPlayerScripts.PetFollowDemo. Poses per model live in Shared/Pets/PetStyles.
-- Skinned pets (Rodin auto-rig: one skinned MeshPart + Bones, zones 7-12) animate the same way: every Bone is a
-- joint by its own name (Hips, Spine1, Neck, Head, LeftArm, Tail1...). A pose is written in the MODEL frame like a
-- Motor6D pose (+X tilts the top back, +Y turns left); it is turned into the bone's own frame here, so styles never
-- deal with the auto-rig's bone axes.
-- local anim = PetAnimator.new(model) -- after PetModels.Create (+ any scaling)
-- RunService.RenderStepped: if PetAnimator.InRange(model, camera) then anim:Step(dt, isWalking) else anim:Rest() end
-- anim:Destroy() -- when the model goes away
-- Only animate within Config/Plot.AnimateWithinStuds of the camera (invariant 4); Rest() once when leaving range.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PetStyles = require(ReplicatedStorage.Shared.Pets.PetStyles)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)

local PetAnimator = {}
PetAnimator.__index = PetAnimator

export type PetAnimator = typeof(setmetatable(
	{} :: {
		motors: { [string]: Motor6D | Bone },
		basis: { [string]: CFrame },
		posed: { [string]: boolean },
		style: PetStyles.Style,
		k: number,
		ti: number,
		tw: number,
		w: number,
		resting: boolean,
	},
	PetAnimator
))

local EMPTY: PetStyles.Pose = {}

function PetAnimator.new(model: Model): PetAnimator
	local motors: { [string]: Motor6D | Bone } = {}
	local basis: { [string]: CFrame } = {}
	local root = model.PrimaryPart
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") then
			motors[item.Name] = item
		elseif item:IsA("Bone") and root then
			-- rest orientation of the bone in the Root frame (Transforms are identity on a fresh clone)
			item.Transform = CFrame.identity
			motors[item.Name] = item
			basis[item.Name] = root.CFrame:ToObjectSpace(item.WorldCFrame).Rotation
		end
	end
	local modelName = model:GetAttribute("PetModel")
	local style = (type(modelName) == "string" and PetStyles[modelName]) or PetStyles.Generic
	local animScale = model:GetAttribute("AnimScale")
	local k = (if type(animScale) == "number" then animScale else 1) * model:GetScale()
	return setmetatable({
		motors = motors,
		basis = basis,
		posed = {},
		style = style,
		k = k,
		ti = math.random(),
		tw = math.random(),
		w = 0,
		resting = true,
	}, PetAnimator)
end

-- True when the model is close enough to the camera to animate (models outside Workspace, e.g. in a
-- ViewportFrame, always animate).
function PetAnimator.InRange(model: Model, camera: Camera?): boolean
	if not model:IsDescendantOf(workspace) then
		return true
	end
	local cam = camera or workspace.CurrentCamera
	local root = model.PrimaryPart
	if not cam or not root then
		return false
	end
	return (cam.CFrame.Position - root.Position).Magnitude <= Plot.AnimateWithinStuds
end

-- Advance and apply one frame. `walking` blends toward the walk cycle (eased), else toward idle.
function PetAnimator.Step(self: PetAnimator, dt: number, walking: boolean?)
	local style = self.style
	self.w += ((if walking then 1 else 0) - self.w) * math.min(1, dt * 8)
	self.ti += dt / style.idle
	self.tw += dt / style.cycle
	local idle = style.idlePose(self.ti, self.k)
	local walk = if self.w > 0.01 then style.walkPose(self.tw, self.k) else EMPTY
	for name, motor in self.motors do
		local a = idle[name]
		local b = walk[name]
		local r = self.basis[name]
		if r then
			-- bones: write only what a pose names (a humanoid auto-rig has ~50 bones, most never posed); a bone
			-- dropped from the pose goes back to rest once
			if a or b then
				local base = a or CFrame.identity
				local pose = if b then base:Lerp(b, self.w) else base
				motor.Transform = r:Inverse() * pose * r
				self.posed[name] = true
			elseif self.posed[name] then
				motor.Transform = CFrame.identity
				self.posed[name] = nil
			end
		else
			local base = a or CFrame.identity
			motor.Transform = if b then base:Lerp(b, self.w) else base
		end
	end
	self.resting = false
end

-- Back to the bind pose (call once when the pet leaves animation range).
function PetAnimator.Rest(self: PetAnimator)
	if self.resting then
		return
	end
	for _, motor in self.motors do
		motor.Transform = CFrame.identity
	end
	table.clear(self.posed)
	self.resting = true
end

function PetAnimator.Destroy(self: PetAnimator)
	table.clear(self.motors)
	table.clear(self.basis)
end

return PetAnimator
