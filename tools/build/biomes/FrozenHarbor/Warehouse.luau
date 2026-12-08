--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: WarehouseNavy / WarehouseWhite / WarehouseYellow, a big harbour boathouse (24 x 34,
-- gable to -Z) with lit windows (parts Window), a big door and a snowy roof.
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
local function shed(name, wall, trim)
	model(name, function()
		L.B(24, 18, 34, 0, 9, 0, wall)
		for _, x in ipairs({ -12, 12 }) do
			for _, z in ipairs({ -17, 17 }) do
				L.B(1, 18, 1, x, 9, z, trim)
			end
		end
		L.W(34, 8, 13, -6.5, 22, 0, P.deepnavy, nil, L.R(0, 90, 0))
		L.W(34, 8, 13, 6.5, 22, 0, P.deepnavy, nil, L.R(0, -90, 0))
		L.W(35, 8, 13.4, -6.7, 22.8, 0, P.white, nil, L.R(0, 90, 0))
		L.W(35, 8, 13.4, 6.7, 22.8, 0, P.white, nil, L.R(0, -90, 0))
		L.B(10, 12, 0.6, 0, 6, -17.2, P.darkwood)
		L.B(11, 1, 0.8, 0, 12.5, -17.3, trim)
		L.B(0.4, 12, 0.7, 0, 6, -17.4, trim)
		L.B(3, 3, 0.4, 0, 21, -17.2, P.neon, { neon = true }).Name = "Window"
		for _, z in ipairs({ -10, -2, 6, 14 }) do
			for s = -1, 1, 2 do
				L.B(0.4, 3, 3.4, s * 12.2, 12, z, P.neon, { neon = true }).Name = "Window"
			end
		end
	end)
end
shed("WarehouseNavy", P.navy, P.white)
shed("WarehouseWhite", P.white, P.navy)
shed("WarehouseYellow", P.yellow, P.white)
return "Warehouse ok"
