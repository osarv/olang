# Specification

What olang must do, current state only. This page is a map; it does not restate the language.
The story of why is in `HISTORY.md`; the decisions are indexed in `DECISIONS.md`.

## Purpose
olang is a general-purpose language for AI and data work, scripting, tools and GUIs, and the base of larger projects.
C-like structure and performance, no manual memory management, natural language where it helps, minimal syntax.

## Where the specification lives
- `SPEC.md`: the normative, current-state language reference (grammar included). This is the specification.
- `PRINCIPLES.md`: what olang is for and the yardstick every design detail is measured against.
- `docs/settled.md`: the current-state design record, one entry per area.
- `HISTORY.md`: why each decision holds, what was tried and reverted.
- `CLAUDE.md`: the checklist for every language change (spec first, checker and codegen, compile-time evaluator, tests, docs).

## Must do (from PRINCIPLES.md)
- Reclaim memory in scopes, in one step when a block closes; the compiler proves a reference never outlives what it names.
- Run destructors for resources once, when their scope closes or sooner.
- Give C-like performance: `-O3` and whole-program LTO by default, generics compiled per type, C data layout.
- Make a call that can fail say so in its signature (`?`) and make the caller handle it (`try`, `catch`).
- Compute at compile time whatever it can, with no `constexpr` colouring.
- Widen numbers implicitly only where nothing is lost; narrow only when written.
- Serve scripting, AI and data, systems work (`extern fn`), and GUIs (`any Trait&`) with the same language.

## Must never (from PRINCIPLES.md)
- No garbage collector, no manual `free`, no reference counting.
- No exceptions and no hidden control flow.
- No per-operation run-time checks: indexing, arithmetic and conversions are unchecked; a check is a named call.
- No general borrow checker; scope containment does that job.
- No implicit lossy conversions, no shadowing, no uninitialized storage.
- No preprocessor or macros, no header files.
- No cost on every use that the use does not show.

## Targets
Hosted targets with libc. Other targets and the build options are in `SPEC.md` and `docs/` (`windows.md`, `macos.md`, `android.md`).
A freestanding target is recorded future work, not current.
