---
id: dk-57cfe4ec
type: task
created: 2026-09-22
status: todo
since: 2026-09-22
area:
priority: P2
rank: w
parent:
fixes: []
blocked_by: []
relates: []
---
# gui.lua: give storage.open_panel/manager state its own lazy-init accessor

From BACKLOG.md (2026-09-22 baseline structural review / P2)

- **`gui.lua` (~21 sites) vs `control.lua:119-120`** — `gui.lua` reads and writes
  `storage.open_panel`, `storage.manager_search` and `storage.manager_filter` as raw table
  accesses, while `tags.lua` and `layers.lua` both go through a private lazy-init accessor
  convention for their own storage tables, and `control.lua:119-120` pre-initializes
  `storage.open_panel` from outside the module that owns it. **Direction:** give `gui.lua` its
  own `store()`-style lazy-init accessor matching the other modules' convention; drop the
  `control.lua` pre-init line once `gui.lua` initializes its own state on first access.
