--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: Bolt / BoltB, neon lightning zigzags hung under the storm clouds.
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

-- lightning bolt: a neon zigzag hanging down from its origin (top). Build hides the parts (Transparency 1) inside a
-- StormLightning model; the client flashes them.
local function bolt(name, segs)
	model(name, function()
		local cf = CFrame.new()
		for i, s in ipairs(segs) do
			local len, ang = s[1], s[2]
			local seg = cf * L.R(0, 0, ang) * CFrame.new(0, -len / 2, 0)
			local p = BC(1.4 - 0.18 * i, len, 1.4 - 0.18 * i, seg, P.neon, { neon = true })
			p.Name = "Bolt"
			cf = cf * L.R(0, 0, ang) * CFrame.new(0, -len, 0) * L.R(0, 0, -ang)
		end
	end)
end
bolt("Bolt", { { 9, 24 }, { 8, -30 }, { 9, 26 }, { 7, -22 }, { 6, 18 } })
bolt("BoltB", { { 7, -26 }, { 9, 30 }, { 6, -24 }, { 8, 20 } })
return "Bolt ok"
