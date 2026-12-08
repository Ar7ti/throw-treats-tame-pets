--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: Conveyor, a 40-stud belt section (along Z, belt top 3.7 above the floor) with yellow rails and rollers.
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

model("Conveyor", function()
	for _, z in ipairs({ -16, 0, 16 }) do
		for _, x in ipairs({ -2.4, 2.4 }) do
			L.B(0.8, 2.4, 0.8, x, 1.2, z, P.steel)
		end
	end
	L.B(5, 1, 40, 0, 2.7, 0, P.darkgreen)
	L.B(5.4, 0.5, 40, 0, 3.45, 0, P.black, { face = true })
	for _, x in ipairs({ -3.1, 3.1 }) do
		L.B(0.6, 1.6, 40.4, x, 3.6, 0, P.yellow)
	end
	for _, z in ipairs({ -19.4, 19.4 }) do
		L.B(5.6, 1.2, 1.2, 0, 3.3, z, P.steel)
	end
end)
return "Conveyor ok"
