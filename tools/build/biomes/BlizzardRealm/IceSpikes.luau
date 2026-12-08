--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: IceSpikes / IceSpikesTall, penitentes clusters of tilted ice blades.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.BlizzardRealm.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "BlizzardRealm")
local C = L.C
local P = {
	snow = C(242, 246, 252),
	rime = C(220, 230, 242),
	storm = C(140, 150, 168),
	slate = C(60, 68, 86),
	bark = C(74, 80, 96),
	pine = C(52, 74, 84),
	steel = C(90, 130, 180),
	ice = C(160, 200, 235),
	neon = C(90, 200, 255),
	wood = C(122, 112, 104),
	glass = C(36, 44, 62),
	tyre = C(34, 36, 42),
	white = C(230, 242, 255),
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

-- penitentes: clusters of tilted ice blades, neon lightning-blue tips on the tall ones
local function blade(cf, w, h, col, neonTip)
	cf = cf * L.R(0, 45, 0)
	BC(w, h * 0.56, w, cf * CFrame.new(0, h * 0.28, 0), col)
	BC(w * 0.64, h * 0.26, w * 0.64, cf * CFrame.new(0, h * 0.69, 0), P.ice)
	BC(
		w * 0.3,
		h * 0.2,
		w * 0.3,
		cf * CFrame.new(0, h * 0.9, 0),
		neonTip and P.neon or P.white,
		neonTip and { neon = true } or nil
	)
end
local function cluster(name, list)
	model(name, function()
		L.B(9, 0.8, 8, 0, 0.4, 0, P.snow)
		for _, b in ipairs(list) do
			blade(CFrame.new(b[1], 0.5, b[2]) * L.R(b[5], 0, b[6]), b[3], b[4], b[7] and P.rime or P.ice, b[8])
		end
	end)
end
-- { x, z, width, height, tiltX, tiltZ, rime?, neonTip? }
cluster("IceSpikes", {
	{ 0, 0, 2.4, 11, 4, -6, false, true },
	{ 2.6, 1.6, 1.8, 7, -8, -14, true, false },
	{ -2.4, -1.2, 1.6, 6, 10, 12, true, false },
	{ 1.4, -2.6, 1.4, 5, 14, -4, false, false },
	{ -1.8, 2.4, 1.3, 4, -12, 8, true, false },
})
cluster("IceSpikesTall", {
	{ 0, 0, 3.4, 22, 3, -5, false, true },
	{ 3.2, 1.4, 2.4, 14, -6, -12, true, true },
	{ -3, -1, 2.2, 12, 8, 10, true, false },
	{ 1, -3, 1.8, 9, 14, -2, false, false },
	{ -1.6, 3, 1.6, 7, -14, 6, true, false },
	{ 3.4, -2.6, 1.2, 5, 10, -16, false, false },
})
return "IceSpikes ok"
