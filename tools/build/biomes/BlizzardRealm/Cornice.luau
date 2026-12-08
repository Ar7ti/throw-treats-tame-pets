--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: Cornice, a 60-stud wall-top snow cornice with icicles and sastrugi ridges.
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

-- wall-top cornice, 60 studs along Z. Origin = the inner wall top edge on the lane side; the wall top lies toward
-- +X, the lane toward -X: a snow cornice hangs over the edge with icicles, sastrugi ridges on the top.
model("Cornice", function()
	L.B(5, 1.8, 60, -0.3, 0.9, 0, P.snow)
	for k, z in ipairs({ -21, 0, 21 }) do
		local h = 3 + (k % 2) * 1.6
		L.B(1.4, h, 1.4, -2.2, -h / 2 + 0.05, z, P.ice)
		L.B(0.7, 1.8, 0.7, -2.2, -h - 0.85, z, k == 2 and P.neon or P.white, k == 2 and { neon = true } or nil)
	end
	-- sastrugi: wind-carved ridges on the wall top, all pointing downwind (+X)
	for _, r in ipairs({ { 12, -14, 10 }, { 18, 12, -8 } }) do
		L.W(3, 1.6, 9, r[1], 0.8, r[2], P.snow, nil, L.R(0, -90 + r[3], 0))
	end
end)
return "Cornice ok"
