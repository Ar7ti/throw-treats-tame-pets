--!strict
-- Shop UI helpers (not a screen): a centered window with a title and a close button, a labelled chunky button,
-- and a background-thread remote call. Sizes are 1080p reference pixels; the window carries a UIScale from
-- useUiScale, so a 112 px button stays >= 44 px on phones (invariant 6).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local IconButton = require(Common.IconButton)
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Panel = require(Common.Panel)
local Theme = require(Common.Theme)
local UiScale = require(Common.UiScale)
local useUiScale = require(Common.useUiScale)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local State = require(script.Parent._State)

local e = React.createElement

local Kit = {}

export type ButtonProps = {
	Text: string,
	Colors: Theme.ColorSet?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Badge: string?,
	OnClick: (() -> ())?,
}

function Kit.Button(props: ButtonProps)
	return e(GameButton, {
		Colors = props.Colors or Theme.Colors.Blue,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Badge = props.Badge,
		OnClick = props.OnClick,
	}, {
		Label = e(OutlinedText, {
			Text = props.Text,
			Size = UDim2.fromScale(0.86, 0.62),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeColor = (props.Colors or Theme.Colors.Blue).TextStroke,
		}),
	})
end

export type WindowProps = {
	Name: string, -- State key
	Title: string,
	Width: number,
	Height: number,
	-- Largest share of the screen width and height the window may take (with its UIScale); nil = no cap.
	MaxScreen: number?,
	-- Codex panel art drawn instead of the code Panel: a 9-slice image; nil / "" id = the Panel.
	Art: { Image: string, Slice: { number }, SliceScale: number, Inset: number? }?,
	children: any?,
}

-- Renders only while State.Current == props.Name. Hidden (not closed) while an egg opening plays over it (#27):
-- the "You got:" title and cards never draw on top of the window; it comes back when the opening ends.
function Kit.Window(props: WindowProps)
	-- re-renders on a viewport change, so the cap below follows the screen; centred under the top bar row (#219)
	local fit = UiScale.windowFit(props.Width, props.Height, useUiScale(), props.MaxScreen)
	local scale = fit.Scale
	local pop = Juice.usePopIn() -- #80: the window pops in when it opens
	local egg = Hud.useOverlay("Egg")
	local art = if props.Art and props.Art.Image ~= "" then props.Art else nil
	local inside = {
		Title = e(OutlinedText, {
			Text = props.Title,
			Size = UDim2.new(1, -240, 0, 64),
			Position = UDim2.new(0.5, 0, 0, 14),
			AnchorPoint = Vector2.new(0.5, 0),
		}),
		Content = e("Frame", {
			-- the art's rim is thicker than the code Panel's: its content keeps Art.Inset from the sides
			Size = UDim2.new(1, -2 * (art and art.Inset or 20), 1, -110),
			Position = UDim2.fromOffset(art and art.Inset or 20, 92),
			BackgroundTransparency = 1,
		}, props.children),
	}
	return e("Frame", {
		Visible = not egg,
		Size = UDim2.fromOffset(props.Width, props.Height),
		Position = UDim2.new(0.5, 0, 0, fit.CentreY),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = pop:map(function(p: number)
				return scale * p
			end),
		}),
		Panel = if art
			then e("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = art.Image,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = Rect.new(table.unpack(art.Slice)),
				SliceScale = art.SliceScale,
			}, inside)
			else e(Panel, { Size = UDim2.fromScale(1, 1) }, inside),
		Close = e(IconButton, {
			Icon = "Close",
			-- A capped (MaxScreen) window can scale below 0.39: the close button still stays >= 44 px (invariant 6).
			Size = UDim2.fromOffset(math.max(112, math.ceil(46 / scale)), math.max(112, math.ceil(46 / scale))),
			Position = UDim2.new(1, 24, 0, -24),
			AnchorPoint = Vector2.new(1, 0),
			OnClick = function()
				State.Close(props.Name)
			end,
		}),
	})
end

-- Calls a server RemoteFunction off the render thread; onResult(ok, message, ...) runs after it returns.
function Kit.Invoke(name: string, onResult: ((boolean, string?, ...any) -> ())?, ...: any)
	local args = table.pack(...)
	task.spawn(function()
		local ok, result = pcall(function()
			return table.pack(Net.Function(name):InvokeServer(table.unpack(args, 1, args.n)))
		end)
		if not ok then
			warn(`[Shop] {name} failed: {result}`)
			Notify:ShowError("Something went wrong, try again")
			return
		end
		if onResult then
			onResult(result[1] == true, result[2], table.unpack(result, 3, result.n))
		end
	end)
end

-- Robux offer: SOON products show SOON and never prompt (Config/Products Id 0).
function Kit.RequestPurchase(productKey: string)
	Kit.Invoke("RequestPurchase", function(ok, message)
		if not ok and message == "SOON" then
			Notify:ShowError("Coming soon!")
		elseif not ok and message and message ~= "Inventory full" then
			Notify:ShowError(message)
		end
	end, productKey)
end

function Kit.ColorOf(hex: string): Color3
	return Color3.fromHex(hex)
end

return Kit
