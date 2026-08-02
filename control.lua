-- map-tag-scale
--
-- Global tag sizing is data-stage (settings.lua + data-final-fixes.lua) and needs nothing here.
-- This file drives per-tag sizing, which does: the vanilla tag dialog cannot be extended, so
-- the mod hangs off the three chart tag events instead. See CLAUDE.md for why that is the only
-- option available.

local tags = require("tags")
local gui = require("gui")

local SELF_TEST = false
local DEBUG_DUMP = false

-- Required here rather than inside on_init: Factorio only permits require during the loading
-- stage, and calling it from an event handler is a hard error.
local selftest = SELF_TEST and require("dev-selftest") or nil

----------------------------------------------------------------------------------------------
-- Chart tag events
----------------------------------------------------------------------------------------------

--- Opening the size panel is per-player and opt-out: it fires on every tag you confirm, which
--- is the whole point, but that is also exactly the sort of thing people want to switch off.
local function maybe_open_panel(event)
  local player_index = event.player_index
  if not player_index then return end -- script-created tag, nobody to show it to

  local player = game.get_player(player_index)
  if not player then return end

  local prefs = settings.get_player_settings(player)
  if not prefs["map-tag-scale-panel-after-create"].value then return end

  gui.open_single(player, event.tag)
end

script.on_event(defines.events.on_chart_tag_added, function(event)
  if tags.is_suppressed() then return end
  maybe_open_panel(event)
end)

script.on_event(defines.events.on_chart_tag_modified, function(event)
  -- Blanking a tag's icon is itself a modification, so without this the handler re-enters
  -- every time we touch a tag.
  if tags.is_suppressed() then return end

  -- The tag may have moved, or had its icon changed in the vanilla dialog. Either way the
  -- sprite we draw for it is now stale.
  tags.refresh(event.tag)
  maybe_open_panel(event)
end)

script.on_event(defines.events.on_chart_tag_removed, function(event)
  if tags.is_suppressed() then return end
  local tag = event.tag
  if tag and tag.valid then
    tags.forget(tag.surface.index, tag.tag_number)
  end
end)

----------------------------------------------------------------------------------------------
-- GUI
----------------------------------------------------------------------------------------------

script.on_event(defines.events.on_gui_click, gui.on_click)
script.on_event(defines.events.on_gui_value_changed, gui.on_value_changed)
script.on_event(defines.events.on_gui_closed, gui.on_closed)

script.on_event("map-tag-scale-open-manager", function(event)
  local player = game.get_player(event.player_index)
  if player then gui.toggle_manager(player) end
end)

----------------------------------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------------------------------

local function init()
  storage.tags = storage.tags or {}
  storage.open_panel = storage.open_panel or {}
  storage.manager_surface = storage.manager_surface or {}
end

script.on_init(function()
  init()
  if selftest then selftest.run() end
end)

script.on_configuration_changed(function()
  init()
  -- Render objects do not survive a mod version change intact, and tags may have been deleted
  -- while the mod was disabled.
  tags.rebuild()
end)

-- Both the calibration and the hide-original toggle change how every resized tag is drawn, and
-- the point of making them runtime settings is seeing the result immediately.
script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  if event.setting == "map-tag-scale-base" or event.setting == "map-tag-scale-hide-original" then
    tags.rebuild()
  end
end)

script.on_load(function() end)

return { debug_dump = DEBUG_DUMP }
