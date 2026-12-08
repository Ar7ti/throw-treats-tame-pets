--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: BuoyYellow / BuoyRed, a navigation buoy frozen into an ice floe with a lantern on top
-- (part Lamp); pivot on the ice (rocked by StormSwing).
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
local function buoy(name, col)
	model(name, function()
		L.B(7, 0.6, 7, 0, 0.3, 0, P.ice)
		L.B(6, 0.6, 6, 0, 0.35, 0, P.ice, nil, L.R(0, 45, 0))
		L.B(4, 0.7, 4, 0, 0.9, 0, P.white, nil, L.R(0, 20, 0))
		L.B(3.4, 4, 3.4, 0, 3, 0, col)
		L.B(3.6, 1, 3.6, 0, 3.4, 0, P.deepnavy)
		L.B(2.6, 1.4, 2.6, 0, 5.7, 0, col)
		for _, x in ipairs({ -0.8, 0.8 }) do
			for _, z in ipairs({ -0.8, 0.8 }) do
				L.B(0.3, 2.2, 0.3, x, 7.5, z, P.black)
			end
		end
		lamp(L.B(1.2, 1.6, 1.2, 0, 7.4, 0, P.neon, { neon = true }))
		L.B(2, 0.5, 2, 0, 8.8, 0, P.black)
		L.B(0.5, 1, 0.5, 0, 9.5, 0, col)
	end)
end
buoy("BuoyYellow", P.yellow)
buoy("BuoyRed", P.red)
return "Buoy ok"
