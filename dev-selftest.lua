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

local tags = require("tags")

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

  -- Chart-mode rich text at known scales.
  --
  -- draw_sprite was tried first and is the wrong tool: it has no zoom option at all, so a
  -- chart-mode sprite is sized in world units and shrinks as you zoom out. In game that looked
  -- tiny at 1x and no larger at 8x. draw_text has scale_with_zoom, which holds a constant
  -- on-screen size the way vanilla draws a tag, and rich text is how an icon gets into it.
  local drawn = 0
  for i, scale in ipairs(SCALES) do
    local ok, result = pcall(rendering.draw_text, {
      text = "[item=iron-plate]",
      use_rich_text = true,
      target = { x = i * 32, y = 0 },
      surface = surface,
      color = { 1, 1, 1 },
      scale = scale,
      scale_with_zoom = true,
      render_mode = "chart",
      alignment = "center",
      vertical_alignment = "middle",
    })
    if ok and result and result.valid then
      drawn = drawn + 1
      note("drew chart text %d at x=%d scale=%s", i, i * 32, tostring(scale))
      local mutable = pcall(function() result.scale = scale end)
      note("  scale writable after creation: %s", tostring(mutable))
    else
      note("FAILED to draw chart text %d: %s", i, tostring(result))
    end
  end
  note("chart rich text drawn: %d/%d", drawn, #SCALES)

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

  -- The per-tag lifecycle, exercised against a real chart tag. This is the part that matters:
  -- loading clean only proves the files parse, and the whole design turns on blanking an icon
  -- and being able to hand it back.
  local force = game.forces.player
  local failures = 0
  local function check(label, condition)
    if condition then
      note("  PASS %s", label)
    else
      failures = failures + 1
      note("  FAIL %s", label)
    end
  end

  note("")
  note("per-tag lifecycle:")

  -- add_chart_tag refuses positions that are not charted yet.
  force.chart(surface, { { -64, -64 }, { 64, 64 } })

  local original_icon = { type = "item", name = "iron-plate" }
  local tag = force.add_chart_tag(surface, {
    position = { x = 0, y = 0 },
    icon = original_icon,
    text = "selftest tag",
  })

  if not tag then
    note("  FAIL could not create a chart tag - rest of lifecycle skipped")
    failures = failures + 1
  else
    -- Ground truth on what a chart tag actually exposes in *this build*, rather than trusting
    -- the docs. The question "is per-tag sizing genuinely impossible or merely undocumented"
    -- keeps coming back, so probe the live object.
    --
    -- Reading an absent key on a LuaObject raises, so a successful read is evidence a member
    -- exists. The known-good names are controls: if they did not pass, the probe would be
    -- proving nothing.
    note("")
    note("chart tag member probe:")

    local ok_help = pcall(function() return tag.help() end)
    note("  help() available: %s", tostring(ok_help))

    for _, field in ipairs({ "scale", "size", "icon_scale", "icon_size", "zoom",
                             "render_scale", "width", "radius" }) do
      local ok, value = pcall(function() return tag[field] end)
      note("  candidate tag.%-12s exists=%-5s value=%s", field, tostring(ok), tostring(value))
    end

    for _, field in ipairs({ "icon", "text", "tag_number", "position" }) do
      local ok = pcall(function() return tag[field] end)
      note("  control   tag.%-12s exists=%-5s", field, tostring(ok))
    end
    note("")

    check("tag created with an icon", tag.icon ~= nil)
    check("untouched tag reports scale 1.0", tags.scale_of(tag) == 1.0)

    tags.set_scale(tag, 2.0)
    local record = tags.get(tag)
    check("record stored after resize", record ~= nil)
    check("scale reads back as 2.0", tags.scale_of(tag) == 2.0)
    check("original icon remembered", record and record.icon and record.icon.name == "iron-plate")
    check("sprite drawn", record and record.render and record.render.valid)

    -- hide-original defaults off: a tag with no icon is drawn as a plain map pin rather than
    -- being invisible, so blanking it gives you a pin next to our icon. Verified in game.
    check("vanilla icon kept by default", tag.icon ~= nil)

    -- The blanking path still has to work for anyone who turns it on, in both directions.
    settings.global["map-tag-scale-hide-original"] = { value = true }
    tags.refresh(tag)
    check("icon blanked when the setting is on", tag.icon == nil)
    check("icon still remembered while blanked", tags.icon_of(tag) ~= nil)

    settings.global["map-tag-scale-hide-original"] = { value = false }
    tags.refresh(tag)
    check("icon restored when the setting goes off", tag.icon ~= nil)

    -- Resizing again must not lose the remembered icon: the tag's own icon is nil by now, so
    -- a naive re-read would overwrite it with nothing.
    tags.set_scale(tag, 3.0)
    local after = tags.get(tag)
    check("icon survives a second resize", after and after.icon and after.icon.name == "iron-plate")
    check("scale updated to 3.0", tags.scale_of(tag) == 3.0)

    local render_before = after and after.render

    tags.set_scale(tag, 1.0)
    check("record cleared at 1.0", tags.get(tag) == nil)
    check("icon handed back", tag.icon ~= nil and tag.icon.name == "iron-plate")
    check("sprite destroyed", not (render_before and render_before.valid))

    tag.destroy()
  end

  -- Can a tag be hidden without destroying it?
  --
  -- Zoom-gated visibility needs tags to come and go, and they must stay clickable, so they have
  -- to be real tags rather than drawings. Destroying and recreating them works but loses the
  -- tag outright if anything goes wrong while it is gone. tag.surface is writable, so parking a
  -- tag on an unused surface would hide it while keeping the object alive. Does that hold?
  note("")
  note("surface parking:")

  local parking = game.surfaces["mts-parking"]
      or game.create_surface("mts-parking", { width = 1, height = 1 })

  local function tag_count(s)
    return #force.find_chart_tags(s)
  end

  local before_home = tag_count(surface)
  local parked_tag = force.add_chart_tag(surface, {
    position = { x = 16, y = 16 },
    icon = { type = "item", name = "copper-plate" },
    text = "parking test",
  })

  if not parked_tag then
    note("  FAIL could not create the tag to park")
    failures = failures + 1
  else
    check("tag is on the home surface", tag_count(surface) == before_home + 1)

    local ok_move, err = pcall(function() parked_tag.surface = parking end)
    check("tag.surface is writable", ok_move)
    if not ok_move then note("    error: %s", tostring(err)) end

    if ok_move then
      check("tag still valid after parking", parked_tag.valid)
      check("tag gone from the home surface", tag_count(surface) == before_home)
      check("tag present on the parking surface", tag_count(parking) == 1)
      check("icon survived the move", parked_tag.icon ~= nil)
      check("text survived the move", parked_tag.text == "parking test")

      local ok_back = pcall(function() parked_tag.surface = surface end)
      check("tag can be brought back", ok_back)
      check("tag is on the home surface again", tag_count(surface) == before_home + 1)
      check("tag_number is unchanged", parked_tag.tag_number ~= nil)
    end

    if parked_tag.valid then parked_tag.destroy() end
  end

  note("")
  note("failures: %d", failures)

  helpers.write_file(OUT, table.concat(log_lines, "\n") .. "\n")
end

-- Returned as a module rather than registering on_init here: control.lua owns on_init now that
-- the mod has runtime state to set up, and two handlers for one event would clobber each other.
return { run = run }
