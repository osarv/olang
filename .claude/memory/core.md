---
name: core
description: The olang rules every session needs; the rest of the memory is read on demand.
---

The project instructions and the orchestrator repo's `CODING-RULES.md` hold the general rules (models, merging, tests,
Eldprov, Gemini review, git). Only what is specific to olang is here.

- The default branch is `master`. Merge your own pull requests once checks pass.
- Commits are authored as Oscar Arvidsson <oscar.arvidsson@protonmail.com>, `<Rule>: <what>` style, with no
  Co-Authored-By or Claude-Session lines; `commit.gpgsign false`. Push always; never delete branches.
- olang bugs are fixed in olang, never worked around.
- Build in a worktree with `make build`; a plain `make` also installs that compiler.
- Verify a change with its own tests, the scenarios it touches and `make quick`. The full `make verify` is for changes
  to semantics, scopes, memory or code generation, and before a release tag.
- No per-operation run-time checks; errors are errors; no warnings on legal code.
- Scripts and tools are olang (Python only as an uncommitted reference). Keep old tests; walk `DEPENDENTS.md`.
- Decide details yourself by `direction.md` and record them; ask only about direction, and record every question in
  `decisions.md`.
