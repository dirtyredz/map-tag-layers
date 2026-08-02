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

-- Three probe virtual signals lived here briefly, to answer whether an icon prototype's own
-- scale changes how large a chart tag draws it. It does -- see CLAUDE.md. They are gone because
-- the answer did not change the design: the click target stays the size the global constants
-- give it, so bigger icons would have meant a big picture with a normal-sized hitbox.
