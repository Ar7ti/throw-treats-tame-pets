--!strict
-- Treadmill tiers: bought with cash, raise throw power while running; taps while
-- running give X2 dashes with purple fire. No STOP minigame. Map.Treadmills pads carry attr Tier = list index.
-- PowerPerStep x0.65 (stretch the game to ~5 h). (#32) PowerPerStep and prices retuned for the ECONOMY.md power-level curve (Config/Throw.Level)
-- with the Lune pacing simulation (tests/pacing/): Crystal ~ zone 2, Aurora ~ zone 3 -> 4, Star ~ zone 5.

export type Treadmill = {
	Id: string,
	Name: string,
	Price: number,
	PowerPerStep: number,
	StepsPerSecond: number,
	Color: string,
}

local Treadmills = {}

-- stylua: ignore
Treadmills.List = {
	{ Id = "Wooden", Name = "Wooden Treadmill", Price = 0, PowerPerStep = 0.65, StepsPerSecond = 2, Color = "#B07A4A" },
	{ Id = "Ice", Name = "Ice Treadmill", Price = 300, PowerPerStep = 3.25, StepsPerSecond = 2, Color = "#8FD8FF" },
	{ Id = "Crystal", Name = "Crystal Treadmill", Price = 200000, PowerPerStep = 16.25, StepsPerSecond = 2, Color = "#C79BFF" },
	{ Id = "Aurora", Name = "Aurora Treadmill", Price = 200000000, PowerPerStep = 48.75, StepsPerSecond = 2, Color = "#6FF5C0" },
	{ Id = "Star", Name = "Star Treadmill", Price = 2000000000000, PowerPerStep = 325, StepsPerSecond = 2, Color = "#FFE15A" },
} :: { Treadmill }

Treadmills.Default = "Wooden"

-- X2 dash: a tap while running doubles gains for DurationSeconds (purple fire). Taps above MaxTapsPerSecond are
-- ignored by the server.
Treadmills.Dash = {
	Multiplier = 2,
	DurationSeconds = 1.5,
	MaxTapsPerSecond = 6,
	FireColor = "#A64DFF",
}

-- Server step loop: a player whose HumanoidRootPart is over an owned Map.Treadmills/Treadmill<t>.Belt (within
-- BeltMargin studs of its footprint, at most MaxHeight above it) earns PowerPerStep every 1 / StepsPerSecond s
-- (x Dash.Multiplier while dashing). The client walks the avatar in place on a local conveyor at BeltSpeed.
Treadmills.Detect = {
	TickSeconds = 0.1,
	BeltMargin = 1,
	MaxHeight = 7,
	MaxCatchUpSteps = 10, -- steps granted in one tick at most (a long server stall is dropped, not paid)
}
Treadmills.BeltSpeed = 16
Treadmills.RequestsPerSecond = { Buy = 3 }

Treadmills.ById = {} :: { [string]: Treadmill }
Treadmills.Tier = {} :: { [string]: number }
for index, treadmill in Treadmills.List do
	Treadmills.ById[treadmill.Id] = treadmill
	Treadmills.Tier[treadmill.Id] = index
end

return Treadmills
