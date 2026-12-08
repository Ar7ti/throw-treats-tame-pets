--# selene: allow(unused_variable)
-- Snow Carnival (zone 18) kit of small props: LampPost (a candy-striped lamp post, part Lamp pulsed by the client),
-- SkaterPink / SkaterMint / SkaterPurple (brick skaters carried round the rink: tag StormOrbit), BalloonBunch (balloons
-- on strings, bobbed: tag StormBob), IceSwan / IceStar (glassy ice sculptures on snow plinths). Pivots at the feet.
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
-- LampPost: a candy-striped pole with a gold collar and a glowing globe (part Lamp)
model("LampPost", function()
	B(2.4, 1, 2.4, 0, 0.5, 0, P.gold)
	B(1, 12, 1, 0, 7, 0, P.white)
	for k = 0, 2 do
		B(1.2, 1, 1.2, 0, 3 + k * 3.8, 0, P.purple, nil, L.R(0, 45 * (k % 2), 0))
	end
	B(1.6, 0.6, 1.6, 0, 13.3, 0, P.gold)
	lamp(B(2, 2, 2, 0, 14.6, 0, P.neon, { neon = true }, L.R(0, 45, 0)))
	B(1.4, 0.6, 1.4, 0, 15.9, 0, P.purple)
	B(0.5, 0.8, 0.5, 0, 16.6, 0, P.gold)
end)
-- Skater: a little brick figure gliding with its arms out (beanie + pompom, scarf), three colour variants; pivot at
-- the blades, front -Z
local VARIANTS = {
	SkaterPink = { P.pink, P.white, P.purple },
	SkaterMint = { P.mint, P.purple, P.pink },
	SkaterPurple = { P.purple, P.gold, P.ice },
}
for name, cols in pairs(VARIANTS) do
	model(name, function()
		for _, sx in ipairs({ -1, 1 }) do
			B(0.7, 1.8, 0.7, sx * 0.45, 1.35, 0, P.navy)
			B(0.7, 0.5, 1.4, sx * 0.45, 0.45, -0.2, P.white)
			B(0.2, 0.2, 1.8, sx * 0.45, 0.1, -0.2, P.ice, { face = true })
		end
		B(1.8, 2, 1.1, 0, 3.2, 0, cols[1])
		B(4.2, 0.55, 0.55, 0, 3.7, 0.1, cols[1])
		B(0.6, 0.6, 0.6, -2.3, 3.7, 0.1, cols[2])
		B(0.6, 0.6, 0.6, 2.3, 3.7, 0.1, cols[2])
		B(1.5, 0.5, 1.25, 0, 4.4, 0, cols[2])
		B(0.5, 1.2, 0.3, 0.4, 3.8, -0.6, cols[2])
		B(1.2, 1.2, 1.2, 0, 5.2, 0, P.skin)
		B(1.3, 0.7, 1.3, 0, 6.0, 0, cols[3])
		B(0.6, 0.6, 0.6, 0, 6.6, 0, P.white)
	end)
end
-- BalloonBunch: five round balloons on strings from a gold weight (pivot = the weight), bobbed by the client
model("BalloonBunch", function()
	B(1.4, 1, 1.4, 0, 0.5, 0, P.gold)
	for i, col in ipairs({ P.pink, P.mint, P.gold, P.ice, P.purple }) do
		local a = math.rad(i * 72)
		local top = V(2.2 * math.cos(a), 9 + (i % 2) * 1.6, 2.2 * math.sin(a))
		B(2.2, 2.6, 2.2, top.X, top.Y, top.Z, col)
		B(1.6, 3, 1.6, top.X, top.Y, top.Z, col, nil, L.R(0, 45, 0))
		B(0.6, 0.5, 0.6, top.X, top.Y - 1.6, top.Z, col)
		bar(0.12, V(0, 1, 0), top - V(0, 1.8, 0), P.white, { face = true })
	end
end)
-- IceSwan: a glassy ice swan on a snow plinth with a gold rim; IceStar: a big ice star on a plinth
local ICE = { glass = 0.25 }
local function plinth()
	B(6, 2, 6, 0, 1, 0, P.snow)
	B(6.4, 0.5, 6.4, 0, 2.2, 0, P.gold)
end
model("IceSwan", function()
	plinth()
	B(3, 2.4, 5, 0, 3.9, 0.4, P.ice, ICE)
	B(3.4, 1.4, 4, 0, 3.5, 0.6, P.ice, ICE)
	for _, sx in ipairs({ -1, 1 }) do
		L.W(0.8, 2.2, 4, sx * 1.8, 5.1, 0.8, P.ice, ICE, L.R(0, 180, sx * -20))
	end
	bar(1, V(0, 4.5, -1.6), V(0, 8, -2.2), P.ice, ICE)
	bar(1, V(0, 8, -2.2), V(0, 8.6, -3.2), P.ice, ICE)
	B(0.6, 0.6, 1, 0, 8.4, -3.9, P.gold)
	B(1.6, 0.8, 1.2, 0, 5.2, 2.8, P.ice, ICE, L.R(30, 0, 0))
end)
model("IceStar", function()
	plinth()
	for k = 0, 4 do
		local cf = CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(k * 72)) * CFrame.new(0, 2.2, 0)
		BC(1.6, 4.4, 1.2, cf, P.ice, ICE)
	end
	B(2.6, 2.6, 1.6, 0, 8, 0, P.ice, ICE, L.R(0, 0, 45))
	B(1, 3, 1, 0, 3.9, 0, P.ice, ICE)
end)
return "Decor ok"
