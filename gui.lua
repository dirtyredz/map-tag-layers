-- The vanilla tag dialog cannot be extended -- no anchor, no open event, no way to read which
-- tag is open (CLAUDE.md has the four checks). So the band controls live in a panel that opens
-- on the tag you just confirmed, plus a manager for tags made earlier.
--
-- Limits are set with "use current zoom" rather than by typing a number. A raw zoom value means
-- nothing to anyone -- you would be guessing at figures like 0.14 -- whereas "zoom to where you
-- want it to vanish, then press the button" needs no explanation and cannot be set wrongly.

local tags = require("tags")
local layers = require("layers")

local M = {}

--- Dropdown index 1 is always "no layer", so an index maps straight back to an id.
local function layer_dropdown(parent, name, selected_id, width)
  local items, ids = layers.dropdown_items({ "map-tag-layers.no-layer" })
  local drop = parent.add({
    type = "drop-down",
    name = name,
    items = items,
    selected_index = layers.index_of(selected_id),
  })
  if width then drop.style.width = width end
  return drop, ids
end

local function layer_id_from_index(index)
  local _, ids = layers.dropdown_items("")
  return ids[index]
end

--- What a manager row says about a tag's effective range, given its layer or its own limits.
local function band_caption(outer, inner)
  if outer or inner then
    return string.format("%s - %s",
      outer and string.format("%.3f", outer) or "*",
      inner and string.format("%.3f", inner) or "*")
  end
  return { "map-tag-layers.always-visible" }
end

local function fmt_zoom(zoom)
  if not zoom then return { "map-tag-layers.not-set" } end
  return string.format("%.3f", zoom)
end

--- Uses the stored text rather than tag.text, so a tag whose label is hidden is still shown by
--- name in the mod's own lists -- hiding it on the map should not make it anonymous here.
local function label_for(force, tag)
  local text = tags.text_of(force, tag)
  if text and text ~= "" then return text end
  return string.format("%d, %d", math.floor(tag.position.x + 0.5), math.floor(tag.position.y + 0.5))
end

local function add_icon(parent, tag)
  local icon = tag.valid and tag.icon or nil
  local element
  local path
  if icon and icon.name then
    local prefix = ({
      item = "item", fluid = "fluid", virtual = "virtual-signal", recipe = "recipe",
      entity = "entity", quality = "quality", ["space-location"] = "space-location",
      ["asteroid-chunk"] = "asteroid-chunk",
    })[icon.type or "item"]
    if prefix then
      local candidate = prefix .. "/" .. icon.name
      if helpers.is_valid_sprite_path(candidate) then path = candidate end
    end
  end

  if path then
    element = parent.add({ type = "sprite", sprite = path })
  else
    element = parent.add({ type = "empty-widget" })
  end
  element.style.width = 32
  element.style.height = 32
  return element
end

local function destroy(player, name)
  local existing = player.gui.screen[name]
  if existing then existing.destroy() end
end

local function find_child(root, name)
  if root.name == name then return root end
  for _, child in pairs(root.children) do
    local found = find_child(child, name)
    if found then return found end
  end
  return nil
end

local function current_zoom(player)
  local ok, zoom = pcall(function() return player.zoom end)
  if ok and type(zoom) == "number" then return zoom end
  return nil
end

--- Chart tags have no lookup by number. Human-speed code only.
local function find_tag(player, tag_number)
  local record = tags.get(player.force, tag_number)
  if record and record.tag and record.tag.valid then return record.tag end

  for _, surface in pairs(game.surfaces) do
    for _, tag in pairs(player.force.find_chart_tags(surface)) do
      if tag.tag_number == tag_number then return tag end
    end
  end
  return nil
end

local function titlebar(frame, caption, close_name)
  local bar = frame.add({ type = "flow", direction = "horizontal" })
  bar.style.horizontal_spacing = 8

  -- drag_target has to be set on the elements the cursor actually lands on, not just on the
  -- flow containing them -- setting it only on the flow leaves the window unmovable. The title
  -- is marked ignored_by_interaction so drags pass through the text to the bar underneath.
  bar.drag_target = frame

  local title = bar.add({ type = "label", caption = caption, style = "frame_title" })
  title.ignored_by_interaction = true

  local filler = bar.add({ type = "empty-widget", style = "draggable_space_header" })
  filler.style.horizontally_stretchable = true
  filler.style.height = 24
  filler.drag_target = frame

  bar.add({
    type = "sprite-button",
    name = close_name,
    sprite = "utility/close",
    style = "frame_action_button",
  })
end

----------------------------------------------------------------------------------------------
-- Panel for a single tag
----------------------------------------------------------------------------------------------

--- Set the live "at this zoom" line. Called when the panel is built and again from the poll, so
--- moving the map updates it without the player having to reopen anything.
function M.refresh_status(player, tag_number, element)
  element = element or (player.gui.screen["mtl-single"]
      and find_child(player.gui.screen["mtl-single"], "mtl-status"))
  if not (element and element.valid) then return end

  local zoom = current_zoom(player)
  if not zoom then
    element.caption = { "map-tag-layers.zoom-unavailable" }
    element.style.font_color = { 0.8, 0.8, 0.8 }
    return
  end

  local outer, inner = tags.band_of(player.force, tag_number)
  if not outer and not inner then
    element.caption = { "map-tag-layers.status-always" }
    element.style.font_color = { 0.8, 0.8, 0.8 }
    return
  end

  if tags.shows_at(player.force, tag_number, zoom) then
    element.caption = { "map-tag-layers.status-visible" }
    element.style.font_color = { 0.5, 0.9, 0.5 }
  else
    element.caption = { "map-tag-layers.status-hidden" }
    element.style.font_color = { 0.95, 0.6, 0.4 }
  end
end

local function limit_row(parent, caption, tooltip, value, set_name, clear_name)
  local row = parent.add({ type = "flow", direction = "horizontal" })
  row.style.vertical_align = "center"
  row.style.top_padding = 6

  local label = row.add({ type = "label", caption = caption, tooltip = tooltip })
  label.style.width = 210

  -- "not set" reads as a state; a bare number reads as noise. The number is kept as a tooltip
  -- for anyone who wants it rather than being the primary thing on screen.
  local value_label = row.add({
    type = "label",
    caption = value and { "map-tag-layers.limit-set" } or { "map-tag-layers.not-set" },
    tooltip = value and string.format("zoom %.3f", value) or nil,
  })
  value_label.style.width = 80
  if value then value_label.style.font_color = { 0.6, 0.9, 0.6 } end

  row.add({ type = "button", name = set_name, caption = { "map-tag-layers.use-current" } })

  local clear = row.add({ type = "button", name = clear_name, caption = { "map-tag-layers.clear" } })
  clear.enabled = value ~= nil
end

function M.open_single(player, tag)
  local ref = storage.open_panel and storage.open_panel[player.index]
  local same_tag = ref and ref.tag_number == tag.tag_number

  -- The panel is rebuilt on every change so its labels stay honest, which would otherwise fling
  -- a window the player had dragged back to the centre each time they touched a button.
  local existing = player.gui.screen["mtl-single"]
  local kept_location = existing and existing.location or nil

  destroy(player, "mtl-single")

  local outer, inner = tags.band_of(player.force, tag.tag_number)

  local frame = player.gui.screen.add({ type = "frame", name = "mtl-single", direction = "vertical" })
  if kept_location then
    frame.location = kept_location
  else
    frame.auto_center = true
  end
  titlebar(frame, { "map-tag-layers.panel-title" }, "mtl-close-single")

  local body = frame.add({
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical",
  })

  local heading = body.add({ type = "flow", direction = "horizontal" })
  heading.style.vertical_align = "center"
  add_icon(heading, tag)
  heading.add({ type = "label", caption = label_for(player.force, tag) })

  -- The single most useful thing the panel can say: what your current view means for this tag.
  -- Two decimal zoom numbers do not tell anyone that, and this updates as you move the map.
  local status = body.add({ type = "label", name = "mtl-status", caption = "" })
  status.style.top_padding = 6
  status.style.bottom_padding = 2
  M.refresh_status(player, tag.tag_number, status)

  -- Layer first, because putting a tag on one is the answer most of the time and setting two
  -- numbers by hand is the fallback.
  local layer_row = body.add({ type = "flow", direction = "horizontal" })
  layer_row.style.vertical_align = "center"
  layer_row.style.top_padding = 6
  local layer_label = layer_row.add({ type = "label", caption = { "map-tag-layers.layer" } })
  layer_label.style.width = 90

  local current_layer = tags.layer_of(player.force, tag.tag_number)
  layer_dropdown(layer_row, "mtl-layer-select", current_layer, 160)

  local bulk = layer_row.add({
    type = "button",
    name = "mtl-apply-icon",
    caption = { "map-tag-layers.apply-to-icon" },
    tooltip = { "map-tag-layers.apply-to-icon-tooltip" },
  })
  bulk.enabled = (tag.icon ~= nil)

  local hint = body.add({ type = "label", caption = { "map-tag-layers.how-to" } })
  hint.style.single_line = false
  hint.style.maximal_width = 460
  hint.style.font_color = { 0.75, 0.75, 0.75 }
  hint.style.bottom_padding = 4

  -- The per-tag limits stay available, but a tag on a layer follows the layer, so showing them
  -- as editable would be a lie. They are greyed with a note pointing at the layer instead.
  if current_layer then
    local overridden = body.add({
      type = "label",
      caption = { "map-tag-layers.layer-governs", (layers.get(current_layer) or {}).name or "?" },
    })
    overridden.style.single_line = false
    overridden.style.maximal_width = 460
    overridden.style.font_color = { 0.7, 0.8, 0.95 }
  else
    limit_row(body, { "map-tag-layers.outer-limit" }, { "map-tag-layers.outer-limit-tooltip" },
      outer, "mtl-outer-current", "mtl-outer-clear")
    limit_row(body, { "map-tag-layers.inner-limit" }, { "map-tag-layers.inner-limit-tooltip" },
      inner, "mtl-inner-current", "mtl-inner-clear")
  end

  local label_row = body.add({ type = "flow", direction = "horizontal" })
  label_row.style.top_padding = 10
  label_row.style.vertical_align = "center"
  label_row.add({
    type = "checkbox",
    name = "mtl-show-label",
    caption = { "map-tag-layers.show-label" },
    tooltip = { "map-tag-layers.show-label-tooltip" },
    state = tags.label_visible(player.force, tag.tag_number),
  })

  local reopen = body.add({ type = "label", caption = { "map-tag-layers.reopen-hint" } })
  reopen.style.top_padding = 8
  reopen.style.single_line = false
  reopen.style.maximal_width = 420
  reopen.style.font_color = { 0.65, 0.65, 0.65 }

  local error_label = body.add({ type = "label", name = "mtl-error", caption = "" })
  error_label.style.font_color = { 1, 0.4, 0.4 }
  error_label.style.top_padding = 4
  error_label.style.single_line = false
  error_label.style.maximal_width = 380
  error_label.visible = false

  local footer = body.add({ type = "flow", direction = "horizontal" })
  footer.style.top_padding = 8
  footer.style.vertical_align = "center"
  footer.add({ type = "button", name = "mtl-reset-single", caption = { "map-tag-layers.reset" } })
  local push = footer.add({ type = "empty-widget" })
  push.style.horizontally_stretchable = true
  footer.add({
    type = "button",
    name = "mtl-confirm-single",
    caption = { "map-tag-layers.confirm" },
    style = "confirm_button",
  })

  storage.open_panel = storage.open_panel or {}
  storage.open_panel[player.index] = {
    tag_number = tag.tag_number,
    -- Captured once, so reopening the panel to refresh its labels does not overwrite what
    -- cancelling should return to.
    original_outer = same_tag and ref.original_outer or outer,
    original_inner = same_tag and ref.original_inner or inner,
  }

  player.opened = frame
end

----------------------------------------------------------------------------------------------
-- Manager
----------------------------------------------------------------------------------------------

--- Keep the shortcut bar button lit while the list is open, the way vanilla toggles behave.
local function set_shortcut(player, state)
  pcall(function() player.set_shortcut_toggled("map-tag-layers-manager", state) end)
end

function M.toggle_manager(player)
  if player.gui.screen["mtl-manager"] then
    destroy(player, "mtl-manager")
    set_shortcut(player, false)
    return
  end

  local frame = player.gui.screen.add({ type = "frame", name = "mtl-manager", direction = "vertical" })
  frame.auto_center = true
  titlebar(frame, { "map-tag-layers.manager-title" }, "mtl-close-manager")

  local body = frame.add({
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical",
  })
  -- Controls above the list: a search box and a layer filter. Past about thirty tags the list
  -- stops being readable without them.
  local controls = body.add({ type = "flow", direction = "horizontal" })
  controls.style.vertical_align = "center"
  controls.style.bottom_padding = 6

  controls.add({ type = "label", caption = { "map-tag-layers.search" } })
  local search = controls.add({
    type = "textfield",
    name = "mtl-search",
    text = storage.manager_search and storage.manager_search[player.index] or "",
  })
  search.style.width = 150

  controls.add({ type = "label", caption = { "map-tag-layers.filter" } })
  local filter_items = {
    { "map-tag-layers.filter-all" },
    { "map-tag-layers.filter-hidden" },
    { "map-tag-layers.filter-unassigned" },
  }
  local filter = controls.add({
    type = "drop-down",
    name = "mtl-filter",
    items = filter_items,
    selected_index = (storage.manager_filter and storage.manager_filter[player.index]) or 1,
  })
  filter.style.width = 150

  local scroll = body.add({ type = "scroll-pane", direction = "vertical" })
  scroll.style.maximal_height = 380
  scroll.style.minimal_width = 700

  local all_entries = tags.list_for(player.force, player.surface)

  -- Filtering happens here rather than in tags.list_for: what the player is looking for is a
  -- property of this window, not of the data.
  local needle = (storage.manager_search and storage.manager_search[player.index] or ""):lower()
  local mode = (storage.manager_filter and storage.manager_filter[player.index]) or 1

  local entries = {}
  for _, entry in pairs(all_entries) do
    local text = tags.text_of(player.force, entry.tag) or ""
    local matches_search = needle == "" or text:lower():find(needle, 1, true) ~= nil
    local matches_filter =
        (mode == 1)
        or (mode == 2 and entry.parked)
        or (mode == 3 and not entry.layer_id)
    if matches_search and matches_filter then
      entries[#entries + 1] = entry
    end
  end

  if #all_entries == 0 then
    scroll.add({ type = "label", caption = { "map-tag-layers.no-tags" } })
  elseif #entries == 0 then
    scroll.add({ type = "label", caption = { "map-tag-layers.no-matches" } })
  end

  table.sort(entries, function(a, b)
    return (tags.text_of(player.force, a.tag) or "") < (tags.text_of(player.force, b.tag) or "")
  end)

  for _, entry in pairs(entries) do
    local tag = entry.tag
    if tag.valid then
      local row = scroll.add({ type = "flow", direction = "horizontal" })
      row.style.vertical_align = "center"

      add_icon(row, tag)

      local name = row.add({ type = "label", caption = label_for(player.force, tag) })
      name.style.width = 160

      layer_dropdown(row, "mtl-row-layer-" .. tag.tag_number, entry.layer_id, 130)

      -- Named so a layer change can update them in place. Rebuilding the window would work but
      -- throws the scroll position back to the top, which is unusable when reassigning tags
      -- part-way down a long list.
      local band = row.add({
        type = "label",
        name = "mtl-row-band-" .. tag.tag_number,
        caption = band_caption(entry.outer_zoom, entry.inner_zoom),
      })
      band.style.width = 120

      local state = row.add({
        type = "label",
        name = "mtl-row-state-" .. tag.tag_number,
        caption = entry.parked and { "map-tag-layers.hidden-now" } or "",
      })
      state.style.width = 70

      row.add({
        type = "button",
        name = "mtl-goto-" .. tag.tag_number,
        caption = { "map-tag-layers.goto" },
        tooltip = { "map-tag-layers.goto-tooltip" },
      })

      row.add({
        type = "button",
        name = "mtl-edit-" .. tag.tag_number,
        caption = { "map-tag-layers.edit" },
      })
    end
  end

  ----------------------------------------------------------------------------------------------
  -- Layer editing, below the tag list
  ----------------------------------------------------------------------------------------------

  local layer_frame = frame.add({
    type = "frame",
    style = "inside_shallow_frame_with_padding",
    direction = "vertical",
  })
  layer_frame.add({ type = "label", caption = { "map-tag-layers.layers-heading" },
    style = "caption_label" })

  local default_row = layer_frame.add({ type = "flow", direction = "horizontal" })
  default_row.style.vertical_align = "center"
  default_row.style.bottom_padding = 4
  default_row.add({ type = "label", caption = { "map-tag-layers.default-layer" } })
  layer_dropdown(default_row, "mtl-default-layer", layers.default_layer_id(), 160)

  for _, layer in ipairs(layers.all()) do
    local row = layer_frame.add({ type = "flow", direction = "horizontal" })
    row.style.vertical_align = "center"

    local name_field = row.add({
      type = "textfield",
      name = "mtl-layer-name-" .. layer.id,
      text = layer.name,
    })
    name_field.style.width = 140

    local range = row.add({
      type = "label",
      caption = (layer.outer_zoom or layer.inner_zoom)
          and string.format("%s - %s",
            layer.outer_zoom and string.format("%.3f", layer.outer_zoom) or "*",
            layer.inner_zoom and string.format("%.3f", layer.inner_zoom) or "*")
          or { "map-tag-layers.no-range" },
    })
    range.style.width = 130

    row.add({
      type = "button",
      name = "mtl-layer-outer-" .. layer.id,
      caption = { "map-tag-layers.set-outer" },
      tooltip = { "map-tag-layers.set-outer-tooltip" },
    })
    row.add({
      type = "button",
      name = "mtl-layer-inner-" .. layer.id,
      caption = { "map-tag-layers.set-inner" },
      tooltip = { "map-tag-layers.set-inner-tooltip" },
    })
    row.add({
      type = "button",
      name = "mtl-layer-clear-" .. layer.id,
      caption = { "map-tag-layers.clear" },
    })
    row.add({
      type = "sprite-button",
      name = "mtl-layer-delete-" .. layer.id,
      sprite = "utility/trash",
      style = "tool_button_red",
      tooltip = { "map-tag-layers.delete-layer-tooltip" },
    })
  end

  local add_row = layer_frame.add({ type = "flow", direction = "horizontal" })
  add_row.style.top_padding = 4
  add_row.add({
    type = "button",
    name = "mtl-layer-add",
    caption = { "map-tag-layers.add-layer" },
  })

  local layer_error = layer_frame.add({ type = "label", name = "mtl-layer-error", caption = "" })
  layer_error.style.font_color = { 1, 0.4, 0.4 }
  layer_error.style.single_line = false
  layer_error.style.maximal_width = 640
  layer_error.visible = false

  set_shortcut(player, true)
  player.opened = frame
end

----------------------------------------------------------------------------------------------
-- Events
----------------------------------------------------------------------------------------------

local function close_single(player, keep)
  local ref = storage.open_panel and storage.open_panel[player.index]
  if ref and not keep then
    local tag = find_tag(player, ref.tag_number)
    if tag then tags.set_band(tag, ref.original_outer, ref.original_inner) end
    tags.evaluate()
  end
  if storage.open_panel then storage.open_panel[player.index] = nil end
  destroy(player, "mtl-single")
end

--- Apply a change and rebuild the panel so its labels match what just happened. A refused band
--- leaves the old one in place and says why, rather than failing silently.
local function update_band(player, outer, inner)
  local ref = storage.open_panel and storage.open_panel[player.index]
  if not ref then return end
  local tag = find_tag(player, ref.tag_number)
  if not tag then return end

  local ok, reason = tags.set_band(tag, outer, inner)
  if ok then
    tags.evaluate()
    ref.error = nil
  else
    ref.error = reason
  end

  local carried = ref.error
  M.open_single(player, tag)
  local fresh = storage.open_panel[player.index]
  if fresh then fresh.error = carried end
  if carried then
    local frame = player.gui.screen["mtl-single"]
    if frame then
      local slot = find_child(frame, "mtl-error")
      if slot then
        slot.caption = { "map-tag-layers.error-" .. carried }
        slot.visible = true
      end
    end
  end
end

function M.on_click(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  local name = element.name

  if name == "mtl-confirm-single" then
    close_single(player, true)
    return
  elseif name == "mtl-close-single" then
    close_single(player, false)
    return
  elseif name == "mtl-close-manager" then
    destroy(player, "mtl-manager")
    set_shortcut(player, false)
    return
  end

  -- Layer editing. Each of these reopens the manager, because a layer change moves ranges, row
  -- dropdowns and the visible-now column together and patching them individually would drift.
  if name == "mtl-layer-add" then
    layers.create()
    M.reopen_manager(player)
    return
  end

  local layer_id = tonumber(name:match("^mtl%-layer%-outer%-(%d+)$"))
  if layer_id then
    local layer = layers.get(layer_id)
    local ok, reason = layers.set_range(layer_id, current_zoom(player), layer and layer.inner_zoom)
    if ok then tags.evaluate() end
    M.reopen_manager(player, not ok and reason or nil)
    return
  end

  layer_id = tonumber(name:match("^mtl%-layer%-inner%-(%d+)$"))
  if layer_id then
    local layer = layers.get(layer_id)
    local ok, reason = layers.set_range(layer_id, layer and layer.outer_zoom, current_zoom(player))
    if ok then tags.evaluate() end
    M.reopen_manager(player, not ok and reason or nil)
    return
  end

  layer_id = tonumber(name:match("^mtl%-layer%-clear%-(%d+)$"))
  if layer_id then
    layers.set_range(layer_id, nil, nil)
    tags.evaluate()
    M.reopen_manager(player)
    return
  end

  layer_id = tonumber(name:match("^mtl%-layer%-delete%-(%d+)$"))
  if layer_id then
    -- Tags on a deleted layer come off it rather than being left pointing at nothing.
    layers.delete(layer_id, function(deleted)
      for _, force in pairs(game.forces) do
        tags.release_layer(force, deleted)
      end
    end)
    tags.evaluate()
    M.reopen_manager(player)
    return
  end

  if name == "mtl-apply-icon" then
    local ref = storage.open_panel and storage.open_panel[player.index]
    if not ref then return end
    local tag = find_tag(player, ref.tag_number)
    if not (tag and tag.icon) then return end

    local target_layer = tags.layer_of(player.force, tag.tag_number)
    local surface = tags.home_surface_of(player.force, tag.tag_number) or tag.surface
    local matched = tags.same_icon_tags(player.force, surface, tag.icon)
    for _, other in pairs(matched) do
      tags.set_layer(other, target_layer)
    end
    tags.evaluate()
    player.print({ "map-tag-layers.applied-to-icon", #matched })
    M.open_single(player, tag)
    return
  end

  local goto_number = tonumber(name:match("^mtl%-goto%-(%d+)$"))
  if goto_number then
    local tag = find_tag(player, goto_number)
    if not tag then return end

    -- home_surface_of rather than tag.surface: a hidden tag is sitting on the parking surface,
    -- and following it there would drop the player onto an empty 1x1 world.
    local surface = tags.home_surface_of(player.force, goto_number) or tag.surface
    local position = tag.position

    -- The remote controller is how 2.x moves the view to a position; zoom_to_world and open_map
    -- are 1.1 API and no longer exist. Guarded because not every controller can be swapped out
    -- of -- an editor or a cutscene will refuse.
    local ok, err = pcall(function()
      player.set_controller({
        type = defines.controllers.remote,
        position = position,
        surface = surface,
      })
    end)

    if not ok then
      player.print({ "map-tag-layers.goto-failed", tostring(err) })
    end
    return
  end

  local edit = tonumber(name:match("^mtl%-edit%-(%d+)$"))
  if edit then
    local tag = find_tag(player, edit)
    if tag then
      destroy(player, "mtl-manager")
      M.open_single(player, tag)
    end
    return
  end

  local ref = storage.open_panel and storage.open_panel[player.index]
  if not ref then return end
  local outer, inner = tags.band_of(player.force, ref.tag_number)

  if name == "mtl-outer-current" then
    update_band(player, current_zoom(player), inner)
  elseif name == "mtl-outer-clear" then
    update_band(player, nil, inner)
  elseif name == "mtl-inner-current" then
    update_band(player, outer, current_zoom(player))
  elseif name == "mtl-inner-clear" then
    update_band(player, outer, nil)
  elseif name == "mtl-reset-single" then
    update_band(player, nil, nil)
  end
end

--- Rebuild the manager in place, keeping where the player dragged it, and optionally showing
--- why something was refused.
function M.reopen_manager(player, error_reason)
  local existing = player.gui.screen["mtl-manager"]
  local kept_location = existing and existing.location or nil
  if existing then existing.destroy() end

  M.toggle_manager(player)

  local frame = player.gui.screen["mtl-manager"]
  if not frame then return end
  if kept_location then frame.location = kept_location end

  if error_reason then
    local slot = find_child(frame, "mtl-layer-error")
    if slot then
      slot.caption = { "map-tag-layers.error-" .. error_reason }
      slot.visible = true
    end
  end
end

--- Dropdowns: which layer a tag is on, which layer new tags start on, and the list filter.
function M.on_selection(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  local name = element.name

  if name == "mtl-layer-select" then
    local ref = storage.open_panel and storage.open_panel[player.index]
    if not ref then return end
    local tag = find_tag(player, ref.tag_number)
    if not tag then return end
    tags.set_layer(tag, layer_id_from_index(element.selected_index))
    tags.evaluate()
    M.open_single(player, tag)
    return
  end

  if name == "mtl-default-layer" then
    layers.set_default_layer(layer_id_from_index(element.selected_index))
    return
  end

  if name == "mtl-filter" then
    storage.manager_filter = storage.manager_filter or {}
    storage.manager_filter[player.index] = element.selected_index
    M.reopen_manager(player)
    return
  end

  local tag_number = tonumber(name:match("^mtl%-row%-layer%-(%d+)$"))
  if tag_number then
    local tag = find_tag(player, tag_number)
    if not tag then return end
    tags.set_layer(tag, layer_id_from_index(element.selected_index))
    tags.evaluate()

    -- Patch this row rather than rebuilding the window, so the list does not jump back to the
    -- top every time a tag is reassigned.
    local frame = player.gui.screen["mtl-manager"]
    if not frame then return end

    local record = tags.get(player.force, tag_number)
    local outer, inner = nil, nil
    if record then outer, inner = tags.effective_range(record) end

    local band = find_child(frame, "mtl-row-band-" .. tag_number)
    if band then band.caption = band_caption(outer, inner) end

    local state = find_child(frame, "mtl-row-state-" .. tag_number)
    if state then
      state.caption = (record and record.parked) and { "map-tag-layers.hidden-now" } or ""
    end
  end
end

--- Text fields: the search box and layer renaming. Renaming applies as you type rather than on
--- confirm, so the list does not need reopening for a name that is still being edited.
function M.on_text_changed(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  if element.name == "mtl-search" then
    storage.manager_search = storage.manager_search or {}
    storage.manager_search[player.index] = element.text
    -- Deliberately not reopening on every keystroke: rebuilding the window would destroy the
    -- textfield being typed into and take the cursor with it. Enter applies it -- see
    -- on_confirmed.
    return
  end

  local layer_id = tonumber(element.name:match("^mtl%-layer%-name%-(%d+)$"))
  if layer_id then
    layers.rename(layer_id, element.text)
  end
end

--- The label checkbox. Applies immediately like everything else in the panel; the panel is
--- rebuilt so the manager and heading pick the name back up.
function M.on_checked(event)
  local element = event.element
  if not (element and element.valid) then return end
  if element.name ~= "mtl-show-label" then return end

  local player = game.get_player(event.player_index)
  if not player then return end

  local ref = storage.open_panel and storage.open_panel[player.index]
  if not ref then return end
  local tag = find_tag(player, ref.tag_number)
  if not tag then return end

  tags.set_label_visible(tag, element.state)
  M.open_single(player, tag)
end

--- Enter in the search box applies it. The box cannot filter as you type, because rebuilding
--- the list destroys the field you are typing into.
function M.on_confirmed(event)
  local element = event.element
  if not (element and element.valid) then return end
  if element.name ~= "mtl-search" then return end

  local player = game.get_player(event.player_index)
  if player then M.reopen_manager(player) end
end

--- Driven from the poll so the status line follows the map while the panel is open.
function M.refresh_open_panels()
  if not storage.open_panel then return end
  for player_index, ref in pairs(storage.open_panel) do
    local player = game.get_player(player_index)
    if player and player.valid and player.gui.screen["mtl-single"] then
      M.refresh_status(player, ref.tag_number)
    end
  end
end

function M.on_closed(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  if element.name == "mtl-single" then
    close_single(player, false)
  elseif element.name == "mtl-manager" then
    element.destroy()
    set_shortcut(player, false)
  end
end

return M
