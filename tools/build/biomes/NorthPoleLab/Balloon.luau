--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit: WeatherBalloon (a big white weather balloon on a line with a radiosonde box, its lamp
-- a part Lamp; pivot on its ground anchor) and Snowcat (a tracked research snowcat with a cab, roof lamps and a plough;
-- pivot on the ground, front -Z).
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
model("WeatherBalloon", function()
	L.ball(5, 0, 20, 0, P.white, P.snow)
	L.B(1.2, 1.4, 1.2, 0, 13.6, 0, P.steel)
	L.B(0.2, 8, 0.2, 0, 9, 0, P.darksteel)
	L.B(1.8, 1.6, 1.2, 0, 4.4, 0, P.white)
	lamp(L.B(0.6, 0.6, 0.3, 0, 4.6, -0.7, P.neon, { neon = true }))
	L.B(0.2, 3.6, 0.2, 0, 1.8, 0, P.darksteel)
	L.B(2.4, 0.6, 2.4, 0, 0.3, 0, P.darksteel)
end)
model("Snowcat", function()
	for _, x in ipairs({ -3.6, 3.6 }) do
		L.B(2.6, 2.6, 14, x, 1.5, 0, P.black)
		for k = -2, 2 do
			L.B(2.8, 0.4, 1, x, 2.95, k * 2.8, P.darksteel)
		end
	end
	L.B(6, 2, 12, 0, 3.6, 0.4, P.green)
	L.B(7, 5, 6, 0, 7, -1.6, P.white)
	L.B(6.6, 2, 0.3, 0, 8, -4.75, P.glass, { glass = 0.25 })
	for _, x in ipairs({ -3.55, 3.55 }) do
		L.B(0.3, 2, 4.6, x, 8, -1.6, P.glass, { glass = 0.25 })
	end
	L.B(6, 3, 4, 0, 6, 4.4, P.steel)
	L.B(7.4, 0.6, 6.4, 0, 9.8, -1.6, P.green)
	lamp(L.B(1, 0.6, 1, -2.6, 10.4, -1.6, P.neon, { neon = true }))
	lamp(L.B(1, 0.6, 1, 2.6, 10.4, -1.6, P.neon, { neon = true }))
	-- plough
	L.B(10, 3, 1, 0, 1.8, -8.6, P.yellow, nil, L.R(-15, 0, 0))
	bar(0.6, V(-2, 2.4, -6.4), V(-2.5, 2, -8.2), P.darksteel)
	bar(0.6, V(2, 2.4, -6.4), V(2.5, 2, -8.2), P.darksteel)
end)
return "Balloon ok"
