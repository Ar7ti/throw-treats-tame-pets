--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: GiftBox variants (4-stud wrapped present, ribbon cross and bow), pivot at the bottom centre.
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

local function gift(name, body, ribbon, s)
	model(name, function()
		L.B(s, s, s, 0, s / 2, 0, body)
		L.B(s + 0.12, s + 0.12, s * 0.22, 0, s / 2, 0, ribbon)
		L.B(s * 0.22, s + 0.16, s + 0.16, 0, s / 2, 0, ribbon)
		L.B(s * 0.42, s * 0.26, s * 0.42, 0, s + 0.18, 0, ribbon, nil, L.R(0, 45, 0))
	end)
end
gift("GiftRed", P.red, P.yellow, 4)
gift("GiftGreen", P.green, P.red, 4)
gift("GiftYellow", P.yellow, P.green, 4)
gift("GiftWhite", P.white, P.red, 4)
return "GiftBox ok"
