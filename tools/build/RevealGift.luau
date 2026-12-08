--!nocheck
-- tools/build/RevealGift.luau — builds the PLACEHOLDER gift box of the throw reveal at
-- ReplicatedStorage.Assets.Reveal.Gift. Run in the Edit datamodel after `sh tools/studio/sync.sh` (it uses
-- Shared/Reveal/GiftModel.Build, the same function the client falls back to when the asset is missing):
-- py -I tools/studio/studio_mcp.py luau tools/build/RevealGift.luau
-- Optional: the client builds the same placeholder by itself when the asset is missing, so Play works without it.
-- Idempotent: replaces only a Gift that carries the attribute Placeholder = true (or none at all). An owner model
-- there (no Placeholder attribute) is never touched; delete it by hand first to go back to the placeholder.
--
-- CONTRACT (read by Controllers/Throw/_GiftReveal through Shared/Reveal/GiftModel.Get):
-- Model "Gift", PrimaryPart = "Box" (BasePart). Pivot (Box.PivotOffset) = the BOTTOM CENTRE of the box on the
-- floor; front = -Z (turned toward the camera). All parts anchored, no collisions, CastShadow false, Plastic +
-- Studs. Placeholder: Box 4 x 3.2 x 4, Lid 4.6 x 1 x 4.6 on top, Ribbon straps 0.8 wide + bow (~5.6 studs tall).
-- Box (BasePart) stays put; the whole Gift tilts round the pivot to shake and scales up to pop in.
-- Lid (BasePart or Model) flies up, spins and fades (Config/Throw.Gift.LidFly, LidSpinTurns).
-- Ribbon (BasePart or Model) every BasePart in it flies outward from the box centre and fades (RibbonFly).
-- Attachment "Burst" in Box (optional): where the light burst and the rising pet start (default: Box top).
-- Attachment "Seam" in Box (optional): the height of the seam the rarity light leaks from (default: Box top).
-- Swap in the owner's final model: put it at ReplicatedStorage.Assets.Reveal.Gift under the same name with this
-- contract and WITHOUT the Placeholder attribute; no code change (Shared/Reveal/GiftModel.Valid checks it).
-- Style (invariant 8): Plastic + Studs on every face, no shadows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GiftModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Reveal"):WaitForChild("GiftModel"))

local assets = ReplicatedStorage:FindFirstChild("Assets")
if not assets then
	assets = Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
end
local folder = assets:FindFirstChild("Reveal")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Reveal"
	folder.Parent = assets
end
local old = folder:FindFirstChild("Gift")
if old and old:GetAttribute("Placeholder") ~= true then
	return "reveal gift: kept the owner's model at Assets.Reveal.Gift (no Placeholder attribute)"
end
if old then
	old:Destroy()
end
local gift = GiftModel.Build()
gift.Parent = folder
local parts = 0
for _, d in gift:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
return ("reveal gift: built Assets.Reveal.Gift (%d parts, valid %s)"):format(parts, tostring(GiftModel.Valid(gift)))
