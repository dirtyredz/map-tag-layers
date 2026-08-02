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
  -- 4.0, from two owner measurements once the settings-persistence trap is accounted for.
  --
  -- They reported "4.00x matches an untouched tag" while this was still a startup setting. The
  -- default had been raised 1.0 -> 2.0 by then, but a persisted mod-settings.dat means an
  -- existing save keeps the *old* default -- so their base was still 1.0, and 4.00x meant a
  -- draw_text scale of 4, not 8. Setting the default to 8 then made 1.50x land at 12, which
  -- they reported as far too big; three times vanilla is exactly what that would look like.
  --
  -- Both observations agree on vanilla sitting near scale 4, but 4 still drew too strong in
  -- game, so this is stepped down again. Do not keep halving it blind: it is a runtime setting
  -- precisely so it can be dragged against a live map until 1.25x sits just above an untouched
  -- tag, and that observed number belongs here.
  --
  -- Runtime rather than startup so it can be dialled in against a live map, without a restart
  -- between every attempt.
  {
    type = "double-setting",
    name = "map-tag-scale-base",
    setting_type = "runtime-global",
    default_value = 2.0,
    minimum_value = 0.05,
    maximum_value = 20.0,
    order = "b-a",
  },

  -- Defaults off, and it is not the obvious choice.
  --
  -- Blanking the vanilla icon looks like it should hide the original so only our larger copy
  -- shows. It does not: a tag with no icon renders as a generic yellow drop pin, so you get a
  -- pin *and* our icon, which is worse than the overlap it was meant to avoid. Confirmed in
  -- game. Left in as a setting because the pin is at least a reliable click target.
  {
    type = "bool-setting",
    name = "map-tag-scale-hide-original",
    setting_type = "runtime-global",
    default_value = false,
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
