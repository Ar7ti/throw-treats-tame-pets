--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: ChaserTruck, an armoured storm-intercept truck with a roof radar dish.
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

-- armoured storm-intercept truck (front = -Z): octagon wheels, sloped armour, roof radar dish, blue light bar
model("ChaserTruck", function()
	for _, w in ipairs({ { -4.4, -6 }, { 4.4, -6 }, { -4.4, 6 }, { 4.4, 6 } }) do
		L.B(1.8, 4, 4, w[1], 2, w[2], P.tyre)
		L.B(1.8, 4, 4, w[1], 2, w[2], P.tyre, nil, L.R(45, 0, 0))
		L.B(2, 1.6, 1.6, w[1], 2, w[2], P.steel)
	end
	L.B(8, 1.4, 20, 0, 3, 0, P.slate)
	L.B(8.6, 3.4, 15, 0, 5.4, 1.5, P.steel)
	L.W(8.6, 3.4, 4, 0, 5.4, -8, P.steel)
	-- cabin + glass
	L.B(8, 3.6, 8, 0, 8.9, 1.8, P.steel)
	L.W(8, 3.6, 3, 0, 8.9, -3.7, P.glass)
	L.B(8.2, 1.6, 5.4, 0, 9.4, 1.8, P.glass)
	-- cargo box + armour skirts
	L.B(8.6, 3.8, 4.4, 0, 9, 7.2, P.slate)
	for _, x in ipairs({ -4.45, 4.45 }) do
		L.B(0.5, 1.6, 9, x, 3.9, 0, P.slate)
	end
	-- snow on the roof and hood
	L.B(7.4, 0.6, 7.2, 0, 11, 1.8, P.snow)
	L.B(7.8, 0.6, 4, 0, 11.2, 7.2, P.snow)
	L.W(7.6, 1, 2.6, 0, 7.6, -6.6, P.snow)
	-- light bar + headlights
	L.B(5.6, 0.7, 1, 0, 11.65, -1.4, P.neon, { neon = true })
	for _, x in ipairs({ -2.8, 2.8 }) do
		L.B(1.8, 0.9, 0.3, x, 3, -10.15, P.white, { neon = true })
	end
	-- radar dish on a mast (dish = two crossed squares tilted back)
	L.B(0.9, 3.4, 0.9, 0, 12.9, 6.8, P.steel)
	local dish = CFrame.new(0, 15.3, 6.6) * L.R(-35, 0, 0)
	BC(6, 0.5, 6, dish, P.white)
	BC(6, 0.5, 6, dish * CFrame.new(0, 0.02, 0) * L.R(0, 45, 0), P.white)
	BC(0.5, 2.6, 0.5, dish * CFrame.new(0, 1.4, 0), P.slate)
	BC(1, 0.8, 1, dish * CFrame.new(0, 2.8, 0), P.neon, { neon = true })
end)
return "ChaserTruck ok"
