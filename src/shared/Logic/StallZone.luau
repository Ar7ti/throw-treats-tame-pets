--!strict
-- Pure rules of a walk-in zone, used by every walk-in zone (Shared/Zones/WalkIn: Food Shop stall, Sell stall,
-- Map.Shops pads, the dumbbell BUY circle, the slot shop circle on the server); Lune-tested in tests/StallZone.spec.
-- the zone is a vertical
-- cylinder. The old rule measured the root in the zone part's own space as a box, and the owner's ZonePad is a
-- Cylinder part lying on its side (its X axis is up), so "footprint" mixed height with width.
-- StallZone.Inside(cylinder, box, margin, below) -> is the character inside?
-- cylinder = { X, Z (axis, world), Base (bottom Y), Radius, Height }, box = the character's world box
-- { MinX, MaxX, MinY, MaxY, MinZ, MaxZ } (its body parts, not only the root). Inside = the box's closest point
-- to the axis is within Radius + margin horizontally, and the box's feet-to-head span overlaps the cylinder
-- from `below` studs under its base up to its top (+ margin). A tall avatar, a jump and standing on the rim count.
-- StallZone.Sane(cylinder, box, rootX, rootZ, margin, maxBox, rootSlack) -> may the SERVER believe this box? (no
-- extent above maxBox, the root within Radius + margin + rootSlack of the axis: a stretched box is refused)
-- StallZone.Grow(box?,cx, cy, cz, hx, hy, hz) -> box adds a part (centre, half extents) to a box (nil = empty)
-- StallZone.Extent(right, up, look, size) -> hx, hy, hz the world half extents of a turned part (its axes as
-- unit vectors, its Size)
-- StallZone.new() -> state; StallZone.Step(state, inside, canShow, current, window) -> "Open" | "Close" | nil
-- Entering arms ONE open, which waits until the HUD can show it (no throw cutscene, no training, no overlay)
-- instead of being spent while nothing can be seen. Leaving closes it (only if it is still ours) and re-arms.
-- A window the player closed with X (or replaced) stays closed until they leave and come back.
-- StallZone.Reset(state, current, window) -> "Close" | nil a new character (respawn): our open window closes
-- (the new character is not standing there yet) and the next step decides from scratch.
local StallZone = {}

export type Point = { X: number, Y: number, Z: number }
export type Cylinder = { X: number, Z: number, Base: number, Radius: number, Height: number }
export type Box = { MinX: number, MaxX: number, MinY: number, MaxY: number, MinZ: number, MaxZ: number }
export type State = { Within: boolean, Pending: boolean }

function StallZone.Inside(cylinder: Cylinder, box: Box, margin: number, below: number): boolean
	local px = math.clamp(cylinder.X, box.MinX, box.MaxX)
	local pz = math.clamp(cylinder.Z, box.MinZ, box.MaxZ)
	local dx, dz = px - cylinder.X, pz - cylinder.Z
	local reach = cylinder.Radius + margin
	return dx * dx + dz * dz <= reach * reach
		and box.MinY <= cylinder.Base + cylinder.Height + margin
		and box.MaxY >= cylinder.Base - below
end

-- Server sanity (judge round 1): the box comes from client-simulated parts, so a limb flung away (or detached) can
-- stretch it to reach a cylinder from far off. A box is believable when no extent is above `maxBox` studs and the
-- root (rootX, rootZ) is within Radius + margin + rootSlack of the axis.
function StallZone.Sane(
	cylinder: Cylinder,
	box: Box,
	rootX: number,
	rootZ: number,
	margin: number,
	maxBox: number,
	rootSlack: number
): boolean
	if box.MaxX - box.MinX > maxBox or box.MaxY - box.MinY > maxBox or box.MaxZ - box.MinZ > maxBox then
		return false
	end
	local dx, dz = rootX - cylinder.X, rootZ - cylinder.Z
	local reach = cylinder.Radius + margin + rootSlack
	return dx * dx + dz * dz <= reach * reach
end

function StallZone.Grow(box: Box?, cx: number, cy: number, cz: number, hx: number, hy: number, hz: number): Box
	if not box then
		return { MinX = cx - hx, MaxX = cx + hx, MinY = cy - hy, MaxY = cy + hy, MinZ = cz - hz, MaxZ = cz + hz }
	end
	box.MinX = math.min(box.MinX, cx - hx)
	box.MaxX = math.max(box.MaxX, cx + hx)
	box.MinY = math.min(box.MinY, cy - hy)
	box.MaxY = math.max(box.MaxY, cy + hy)
	box.MinZ = math.min(box.MinZ, cz - hz)
	box.MaxZ = math.max(box.MaxZ, cz + hz)
	return box
end

function StallZone.Extent(right: Point, up: Point, look: Point, size: Point): (number, number, number)
	local sx, sy, sz = size.X / 2, size.Y / 2, size.Z / 2
	-- a part's local X/Y/Z run along right / up / -look; the sign does not matter for half extents
	local hx = math.abs(right.X) * sx + math.abs(up.X) * sy + math.abs(look.X) * sz
	local hy = math.abs(right.Y) * sx + math.abs(up.Y) * sy + math.abs(look.Y) * sz
	local hz = math.abs(right.Z) * sx + math.abs(up.Z) * sy + math.abs(look.Z) * sz
	return hx, hy, hz
end

function StallZone.new(): State
	return { Within = false, Pending = false }
end

function StallZone.Reset(state: State, current: string?, window: string): string?
	local was = state.Within
	state.Within = false
	state.Pending = false
	return if was and current == window then "Close" else nil
end

function StallZone.Step(state: State, inside: boolean, canShow: boolean, current: string?, window: string): string?
	if inside and not state.Within then
		state.Within = true
		state.Pending = true
	elseif not inside and state.Within then
		state.Within = false
		state.Pending = false
		return if current == window then "Close" else nil
	end
	if state.Within and state.Pending and canShow then
		state.Pending = false
		return if current ~= window then "Open" else nil
	end
	return nil
end

return StallZone
