-- Named zoom layers.
--
-- Setting two zoom numbers per tag does not scale: a base with two hundred tags means two
-- hundred pairs of numbers that have to agree with each other by hand. A layer is that pair,
-- named once and shared -- assign a tag to "Landmark" and it follows whatever range Landmark
-- has, and moving the range moves every tag on it.
--
-- Layers are per save rather than per force. Forces sharing a vocabulary of zoom levels is the
-- sane default, and the mod is built for single player anyway.

local M = {}

--- Seeded rather than left empty: three names give the idea immediately, where an empty list
--- just asks a question. Their ranges start unset, so they do nothing until configured -- which
--- is the safe direction for something that hides things.
local DEFAULT_LAYERS = { "Landmark", "District", "Detail" }

local function store()
  if not storage.layers then
    storage.layers = {}
    storage.next_layer_id = 1
    for _, name in ipairs(DEFAULT_LAYERS) do
      M.create(name)
    end
  end
  return storage.layers
end

function M.all()
  return store()
end

function M.get(layer_id)
  if not layer_id then return nil end
  for _, layer in ipairs(store()) do
    if layer.id == layer_id then return layer end
  end
  return nil
end

function M.create(name)
  storage.layers = storage.layers or {}
  storage.next_layer_id = storage.next_layer_id or 1

  local layer = {
    id = storage.next_layer_id,
    name = name or ("Layer " .. storage.next_layer_id),
    outer_zoom = nil,
    inner_zoom = nil,
  }
  storage.next_layer_id = storage.next_layer_id + 1
  table.insert(storage.layers, layer)
  return layer
end

function M.rename(layer_id, name)
  local layer = M.get(layer_id)
  if layer and name and name ~= "" then
    layer.name = name
  end
end

--- Returns false plus a reason, matching set_band: an outer limit above the inner one is an
--- empty range and would hide every tag on the layer at every zoom.
function M.set_range(layer_id, outer_zoom, inner_zoom)
  local layer = M.get(layer_id)
  if not layer then return false, "invalid-layer" end
  if outer_zoom and inner_zoom and outer_zoom > inner_zoom then
    return false, "empty-band"
  end
  layer.outer_zoom = outer_zoom
  layer.inner_zoom = inner_zoom
  return true
end

--- Deleting a layer must not strand the tags on it. The caller passes a release function so
--- this module does not need to know how tags are stored.
function M.delete(layer_id, release)
  local layers = store()
  for index, layer in ipairs(layers) do
    if layer.id == layer_id then
      table.remove(layers, index)
      if release then release(layer_id) end
      if storage.default_layer_id == layer_id then
        storage.default_layer_id = nil
      end
      return true
    end
  end
  return false
end

function M.default_layer_id()
  return storage.default_layer_id
end

function M.set_default_layer(layer_id)
  storage.default_layer_id = layer_id
end

--- Names for a dropdown, plus the index of a given layer within it. Index 1 is always
--- "no layer", so the caller can map a selection straight back to an id.
function M.dropdown_items(none_caption)
  local items = { none_caption }

  -- Indices are assigned explicitly rather than appended with #ids.
  --
  -- Slot 1 is "no layer" and so has no id. `{ nil }` is an empty table -- a table whose first
  -- element is nil has length 0 -- so `ids[#ids + 1] = ...` would write the first real layer
  -- into slot 1, shifting every id one place against its caption. That produced a dropdown
  -- where picking Landmark set District, District set Detail, and No layer set Landmark.
  local ids = {}
  for index, layer in ipairs(store()) do
    items[index + 1] = layer.name
    ids[index + 1] = layer.id
  end

  return items, ids
end

function M.index_of(layer_id)
  if not layer_id then return 1 end
  for index, layer in ipairs(store()) do
    if layer.id == layer_id then return index + 1 end
  end
  return 1
end

return M
