# map-tag-layers — notes for whoever works on this next

A Factorio mod that makes custom map tags readable on a large map. Not yet published.
General environment, testing and publishing practice is in the parent folder's
[`../CLAUDE.md`](../CLAUDE.md) — read that first.

Keep the split below between **verified** and **inferred**. The research behind this mod was
done against the installed game's own data files and the 2.1 API docs; the parts that are still
guesses are marked, and the self-test exists to settle them.

## Self-test

`dev-selftest.lua` runs from `on_init` when `SELF_TEST` is enabled in `control.lua`, working
against real chart tags it creates itself. **All checks passing** (the count lives in `dev-selftest.lua`, do not pin it here). Covers the member probe,
the parking round trip, band storage and refusal, layers, label hiding, home-surface tracking,
and recovery of a tag stranded with no record. Add a case whenever a new API call is introduced.

Two things it cannot cover: the GUI (`--create` never opens one) and the zoom logic itself,
since `--create` has no player and so no zoom to read. Everything the owner has caught in game
has been in one of those two blind spots — treat them as needing a human, not as covered.

`require` is only legal during the loading stage — calling it from inside an event handler is a
hard error, which is why `control.lua` requires `dev-selftest` at the top rather than inside
`on_init`. Cost a round.

## What ships today

1. **Global sizing.** Two startup settings multiplying `custom_tag_scale` and
   `custom_tag_max_scale` in `utility-constants`, applied in `data-final-fixes.lua`. Pure data
   stage. Confirmed working in game, and tags stay clickable because vanilla draws them.
2. **Per-tag zoom bands.** An outer and/or inner zoom limit per tag; outside the band the tag is
   parked on another surface and so invisible, inside it is an ordinary tag.
3. **Named layers** (`layers.lua`). A layer is a shared zoom range with a name. A tag on a layer
   follows it, so moving the range moves every tag on it — two hundred tags do not mean two
   hundred pairs of numbers. **A layer beats the tag's own limits**, which are kept underneath so
   coming off a layer restores them rather than clearing them.
4. **Label hiding.** Keeps the name for the mod's lists and for search, but stops it being drawn.
   `tag.text` is both, so this means blanking the text and holding it in the record — which makes
   every path that drops a record a way to lose a name. They all hand it back first.

`build.ps1` refuses to package while `SELF_TEST` or `DEBUG_DUMP` is on.

## Settled decisions (evidence in `docs/GOTCHAS.md`; do not re-research)

- **Per-tag size on a clickable marker is impossible.** `LuaCustomChartTag` has no size member, renderings cannot be clicked, display panels do not help, and clustering fails geometrically. Only the global `custom_tag_scale` / `custom_tag_max_scale` constants move size and clickability together. A per-tag drawn-icon sizing implementation was built and deliberately removed (decoration over a normal hitbox); the per-icon-prototype-scale idea was probed and not built (hitbox does not grow, a prototype twin per icon, mod becomes unsafe to remove). Per-tag emphasis means visibility, not size.
- **Tag size cannot change at runtime.** `prototypes.utility_constants` is read-only at runtime; it is a startup setting by design.
- **The vanilla tag popup cannot be extended** (no GUI anchor, no open event, no selection state). Only `on_chart_tag_added/modified/removed` exist, firing after the dialog closes.
- **Hide by moving to a parking surface, never destroy-and-recreate** (a destroyed tag is unrecoverable if the mod errors or is removed). Parking fires `on_chart_tag_modified`, so the suppression flag is load-bearing. Tags belong to a force, so hiding is force-wide; zoom is polled every 30 ticks.
- **Draw any resized tag with `draw_text` + rich text, never `draw_sprite`**; `tag.icon = nil` shows a generic pin, so `hide-original` defaults off.
- Unverified: the visible effect of `custom_tag_scale` vs `custom_tag_max_scale` (needs a real-save screenshot), and whether reading `player.zoom` is multiplayer-safe (moot today).

## Install in the owner's game: a zip, not a junction

The owner runs the **built zip** (`build.ps1` -> `dist\map-tag-layers_<version>.zip`, copied into `%APPDATA%\Factorio\mods\`) by explicit choice (2026-09-09); they do not want a junction. After any Lua change: rebuild, copy the zip over the old one with the game closed, then they restart. Telling them to "restart Factorio" after an edit does nothing on its own. The mod has never been published to the portal: if asked to remove the link "because the portal copy is installed", check `mods\` for a `map-tag-layers_*.zip` first. History, the rename from `map-tag-scale`, and what survives a reinstall (`mod-settings.dat` yes, `storage` no) are in `docs/GOTCHAS.md`. The GitHub repo exists (`origin` = `github.com/dirtyredz/map-tag-layers`); portal copy is in `portal-description.md`, `thumbnail.png` comes from `make-thumbnail.ps1`.
