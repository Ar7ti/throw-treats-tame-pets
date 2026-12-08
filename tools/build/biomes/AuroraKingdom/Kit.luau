--# selene: allow(unused_variable)
-- Aurora Kingdom (zone 19) brick kit: WallTower (a snow-stone tower with a stepped navy roof, warm window slits = parts
-- Lamp), Brazier (a stone pedestal with a gold bowl and a glowing flame = part Lamp), TreasurePile (an open royal chest,
-- coin heaps, aurora gems), Pavilion (a royal tent: navy / white stripes, a stepped navy-and-gold roof, a pennant),
-- AuroraCrystal (a cluster of glowing green / cyan / violet crystals on a stone rock), IceTopiary (a stepped ice tree in
-- a gold pot with a star). Pivots at the feet, fronts -Z.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.AuroraKingdom.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "AuroraKingdom")
local C = L.C
local P = {
	white = C(246, 248, 255),
	snow = C(236, 242, 252),
	stone = C(196, 206, 226),
	navy = C(34, 44, 104),
	deep = C(20, 26, 66),
	gold = C(255, 200, 70),
	ice = C(166, 216, 248),
	iceDeep = C(100, 164, 226),
	neonW = C(255, 214, 120),
	flame = C(255, 150, 60),
	neonA = C(90, 255, 170),
	neonC = C(100, 236, 255),
	neonV = C(176, 120, 255),
}
local GEMS = { P.neonA, P.neonC, P.neonV }
local function model(name, fn)
	local old = kit:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = L.model(kit, name, fn)
	L.zfix(m)
	return m
end
local B, W, R = L.B, L.W, L.R
local function lamp(p)
	p.Name = "Lamp"
	return p
end

-- WallTower: 16 x ~58 tall
model("WallTower", function()
	B(16, 2, 16, 0, 1, 0, P.stone)
	B(14, 34, 14, 0, 19, 0, P.white)
	for _, y in ipairs({ 10, 24 }) do
		B(14.4, 1.2, 14.4, 0, y, 0, P.stone)
	end
	B(16, 1.6, 16, 0, 36.8, 0, P.gold)
	for i = 0, 3 do -- merlons on the corners and between
		for _, s in ipairs({ -1, 1 }) do
			local o = -6 + i * 4
			B(2.4, 2.6, 2.4, o, 38.9, s * 6.8, P.white)
			B(2.4, 2.6, 2.4, s * 6.8, 38.9, o, P.white)
		end
	end
	-- a stepped navy roof turned 45 deg, a gold finial with an aurora gem
	for k = 0, 4 do
		local s = 13 - k * 2.6
		B(s, 3.2, s, 0, 39.6 + k * 3.2, 0, k % 2 == 0 and P.navy or P.deep, nil, R(0, 45, 0))
	end
	B(1, 4, 1, 0, 57.4, 0, P.gold)
	B(1.8, 1.8, 1.8, 0, 60.2, 0, P.neonC, { neon = true }, R(45, 0, 45))
	for _, f in ipairs({ { 0, -7.05, 0 }, { 0, 7.05, 0 }, { -7.05, 0, 90 }, { 7.05, 0, 90 } }) do
		for _, y in ipairs({ 16, 29 }) do
			lamp(B(1.4, 3.6, 0.4, f[1], y, f[2], P.neonW, { neon = true }, R(0, f[3], 0)))
		end
	end
end)

-- Brazier: ~7 tall
model("Brazier", function()
	B(3.2, 0.8, 3.2, 0, 0.4, 0, P.stone)
	B(2, 3.6, 2, 0, 2.6, 0, P.white)
	B(2.6, 0.6, 2.6, 0, 4.7, 0, P.gold)
	B(3.4, 1.2, 3.4, 0, 5.6, 0, P.gold, nil, R(0, 45, 0))
	B(2.6, 0.4, 2.6, 0, 6.3, 0, P.deep)
	lamp(B(1.8, 2.2, 1.8, 0, 7.4, 0, P.flame, { neon = true }, R(0, 45, 0)))
	lamp(B(1.1, 1.6, 1.1, 0.2, 8.8, 0.1, P.neonW, { neon = true }, R(0, 20, 0)))
end)

-- TreasurePile: ~10 x 6 x 8
model("TreasurePile", function()
	B(5, 3, 3.6, 0, 1.5, 0.6, P.navy)
	for _, x in ipairs({ -2.6, 2.6 }) do
		B(0.4, 3.2, 3.8, x, 1.6, 0.6, P.gold)
	end
	B(5.2, 0.4, 3.8, 0, 2.9, 0.6, P.gold)
	local lid = B(5, 0.8, 3.6, 0, 4.2, 2.6, P.navy, nil, R(-70, 0, 0))
	lid.Name = "Lid"
	-- coins spilling out: stacked flat gold slabs
	for i, c in ipairs({ { -3.8, -1.2, 3 }, { -1.6, -2.2, 2 }, { 1.2, -2.4, 3 }, { 3.6, -1.0, 2 }, { 0, 0.6, 2 } }) do
		for k = 0, c[3] - 1 do
			B(
				2 - k * 0.4,
				0.4,
				2 - k * 0.4,
				c[1],
				0.2 + k * 0.4 + (i == 5 and 3 or 0),
				c[2] + (i == 5 and 0.6 or 0),
				P.gold,
				nil,
				R(0, 20 * i + 15 * k, 0)
			)
		end
	end
	for i, g in ipairs({ { -0.8, 3.6, 0.4 }, { 1.2, 3.5, 1.0 }, { -2.6, 0.5, -2.6 }, { 2.6, 0.5, -2.8 } }) do
		B(0.9, 0.9, 0.9, g[1], g[2], g[3], GEMS[i % 3 + 1], { neon = true }, R(45, 0, 45))
	end
end)

-- Pavilion: a royal tent 16 x ~24 tall
model("Pavilion", function()
	B(17, 0.8, 17, 0, 0.4, 0, P.gold)
	for i = 0, 7 do -- striped walls
		local o = -7 + i * 2
		local col = i % 2 == 0 and P.navy or P.white
		B(2, 9, 0.6, o + 1, 5.3, -7.5, col)
		B(2, 9, 0.6, o + 1, 5.3, 7.5, col)
		B(0.6, 9, 2, -7.5, 5.3, o + 1, col)
		B(0.6, 9, 2, 7.5, 5.3, o + 1, col)
	end
	B(4, 7, 0.4, 0, 4.6, -7.9, P.neonW, { neon = true }).Name = "Lamp" -- the lit doorway
	B(16.4, 1.2, 16.4, 0, 10.4, 0, P.gold)
	for k = 0, 4 do
		local s = 16 - k * 3.2
		B(s, 2.2, s, 0, 12.1 + k * 2.2, 0, k % 2 == 0 and P.navy or P.gold)
	end
	B(0.6, 6, 0.6, 0, 25, 0, P.gold)
	W(0.3, 2.4, 4, 0, 26.6, 2, P.neonC, { neon = true }, R(0, 0, 0))
	for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do -- scallops on the corners
		B(1.4, 1.4, 1.4, s[1] * 8.2, 9.6, s[2] * 8.2, P.gold, nil, R(45, 45, 0))
	end
end)

-- AuroraCrystal: ~8 tall
model("AuroraCrystal", function()
	B(6, 1.6, 5, 0, 0.8, 0, P.stone, nil, R(0, 20, 0))
	B(3.6, 1.2, 3.2, 0.6, 2.0, 0.2, P.snow, nil, R(0, 50, 0))
	for i, c in ipairs({
		{ 0, 5, 0, 1.8, 0 },
		{ -1.8, 3.4, 0.8, 1.2, 18 },
		{ 1.8, 3.6, -0.6, 1.3, -16 },
		{ 0.6, 3, 1.8, 1, 10 },
	}) do
		local col = GEMS[(i - 1) % 3 + 1]
		local h = c[2]
		B(c[4], h, c[4], c[1], 1.6 + h / 2, c[3], col, { neon = true }, R(c[5], 45, 0))
		B(c[4] * 0.7, c[4] * 0.7, c[4] * 0.7, c[1], 1.6 + h + c[4] * 0.1, c[3], col, { neon = true }, R(45, 45, c[5]))
	end
end)

-- IceTopiary: ~13 tall
model("IceTopiary", function()
	B(3.4, 2.4, 3.4, 0, 1.2, 0, P.gold)
	B(3.8, 0.6, 3.8, 0, 2.6, 0, P.navy)
	B(0.8, 1.6, 0.8, 0, 3.6, 0, P.stone)
	for k = 0, 3 do
		local s = 5.4 - k * 1.2
		B(s, 2.2, s, 0, 5.4 + k * 2.2, 0, k % 2 == 0 and P.ice or P.white, nil, R(0, 45 * (k % 2), 0))
	end
	B(1.6, 1.6, 0.6, 0, 14.2, 0, P.gold, nil, R(0, 0, 45))
end)

local names = {}
for _, m in ipairs(kit:GetChildren()) do
	local n = 0
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	table.insert(names, m.Name .. " " .. n)
end
return table.concat(names, ", ")
