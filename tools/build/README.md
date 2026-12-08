Luau build scripts that create things inside the place (map, models). Each script is idempotent: it deletes and
rebuilds its own folder. Run in Edit mode after `sh tools/studio/sync.sh`:
`py -I tools/studio/studio_mcp.py luau tools/build/<Script>.luau`

- `Map.luau`: the grey contract greybox `workspace.Map` (throw origin, lane with zone bands from Config, 6 fenced plots
  with slot pads, spawn, treadmill tiers, treat/egg shops, snowflake corridor). Contract: AGENTS.md "Architecture map".
  Parks the template Baseplate/SpawnLocation in `ServerStorage.ParkedByMapBuild` (reversible).
- `Training.luau`: placeholder dumbbell and stand models of the 8 dumbbell tiers in `ReplicatedStorage.Assets.Training`
  (`Dumbbells.Tier1..8`, `Stands.Tier1..8`). Replaces only that folder. Model contract and how to swap in real
  models: `.claude/skills/training-models/SKILL.md`.
- `RevealGift.luau`: the placeholder gift box of the throw reveal at `ReplicatedStorage.Assets.Reveal.Gift` (Box, Lid,
  Ribbon; contract at the top of the script and in `src/shared/Reveal/GiftModel.luau`). Never replaces a Gift without
  the `Placeholder` attribute (the owner's model). Optional: the client builds the same placeholder when it is missing.
- `PetWizard.luau`: Frosty the Pet Wizard (the generated Rodin snowman, Open Cloud asset `FROSTY_ASSET` from
  `assets/npc/frosty/Frosty.glb`, on a brick icy stand; the brick snowman is the fallback) at `workspace.PetWizard`, on the first
  free `Config/PetWizard.Spots` spot (clearance box checked, spawn kept clear). Replaces only that model; the returned
  text names the spot and what blocked the others.
