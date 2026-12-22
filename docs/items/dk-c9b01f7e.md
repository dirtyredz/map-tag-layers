---
id: dk-c9b01f7e
type: task
created: 2026-09-22
status: done
since: 2026-12-22
area:
priority: P2
rank: z
parent:
fixes: []
blocked_by: []
relates: []
---
# gui.lua: when split, plan three pieces (panel, manager-list, layer-editor)

From BACKLOG.md (2026-09-22 baseline structural review / P2)

- **`gui.lua:336-540`** — when `gui.lua` (886 lines, already past the size tripwire — see
  `STRUCTURE.md`) is eventually split, plan **three** pieces, not two: `panel.lua`
  (per-tag panel), `manager-list.lua` (the manager window's list), `layer-editor.lua` (the layer
  editor within the manager). `STRUCTURE.md` currently names only a panel-vs-manager seam, which
  undercounts the real grain — the manager list and the layer editor are separable concerns
  within what was assumed to be one "manager" half.

## Notes

### 2026-12-22T09:06:12.968Z · open · agent

Sweep 2026-12-22: done. 2da37f0 records the three-way split plan in STRUCTURE.md:84. Independently re-checked.
