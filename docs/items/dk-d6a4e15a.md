---
id: dk-d6a4e15a
type: task
created: 2026-09-22
status: todo
since: 2026-09-22
area:
priority: P2
rank: zn
parent:
fixes: []
blocked_by: []
relates: []
---
# layers.lua: move dropdown_items/index_of into gui.lua

From BACKLOG.md (2026-09-22 baseline structural review / P2)

- **`layers.lua:101-127`** — `M.dropdown_items` and `M.index_of` shape data specifically for a
  Factorio dropdown widget, so the data module (`layers.lua`) knows GUI presentation
  conventions it otherwise has no reason to know. **Direction:** move both functions into
  `gui.lua` as locals built from `layers.all()`.
