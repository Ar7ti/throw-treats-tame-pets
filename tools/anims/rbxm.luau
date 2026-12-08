-- Lune: JSON dump of KeyframeSequences (tools/anims/dump.luau) -> one .rbxm per sequence, read back as a check.
-- lune run tools/anims/rbxm build/anims/kfs.json assets/animations
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Instance, CFrame, Enum = roblox.Instance, roblox.CFrame, roblox.Enum
local process = require("@lune/process")
local source = process.args[1] or "build/anims/kfs.json"
local outDir = process.args[2] or "assets/animations"
local data = serde.decode("json", fs.readFile(source))
local function build(t)
	local i = Instance.new(t.c)
	i.Name = t.n
	if t.c == "KeyframeSequence" then
		i.Loop = t.loop
		i.Priority = Enum.AnimationPriority[t.prio]
	elseif t.c == "Keyframe" then
		i.Time = t.time
	elseif t.c == "Pose" then
		i.CFrame = CFrame.new(table.unpack(t.cf))
		i.Weight = t.w
		i.EasingStyle = Enum.PoseEasingStyle[t.es]
		i.EasingDirection = Enum.PoseEasingDirection[t.ed]
	elseif t.c == "KeyframeMarker" then
		i.Value = t.v
	end
	for _, c in t.ch do
		build(c).Parent = i
	end
	return i
end
for name, t in data do
	local k = build(t)
	fs.writeFile(outDir .. "/" .. name .. ".rbxm", roblox.serializeModel({ k }))
	-- round trip check
	local back = roblox.deserializeModel(fs.readFile(outDir .. "/" .. name .. ".rbxm"))[1]
	print(name, back.ClassName, #back:GetChildren(), #back:GetDescendants())
end
