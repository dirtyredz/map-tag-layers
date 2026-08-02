# Map Tag Layers

**Your map tags were sized for a starter base.**

Custom chart tags are drawn at one fixed size, and every one of them is always on screen. That's
fine while your factory fits on a monitor. Once it doesn't, your tags are specks — and zooming
in to read them buries you in labels for places you aren't looking at.

This mod does two things: makes tags bigger, and lets individual tags come and go with zoom.

## Bigger tags

> Startup settings, so they can only be changed **from the main menu**, not inside a save:
> Settings → Mod settings → Startup. Factorio has to reload to apply them.

- **Map tag size** — how large every tag is drawn, relative to vanilla. `1.0` is unchanged.
- **Map tag size limit** — the ceiling on how large a tag may get. If raising the size seems to
  stop having an effect, raise this too. If tags look *too* big when you zoom in, lower it.

They're separate on purpose: the two numbers behind them interact in a way the game doesn't
document, so moving one at a time is the reliable way to get what you want.

Because the game itself draws these, tags stay exactly as clickable as they always were.

## Tags that appear and disappear with zoom

Give a tag an **outer limit** and it vanishes once you zoom further out than that. Give it an
**inner limit** and it vanishes once you zoom further in. Set one, both, or neither.

Place or edit a tag as normal, and a panel appears when you hit Confirm. You don't type zoom
numbers — you zoom the map to where the tag should disappear and press **Use current**. A line
at the top says whether the tag is shown or hidden at your current view, and it updates as you
move the map, so you can see what a limit does rather than working it out from numbers.

**For a tag you made earlier**, click the **Map tag visibility** button in the shortcut bar, or
press **Ctrl+Shift+M**. That lists every tag on the surface with its layer, its limits and
whether it's hidden right now, and each row has Go to and Edit.

## Layers

Setting two limits per tag doesn't scale — two hundred tags shouldn't mean two hundred pairs of
numbers kept in agreement by hand. A **layer** is that pair, named once and shared.

The mod starts with three: **Landmark**, **District** and **Detail**. Set a layer's range the
same way you'd set a tag's — zoom to where its tags should disappear and press *Set outer* or
*Set inner* — then put tags on it. Move the layer's range later and every tag on it follows.

- **Apply to all like this** puts every tag sharing an icon onto the same layer in one go.
- **New tags start on** picks a layer for tags you place from then on.
- Rename, add and delete layers in the same window. Deleting one just takes its tags off it.
- A tag on a layer follows the layer. Set it back to **No layer** and any limits of its own come
  back.

> The panel can only open by itself when a tag is actually created or changed — the game gives
> mods no way to know you opened one and closed it unchanged. That's what the list is for.

A hidden tag is never deleted. It's moved somewhere out of the way and moved back, so it keeps
its icon, its text and its identity the whole time — and when it's visible it's an ordinary tag
you can click, search for and edit.

## Details

- **Single player.** Map tags belong to a *force*, not a player, so hiding one hides it for
  everyone on your force at once. Solo that's invisible; in multiplayer another player's zoom
  will fight yours.
- Tags with no limits set are untouched — nothing stored, nothing moved. Installing the mod
  changes nothing until you set a limit.
- Zoom is checked twice a second. There's no zoom-changed event in the game to hook instead.
- Upgrading or re-enabling the mod brings every hidden tag back first, so nothing is ever left
  stranded.
- Factorio 2.1. No dependencies.

## Development

This repo is the mod folder — `info.json` is at the root, so Factorio loads it directly through
a junction (no admin rights needed):

```bash
cmd /c mklink /J "%APPDATA%\Factorio\mods\map-tag-layers" "C:\path\to\map-tag-layers"
```

`.\build.ps1` packages `dist\map-tag-layers_{version}.zip` for the mod portal, and refuses to
build while `SELF_TEST` or `DEBUG_DUMP` is enabled in `control.lua`.

Working notes — what's verified against the game versus still assumed — are in
[CLAUDE.md](CLAUDE.md).
