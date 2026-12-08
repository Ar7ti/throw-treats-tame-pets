--# selene: allow(unused_variable)
-- Snow Carnival (zone 18) kit for the roller coaster: CoasterCar (the train cars on the straight track and the car
-- round the loop), CoasterPylon (the rail supports) and CoasterStation (the boarding house the train loops inside).
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.SnowCarnival.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "SnowCarnival")
local C = L.C
local P = {
	white = C(246, 244, 252),
	snow = C(236, 240, 252),
	purple = C(132, 76, 200),
	deep = C(70, 38, 116),
	pink = C(255, 112, 186),
	gold = C(255, 196, 64),
	mint = C(118, 226, 196),
	ice = C(166, 214, 246),
	navy = C(40, 46, 84),
	wood = C(150, 96, 70),
	skin = C(255, 214, 172),
	neon = C(255, 214, 120),
	neonPink = C(255, 110, 210),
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
local B = L.B
-- CoasterCar: a pink roller-coaster car (pivot on the rail under its centre, front -Z, ~5 x 5 x 7): navy chassis,
-- gold wheels, two purple seats, a gold nose with a glowing headlamp (part Lamp)
model("CoasterCar", function()
	B(4.4, 1, 6.6, 0, 1.3, 0, P.navy)
	B(4.6, 2.2, 5.6, 0, 2.9, 0.3, P.pink)
	L.W(4.6, 2.2, 1.4, 0, 2.9, -3.2, P.gold)
	B(4.8, 0.5, 5.8, 0, 4.1, 0.3, P.white)
	for _, z in ipairs({ -0.6, 2 }) do
		B(3.6, 1.8, 0.6, 0, 4.6, z, P.purple)
	end
	lamp(B(1.4, 0.8, 0.3, 0, 2.4, -3.95, P.neon, { neon = true }))
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			B(0.6, 1.2, 1.2, sx * 2.3, 0.6, sz * 2.4, P.gold)
		end
	end
end)
-- CoasterPylon: white twin legs with purple bands and gold braces carrying the rail 30 studs up (pivot on the ground)
model("CoasterPylon", function()
	for _, sx in ipairs({ -1, 1 }) do
		B(1.4, 30, 1.4, sx * 3, 15, 0, P.white)
		B(2.4, 1.4, 2.4, sx * 3, 0.7, 0, P.gold)
		for k = 1, 3 do
			B(1.6, 1, 1.6, sx * 3, k * 7.5, 0, P.purple)
		end
	end
	bar(0.7, V(-3, 6, 0), V(3, 13, 0), P.gold)
	bar(0.7, V(3, 15, 0), V(-3, 22, 0), P.gold)
	B(8, 1, 2, 0, 29.5, 0, P.gold)
end)
-- CoasterStation: the boarding house on stilts the train drives through (open at both Z ends; pivot on the ground,
-- the rail runs along Z at y 30)
model("CoasterStation", function()
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			B(2, 30, 2, sx * 8, 15, sz * 12, P.white)
		end
		B(1, 12, 26, sx * 8.5, 36, 0, P.purple)
		B(1.2, 1, 26, sx * 8.6, 33, 0, P.gold)
		B(0.4, 3, 20, sx * 9.1, 37, 0, P.neon, { neon = true }).Name = "Window"
	end
	B(18, 1.2, 26, 0, 29.4, 0, P.wood)
	B(19, 1.2, 27, 0, 42.6, 0, P.white)
	for i = 0, 5 do
		B(19.4, 1.4, 4.4, 0, 43.9 + (i % 2) * 0.05, -11 + i * 4.4, i % 2 == 0 and P.pink or P.white)
	end
	for _, sz in ipairs({ -1, 1 }) do
		B(18, 2.4, 1, 0, 40.8, sz * 13, P.pink)
		for k = -3, 3 do
			lamp(B(0.8, 0.8, 0.8, k * 2.6, 39.4, sz * 13.6, P.neon, { neon = true }))
		end
	end
end)
return "Coaster ok"
