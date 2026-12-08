--# selene: allow(deprecated, unused_variable)
-- Exported verbatim (stylua-formatted only) from ServerStorage.MapKitLib in place 121769827072573, the shared helper
-- every biome build script requires. If the place copy is lost, paste this file back as that ModuleScript.
-- Map kit helpers for stud-style props (Throw Treats). Edit-time only.
local L = {}
local A = math.rad
L.C = Color3.fromRGB
local SURF = { "Top", "Bottom", "Left", "Right", "Front", "Back" }
L.cur = nil
function L.B(sx, sy, sz, x, y, z, col, f, rot)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = Vector3.new(sx, sy, sz)
	p.CFrame = CFrame.new(x, y, z) * (rot or CFrame.identity)
	p.Color = col
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	f = f or {}
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if f.neon then
		p.Material = Enum.Material.Neon
	elseif f.face then
		p.Material = Enum.Material.SmoothPlastic
	else
		p.Material = Enum.Material.Plastic
		for _, s in ipairs(SURF) do
			p[s .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	if f.glass then
		p.Material = Enum.Material.Glass
		p.Transparency = f.glass
	end
	if math.min(sx, sy, sz) < 1 then
		p.CastShadow = false
	end
	p.Parent = L.cur
	return p
end
function L.ball(r, x, y, z, col, col2)
	local B = L.B
	B(2 * r, 1.2 * r, 1.4 * r, x, y, z, col)
	B(1.4 * r, 1.2 * r, 2 * r + 0.04, x, y, z, col2 or col)
	B(1.6 * r, 0.42 * r, 1.6 * r, x, y + 0.8 * r, z, col2 or col)
	B(1.6 * r, 0.42 * r, 1.6 * r, x, y - 0.8 * r, z, col)
	B(0.9 * r, 0.3 * r, 0.9 * r, x, y + 1.15 * r, z, col)
end
function L.R(x, y, z)
	return CFrame.Angles(A(x or 0), A(y or 0), A(z or 0))
end
function L.kit(biome)
	local root = game.ServerStorage:FindFirstChild("MapKit") or Instance.new("Folder", game.ServerStorage)
	root.Name = "MapKit"
	local k = root:FindFirstChild(biome)
	if k then
		k:Destroy()
	end
	k = Instance.new("Folder")
	k.Name = biome
	k.Parent = root
	return k
end
function L.model(kit, name, fn)
	local m = Instance.new("Model")
	m.Name = name
	L.cur = m
	fn()
	m.WorldPivot = CFrame.new()
	m.Parent = kit
	L.cur = nil
	return m
end
function L.light(part, col, range, bright)
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range or 10
	l.Brightness = bright or 1
	l.Parent = part
	return l
end
function L.info(biome)
	local b = workspace.Biomes[biome]
	local fy, z0, z1 = -1e9, -1e9, 1e9
	for _, p in ipairs(b.FloorSegments:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "CrossLine" and p.Name ~= "BorderLine" then
			fy = math.max(fy, p.Position.Y + p.Size.Y / 2)
			z0 = math.max(z0, p.Position.Z + p.Size.Z / 2)
			z1 = math.min(z1, p.Position.Z - p.Size.Z / 2)
		end
	end
	local inner, outer = nil, nil
	local ws = b:FindFirstChild("WallSegments")
	if ws then
		for _, s in ipairs(ws:GetChildren()) do
			for _, p in ipairs(s:GetChildren()) do
				if p:IsA("BasePart") then
					local top = p.Position.Y + p.Size.Y / 2
					if p.Size.X <= 40 then
						inner = math.max(inner or -1e9, top)
					else
						outer = math.max(outer or -1e9, top)
					end
				end
			end
		end
	end
	return { b = b, fy = fy, z0 = z0, z1 = z1, inner = inner, outer = outer }
end
function L.placer(biome, kitName)
	local I = L.info(biome)
	local b = I.b
	local props = b:FindFirstChild("Props") or Instance.new("Folder", b)
	props.Name = "Props"
	props:ClearAllChildren()
	local kit = game.ServerStorage.MapKit[kitName or biome]
	local P = { I = I, props = props, placed = {} }
	function P.folder(n)
		local f = props:FindFirstChild(n) or Instance.new("Folder", props)
		f.Name = n
		return f
	end
	function P.free(pos, r)
		for _, q in ipairs(P.placed) do
			if
				(Vector2.new(q.p.X, q.p.Z) - Vector2.new(pos.X, pos.Z)).Magnitude < (q.r + r)
				and math.abs(q.p.Y - pos.Y) < 6
			then
				return false
			end
		end
		return true
	end
	function P.place(name, pos, yaw, scale, fold, radius, force)
		scale = scale or 1
		local r = (radius or 2) * scale
		if not force and not P.free(pos, r) then
			return nil
		end
		local m = kit[name]:Clone()
		m.Parent = P.folder(fold or name)
		if scale ~= 1 then
			m:ScaleTo(scale)
		end
		m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, A(yaw or 0), 0))
		table.insert(P.placed, { p = pos, r = r })
		return m
	end
	function P.count()
		local n = 0
		for _, d in ipairs(props:GetDescendants()) do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end
	return P
end
function L.trim(props, budget, order)
	local function cnt()
		local n = 0
		for _, d in ipairs(props:GetDescendants()) do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end
	for _, fname in ipairs(order) do
		local f = props:FindFirstChild(fname)
		if f then
			local list = f:GetChildren()
			local i = 2
			while cnt() > budget and i <= #list do
				list[i]:Destroy()
				i += 2
			end
		end
		if cnt() <= budget then
			break
		end
	end
	return cnt()
end
-- Wedge with studs (slope faces -Z toward +Y by default, like Roblox WedgePart)
function L.W(sx, sy, sz, x, y, z, col, f, rot)
	local p = L.B(sx, sy, sz, x, y, z, col, f, rot)
	local w = Instance.new("WedgePart")
	for _, k in ipairs({
		"Anchored",
		"Size",
		"CFrame",
		"Color",
		"CanCollide",
		"CanTouch",
		"CanQuery",
		"Material",
		"CastShadow",
		"Transparency",
	}) do
		w[k] = p[k]
	end
	for _, s in ipairs(SURF) do
		w[s .. "Surface"] = p[s .. "Surface"]
	end
	w.Parent = p.Parent
	p:Destroy()
	return w
end
-- Zone gate / ground folder that survives placer resets: Biomes/<b>/<name>
function L.zoneFolder(biome, name)
	local b = workspace.Biomes[biome]
	local f = b:FindFirstChild(name)
	if f then
		f:Destroy()
	end
	f = Instance.new("Model")
	f.Name = name
	f.Parent = b
	L.cur = f
	return f
end
-- Z-FIGHT PASS for any orientation: same-facing faces on one plane that overlap -> push the smaller part's face out by EPS.
-- Works across models inside the container (ground strips, overlapping props). Yields while scanning.
function L.zfix(container, EPS)
	EPS = EPS or 0.05
	local parts = {}
	for _, d in ipairs(container:GetDescendants()) do
		if (d.ClassName == "Part" or d.ClassName == "WedgePart") and d.Transparency < 1 then
			table.insert(parts, d)
		end
	end
	local function faces(p)
		local cf, s = p.CFrame, p.Size
		local ax = { cf.RightVector, cf.UpVector, cf.LookVector }
		local sz = { s.X, s.Y, s.Z }
		local f = {}
		for i = 1, 3 do
			local j, k = (i % 3) + 1, ((i + 1) % 3) + 1
			for _, sg in ipairs({ 1, -1 }) do
				local n = ax[i] * sg
				table.insert(f, {
					n = n,
					c = cf.Position + n * sz[i] / 2,
					u = ax[j],
					hu = sz[j] / 2,
					v = ax[k],
					hv = sz[k] / 2,
					i = i,
					sg = sg,
				})
			end
		end
		return f
	end
	local CELL = 8
	local fixes = 0
	for pass = 1, 3 do
		local grid = {}
		local F = {}
		for idx, p in ipairs(parts) do
			F[idx] = faces(p)
			local pos, r = p.Position, p.Size.Magnitude / 2
			for x = math.floor((pos.X - r) / CELL), math.floor((pos.X + r) / CELL) do
				for z = math.floor((pos.Z - r) / CELL), math.floor((pos.Z + r) / CELL) do
					local key = x .. "," .. z
					grid[key] = grid[key] or {}
					table.insert(grid[key], idx)
				end
			end
		end
		local seen = {}
		local changed = 0
		local cnt = 0
		for _, list in pairs(grid) do
			for a = 1, #list do
				for b = a + 1, #list do
					local ia, ib = list[a], list[b]
					if ia > ib then
						ia, ib = ib, ia
					end
					local key = ia * 65536 + ib
					if not seen[key] then
						seen[key] = true
						local pa, pb = parts[ia], parts[ib]
						if math.abs(pa.Position.Y - pb.Position.Y) < (pa.Size.Magnitude + pb.Size.Magnitude) / 2 then
							for _, fa in ipairs(F[ia]) do
								for _, fb in ipairs(F[ib]) do
									if fa.n:Dot(fb.n) > 0.999 and math.abs((fb.c - fa.c):Dot(fa.n)) < 0.012 then
										local umin, umax, vmin, vmax = 1e9, -1e9, 1e9, -1e9
										for _, su in ipairs({ -1, 1 }) do
											for _, sv in ipairs({ -1, 1 }) do
												local q = fb.c + fb.u * fb.hu * su + fb.v * fb.hv * sv - fa.c
												local uu, vv = q:Dot(fa.u), q:Dot(fa.v)
												umin = math.min(umin, uu)
												umax = math.max(umax, uu)
												vmin = math.min(vmin, vv)
												vmax = math.max(vmax, vv)
											end
										end
										if
											math.min(umax, fa.hu) - math.max(umin, -fa.hu) > 0.02
											and math.min(vmax, fa.hv) - math.max(vmin, -fa.hv) > 0.02
										then
											local va, vb =
												pa.Size.X * pa.Size.Y * pa.Size.Z, pb.Size.X * pb.Size.Y * pb.Size.Z
											local p, f = pa, fa
											if vb < va then
												p, f = pb, fb
											end
											local grow = Vector3.new(
												f.i == 1 and EPS or 0,
												f.i == 2 and EPS or 0,
												f.i == 3 and EPS or 0
											)
											p.Size += grow
											p.CFrame += f.n * EPS / 2
											changed += 1
											F[ia] = faces(pa)
											F[ib] = faces(pb)
										end
									end
								end
							end
						end
					end
					cnt += 1
					if cnt % 4000 == 0 then
						task.wait()
					end
				end
			end
		end
		fixes += changed
		if changed == 0 then
			break
		end
	end
	return fixes, #parts
end
return L
