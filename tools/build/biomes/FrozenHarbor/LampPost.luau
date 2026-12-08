--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: DockLamp, a wooden dock post with a hanging lantern (part Lamp, pulses via StormBlink)
-- toward -Z and a snow cap.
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
model("DockLamp", function()
	L.B(2, 1, 2, 0, 0.5, 0, P.deepnavy)
	L.B(1, 12, 1, 0, 6.5, 0, P.darkwood)
	L.B(1.4, 0.6, 1.4, 0, 12.8, 0, P.white)
	L.B(0.6, 0.6, 3.4, 0, 11.6, -1.9, P.darkwood)
	L.B(0.2, 1, 0.2, 0, 10.9, -3.2, P.black)
	L.B(1.8, 0.5, 1.8, 0, 10.2, -3.2, P.black)
	lamp(L.B(1.2, 1.6, 1.2, 0, 9.1, -3.2, P.neon, { neon = true }))
	L.B(1.6, 0.4, 1.6, 0, 8.1, -3.2, P.black)
	L.B(1.6, 0.6, 0.4, 0, 3, -0.7, P.rope)
end)
return "LampPost ok"
