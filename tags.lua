-- Per-tag sizing.
--
-- A vanilla chart tag has no size property (see CLAUDE.md), so a resized tag is drawn by us:
-- a chart-mode render object at the tag's position, with the tag's own icon blanked so the two
-- do not overlap. The tag object itself is left alive underneath, which is what keeps map
-- search, click-to-edit and its position intact.
--
-- A tag at scale 1 is not touched at all. Vanilla draws it, we store nothing, and installing
-- the mod changes nothing until a size is actually set. That also bounds what is lost if the
-- mod is removed: only tags you deliberately resized are affected, and the manager can hand
-- their icons back before you uninstall.

local M = {}

-- SignalID.type -> sprite path prefix. `type` is nil for items.
local SPRITE_PREFIX = {
  item = "item",
  fluid = "fluid",
  virtual = "virtual-signal",
  recipe = "recipe",
  entity = "entity",
  quality = "quality",
  ["space-location"] = "space-location",
  ["asteroid-chunk"] = "asteroid-chunk",
}

-- True while we are writing to a tag ourselves, so the resulting on_chart_tag_modified can be
-- ignored instead of recursing.
local suppress = false

function M.is_suppressed()
  return suppress
end

local function sprite_path(icon)
  if not icon or not icon.name then return nil end
  local prefix = SPRITE_PREFIX[icon.type or "item"]
  if not prefix then return nil end
  local path = prefix .. "/" .. icon.name
  if not helpers.is_valid_sprite_path(path) then return nil end
  return path
end

local function store()
  storage.tags = storage.tags or {}
  return storage.tags
end

local function surface_bucket(surface_index)
  local s = store()
  s[surface_index] = s[surface_index] or {}
  return s[surface_index]
end

--- The record for a tag, or nil if it has never been resized.
function M.get(tag)
  if not (tag and tag.valid) then return nil end
  local bucket = store()[tag.surface.index]
  return bucket and bucket[tag.tag_number] or nil
end

function M.scale_of(tag)
  local record = M.get(tag)
  return record and record.scale or 1.0
end

local function destroy_render(record)
  if record.render and record.render.valid then
    record.render.destroy()
  end
  record.render = nil
end

--- Draw (or redraw) the sprite for a tag that has a custom size.
local function draw(tag, record)
  destroy_render(record)

  local path = sprite_path(record.icon)
  if not path then return end

  -- base_scale calibrates "our sprite at size 1.0 looks like a vanilla tag". The vanilla
  -- constants (18 and 8) are undocumented, so this is a startup setting rather than a guess
  -- baked into the code -- see CLAUDE.md.
  local base = settings.startup["map-tag-scale-base"].value
  local scale = base * record.scale

  record.render = rendering.draw_sprite({
    sprite = path,
    target = tag.position,
    surface = tag.surface,
    forces = { tag.force },
    render_mode = "chart",
    x_scale = scale,
    y_scale = scale,
  })
end

--- Give a tag its vanilla icon back and stop drawing it ourselves.
function M.release(tag)
  local record = M.get(tag)
  if not record then return end

  destroy_render(record)
  if tag.valid and record.icon then
    suppress = true
    tag.icon = record.icon
    suppress = false
  end
  store()[tag.surface.index][tag.tag_number] = nil
end

--- Set a tag's size. 1.0 hands it back to vanilla.
function M.set_scale(tag, scale)
  if not (tag and tag.valid) then return end

  if scale == 1.0 then
    M.release(tag)
    return
  end

  local bucket = surface_bucket(tag.surface.index)
  local record = bucket[tag.tag_number]

  if not record then
    -- First resize: remember the icon before blanking it, or it is gone for good.
    record = { icon = tag.icon, scale = scale }
    bucket[tag.tag_number] = record
  else
    record.scale = scale
  end

  if settings.global["map-tag-scale-hide-original"].value and tag.icon then
    suppress = true
    tag.icon = nil
    suppress = false
  end

  draw(tag, record)
end

--- Re-draw after the tag moved, or after its icon was edited in the vanilla dialog.
function M.refresh(tag)
  local record = M.get(tag)
  if not record then return end

  -- The player may have set a new icon in the vanilla dialog. If they did, that is the icon we
  -- should be drawing from now on.
  if tag.icon then
    record.icon = tag.icon
    if settings.global["map-tag-scale-hide-original"].value then
      suppress = true
      tag.icon = nil
      suppress = false
    end
  end

  draw(tag, record)
end

function M.forget(surface_index, tag_number)
  local bucket = store()[surface_index]
  if not bucket then return end
  local record = bucket[tag_number]
  if record then
    destroy_render(record)
    bucket[tag_number] = nil
  end
end

--- Every resized tag, as { tag = LuaCustomChartTag, record = ... }, for the manager GUI.
function M.all_for_force(force, surface)
  local out = {}
  for _, tag in pairs(force.find_chart_tags(surface)) do
    local record = M.get(tag)
    out[#out + 1] = { tag = tag, scale = record and record.scale or 1.0 }
  end
  return out
end

--- Rebuild every rendering. Render objects do not survive a save/load reliably once the mod
--- changes, and stored tag_numbers can refer to tags deleted while the mod was off.
function M.rebuild()
  for surface_index, bucket in pairs(store()) do
    local surface = game.surfaces[surface_index]
    if not surface then
      storage.tags[surface_index] = nil
    else
      -- Index the surface's tags once rather than searching per record.
      local by_number = {}
      for _, force in pairs(game.forces) do
        for _, tag in pairs(force.find_chart_tags(surface)) do
          by_number[tag.tag_number] = tag
        end
      end

      for tag_number, record in pairs(bucket) do
        local tag = by_number[tag_number]
        if tag then
          draw(tag, record)
        else
          destroy_render(record)
          bucket[tag_number] = nil
        end
      end
    end
  end
end

return M
