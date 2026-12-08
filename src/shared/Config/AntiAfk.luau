--!strict
-- Anti-AFK rejoin ("the anti-AFK system is needed 100%": a player who trains AFK on the top
-- dumbbell must not be kicked by Roblox's 20-minute idle kick). Roblox has no API to turn that kick off and
-- VirtualUser is not available to game scripts, so the policy-safe way is to move the idle player into a server of
-- this game before the kick (TeleportService), with their training resumed there (Services/AntiAfk).
local AntiAfk = {
	Enabled = true,
	-- Player.Idled fires about every 2 min of idling with the idle time in seconds; at this many seconds the client
	-- asks for the rejoin (Roblox kicks at 20 min = 1200 s).
	RejoinAfterIdleSeconds = 15 * 60,
	-- who is moved: a player training on the dumbbells, or standing on their own plot (pets earning around them)
	WhenTraining = true,
	WhenOnOwnPlot = true,
	PlotMargin = 6, -- studs around the plot's bounding box that still count as "on the plot"
	-- the same server while someone else stays in it (an empty server closes as you leave it), else any server
	SameServerWithPlayers = true,
	Retries = 2, -- teleport attempts (the same server first when it has players, then any server)
	CooldownSeconds = 120, -- a refused / failed request is not retried sooner
	ResumeWaitSeconds = 20, -- after the rejoin: how long to wait for the character + plot before giving up
	RequestsPerSecond = 0.2,
	DataKey = "AfkResume", -- the TeleportData key the arriving server reads
}

return AntiAfk
