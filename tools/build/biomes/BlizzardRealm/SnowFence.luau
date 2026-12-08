--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: SnowFence, a slatted Wyoming-style snow fence with its drift.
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

-- slatted snow fence (24 studs along Z) with the drift banked on its lee side (+X)
model("SnowFence", function()
	for k, z in ipairs({ -11, -3.7, 3.7, 11 }) do
		BC(0.9, 8, 0.9, CFrame.new(0, 4, z) * L.R(0, 0, -4), P.wood)
		L.B(1.2, 0.6, 1.2, 0.28, 8.2, z, P.snow)
		if k == 2 then
			BC(0.7, 9, 0.7, CFrame.new(-2.2, 3.3, z) * L.R(0, 0, -32), P.wood) -- strut
		end
	end
	for k = 0, 3 do
		L.B(0.4, 1, 25, -0.65 + 0.11 * k, 2.2 + 1.7 * k, 0, P.wood)
	end
	L.W(24, 2.8, 6, 3.4, 1.4, 0, P.snow, nil, L.R(0, -90, 0))
	L.W(18, 1.6, 3, -1.9, 0.8, 1.5, P.rime, nil, L.R(0, 90, 0))
end)
return "SnowFence ok"
