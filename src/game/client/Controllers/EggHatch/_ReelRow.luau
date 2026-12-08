--!strict
-- Helper of Controllers/EggHatch: one horizontal reel. A dark rounded window with a gold centre
-- marker; the strip (Logic/HatchReel.Strip: fillers from the real odds, the server's pet at StopIndex) slides under
-- it. Only PoolSize card frames exist (Logic/HatchReel.PoolSize, <= 10): Update(offset) moves them and re-assigns the
-- cards that scroll in. While the strip blurs past (faster than Config BlurSpeed cards / s) the cards show only their
-- rarity colour; as it slows the 3D pets come into focus (template Clone()s from _HatchView, one model per frame).
-- The won card flips (Flip(u)) to its winner face: brighter, a rarity glow, the pet bigger, its name.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HatchReel = require(ReplicatedStorage.Shared.Logic.HatchReel)
local Config = require(ReplicatedStorage.Shared.Config.HatchReel)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local View = require(script.Parent._HatchView)

local Row = {}
Row.__index = Row

local FONT = Enum.Font.FredokaOne
local CARD_FACE = Color3.fromRGB(26, 36, 64)
local CARD_WIN = Color3.fromRGB(44, 58, 98)
local ROW_FACE = Color3.fromRGB(12, 20, 40)
local GOLD = Color3.fromRGB(255, 210, 70)
local OUTLINE = Color3.fromRGB(8, 12, 26)
Row.BlurSpeed = 11 -- cards per second above which the pets are a rarity-coloured blur

export type Options = {
	Parent: GuiObject,
	Cards: { string },
	StopIndex: number,
	Result: { Id: string, Mutation: string },
	Width: number,
	CardWidth: number,
	CardHeight: number,
	Gap: number,
	Y: number, -- centre, px from the top of the parent
	Scale: number,
	Templates: { [string]: View.Template },
}

type Card = {
	Frame: Frame,
	Stroke: UIStroke,
	Blur: Frame,
	Bar: Frame,
	BarText: TextLabel?,
	Viewport: ViewportFrame,
	Camera: Camera,
	Index: number,
	Key: string?,
	Model: Model?,
}

local function rarityOf(petId: string): Rarities.Rarity
	local pet = Pets.ById[petId]
	return Rarities.ById[pet and pet.Rarity or "Common"] or Rarities.List[1]
end

local function label(name: string, text: string, parent: Instance): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = FONT
	item.Text = text
	item.TextScaled = true
	item.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE
	stroke.Thickness = 2
	stroke.Parent = item
	item.Parent = parent
	return item
end

function Row.new(o: Options)
	local self = setmetatable({}, Row)
	self.Options = o
	self.Pitch = o.CardWidth + o.Gap
	local pad = HatchReel.RowPad(o.Scale, Config.Card)
	local frame = Instance.new("Frame")
	frame.Name = "ReelRow"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(o.Width, o.CardHeight + pad * 2)
	frame.Position = UDim2.new(0.5, 0, 0, o.Y)
	frame.BackgroundColor3 = ROW_FACE
	frame.BackgroundTransparency = 0.12
	frame.ZIndex = 10
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, pad + 6)
	corner.Parent = frame
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(140, 190, 255)
	edge.Transparency = 0.45
	edge.Thickness = math.max(2, 3 * o.Scale)
	edge.Parent = frame
	self.Frame = frame
	self.Edge = edge

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.Size = UDim2.new(1, -pad * 2, 1, -pad * 2)
	window.Position = UDim2.fromOffset(pad, pad)
	window.ZIndex = 11
	window.Parent = frame
	self.Window = window
	self.HalfWidth = (o.Width - pad * 2) / 2

	local cornerRadius = math.max(6, math.floor(12 * o.Scale))
	local strokeWidth = math.max(2, math.floor(4 * o.Scale + 0.5))
	local showBarText = o.CardHeight >= 110
	local aspect = (o.CardWidth - 6) / (o.CardHeight * 0.78)
	self.Aspect = aspect
	self.Pool = {} :: { Card }
	for _ = 1, HatchReel.PoolSize(self.Pitch, self.HalfWidth) do
		local card = Instance.new("Frame")
		card.Name = "Card"
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Size = UDim2.fromOffset(o.CardWidth, o.CardHeight)
		card.Position = UDim2.new(0, -o.CardWidth * 2, 0.5, 0)
		card.BackgroundColor3 = CARD_FACE
		card.ZIndex = 12
		card.Visible = false
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, cornerRadius)
		c.Parent = card
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = strokeWidth
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = card
		local blur = Instance.new("Frame")
		blur.Name = "Blur"
		blur.Size = UDim2.fromScale(1, 1)
		blur.BackgroundTransparency = 0.35
		blur.ZIndex = 13
		blur.Visible = false
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, cornerRadius)
		bc.Parent = blur
		local streak = Instance.new("UIGradient")
		streak.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		streak.Parent = blur
		blur.Parent = card
		local viewport, camera = View.Viewport("Pet")
		viewport.AnchorPoint = Vector2.new(0.5, 0)
		viewport.Position = UDim2.new(0.5, 0, 0, 3)
		viewport.Size = UDim2.new(1, -6, 0.78, 0)
		viewport.ZIndex = 14
		viewport.Parent = card
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 1, -math.max(3, strokeWidth))
		bar.Size = UDim2.new(1, -math.max(6, strokeWidth * 2), 0.15, 0)
		bar.BorderSizePixel = 0
		bar.ZIndex = 15
		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UDim.new(0.5, 0)
		barCorner.Parent = bar
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
		shade.Parent = bar
		bar.Parent = card
		local barText: TextLabel? = nil
		if showBarText then
			local text = label("Rarity", "", bar)
			text.Size = UDim2.fromScale(1, 1)
			text.ZIndex = 16
			barText = text
		end
		card.Parent = window
		table.insert(self.Pool, {
			Frame = card,
			Stroke = stroke,
			Blur = blur,
			Bar = bar,
			BarText = barText,
			Viewport = viewport,
			Camera = camera,
			Index = 0,
			Key = nil,
			Model = nil,
		})
	end

	-- the centre marker: a gold bar with a notch above and below (over the cards)
	local marker = Instance.new("Frame")
	marker.Name = "Marker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.new(0, math.max(3, math.floor(5 * o.Scale)), 1, pad)
	marker.BackgroundColor3 = GOLD
	marker.BorderSizePixel = 0
	marker.ZIndex = 30
	local markerStroke = Instance.new("UIStroke")
	markerStroke.Color = OUTLINE
	markerStroke.Thickness = math.max(1, 2 * o.Scale)
	markerStroke.Parent = marker
	marker.Parent = frame
	for _, top in { true, false } do
		local notch = Instance.new("Frame")
		notch.Name = if top then "NotchTop" else "NotchBottom"
		local size = math.max(10, math.floor(22 * o.Scale))
		notch.Size = UDim2.fromOffset(size, size)
		notch.AnchorPoint = Vector2.new(0.5, 0.5)
		notch.Position = UDim2.fromScale(0.5, if top then 0 else 1)
		notch.Rotation = 45
		notch.BackgroundColor3 = GOLD
		notch.BorderSizePixel = 0
		notch.ZIndex = 31
		local s = Instance.new("UIStroke")
		s.Color = OUTLINE
		s.Thickness = math.max(1, 2 * o.Scale)
		s.Parent = notch
		notch.Parent = frame
	end
	self.Marker = marker

	-- dark fades at both ends of the window: cards come out of the dark and go back into it
	for _, left in { true, false } do
		local fade = Instance.new("Frame")
		fade.Name = if left then "FadeLeft" else "FadeRight"
		fade.BackgroundColor3 = ROW_FACE
		fade.BorderSizePixel = 0
		fade.Size = UDim2.fromScale(0.18, 1)
		fade.Position = UDim2.fromScale(if left then 0 else 0.82, 0)
		fade.ZIndex = 25
		local g = Instance.new("UIGradient")
		g.Transparency = if left then NumberSequence.new(0, 1) else NumberSequence.new(1, 0)
		g.Parent = fade
		fade.Parent = window
	end

	frame.Parent = o.Parent
	self.Offset = 0
	self.Winner = nil :: Card?
	self.Won = false
	return self
end

function Row:_assign(card: Card, index: number, blur: boolean)
	local o = self.Options
	local petId = o.Cards[index]
	local mutation = if index == o.StopIndex then o.Result.Mutation else "None"
	if card.Index ~= index then
		card.Index = index
		local rarity = rarityOf(petId)
		local colour = Color3.fromHex(rarity.Color)
		card.Stroke.Color = colour
		card.Blur.BackgroundColor3 = colour
		card.Bar.BackgroundColor3 = colour
		if card.BarText then
			card.BarText.Text = string.upper(rarity.Name)
			card.BarText.TextColor3 = if rarity.Id == "Common" or rarity.Id == "Secret"
				then Color3.fromRGB(40, 46, 70)
				else Color3.new(1, 1, 1)
			local stroke = card.BarText:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Enabled = not (rarity.Id == "Common" or rarity.Id == "Secret")
			end
		end
	end
	card.Blur.Visible = blur
	card.Viewport.Visible = not blur
	if blur then
		return
	end
	local key = View.Key(petId, mutation)
	if card.Key == key then
		return
	end
	local template = o.Templates[key] or o.Templates[View.Key(petId, "None")]
	if not template then
		return -- not built yet: the next Update tries again
	end
	if card.Model then
		card.Model:Destroy()
	end
	local model = template.Model:Clone()
	model.Parent = card.Viewport
	card.Model = model
	card.Key = key
	card.Camera.CFrame = View.CameraFor(template, self.Aspect)
end

-- Moves the strip so `offset` is under the marker; speed in cards / s decides blur or focus.
function Row:Update(offset: number, cardsPerSecond: number)
	self.Offset = offset
	local o = self.Options
	local first, last = HatchReel.Visible(offset, self.Pitch, self.HalfWidth, #o.Cards)
	local blur = cardsPerSecond > Row.BlurSpeed
	for k, card in self.Pool do
		local index = first + k - 1
		if index > last then
			card.Frame.Visible = false
		else
			local x = (index - 1) * self.Pitch - offset + self.HalfWidth
			card.Frame.Position = UDim2.new(0, x, 0.5, 0)
			card.Frame.Visible = true
			self:_assign(card, index, blur)
			if index == o.StopIndex then
				self.Winner = card
			elseif self.Winner == card then
				self.Winner = nil
			end
		end
	end
end

-- The reel landed: the marker and the row edge light up in the result's rarity colour.
function Row:Land()
	local colour = Color3.fromHex(rarityOf(self.Options.Result.Id).Color)
	self.Edge.Color = colour
	self.Edge.Transparency = 0
	self.Marker.BackgroundColor3 = Color3.new(1, 1, 1)
end

-- Flip of the won card (u 0..1, Logic/HatchReel.Flip): shrink edge-on, turn to the winner face, bounce back bigger.
function Row:Flip(u: number)
	local card = self.Winner
	if not card then
		return
	end
	local o = self.Options
	local x, face = HatchReel.Flip(u)
	local grow = if face then 1.08 else 1
	card.Frame.Size = UDim2.fromOffset(o.CardWidth * math.max(0, x) * grow, o.CardHeight * grow)
	card.Frame.ZIndex = 20
	if face and not self.Won then
		self.Won = true
		local rarity = rarityOf(o.Result.Id)
		local colour = Color3.fromHex(rarity.Color)
		card.Frame.BackgroundColor3 = CARD_WIN
		card.Stroke.Thickness = card.Stroke.Thickness * 1.6
		card.Stroke.Color = colour:Lerp(Color3.new(1, 1, 1), 0.25)
		card.Blur.Visible = false
		card.Viewport.Visible = true
		local glow = Instance.new("UIGradient")
		glow.Rotation = 90
		glow.Color = ColorSequence.new(colour:Lerp(Color3.new(1, 1, 1), 0.55), CARD_WIN)
		glow.Parent = card.Frame
		local mutation = Mutations.ById[o.Result.Mutation]
		if card.BarText then
			local pet = Pets.ById[o.Result.Id]
			local name = if pet then pet.Name else o.Result.Id
			card.BarText.Text =
				string.upper(if mutation and mutation.Id ~= "None" then `{mutation.Name} {name}` else name)
		end
	end
end

-- The won card's centre in the parent's coordinates (for the x1 finale to grow from it).
function Row:WinnerCentre(): Vector2?
	local card = self.Winner
	if not card then
		return nil
	end
	local parent = self.Options.Parent
	return card.Frame.AbsolutePosition + card.Frame.AbsoluteSize / 2 - parent.AbsolutePosition
end

function Row:SetTransparency(alpha: number)
	self.Frame.BackgroundTransparency = 0.12 + 0.88 * alpha
	self.Frame.Visible = alpha < 0.99
end

function Row:Destroy()
	self.Frame:Destroy()
	table.clear(self.Pool)
	self.Winner = nil
end

return Row
