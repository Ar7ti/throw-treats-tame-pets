--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: BentTree / BentTreeSmall, krummholz flag trees bent downwind (+X) with rimed branch tiers.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.BlizzardRealm.<Name>.
local L = require(game:GetService("ServerStorage").MapKitLib)
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local kit = folder(folder(game.ServerStorage, "MapKit"), "BlizzardRealm")
local C = L.C
local P = {
	snow = C(242, 246, 252),
	rime = C(220, 230, 242),
	storm = C(140, 150, 168),
	slate = C(60, 68, 86),
	bark = C(74, 80, 96),
	pine = C(52, 74, 84),
	steel = C(90, 130, 180),
	ice = C(160, 200, 235),
	neon = C(90, 200, 255),
	wood = C(122, 112, 104),
	glass = C(36, 44, 62),
	tyre = C(34, 36, 42),
	white = C(230, 242, 255),
}
local function model(name, fn)
	local old = kit:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = L.model(kit, name, fn)
	L.zfix(m)
	return m
end
-- box / wedge at a CFrame
local function BC(sx, sy, sz, cf, col, f)
	return L.B(sx, sy, sz, cf.X, cf.Y, cf.Z, col, f, cf.Rotation)
end
local function WC(sx, sy, sz, cf, col, f)
	return L.W(sx, sy, sz, cf.X, cf.Y, cf.Z, col, f, cf.Rotation)
end

-- krummholz flag tree: trunk bent downwind (+X), branch tiers only on the lee side, rime on top of every tier
local function tree(name, scale, tiers)
	model(name, function()
		L.B(7 * scale, 1.2, 7 * scale, 0, 0.6, 0, P.snow)
		L.B(4.6 * scale, 1, 4.6 * scale, -0.6, 1.4, 0.4, P.rime, nil, L.R(0, 30, 0))
		local cf = CFrame.new(0, 0.4, 0)
		local joints = {}
		local segs = { { 6, 6 }, { 6, 10 }, { 5, 12 }, { 4, 14 } }
		for i, s in ipairs(segs) do
			local len, bend = s[1] * scale, s[2]
			cf = cf * CFrame.Angles(0, 0, math.rad(-bend))
			local w = (2 - 0.3 * i) * scale
			BC(w, len + 0.6, w, cf * CFrame.new(0, len / 2, 0), P.bark)
			if i <= 2 then
				BC(0.8 * scale, len * 0.8, w + 0.4, cf * CFrame.new(-w / 2 - 0.3 * scale, len / 2, 0), P.rime)
			end
			cf = cf * CFrame.new(0, len, 0)
			table.insert(joints, cf.Position)
		end
		for t = 1, tiers do
			local p = joints[#joints - tiers + t]
			local lb = (13 - 2.2 * t) * scale
			local base = CFrame.new(p) * L.R(0, 0, 6 + 3 * t) * CFrame.new(lb / 2 - 1, 0, 0)
			BC(lb, 2.4 * scale, 5.6 * scale, base, P.pine)
			BC(lb * 0.6, 1.6 * scale, 7 * scale, base * CFrame.new(-lb * 0.12, -0.3 * scale, 0), P.pine)
			BC(lb - 1.2, 1 * scale, 5 * scale, base * CFrame.new(-0.4, 1.65 * scale, 0), P.snow)
			BC(lb * 0.55, 0.8 * scale, 6.4 * scale, base * CFrame.new(-lb * 0.14, 0.85 * scale, 0), P.rime)
			-- rime feathers streaming off the tip
			WC(
				4.6 * scale,
				2 * scale,
				4 * scale,
				base * CFrame.new(lb / 2 + 2 * scale, 0.4, 0) * L.R(0, -90, 0),
				P.rime
			)
			-- icy fringe under the tier
			BC(lb * 0.7, 0.6, 4.4 * scale, base * CFrame.new(0.6, -1.45 * scale, 0), P.ice)
		end
	end)
end
tree("BentTree", 1, 3)
tree("BentTreeSmall", 0.75, 2)
return "BentTree ok"
