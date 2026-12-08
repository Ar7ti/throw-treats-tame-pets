--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: FishHutNavy / FishHutYellow / FishHutRed, a Lofoten-style fishing hut (rorbu) on
-- stilts, 12 x 10, lit windows, a snowy gable roof and a chimney (SmokeFrom marker); FishRack, a stockfish drying rack.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.FrozenHarbor.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "FrozenHarbor")
local C = L.C
local P = {
	navy = C(34, 58, 108),
	deepnavy = C(22, 34, 70),
	stone = C(58, 74, 110),
	white = C(244, 247, 252),
	ice = C(190, 224, 246),
	yellow = C(255, 198, 58),
	wood = C(152, 112, 78),
	darkwood = C(104, 74, 54),
	red = C(206, 60, 58),
	black = C(36, 38, 50),
	grey = C(150, 158, 176),
	rope = C(214, 186, 132),
	neon = C(255, 214, 110),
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
-- a bar of thickness t from a to b
local function bar(t, a, b, col, f)
	return BC(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), col, f)
end
local function lamp(p)
	p.Name = "Lamp"
	return p
end
local function hut(name, wall)
	model(name, function()
		for _, x in ipairs({ -5, 5 }) do
			for _, z in ipairs({ -4, 4 }) do
				L.B(1, 2, 1, x, 1, z, P.darkwood)
			end
		end
		L.B(13, 0.8, 11, 0, 2.4, 0, P.wood)
		L.B(12, 9, 10, 0, 7.3, 0, wall)
		for _, x in ipairs({ -6, 6 }) do
			for _, z in ipairs({ -5, 5 }) do
				L.B(0.8, 9, 0.8, x, 7.3, z, P.white)
			end
		end
		L.W(11, 4, 6.6, -3.3, 13.8, 0, P.deepnavy, nil, L.R(0, 90, 0))
		L.W(11, 4, 6.6, 3.3, 13.8, 0, P.deepnavy, nil, L.R(0, -90, 0))
		L.W(11.6, 4, 6.8, -3.4, 14.5, 0, P.white, nil, L.R(0, 90, 0))
		L.W(11.6, 4, 6.8, 3.4, 14.5, 0, P.white, nil, L.R(0, -90, 0))
		L.B(3, 5.4, 0.4, -2.4, 5.6, -5.15, P.darkwood)
		L.B(3.6, 0.5, 0.5, -2.4, 8.5, -5.2, P.white)
		L.B(3.2, 3.2, 0.3, 2.8, 8, -5.1, P.white)
		L.B(2.4, 2.4, 0.3, 2.8, 8, -5.25, P.neon, { neon = true }).Name = "Window"
		L.B(0.3, 2.4, 2.4, -6.15, 8, 1.5, P.neon, { neon = true }).Name = "Window"
		L.B(0.3, 2.4, 2.4, 6.15, 8, 1.5, P.neon, { neon = true }).Name = "Window"
		L.B(1.6, 4, 1.6, 3, 16, 2.4, P.deepnavy)
		L.B(2, 0.6, 2, 3, 18.2, 2.4, P.white)
		local s = L.B(1, 1, 1, 3, 19.2, 2.4, P.white)
		s.Name = "SmokeFrom"
		s.Transparency = 1
	end)
end
hut("FishHutNavy", P.navy)
hut("FishHutYellow", P.yellow)
hut("FishHutRed", P.red)
model("FishRack", function()
	for _, x in ipairs({ -5, 5 }) do
		L.B(0.8, 9, 0.8, x, 4.5, 0, P.darkwood)
		L.B(0.8, 7, 0.8, x, 3.2, 2.2, P.darkwood, nil, L.R(-25, 0, 0))
	end
	L.B(11.6, 0.7, 0.7, 0, 8.6, 0, P.darkwood)
	L.B(11.8, 0.4, 1.2, 0, 9.2, 0, P.white)
	for k = 0, 4 do
		L.B(0.9, 3, 0.5, -3.6 + k * 1.8, 6.6, 0, k % 2 == 0 and P.grey or P.navy)
	end
end)
return "FishHut ok"
