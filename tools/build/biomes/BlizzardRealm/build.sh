#!/bin/sh
# Rebuild zone 14 Blizzard Realm in the open place (Studio Edit mode): the kit models, then the zone itself.
# Usage (repo root): sh tools/build/biomes/BlizzardRealm/build.sh
set -e
D=tools/build/biomes/BlizzardRealm
for f in Heroes BentTree SnowFence IceSpikes Beacon Station ChaserTruck Cornice Pylon Bolt Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau"
done
