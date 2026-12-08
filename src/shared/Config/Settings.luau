--!strict
-- Player settings ("turn off the music, the sounds, other players' pets and your own
-- pets. Very important"). Saved in the profile as data.Settings (Template, additive), read through Logic/Settings.
-- Keys are never renamed or removed (invariant 2); a new key = a new Defaults entry (old saves get it by reconcile and
-- Logic/Settings.Read).
local Settings = {}

-- Saved defaults. Volumes are whole percent 0..100; the switches are booleans.
Settings.Defaults = {
	MusicVolume = 100,
	SfxVolume = 100,
	ShowOtherPets = true,
	ShowOwnPets = true,
}

Settings.Volume = { Min = 0, Max = 100 }

-- Server remote "SetSetting"(key, value): calls per second per player (a slider drag sends at most
-- Client.SendPerSecond, so this leaves headroom for four rows at once).
Settings.RequestsPerSecond = 12

Settings.Client = {
	SendPerSecond = 4, -- a dragged slider sends its value at most this often (and once more on release)
	-- A saved value the server echoes back is ignored this long after the player changed that key here, so a late
	-- echo of an older drag value never makes the slider jump back.
	EchoGraceSeconds = 1.5,
}

-- The Settings gear in the Roblox top bar: a native TopbarPlus v3 icon, so its size, shape,
-- spacing and hover / selected look are Roblox's own on every device. Only the picture and its caption are ours.
Settings.Gear = {
	Name = "Settings",
	Caption = "Settings",
	ImageScale = 0.6, -- the gear picture inside the icon (TopbarPlus default 0.5)
	Order = 1, -- first of our icons, right after Roblox's own buttons
}

-- The window (reference settings_01_window.webp): light glossy title bar + red X, dark navy body, four rows.
Settings.Window = {
	Name = "Settings", -- Shop/_State key (one window at a time)
	Width = 980,
	Height = 678,
	-- Screen px kept free at the top for the Roblox top bar row and the gear, so the window never sits under it.
	TopReserve = 60,
	Pad = 20,
	MaxScreen = 0.92,
	Title = "Settings",
	TitleBar = { Top = "#F4F8FF", Bottom = "#C9D6EA", Stroke = "#0B1222", Height = 96 },
	Body = { Top = "#2E3D5C", Bottom = "#232F48", Stroke = "#0B1222" },
	Row = { Face = "#34476A", Stroke = "#101A2E", Height = 128, Gap = 10 },
	Slider = { Fill = "#FFE680", Track = "#1A2438", Knob = "#FFF2A8", KnobStroke = "#101A2E" },
	Toggle = { On = "#7CF51E", Off = "#F02424", Track = "#18223A", Slide = 0.22 },
	Rows = {
		{ Key = "MusicVolume", Kind = "Slider", Title = "Music", Hint = "Background Music!" },
		{ Key = "SfxVolume", Kind = "Slider", Title = "SFX", Hint = "Sound Effects!" },
		{ Key = "ShowOtherPets", Kind = "Toggle", Title = "View Other's Pets" },
		{ Key = "ShowOwnPets", Kind = "Toggle", Title = "View Your Pets" },
	},
}

return Settings
