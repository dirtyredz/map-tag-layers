-- Applied in data-final-fixes so that any other mod touching utility-constants has already
-- had its say, and the multiplier lands on whatever value survived rather than on vanilla's.

local chart = data.raw["utility-constants"]["default"].chart

local size_mult = settings.startup["map-tag-layers-size"].value
local max_mult = settings.startup["map-tag-layers-max"].value

-- Read the current values rather than hardcoding 18 and 8: another mod may have changed them,
-- and the vanilla defaults are not guaranteed stable across Factorio versions.
local before_size = chart.custom_tag_scale
local before_max = chart.custom_tag_max_scale

chart.custom_tag_scale = before_size * size_mult
chart.custom_tag_max_scale = before_max * max_mult

-- Which of these two actually governs on-screen size is not yet established -- the point of
-- keeping them separate is that they can be moved one at a time to find out. Logged so the
-- answer is visible in factorio-current.log without needing a console command.
log(string.format(
  "[map-tag-layers] custom_tag_scale %s -> %s, custom_tag_max_scale %s -> %s",
  tostring(before_size), tostring(chart.custom_tag_scale),
  tostring(before_max), tostring(chart.custom_tag_max_scale)))
