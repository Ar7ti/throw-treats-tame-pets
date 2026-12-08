--!strict
-- Helper of Controllers/EggHatch: flat 2D effects built from Frames (no images, no text in images):
-- light rays, a soft glow, a screen flash, flying shell pieces, falling confetti and the rarity banner (the same
-- pill as the throw reveal's end-beat: Config/Throw.Gift.Banner colours, dark gradient pills with a moving shine for
-- Mythic / Secret, a rainbow pill for Rainbow). Animated pieces live in a Group stepped by the controller's one
-- Heartbeat; a finished piece destroys itself, Group:Destroy() destroys the rest (bounded, nothing left behind).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JuiceLogic = require(ReplicatedStorage.Shared.Logic.Juice)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Throw = require(ReplicatedStorage.Shared.Config.Throw)

local Fx = {}

local FONT = Enum.Font.FredokaOne
local OUTLINE = Color3.fromRGB(8, 12, 26)
local WHITE = Color3.new(1, 1, 1)
local BANNER = (Throw :: any).Gift.Banner

export type Step = (dt: number) -> boolean -- false = finished (its instance is destroyed)
export type Group = {
	Items: { { Step: Step, Instance: Instance? } },
	Step: (Group, number) -> (),
	Destroy: (Group) -> (),
}

function Fx.Group(): Group
	local group = { Items = {} } :: any
	function group.Step(self: Group, dt: number)
		for index = #self.Items, 1, -1 do
			local item = self.Items[index]
			local ok, alive = pcall(item.Step, dt)
			if not ok or not alive then
				if item.Instance then
					item.Instance:Destroy()
				end
				table.remove(self.Items, index)
			end
		end
	end
	function group.Destroy(self: Group)
		for _, item in self.Items do
			if item.Instance then
				item.Instance:Destroy()
			end
		end
		table.clear(self.Items)
	end
	return group
end

local function add(group: Group, step: Step, instance: Instance?)
	table.insert(group.Items, { Step = step, Instance = instance })
end

function Fx.Label(name: string, text: string, parent: Instance, zindex: number, thickness: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = FONT
	item.Text = text
	item.TextScaled = true
	item.TextColor3 = WHITE
	item.ZIndex = zindex
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE
	stroke.Thickness = thickness
	stroke.Parent = item
	item.Parent = parent
	return item
end

local function circle(parent: Instance, size: UDim2, colour: Color3, transparency: number, zindex: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = size
	frame.BackgroundColor3 = colour
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.ZIndex = zindex
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

export type Glow = { Frame: Frame, SetAlpha: (number) -> (), SetColor: (Color3) -> () }

-- A soft round glow (4 discs, fading outward). SetAlpha(0) = full, 1 = gone.
function Fx.Glow(parent: Instance, colour: Color3, size: number, centre: UDim2, zindex: number): Glow
	local holder = Instance.new("Frame")
	holder.Name = "Glow"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = centre
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.ZIndex = zindex
	holder.Parent = parent
	local discs = {}
	local base = { 0.82, 0.7, 0.55, 0.35 }
	for index, share in { 1, 0.78, 0.56, 0.34 } do
		discs[index] = circle(holder, UDim2.fromScale(share, share), colour, 1, zindex)
	end
	local function setAlpha(alpha: number)
		for index, disc in discs do
			disc.BackgroundTransparency = 1 - (1 - base[index]) * (1 - math.clamp(alpha, 0, 1))
		end
	end
	setAlpha(1)
	return {
		Frame = holder,
		SetAlpha = setAlpha,
		SetColor = function(c: Color3)
			for _, disc in discs do
				disc.BackgroundColor3 = c
			end
		end,
	}
end

export type Rays = { Frame: Frame, SetAlpha: (number) -> (), Speed: number }

-- Light rays turning behind something: `count` long thin wedges fading outward. Turning is stepped by the group.
function Fx.Rays(
	group: Group,
	parent: Instance,
	colour: Color3,
	count: number,
	radius: number,
	centre: UDim2,
	zindex: number,
	speed: number
): Rays
	local holder = Instance.new("Frame")
	holder.Name = "Rays"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = centre
	holder.Size = UDim2.fromOffset(radius * 2, radius * 2)
	holder.BackgroundTransparency = 1
	holder.ZIndex = zindex
	holder.Parent = parent
	local rays = {}
	for index = 1, count do
		local arm = Instance.new("Frame")
		arm.Name = "Arm"
		arm.Size = UDim2.fromScale(1, 1)
		arm.BackgroundTransparency = 1
		arm.Rotation = (index - 1) * 360 / count
		arm.ZIndex = zindex
		arm.Parent = holder
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 1)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0, radius * (if index % 2 == 0 then 0.16 else 0.26), 0.5, 0)
		ray.BackgroundColor3 = colour
		ray.BorderSizePixel = 0
		ray.ZIndex = zindex
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.55, 0.55),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		fade.Parent = ray
		ray.Parent = arm
		table.insert(rays, ray)
	end
	local object = { Frame = holder, Speed = speed } :: any
	function object.SetAlpha(alpha: number)
		for _, ray in rays do
			ray.BackgroundTransparency = math.clamp(alpha, 0, 1)
		end
	end
	object.SetAlpha(1)
	add(group, function(dt)
		if not holder.Parent then
			return false
		end
		holder.Rotation = (holder.Rotation + object.Speed * dt) % 360
		return true
	end)
	return object
end

-- A full-screen flash that fades out (peak = opacity at the start).
function Fx.Flash(group: Group, parent: Instance, colour: Color3, peak: number, seconds: number, zindex: number)
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = colour
	flash.BackgroundTransparency = 1 - peak
	flash.BorderSizePixel = 0
	flash.ZIndex = zindex
	flash.Parent = parent
	local t = 0
	add(group, function(dt)
		t += dt
		local u = t / seconds
		flash.BackgroundTransparency = 1 - peak * (1 - math.clamp(u, 0, 1)) ^ 2
		return u < 1
	end, flash)
end

-- Shell pieces bursting out of the egg (centre in parent px), spinning and falling.
function Fx.Pieces(
	group: Group,
	parent: Instance,
	colour: Color3,
	centre: Vector2,
	count: number,
	size: number,
	seconds: number,
	zindex: number
)
	local rng = Random.new()
	for index = 1, count do
		local piece = Instance.new("Frame")
		piece.Name = "Shell"
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		local s = size * rng:NextNumber(0.5, 1)
		piece.Size = UDim2.fromOffset(s, s * rng:NextNumber(0.6, 1))
		piece.BackgroundColor3 = colour:Lerp(WHITE, rng:NextNumber(0, 0.3))
		piece.BorderSizePixel = 0
		piece.ZIndex = zindex
		piece.Rotation = rng:NextNumber(0, 360)
		local stroke = Instance.new("UIStroke")
		stroke.Color = OUTLINE
		stroke.Thickness = math.max(1, size / 14)
		stroke.Parent = piece
		piece.Parent = parent
		local angle = (index / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local speed = size * rng:NextNumber(9, 15)
		local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed - size * 6
		local spin = rng:NextNumber(-540, 540)
		local x, y = centre.X, centre.Y
		local t = 0
		add(group, function(dt)
			t += dt
			vy += size * 40 * dt
			x += vx * dt
			y += vy * dt
			piece.Position = UDim2.fromOffset(x, y)
			piece.Rotation += spin * dt
			piece.BackgroundTransparency = math.clamp((t / seconds - 0.6) / 0.4, 0, 1)
			return t < seconds
		end, piece)
	end
end

-- Confetti over the whole screen (width x height px): coloured bits shot up from the bottom centre, tumbling down.
function Fx.Confetti(
	group: Group,
	parent: Instance,
	colours: { Color3 },
	count: number,
	width: number,
	height: number,
	scale: number,
	seconds: number,
	zindex: number
)
	local rng = Random.new()
	for index = 1, count do
		local bit = Instance.new("Frame")
		bit.Name = "Confetti"
		bit.AnchorPoint = Vector2.new(0.5, 0.5)
		local w = math.max(4, 16 * scale * rng:NextNumber(0.7, 1.2))
		bit.Size = UDim2.fromOffset(w, w * 0.45)
		bit.BackgroundColor3 = colours[(index - 1) % #colours + 1]
		bit.BorderSizePixel = 0
		bit.ZIndex = zindex
		bit.Parent = parent
		local fromLeft = index % 2 == 0
		local x = if fromLeft then width * 0.08 else width * 0.92
		local y = height * 0.95
		local vx = (if fromLeft then 1 else -1) * width * rng:NextNumber(0.15, 0.55)
		local vy = -height * rng:NextNumber(1.1, 1.8)
		local spin = rng:NextNumber(-720, 720)
		local wobble = rng:NextNumber(0, math.pi * 2)
		local t = 0
		add(group, function(dt)
			t += dt
			vy += height * 2.2 * dt
			vx *= 1 - math.min(1, 1.6 * dt)
			x += vx * dt
			y += vy * dt
			bit.Position = UDim2.fromOffset(x + math.sin(t * 9 + wobble) * 6 * scale, y)
			bit.Rotation += spin * dt
			bit.BackgroundTransparency = math.clamp((t / seconds - 0.75) / 0.25, 0, 1)
			return t < seconds
		end, bit)
	end
end

-- The rarity banner: a tilted pill sliding in (back-out) with the rarity name and the pet name under it.
function Fx.Banner(
	group: Group,
	parent: Instance,
	rarityId: string,
	mutation: string?,
	title: string,
	subtitle: string,
	top: number,
	scale: number,
	zindex: number
)
	local rarity = Rarities.ById[rarityId] or Rarities.List[1]
	local colour = Color3.fromHex(rarity.Color)
	local rainbow = mutation == "Rainbow"
	local special = if rainbow then nil else BANNER.Special[rarity.Id]
	local fill = if rainbow
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 80)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 220, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 110, 255)),
		})
		elseif special then ColorSequence.new(Color3.fromHex(special.From), Color3.fromHex(special.To))
		else ColorSequence.new(colour:Lerp(WHITE, 0.35), colour)
	local dark = rarity.Id == "Common" and not rainbow
	local width, height = BANNER.Width * scale * 1.15, BANNER.NameHeight * scale
	local pill = Instance.new("Frame")
	pill.Name = "RarityBanner"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Size = UDim2.fromOffset(width, height)
	pill.Position = UDim2.new(-0.4, 0, 0, top)
	pill.BackgroundColor3 = WHITE
	pill.BorderSizePixel = 0
	pill.Rotation = -3
	pill.ZIndex = zindex
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = math.max(2, 6 * scale)
	stroke.Color = if special then Color3.fromHex(special.Shine) else OUTLINE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = pill
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = if rainbow then 0 else 90
	gradient.Color = fill
	gradient.Parent = pill
	local textColour = if special
		then Color3.fromHex(special.Text)
		elseif dark then Color3.fromRGB(40, 46, 70)
		else WHITE
	local name = Fx.Label("Rarity", title, pill, zindex + 2, math.max(1.5, 4 * scale))
	name.Size = UDim2.new(1, -height * 0.6, 0.58, 0)
	name.Position = UDim2.new(0, height * 0.3, 0.04, 0)
	name.TextColor3 = textColour
	local sub = Fx.Label("PetName", subtitle, pill, zindex + 2, math.max(1, 3 * scale))
	sub.Size = UDim2.new(1, -height * 0.6, 0.34, 0)
	sub.Position = UDim2.new(0, height * 0.3, 0.6, 0)
	sub.TextColor3 = textColour
	if dark then
		for _, label in { name, sub } do
			local s = label:FindFirstChildOfClass("UIStroke")
			if s then
				s.Color = WHITE
			end
		end
	end
	local shine: Frame? = nil
	if (Rarities.Order[rarity.Id] or 1) >= Rarities.Order.Epic or rainbow then
		local band = Instance.new("Frame")
		band.Name = "Shine"
		band.Size = UDim2.fromScale(0.22, 1)
		band.BackgroundColor3 = if special then Color3.fromHex(special.Shine) else WHITE
		band.BorderSizePixel = 0
		band.ZIndex = zindex + 1
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Rotation = 20
		g.Parent = band
		local clip = Instance.new("Frame")
		clip.Name = "ShineClip"
		clip.Size = UDim2.fromScale(1, 1)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.ZIndex = zindex + 1
		clip.Parent = pill
		band.Parent = clip
		shine = band
	end
	pill.Parent = parent
	local t = 0
	add(group, function(dt)
		t += dt
		local k = JuiceLogic.BackOut(t / BANNER.SlideSeconds)
		pill.Position = UDim2.new(-0.4 + 0.9 * k, 0, 0, top)
		if shine then
			shine.Position = UDim2.fromScale(((t * 0.6) % 1.6) - 0.3, 0)
		end
		if rainbow then
			gradient.Offset = Vector2.new(math.sin(t * 1.5) * 0.25, 0)
		end
		return true
	end, nil)
	return pill
end

return Fx
