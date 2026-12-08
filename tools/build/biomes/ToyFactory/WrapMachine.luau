--# selene: allow(unused_variable)
-- Toy Factory (zone 15) kit: WrapMachine (red gift-wrapping machine with ribbon spools) and ToyPress (green press with a cog), both 14 long along Z, the conveyor runs through their middle.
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

local function cyl(len, d, x, y, z, col, rot)
	local p = L.B(len, d, d, x, y, z, col, nil, rot)
	p.Shape = Enum.PartType.Cylinder
	return p
end
model("WrapMachine", function()
	L.B(12, 11, 14, 0, 5.5, 0, P.red)
	L.B(12.6, 1.2, 14.6, 0, 11.6, 0, P.yellow)
	for _, z in ipairs({ -7.05, 7.05 }) do
		L.B(7.4, 6.2, 0.4, 0, 4.4, z, P.black, { face = true })
		L.B(8.4, 1, 0.6, 0, 8, z, P.yellow)
	end
	L.B(0.5, 4.4, 8, 6.2, 6.6, 0, P.glass, { face = true })
	L.B(0.7, 5.4, 9, 6.05, 6.6, 0, P.darkred)
	-- ribbon spools on top with ribbons running down into the machine
	cyl(9, 3.6, 0, 14.2, -3, P.green, L.R(0, 90, 0))
	cyl(9, 3.6, 0, 14.2, 3, P.yellow, L.R(0, 90, 0))
	for _, s in ipairs({ { -3, P.green }, { 3, P.yellow } }) do
		L.B(1, 0.6, 9.6, 0, 16.1, s[1], P.gold, nil, L.R(0, 90, 0))
		L.B(6, 0.3, 1.2, 0, 12.4, s[1] + (s[1] < 0 and 1.9 or -1.9), s[2], nil, L.R(70, 0, 0))
	end
	for _, z in ipairs({ -5.2, 5.2 }) do
		L.B(1.2, 4, 1.2, -5, 14, z, P.steel)
		L.B(1.2, 4, 1.2, 5, 14, z, P.steel)
	end
	-- chimney with a lamp
	L.B(2.4, 6, 2.4, -4, 15, 5, P.darkred)
	L.B(3.2, 1, 3.2, -4, 18.4, 5, P.black)
	local lamp = L.B(1.6, 1.6, 1.6, 4, 12.9, -5.6, P.neon, { neon = true })
	lamp.Name = "Lamp"
end)
model("ToyPress", function()
	L.B(12, 9, 14, 0, 4.5, 0, P.green)
	L.B(12.6, 1, 14.6, 0, 9.5, 0, P.yellow)
	for _, z in ipairs({ -7.05, 7.05 }) do
		L.B(7.4, 6, 0.4, 0, 4.3, z, P.black, { face = true })
	end
	-- press frame and piston
	for _, x in ipairs({ -5, 5 }) do
		L.B(1.6, 12, 1.6, x, 16, 0, P.steel)
	end
	L.B(12, 2, 4, 0, 22.4, 0, P.red)
	L.B(3, 7, 3, 0, 18, 0, P.gold)
	L.B(6, 1.2, 6, 0, 14, 0, P.darkred)
	-- side cog (its own model, turned by the client)
	local cog = Instance.new("Model")
	cog.Name = "Cog"
	cog.Parent = L.cur
	local keep = L.cur
	L.cur = cog
	local at = Vector3.new(6.4, 5.4, 0)
	L.B(0.8, 6, 6, at.X, at.Y, at.Z, P.yellow)
	L.B(0.82, 6, 6, at.X, at.Y, at.Z, P.yellow, nil, L.R(45, 0, 0))
	for k = 0, 7 do
		local cf = CFrame.new(at) * L.R(k * 45 + 22.5, 0, 0) * CFrame.new(0, 3.6, 0)
		BC(0.7, 1.4, 1.4, cf, P.gold)
	end
	L.B(1.4, 1.8, 1.8, at.X + 0.3, at.Y, at.Z, P.red)
	cog.WorldPivot = CFrame.new(at)
	L.cur = keep
end)
return "WrapMachine ok"
