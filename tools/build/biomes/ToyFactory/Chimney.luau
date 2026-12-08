--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: Chimney, a candy-striped factory smoke stack (8 x 8, 40 tall) with a cap; Build hangs steam on some.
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

model("Chimney", function()
	L.B(10, 3, 10, 0, 1.5, 0, P.darkred)
	for k = 0, 6 do
		L.B(8, 5, 8, 0, 3 + k * 5 + 2.5, 0, k % 2 == 0 and P.red or P.white)
	end
	L.B(10, 2, 10, 0, 39, 0, P.black)
	L.B(8.6, 1, 8.6, 0, 40.5, 0, P.darkred)
	local top = L.B(1, 1, 1, 0, 42, 0, P.white)
	top.Name = "SteamFrom"
	top.Transparency = 1
end)
return "Chimney ok"
