--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: Crane, a yellow wall-top gantry crane (post at x 0, jib out to -X) with a swinging load (Model Load, pivot at the hook pulley).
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

model("Crane", function()
	L.B(6, 2, 6, 0, 1, 0, P.black)
	L.B(2.6, 34, 2.6, 0, 19, 0, P.yellow)
	for k = 1, 6 do
		L.B(3.2, 0.6, 3.2, 0, 2 + k * 5, 0, P.black)
	end
	-- jib toward -X (over the lane edge), counter-jib to +X with a weight
	L.B(30, 2, 2.2, -12, 36, 0, P.yellow)
	L.B(10, 1.6, 2, 6, 36, 0, P.yellow)
	L.B(4, 4, 4, 9, 34, 0, P.darkred)
	L.W(2, 4, 10, -3, 38, 0, P.yellow, nil, L.R(0, 90, 0))
	L.B(2.4, 2, 3, -24, 34.4, 0, P.darkred)
	local load = Instance.new("Model")
	load.Name = "Load"
	load.Parent = L.cur
	local keep = L.cur
	L.cur = load
	L.B(0.4, 14, 0.4, -24, 26.4, 0, P.black)
	L.B(2.4, 1, 1, -24, 19, 0, P.steel)
	-- a big present hanging from the hook
	L.B(7, 7, 7, -24, 14.6, 0, P.green)
	L.B(7.2, 7.2, 1.4, -24, 14.6, 0, P.red)
	L.B(1.4, 7.3, 7.3, -24, 14.6, 0, P.red)
	L.B(2.6, 1.2, 2.6, -24, 18.6, 0, P.red, nil, L.R(0, 45, 0))
	load.WorldPivot = CFrame.new(-24, 34, 0)
	L.cur = keep
end)
return "Crane ok"
