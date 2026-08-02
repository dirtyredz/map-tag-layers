# Map Tag Scale

**Your map tags were sized for a starter base.**

Custom chart tags are drawn at one fixed size. That's fine while your factory fits on a screen,
and useless once it doesn't — zoom out far enough to see the whole base and your tags are specks
lost in the noise, which is exactly when you needed them to label anything.

This mod lets you make them bigger. All of them at once, or one at a time.

## Sizing one tag

Place or edit a tag as normal. When you hit Confirm, a small panel appears with a size slider
for that tag — drag it and the tag resizes on the map immediately.

Already-placed tags are reachable from a list: press **Ctrl+Shift+M** for every tag on the
surface with a size control each.

Setting a tag back to **1.00x** hands it completely back to the game.

> **Why a separate panel and not the tag window itself?** Because the engine doesn't allow it.
> Factorio exposes no way for a mod to attach to the tag dialog, detect that it opened, or read
> which tag it's editing. The panel that opens on Confirm is as close as a mod can get.

## Sizing all tags at once

This is the option to reach for if you want tags that are **bigger and still easy to click**,
because the game itself draws them — see the note under Details.

> These are startup settings, so they can only be changed **from the main menu**, not from
> inside a save: Settings → Mod settings → Startup. Factorio has to reload to apply them.

- **Map tag size** — how large every tag is drawn, relative to vanilla. `1.0` is unchanged.
- **Map tag size limit** — raises the ceiling that caps how large a tag may get. If turning the
  size up seems to stop having an effect, this is what's holding it back.

They're separate on purpose: the two numbers behind them interact in a way the game doesn't
document, so moving one at a time is the reliable way to get what you want.

The remaining setting, **Per-tag size calibration**, is a runtime one and lives in-game under
Esc → Settings → Mod settings → Map. It sets how large a resized tag is at 1.00x, and takes
effect immediately so you can drag it until 1.00x matches an untouched tag.

## Details

- **Tags you haven't resized are untouched.** The mod stores nothing for them and draws nothing.
  Installing it changes nothing until you actually set a size.
- **A resized tag is decoration, and only the original is clickable.** The mod draws the larger
  icon, and drawn overlays can't receive clicks — so the thing you click is still the tag
  underneath, at its normal size. If you want tags that are both bigger *and* easier to click,
  use the global size settings above: the game draws those itself, so the click target grows
  with them.
- The tag itself stays alive underneath — map search, clicking to edit, and its position all
  keep working.
- Removing the mod restores nothing automatically, so set any resized tags back to 1.00x first
  if you want their original icons back.
- Factorio 2.1. No dependencies.

## Development

This repo is the mod folder — `info.json` is at the root, so Factorio loads it directly through
a junction (no admin rights needed):

```bash
cmd /c mklink /J "%APPDATA%\Factorio\mods\map-tag-scale" "C:\path\to\map-tag-scale"
```

`.\build.ps1` packages `dist\map-tag-scale_{version}.zip` for the mod portal, and refuses to
build while `SELF_TEST` or `DEBUG_DUMP` is enabled in `control.lua`.

Working notes — what's verified against the game versus still assumed — are in
[CLAUDE.md](CLAUDE.md).
