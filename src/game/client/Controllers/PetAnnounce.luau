--!strict
-- Server-wide pet line: when another player's throw reveals an Epic-or-rarer
-- or rare-mutation pet (Logic/PetAnnounce.Should on the server's Net "ThrowRevealed" payload), one line drops in at
-- the top centre inside Roblox's top bar (GuiService.TopbarInset: the free strip between its left and right buttons,
-- where nothing of ours sits): "★ Name found an EPIC Aurora Frost Fox! (1 in 250)". One at a time from a bounded
-- queue, own ScreenGui "PetAnnounce". ReducedMotion: no slide, it just appears and fades. Studio: LocalPlayer attr
-- DebugPetAnnounce = JSON payload (UserId 0 = a stranger) shows that line now (scenario pet_announce_client).
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.PetAnnounce)
local Rarities = require(Shared.Config.Rarities)
local Logic = require(Shared.Logic.PetAnnounce)
local Net = require(Shared.Net.Net)
local Theme = require(Shared.Source.Features.App.Common.Theme)
local Juice = require(Shared.Features.Services.Juice.Juice)

local PetAnnounce = { Priority = 160 }

local player = Players.LocalPlayer
local queue: { { payload: { [string]: any }, name: string } } = {}
local busy = false

local gui: ScreenGui
local card: Frame
local label: TextLabel
local stroke: UIStroke

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PetAnnounce"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.Parent = player:WaitForChild("PlayerGui")
	card = Instance.new("Frame")
	card.Name = "Line"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.Style.Card.Face
	card.BackgroundTransparency = 1
	card.Visible = false
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Style.Corner.Pill
	corner.Parent = card
	stroke = Instance.new("UIStroke")
	stroke.Thickness = Theme.Style.Stroke.Card
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card
	label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -24, 1, -6)
	label.Position = UDim2.fromOffset(12, 3)
	label.Font = Theme.Font
	label.RichText = true
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(Config.TextColor)
	label.TextTransparency = 1
	label.Parent = card
	local ts = Instance.new("UIStroke")
	ts.Thickness = Theme.Style.Stroke.TextSmall
	ts.Color = Theme.Style.Stroke.Color
	ts.Parent = label
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 24
	limit.Parent = label
end

-- the line's rect: centred in the top bar's free strip, else at the top centre
local function place()
	local inset = GuiService.TopbarInset
	local vw = (workspace.CurrentCamera :: Camera).ViewportSize
	local h = Config.Height
	local cx, cy, w = vw.X / 2, 6 + h / 2, math.min(Config.MaxWidth, vw.X * 0.6)
	if inset.Width > 120 and inset.Height > 20 then
		h = math.min(h, inset.Height - 8)
		cx = (inset.Min.X + inset.Max.X) / 2
		cy = (inset.Min.Y + inset.Max.Y) / 2
		w = math.min(Config.MaxWidth, inset.Width - 16)
	end
	card.Size = UDim2.fromOffset(w, h)
	return UDim2.fromOffset(cx, cy), UDim2.fromOffset(cx, cy - h)
end

local function showNext()
	if busy or #queue == 0 then
		return
	end
	busy = true
	local item = table.remove(queue, 1) :: any
	label.Text = Logic.Text(item.payload, item.name)
	local rarity = Rarities.ById[item.payload.Rarity]
	stroke.Color = if rarity then Color3.fromHex(rarity.Color) else Theme.Style.Stroke.Rim
	local at, above = place()
	local reduced = Juice.Reduced()
	card.Position = if reduced then at else above
	card.Visible = true
	local fast = TweenInfo.new(Theme.Style.Tween.Normal, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(card, fast, { Position = at, BackgroundTransparency = Theme.Style.Card.FaceTransparency })
		:Play()
	TweenService:Create(label, fast, { TextTransparency = 0 }):Play()
	TweenService:Create(stroke, fast, { Transparency = 0 }):Play()
	task.delay(Config.ShowSeconds, function()
		local fade = TweenInfo.new(Theme.Style.Tween.Normal)
		TweenService:Create(card, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		local t = TweenService:Create(label, fade, { TextTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		card.Visible = false
		busy = false
		showNext()
	end)
end

local function nameOf(userId: any): string
	local p = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return if p then p.DisplayName else "Someone"
end

local function announce(payload: { [string]: any })
	if not Logic.Should(payload, player.UserId) then
		return
	end
	local name = nameOf(payload.UserId)
	task.delay(Config.DelaySeconds, function()
		Logic.Push(queue, { payload = payload, name = name })
		showNext()
	end)
end

function PetAnnounce:Start()
	build()
	Net.Event("ThrowRevealed").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			announce(payload)
		end
	end)
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DebugPetAnnounce"):Connect(function()
			local raw = player:GetAttribute("DebugPetAnnounce")
			local ok, payload = pcall(HttpService.JSONDecode, HttpService, if type(raw) == "string" then raw else "")
			if ok and type(payload) == "table" then
				Logic.Push(queue, { payload = payload, name = nameOf(payload.UserId) })
				showNext()
			end
		end)
	end
end

return PetAnnounce
