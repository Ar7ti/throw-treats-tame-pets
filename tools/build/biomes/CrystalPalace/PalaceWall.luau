-- Crystal Palace (zone 13) kit: PalaceWall (battlement + turret with a crystal spire) and PalaceWallPlain, 24-stud
-- segments for the inner wall tops. Origin = the lane edge of the wall top, wall runs z 0 .. -24, the lane is at -X.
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

model("PalaceWall", function()
	L.B(3, 8, 24, 1.5, 4, -12, P.ice)
	L.B(3.4, 0.8, 24, 1.5, 8.4, -12, P.trim)
	for _, z in ipairs({ -3.5, -20.5 }) do
		L.B(3, 3, 4, 1.5, 10.3, z, P.ice)
	end
	L.B(7, 17, 7, 7, 8.5, -12, P.frost)
	L.B(0.4, 5, 1.6, 3.4, 12, -12, P.lilacNeon, { neon = true })
	L.B(8.4, 1.4, 8.4, 7, 17.7, -12, P.trim)
	crystal(CFrame.new(7, 18.4, -12), 6.4, 17, P.frost, P.lilacNeon, true)
end)
model("PalaceWallPlain", function()
	L.B(3, 8, 24, 1.5, 4, -12, P.ice)
	L.B(3.4, 0.8, 24, 1.5, 8.4, -12, P.trim)
	for _, z in ipairs({ -3.5, -12, -20.5 }) do
		L.B(3, 3, 4, 1.5, 10.3, z, P.ice)
	end
end)
return "PalaceWall ok"
