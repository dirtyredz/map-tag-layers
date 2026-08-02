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
