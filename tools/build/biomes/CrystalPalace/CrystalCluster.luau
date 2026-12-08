-- Crystal Palace (zone 13) kit: CrystalCluster / CrystalClusterLilac, a small clump of crystals on an ice mound.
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

local function cluster(name, col, tip)
	model(name, function()
		L.B(7, 1, 5.5, 0, 0.5, 0, P.ice)
		L.B(4.6, 1.3, 4.6, 0.6, 0.65, 0.4, P.ice, nil, L.R(0, 38, 0))
		crystal(CFrame.new(0, 0.8, 0) * L.R(4, 0, -6), 3, 11, col, tip, true)
		crystal(CFrame.new(2.2, 0.8, 1.2) * L.R(-12, 0, -24), 2, 7, col, tip, true)
		crystal(CFrame.new(-2.2, 0.8, -0.8) * L.R(14, 0, 22), 2.2, 8, P.ice, col, false)
		crystal(CFrame.new(0.6, 0.6, -2) * L.R(30, 0, 4), 1.4, 4.5, P.ice, tip, true)
	end)
end
cluster("CrystalCluster", P.cyan, P.neon)
cluster("CrystalClusterLilac", P.frost, P.lilacNeon)
return "CrystalCluster ok"
