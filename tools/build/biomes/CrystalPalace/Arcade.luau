-- Crystal Palace (zone 13) kit: Arcade (pillar + pointed ice lintel + hanging crystal chandelier), ArcadePlain (no
-- chandelier), ArcadeEnd (lone pillar). A segment: pillar at z = 0, span to z = -24, lane on either side (symmetric).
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

local function pillar(h)
	L.B(6, 1.5, 6, 0, 0.75, 0, P.trim)
	L.B(3.6, h - 3, 3.6, 0, 1.5 + (h - 3) / 2, 0, P.ice)
	for _, d in ipairs({ { 1.85, 0 }, { -1.85, 0 }, { 0, 1.85 }, { 0, -1.85 } }) do
		L.B(d[1] == 0 and 1 or 0.4, h - 7, d[2] == 0 and 1 or 0.4, d[1], 3.5 + (h - 7) / 2, d[2], P.frost)
	end
	L.B(5, 1, 5, 0, h - 2, 0, P.frost)
	L.B(6.4, 1.5, 6.4, 0, h - 0.75, 0, P.trim)
end

local function drop(x, y, z, w, h) -- hanging icicle crystal, top at y
	L.B(w, h * 0.6, w, x, y - h * 0.3, z, P.cyan, nil, L.R(0, 45, 0))
	L.B(w * 0.5, h * 0.42, w * 0.5, x, y - h * 0.79, z, P.neon, { neon = true }, L.R(0, 45, 0))
end

local function chandelier(x, y, z, r) -- y = hook under the lintel
	L.B(0.5, 2.6, 0.5, x, y - 1.3, z, P.trim)
	L.B(2.2, 1, 2.2, x, y - 3.1, z, P.frost, nil, L.R(0, 45, 0))
	L.B(0.8, 2.6, 0.8, x, y - 4.9, z, P.trim)
	local ry = y - 6.4
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local side = CFrame.new(x, ry, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -r)
		L.B(r * 1.16, 0.7, 0.7, side.X, side.Y, side.Z, P.ice, nil, side.Rotation)
		local v = CFrame.new(x, ry, z) * CFrame.Angles(0, a + math.rad(30), 0) * CFrame.new(0, 0, -r * 1.155)
		L.B(0.5, 1.3, 0.5, v.X, ry + 1, v.Z, P.neon, { neon = true })
		drop(v.X, ry - 0.35, v.Z, 0.9, 3.4)
	end
	L.B(2 * r, 0.4, 0.4, x, ry, z, P.trim)
	drop(x, ry - 0.2, z, 1.7, 7)
end

local function arcade(name, withChandelier)
	model(name, function()
		pillar(30)
		L.B(3, 2.4, 24, 0, 31.2, -12, P.ice)
		L.B(3.4, 0.8, 24, 0, 32.8, -12, P.trim)
		L.W(2.6, 6, 12, 0, 36.2, -6, P.frost, nil, L.R(0, 180, 0))
		L.W(2.6, 6, 12, 0, 36.2, -18, P.frost)
		crystal(CFrame.new(0, 38.6, -12), 2.4, 7, P.cyan, P.neon, true)
		L.W(2.4, 4, 4.6, 0, 28, -4.1, P.frost, nil, L.R(0, 0, 180))
		L.W(2.4, 4, 4.6, 0, 28, -19.9, P.frost, nil, L.R(0, 180, 180))
		if withChandelier then
			chandelier(0, 30, -12, 3.4)
		end
	end)
end
arcade("Arcade", true)
arcade("ArcadePlain", false)
model("ArcadeEnd", function()
	pillar(30)
	crystal(CFrame.new(0, 29.8, 0), 2.6, 7, P.cyan, P.neon, true)
end)
return "Arcade ok"
