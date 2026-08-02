-- The vanilla tag dialog cannot be extended -- no anchor, no open event, no way to read which
-- tag is open (CLAUDE.md has the four checks). So per-tag sizing is offered two ways, both
-- built on the chart tag events, which fire on Confirm:
--
--   * a small panel that opens on the tag you just placed or edited
--   * a manager listing every tag on the surface, for tags made earlier
--
-- Sliders are in steps of 0.25 between 0.25x and 8x. The slider is integer-valued underneath
-- because LuaGuiElement sliders deal in whole steps more predictably than fractions.

local tags = require("tags")

local M = {}

local STEP = 0.25
local MIN_STEP, MAX_STEP = 1, 32 -- 0.25x .. 8x

local function to_steps(scale) return math.floor(scale / STEP + 0.5) end
local function from_steps(steps) return steps * STEP end

local function fmt(scale) return string.format("%.2fx", scale) end

--- Chart tags have no lookup by number, so scan the surface. Only called from GUI code, which
--- is a human-speed event.
local function find_tag(player, surface_index, tag_number)
  local surface = game.surfaces[surface_index]
  if not surface then return nil end
  for _, tag in pairs(player.force.find_chart_tags(surface)) do
    if tag.tag_number == tag_number then return tag end
  end
  return nil
end

local function label_for(tag)
  if tag.text and tag.text ~= "" then return tag.text end
  return { "map-tag-scale.untitled-tag" }
end

local function destroy(player, name)
  local existing = player.gui.screen[name]
  if existing then existing.destroy() end
end

----------------------------------------------------------------------------------------------
-- Panel for a single tag
----------------------------------------------------------------------------------------------

function M.open_single(player, tag)
  destroy(player, "mts-single")

  local frame = player.gui.screen.add({
    type = "frame",
    name = "mts-single",
    direction = "vertical",
  })
  frame.auto_center = true

  local titlebar = frame.add({ type = "flow", direction = "horizontal" })
  titlebar.add({ type = "label", caption = { "map-tag-scale.panel-title" }, style = "frame_title" })
  local filler = titlebar.add({ type = "empty-widget", style = "draggable_space_header" })
  filler.style.horizontally_stretchable = true
  filler.style.height = 24
  titlebar.drag_target = frame
  titlebar.add({
    type = "sprite-button",
    name = "mts-close-single",
    sprite = "utility/close",
    style = "frame_action_button",
  })

  local body = frame.add({ type = "frame", style = "inside_shallow_frame_with_padding", direction = "vertical" })
  body.add({ type = "label", caption = label_for(tag) })

  local row = body.add({ type = "flow", direction = "horizontal" })
  row.style.vertical_align = "center"

  local scale = tags.scale_of(tag)
  local slider = row.add({
    type = "slider",
    name = "mts-slider-single",
    minimum_value = MIN_STEP,
    maximum_value = MAX_STEP,
    value = to_steps(scale),
    value_step = 1,
  })
  slider.style.width = 200

  local value = row.add({ type = "label", name = "mts-value-single", caption = fmt(scale) })
  value.style.width = 50

  row.add({ type = "button", name = "mts-reset-single", caption = { "map-tag-scale.reset" } })

  -- Remembered rather than derived: the tag this panel edits cannot be recovered from the GUI
  -- element itself, and the player may move the map underneath it.
  storage.open_panel = storage.open_panel or {}
  storage.open_panel[player.index] = {
    surface_index = tag.surface.index,
    tag_number = tag.tag_number,
  }

  player.opened = frame
end

----------------------------------------------------------------------------------------------
-- Manager, listing every tag on the surface
----------------------------------------------------------------------------------------------

function M.toggle_manager(player)
  if player.gui.screen["mts-manager"] then
    destroy(player, "mts-manager")
    return
  end

  local frame = player.gui.screen.add({
    type = "frame",
    name = "mts-manager",
    direction = "vertical",
  })
  frame.auto_center = true

  local titlebar = frame.add({ type = "flow", direction = "horizontal" })
  titlebar.add({ type = "label", caption = { "map-tag-scale.manager-title" }, style = "frame_title" })
  local filler = titlebar.add({ type = "empty-widget", style = "draggable_space_header" })
  filler.style.horizontally_stretchable = true
  filler.style.height = 24
  titlebar.drag_target = frame
  titlebar.add({
    type = "sprite-button",
    name = "mts-close-manager",
    sprite = "utility/close",
    style = "frame_action_button",
  })

  local body = frame.add({ type = "frame", style = "inside_shallow_frame_with_padding", direction = "vertical" })
  local scroll = body.add({ type = "scroll-pane", direction = "vertical" })
  scroll.style.maximal_height = 400
  scroll.style.minimal_width = 460

  local surface = player.surface
  local entries = tags.all_for_force(player.force, surface)

  if #entries == 0 then
    scroll.add({ type = "label", caption = { "map-tag-scale.no-tags" } })
  end

  table.sort(entries, function(a, b)
    return (a.tag.text or "") < (b.tag.text or "")
  end)

  for _, entry in pairs(entries) do
    local tag = entry.tag
    local row = scroll.add({ type = "flow", direction = "horizontal" })
    row.style.vertical_align = "center"

    local name = row.add({ type = "label", caption = label_for(tag) })
    name.style.width = 180

    local slider = row.add({
      type = "slider",
      name = "mts-row-slider-" .. tag.tag_number,
      minimum_value = MIN_STEP,
      maximum_value = MAX_STEP,
      value = to_steps(entry.scale),
      value_step = 1,
    })
    slider.style.width = 180

    local value = row.add({
      type = "label",
      name = "mts-row-value-" .. tag.tag_number,
      caption = fmt(entry.scale),
    })
    value.style.width = 50
  end

  storage.manager_surface = storage.manager_surface or {}
  storage.manager_surface[player.index] = surface.index

  player.opened = frame
end

----------------------------------------------------------------------------------------------
-- Events
----------------------------------------------------------------------------------------------

function M.on_click(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  if element.name == "mts-close-single" then
    destroy(player, "mts-single")
  elseif element.name == "mts-close-manager" then
    destroy(player, "mts-manager")
  elseif element.name == "mts-reset-single" then
    local ref = storage.open_panel and storage.open_panel[player.index]
    if ref then
      local tag = find_tag(player, ref.surface_index, ref.tag_number)
      if tag then tags.set_scale(tag, 1.0) end
      local frame = player.gui.screen["mts-single"]
      if frame then
        frame["mts-slider-single"] = nil
      end
      destroy(player, "mts-single")
    end
  end
end

function M.on_value_changed(event)
  local element = event.element
  if not (element and element.valid) then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  local scale = from_steps(element.slider_value)

  if element.name == "mts-slider-single" then
    local ref = storage.open_panel and storage.open_panel[player.index]
    if not ref then return end
    local tag = find_tag(player, ref.surface_index, ref.tag_number)
    if not tag then return end

    tags.set_scale(tag, scale)
    local value = element.parent["mts-value-single"]
    if value then value.caption = fmt(scale) end
    return
  end

  local tag_number = tonumber(element.name:match("^mts%-row%-slider%-(%d+)$"))
  if tag_number then
    local surface_index = storage.manager_surface and storage.manager_surface[player.index]
    if not surface_index then return end
    local tag = find_tag(player, surface_index, tag_number)
    if not tag then return end

    tags.set_scale(tag, scale)
    local value = element.parent["mts-row-value-" .. tag_number]
    if value then value.caption = fmt(scale) end
  end
end

function M.on_closed(event)
  local element = event.element
  if not (element and element.valid) then return end
  if element.name == "mts-single" or element.name == "mts-manager" then
    element.destroy()
  end
end

return M
