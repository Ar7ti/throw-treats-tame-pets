--!strict
-- Helper (not a controller): the tap-to-buy upgrade card (Config/UpgradeSigns;
-- "the player just taps the green thing; not enough money -> it glows red"). Drawn into any LayerCollector laid out
-- by scale (the PET SLOTS board's SurfaceGui, Controllers/PlotSlotShop; the dumbbell sign's BillboardGui,
-- Controllers/PlotPresentation):
-- navy card / white title / green "Level N > Level N+1" / a small line of what the level gives /
-- a wide glossy button: drawn up-arrow + the price ("MAX" at the cap).
-- Card.Build(gui, kind, stroke) -> Card kind = the server's sign kind ("Slots" | "Dumbbell")
-- Card.Render(card, sign, owner) sign = Logic/UpgradeSigns.Slots / .Dumbbell; owner = may press it
-- A press: squash + click sound, then asks the server (Net function Config.Remote(kind)); the server checks owner,
-- reach, price and cap (invariant 1) and toasts "Need $X more" on a short tap. Bought -> "+1 LEVEL" floats up; the
-- texts follow the server's published attributes by themselves. Buy = green, breathing + a shine sweep; Short = red,
-- still; Max = grey, inert. Bounded: one Heartbeat drives every card's motion (disconnected when no card is left)
-- and skips cards beyond their gui's MaxDistance from the camera; a card leaves the set when its gui is destroyed;
-- one request in flight per card.
-- Fix round (judges, invariant 6): the same loop picks the owner's nearest sign within Config.Pill.Studs and
-- publishes it to Screens/UpgradeSign/_SignStore, so a >= 44 px on-screen BUY pill (Screens/UpgradeSign/
-- UpgradeSignPill) mirrors the card and runs the same press. A SurfaceGui coming back into view redraws once (a
-- Studio capture showed an off-screen card's old texture).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.UpgradeSigns)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Theme = require(ReplicatedStorage.Shared.Source.Features.App.Common.Theme)
local SignStore = require(ReplicatedStorage.Shared.Source.Features.App.Screens.UpgradeSign._SignStore)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local Card = {}

local Colors = Config.Colors
local Motion = Config.Motion

export type Card = {
	Gui: LayerCollector,
	Kind: string,
	State: string,
	Owner: boolean,
	Busy: boolean,
	PressedAt: number,
	Button: TextButton,
	Scale: UIScale,
	Face: UIGradient,
	Edge: UIStroke,
	Shine: Frame,
	ShineGradient: UIGradient,
	Price: TextLabel,
	Title: TextLabel,
	Level: TextLabel,
	Sub: TextLabel,
	Pop: TextLabel,
	PopScale: UIScale,
	Panel: Frame,
	Anchor: BasePart?, -- the part the gui is drawn on (Card.Mount)
	Sign: { [string]: any }?, -- the last sign drawn (Card.Render)
	InView: boolean, -- on screen and within MaxDistance at the last frame
}

local cards: { [Card]: true } = {}
local byGui: { [LayerCollector]: Card } = {}
local loop: RBXScriptConnection? = nil
local pickAt = 0
local target: Card? = nil -- the card the on-screen pill mirrors

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function corner(parent: Instance, radius: UDim)
	local item = Instance.new("UICorner")
	item.CornerRadius = radius
	item.Parent = parent
end

local function text(parent: Instance, name: string, color: string, position: UDim2, size: UDim2, stroke: number)
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = Theme.Font
	item.Text = ""
	item.TextColor3 = hex(color)
	item.TextScaled = true
	item.Position = position
	item.Size = size
	item.ZIndex = 4
	local outline = Instance.new("UIStroke")
	outline.Color = hex(Colors.Edge)
	outline.Thickness = stroke
	outline.Parent = item
	item.Parent = parent
	return item
end

-- A white up-arrow (triangle + stem) with a dark edge, drawn from frames: no font has to carry the glyph. The
-- triangle is a square turned 45 degrees whose lower half a gradient hides.
local function upArrow(parent: Instance, stroke: number)
	local box = Instance.new("Frame")
	box.Name = "Icon"
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromScale(0.05, 0.5)
	box.Size = UDim2.fromScale(0.72, 0.72)
	box.SizeConstraint = Enum.SizeConstraint.RelativeYY
	box.ZIndex = 4
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.BackgroundTransparency = 1
	head.Size = UDim2.fromScale(1, 0.5)
	head.ZIndex = 4
	local function layer(name: string, color: Color3, scale: number, y: number, z: number)
		local square = Instance.new("Frame")
		square.Name = name
		square.AnchorPoint = Vector2.new(0.5, 0.5)
		square.Position = UDim2.fromScale(0.5, y)
		square.Size = UDim2.fromScale(0.7071 * scale, 1.4142 * scale)
		square.Rotation = 45
		square.BackgroundColor3 = color
		square.BorderSizePixel = 0
		square.ZIndex = z
		local cut = Instance.new("UIGradient")
		cut.Rotation = 225 -- keeps the upper half of the diamond
		cut.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		cut.Parent = square
		square.Parent = head
	end
	layer("Edge", hex(Colors.Edge), 1.3, 1.1, 4)
	layer("Fill", Color3.new(1, 1, 1), 1, 1, 6)
	head.Parent = box
	local stem = Instance.new("Frame")
	stem.Name = "Stem"
	stem.AnchorPoint = Vector2.new(0.5, 0)
	stem.Position = UDim2.fromScale(0.5, 0.48)
	stem.Size = UDim2.fromScale(0.38, 0.5)
	stem.BackgroundColor3 = Color3.new(1, 1, 1)
	stem.BorderSizePixel = 0
	stem.ZIndex = 5
	local edge = Instance.new("UIStroke")
	edge.Color = hex(Colors.Edge)
	edge.Thickness = stroke
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = stem
	stem.Parent = box
	box.Parent = parent
end

local function palette(state: string)
	return if state == "Buy" then Colors.Buy elseif state == "Short" then Colors.Short else Colors.Max
end

local function setLook(card: Card)
	local set = palette(card.State)
	card.Face.Color = ColorSequence.new(hex(set.Top), hex(set.Bottom))
	card.Edge.Color = hex(set.Edge)
	card.Button.Active = card.Owner and card.State ~= "Max"
	card.Button.AutoButtonColor = false
end

local function anchorPosition(card: Card): Vector3?
	local anchor = card.Anchor
	return if anchor and anchor.Parent then anchor.Position else nil
end

-- The owner's nearest shown sign within Config.Pill.Studs (flat distance), published for the on-screen pill.
local function pick()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local best: Card? = nil
	if root and root:IsA("BasePart") then
		local bestDistance = Config.Pill.Studs
		for card in cards do
			local at = anchorPosition(card)
			if card.Owner and card.Sign and card.Gui.Enabled and at then
				local flat = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z).Magnitude
				if flat <= bestDistance then
					best, bestDistance = card, flat
				end
			end
		end
	end
	target = best
	local sign = best and best.Sign
	if best and sign then
		SignStore.Set({
			Shown = true,
			Kind = best.Kind,
			State = best.State,
			Title = sign.Title,
			LevelLine = sign.LevelLine,
			Price = if best.State == "Max" then Config.Texts.Max else sign.Price,
		})
	else
		SignStore.Set({ Shown = false })
	end
end

-- A SurfaceGui that was out of view may keep its old texture: change one invisible value so it redraws.
local function redraw(card: Card)
	card.Panel.BackgroundTransparency = if card.Panel.BackgroundTransparency == 0 then 0.001 else 0
end

local function step()
	local now = os.clock()
	if now >= pickAt then
		pickAt = now + Config.Pill.RefreshSeconds
		pick()
	end
	local camera = workspace.CurrentCamera
	for card in cards do
		if not card.Gui.Enabled then
			card.InView = false
			continue
		end
		-- bounded (invariant 4): no motion for a card beyond its MaxDistance or off screen
		local at = anchorPosition(card)
		local inView = true
		if camera and at then
			local maxDistance = (card.Gui :: any).MaxDistance
			local far = type(maxDistance) == "number"
				and maxDistance > 0
				and (at - camera.CFrame.Position).Magnitude > maxDistance
			local _, onScreen = camera:WorldToViewportPoint(at)
			inView = onScreen and not far
		end
		if inView and not card.InView and card.Gui:IsA("SurfaceGui") then
			redraw(card)
		end
		card.InView = inView
		if not inView then
			continue
		end
		local scale = 1
		local shine = false
		if card.State == "Buy" then
			local phase = (now % Motion.PulseSeconds) / Motion.PulseSeconds
			scale = 1 + Motion.PulseScale * (0.5 - 0.5 * math.cos(phase * math.pi * 2))
			shine = true
			card.ShineGradient.Offset = Vector2.new(((now % Motion.ShineSeconds) / Motion.ShineSeconds) * 2.4 - 1.2, 0)
		end
		local since = now - card.PressedAt
		local press = Motion.PressSeconds * 2
		if since < press then
			local k = since / press -- down for the first half, back up in the second
			scale = Motion.Squash + (1 - Motion.Squash) * math.abs(2 * k - 1)
		end
		card.Scale.Scale = scale
		card.Shine.Visible = shine
	end
end

-- "+1 LEVEL": grows with a bounce, holds, then rises and fades (Config.Motion). A newer pop cancels the older one.
local function pop(card: Card)
	local label = card.Pop
	local stroke = label:FindFirstChildOfClass("UIStroke")
	local token = (label:GetAttribute("PopToken") or 0) + 1
	label:SetAttribute("PopToken", token)
	label.Text = Config.Texts.Bought
	label.Visible = true
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.TextTransparency = 0
	card.PopScale.Scale = Motion.PopFrom
	if stroke then
		stroke.Transparency = 0
	end
	TweenService:Create(
		card.PopScale,
		TweenInfo.new(Motion.PopGrowSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = Motion.PopScale }
	):Play()
	task.delay(Motion.PopGrowSeconds + Motion.PopHoldSeconds, function()
		if label:GetAttribute("PopToken") ~= token or not label.Parent then
			return
		end
		local info = TweenInfo.new(Motion.PopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local fade = TweenService:Create(label, info, {
			Position = UDim2.fromScale(0.5, 0.5 - Motion.PopRise),
			TextTransparency = 1,
		})
		fade.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and label:GetAttribute("PopToken") == token then
				label.Visible = false
			end
		end)
		fade:Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
	end)
end

-- `quiet`: the on-screen pill plays its own click (Common/GameButton), so only the not-enough sound is left here.
local function press(card: Card, quiet: boolean?)
	if not card.Owner or card.State == "Max" or card.Busy then
		return
	end
	card.PressedAt = os.clock()
	if card.State == "Short" then
		soundController:PlaySFX(Config.Sounds.Short)
	elseif not quiet then
		soundController:PlaySFX(Config.Sounds.Press)
	end
	card.Busy = true
	task.spawn(function()
		local ok, result = pcall(function()
			return Net.Function(Config.Remote):InvokeServer(card.Kind)
		end)
		card.Busy = false
		local bought = ok and result == true
		-- ONE "+1 LEVEL" per buy (release fix 2026-11-26: the card and the pill both popped): on the pill when the
		-- pill was pressed, on the card when the card was tapped
		if bought and quiet then
			SignStore.Set({ PoppedAt = os.clock() })
		elseif bought and card.Gui.Parent then
			pop(card)
		end
		card.Gui:SetAttribute("LastResult", if bought then "Bought" else "Refused")
	end)
end

-- The on-screen pill presses the card it mirrors.
SignStore.Actions.Press = function()
	if target and cards[target] then
		press(target, true)
	end
end

function Card.Build(gui: LayerCollector, kind: string, stroke: number): Card
	local panel = Instance.new("Frame")
	panel.Name = "Card"
	panel.BackgroundColor3 = Color3.new(1, 1, 1)
	panel.BorderSizePixel = 0
	panel.Size = UDim2.fromScale(1, 1)
	panel.ZIndex = 1
	corner(panel, UDim.new(0.1, 0))
	local face = Instance.new("UIGradient")
	face.Rotation = 90
	face.Color = ColorSequence.new(hex(Colors.Panel), hex(Colors.PanelBottom))
	face.Parent = panel
	local rim = Instance.new("UIStroke")
	rim.Color = hex(Colors.Edge)
	rim.Thickness = stroke * 2
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = panel
	panel.Parent = gui

	local title = text(panel, "Title", Colors.Title, UDim2.fromScale(0.05, 0.04), UDim2.fromScale(0.9, 0.21), stroke)
	local level = text(panel, "Level", Colors.Level, UDim2.fromScale(0.06, 0.26), UDim2.fromScale(0.88, 0.15), stroke)
	local sub = text(panel, "Sub", Colors.Sub, UDim2.fromScale(0.1, 0.42), UDim2.fromScale(0.8, 0.1), stroke * 0.7)

	local holder = Instance.new("Frame")
	holder.Name = "BuyHolder"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.5, 0.76)
	holder.Size = UDim2.fromScale(0.86, 0.34)
	holder.ZIndex = 2
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	holder.Parent = panel

	local button = Instance.new("TextButton")
	button.Name = "Buy"
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.BorderSizePixel = 0
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 2
	corner(button, UDim.new(0.28, 0))
	local buttonFace = Instance.new("UIGradient")
	buttonFace.Rotation = 90
	buttonFace.Parent = button
	local edge = Instance.new("UIStroke")
	edge.Thickness = stroke * 1.5
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = button
	button.Parent = holder

	-- the gloss: a soft white band over the upper half
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.72
	gloss.BorderSizePixel = 0
	gloss.Position = UDim2.fromScale(0.04, 0.06)
	gloss.Size = UDim2.fromScale(0.92, 0.4)
	gloss.ZIndex = 3
	gloss.Active = false
	corner(gloss, UDim.new(0.5, 0))
	gloss.Parent = button

	-- the shine: a light stripe (a gradient band, moved by its Offset) that sweeps across a green button
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 3
	shine.Active = false
	shine.Visible = false
	corner(shine, UDim.new(0.28, 0))
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Parent = shine
	shine.Parent = button

	upArrow(button, stroke)
	local price =
		text(button, "Price", Colors.Text, UDim2.fromScale(0.26, 0.12), UDim2.fromScale(0.68, 0.76), stroke * 1.2)

	local popLabel =
		text(panel, "Pop", Colors.Pop, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.8, 0.3), stroke * Motion.PopStroke)
	popLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	popLabel.ZIndex = 8
	popLabel.Visible = false
	local popStroke = popLabel:FindFirstChildOfClass("UIStroke")
	if popStroke then
		popStroke.LineJoinMode = Enum.LineJoinMode.Round
	end
	local popScale = Instance.new("UIScale")
	popScale.Parent = popLabel

	local card: Card = {
		Gui = gui,
		Kind = kind,
		State = "Buy",
		Owner = false,
		Busy = false,
		PressedAt = -math.huge,
		Button = button,
		Scale = scale,
		Face = buttonFace,
		Edge = edge,
		Shine = shine,
		ShineGradient = band,
		Price = price,
		Title = title,
		Level = level,
		Sub = sub,
		Pop = popLabel,
		PopScale = popScale,
		Panel = panel,
		Anchor = nil,
		Sign = nil,
		InView = false,
	}
	setLook(card)
	button.Activated:Connect(function()
		press(card)
	end)
	if RunService:IsStudio() then
		-- Studio scenarios (upgrade_signs_tap): the simulated mouse of the Studio tools does not reach GUI buttons,
		-- so a scenario bumps this attribute to run exactly the press a tap runs
		gui:GetAttributeChangedSignal("DebugPress"):Connect(function()
			press(card)
		end)
	end
	cards[card] = true
	byGui[gui] = card
	gui.Destroying:Connect(function()
		cards[card] = nil
		byGui[gui] = nil
		if target == card then
			target = nil
			SignStore.Set({ Shown = false })
		end
		if next(cards) == nil and loop then
			loop:Disconnect()
			loop = nil
		end
	end)
	if not loop then
		loop = RunService.Heartbeat:Connect(step)
	end
	return card
end

export type Sign = { State: string, Title: string, LevelLine: string, Sub: string, Price: string }

function Card.Render(card: Card, sign: Sign, owner: boolean)
	card.State = sign.State
	card.Owner = owner
	card.Sign = sign :: any
	card.Title.Text = sign.Title
	card.Level.Text = sign.LevelLine
	card.Sub.Text = sign.Sub
	card.Price.Text = if sign.State == "Max" then Config.Texts.Max else sign.Price
	-- at MAX there is nothing to go up to: no arrow, the word centred on the button
	local max = sign.State == "Max"
	local icon = card.Button:FindFirstChild("Icon")
	if icon and icon:IsA("GuiObject") then
		icon.Visible = not max
	end
	card.Price.Position = UDim2.fromScale(if max then 0.06 else 0.26, 0.12)
	card.Price.Size = UDim2.fromScale(if max then 0.88 else 0.68, 0.76)
	card.Gui:SetAttribute("State", sign.State) -- read by the Studio scenario upgrade_signs_*
	setLook(card)
end

-- Puts a sign's gui into PlayerGui, drawn on `adornee` (a button on a SurfaceGui / BillboardGui takes clicks and
-- taps reliably only from PlayerGui; a gui inside a Workspace part may not). Named `<name>_<plotName>` (the Studio
-- scenarios find it by that); it goes away with its part.
function Card.Mount(gui: LayerCollector, adornee: BasePart, name: string, plotName: string)
	gui.Name = `{name}_{plotName}`
	gui:SetAttribute("Plot", plotName)
	gui.ResetOnSpawn = false
	(gui :: any).Adornee = adornee
	local card = byGui[gui]
	if card then
		card.Anchor = adornee
	end
	adornee.Destroying:Connect(function()
		gui:Destroy()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- Studio scenarios: the same press a tap makes (the button's Activated handler).
function Card.Press(card: Card)
	press(card)
end

return Card
