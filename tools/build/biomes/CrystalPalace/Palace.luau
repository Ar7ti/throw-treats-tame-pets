-- Crystal Palace (zone 13) kit: Palace (the landmark: hall, four turrets, a central keep with a ~180-stud crystal spire)
-- and PalaceWing (its smaller twin). Origin = outer wall top, footprint centre; the lane is at -X.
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

local function window(x, z, y0, h, w)
	L.B(0.4, h + 1.4, w + 1.4, x + 0.2, y0 + h / 2 + 0.3, z, P.frost)
	L.B(0.6, h, w, x, y0 + h / 2, z, P.neon, { neon = true })
	L.W(0.6, w * 0.6, w / 2, x, y0 + h + w * 0.3, z - w / 4, P.neon, { neon = true })
	L.W(0.6, w * 0.6, w / 2, x, y0 + h + w * 0.3, z + w / 4, P.neon, { neon = true }, L.R(0, 180, 0))
end

local function turret(x, z, w, h, y0, spireW, spireH, col, tip)
	L.B(w, h, w, x, y0 + h / 2, z, P.ice, nil, L.R(0, 45, 0))
	L.B(w + 2, 2, w + 2, x, y0 + h + 1, z, P.trim)
	crystal(CFrame.new(x, y0 + h + 2, z), spireW, spireH, col, tip, true)
end

model("Palace", function()
	L.B(60, 4, 76, 0, 2, 0, P.trim)
	L.B(44, 40, 52, 0, 24, 0, P.ice)
	for _, z in ipairs({ -15, 0, 15 }) do
		window(-22.3, z, 10, 24, 5)
	end
	L.B(46, 2, 54, 0, 45, 0, P.trim)
	L.B(38, 5, 46, 0, 48.5, 0, P.frost)
	for _, z in ipairs({ -22, -13, -4.5, 4.5, 13, 22 }) do
		L.B(3, 3, 4, -21.5, 47.5, z, P.ice)
	end
	for _, c in ipairs({ { -22, -26 }, { 22, -26 }, { -22, 26 }, { 22, 26 } }) do
		turret(c[1], c[2], 10, 58, 4, 9, 30, P.frost, P.lilacNeon)
	end
	-- central keep + main spire (the Royal Crown hero sits on the cap at y = 111.5)
	L.B(20, 44, 20, 0, 73, 0, P.ice)
	for _, f in ipairs({ { -10.1, 0, 0 }, { 10.1, 0, 0 }, { 0, -10.1, 90 }, { 0, 10.1, 90 } }) do
		L.B(0.4, 14, 2.4, f[1], 76, f[2], P.neon, { neon = true }, L.R(0, f[3], 0))
	end
	L.B(23, 2.5, 23, 0, 96.25, 0, P.trim)
	L.B(16, 12, 16, 0, 103.5, 0, P.frost, nil, L.R(0, 45, 0))
	L.B(18, 2, 18, 0, 110.5, 0, P.trim)
	crystal(CFrame.new(0, 111.5, 0), 13, 66, P.cyan, P.neon, true)
	-- side wings
	for _, s in ipairs({ -1, 1 }) do
		L.B(16, 3, 14, 6, 1.5, s * 44, P.trim)
		turret(6, s * 44, 9, 40, 3, 8, 24, P.cyan, P.neon)
	end
end)

model("PalaceWing", function()
	L.B(50, 4, 62, 0, 2, 0, P.trim)
	L.B(36, 30, 44, 0, 19, 0, P.ice)
	for _, z in ipairs({ -9, 9 }) do
		window(-18.3, z, 8, 17, 4.5)
	end
	L.B(38, 2, 46, 0, 35, 0, P.trim)
	L.B(30, 4, 38, 0, 38, 0, P.frost)
	for _, c in ipairs({ { -18, -22 }, { 18, -22 }, { -18, 22 }, { 18, 22 } }) do
		turret(c[1], c[2], 8, 44, 4, 7, 22, P.cyan, P.neon)
	end
	L.B(14, 30, 14, 0, 55, 0, P.ice)
	L.B(16, 2, 16, 0, 71, 0, P.trim)
	crystal(CFrame.new(0, 72, 0), 10, 48, P.frost, P.lilacNeon, true)
end)
return "Palace ok"
