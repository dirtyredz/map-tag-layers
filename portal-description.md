# Mod portal copy

Ready to paste into the portal fields. Kept in the repo so the published wording and the
repo's wording can be kept in step. Not shipped — `build.ps1` copies an explicit file list.

---

## Title

Map Tag Layers

---

## Summary

*(the one-liner in search results — keep it under ~200 characters)*

> Map tags big enough to read, and a zoom range per tag so each one only appears at the scale
> it belongs to. Landmarks when you zoom out, detail when you zoom in.

---

## Description

*(the mod page itself, markdown)*

**Your map tags were sized for a starter base.**

Custom map tags are drawn at one fixed size, and every one of them is always on screen. That is
fine while your factory fits on a monitor. Once it doesn't, your tags are specks — and zooming
in to read them buries you in labels for places you aren't even looking at.

This mod fixes both halves of that.

## Bigger tags

Two startup settings: how large tags are drawn, and the ceiling on how large they may get. Turn
them up until your tags are legible at the zoom you actually plan your base at.

Because the game itself draws them, tags stay exactly as clickable as they always were — the
click target grows with the icon.

*(These are startup settings, so they are changed from the main menu: Settings → Mod settings →
Startup.)*

## Tags that come and go with zoom

Give a tag an **outer limit** and it disappears once you zoom further out than that. Give it an
**inner limit** and it disappears once you zoom further in. Set one, both, or neither.

The obvious use is decluttering: your four smelter labels vanish when you pull back to look at
the whole base, and your **NORTH OUTPOST** landmark vanishes when you zoom in to work on
something. What is on screen matches what you are doing.

You never type zoom numbers. Zoom the map to the point where a tag should disappear and press
**Use current**. A line in the panel tells you whether the tag is shown or hidden at your
current view, and updates as you move the map, so you can see what a limit does rather than
work it out.

The panel opens when you confirm a tag. For tags you made earlier, use the **Map tag
visibility** button in the shortcut bar, or press **Ctrl+Shift+M**, for a list of every tag on
the surface with its limits and whether it is hidden right now.

## Details

- **A hidden tag is never deleted.** It keeps its icon, its text and its identity, and when it
  is visible it is an ordinary tag you can click, search for and edit. Removing the mod cannot
  cost you tags.
- **Tags with no limits set are untouched.** Nothing is stored and nothing is moved, so
  installing the mod changes nothing until you set a limit.
- **Single player.** Map tags belong to a *force* rather than a player, so hiding one hides it
  for everyone on your force. Solo that is invisible; in multiplayer another player's zoom will
  fight yours.
- Factorio 2.1. No dependencies. Safe to add to an existing save.

Source and issues: <https://github.com/dirtyredz/map-tag-layers>
