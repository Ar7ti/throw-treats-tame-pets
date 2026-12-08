-- Crystal Palace (zone 13) kit: Fountain, a three-tier frozen fountain with an ice jet and icicles (~16 studs wide).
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

local function oct(w, h, y, col, dh) -- octagon slab from two squares (the 45-degree one a hair taller: no shared top)
	L.B(w, h, w, 0, y + h / 2, 0, col)
	L.B(w, h + (dh or 0.1), w, 0, y + (h + (dh or 0.1)) / 2, 0, col, nil, L.R(0, 45, 0))
end
model("Fountain", function()
	oct(17, 1.4, 0, P.trim)
	oct(15, 1.2, 1.4, P.ice)
	oct(13, 0.4, 2.6, P.cyan)
	L.B(3.2, 6, 3.2, 0, 5.8, 0, P.frost, nil, L.R(0, 45, 0))
	oct(9, 1.2, 8.6, P.ice)
	oct(7.6, 0.3, 9.85, P.cyan)
	L.B(2, 4, 2, 0, 12.1, 0, P.frost, nil, L.R(0, 45, 0))
	oct(5, 1, 14, P.ice)
	crystal(CFrame.new(0, 15, 0), 1.8, 8, P.cyan, P.neon, true)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local out = CFrame.new(0, 14.6, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -2.4) * L.R(-38, 0, 0)
		crystal(out, 1, 4.2, P.ice, P.neon, true)
		local d = CFrame.new(0, 0, 0) * CFrame.Angles(0, a + math.rad(30), 0) * CFrame.new(0, 0, -4.6)
		L.B(0.8, 1.8, 0.8, d.X, 8.1, d.Z, P.cyan, nil, L.R(0, 45, 0))
		L.B(0.4, 1.4, 0.4, d.X, 6.6, d.Z, P.neon, { neon = true }, L.R(0, 45, 0))
	end
end)
return "Fountain ok"
