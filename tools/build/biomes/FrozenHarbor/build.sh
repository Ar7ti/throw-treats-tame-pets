#!/bin/sh
# Rebuild zone 16 Frozen Harbor in the open place (Studio Edit mode): the kit models, then the zone itself.
# Usage (repo root): sh tools/build/biomes/FrozenHarbor/build.sh
set -e
D=tools/build/biomes/FrozenHarbor
for f in Heroes FishHut Buoy CrabTrap LampPost Cargo Crane Warehouse Gull Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau"
done
