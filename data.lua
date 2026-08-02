-- The manager needs a way in. There is no tag-related GUI a mod can attach to, so a keybind is
-- it -- see CLAUDE.md. consuming = "none" so it does not interfere with anything the player has
-- bound to the same keys.

data:extend({
  {
    type = "custom-input",
    name = "map-tag-layers-open-manager",
    key_sequence = "CONTROL + SHIFT + M",
    consuming = "none",
  },
})

-- A keybind alone is not discoverable, and the panel can only open by itself when a tag is
-- actually created or changed -- on_chart_tag_modified does not fire if you open a tag and
-- close it without editing anything. So for an existing tag the list is the only way in, and it
-- needs a button as well as a shortcut key.
data:extend({
  {
    type = "shortcut",
    name = "map-tag-layers-manager",
    action = "lua",
    toggleable = true,
    associated_control_input = "map-tag-layers-open-manager",
    order = "m[map-tag-layers]",
    -- ShortcutPrototype takes a plain filename here, not a Sprite table. Passing a table fails
    -- with "Value must be a string in property tree at ROOT.shortcut...icon".
    icon = "__base__/graphics/icons/radar.png",
    icon_size = 64,
    small_icon = "__base__/graphics/icons/radar.png",
    small_icon_size = 64,
  },
})

-- Three probe virtual signals lived here briefly, to answer whether an icon prototype's own
-- scale changes how large a chart tag draws it. It does -- see CLAUDE.md. They are gone because
-- the answer did not change the design: the click target stays the size the global constants
-- give it, so bigger icons would have meant a big picture with a normal-sized hitbox.
