--!strict
-- Server-wide "X found a ..." line. Every client gets every throw's
-- reveal from the server (Net "ThrowRevealed": UserId, PetId, Rarity, Mutation, Odds); Controllers/PetAnnounce shows
-- one line at the top centre (inside Roblox's top bar, GuiService.TopbarInset) for the throws that pass
-- Logic/PetAnnounce.Should. The thrower does not see their own line (they watch the big reveal). Eggs and fusions are
-- not announced. Hex colours, Lune-testable.
local PetAnnounce = {
	Enabled = true,
	MinRarity = "Epic", -- this rarity or rarer is announced (Config/Rarities order)
	-- these mutations are announced on any pet (Golden 13 % / Frost 4 % of throws would flood the line)
	Mutations = { Aurora = true, Crystal = true, Rainbow = true, Shiny = true },
	DelaySeconds = 2.5, -- after the reveal arrives: about when the thrower's gift pops
	ShowSeconds = 4.5, -- one line on screen
	Queue = 3, -- at most this many waiting; older ones are dropped
	Height = 36, -- px, clamped to the top bar's height
	MaxWidth = 620, -- px, clamped to the top bar's free width
	TextColor = "#FFFFFF",
	Star = "★",
}
return PetAnnounce
