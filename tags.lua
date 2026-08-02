-- Per-tag zoom bands.
--
-- A tag can be given an outer limit (hide once you zoom further out than this) and an inner
-- limit (hide once you zoom further in). Between them it is an ordinary tag.
--
-- Hiding is done by moving the tag to an unused surface and back, never by destroying it. That
-- matters twice over: the tag stays a real tag, so it is still clickable, searchable and
-- editable whenever it is visible; and there is no window in which a crash or a disabled mod
-- could lose someone's tags. Verified round trip in dev-selftest.lua.
--
-- Drawing our own icon was tried first and abandoned: renderings cannot be clicked, which made
-- a resized tag decoration sitting on top of a normal-sized click target. See CLAUDE.md.

local layers = require("layers")

local M = {}

local PARKING_SURFACE = "map-tag-layers-hidden"

--- True while we move a tag ourselves, so the resulting chart tag events can be ignored.
local suppress = false

function M.is_suppressed()
  return suppress
end

local function store()
  storage.bands = storage.bands or {}
  return storage.bands
end

local function bucket_for(force)
  local s = store()
  s[force.index] = s[force.index] or {}
  return s[force.index]
end

--- Created lazily: a save that never uses a band never grows a surface it did not ask for.
local function parking_surface()
  local surface = game.surfaces[PARKING_SURFACE]
  if surface then return surface end
  return game.create_surface(PARKING_SURFACE, { width = 1, height = 1 })
end

function M.get(force, tag_number)
  local bucket = store()[force.index]
  return bucket and bucket[tag_number] or nil
end

--- nil when the tag has no band, so callers can distinguish "unset" from "0".
function M.band_of(force, tag_number)
  local record = M.get(force, tag_number)
  if not record then return nil, nil end
  return record.outer_zoom, record.inner_zoom
end

--- The surface a tag belongs to, which is *not* `tag.surface` while it is parked -- that would
--- send anyone following it to the hidden parking surface.
function M.home_surface_of(force, tag_number)
  local record = M.get(force, tag_number)
  if record and record.parked then
    return game.surfaces[record.home_surface_index]
  end
  if record and record.tag and record.tag.valid then
    return record.tag.surface
  end
  return nil
end

--- Would this tag be shown at the given zoom? Used by the panel to tell the player what their
--- current view means, which is far easier to understand than two decimal numbers.
function M.shows_at(force, tag_number, zoom)
  local record = M.get(force, tag_number)
  if not record then return true end
  if not zoom then return true end
  -- Through M rather than the local, because effective_range is defined further down.
  local outer, inner = M.effective_range(record)
  if outer and zoom < outer then return false end
  if inner and zoom > inner then return false end
  return true
end

----------------------------------------------------------------------------------------------
-- Parking
----------------------------------------------------------------------------------------------

local function park(record)
  if record.parked then return end
  local tag = record.tag
  if not (tag and tag.valid) then return end

  suppress = true
  record.home_surface_index = tag.surface.index
  tag.surface = parking_surface()
  suppress = false
  record.parked = true
end

local function unpark(record)
  if not record.parked then return end
  local tag = record.tag
  if not (tag and tag.valid) then
    record.parked = false
    return
  end

  local home = game.surfaces[record.home_surface_index] or game.surfaces[1]
  suppress = true
  tag.surface = home
  suppress = false
  record.parked = false
end

--- The range a record actually obeys. A tag on a layer follows the layer; a tag with its own
--- limits follows those. Layer wins, so moving a layer moves everything on it.
local function effective_range(record)
  if record.layer_id then
    local layer = layers.get(record.layer_id)
    if layer then return layer.outer_zoom, layer.inner_zoom end
    -- Layer deleted out from under it. Fall through to the tag's own limits rather than
    -- hiding it on the strength of a range that no longer exists.
  end
  return record.outer_zoom, record.inner_zoom
end

M.effective_range = effective_range

--- A zoom is inside the band when it is not past either limit. Either limit may be unset.
--- Larger zoom means closer in.
local function in_band(record, zoom)
  local outer, inner = effective_range(record)
  if outer and zoom < outer then return false end
  if inner and zoom > inner then return false end
  return true
end

----------------------------------------------------------------------------------------------
-- Evaluation
----------------------------------------------------------------------------------------------

--- Tags belong to a force rather than a player, so a tag can only be hidden for everyone at
--- once. With more than one player on a force the least surprising rule is that a tag shows if
--- *anyone* could see it; solo, which is what this is built for, the question does not arise.
local function force_zooms(force)
  local zooms = {}
  for _, player in pairs(force.players) do
    -- Only players actually looking at a map. In the world view `zoom` is on a different
    -- footing entirely, and comparing it against a threshold set on the map is meaningless.
    if player.valid and player.render_mode ~= defines.render_mode.game then
      local ok, zoom = pcall(function() return player.zoom end)
      if ok and type(zoom) == "number" then
        zooms[#zooms + 1] = zoom
      end
    end
  end
  return zooms
end

--- Park or unpark every banded tag according to where its force is currently looking.
function M.evaluate()
  for _, force in pairs(game.forces) do
    local bucket = store()[force.index]
    if bucket and next(bucket) then
      local zooms = force_zooms(force)

      -- Nobody on this force is looking at a map. Leave tags exactly as they are rather than
      -- flapping them all back on the moment someone closes the map.
      if #zooms > 0 then
        for tag_number, record in pairs(bucket) do
          if not (record.tag and record.tag.valid) then
            bucket[tag_number] = nil
          else
            local visible = false
            for _, zoom in ipairs(zooms) do
              if in_band(record, zoom) then
                visible = true
                break
              end
            end

            if visible then unpark(record) else park(record) end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------------
-- Editing
----------------------------------------------------------------------------------------------

local function ensure_record(tag)
  local bucket = bucket_for(tag.force)
  local record = bucket[tag.tag_number]
  if not record then
    record = { tag = tag, home_surface_index = tag.surface.index, parked = false }
    bucket[tag.tag_number] = record
  else
    -- The caller may hold a fresher handle than the one stored.
    record.tag = tag
    if not record.parked then
      record.home_surface_index = tag.surface.index
    end
  end
  return record, bucket
end

--- Drop a record that no longer says anything, so an untouched tag costs nothing.
local function prune(bucket, tag_number, record)
  if not record.outer_zoom and not record.inner_zoom
      and not record.layer_id and record.hidden_text == nil then
    unpark(record)
    bucket[tag_number] = nil
  end
end

--- Put a tag on a layer, or pass nil to take it off one. A tag on a layer keeps any custom
--- limits it had underneath, so coming off the layer returns it to what it was rather than to
--- nothing.
function M.set_layer(tag, layer_id)
  if not (tag and tag.valid) then return false, "invalid-tag" end
  local record, bucket = ensure_record(tag)
  record.layer_id = layer_id
  prune(bucket, tag.tag_number, record)
  return true
end

function M.layer_of(force, tag_number)
  local record = M.get(force, tag_number)
  return record and record.layer_id or nil
end

--- Take every tag off a layer that is being deleted, so none is left pointing at a range that
--- no longer exists. Records that were only tracking the layer are dropped entirely.
function M.release_layer(force, layer_id)
  local bucket = store()[force.index]
  if not bucket then return end
  for tag_number, record in pairs(bucket) do
    if record.layer_id == layer_id then
      record.layer_id = nil
      unpark(record)
      prune(bucket, tag_number, record)
    end
  end
end

--- Every tag on this surface sharing an icon with the given one, for bulk assignment. Matching
--- is on type and name together: [item=iron-plate] and [virtual-signal=iron-plate] are not the
--- same marker even though their names match.
function M.same_icon_tags(force, surface, icon)
  local out = {}
  if not (icon and icon.name) then return out end
  local want_type = icon.type or "item"

  for _, entry in pairs(M.list_for(force, surface)) do
    local other = entry.tag.valid and entry.tag.icon or nil
    -- A tag we are hiding the label of still has its icon; a tag on the parking surface is
    -- included because list_for reports it against its home surface.
    if other and other.name == icon.name and (other.type or "item") == want_type then
      out[#out + 1] = entry.tag
    end
  end
  return out
end

--- Is this tag's label drawn on the map?
function M.label_visible(force, tag_number)
  local record = M.get(force, tag_number)
  return not (record and record.hidden_text ~= nil)
end

--- The tag's real text, which lives in the record rather than on the tag while the label is
--- hidden. Anything showing a tag to the player wants this, not `tag.text`.
---
--- Takes the tag rather than just its number, because the overwhelmingly common case is a tag
--- with no record at all -- nothing banded, label visible -- and its text is simply its own. An
--- earlier version keyed only on the record and so returned nil for every untracked tag, which
--- meant names appeared in the lists only *after* hiding a label created a record.
function M.text_of(force, tag)
  if not (tag and tag.valid) then return nil end
  local record = M.get(force, tag.tag_number)
  if record and record.hidden_text ~= nil then return record.hidden_text end
  return tag.text
end

--- Show or hide a tag's label on the map.
---
--- There is no vanilla control for this: `tag.text` is both what gets drawn and what map search
--- matches, so hiding the label means blanking the text and holding it here.
function M.set_label_visible(tag, visible)
  if not (tag and tag.valid) then return false, "invalid-tag" end

  local record, bucket = ensure_record(tag)

  if visible then
    if record.hidden_text ~= nil then
      suppress = true
      tag.text = record.hidden_text
      suppress = false
      record.hidden_text = nil
    end
  elseif record.hidden_text == nil then
    record.hidden_text = tag.text or ""
    suppress = true
    tag.text = ""
    suppress = false
  end

  prune(bucket, tag.tag_number, record)
  return true
end

--- Called when the player edits a tag. If they typed a new name while the label was hidden, the
--- text they just entered is the real one and the stored copy is stale -- keep theirs and hide
--- it again, rather than silently reverting what they typed.
function M.on_tag_modified(tag)
  if not (tag and tag.valid) then return end
  local record = M.get(tag.force, tag.tag_number)
  if not record or record.hidden_text == nil then return end

  if tag.text and tag.text ~= "" then
    record.hidden_text = tag.text
    suppress = true
    tag.text = ""
    suppress = false
  end
end

--- Set or clear a tag's band. Passing nil for both limits removes the band entirely and hands
--- the tag back to the game.
---
--- Returns false plus a reason when the band is refused, rather than storing something that
--- cannot work.
function M.set_band(tag, outer_zoom, inner_zoom)
  if not (tag and tag.valid) then return false, "invalid-tag" end

  -- An outer limit above the inner limit is an empty range: there is no zoom at which the tag
  -- is visible, so it would vanish from the map and only be recoverable through the manager.
  -- Easy to do by accident, since the two limits are set independently and a zoom number does
  -- not read as larger or smaller at a glance.
  if outer_zoom and inner_zoom and outer_zoom > inner_zoom then
    return false, "empty-band"
  end

  local record, bucket = ensure_record(tag)

  record.outer_zoom = outer_zoom
  record.inner_zoom = inner_zoom

  -- Clearing both limits releases the tag, but only if nothing else is still being tracked for
  -- it -- a hidden label has to outlive the band.
  if not outer_zoom and not inner_zoom then
    unpark(record)
  end
  prune(bucket, tag.tag_number, record)

  return true
end

function M.forget(force, tag_number)
  local bucket = store()[force.index]
  if not bucket then return end
  local record = bucket[tag_number]
  if record then
    unpark(record)
    -- Hand the label back before dropping the record, or the text is gone for good: it exists
    -- nowhere else once the tag itself has been blanked.
    if record.hidden_text ~= nil and record.tag and record.tag.valid then
      suppress = true
      record.tag.text = record.hidden_text
      suppress = false
    end
    bucket[tag_number] = nil
  end
end

--- Every tag on a surface that the force can see, with its band, for the manager. Parked tags
--- are included even though they are not on the surface right now -- being hidden is exactly
--- when you are most likely to want to change the band.
function M.list_for(force, surface)
  local out = {}
  local seen = {}

  local bucket = store()[force.index] or {}
  for tag_number, record in pairs(bucket) do
    if record.tag and record.tag.valid
        and (record.home_surface_index == surface.index or record.tag.surface == surface) then
      seen[tag_number] = true
      local outer, inner = effective_range(record)
      out[#out + 1] = {
        tag = record.tag,
        outer_zoom = outer,
        inner_zoom = inner,
        layer_id = record.layer_id,
        parked = record.parked,
      }
    end
  end

  for _, tag in pairs(force.find_chart_tags(surface)) do
    if not seen[tag.tag_number] then
      out[#out + 1] = { tag = tag }
    end
  end

  return out
end

----------------------------------------------------------------------------------------------
-- Safety
----------------------------------------------------------------------------------------------

--- Bring every hidden tag home. Called when the mod's configuration changes, so an upgrade or a
--- disabled-and-re-enabled mod never leaves tags stranded on the parking surface.
function M.restore_all()
  for _, bucket in pairs(store()) do
    for tag_number, record in pairs(bucket) do
      if record.tag and record.tag.valid then
        unpark(record)
        -- Labels come back too. A hidden label lives only in this record, so an upgrade that
        -- lost it would take the tag's name with it.
        if record.hidden_text ~= nil then
          suppress = true
          record.tag.text = record.hidden_text
          suppress = false
          record.hidden_text = nil
        end
      else
        bucket[tag_number] = nil
      end
    end
  end

  -- Anything left on the parking surface has lost its record. It cannot be put back where it
  -- came from, but stranding it invisibly is worse than putting it somewhere real.
  local surface = game.surfaces[PARKING_SURFACE]
  if not surface then return end

  local home = game.surfaces[1]
  for _, force in pairs(game.forces) do
    for _, tag in pairs(force.find_chart_tags(surface)) do
      suppress = true
      tag.surface = home
      suppress = false
    end
  end
end

return M
