# Plan

What is next, in priority order. Last updated 2026-12-21. Source: `.claude/memory/plan.md` (the full work order and parked items).
Update in the same commit as work that changes it.

## In progress / recently done
- Freeing: the no-leak guarantee for every program is the running thread (`docs/freeing.md`, `.claude/memory/handoff-freeing.md`).
  Closed so far include literals holding a local's value, per-instance buffer places and O23b per instance; open items are listed in `docs/freeing.md` 2.4.
- Field scopes, option B (`docs/fieldscopes.md`).
- std and compiler fixes from other repositories' findings, merged as they arrive.

## Next
1. Task results freed early at the join (option (c) of `docs/freeing.md` 2.4 question 1): result regions handed to the spawner at the join's wait.
2. Per-instance buffer places for views rooted at a parameter, field or global (needs per-call-site facts).
3. Full `make verify` about weekly, when changes that could affect the compiler, runtime, std or tests have accumulated and nothing else runs.
4. Keep the build's peak memory minimal (`.claude/memory/plan.md`, "Build memory, open").

## Later / parked
- Freestanding target (no libc, no OS); the runtime keeps libc behind one layer.
- FPGA support via a compiler-checked subset (spiking networks), as a second backend.
- Serialization (JSON and a compact binary encoder) over compile-time reflection.
- Declared-layout types for drivers and wire headers; Utf8/Utf32 text types; package registry.
- `spawns` effect, `select` over channels, weaker atomic orderings, extern variables.
- `olang debug` is on hold until lldb-dap proves too C-like.
- Needs a benchmark first: stack-allocating non-escaping bare-`&` locals.
