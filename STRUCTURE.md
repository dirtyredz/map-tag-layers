# STRUCTURE — map-tag-layers

## Overview

A Factorio 2.1 mod that makes custom map tags readable on a large map. Two features that share
almost nothing in implementation:

- **Global sizing** — two startup multipliers applied to `utility-constants`' `custom_tag_scale`
  and `custom_tag_max_scale`. Pure data stage, no runtime code. Vanilla still draws the tag, so
  it stays clickable.
- **Per-tag zoom bands + named layers** — a tag can carry an outer and/or inner zoom limit, or
  inherit one from a shared named layer. Outside its band a tag is *parked* on a hidden surface
  (never destroyed) and moved back when it should show again. Zoom is polled on `on_nth_tick`
  because the engine has no zoom-changed event.

The vanilla tag dialog cannot be extended (no relative-GUI anchor, no open event, no `opened`
type) — so all band editing lives in the mod's own panel, opened off the chart-tag events, plus
a manager list reachable from a shortcut. `CLAUDE.md` records the verification behind that.

## Layout

```
map-tag-layers/
├── info.json                # mod manifest — Factorio requires it at the mod root
├── control.lua              # runtime entry point: event wiring, zoom poll
├── data.lua                 # prototype stage: keybind + shortcut
├── data-final-fixes.lua     # prototype stage, last pass: applies the size multipliers
├── settings.lua             # startup setting definitions
├── tags.lua                 # module: per-tag band state, parking/restoring
├── layers.lua               # module: named shared zoom ranges
├── gui.lua                  # module: the tag panel and the manager window
├── dev-selftest.lua         # module: in-game self-test, required only when SELF_TEST is on
├── build.ps1                # packages dist/<name>_<version>.zip for the mod portal
├── make-thumbnail.ps1       # regenerates thumbnail.png (repo-only, not shipped)
└── locale/en/*.cfg          # translation strings
```

**Enforced homes:**

- `control.lua` — runtime entry point; Factorio loads it from the mod root
- `data.lua` — prototype stage entry point; must sit at the mod root
- `data-final-fixes.lua` — final prototype pass; must sit at the mod root
- `settings.lua` — startup settings stage; must sit at the mod root
- `tags.lua` — module `require`d by control/gui/self-test: per-tag zoom bands, parking and restore
- `layers.lua` — module `require`d by control/tags/gui: named shared zoom ranges
- `gui.lua` — module `require`d by control: tag panel and manager window
- `dev-selftest.lua` — module `require`d by control at load time when `SELF_TEST` is on
- `build.ps1` — portal packaging script; run from the repo root
- `make-thumbnail.ps1` — thumbnail generator; run from the repo root
- `locale/` — translation `.cfg` files

**Why the root is flat, and why it stays that way.** A Factorio mod folder *is* the mod: the game
loads `info.json`, `control.lua`, `data.lua`, `data-final-fixes.lua` and `settings.lua` from the
mod root, and nowhere else. That is a platform requirement, not a style choice. The remaining
`.lua` files are the mod's own modules, reached by `require("tags")` etc. with paths resolved
relative to the mod root, so moving them into a subdirectory means rewriting every `require`
across every file. Flat-at-the-root is also the universal convention for published mods, which is
what anyone reading this repo — or unzipping the built package — will expect.

The deciding point is verification. There is no standalone Lua on this machine and no test
harness outside the game: `dev-selftest.lua` only runs inside a real Factorio `--create`, and the
GUI and zoom paths are not covered even then. A `require`-path refactor could therefore only be
confirmed by launching the game and clicking through by hand — unverifiable risk, on nine files,
for no structural gain. **Do not "fix" the flat root.**

## Structural debt

- **`gui.lua` is ~886 lines** — past the ~800-line God-class tripwire. It carries two distinct
  surfaces (the per-tag panel opened after a chart-tag event, and the manager list/layer editor)
  plus their shared event dispatch (`on_click`, `on_selection`, `on_text_changed`, `on_checked`,
  `on_confirmed`, `on_closed`). The natural seam is panel-vs-manager, with the dispatchers routing
  by element name. Deferred for the same reason as above: no way to verify a GUI split without a
  human in game, and the GUI is precisely what `dev-selftest.lua` cannot cover.
- `tags.lua` (~450 lines) mixes band storage, layer resolution, label hiding and the parking
  round trip. Coherent today ("the state of a banded tag"), but it is the next file to watch.
- `control.lua` is thin (~136 lines) and stays that way — event wiring only.
