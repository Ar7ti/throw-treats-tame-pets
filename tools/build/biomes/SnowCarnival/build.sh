#!/bin/sh
# Rebuild zone 18 Snow Carnival in the open place (Studio Edit mode): the hero models, the kit, then the zone itself.
# Usage (repo root): sh tools/build/biomes/SnowCarnival/build.sh
# Build.luau places everything, then runs the z-fight pass in its own Studio thread (it outlasts one MCP call) and
# stamps the biome attribute BuildReport when done: this script polls it (bounded).
set -e
D=tools/build/biomes/SnowCarnival
for f in Heroes Booths Decor Coaster Build; do
	py -I tools/studio/studio_mcp.py luau "$D/$f.luau"
done
POLL=$(mktemp)
echo 'return tostring(workspace.Biomes.SnowCarnival:GetAttribute("BuildReport"))' > "$POLL"
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
	r=$(py -I tools/studio/studio_mcp.py luau "$POLL" | tail -1)
	case "$r" in
	SnowCarnival:*) echo "$r"; rm -f "$POLL"; exit 0 ;;
	esac
	sleep 15
done
rm -f "$POLL"
echo "build.sh: no BuildReport after 5 minutes" >&2
exit 1
