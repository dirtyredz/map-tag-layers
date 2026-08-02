-- Runs during on_init when SELF_TEST is enabled in control.lua. Never shipped.
--
-- What it cannot cover: the GUI (`--create` never opens one) and the zoom logic itself, since
-- `--create` has no player and therefore no zoom to read. Everything up to that boundary --
-- storage, parking, and the safety net that brings stranded tags home -- is covered here.

local tags = require("tags")
local layers = require("layers")

local OUT = "map-tag-layers-selftest.txt"
local PARKING = "map-tag-layers-hidden"

local function run()
  local log_lines = {}
  local function note(fmt, ...)
    log_lines[#log_lines + 1] = string.format(fmt, ...)
  end

  local failures = 0
  local function check(label, condition)
    if condition then
      note("  PASS %s", label)
    else
      failures = failures + 1
      note("  FAIL %s", label)
    end
  end

  local surface = game.surfaces[1]
  local force = game.forces.player
  note("surface: %s", surface.name)

  -- add_chart_tag refuses positions that are not charted yet.
  force.chart(surface, { { -64, -64 }, { 64, 64 } })

  local function new_tag(x, y, text)
    return force.add_chart_tag(surface, {
      position = { x = x, y = y },
      icon = { type = "item", name = "iron-plate" },
      text = text,
    })
  end

  local function tag_count(s)
    return #force.find_chart_tags(s)
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("chart tag member probe:")
  ----------------------------------------------------------------------------------------------
  -- Ground truth on whether per-tag sizing is genuinely absent from the engine or merely
  -- undocumented. Reading an absent key raises, so a successful read is evidence a member
  -- exists; the known-good names are controls, without which the negatives prove nothing.

  local probe_tag = new_tag(0, 0, "probe")
  if not probe_tag then
    note("  FAIL could not create a tag to probe")
    failures = failures + 1
  else
    for _, field in ipairs({ "scale", "size", "icon_scale", "icon_size", "zoom",
                             "render_scale", "width", "radius" }) do
      local ok, value = pcall(function() return probe_tag[field] end)
      note("  candidate tag.%-12s exists=%-5s value=%s", field, tostring(ok), tostring(value))
    end
    for _, field in ipairs({ "icon", "text", "tag_number", "position", "surface" }) do
      local ok = pcall(function() return probe_tag[field] end)
      note("  control   tag.%-12s exists=%-5s", field, tostring(ok))
    end
    probe_tag.destroy()
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("surface parking:")
  ----------------------------------------------------------------------------------------------
  -- Hiding a tag must never destroy it: a tag that is gone cannot be brought back if the mod
  -- errors while it is hidden. Parking keeps the object alive throughout.

  local parking = game.surfaces[PARKING] or game.create_surface(PARKING, { width = 1, height = 1 })
  local before_home = tag_count(surface)
  local parked_tag = new_tag(16, 16, "parking test")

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
    end
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("bands:")
  ----------------------------------------------------------------------------------------------

  local banded = new_tag(32, 32, "banded")
  if not banded then
    note("  FAIL could not create the tag to band")
    failures = failures + 1
  else
    local outer, inner = tags.band_of(force, banded.tag_number)
    check("a fresh tag has no band", outer == nil and inner == nil)

    tags.set_band(banded, 0.1, 0.5)
    outer, inner = tags.band_of(force, banded.tag_number)
    check("band stored", outer == 0.1 and inner == 0.5)
    check("banding alone does not hide the tag", banded.surface == surface)

    -- Either limit on its own is a valid band.
    tags.set_band(banded, 0.2, nil)
    outer, inner = tags.band_of(force, banded.tag_number)
    check("outer-only band stored", outer == 0.2 and inner == nil)

    tags.set_band(banded, nil, 0.9)
    outer, inner = tags.band_of(force, banded.tag_number)
    check("inner-only band stored", outer == nil and inner == 0.9)

    -- Clearing both removes the record entirely rather than storing an empty one.
    tags.set_band(banded, nil, nil)
    check("clearing both limits removes the band", tags.get(force, banded.tag_number) == nil)

    -- A band whose outer limit sits above its inner limit is empty: the tag would be hidden at
    -- every zoom. Found in game by setting the two limits independently, which is easy to do by
    -- accident because zoom numbers do not read as larger or smaller at a glance.
    tags.set_band(banded, nil, nil)
    local ok, reason = tags.set_band(banded, 0.9, 0.2)
    check("an inverted band is refused", ok == false)
    check("refusal says why", reason == "empty-band")
    check("nothing is stored for a refused band", tags.get(force, banded.tag_number) == nil)

    -- The refusal must not clobber a band that was already valid.
    tags.set_band(banded, 0.1, 0.5)
    tags.set_band(banded, 0.9, 0.2)
    local kept_outer, kept_inner = tags.band_of(force, banded.tag_number)
    check("a refused band leaves the old one intact", kept_outer == 0.1 and kept_inner == 0.5)

    -- Equal limits are a hairline range, not an empty one, so they stay allowed.
    check("equal limits are allowed", tags.set_band(banded, 0.4, 0.4) == true)

    tags.set_band(banded, 0.1, 0.5)
    tags.forget(force, banded.tag_number)
    check("forget clears the band", tags.get(force, banded.tag_number) == nil)
    check("forget leaves the tag alone", banded.valid and banded.surface == surface)
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("layers:")
  ----------------------------------------------------------------------------------------------


  local seeded = layers.all()
  check("layers are seeded", #seeded == 3)

  local landmark = seeded[1]
  local layered = new_tag(96, 96, "layered")
  if not layered then
    note("  FAIL could not create the tag")
    failures = failures + 1
  else
    tags.set_layer(layered, landmark.id)
    check("tag is on the layer", tags.layer_of(force, layered.tag_number) == landmark.id)

    -- The point of layers: the range lives on the layer, so the tag reports the layer's.
    layers.set_range(landmark.id, 0.1, 0.5)
    local record = tags.get(force, layered.tag_number)
    local outer, inner = tags.effective_range(record)
    check("tag follows the layer's range", outer == 0.1 and inner == 0.5)

    -- Moving the layer moves every tag on it, without touching the tags.
    layers.set_range(landmark.id, 0.2, 0.6)
    outer, inner = tags.effective_range(record)
    check("moving the layer moves the tag", outer == 0.2 and inner == 0.6)

    check("an inverted layer range is refused", layers.set_range(landmark.id, 0.9, 0.1) == false)

    -- A layer beats the tag's own limits rather than being merged with them.
    tags.set_band(layered, 0.01, 0.02)
    outer, inner = tags.effective_range(record)
    check("layer wins over the tag's own limits", outer == 0.2 and inner == 0.6)

    -- Deleting a layer must not strand tags pointing at a range that is gone.
    layers.delete(landmark.id, function(deleted) tags.release_layer(force, deleted) end)
    check("layer is gone", layers.get(landmark.id) == nil)
    check("tag came off the deleted layer", tags.layer_of(force, layered.tag_number) == nil)

    record = tags.get(force, layered.tag_number)
    outer, inner = tags.effective_range(record)
    check("tag falls back to its own limits", outer == 0.01 and inner == 0.02)

    tags.forget(force, layered.tag_number)
    layered.destroy()
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("label hiding:")
  ----------------------------------------------------------------------------------------------
  -- The text exists nowhere but our record while the label is hidden, so every path that could
  -- drop the record has to hand it back first. Losing it would lose the tag's name outright.

  local labelled = new_tag(-32, -32, "smelter block")
  if not labelled then
    note("  FAIL could not create the tag")
    failures = failures + 1
  else
    check("label starts visible", tags.label_visible(force, labelled.tag_number))

    -- The ordinary case, and the one a record-only lookup gets wrong: an untracked tag has no
    -- record, and its name still has to come back or the lists fall back to coordinates for
    -- every tag anyone has ever named.
    check("an untracked tag reports its own text",
      tags.text_of(force, labelled) == "smelter block")
    check("untracked means no record", tags.get(force, labelled.tag_number) == nil)

    tags.set_label_visible(labelled, false)
    check("tag text is blanked", labelled.text == "")
    check("label reads as hidden", not tags.label_visible(force, labelled.tag_number))
    check("text is still readable through the mod",
      tags.text_of(force, labelled) == "smelter block")

    -- Renaming a tag whose label is hidden must keep the new name, not revert it.
    labelled.text = "renamed block"
    tags.on_tag_modified(labelled)
    check("a rename while hidden is kept",
      tags.text_of(force, labelled) == "renamed block")
    check("and is re-hidden", labelled.text == "")

    tags.set_label_visible(labelled, true)
    check("text comes back", labelled.text == "renamed block")
    check("record is dropped once nothing is tracked",
      tags.get(force, labelled.tag_number) == nil)

    -- A hidden label has to outlive its band rather than being cleared with it.
    tags.set_label_visible(labelled, false)
    tags.set_band(labelled, 0.1, 0.5)
    tags.set_band(labelled, nil, nil)
    check("clearing the band keeps the hidden label",
      tags.get(force, labelled.tag_number) ~= nil and labelled.text == "")

    tags.forget(force, labelled.tag_number)
    check("forget hands the text back", labelled.text == "renamed block")

    -- And an upgrade must not swallow it either.
    tags.set_label_visible(labelled, false)
    tags.restore_all()
    check("restore_all hands the text back", labelled.text == "renamed block")

    labelled.destroy()
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("home surface tracking:")
  ----------------------------------------------------------------------------------------------
  -- "Go to" must send the player to where the tag lives, not to where it is hiding. A parked tag
  -- sits on a 1x1 parking surface, so reading tag.surface would drop them onto an empty world.

  local travelled = new_tag(64, 64, "home surface")
  if not travelled then
    note("  FAIL could not create the tag")
    failures = failures + 1
  else
    tags.set_band(travelled, 0.1, 0.5)
    check("home surface is the real one while visible",
      tags.home_surface_of(force, travelled.tag_number) == surface)

    -- Park it the way evaluate() would, then confirm the home surface still reads correctly.
    travelled.surface = parking
    local record = tags.get(force, travelled.tag_number)
    record.parked = true
    check("home surface survives parking",
      tags.home_surface_of(force, travelled.tag_number) == surface)
    check("the tag really is elsewhere", travelled.surface == parking)

    tags.forget(force, travelled.tag_number)
    check("forget brings a parked tag home", travelled.valid and travelled.surface == surface)
    travelled.destroy()
  end

  ----------------------------------------------------------------------------------------------
  note("")
  note("stranded tag recovery:")
  ----------------------------------------------------------------------------------------------
  -- A tag parked by a version of the mod that no longer has a record for it would otherwise sit
  -- invisible on the parking surface forever. restore_all is the safety net.

  local stray = new_tag(48, 48, "stray")
  if not stray then
    note("  FAIL could not create the stray tag")
    failures = failures + 1
  else
    stray.surface = parking
    check("stray tag is on the parking surface", stray.surface == parking)

    tags.restore_all()
    check("restore_all brings it home", stray.valid and stray.surface == surface)
    check("parking surface is empty afterwards", tag_count(parking) == 0)
  end

  note("")
  note("failures: %d", failures)

  helpers.write_file(OUT, table.concat(log_lines, "\n") .. "\n")
end

-- Returned as a module rather than registering on_init here: control.lua owns on_init now that
-- the mod has runtime state to set up, and two handlers for one event would clobber each other.
return { run = run }
