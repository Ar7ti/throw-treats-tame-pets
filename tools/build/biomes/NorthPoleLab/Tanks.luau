--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit: FuelTank (a horizontal octagonal fuel tank on sled skids with green bands, a hazard
-- band and a lamp: part Lamp) and LabCrates (white / green lab crates, barrels and a cable reel). Pivot on the ground.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.NorthPoleLab.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "NorthPoleLab")
local C = L.C
local P = {
	white = C(240, 244, 248),
	snow = C(236, 242, 248),
	steel = C(168, 180, 192),
	darksteel = C(84, 96, 110),
	black = C(36, 40, 48),
	green = C(52, 178, 104),
	yellow = C(250, 200, 40),
	red = C(222, 62, 62),
	glass = C(176, 226, 230),
	neon = C(48, 255, 110),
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
-- box at a CFrame
local function BC(sx, sy, sz, cf, col, f)
	return L.B(sx, sy, sz, cf.X, cf.Y, cf.Z, col, f, cf.Rotation)
end
-- a bar of thickness t from a to b
local function bar(t, a, b, col, f)
	return BC(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), col, f)
end
local function lamp(p)
	p.Name = "Lamp"
	return p
end
local V = Vector3.new
model("FuelTank", function()
	for _, x in ipairs({ -3.2, 3.2 }) do
		L.B(1.4, 0.8, 18, x, 0.4, 0, P.darksteel)
		L.W(1.4, 1.2, 1.6, x, 1, -9.6, P.darksteel)
	end
	for _, z in ipairs({ -6, 0, 6 }) do
		L.B(8, 1.6, 1.4, 0, 1.6, z, P.steel)
	end
	-- the octagonal shell along Z: two boxes turned 0 / 45 degrees
	L.B(7, 7, 16, 0, 6, 0, P.white)
	L.B(7, 7, 15.6, 0, 6, 0, P.white, nil, L.R(0, 0, 45))
	for _, z in ipairs({ -8.2, 8.2 }) do
		L.B(5.6, 5.6, 0.6, 0, 6, z, P.steel)
	end
	for _, z in ipairs({ -5, 5 }) do
		L.B(7.4, 7.4, 1.2, 0, 6, z, P.green)
	end
	L.B(7.2, 1.4, 4, 0, 9.2, 0, P.yellow)
	for k = -1, 1 do
		L.B(1.5, 0.3, 1, k * 2.2, 9.95, 0, P.black, nil, L.R(0, 35, 0))
	end
	L.B(1, 2.4, 1, 0, 10.8, 5.8, P.darksteel)
	lamp(L.B(2.8, 0.5, 2.8, 0, 12.1, 5.8, P.neon, { neon = true }))
end)
model("LabCrates", function()
	L.B(6, 5, 6, 0, 2.5, 0, P.white)
	L.B(6.2, 0.8, 6.2, 0, 4.2, 0, P.green)
	L.B(5, 4, 5, 0.6, 7, 0.4, P.steel, nil, L.R(0, 18, 0))
	L.B(4, 3.6, 4, -6, 1.8, 1.5, P.green, nil, L.R(0, -10, 0))
	L.B(4.2, 0.6, 4.2, -6, 3.3, 1.5, P.white, nil, L.R(0, -10, 0))
	for k, pos in ipairs({ V(5.6, 0, -2), V(6.2, 0, 2.4), V(-3, 0, -5) }) do
		local col = k == 2 and P.yellow or P.darksteel
		L.B(2.8, 4.4, 2.8, pos.X, 2.2, pos.Z, col)
		L.B(2.8, 4.2, 2.8, pos.X, 2.2, pos.Z, col, nil, L.R(0, 45, 0))
		L.B(3, 0.5, 3, pos.X, 3.4, pos.Z, P.white)
	end
	-- cable reel
	L.B(1, 5, 5, 3, 2.5, 6, P.darksteel)
	L.B(1, 5, 5, 3, 2.5, 6, P.darksteel, nil, L.R(45, 0, 0))
	L.B(3, 3, 3, 4.6, 2.5, 6, P.green)
	L.B(1, 5, 5, 6.2, 2.5, 6, P.darksteel)
end)
return "Tanks ok"
