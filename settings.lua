-- The two size multipliers are startup-only: they end up in utility-constants, which is
-- prototype data and cannot change at runtime.
--
-- They are multipliers rather than absolute values because the vanilla numbers (18 and 8) are
-- undocumented -- see CLAUDE.md. A multiplier of 1.0 reproduces vanilla exactly whatever those
-- numbers turn out to mean, so the mod cannot make things worse by misreading them.
--
-- They are also separate rather than one slider, because which of the two governs on-screen
-- size is exactly the thing that is not documented. Moving one at a time is how you find out.

data:extend({
  {
    type = "double-setting",
    name = "map-tag-layers-size",
    setting_type = "startup",
    default_value = 1.0,
    minimum_value = 0.25,
    maximum_value = 8.0,
    order = "a-a",
  },
  {
    type = "double-setting",
    name = "map-tag-layers-max",
    setting_type = "startup",
    default_value = 1.0,
    minimum_value = 0.25,
    maximum_value = 8.0,
    order = "a-b",
  },

  {
    type = "bool-setting",
    name = "map-tag-layers-panel-after-create",
    setting_type = "runtime-per-user",
    default_value = true,
    order = "b-a",
  },
})
