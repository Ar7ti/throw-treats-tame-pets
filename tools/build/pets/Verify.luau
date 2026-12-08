-- Compares the rebuilt ReplicatedStorage.Assets.Pets with the original ReplicatedStorage.DemoPets part by part
-- (classes, names, size, CFrame relative to Root, colour, material, surfaces, joints). Run after Pets.luau while the
-- originals still exist: py -I tools/studio/studio_mcp.py luau tools/build/pets/Verify.luau
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function list(model)
	local out = { model }
	for _, d in model:GetDescendants() do
		if not d:IsA("ObjectValue") then -- Animation Editor link to RBX_ANIMSAVES, not part of the pet
			table.insert(out, d)
		end
	end
	return out
end

local report = {}
for _, rebuilt in ReplicatedStorage.Assets.Pets:GetChildren() do
	local source = ReplicatedStorage:FindFirstChild("DemoPets")
		or game:GetService("ServerStorage").ParkedByPetsBuild:FindFirstChild("DemoPets")
	local original = source:FindFirstChild(rebuilt.Name)
	local a, b = list(original), list(rebuilt)
	local issues, worst = 0, 0
	local rootA, rootB = original.PrimaryPart, rebuilt.PrimaryPart
	for i, x in a do
		local y = b[i]
		if not y or y.ClassName ~= x.ClassName or y.Name ~= x.Name then
			issues += 1
		elseif x:IsA("BasePart") then
			local ca, cb = rootA.CFrame:ToObjectSpace(x.CFrame), rootB.CFrame:ToObjectSpace(y.CFrame)
			local d = math.max(
				(ca.Position - cb.Position).Magnitude,
				(ca.LookVector - cb.LookVector).Magnitude,
				(ca.UpVector - cb.UpVector).Magnitude,
				(x.Size - y.Size).Magnitude
			)
			worst = math.max(worst, d)
			if
				d > 0.01
				or x.Color:ToHex() ~= y.Color:ToHex()
				or x.Material ~= y.Material
				or x.TopSurface ~= y.TopSurface
				or x.FrontSurface ~= y.FrontSurface
				or x.Transparency ~= y.Transparency
			then
				issues += 1
			end
		elseif x:IsA("Motor6D") or x:IsA("WeldConstraint") then
			if
				(x.Part0 and x.Part0.Name) ~= (y.Part0 and y.Part0.Name)
				or (x.Part1 and x.Part1.Name) ~= (y.Part1 and y.Part1.Name)
			then
				issues += 1
			end
			if
				x:IsA("Motor6D")
				and (
					(x.C0.Position - y.C0.Position).Magnitude > 0.01
					or (x.C1.Position - y.C1.Position).Magnitude > 0.01
				)
			then
				issues += 1
			end
		end
	end
	table.insert(
		report,
		`{rebuilt.Name}: {#b}/{#a} instances, {issues} mismatches, worst part delta {math.round(worst * 10000) / 10000}`
	)
end
table.sort(report)
return table.concat(report, "; ")
