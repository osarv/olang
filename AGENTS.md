# olang for coding agents

olang is not in most models' training data and cannot be guessed from Rust, Go or Python. Before writing any olang:

1. Read [`docs/agent-card.md`](docs/agent-card.md): one page of syntax, ownership and error rules, runnable examples,
   and the habits from other languages that fail here. Every example in it compiles.
2. Build early and often: `olang build -quick FILE.olang` (fast check), `olang FILE.olang` (build and run),
   `olang test FILE.olang` (its `test` blocks). Fix one error at a time; the first parse error can hide later ones.
3. Every diagnostic has a rule code (`E15`, `T25b`). `olang explain CODE` prints that rule of [`SPEC.md`](SPEC.md).
   `SPEC.md` is about 1 MB: read only the rule you need.
4. `olang doc std/os.olang` (path inside this checkout) prints a module's API; [`std/README.md`](std/README.md) lists
   the library. The always-available names are in `std/prelude/`.
5. `olang serve mcp` serves `check`, `explain`, `doc`, `format` and `test` as tools over the Model Context Protocol, so
   an agent host can run the loop without a shell.

Rules for changing this repository are in [`CLAUDE.md`](CLAUDE.md) and [`PRINCIPLES.md`](PRINCIPLES.md): no syntax or
memory-rule change without going through its checklist.
