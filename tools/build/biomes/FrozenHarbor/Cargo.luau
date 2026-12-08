--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: CargoPile (crates, barrels and a fish crate on the quay) and Anchor (a giant navy
-- anchor frozen into the ice).
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.FrozenHarbor.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "FrozenHarbor")
local C = L.C
local P = {
	navy = C(34, 58, 108),
	deepnavy = C(22, 34, 70),
	stone = C(58, 74, 110),
	white = C(244, 247, 252),
	ice = C(190, 224, 246),
	yellow = C(255, 198, 58),
	wood = C(152, 112, 78),
	darkwood = C(104, 74, 54),
	red = C(206, 60, 58),
	black = C(36, 38, 50),
	grey = C(150, 158, 176),
	rope = C(214, 186, 132),
	neon = C(255, 214, 110),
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
-- a bar of thickness t from a to b
local function bar(t, a, b, col, f)
	return BC(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), col, f)
end
local function lamp(p)
	p.Name = "Lamp"
	return p
end
model("CargoPile", function()
	local function crate(cf)
		BC(4, 4, 4, cf, P.wood)
		BC(4.1, 0.6, 4.1, cf * CFrame.new(0, 1.2, 0), P.darkwood)
		BC(4.1, 0.6, 4.1, cf * CFrame.new(0, -1.2, 0), P.darkwood)
	end
	crate(CFrame.new(0, 2, 0) * L.R(0, 10, 0))
	crate(CFrame.new(4.4, 2, 1) * L.R(0, -14, 0))
	crate(CFrame.new(1.8, 6, 0.6) * L.R(0, 30, 0))
	L.B(4.3, 0.7, 4.3, 1.8, 8.35, 0.6, P.white, nil, L.R(0, 30, 0))
	for _, b in ipairs({ { -4, 2 }, { -4.6, -2.2 } }) do
		L.B(3, 4.4, 3, b[1], 2.2, b[2], P.navy)
		L.B(3, 4.4, 3, b[1], 2.2, b[2], P.navy, nil, L.R(0, 45, 0))
		L.B(3.3, 0.5, 3.3, b[1], 3.4, b[2], P.yellow)
		L.B(2.2, 0.5, 2.2, b[1], 4.6, b[2], P.white)
	end
	L.B(4, 1.4, 3, 1, 0.7, -4.4, P.wood)
	for k = 0, 2 do
		L.B(0.9, 0.5, 2.4, -0.2 + k * 1.2, 1.6, -4.4, k == 1 and P.grey or P.navy)
	end
end)
model("Anchor", function()
	L.B(5, 0.6, 5, 0, 0.3, 0, P.ice)
	L.B(1.6, 14, 1.6, 0, 7, 0, P.deepnavy)
	L.B(9, 1.2, 1.2, 0, 12.6, 0, P.deepnavy)
	L.B(2.6, 2.6, 0.8, 0, 15.2, 0, P.deepnavy)
	L.B(1.2, 1.2, 0.9, 0, 15.2, 0, P.yellow)
	for s = -1, 1, 2 do
		L.B(6, 1.4, 1.4, s * 2.6, 2.6, 0, P.deepnavy, nil, L.R(0, 0, s * 35))
		L.W(1.4, 2.6, 2.4, s * 5.2, 5.2, 0, P.deepnavy, nil, L.R(0, s * 90, 0))
	end
	L.B(10, 0.5, 0.4, 0, 13.4, 0.8, P.rope)
	L.B(1.8, 0.6, 1.8, 0, 14.1, 0, P.white)
end)
return "Cargo ok"
