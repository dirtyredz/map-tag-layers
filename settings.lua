-- Both settings are startup-only: they end up in utility-constants, which is prototype data
-- and cannot change at runtime.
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
    order = "a",
  },
  {
    type = "double-setting",
    name = "map-tag-scale-max",
    setting_type = "startup",
    default_value = 1.0,
    minimum_value = 0.25,
    maximum_value = 8.0,
    order = "b",
  },
})
