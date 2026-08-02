# map-tag-scale — notes for whoever works on this next

A Factorio mod that makes custom map tags readable on a large map. Not yet published.
General environment, testing and publishing practice is in the parent folder's
[`../CLAUDE.md`](../CLAUDE.md) — read that first.

Keep the split below between **verified** and **inferred**. The research behind this mod was
done against the installed game's own data files and the 2.1 API docs; the parts that are still
guesses are marked, and the self-test exists to settle them.

## Self-test

`dev-selftest.lua` runs from `on_init` when `SELF_TEST` is enabled in `control.lua`, and covers
the per-tag lifecycle against a real chart tag it creates itself: icon remembered, icon blanked,
sprite drawn, icon surviving a second resize, and everything handed back at 1.0x. **12 checks,
all passing.** Add a case whenever a new API call is introduced.

Two things it cannot cover: the GUI (`--create` never opens one) and what any of this actually
looks like on a map.

`require` is only legal during the loading stage — calling it from inside an event handler is a
hard error, which is why `control.lua` requires `dev-selftest` at the top rather than inside
`on_init`. Cost a round.

## What ships today

Two startup settings multiplying `custom_tag_scale` and `custom_tag_max_scale` in
`utility-constants`, applied in `data-final-fixes.lua`. That is the whole runtime behaviour —
tag size is prototype data, so there is nothing to do at runtime and `control.lua` is empty in
a release.

## Verified

- **`LuaCustomChartTag` has no scale, size or zoom member.** It exposes only `icon`, `text`,
  `position`, `tag_number`, `last_user`, `force`, `surface`, `valid` and `destroy()`. Per-tag
  sizing of a vanilla tag is therefore **impossible** — this is not a gap in the search.
- The only vanilla lever is global and data-stage, in
  `data\core\prototypes\utility-constants.lua` (read directly from the 2.1.12 install):
  `custom_tag_scale = 18`, `custom_tag_max_scale = 8`.
- **`data.raw["utility-constants"]["default"].chart` is readable and writable from
  `data-final-fixes`, and the write sticks.** Confirmed by smoke test: with the size multiplier
  at 2.0 the log reported `custom_tag_scale 18 -> 36` while `custom_tag_max_scale` stayed at 8,
  so the two are independently controllable. Both are still 18 and 8 with Space Age loaded, so
  no other base mod moves them.
- **`recipe_icon_scale = 2.5` is a different constant**, added in 2.0.67 for recipe icons drawn
  on machines. Bilka's quote about icons being "scaled by 2.5 and by the machine's radius"
  refers to that, not to tags. Web searches conflate the two — they are unrelated.
- `ScriptRenderMode` is `"game" | "chart" | "build-cursor"`, and **`"chart"` draws on the map**.
  This is what makes any per-tag or zoom-reactive design possible at all.
- Render objects take `players` and `forces` filters, and `x_scale` / `y_scale` / `scale` /
  `visible` / `target` / `sprite` stay read-write after creation. `draw_text` additionally has
  `scale_with_zoom`.
- `LuaPlayer.zoom` is read/write in 2.1 (reads clamp to `zoom_limits`). It was write-only in
  early 2.0, which is what older forum threads describe.
- `defines.render_mode` is `game` / `chart` / `chart_zoomed_in` — a coarse zoom bucket that
  costs nothing to read.
- **Draw resized tags with `draw_text` + rich text, never `draw_sprite`.** This was got wrong
  once and the owner caught it in game: a resized tag was tiny at 1x and *no larger* at 8x.
  - `draw_sprite` has **no zoom parameter of any kind** (checked against its complete parameter
    list). A chart-mode sprite is sized in world units, so it shrinks as you zoom out — backwards
    for a map tag, and unfixable by turning the scale up, which only makes it correct at one
    zoom level.
  - `draw_text` has `scale_with_zoom`, documented as: true means "always being the same size on
    screen". That is how vanilla draws a tag.
  - `use_rich_text` ("If rich text rendering is enabled. Defaults to false.") is how an icon
    gets into a text rendering, as `[item=name]`, `[virtual-signal=name]` and so on.
  - The alternative was counter-scaling a sprite by `1/zoom` every tick per player. That costs a
    per-tick poll and depends on `player.zoom` being multiplayer-safe. The text route needs
    neither, which is why it is the design.
  - `asteroid-chunk` has no rich text form, so such tags are left alone rather than blanked and
    drawn as nothing.
- **Chart mode ignores `render_layer` above 190** (boskid: layers 213–216 also work, the rest do
  not, and chart rendering "wasn't adjusted to support all render layers"). `draw_text` has no
  `render_layer` parameter, so this does not bite the current design — but it would if anything
  goes back to sprites.
- **No prior art.** Portal searches for `map tag`, `tag size` and `zoom` turn up tag *creation*
  and organisation mods (Schall Map Tag, Quick Map Tag, Map Tag Generator, Map Tags) and camera
  mods (Extra Zoom, Infinizoom, Zooom, Perfect Zoom). Schall Map Tag's page confirms it only
  aligns tags to chunks. Nothing sizes them.
- Both feature requests asking Wube for this
  ([t=122249](https://forums.factorio.com/viewtopic.php?t=122249),
  [t=133010](https://forums.factorio.com/viewtopic.php?t=133010)) have **zero developer
  replies**, so the mod is not about to be made redundant.

## The vanilla tag popup cannot be extended — verified, stop re-checking

The obvious design is a size control inside the dialog you get when clicking a tag ("Tag
properties") or placing one ("New tag"). **The engine does not permit it, in any direction.**
Both dialogs are vanilla — `core/locale/en/core.cfg` has a `[gui-tag-edit]` section with
`title-create`, `title-edit`, `snapping`, `delete` and `last-user`, matching them exactly, so
the Snapping row is not a mod injecting into the window.

Four independent checks, all negative:

1. **No GUI anchor.** `defines.relative_gui_type` dumped from the running 2.1.12 game has 79
   entries and not one contains `tag`, `chart` or `map`. Anchoring is therefore impossible.
2. **No open event.** `defines.gui_type` has 21 entries, likewise none tag-related, so
   `on_gui_opened` never fires for the tag dialog.
3. **No polling fallback.** `LuaCustomChartTag` is absent from the `opened` type union on both
   `LuaPlayer` and `LuaControl`, so `player.opened` will never report a tag.
4. **No selection state.** `LuaCustomChartTag` exposes no `selected`. The engine clearly tracks
   it — `custom_tag_selected_overlay_tint` exists in utility-constants — but does not expose it.

This is why the trains-via-interrupt trick does not transfer: `train_stop_gui` *is* in
`relative_gui_type` because a train stop is an entity with an ordinary entity GUI. A map tag is
not an entity, and nothing about its dialog is visible to a mod.

**The only hooks that exist** are `on_chart_tag_added`, `on_chart_tag_modified` and
`on_chart_tag_removed`, all carrying `tag` and `player_index`, all firing on Confirm — that is,
after the dialog has closed. Any per-tag UI has to be built on those, which means it can follow
the vanilla dialog but never live inside it.

## Inferred — do not trust without checking

- **What `18` and `8` actually mean is undocumented.** The prototype docs claim both default to
  `1.0`; the base game sets 18 and 8. Community discussion suggests `custom_tag_max_scale` is
  the clamp that really limits on-screen size, i.e. raising `custom_tag_scale` alone may do
  nothing until the ceiling moves too. That is why the two settings are separate multipliers —
  move one at a time and watch.

  The plumbing is proven; **what is not proven is the visible result.** The smoke test can only
  show the numbers changing, never what the map looks like. Settling this needs a real save: set
  size to 2.0 with max at 1.0 and screenshot the map, then raise max and screenshot again. If
  the first screenshot is unchanged from vanilla, the ceiling is the real governor and the two
  settings should probably be collapsed into one that moves both.
- Whether reading `player.zoom` is multiplayer-safe. Wube's StrangePan said zoom was "completely
  rewritten and moved to game state", and being game state is what would make it deterministic
  across clients — but that has not been tested here, and branching game state on a per-client
  value is the classic desync. Older posts claiming it is unsafe predate the move.

  **Moot for the current design**, which never reads zoom. Only relevant if something later
  wants genuinely zoom-dependent behaviour, such as tags appearing past a threshold.

## The design fork, if this goes past global sizing

Per-tag scale and zoom-gated visibility both require abandoning the vanilla tag's own rendering
and drawing chart-mode render objects instead. The cost is real: a rendering is decoration only,
so you lose click-to-open, pinning, and the map-search integration that indexes tags (added in
2.0). A hybrid that keeps the real tag and draws a scaled sprite beside it gets both, at the
price of a doubled icon that cannot be suppressed.

Decide that deliberately. Global sizing has none of these costs, which is why it shipped first.

## Before publishing

- No `thumbnail.png` yet — the portal requires one, and `build.ps1` currently warns and skips.
- Not yet junctioned into `%APPDATA%\Factorio\mods\` on a clean machine; see `../CLAUDE.md`.
