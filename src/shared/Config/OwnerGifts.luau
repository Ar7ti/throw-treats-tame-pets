--!strict
-- One-time gifts from the developer. Each entry is granted once per
-- player when they join (Services/Rewards/OwnerGifts): the gift id is then saved in data.OwnerGiftsClaimed, so a
-- rejoin, another server or a second entry with the same id never grants it again. Add a row = add a gift; never
-- reuse an id.
-- Kind "Open" (default) opens the egg at once; Kind "Credit" puts it unopened into data.EggCredits: the player opens it
-- themselves from the shop's egg card (OPEN FREE).
export type Gift = { Id: string, UserId: number, Egg: string, Amount: number, Kind: string? }

local OwnerGifts = {}

-- Example: { Id = "2026-12-01-premium-egg-<userId>", UserId = <userId>, Egg = "Premium", Amount = 1 }
OwnerGifts.List = {} :: { Gift }

return OwnerGifts
