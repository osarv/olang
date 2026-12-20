# olang `prove` statements and word claims (change item A): blind spec, interface 3

Written by the blind spec thread "Redo blind spec for olang prove lines" (2026-12-20) from the requirements only:
`../prove-requirements.md` (and the study sections it cites, 2.44 and 2.47) and olang's SPEC.md. No function body
of the compiler was read. Interface 3 replaces interface 2 (kept in `archive/interface2/`): every claim statement
now begins with `prove`.

The code thread implements `interface.votum` exactly (the pure module `compiler/claims`), wires it into the scanner,
parser, checker, formatter, `olang doc`, `olang fix`, the prover's hand-over and the LSP, and never edits the vows files. It
asks for changes with a `request:` line under "requests" in `interface.votum`; the spec thread decides. Open
questions for Oscar/the coordinator are the "asks" A1-A15 at the end of `interface.votum`.

Place in osarv/olang: copy this folder (without `archive/`) to `spec/claims/` (`.votum/pair.conf` points at
`../../compiler/claims.olang`).

| File | What |
|---|---|
| `interface.votum` | `compiler/claims`: 83 functions over whole-number codes; diagnostics C1-C12a, S3 (codes 1-79; 10 retired codes never reused); asks A1-A15 |
| `vows.votum` | requirements R1-R11 as 3,633 vow lines, all NOW with `proof spec` (votum main ac6b6cf) |
| `plants.votum` | 162 wrong twins; every line must come back DISPROVED |
| `cases/` | 6 valid programs `v*` with twins in `cases/twins/` (prove lines blanked, signature words and import tails removed, `expect` as today's `assert`; all six build and print their EXPECT line on olang master 445282d), 67 invalid ones `e*` (one rule each, marked lines), `fmt/in1 -> out1`, `lib/` |
| `spec-notes.md` | decisions, how the cases are checked, Votum gaps |

## What the compiler must do (one screen)

```
prove_stmt = "prove" ( ":" item | "{" list(item) "}" )
item       = condition | [ module|fn|type ] [ subject ] word { word }      subject = program | NAME { . NAME }
signature  = ... result [ ? errors ] [ noreturn ] { word }                import = import [NAME] "path" { word }
```
- Body: `prove: cond` is a fact at its point (at the first points the entry condition, with exit/result a
  guarantee); `prove: key noreach(internet)` a flow of a parameter or local; `prove: noalloc` is an error (signature).
- Top level: `prove: nofiles` this module; `prove: program ...`; `prove: store ...`; `prove: store.Get ...`;
  `prove: store.cache noreach(...)`; laws over pure calls with free names bound by plain call arguments; one event
  (a non-pure call, or a pure non-Bool call, alone in the top `and` chain) with entry/bare/result around it; type
  invariants `Cues.Count >= 0`; constants decided while compiling.
- A statement starting with a word or `NAME WORD` without prove, `prove x` without colon, a bare condition (S3),
  `assert`, `expect` outside tests, and a prove in a test are errors naming what to write.
- Without a prover: `N claims not checked (no prover installed)`, verdict NOT CHECKED. `-check-claims`: body and
  event conditions become checks ending the run with status 2.
