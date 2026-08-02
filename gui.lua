-- The vanilla tag dialog cannot be extended -- no anchor, no open event, no way to read which
-- tag is open (CLAUDE.md has the four checks). So the band controls live in a panel that opens
-- on the tag you just confirmed, plus a manager for tags made earlier.
--
-- Limits are set with "use current zoom" rather than by typing a number. A raw zoom value means
-- nothing to anyone -- you would be guessing at figures like 0.14 -- whereas "zoom to where you
-- want it to vanish, then press the button" needs no explanation and cannot be set wrongly.

local tags = require("tags")

local M = {}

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

  local hint = body.add({ type = "label", caption = { "map-tag-layers.how-to" } })
  hint.style.single_line = false
  hint.style.maximal_width = 420
  hint.style.font_color = { 0.75, 0.75, 0.75 }
  hint.style.bottom_padding = 4

  limit_row(body, { "map-tag-layers.outer-limit" }, { "map-tag-layers.outer-limit-tooltip" },
    outer, "mtl-outer-current", "mtl-outer-clear")
  limit_row(body, { "map-tag-layers.inner-limit" }, { "map-tag-layers.inner-limit-tooltip" },
    inner, "mtl-inner-current", "mtl-inner-clear")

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
  local scroll = body.add({ type = "scroll-pane", direction = "vertical" })
  scroll.style.maximal_height = 400
  scroll.style.minimal_width = 520

  local entries = tags.list_for(player.force, player.surface)
  if #entries == 0 then
    scroll.add({ type = "label", caption = { "map-tag-layers.no-tags" } })
  end

  table.sort(entries, function(a, b)
    return (a.tag.text or "") < (b.tag.text or "")
  end)

  for _, entry in pairs(entries) do
    local tag = entry.tag
    if tag.valid then
      local row = scroll.add({ type = "flow", direction = "horizontal" })
      row.style.vertical_align = "center"

      add_icon(row, tag)

      local name = row.add({ type = "label", caption = label_for(player.force, tag) })
      name.style.width = 160

      local band = row.add({
        type = "label",
        caption = (entry.outer_zoom or entry.inner_zoom)
            and string.format("%s - %s",
              entry.outer_zoom and string.format("%.3f", entry.outer_zoom) or "*",
              entry.inner_zoom and string.format("%.3f", entry.inner_zoom) or "*")
            or { "map-tag-layers.always-visible" },
      })
      band.style.width = 140

      local state = row.add({
        type = "label",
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

  local goto_number = tonumber(name:match("^mts%-goto%-(%d+)$"))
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

  local edit = tonumber(name:match("^mts%-edit%-(%d+)$"))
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
