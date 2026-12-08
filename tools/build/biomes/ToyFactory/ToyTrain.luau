--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: ToyTrain pieces: Loco (steam locomotive, front -Z), Wagon (open wagon with presents), TrainTunnel (a giant gift box the track runs through, 60 long).
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.ToyFactory.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "ToyFactory")
local C = L.C
local P = {
	red = C(214, 50, 54),
	darkred = C(158, 32, 42),
	green = C(38, 140, 82),
	darkgreen = C(28, 96, 60),
	yellow = C(252, 202, 44),
	gold = C(232, 172, 46),
	wood = C(206, 156, 100),
	white = C(246, 240, 228),
	black = C(44, 44, 54),
	steel = C(128, 136, 150),
	blue = C(60, 124, 220),
	glass = C(255, 228, 150),
	neon = C(255, 212, 96),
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

local function wheel(x, z, d)
	L.B(1, d, d, x, d / 2, z, P.black)
	L.B(1.02, d, d, x, d / 2, z, P.red, nil, L.R(45, 0, 0))
end
model("Loco", function()
	L.B(7, 1.4, 18, 0, 2.6, 0, P.black)
	for _, z in ipairs({ -5.5, 0, 5.5 }) do
		for _, x in ipairs({ -3.4, 3.4 }) do
			wheel(x, z, z == 5.5 and 4 or 3.4)
		end
	end
	-- boiler (octagon) with gold bands
	L.B(5.6, 5.6, 11, 0, 6.3, -3, P.green)
	L.B(5.6, 5.6, 11.02, 0, 6.3, -3, P.green, nil, L.R(0, 0, 45))
	for _, z in ipairs({ -7, -2 }) do
		L.B(6.4, 6.4, 0.8, 0, 6.3, z, P.gold)
	end
	L.B(4.4, 4.4, 0.6, 0, 6.3, -8.7, P.black)
	local lamp = L.B(1.6, 1.6, 0.6, 0, 9.2, -8.9, P.neon, { neon = true })
	lamp.Name = "Headlamp"
	-- chimney + dome
	L.B(1.8, 3.4, 1.8, 0, 10.6, -6.4, P.black)
	L.B(3, 1.2, 3, 0, 12.8, -6.4, P.black)
	local smoke = L.B(1, 1, 1, 0, 13.6, -6.4, P.white)
	smoke.Name = "Smoke"
	smoke.Transparency = 1
	L.B(2.4, 1.6, 2.4, 0, 9.6, -2, P.yellow)
	-- cab
	L.B(7, 6.4, 6, 0, 6.5, 5.6, P.red)
	L.B(7.6, 1, 7, 0, 10.2, 5.6, P.darkred)
	for _, x in ipairs({ -3.52, 3.52 }) do
		L.B(0.1, 2.4, 3, x, 7.6, 5.4, P.glass, { face = true })
	end
	-- cow-catcher
	L.W(7, 2.4, 2.6, 0, 2.4, -10.2, P.red)
end)
model("Wagon", function()
	L.B(6.4, 1.2, 11, 0, 2.4, 0, P.black)
	for _, z in ipairs({ -3.4, 3.4 }) do
		for _, x in ipairs({ -3.1, 3.1 }) do
			wheel(x, z, 3)
		end
	end
	L.B(6.4, 0.6, 11, 0, 3.3, 0, P.wood)
	for _, x in ipairs({ -3, 3 }) do
		L.B(0.5, 3, 11, x, 5, 0, P.yellow)
	end
	for _, z in ipairs({ -5.3, 5.3 }) do
		L.B(5.5, 3, 0.5, 0, 5, z, P.yellow)
	end
	L.B(3.6, 3.6, 3.6, -1, 5.4, -2.4, P.red)
	L.B(3.8, 3.8, 0.8, -1, 5.4, -2.4, P.yellow)
	L.B(3.2, 3.2, 3.2, 1, 5.2, 2.6, P.green, nil, L.R(0, 20, 0))
	L.B(0.8, 3.4, 3.4, 1, 5.2, 2.6, P.red, nil, L.R(0, 20, 0))
end)
model("TrainTunnel", function()
	L.B(22, 20, 60, 0, 10, 0, P.red)
	L.B(22.4, 20.4, 4, 0, 10, 0, P.yellow)
	L.B(4, 20.4, 60.4, 0, 10, 0, P.yellow)
	for _, z in ipairs({ -30.05, 30.05 }) do
		L.B(11, 13, 0.4, 0, 6.5, z, P.black, { face = true })
		L.B(13, 1.4, 0.8, 0, 13.6, z, P.gold)
	end
	-- the bow on top
	L.B(9, 4, 4, -4, 22, 0, P.yellow, nil, L.R(0, 0, 30))
	L.B(9, 4, 4, 4, 22, 0, P.yellow, nil, L.R(0, 0, -30))
	L.B(4.4, 4.4, 4.4, 0, 21.4, 0, P.gold)
end)
return "ToyTrain ok"
