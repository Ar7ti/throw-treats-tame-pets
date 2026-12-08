--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: Gull, a small white seagull with spread wings (front -Z); Build circles them in rings
-- over the ship's masts and the lighthouse (StormSpin).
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
model("Gull", function()
	L.B(1.2, 1, 2.6, 0, 0, 0, P.white)
	L.B(1, 0.9, 1, 0, 0.5, -1.4, P.white)
	L.B(0.4, 0.3, 0.8, 0, 0.4, -2.2, P.yellow)
	L.W(0.8, 0.6, 1.2, 0, 0.1, 1.8, P.grey, nil, L.R(0, 180, 0))
	for s = -1, 1, 2 do
		L.B(3, 0.3, 1.4, s * 2, 0.4, 0, P.white, nil, L.R(0, 0, s * 18))
		L.B(1.6, 0.32, 1.2, s * 4.1, 1.1, 0.1, P.black, nil, L.R(0, 0, s * -10))
	end
end)
return "Gull ok"
