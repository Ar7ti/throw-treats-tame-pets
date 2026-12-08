-- Builds a KeyframeSequence from the compact export of the fwjelaa animation kit (Blender, sampled transforms):
-- data = "t,(px,py,pz,qx,qy,qz,qw) x parts | ...". Method by fwjelaa (FWJ STUDIOS); see tools/anims/.
local B = {}
B.Parts = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}
B.Parents = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
}
function B.Build(name: string, data: string, opts: { [string]: any }): KeyframeSequence
	local kfs = Instance.new("KeyframeSequence")
	kfs.Name = name
	kfs.Loop = opts.Loop == true
	kfs.Priority = opts.Priority or Enum.AnimationPriority.Action
	local ease = opts.Ease or Enum.PoseEasingStyle.Linear
	for row in string.gmatch(data, "[^|]+") do
		local n = {}
		for v in string.gmatch(row, "[^,]+") do
			table.insert(n, tonumber(v))
		end
		local kf = Instance.new("Keyframe")
		kf.Time = n[1]
		local poses = {}
		local root = Instance.new("Pose")
		root.Name = "HumanoidRootPart"
		root.Weight = 0
		root.Parent = kf
		poses.HumanoidRootPart = root
		for i, part in B.Parts do
			local o = 1 + (i - 1) * 7
			local pose = Instance.new("Pose")
			pose.Name = part
			pose.CFrame = CFrame.new(n[o + 1], n[o + 2], n[o + 3], n[o + 4], n[o + 5], n[o + 6], n[o + 7])
			pose.EasingStyle = ease
			pose.EasingDirection = opts.Direction or Enum.PoseEasingDirection.In
			poses[part] = pose
		end
		for _, part in B.Parts do
			poses[part].Parent = poses[B.Parents[part]]
		end
		for _, m in opts.Markers or {} do
			if math.abs(m[1] - kf.Time) < 0.009 then
				local marker = Instance.new("KeyframeMarker")
				marker.Name = m[2]
				marker.Value = m[3]
				marker.Parent = kf
			end
		end
		kf.Parent = kfs
	end
	return kfs
end
return B
