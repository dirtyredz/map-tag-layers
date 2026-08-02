-- map-tag-layers
--
-- Two features, deliberately unrelated in implementation:
--
--   * global tag sizing, which is pure data stage (settings.lua + data-final-fixes.lua) and
--     needs nothing here
--   * per-tag zoom bands, which is all of this file
--
-- The vanilla tag dialog cannot be extended, so the band controls hang off the chart tag
-- events instead. See CLAUDE.md for why that is the only option available.

local tags = require("tags")
local gui = require("gui")
local layers = require("layers")

local SELF_TEST = false
local DEBUG_DUMP = false

-- Required here rather than inside on_init: Factorio only permits require during the loading
-- stage, and calling it from an event handler is a hard error.
local selftest = SELF_TEST and require("dev-selftest") or nil

-- Zoom is polled rather than pushed -- there is no zoom-changed event. Twice a second is well
-- under human reaction time for something appearing on a map, and cheap: the work is one table
-- walk over banded tags only, and a save with no bands does nothing at all.
local POLL_INTERVAL = 30

----------------------------------------------------------------------------------------------
-- Chart tag events
----------------------------------------------------------------------------------------------

local function maybe_open_panel(event)
  local player_index = event.player_index
  if not player_index then return end -- script-created tag, nobody to show it to

  local player = game.get_player(player_index)
  if not player then return end

  if not settings.get_player_settings(player)["map-tag-layers-panel-after-create"].value then
    return
  end

  gui.open_single(player, event.tag)
end

script.on_event(defines.events.on_chart_tag_added, function(event)
  if tags.is_suppressed() then return end

  -- A default layer means new tags land somewhere sensible instead of always-visible, which is
  -- the whole point for anyone who has settled on a set of layers.
  local default_layer = layers.default_layer_id()
  if default_layer and event.tag and event.tag.valid then
    tags.set_layer(event.tag, default_layer)
    tags.evaluate()
  end

  maybe_open_panel(event)
end)

script.on_event(defines.events.on_chart_tag_modified, function(event)
  -- Parking a tag moves it between surfaces, which is itself a modification. Without this the
  -- handler re-enters every time a band hides or shows a tag.
  if tags.is_suppressed() then return end

  -- If they renamed a tag whose label is hidden, the text they just typed is the real one and
  -- the stored copy is stale. Without this the rename would silently vanish.
  tags.on_tag_modified(event.tag)

  maybe_open_panel(event)
end)

script.on_event(defines.events.on_chart_tag_removed, function(event)
  if tags.is_suppressed() then return end
  local tag = event.tag
  if tag and tag.valid then
    tags.forget(event.force, tag.tag_number)
  end
end)

----------------------------------------------------------------------------------------------
-- GUI
----------------------------------------------------------------------------------------------

script.on_event(defines.events.on_gui_click, gui.on_click)
script.on_event(defines.events.on_gui_closed, gui.on_closed)
script.on_event(defines.events.on_gui_checked_state_changed, gui.on_checked)
script.on_event(defines.events.on_gui_selection_state_changed, gui.on_selection)
script.on_event(defines.events.on_gui_text_changed, gui.on_text_changed)
script.on_event(defines.events.on_gui_confirmed, gui.on_confirmed)

script.on_event("map-tag-layers-open-manager", function(event)
  local player = game.get_player(event.player_index)
  if player then gui.toggle_manager(player) end
end)

script.on_event(defines.events.on_lua_shortcut, function(event)
  if event.prototype_name ~= "map-tag-layers-manager" then return end
  local player = game.get_player(event.player_index)
  if player then gui.toggle_manager(player) end
end)

----------------------------------------------------------------------------------------------
-- Zoom polling
----------------------------------------------------------------------------------------------

script.on_nth_tick(POLL_INTERVAL, function()
  if storage.bands and next(storage.bands) then
    tags.evaluate()
  end
  -- Cheap no-op unless a panel is open, and what makes its "at this zoom" line track the map.
  gui.refresh_open_panels()
end)

----------------------------------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------------------------------

local function init()
  storage.bands = storage.bands or {}
  storage.open_panel = storage.open_panel or {}
end

script.on_init(function()
  init()
  if selftest then selftest.run() end
end)

script.on_configuration_changed(function()
  init()
  -- Never leave tags stranded on the parking surface across an upgrade, or across the mod being
  -- disabled and re-enabled. They come home first and the next poll hides them again if their
  -- band still says so.
  tags.restore_all()
end)

return { debug_dump = DEBUG_DUMP }
