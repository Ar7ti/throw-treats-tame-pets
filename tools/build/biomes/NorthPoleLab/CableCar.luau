--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit for the cable car on the left outer wall top: Gondola (a white cabin with a green band
-- and glass windows hanging from its grip; pivot = the grip on the cable, front -Z), CableStation (the terminal house
-- the gondolas drive into, open at both Z ends; pivot on the ground) and Pylon (an A-frame tower carrying the cable
-- 30 studs up; pivot on the ground).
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
local CABLE = 30
model("Gondola", function()
	L.B(1.2, 1.2, 3, 0, 0, 0, P.darksteel)
	L.B(0.6, 5, 0.6, 0, -2.8, 0, P.darksteel)
	L.B(3, 0.6, 3, 0, -5.4, 0, P.steel)
	L.B(7, 6, 9, 0, -9, 0, P.white)
	L.B(7.2, 1, 9.2, 0, -11.6, 0, P.green)
	L.B(6.4, 0.8, 8.4, 0, -5.8, 0, P.steel)
	for _, x in ipairs({ -3.55, 3.55 }) do
		L.B(0.3, 2.6, 7.4, x, -8.6, 0, P.glass, { glass = 0.3 })
	end
	L.B(5.4, 2.6, 0.3, 0, -8.6, -4.55, P.glass, { glass = 0.3 })
	lamp(L.B(1, 0.6, 0.4, 0, -10.6, -4.7, P.neon, { neon = true }))
end)
model("CableStation", function()
	for _, x in ipairs({ -8, 8 }) do
		L.B(2, CABLE + 4, 18, x, (CABLE + 4) / 2, 0, P.white)
		L.B(0.4, 2, 14, x * 1.13, CABLE - 6, 0, P.neon, { neon = true }).Name = "Window"
	end
	L.B(18, 4, 18, 0, CABLE + 6, 0, P.white)
	L.B(18.6, 1, 18.6, 0, CABLE + 8.4, 0, P.green)
	L.W(18, 3, 9, 0, CABLE + 10.4, -4.5, P.snow)
	L.W(18, 3, 9, 0, CABLE + 10.4, 4.5, P.snow, nil, L.R(0, 180, 0))
	-- the bull wheel housing, the floor, the drive
	L.B(14, 1, 14, 0, CABLE + 3.4, 0, P.darksteel)
	L.B(16, 1, 18, 0, 0.5, 0, P.darksteel)
	L.B(6, 10, 6, 0, 5, 4, P.steel)
	lamp(L.B(1.2, 1.2, 1.2, 0, CABLE + 13, 0, P.red, { neon = true }))
end)
model("Pylon", function()
	for _, x in ipairs({ -4, 4 }) do
		bar(1.2, V(x * 1.8, 0, 0), V(x * 0.4, CABLE + 2, 0), P.white)
	end
	for _, y in ipairs({ 8, 18 }) do
		local w = 7.2 - 5.6 * y / (CABLE + 2)
		L.B(w * 2, 0.8, 0.8, 0, y, 0, P.steel)
	end
	L.B(6, 1.2, 1.2, 0, CABLE + 2, 0, P.darksteel)
	L.B(1.6, 1.6, 4, 0, CABLE + 1.2, 0, P.green)
	lamp(L.B(0.8, 0.8, 0.8, 2.8, CABLE + 3, 0, P.neon, { neon = true }))
end)
return "CableCar ok"
