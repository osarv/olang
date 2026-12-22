# Decisions

An index of the main decisions, newest first. Each row: date, decision, reason, who decided, and the full entry.
"The user" in the sources is Oscar Arvidsson. Only decisions with a stated date and source are listed; the rest of
`docs/settled.md` has more. A reversed decision stays; a new row says it supersedes.

| Date | Decision | Reason | Decided by | Full entry |
|---|---|---|---|---|
| 2026-11-26 | olang is Apache-2.0 only (was MIT) | Licence changed while sole author; the dual licence was dropped as confusing | Oscar | `.claude/memory/plan.md` (Licence), `LICENSE` |
| 2026-11-26 | Links and contents: `~`, `:~`, `is` | Oscar's go-ahead to build them | Oscar | `docs/settled.md` (Links and contents) |
| 2026-11-26 | The null test is `is null` | An existence check is about whether a value exists | Oscar | `docs/settled.md` (null test) |
| 2026-11-26 | Per-value view and pin kept per declaration for parameter, field and global views | Per-call-site facts and a run-time pin cost judged not worth it now | Oscar | `.claude/memory/plan.md` (per-instance), `docs/freeing.md` 2.5 |
| 2026-11-23 | A loop's name is the element's value, not a reference (reverses 2026-11-21) | Iterating gives what the array contains, as in C | Oscar | `docs/settled.md` (loops, S9a/S9g) |
| 2026-11-23 | Free per instance, not per type, for vectors and views | Free when we can | Oscar | `.claude/memory/plan.md`, `docs/freeing.md` 2.5 |
| 2026-11-23 | A joined task's results are freed early, option (c) of `docs/freeing.md` 2.4 | Free when we can, provably | Oscar | `docs/freeing.md` 2.4 |
| 2026-11-23 | Every olang program uses the language as designed: `weak`, `unique`, `?`/`try`, generators, `defer` | Use the features as intended | Oscar | `.claude/memory/rules.md` (Code rules) |
| 2026-11-16 | Top-level branches take one-line bodies (`if Debug: import "std/os"`) | Consistency with S1b | Oscar | `docs/settled.md` (B9) |
| 2026-11-16 | `olang serve lsp\|mcp\|jupyter`; notebooks run by `run` | Oscar's yes to the proposal | Oscar | `docs/settled.md` (B1, B15, B16) |
| 2026-11-16 | No core dump by default | Failing with `!` is common | Oscar | `docs/settled.md` (S18, E35, B6) |
| 2026-11-16 | For loops go upward only | Oscar confirmed | Oscar | `docs/settled.md` (S9b) |
| 2026-11-16 | READMEs say how a thing works, never its history | History belongs in HISTORY.md | Oscar | `.claude/memory/rules.md` (Code rules) |
| 2026-11-15 | No per-operation run-time checks; checks are named calls | "It's not even a question" | Oscar | `PRINCIPLES.md`, `.claude/memory/rules.md` |
| 2026-11-15 | No warnings on legal code | The programmer decides what is worth catching | Oscar | `.claude/memory/rules.md` (Language rules) |
| 2026-11-15 | Text is joined with `+` (adjacency removed); `$x` renders any value | One way to write it | Oscar | `docs/settled.md` (text) |
| 2026-11-15 | Early freeing is a stated, provable guarantee; no `free` or destroy keyword | "I want this to be provably the case" | Oscar | `.claude/memory/rules.md`, `docs/freeing.md` |
| 2026-11-14 | Small changes need only targeted tests; full `make verify` about weekly | The full check takes about two hours | Oscar | `.claude/memory/rules.md` (Verification) |
| 2026-11-14 | Builds keep peak memory as small as possible | Not merely under a limit | Oscar | `.claude/memory/rules.md` (Build memory) |
| 2026-11-07 | Struct patterns by field name; payload fields by name too | Oscar's wording in the entry | Oscar | `docs/settled.md` (S13i, S13b) |
| 2026-10-31 | A guarantee is declared by holding a value | Oscar's decision (QCE) | Oscar | `docs/settled.md` (QCE) |
| 2026-10-24 | One-line bodies: `if x < 0: return 0` (S1b), also for lambdas (D16) | Fewer braces for one statement | Oscar | `docs/settled.md` (S1b) |
| 2026-10-24 | Case tests use `==` always | Generalizes better into patterns | Oscar | `docs/settled.md` (E32, S8d) |
| 2026-10-24 | References are never null unless written `?&` | Oscar's decision (T2c, S8e) | Oscar | `docs/settled.md` (T2c) |
| 2026-10-24 | `-quick` build mode; `explain FILE NAME` | Oscar's calls (B2g, B11b) | Oscar | `docs/settled.md` (B2g, B11b) |
| 2026-10-24 | Text literals by number and raw text | Oscar: add all if they are useful | Oscar | `docs/settled.md` (L13-L15) |
| 2026-10-18 | Integers of every width `I1`-`I128`, `U1`-`U128` | Needed for bit-exact work such as FPGAs | Oscar | `docs/settled.md` (T4a) |
| 2026-10-18 | `errdefer` | Oscar's decision (S19e) | Oscar | `docs/settled.md` (S19e) |
| 2026-10-17 | One listing rule: `,` on a line, line break between lines | Oscar's call (QY, L18a) | Oscar | `docs/settled.md` (L18a) |
| 2026-10-17 | Braces kept over indentation; statements end at a line break | Oscar's call (QN) | Oscar | `docs/settled.md` (L18) |
| 2026-10-17 | The command line is words, not one-character flags | Oscar's call (B1) | Oscar | `docs/settled.md` (B1) |
| 2026-10-08 | Direction: no manual memory management, C-like performance, natural language, minimal syntax, multi-purpose | Oscar's founding statement | Oscar | `PRINCIPLES.md`, `.claude/memory/direction.md` |
| 2026-10-08 | No labeled `break`/`continue` | Oscar's call | Oscar | `docs/settled.md`, `HISTORY.md` |
| 2026-10-08/10 | Integer literals are `I64`, float literals `F64`, and adapt to their target | Oscar's calls (T6a) | Oscar | `docs/settled.md` (T6a) |
