--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: ToyBlockStack / ToyBlockTower, giant toy building blocks with a raised panel on every side (no letters).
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

local COLS =
	{ { P.red, P.yellow }, { P.green, P.white }, { P.yellow, P.red }, { P.blue, P.yellow }, { P.white, P.green } }
local function block(cf, s, k)
	local c = COLS[(k - 1) % #COLS + 1]
	BC(s, s, s, cf, c[1])
	BC(s * 0.72, s * 0.72, s + 0.5, cf, c[2])
	BC(s + 0.5, s * 0.72, s * 0.72, cf, c[2])
	BC(s * 0.3, s * 0.3, s + 0.8, cf * L.R(0, 0, 45), c[1])
	BC(s + 0.8, s * 0.3, s * 0.3, cf * L.R(45, 0, 0), c[1])
end
model("ToyBlockStack", function()
	block(CFrame.new(-4.4, 4, 0) * L.R(0, 8, 0), 8, 1)
	block(CFrame.new(4.4, 4, 0.6) * L.R(0, -6, 0), 8, 2)
	block(CFrame.new(0.2, 12.05, 0.3) * L.R(0, 20, 0), 8, 3)
end)
model("ToyBlockTower", function()
	for k = 0, 3 do
		block(CFrame.new(k % 2 == 0 and 0.3 or -0.3, 4 + k * 8.05, 0) * L.R(0, k * 17, 0), 8, k + 2)
	end
end)
return "ToyBlocks ok"
