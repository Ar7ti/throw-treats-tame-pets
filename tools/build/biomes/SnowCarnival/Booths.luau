--# selene: allow(unused_variable)
-- Snow Carnival (zone 18) kit for the midway: TicketBooth (a striped booth with a lit window and a stacked dome with a
-- glowing star), GameStall (a ring-toss stall with a striped awning, prize plushies and bottles) and CandyCart (a
-- cotton-candy cart with a striped umbrella). Pivots on the ground, front -Z.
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
-- TicketBooth: a striped booth with a lit window, a counter, a pink awning and a stacked dome with a glowing star
model("TicketBooth", function()
	B(9, 1, 9, 0, 0.5, 0, P.gold)
	B(8, 7, 8, 0, 4.5, 0, P.white)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			B(1.6, 7, 1.6, sx * 3.8, 4.5, sz * 3.8, P.purple)
			lamp(B(0.9, 0.9, 0.9, sx * 4.6, 8.6, sz * 4.6, P.neon, { neon = true }))
		end
	end
	B(5, 3.6, 0.4, 0, 5.2, -4.1, P.purple)
	B(4.2, 2.8, 0.3, 0, 5.2, -4.25, P.neon, { neon = true }).Name = "Window"
	B(6, 0.6, 1.6, 0, 3.4, -4.7, P.gold)
	B(6.4, 0.6, 2, 0, 7.3, -4.9, P.pink, nil, L.R(-18, 0, 0))
	B(9.4, 1, 9.4, 0, 8.5, 0, P.pink)
	B(7, 1.4, 7, 0, 9.7, 0, P.purple)
	B(5, 1.4, 5, 0, 11.1, 0, P.white)
	B(3, 1.2, 3, 0, 12.4, 0, P.purple)
	B(1, 2, 1, 0, 14, 0, P.gold)
	lamp(B(1.5, 1.5, 0.6, 0, 15.6, 0, P.neon, { neon = true }, L.R(0, 0, 45)))
end)
-- GameStall: a ring-toss stall: counter with stripes, a striped awning, prize plushies on a shelf, bottles, lamps
model("GameStall", function()
	B(16, 0.8, 8, 0, 0.4, 0, P.wood)
	B(16, 8, 0.8, 0, 4.8, 3.6, P.purple)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			B(1, 9.4, 1, sx * 7.5, 5.1, sz * 3.5, P.white)
		end
	end
	B(16, 3, 1.6, 0, 2.3, -3.2, P.white)
	for _, x in ipairs({ -6, -2, 2, 6 }) do
		B(2, 3, 0.2, x, 2.3, -4.05, P.pink, { face = true })
	end
	for i = 0, 7 do
		B(2, 0.5, 5.4, -7 + i * 2, 10.2, -1.4, i % 2 == 0 and P.white or P.pink, nil, L.R(-18, 0, 0))
		B(2, 0.9, 0.4, -7 + i * 2, 8.9, -4.1, i % 2 == 0 and P.pink or P.white)
	end
	B(14, 0.5, 1.4, 0, 6, 2.6, P.gold)
	for i, col in ipairs({ P.pink, P.mint, P.ice, P.gold, P.purple }) do
		local x = -6 + (i - 1) * 3
		B(1.8, 1.8, 1.4, x, 7.15, 2.6, col)
	end
	for i, p in ipairs({ { -1.2, 0 }, { 0, 0 }, { 1.2, 0 }, { -0.6, 1 }, { 0.6, 1 }, { 0, 2 } }) do
		B(0.7, 1.4, 0.7, 4 + p[1], 4.5 + p[2] * 1.45, -3.2, i % 2 == 0 and P.mint or P.ice)
	end
	for _, x in ipairs({ -4, 4 }) do
		B(0.3, 1.4, 0.3, x, 9.1, -2.6, P.navy)
		lamp(B(1, 1, 1, x, 7.9, -2.6, P.neon, { neon = true }))
	end
end)
-- CandyCart: a pink cotton-candy cart on wheels with a striped umbrella and two big puffs
model("CandyCart", function()
	B(6, 3, 3.6, 0, 2.9, 0, P.pink)
	B(6.2, 0.8, 3.8, 0, 2.6, 0, P.white)
	B(6.4, 0.5, 4, 0, 4.6, 0, P.gold)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			B(0.6, 2.4, 2.4, sx * 2.2, 1.2, sz * 1.95, P.navy, nil, L.R(45, 0, 0))
			B(0.7, 0.8, 0.8, sx * 2.2, 1.2, sz * 1.95, P.gold)
		end
	end
	bar(0.4, V(3, 3.6, 0), V(5, 3.6, 0), P.gold)
	B(0.4, 7, 0.4, -2.2, 8.1, 0, P.white)
	B(6.4, 0.5, 6.4, -2.2, 11.6, 0, P.pink)
	B(6.4, 0.5, 6.4, -2.2, 11.65, 0, P.white, nil, L.R(0, 45, 0))
	B(4, 0.6, 4, -2.2, 12.1, 0, P.pink, nil, L.R(0, 22.5, 0))
	B(0.8, 0.8, 0.8, -2.2, 12.7, 0, P.gold)
	L.ball(1.3, 1.2, 6.8, 0, P.pink, C(255, 160, 214))
	L.ball(0.9, 2.8, 6, 0.6, P.mint, C(170, 240, 220))
	B(0.3, 2, 0.3, 1.2, 5.4, 0, P.white)
	B(0.3, 1.6, 0.3, 2.8, 5.0, 0.6, P.white)
end)
return "Booths ok"
