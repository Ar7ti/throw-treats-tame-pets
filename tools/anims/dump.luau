-- Studio (Edit) dump of the character KeyframeSequences in ReplicatedStorage.Assets.Animations as JSON, one chunk
-- per call (StudioMCP answers are cut at ~100 KB): replace CHUNK_A / CHUNK_B, join the chunks, then
-- `lune run tools/anims/rbxm <json>` writes assets/animations/<Name>.rbxm (the upload files for Open Cloud).
local HS = game:GetService("HttpService")
local function ser(inst)
	local t = { c = inst.ClassName, n = inst.Name, ch = {} }
	if inst:IsA("KeyframeSequence") then
		t.loop = inst.Loop
		t.prio = inst.Priority.Name
	elseif inst:IsA("Keyframe") then
		t.time = inst.Time
	elseif inst:IsA("Pose") then
		t.cf = { inst.CFrame:GetComponents() }
		t.w = inst.Weight
		t.es = inst.EasingStyle.Name
		t.ed = inst.EasingDirection.Name
	elseif inst:IsA("KeyframeMarker") then
		t.v = inst.Value
	end
	for _, c in inst:GetChildren() do
		table.insert(t.ch, ser(c))
	end
	return t
end
local res = {}
for _, n in { "R15_TreatThrow", "R15_TreatHold", "R15_PetHold" } do
	res[n] = ser(game.ReplicatedStorage.Assets.Animations[n])
end
local s = HS:JSONEncode(res)
return "<<" .. s:sub(CHUNK_A, CHUNK_B) .. ">>"
