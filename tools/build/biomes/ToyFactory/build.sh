#!/bin/sh
# Rebuild zone 15 Toy Factory in the open place (Studio Edit mode): the kit models, then the zone itself.
# Usage (repo root): sh tools/build/biomes/ToyFactory/build.sh
set -e
D=tools/build/biomes/ToyFactory
for f in Heroes Conveyor GiftBox ToyBlocks WrapMachine SpinningTop ToyTrain Chimney Crane Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau"
done
