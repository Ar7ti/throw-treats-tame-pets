--!strict
-- "when you throw, the full map doesn't load, the player throws into nothing".
-- The place had StreamingEnabled = true (target 1024, min 64 studs around the character). A phone keeps only the
-- min radius loaded, and even a PC stops near Santa's Village (z -1080), so a throw flew over empty void and the
-- zones after it looked missing. The whole map is ~25k parts and must be visible along the throw line, so the
-- place does not stream. Run: STUDIO_PLACE=121769827072573 py -I tools/studio/studio_mcp.py luau tools/build/Streaming.luau
workspace.StreamingEnabled = false
return `StreamingEnabled={workspace.StreamingEnabled}`
