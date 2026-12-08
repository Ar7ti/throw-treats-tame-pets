--!strict
-- Pet rarities, weakest first. Colors are hex strings (Color3.fromHex) so Lune tests can require this module.
-- Luck (treat luck, golden snowflakes) multiplies the weight of every rarity at or above LuckFrom.

export type Rarity = {
	Id: string,
	Name: string,
	Color: string,
	Glow: boolean, -- rarer pets get a glow
}

local Rarities = {}

Rarities.List = {
	{ Id = "Common", Name = "Common", Color = "#B8C4D6", Glow = false },
	{ Id = "Uncommon", Name = "Uncommon", Color = "#6EE07A", Glow = false },
	{ Id = "Rare", Name = "Rare", Color = "#4FB4FF", Glow = false },
	{ Id = "Epic", Name = "Epic", Color = "#B86BFF", Glow = true },
	{ Id = "Legendary", Name = "Legendary", Color = "#FFC23D", Glow = true },
	{ Id = "Mythic", Name = "Mythic", Color = "#FF4F8B", Glow = true },
	{ Id = "Secret", Name = "Secret", Color = "#FFFFFF", Glow = true },
} :: { Rarity }

Rarities.LuckFrom = "Rare"

Rarities.ById = {} :: { [string]: Rarity }
Rarities.Order = {} :: { [string]: number }
for index, rarity in Rarities.List do
	Rarities.ById[rarity.Id] = rarity
	Rarities.Order[rarity.Id] = index
end

return Rarities
