-- Runs during on_init when SELF_TEST is enabled in control.lua. Never shipped.
--
-- This is the spike for the two things the API docs do not answer, and that reasoning about
-- has already proved unreliable on these mods:
--
--   1. Does a chart-mode rendering scale in world units (shrinking as you zoom out) or in
--      screen units (staying put)? Per-tag sizing depends on the answer, because growing a tag
--      as the player zooms out means counter-scaling by 1/zoom -- but only if the engine is not
--      already doing it.
--   2. Is LuaPlayer.zoom readable in 2.1? It was write-only in early 2.0 and the docs and the
--      forums disagree about it now.
--
-- Open the map after running and screenshot it: the four sprites sit in a row east of spawn at
-- known scales, so their relative size at two zoom levels settles question 1 by inspection.

local OUT = "map-tag-scale-selftest.txt"
local SCALES = { 0.5, 1, 2, 4 }

local function run()
  local log_lines = {}
  local function note(fmt, ...)
    log_lines[#log_lines + 1] = string.format(fmt, ...)
  end

  -- Question 0, and the one that decides the whole design: is there any GUI anchor for the
  -- popup you get when clicking a map tag? The docs say no, but they are summarised second
  -- hand, so dump what this build actually defines and settle it.
  local function dump_defines(label, tbl)
    local keys = {}
    for k in pairs(tbl) do keys[#keys + 1] = k end
    table.sort(keys)
    note("%s (%d entries):", label, #keys)
    for _, k in ipairs(keys) do
      local flag = ""
      if k:find("tag") or k:find("chart") or k:find("map") then flag = "   <-- TAG/CHART/MAP" end
      note("  %s%s", k, flag)
    end
  end

  dump_defines("defines.relative_gui_type", defines.relative_gui_type)
  dump_defines("defines.gui_type", defines.gui_type)
  note("")

  local surface = game.surfaces[1]
  note("surface: %s", surface.name)

  -- Question 1. Chart-mode sprites at known scales, spaced far enough apart to stay distinct
  -- when zoomed out.
  local drawn = 0
  for i, scale in ipairs(SCALES) do
    local ok, result = pcall(rendering.draw_sprite, {
      sprite = "item/iron-plate",
      target = { x = i * 32, y = 0 },
      surface = surface,
      render_mode = "chart",
      x_scale = scale,
      y_scale = scale,
    })
    if ok and result and result.valid then
      drawn = drawn + 1
      note("drew chart sprite %d at x=%d scale=%s", i, i * 32, tostring(scale))
      -- The docs say scale stays writable after creation; per-tag sizing needs that.
      local mutable = pcall(function() result.x_scale = scale end)
      note("  x_scale writable after creation: %s", tostring(mutable))
    else
      note("FAILED to draw chart sprite %d: %s", i, tostring(result))
    end
  end
  note("chart sprites drawn: %d/%d", drawn, #SCALES)

  -- A game-mode sprite at the same spot, as the control: if the chart one behaves identically
  -- in the world view, render_mode is not doing what the docs claim.
  local ok_game = pcall(rendering.draw_sprite, {
    sprite = "item/copper-plate",
    target = { x = 32, y = 32 },
    surface = surface,
    render_mode = "game",
    x_scale = 1,
    y_scale = 1,
  })
  note("game-mode control sprite drawn: %s", tostring(ok_game))

  -- Question 2. No player exists under --create, so this only reports in a real save.
  local player = game.players[1]
  if player then
    local ok_zoom, zoom = pcall(function() return player.zoom end)
    note("player.zoom readable: %s (value: %s)", tostring(ok_zoom), tostring(zoom))
    note("player.render_mode: %s", tostring(player.render_mode))
  else
    note("no player present - zoom readability untested (expected under --create)")
  end

  helpers.write_file(OUT, table.concat(log_lines, "\n") .. "\n")
end

script.on_init(run)
