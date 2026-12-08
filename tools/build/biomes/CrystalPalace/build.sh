#!/bin/sh
# Rebuild zone 13 Crystal Palace in the open place (Studio Edit mode): the kit models, then the zone itself.
# Usage (repo root): sh tools/build/biomes/CrystalPalace/build.sh
set -e
D=tools/build/biomes/CrystalPalace
for f in Heroes CrystalTower Arcade Fountain CrystalCluster PalaceWall Palace Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau"
done
