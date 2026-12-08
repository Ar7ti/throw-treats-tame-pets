-- Serializer used to write tools/build/pets/Pets.luau: prints every instance of a DemoPets model as data rows
-- (only properties that differ from a fresh instance; Part CFrames relative to Root). Studio caps a result at ~100 KB,
-- so dump one model per call (edit the name list), then paste the rows into PETS in Pets.luau.
local RS = game:GetService("ReplicatedStorage")
local PROPS = {
	Part = {
		"Shape",
		"Size",
		"Color",
		"Material",
		"Transparency",
		"Reflectance",
		"TopSurface",
		"BottomSurface",
		"LeftSurface",
		"RightSurface",
		"FrontSurface",
		"BackSurface",
		"CastShadow",
		"CanCollide",
		"CanTouch",
		"CanQuery",
		"Massless",
		"Anchored",
		"Locked",
	},
	Motor6D = { "Part0", "Part1", "C0", "C1", "Enabled" },
	WeldConstraint = { "Part0", "Part1", "Enabled" },
	Attachment = { "CFrame", "Visible" },
	ObjectValue = { "Value" },
	PointLight = { "Color", "Brightness", "Range", "Shadows", "Enabled" },
	ParticleEmitter = {
		"Color",
		"Size",
		"Transparency",
		"Texture",
		"Lifetime",
		"Rate",
		"Speed",
		"SpreadAngle",
		"Rotation",
		"RotSpeed",
		"LightEmission",
		"LightInfluence",
		"Brightness",
		"ZOffset",
		"LockedToPart",
		"Enabled",
		"EmissionDirection",
		"Shape",
		"ShapeStyle",
		"ShapeInOut",
		"ShapePartial",
		"Acceleration",
		"Drag",
		"Orientation",
		"VelocityInheritance",
		"Squash",
		"TimeScale",
		"FlipbookLayout",
		"FlipbookMode",
		"FlipbookFramerate",
		"FlipbookStartRandom",
		"WindAffectsDrag",
	},
	AnimationController = {},
	Animator = {},
}
local function num(x)
	local s = string.format("%.4f", x)
	s = s:gsub("0+$", ""):gsub("%.$", "")
	if s == "-0" then
		s = "0"
	end
	return s
end
local function enc(v, idx)
	local t = typeof(v)
	if t == "number" then
		return num(v)
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "Vector3" then
		return "V(" .. num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z) .. ")"
	elseif t == "Vector2" then
		return "V2(" .. num(v.X) .. "," .. num(v.Y) .. ")"
	elseif t == "CFrame" then
		local c = { v:GetComponents() }
		local s = {}
		for i, x in c do
			s[i] = (i <= 3) and num(x) or string.format("%.5f", x):gsub("0+$", ""):gsub("%.$", ""):gsub("^%-0$", "0")
		end
		return "C(" .. table.concat(s, ",") .. ")"
	elseif t == "Color3" then
		return 'H"' .. v:ToHex() .. '"'
	elseif t == "EnumItem" then
		return 'E("' .. tostring(v.EnumType) .. '","' .. v.Name .. '")'
	elseif t == "NumberRange" then
		return "NR(" .. num(v.Min) .. "," .. num(v.Max) .. ")"
	elseif t == "NumberSequence" then
		local s = {}
		for _, k in v.Keypoints do
			table.insert(s, num(k.Time) .. "," .. num(k.Value) .. "," .. num(k.Envelope))
		end
		return "NS{" .. table.concat(s, ",") .. "}"
	elseif t == "ColorSequence" then
		local s = {}
		for _, k in v.Keypoints do
			table.insert(s, num(k.Time) .. ',"' .. k.Value:ToHex() .. '"')
		end
		return "CS{" .. table.concat(s, ",") .. "}"
	elseif t == "Instance" then
		return "R(" .. assert(idx[v], "ref outside model " .. v:GetFullName()) .. ")"
	elseif t == "nil" then
		return "nil"
	end
	error("unsupported " .. t)
end
local out = {}
for _, name in { "FrostFox_Studs", "GlacierShark", "ScarfPenguin" } do
	local m = (RS:FindFirstChild("DemoPets") or game:GetService("ServerStorage").ParkedByPetsBuild.DemoPets)[name]
	local root = m.PrimaryPart
	local list = { m }
	local idx = { [m] = 1 }
	for _, d in m:GetDescendants() do
		if not d:IsA("ObjectValue") then
			table.insert(list, d)
			idx[d] = #list
		end
	end
	local lines = {}
	for i, inst in list do
		local cls = inst.ClassName
		local props = {}
		if i > 1 then
			local plist = assert(PROPS[cls], "no props for " .. cls)
			local def = Instance.new(cls)
			for _, p in plist do
				local v = inst[p]
				local dv = def[p]
				if typeof(v) == "Instance" or v ~= dv then
					table.insert(props, p .. "=" .. enc(v, idx))
				end
			end
			def:Destroy()
			if inst:IsA("BasePart") then
				table.insert(props, "CFrame=" .. enc(root.CFrame:ToObjectSpace(inst.CFrame)))
			end
		end
		local attrs = {}
		for k, v in inst:GetAttributes() do
			table.insert(attrs, k .. "=" .. enc(v, idx))
		end
		if #attrs > 0 then
			table.insert(props, "Attr={" .. table.concat(attrs, ",") .. "}")
		end
		table.insert(
			lines,
			string.format(
				'\t\t{ "%s", %q, %d, { %s } },',
				cls,
				inst.Name,
				i == 1 and 0 or idx[inst.Parent],
				table.concat(props, ", ")
			)
		)
	end
	local cf, size = m:GetBoundingBox()
	table.insert(
		out,
		string.format(
			"@@%s|%s|%s|%d|%s|%s\n%s",
			name,
			num(m:GetScale()),
			tostring(m.PrimaryPart.Name),
			#list,
			enc(size),
			enc(root.CFrame:ToObjectSpace(cf)),
			table.concat(lines, "\n")
		)
	)
end
return table.concat(out, "\n")
