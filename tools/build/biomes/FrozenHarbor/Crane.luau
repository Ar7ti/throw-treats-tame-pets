--# selene: allow(unused_variable)
-- Frozen Harbor (zone 16) kit: HarbourCrane, a wooden derrick whose boom reaches toward -X (over the dock, never over
-- the lane centre); child Model Load (a net of fish on a rope, pivot at the boom tip) swings via StormSwing.
-- Run in Studio Edit mode (tools/studio/studio_mcp.py luau <this file>); builds ServerStorage.MapKit.FrozenHarbor.<Name>.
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
local kit = folder(folder(game.ServerStorage, "MapKit"), "FrozenHarbor")
local C = L.C
local P = {
	navy = C(34, 58, 108),
	deepnavy = C(22, 34, 70),
	stone = C(58, 74, 110),
	white = C(244, 247, 252),
	ice = C(190, 224, 246),
	yellow = C(255, 198, 58),
	wood = C(152, 112, 78),
	darkwood = C(104, 74, 54),
	red = C(206, 60, 58),
	black = C(36, 38, 50),
	grey = C(150, 158, 176),
	rope = C(214, 186, 132),
	neon = C(255, 214, 110),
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
-- a bar of thickness t from a to b
local function bar(t, a, b, col, f)
	return BC(t, t, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), col, f)
end
local function lamp(p)
	p.Name = "Lamp"
	return p
end
model("HarbourCrane", function()
	L.B(6, 2, 6, 0, 1, 0, P.deepnavy)
	L.B(1.8, 30, 1.8, 0, 17, 0, P.darkwood)
	L.B(2.4, 1, 2.4, 0, 32.4, 0, P.white)
	local foot, tip = Vector3.new(-1, 5, 0), Vector3.new(-18, 22, 0)
	bar(1.3, foot, tip, P.wood)
	bar(0.25, Vector3.new(0, 31, 0), tip, P.black)
	bar(0.25, Vector3.new(0, 31, 0), Vector3.new(6, 2, 0), P.black)
	L.B(3, 3, 3, 3, 3.5, 0, P.yellow)
	L.B(1.6, 1.6, 1.6, tip.X, tip.Y, 0, P.black)
	local load = Instance.new("Model")
	load.Name = "Load"
	load.Parent = L.cur
	local keep = L.cur
	L.cur = load
	L.B(0.3, 8, 0.3, tip.X, tip.Y - 4.5, 0, P.black)
	L.B(1.6, 0.8, 0.6, tip.X, tip.Y - 8.6, 0, P.grey)
	local net = L.B(5, 5, 5, tip.X, tip.Y - 11.6, 0, P.rope, { face = true })
	net.Transparency = 0.4
	for k = 0, 3 do
		local x = tip.X - 1.2 + (k % 2) * 2.2
		local y = tip.Y - 13 + math.floor(k / 2) * 1.4
		L.B(0.9, 0.7, 2.6, x, y, -0.4 + k * 0.3, k % 2 == 0 and P.grey or P.navy)
	end
	load.WorldPivot = CFrame.new(tip)
	L.cur = keep
end)
return "Crane ok"
