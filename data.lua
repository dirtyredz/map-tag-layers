-- The manager needs a way in. There is no tag-related GUI a mod can attach to, so a keybind is
-- it -- see CLAUDE.md. consuming = "none" so it does not interfere with anything the player has
-- bound to the same keys.

data:extend({
  {
    type = "custom-input",
    name = "map-tag-scale-open-manager",
    key_sequence = "CONTROL + SHIFT + M",
    consuming = "none",
  },
})

----------------------------------------------------------------------------------------------
-- TEMPORARY probe -- delete once the question below is answered.
----------------------------------------------------------------------------------------------
--
-- Question: does an icon prototype's own `scale` change how large a *chart tag* draws it?
--
-- IconData.scale is documented as "the scale of the icon on the GUI scale", and icons are
-- documented as being "resized and centered in GUI so that all its layers fit the target slot"
-- -- but alt-mode icons on machines are explicitly *not* resized. Which of those two a chart
-- tag behaves like is not documented anywhere, and the entire "duplicate icons that are just
-- bigger" idea stands or falls on it.
--
-- Three signals, identical artwork, scale 1 / 2 / 4. Place one tag with each and compare. If
-- they render at the same size, the tag normalises the icon and the idea is dead. If they get
-- visibly bigger, it works and is worth building properly.
--
-- These are deliberately visible in the signal picker so they can be selected. That is also why
-- they must not ship.

-- Same artwork and geometry in all three, so the only variable is `scale`. They differ only by
-- tint, which does not affect size, so they can be told apart both in the picker and on the map.

local function probe(suffix, scale, tint)
  return {
    type = "virtual-signal",
    name = "mts-probe-" .. suffix,
    icons = {
      {
        icon = "__base__/graphics/icons/iron-plate.png",
        icon_size = 64,
        scale = scale,
        tint = tint,
      },
    },
    subgroup = "virtual-signal-special",
    order = "zz-mts-" .. suffix,
  }
end

data:extend({
  probe("scale1", 1, { 1, 0.25, 0.25 }), -- red
  probe("scale2", 2, { 0.3, 1, 0.3 }),   -- green
  probe("scale4", 4, { 0.4, 0.6, 1 }),   -- blue
})
