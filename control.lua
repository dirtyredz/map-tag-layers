-- map-tag-scale
--
-- Everything the mod currently ships is data-stage (settings.lua + data-final-fixes.lua). Tag
-- size lives in utility-constants, which is prototype data, so there is no runtime component
-- to it and this file stays empty in a release.
--
-- It exists for the self-test harness, and because the per-tag and zoom-reactive work sketched
-- in CLAUDE.md will need a runtime half.

local SELF_TEST = false
local DEBUG_DUMP = false

if SELF_TEST then
  require("dev-selftest")
end

return { debug_dump = DEBUG_DUMP }
