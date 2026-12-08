#!/bin/sh
# Rebuild zone 17 North Pole Lab in the open place (Studio Edit mode): the kit models, then the zone itself.
# Usage (repo root): sh tools/build/biomes/NorthPoleLab/build.sh
# Build.luau runs longer than one MCP call (the z-fight pass): it keeps running in Studio and stamps the biome
# attribute BuiltParts when done.
set -e
D=tools/build/biomes/NorthPoleLab
for f in Heroes LabPod Mast Tanks Drone CableCar Balloon Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau" || [ "$f" = Build ]
done
