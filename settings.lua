-- The two multipliers are startup-only: they end up in utility-constants, which is prototype
-- data and cannot change at runtime.
--
-- They are multipliers rather than absolute values because the vanilla numbers (18 and 8) are
-- undocumented -- see CLAUDE.md. A multiplier of 1.0 reproduces vanilla exactly whatever those
-- numbers turn out to mean, so the mod cannot make things worse by misreading them.

data:extend({
  {
    type = "double-setting",
    name = "map-tag-scale-size",
    setting_type = "startup",
    default_value = 1.0,
    minimum_value = 0.25,
    maximum_value = 8.0,
    order = "a-a",
  },
  {
    type = "double-setting",
    name = "map-tag-scale-max",
    setting_type = "startup",
    default_value = 1.0,
    minimum_value = 0.25,
    maximum_value = 8.0,
    order = "a-b",
  },

  -- Calibration for per-tag sizing: how large our own icon is drawn when a tag is set to 1.0x.
  -- It should match a vanilla tag's apparent size, but the constant that governs that is
  -- undocumented, so it is exposed rather than guessed at in code. Adjust once, in game, until
  -- a resized tag at 1.0x matches an untouched one.
  --
  -- The default is a starting point, not a measurement: this is a draw_text scale, so it is in
  -- font-size units and nothing about vanilla's 18 tells us what matches.
  {
    type = "double-setting",
    name = "map-tag-scale-base",
    setting_type = "startup",
    default_value = 2.0,
    minimum_value = 0.05,
    maximum_value = 20.0,
    order = "b-a",
  },

  -- Blanking the vanilla icon is what stops a resized tag from showing two icons at once. If
  -- an icon-less tag turns out to be awkward to click, turn this off and accept the overlap.
  {
    type = "bool-setting",
    name = "map-tag-scale-hide-original",
    setting_type = "runtime-global",
    default_value = true,
    order = "c-a",
  },

  {
    type = "bool-setting",
    name = "map-tag-scale-panel-after-create",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "d-a",
  },
})
