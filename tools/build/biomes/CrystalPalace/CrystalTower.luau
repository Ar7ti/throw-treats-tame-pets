-- Crystal Palace (zone 13) kit: CrystalTower / CrystalTowerLilac, clustered ice spires for the wall tops.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.CrystalPalace.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "CrystalPalace")
local C = L.C
local P = {
	ice = C(238, 244, 255),
	frost = C(200, 180, 245),
	trim = C(140, 120, 210),
	cyan = C(159, 231, 255),
	neon = C(110, 230, 255),
	lilacNeon = C(205, 160, 255),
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
-- stepped crystal: foot at base (CFrame), grows along base.UpVector
local function crystal(base, w, h, col, tip, neonTip)
	local steps = { { 1, 0.62, 0 }, { 0.72, 0.18, 0.6 }, { 0.46, 0.14, 0.76 }, { 0.22, 0.12, 0.88 } }
	for i, s in ipairs(steps) do
		local cf = base * CFrame.Angles(0, math.rad(45), 0) * CFrame.new(0, h * (s[3] + s[2] / 2), 0)
		local sw = w * s[1]
		L.B(
			sw,
			h * s[2],
			sw,
			cf.X,
			cf.Y,
			cf.Z,
			i <= 2 and col or tip,
			(i > 2 and neonTip) and { neon = true } or nil,
			cf.Rotation
		)
	end
end

local function tower(name, col, tip)
	model(name, function()
		L.B(14, 2, 14, 0, 1, 0, P.trim)
		L.B(11, 2.2, 11, 0, 3.1, 0, P.ice, nil, L.R(0, 45, 0))
		crystal(CFrame.new(0, 3.5, 0), 7, 46, col, tip, true)
		crystal(CFrame.new(4.5, 3, 2) * L.R(-8, 0, -14), 4, 26, col, tip, true)
		crystal(CFrame.new(-4.5, 3, -1.5) * L.R(10, 0, 16), 4.4, 30, col, tip, true)
		crystal(CFrame.new(1, 3, -5) * L.R(16, 0, -4), 3.4, 20, P.ice, col, false)
		crystal(CFrame.new(-2, 3, 5) * L.R(-15, 0, 6), 3, 16, P.ice, col, false)
		crystal(CFrame.new(5.5, 2, -5) * L.R(12, 0, -22), 2.2, 9, P.ice, tip, true)
	end)
end
tower("CrystalTower", P.cyan, P.neon)
tower("CrystalTowerLilac", P.frost, P.lilacNeon)
return "CrystalTower ok"
