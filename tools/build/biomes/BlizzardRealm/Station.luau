--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: Station, the rime-caked mountain weather observatory with a spinning anemometer.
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

-- the mountain weather observatory (Mount Washington style): stone hut, rime-caked tower with lit windows, instrument
-- deck with a radar dome and a mast; on the mast a sub-Model "Anemometer" pivoted on its hub (client spins it, tag
-- StormSpin). Front (door) = -Z.
model("Station", function()
	-- hut
	L.B(16, 1, 14, 0, 0.5, 0, P.snow)
	L.B(14, 8, 11, 0, 5, -1, P.storm)
	L.B(14.6, 0.8, 11.6, 0, 1.4, -1, P.slate)
	L.W(15, 3, 6, 0, 10.5, -3.6, P.snow)
	L.W(15, 3, 6, 0, 10.5, 1.6, P.snow, nil, L.R(0, 180, 0))
	L.B(4, 5.4, 0.6, -3, 3.7, -6.7, P.slate) -- door
	L.B(3, 0.8, 1.4, -3, 6.8, -7.1, P.neon, { neon = true }) -- lamp over the door
	L.B(3.2, 2.2, 0.4, 3.4, 5, -6.6, P.glass)
	L.B(2.4, 1.6, 0.5, 3.4, 5, -6.62, P.neon, { neon = true })
	-- tower (back half of the hut)
	L.B(10, 34, 10, 0, 18, 4.5, P.storm)
	L.B(10.6, 1, 10.6, 0, 12, 4.5, P.slate)
	L.B(10.6, 1, 10.6, 0, 24, 4.5, P.slate)
	for _, y in ipairs({ 16, 20, 28, 31 }) do
		L.B(2.2, 2, 0.5, -2.4, y, -0.6, P.glass)
		L.B(1.6, 1.4, 0.6, -2.4, y, -0.62, P.neon, { neon = true })
		L.B(2.2, 2, 0.5, 2.4, y, -0.6, P.glass)
	end
	-- rime crust: thick white plates grown on the windward (-X) face
	for k, y in ipairs({ 8, 15, 22, 29 }) do
		L.B(1.6, 6, 10.4, -5.6, y + (k % 2), 4.5, P.rime)
		L.W(1.6, 6, 2.4, -7.5, y + (k % 2), 4.5, P.snow, nil, L.R(0, 90, 0))
	end
	-- deck + rail
	L.B(14, 1.4, 14, 0, 35.7, 4.5, P.slate)
	L.B(14.4, 0.6, 14.4, 0, 36.7, 4.5, P.snow)
	for _, z in ipairs({ -2.5, 11.5 }) do
		L.B(14, 0.6, 0.6, 0, 39, z, P.steel)
	end
	for _, x in ipairs({ -6.7, 6.7 }) do
		L.B(0.6, 0.6, 14, x, 39, 4.5, P.steel)
	end
	for _, c in ipairs({ { -6.7, -2.5 }, { 6.7, -2.5 }, { -6.7, 11.5 }, { 6.7, 11.5 } }) do
		L.B(0.7, 2.6, 0.7, c[1], 38, c[2], P.steel)
	end
	-- radar dome
	L.B(4, 2, 4, 3, 38, 7.5, P.storm)
	L.ball(3.2, 3, 42, 7.5, P.white, P.snow)
	-- mast with rime feathers
	L.B(1, 22, 1, -3, 48, 2, P.steel)
	for _, y in ipairs({ 42, 47, 52 }) do
		L.B(5, 0.6, 0.6, -3, y, 2, P.steel)
		L.W(0.8, 1.2, 3.2, -6.1, y, 2, P.rime, nil, L.R(0, 90, 0))
	end
	local top = L.B(1.6, 1.6, 1.6, -3, 59.4, 2, P.slate)
	top.Name = "MastTop"
	-- anemometer: hub + 3 arms with cups, its own model pivoted on the hub
	local an = Instance.new("Model")
	an.Name = "Anemometer"
	an.Parent = L.cur
	local keep = L.cur
	L.cur = an
	local hub = Vector3.new(-3, 61, 2)
	L.B(1.2, 1.4, 1.2, hub.X, hub.Y, hub.Z, P.steel)
	for k = 0, 2 do
		local cf = CFrame.new(hub) * CFrame.Angles(0, math.rad(120 * k), 0)
		BC(4.4, 0.4, 0.4, cf * CFrame.new(2.4, 0, 0), P.steel)
		BC(1.4, 1.4, 1.4, cf * CFrame.new(4.6, 0, 0.3), P.white)
		BC(0.8, 0.8, 0.5, cf * CFrame.new(4.6, 0, -0.55), P.slate)
	end
	L.cur = keep
	an.WorldPivot = CFrame.new(hub)
	an:SetAttribute("SpinAxis", "Y")
	an:SetAttribute("SpinSpeed", 300)
	local beacon = L.B(1.2, 1.2, 1.2, -3, 62.4, 2, P.neon, { neon = true })
	beacon.Name = "Lamp"
end)
return "Station ok"
