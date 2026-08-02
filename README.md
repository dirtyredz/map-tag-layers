# Map Tag Scale

**Your map tags were sized for a starter base.**

Custom chart tags are drawn at a fixed size. That size is fine when your factory fits on one
screen, and useless once it doesn't — zoom out far enough to see the whole base and your tags
are specks lost in the noise, which is exactly the moment you needed them to label anything.

This mod lets you set how large they're drawn.

## Settings

Both are startup settings, under Settings → Mod settings → Startup.

- **Map tag size** — how large tags are drawn, relative to vanilla. `1.0` is unchanged.
- **Map tag size limit** — raises the ceiling that caps how large a tag may get. If turning the
  size up seems to stop having an effect, this is what's holding it back.

They're separate on purpose. The two numbers behind them interact in a way the game doesn't
document, so moving one at a time is the reliable way to get what you want.

## Details

- **Affects every tag.** The game stores tag size as a global constant, not per tag, so there
  is no way to scale one tag and not another.
- Startup settings, so changing them needs a restart.
- Doesn't touch your save. Tags themselves are untouched — only how large they're drawn.
- Safe to remove at any time.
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
