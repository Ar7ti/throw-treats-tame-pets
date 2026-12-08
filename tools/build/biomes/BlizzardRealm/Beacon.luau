--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: Beacon, a storm marker pole with a lightning-blue lamp.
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

-- storm marker pole: banded pole, blinking lightning-blue lamp (named Lamp: the client blinks it), rime feathers on
-- the windward side (-X)
model("Beacon", function()
	L.B(3.2, 0.8, 3.2, 0, 0.4, 0, P.snow)
	L.B(0.8, 14, 0.8, 0, 7.6, 0, P.storm)
	for _, y in ipairs({ 4, 8, 12 }) do
		L.B(1.1, 0.8, 1.1, 0, y, 0, P.steel)
	end
	L.B(2, 2.2, 2, 0, 15.6, 0, P.slate)
	local lamp = L.B(1.4, 1.4, 2.3, 0, 15.6, 0, P.neon, { neon = true })
	lamp.Name = "Lamp"
	L.B(2.6, 0.6, 2.6, 0, 17, 0, P.snow)
	for _, y in ipairs({ 6, 10, 13.6 }) do
		L.W(0.6, 1, 2.6, -1.7, y, 0, P.rime, nil, L.R(0, 90, 0))
	end
end)
return "Beacon ok"
