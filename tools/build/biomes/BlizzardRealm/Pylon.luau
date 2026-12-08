--# selene: allow(unused_variable)
-- Blizzard Realm (zone 14) kit: Pylon, an iced power pylon for the outer wall tops.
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

-- iced power pylon for the outer wall tops (cables are Beams between the attachments named Cable, added by Build)
model("Pylon", function()
	L.B(10, 1, 10, 0, 0.5, 0, P.snow)
	local top = 38
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local a = Vector3.new(c[1] * 4, 1, c[2] * 4)
		local b = Vector3.new(c[1] * 1.2, top, c[2] * 1.2)
		local len = (b - a).Magnitude
		BC(1, len, 1, CFrame.lookAt((a + b) / 2, b) * L.R(-90, 0, 0), P.steel)
	end
	for _, y in ipairs({ 18 }) do
		local w = 8 - y * 0.15
		L.B(w, 0.6, 0.6, 0, y, -w / 2, P.steel)
		L.B(w, 0.6, 0.6, 0, y, w / 2, P.steel)
		L.B(0.6, 0.6, w, -w / 2, y, 0, P.steel)
		L.B(0.6, 0.6, w, w / 2, y, 0, P.steel)
	end
	for _, y in ipairs({ 31, 25.5 }) do
		local w = y > 30 and 20 or 14
		L.B(w, 1, 1.2, 0, y, 0, P.steel)
		L.B(w - 1, 0.5, 1.4, 0, y + 0.75, 0, P.snow)
		for _, s in ipairs({ -1, 1 }) do
			local ins = L.B(0.7, 1.8, 0.7, s * (w / 2 - 0.6), y - 1.4, 0, P.ice)
			local a = Instance.new("Attachment")
			a.Name = "Cable"
			a.Position = Vector3.new(0, -0.9, 0)
			a.Parent = ins
		end
	end
	local lamp = L.B(1, 1, 1, 0, top + 1, 0, P.neon, { neon = true })
	lamp.Name = "Lamp"
	L.B(3, 0.6, 3, 0, top + 0.2, 0, P.slate)
end)
return "Pylon ok"
