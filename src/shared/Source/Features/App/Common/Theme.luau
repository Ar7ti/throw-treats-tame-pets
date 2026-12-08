-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (winter palette: icy-navy panels, added Ice/Snow sets)
-- Shared look of the chunky game UI: fonts, palette and button color sets.
-- Every color set has a face (top -> bottom gradient), a darker lip under the face and an outline.
local Theme = {}

Theme.Font = Enum.Font.FredokaOne

-- Sizes in the components are authored in pixels for a 1080p screen and scaled by useUiScale.
Theme.ReferenceHeight = 1080

Theme.Text = Color3.fromRGB(255, 255, 255)
Theme.TextMuted = Color3.fromRGB(196, 216, 240)

Theme.Panel = {
	Face = Color3.fromRGB(34, 56, 96),
	FaceBottom = Color3.fromRGB(20, 34, 66),
	Inner = Color3.fromRGB(86, 130, 190),
	Outline = Color3.fromRGB(8, 16, 36),
}

-- Shared style tokens: every new HUD piece takes its corners, strokes and card look from here so
-- nothing looks default-Roblox. Values match the hotbar card (`PetSlot`) and the menu buttons (`MenuButton`).
Theme.Style = {
	Corner = {
		Card = UDim.new(0.16, 0), -- hotbar / inventory pet card
		Button = UDim.new(0.2, 0), -- menu icon button, BAG
		Pill = UDim.new(0.5, 0), -- pills, timers, one-line hints
	},
	Stroke = {
		Card = 2.5, -- UIStroke of a card / panel border (ApplyStrokeMode Border)
		Text = 3, -- OutlinedText default
		TextSmall = 2, -- small labels ($x/s, slot number)
		Color = Color3.fromRGB(8, 16, 36), -- = Theme.Panel.Outline
		Rim = Color3.fromRGB(120, 190, 240), -- icy rim (= Theme.Colors.Night.Lip)
	},
	-- Translucent navy HUD card (event widget, hints): face + transparency, icy rim.
	Card = {
		Face = Color3.fromRGB(22, 40, 84),
		FaceTransparency = 0.25,
		Muted = Color3.fromRGB(34, 44, 66), -- calm / inactive state
		MutedTransparency = 0.45,
	},
	Tween = {
		Fast = 0.15,
		Normal = 0.3,
	},
}

Theme.Badge = {
	Face = Color3.fromRGB(235, 52, 52),
	Outline = Color3.fromRGB(110, 10, 10),
}

export type ColorSet = {
	Top: Color3,
	Bottom: Color3,
	Lip: Color3,
	Outline: Color3,
	TextStroke: Color3,
}

local function colorSet(top: Color3, bottom: Color3, lip: Color3, outline: Color3): ColorSet
	return { Top = top, Bottom = bottom, Lip = lip, Outline = outline, TextStroke = outline }
end

Theme.Colors = {
	Red = colorSet(
		Color3.fromRGB(255, 92, 72),
		Color3.fromRGB(214, 40, 40),
		Color3.fromRGB(140, 18, 24),
		Color3.fromRGB(70, 8, 10)
	),
	Blue = colorSet(
		Color3.fromRGB(70, 175, 255),
		Color3.fromRGB(28, 104, 230),
		Color3.fromRGB(16, 60, 150),
		Color3.fromRGB(8, 28, 80)
	),
	Purple = colorSet(
		Color3.fromRGB(176, 110, 255),
		Color3.fromRGB(118, 52, 222),
		Color3.fromRGB(72, 26, 150),
		Color3.fromRGB(36, 10, 80)
	),
	Gray = colorSet(
		Color3.fromRGB(172, 180, 196),
		Color3.fromRGB(104, 112, 130),
		Color3.fromRGB(62, 68, 82),
		Color3.fromRGB(26, 28, 36)
	),
	Gold = colorSet(
		Color3.fromRGB(255, 214, 64),
		Color3.fromRGB(245, 150, 20),
		Color3.fromRGB(176, 90, 6),
		Color3.fromRGB(90, 40, 0)
	),
	Green = colorSet(
		Color3.fromRGB(150, 236, 60),
		Color3.fromRGB(70, 180, 24),
		Color3.fromRGB(36, 116, 12),
		Color3.fromRGB(16, 58, 4)
	),
	Pink = colorSet(
		Color3.fromRGB(255, 120, 236),
		Color3.fromRGB(214, 50, 200),
		Color3.fromRGB(140, 20, 130),
		Color3.fromRGB(70, 6, 66)
	),
	-- The training STOP button: hot pink with a light rim.
	HotPink = colorSet(
		Color3.fromRGB(255, 110, 178),
		Color3.fromRGB(244, 22, 122),
		Color3.fromRGB(156, 8, 74),
		Color3.fromRGB(64, 4, 34)
	),
	Ice = colorSet(
		Color3.fromRGB(150, 230, 255),
		Color3.fromRGB(60, 170, 240),
		Color3.fromRGB(26, 104, 170),
		Color3.fromRGB(8, 44, 86)
	),
	Snow = colorSet(
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(208, 226, 245),
		Color3.fromRGB(140, 166, 200),
		Color3.fromRGB(44, 62, 96)
	),
	-- Winter HUD body (block C, 2026-11-21): dark navy face, icy lip, used by the icon menu buttons.
	Night = colorSet(
		Color3.fromRGB(48, 82, 140),
		Color3.fromRGB(22, 40, 84),
		Color3.fromRGB(120, 190, 240),
		Color3.fromRGB(6, 12, 30)
	),
	Dark = colorSet(
		Color3.fromRGB(46, 50, 62),
		Color3.fromRGB(28, 30, 38),
		Color3.fromRGB(16, 17, 22),
		Color3.fromRGB(8, 8, 12)
	),
}

return Theme
