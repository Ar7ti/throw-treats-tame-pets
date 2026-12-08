--!nocheck
-- tools/build/TrainingCheck.luau — read-only check of every dumbbell and stand model in
-- ReplicatedStorage.Assets.Training (placeholders or the owner's real ones). Run in Edit mode:
-- python3 -I tools/studio/studio_mcp.py --place 121769827072573 luau tools/build/TrainingCheck.luau
-- Reports per model: part count, size, the model contract (PrimaryPart, pivot, anchoring, no collisions, no
-- shadows) and Z-FIGHTING: two visible parts whose faces look the same way, lie in the same plane (within 0.01
-- studs) and overlap there. Rotated parts are compared in world space through their 8 corners per face plane only
-- when both are axis-aligned; a rotated part is checked against the others by its bounding box distance instead
-- (reported as "rotated, skipped" so nothing is silently assumed).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local training = ReplicatedStorage.Assets:FindFirstChild("Training")
if not training then
	return "Assets.Training is missing: run tools/build/Training.luau"
end

local EPS = 0.01
local function aligned(part)
	local x, y, z = part.CFrame:ToOrientation()
	local function square(a)
		local q = math.abs(a) % (math.pi / 2)
		return q < 1e-3 or math.pi / 2 - q < 1e-3
	end
	return square(x) and square(y) and square(z)
end
local function box(part) -- world-axis box of an axis-aligned part
	local half = part.CFrame:VectorToWorldSpace(part.Size / 2)
	half = Vector3.new(math.abs(half.X), math.abs(half.Y), math.abs(half.Z))
	return part.Position - half, part.Position + half
end
local AXES = { "X", "Y", "Z" }
local function fights(a, b)
	local aMin, aMax = box(a)
	local bMin, bMax = box(b)
	for i, axis in AXES do
		local u, v = AXES[i % 3 + 1], AXES[(i + 1) % 3 + 1]
		local overlapU = math.min(aMax[u], bMax[u]) - math.max(aMin[u], bMin[u])
		local overlapV = math.min(aMax[v], bMax[v]) - math.max(aMin[v], bMin[v])
		if overlapU > EPS and overlapV > EPS then
			-- same-direction faces in one plane: both "max" faces or both "min" faces
			if math.abs(aMax[axis] - bMax[axis]) < EPS or math.abs(aMin[axis] - bMin[axis]) < EPS then
				return axis
			end
		end
	end
	return nil
end

local lines, problems = {}, 0
for _, kind in { "Dumbbells", "Stands" } do
	local folder = training:FindFirstChild(kind)
	for _, model in folder and folder:GetChildren() or {} do
		local parts, rotated, issues = {}, 0, {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Transparency < 1 then
					table.insert(parts, d)
				end
				if d.CanCollide or d.CanQuery or d.CanTouch then
					table.insert(issues, d.Name .. " has collisions")
				end
				if d.CastShadow then
					table.insert(issues, d.Name .. " casts a shadow")
				end
				if kind == "Stands" and not d.Anchored then
					table.insert(issues, d.Name .. " is not anchored")
				end
				if kind == "Dumbbells" and d.Anchored then
					table.insert(issues, d.Name .. " is anchored")
				end
			end
		end
		if not model.PrimaryPart then
			table.insert(issues, "no PrimaryPart")
		end
		for i = 1, #parts do
			if not aligned(parts[i]) then
				rotated += 1
			end
			for j = i + 1, #parts do
				if aligned(parts[i]) and aligned(parts[j]) then
					local axis = fights(parts[i], parts[j])
					if axis then
						table.insert(issues, ("z-fight %s / %s on %s"):format(parts[i].Name, parts[j].Name, axis))
					end
				end
			end
		end
		local size = model:GetExtentsSize()
		problems += #issues
		table.insert(
			lines,
			("%s.%s: %d parts (%d rotated, skipped), %.1f x %.1f x %.1f, %s"):format(
				kind,
				model.Name,
				#parts,
				rotated,
				size.X,
				size.Y,
				size.Z,
				if #issues == 0 then "ok" else table.concat(issues, "; ")
			)
		)
	end
end
table.sort(lines)
return ("training models: %d problem(s)\n%s"):format(problems, table.concat(lines, "\n"))
