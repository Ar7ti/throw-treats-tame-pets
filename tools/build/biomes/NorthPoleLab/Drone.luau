--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit: Drone, a survey quadcopter (white body, four arms, rotor blades, green / red lamps:
-- parts Lamp, a camera pod). Pivot at its centre, front -Z, 9 x 2.4 x 9 studs; rings of them circle over the lab.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.NorthPoleLab.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "NorthPoleLab")
local C = L.C
local P = {
	white = C(240, 244, 248),
	snow = C(236, 242, 248),
	steel = C(168, 180, 192),
	darksteel = C(84, 96, 110),
	black = C(36, 40, 48),
	green = C(52, 178, 104),
	yellow = C(250, 200, 40),
	red = C(222, 62, 62),
	glass = C(176, 226, 230),
	neon = C(48, 255, 110),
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
-- box at a CFrame
local function BC(sx, sy, sz, cf, col, f)
	return L.B(sx, sy, sz, cf.X, cf.Y, cf.Z, col, f, cf.Rotation)
end
-- a bar of thickness t from a to b
local function bar(t, a, b, col, f)
	return BC(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), col, f)
end
local function lamp(p)
	p.Name = "Lamp"
	return p
end
local V = Vector3.new
model("Drone", function()
	L.B(3, 1.4, 4, 0, 0, 0, P.white)
	L.B(2.4, 0.6, 3, 0, 0.9, 0, P.green)
	L.B(1.2, 1, 1.2, 0, -1.1, -1.2, P.black)
	lamp(L.B(0.6, 0.6, 0.3, 0, -1.1, -1.9, P.neon, { neon = true }))
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local tip = V(sx * 3.4, 0.2, sz * 3.4)
			bar(0.6, V(0, 0.2, 0), tip, P.darksteel)
			L.B(4, 0.3, 0.8, tip.X, 1, tip.Z, P.steel, nil, L.R(0, 30 * sx * sz, 0))
			lamp(L.B(0.5, 0.5, 0.5, tip.X, -0.2, tip.Z, sz < 0 and P.neon or P.red, { neon = true }))
		end
	end
end)
return "Drone ok"
