# BACKLOG — map-tag-layers

Prioritized task trough: deferred structural work and known issues. Not a roadmap — see
`STRUCTURE.md` for the code-shape map these items refer to.

## 2026-09-22 baseline structural review

First-ever baseline structural review of this repo: 3 Claude lenses (componentization,
abstraction, topology) + a Codex cross-model sign-off, over the whole codebase.
**Verdict: PASS, no P0.** Everything below was recorded, not fixed — this pass was docs-only.
`STRUCTURE.md`'s `## Structural debt` section carries the short summary; this is the full list.

### P1

- **`tags.lua:45` (Codex)** — `M.get` returns mutable persistence records directly, so `gui.lua`
  reaches into `record.tag`, `record.parked` and `effective_range(record)`. Presentation is
  coupled to the storage schema: any change to the record shape is a change to `gui.lua` too.
  **Direction:** replace GUI access with purpose-specific tag lookup and view-state query
  functions on `tags.lua`'s public surface; keep raw records internal to the module.

- **`layers.lua:76` (Codex)** — layer deletion delegates optional tag cleanup (releasing tags
  assigned to the deleted layer) to its caller, and the only caller that does it is
  `gui.lua:643-650`. A non-GUI caller (a future script command, a migration, self-test) can
  delete a layer without releasing its assigned tags, leaving them referencing a layer that no
  longer exists. **Direction:** expose one domain operation on `layers.lua` (or `tags.lua`) that
  deletes a layer and releases its assigned tags across every force in one call, and have
  `gui.lua` call that instead of doing the cleanup itself.

### P2

- **`tags.lua:92-95,108-111,298-301,305-307,324-326,370-373,424-427,443-445`** — the
  `suppress = true; <mutate>; suppress = false` re-entrancy guard (needed because parking/moving
  a tag re-fires `on_chart_tag_modified`) is duplicated at eight call sites.
  **Nuance from review — record it:** a Claude lens rated this P1, on the theory that an error
  between setting and clearing the flag leaves `suppress` stuck true and silently suppresses
  every later event. **Codex's sign-off refuted that**: every one of these sites operates on
  valid handles and documented-writable fields, and an uncaught Lua error terminates the current
  event/tick rather than continuing execution with `suppress` left on — there is no code path
  that both throws and keeps running. So this is P2 duplication, not a session-killing bug.
  **Direction:** a `guarded(fn)` helper that sets the flag, calls `fn`, always restores the flag
  (e.g. via `pcall`/finally-style), and **re-throws any error** rather than swallowing it — the
  helper must preserve today's fail-loud behaviour, not paper over it.

- **`tags.lua:342-344` and `layers.lua:68-70`** — the "outer limit above inner limit is an empty
  band" validation is copy-pasted verbatim in both modules. **Direction:** one shared
  `is_valid_range(outer, inner)` predicate, called from both.

- **`gui.lua` (~21 sites) vs `control.lua:119-120`** — `gui.lua` reads and writes
  `storage.open_panel`, `storage.manager_search` and `storage.manager_filter` as raw table
  accesses, while `tags.lua` and `layers.lua` both go through a private lazy-init accessor
  convention for their own storage tables, and `control.lua:119-120` pre-initializes
  `storage.open_panel` from outside the module that owns it. **Direction:** give `gui.lua` its
  own `store()`-style lazy-init accessor matching the other modules' convention; drop the
  `control.lua` pre-init line once `gui.lua` initializes its own state on first access.

- **`gui.lua:617,626,635,643,674,701,782,825`** — `tonumber(name:match("^mtl%-<prefix>%-(%d+)$"))`
  (extracting a numeric id from a GUI element name) is restated eight times with different
  prefixes. **Direction:** one `id_from(name, prefix)` helper.

- **`gui.lua:336-540`** — when `gui.lua` (886 lines, already past the size tripwire — see
  `STRUCTURE.md`) is eventually split, plan **three** pieces, not two: `panel.lua`
  (per-tag panel), `manager-list.lua` (the manager window's list), `layer-editor.lua` (the layer
  editor within the manager). `STRUCTURE.md` currently names only a panel-vs-manager seam, which
  undercounts the real grain — the manager list and the layer editor are separable concerns
  within what was assumed to be one "manager" half.

- **`layers.lua:101-127`** — `M.dropdown_items` and `M.index_of` shape data specifically for a
  Factorio dropdown widget, so the data module (`layers.lua`) knows GUI presentation
  conventions it otherwise has no reason to know. **Direction:** move both functions into
  `gui.lua` as locals built from `layers.all()`.

- **`control.lua:107` (Codex)** — the event-wiring entry point reads `storage.bands` directly
  and initializes a tags-owned table at line 119, contradicting `control.lua`'s documented
  wiring-only responsibility (see `STRUCTURE.md`'s "control.lua is thin ... event wiring only").
  **Direction:** put the "has bands" query and the init behind `tags.lua`, and have
  `control.lua` call that instead of touching `storage.bands` itself.

## Constraint carried over from `STRUCTURE.md`

None of the above justifies a `require`-path refactor or moving any `.lua` file out of the repo
root — see `STRUCTURE.md`'s "Why the root is flat, and why it stays that way." All of it is
in-place refactoring within the existing flat layout.
