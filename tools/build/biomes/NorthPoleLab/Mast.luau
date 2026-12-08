--# selene: allow(unused_variable)
-- North Pole Lab (zone 17) kit: LatticeMast (a 40-stud triangular radio mast with a small dish, a yagi, a red
-- aviation lamp and a green lamp: parts Lamp) and Dipole (one element of a HAARP-style antenna field: a pole with
-- crossed dipole arms). Pivot on the ground.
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
local H = 40
model("LatticeMast", function()
	L.B(7, 1, 7, 0, 0.5, 0, P.darksteel)
	local legs = { 0, math.rad(120), math.rad(240) }
	for _, a in ipairs(legs) do
		bar(0.7, V(2.6 * math.cos(a), 1, 2.6 * math.sin(a)), V(0.9 * math.cos(a), H, 0.9 * math.sin(a)), P.white)
	end
	for lv = 1, 6 do
		local y = lv * 6
		local r = 2.6 - 1.7 * y / H
		for k = 1, 3 do
			local a, b = legs[k], legs[k % 3 + 1]
			bar(
				0.35,
				V(r * math.cos(a), y, r * math.sin(a)),
				V(r * math.cos(b), y + 3, r * math.sin(b)),
				lv % 2 == 0 and P.red or P.white
			)
		end
	end
	-- a small dish and a yagi
	L.B(0.6, 0.6, 3, 0, 28, -1.8, P.darksteel)
	L.B(4.4, 4.4, 0.8, 0, 28, -3.4, P.white)
	L.B(2.4, 2.4, 0.9, 0, 28, -3.6, P.steel)
	L.B(0.4, 0.4, 7, 0, 34, -2, P.darksteel)
	for k = 0, 3 do
		L.B(3 - k * 0.4, 0.3, 0.3, 0, 34, -4.5 + k * 1.6, P.steel)
	end
	lamp(L.B(1.4, 1.4, 1.4, 0, H + 1, 0, P.red, { neon = true }))
	lamp(L.B(1, 1, 1, 1.2, 20, 0, P.neon, { neon = true }))
end)
model("Dipole", function()
	L.B(3, 0.6, 3, 0, 0.3, 0, P.darksteel)
	L.B(0.8, 12, 0.8, 0, 6.4, 0, P.white)
	for _, yaw in ipairs({ 45, -45 }) do
		local cf = CFrame.new(0, 12, 0) * L.R(0, yaw, 0)
		BC(10, 0.4, 0.4, cf, P.steel)
		BC(0.6, 0.6, 0.6, cf * CFrame.new(5, 0, 0), P.green)
		BC(0.6, 0.6, 0.6, cf * CFrame.new(-5, 0, 0), P.green)
		BC(7, 0.35, 0.35, CFrame.new(0, 8, 0) * L.R(0, yaw, 0), P.steel)
	end
end)
return "Mast ok"
