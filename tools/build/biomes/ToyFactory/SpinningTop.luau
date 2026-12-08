--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: SpinningTop, a giant striped toy top on its tip (pivot = the tip; the client spins it, tag StormSpin).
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

local function layer(s, h, y, col, col2)
	L.B(s, h, s, 0, y, 0, col)
	L.B(s, h + 0.02, s, 0, y, 0, col2 or col, nil, L.R(0, 45, 0))
end
local function top(name, a, b)
	model(name, function()
		layer(1.2, 1.2, 0.6, P.black)
		layer(3.4, 1.4, 1.9, a, b)
		layer(6.2, 1.6, 3.4, b, a)
		layer(9.4, 2.4, 5.4, a, b)
		layer(6.6, 1.4, 7.3, b, a)
		L.B(1.4, 4.4, 1.4, 0, 10.2, 0, P.gold)
		L.B(2.2, 0.8, 2.2, 0, 12.6, 0, a)
	end)
end
top("SpinningTop", P.red, P.yellow)
top("SpinningTopGreen", P.green, P.white)
return "SpinningTop ok"
