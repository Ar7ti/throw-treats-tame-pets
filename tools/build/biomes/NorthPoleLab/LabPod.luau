--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit: LabPodWhite / LabPodGreen, a Halley VI-style research module on four hydraulic legs
-- with ski feet: chamfered white body, a glowing window band, roof vents and a mast, stairs to the door, a lamp (part
-- Lamp); PodLink, the covered walkway between two pods. Pivot on the ground, front -Z, a pod is 24 x 25 x 14 studs.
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
local function pod(name, band)
	model(name, function()
		-- legs with ski feet and braces
		for _, x in ipairs({ -8, 8 }) do
			L.B(2.2, 1, 13, x, 0.5, 0, P.steel)
			for _, z in ipairs({ -4.5, 4.5 }) do
				L.B(1.6, 8, 1.6, x, 4.5, z, z < 0 and P.yellow or P.darksteel)
			end
			bar(0.6, V(x, 1.5, -4.5), V(x, 7, 4.5), P.steel)
		end
		-- the chamfered body
		L.B(22, 7, 12, 0, 12.5, 0, P.white)
		L.B(22, 1, 12.6, 0, 8.6, 0, P.darksteel)
		L.W(22, 2, 2, 0, 17, -5, P.white)
		L.W(22, 2, 2, 0, 17, 5, P.white, nil, L.R(0, 180, 0))
		L.B(22, 2, 8, 0, 17, 0, P.white)
		L.W(22, 2, 2, 0, 8, -5, P.white, nil, L.R(180, 180, 0))
		L.W(22, 2, 2, 0, 8, 5, P.white, nil, L.R(180, 0, 0))
		for _, x in ipairs({ -11.3, 11.3 }) do
			L.B(0.8, 9, 10, x, 12.6, 0, band)
		end
		-- the glowing window band on both long faces
		for _, z in ipairs({ -6.15, 6.15 }) do
			L.B(18, 2, 0.3, 0, 13.4, z, P.neon, { neon = true }).Name = "Window"
			for _, k in ipairs({ -1, 1 }) do
				L.B(0.5, 2.2, 0.4, k * 4.5, 13.4, z, P.darksteel)
			end
			L.B(22.2, 0.8, 0.4, 0, 11, z, band)
		end
		-- door + stairs on the front
		L.B(3, 4.6, 0.4, 6, 11.6, -6.25, P.darksteel)
		for k = 0, 1 do
			L.B(3, 0.5, 2.6, 6, 3 + k * 4, -7.9 - (1 - k) * 2.6, P.steel)
		end
		bar(0.4, V(7.7, 2, -12.4), V(7.7, 9.6, -7), P.yellow)
		-- roof: vents, a little mast with a lamp
		L.B(3, 1.4, 3, -6, 18.7, 0, P.steel)
		L.B(2, 0.6, 2, -6, 19.7, 0, P.darksteel)
		L.B(0.6, 6, 0.6, 7, 21, 2, P.darksteel)
		lamp(L.B(1.1, 1.1, 1.1, 7, 24.4, 2, P.neon, { neon = true }))
	end)
end
pod("LabPodWhite", P.green)
pod("LabPodGreen", P.darksteel)
-- the covered walkway between two pods (12 long along X, pivot on the ground)
model("PodLink", function()
	L.B(12, 4, 5, 0, 13.4, 0, P.steel)
	L.B(12, 0.6, 5.4, 0, 15.6, 0, P.white)
	for _, z in ipairs({ -2.6, 2.6 }) do
		L.B(9, 1, 0.3, 0, 13.6, z, P.neon, { neon = true }).Name = "Window"
	end
	L.B(1.4, 11, 1.4, 0, 5.5, 0, P.darksteel)
end)
return "LabPod ok"
