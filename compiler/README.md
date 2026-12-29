# compiler - the self-hosted olang compiler

The olang compiler written in olang. `DESIGN.md` is the design: architecture, grammar decisions, acceptance for each
pass, and the bootstrap. `goldens/` keeps recorded output (diagnostics, edge cases, test results) as the reference for behaviour.
`SPEC.md` says what olang means.

The pipeline: the front end (source, tokens, parser, diagnostics, loader, name resolution) and the type table; the
typed core and the MIR; checking (`check.olang`), the scope pass (`scope.olang`) and lowering (`lower.olang`, which reads
the scope pass's placement); emission (`emit.olang`), which writes one LLVM object per module (and one for the root's
instances), compiled by clang and linked with the runtime; and evaluation (`eval.olang`, `interp.olang`), which runs what lowering makes -
while compiling (B9c, S8b, S18c) and as `OLANG_EVALUATE=1 olang FILE` (`make evaldiff`, the testing tools' route, not an option); `olang FILE` itself builds the program into the cache as `build` does and runs it (B3g). The driver (`olang.olang`,
`build/compiler_olang`) builds, runs, tests, compiles and interprets through the pipeline, with the runtime filled in
by `runtime.olang`; it builds itself (`build/compiler_olang build -output build/stage1
compiler/olang.olang`), and `make bootstrap` rebuilds it from nothing but the seed, its own IR
(`seed/`, written by `tools/seed.olang` - `make seed`), in two stages (the seed's compiler builds a `-quick` compiler,
which builds the optimized one); `make fixedpoint` checks that compiler builds itself byte for byte (DESIGN.md section 5). The commands are `build`, `compile`, `test`, ...

## Modules (one file per pass)

| file | what it does |
|---|---|
| `source.olang` | a source file: text, and line starts for diagnostics |
| `token.olang`, `scan.olang` | tokens as spans, and the hand-written scanner |
| `measure.olang` | `-bench` of a run (B19b): a program or test binary started and waited for with `wait4`, its build and run time, user and system time and peak memory written as one line on the standard error, `-runs N` as a median with spread (std/bench's statistics) |
| `ast.olang`, `parse.olang` | the syntax tree (recursive enums), recursive descent plus Pratt expressions |
| `msgs.olang` | every diagnostic, one function each - the table's source, edited by hand |
| `diagmsg.olang` | what a diagnostic is (`Msg`: its `msgs.Diag`, its rule, its headline, and its note and help) - apart from msgs so msgs's functions are no builders (D19a) |
| `diag.olang` | collecting, ordering and rendering diagnostics, `explain RULE` |
| `cond.olang` | build constants and top-level conditions (B9, B10) |
| `fetch.olang` | remote imports and the lock file (M23) |
| `load.olang` | the program's modules: root, prelude, imports |
| `names.olang` | declaration tables and name resolution |
| `types.olang`, `generic.olang` | interned types and layouts; instances, unification, constraints |
| `typed.olang`, `mir.olang` | the typed core language and the mid-level IR (contracts) |
| `check.olang` | the checker: the resolved tree elaborated into the typed core |
| `definit.olang` | D13d: whether a local or field with no value is read before every path assigns it, judged structurally as D10a judges leaving |
| `free.olang` | early freeing (O8d, docs/memory.md): which places are the only holders of what they hold, so a let-go frees at once; the `-memory` report; `-free late` (B18b) runs it with no root, deciding nothing |
| `scope.olang` | section 8: scope terms, obligations over the call graph's components, the O rules, placement; placements and field bindings inferred, no scope written (O28; docs/rework.md 9, 20 and 21; `OLANG_SCOPESTATS`, `OLANG_INFERDUMP`; a component's judging taken again by later rounds, `OLANG_SCOPECHECK` checking it, `OLANG_NOREUSE` turning it off; judgings kept in records across builds, B3i W3b - `OLANG_NOSCOPEREC` turning them off, `OLANG_CHECKINCR` holding the pass with them to the pass without, `OLANG_SCOPEDEBUG` saying what a component read) |
| `views.olang` | M19g: a Vec's view used after the same Vec may have grown, from summaries over the call graph's components and a dataflow walk of each body, once a program has checked cleanly |
| `lower.olang` | lowering: each typed body, helper, adapter and module initialization made a MIR function; which clones pay (docs/fnvalues.md 4.4: `KnownValues`, `LoopDepths`, `DecideClones`) |
| `eval.olang` | the MIR abstract machine: allocations, scopes and K1's refusals, while compiling or running |
| `interp.olang` | evaluation in the pipeline: the build's conditions and asserts decided, a program's main or tests run |
| `explain.olang` | `olang explain FILE NAME` (B11b): one top-level item as the compiler sees it - signature, inferred errors, obligations, effects, needs, a type's members, a global's baked value; `explain -caps` (B11c); `Codes`, the function `explain -asm` and `-ir` show (B11d) |
| `effects.olang` | what each body may do - writes, storage, C and what it reaches, waits, tasks, loops, recursion - read off the typed core and settled over the call graph, on demand: explain's `# effects:` line (B11b), `explain -caps` (B11c) and the function facts (G42) |
| `records.olang` | what the front end keeps of a module between builds (B3i): module keys, the facts checking read, the front records (W3a) and the scope pass's records (W3b), read and written by a build and by the language server's analysis alike |
| `facts.olang` | the program's table of whole-program facts (B3i): a pass decides each by a stable name, code reads it only through the table, which records the read against the reading module, so a module's record is taken only where every fact it read holds |
| `mirtext.olang` | `olang build -mir DIR` (B28): every function of a program as lowered, its steps, types, globals and C functions as text, for a tool that reads the program apart from this code |
| `listing.olang` | `olang explain -asm` and `-ir` (B11d): a function's code as the link generated it (build.ListingCode), each run of instructions headed by its source line, LLVM's optimization remarks read from YAML beneath |
| `needs.olang` | what a generic's body asks of each type variable, read off its text: explain's `# T needs:` line (B11b, G18a) |
| `api.olang` | `olang api OLD NEW PATH` (B21): two versions' exported interfaces compared, each change breaking or not |
| `graph.olang` | `olang graph` (B29): what a tree's `.olang` files define and who calls what, from their tokens, for agents |
| `prove.olang` | `olang prove` (B30): starts Eldprov, a separate program found on PATH, on the promises written for the program |
| `doc.olang` | doc comments (L4b), read from the text by a declaration's span; `olang doc` (B14): a module's documentation as text or HTML |
| `prompt.olang` | the prompt (B22): a session of cells, each checked with the session as one program and run compiled (`cells.olang`) - or interpreted on a machine of its own, its kept values saved and restored between them (`OLANG_CELLS=interpret`); what a notebook's kernel drives |
| `cells.olang` | cells run compiled (B22-B24, DESIGN.md 1.12): a cell's program built through the front end into a shared object without the runtime, its kept values' symbols renamed to the storage earlier cells hold; the worker - a small olang program holding the runtime - built into the cache, started, forked per cell, its frames read and its output relayed |
| `lineedit.olang` | the prompt's line editor (B22) on a terminal: raw mode through termios only while an entry is read, emacs's and vi's keys, an entry's lines, the history walked, searched and kept in its file, undo and kills; a state machine fed bytes, so its tests need no terminal |
| `paint.olang` | colour for the prompt (B22): olang text coloured token by token by the scanner, diagnostics' kinds; the 16 ANSI colours, none where NO_COLOR is set or the output is no terminal |
| `notebook.olang` | `olang run FILE.ipynb` (B24): a notebook's code cells run in order through the prompt's session, with `jupyter.olang`'s output capture and shown-value data, and their outputs stored as Jupyter stores them |
| `agentcard.olang` | `docs/agent-card.md` embedded in the compiler: `olang help agent` and the MCP resource `olang://agent-card` print it (B26) |
| `jupyter.olang` | `olang serve jupyter` (B23): a Jupyter kernel over std/zmtp - the five channels polled by one thread, messages signed, each cell run through the prompt's session with its output captured and its value shown richly where its type declares `Display`; `-install` writes the kernel spec |
| `session.olang` | the front end held for a tool: an analysis with an editor's unsaved text standing in for files, what a name at an offset is, symbols, completion, the processes and message framing the servers share |
| `lsp.olang` | `olang serve lsp` (B15): the Language Server Protocol, each analysis in a forked worker, keeping and taking the records builds keep (B3i) |
| `mcp.olang` | `olang serve mcp` (B16): the Model Context Protocol - check, explain, doc, format, test as tools |
| `emit.olang` | MIR written as LLVM IR text, one object per module - each module's, the root's instances', the root's with main or the harness; clones in the root's object, their sites and choice printed by `OLANG_CLONES` |
| `cabi.olang` | the C calling conventions (X11): how a plain-data struct crosses to C by value on x86-64 (System V) and AArch64 (AAPCS64), as clang passes it |
| `clib.olang` | the C library functions LLVM knows by name, and which of their places are pointers (X3) |
| `bindgen.olang` | a C import translated (X17-X19: the declarations clang reads, macros, the C to compile beside), and `olang bindgen HEADER.h` (X16) writing them down |
| `fix.olang` | `olang fix` (B17): the migration tools of `tools/`, built into the cache and run over the files in the order the changes were made |
| `profile.olang` | `olang profile` (B20): the program built with the runtime's sampler (`std/runtime/prof.ll`) and run, its samples read and named by `llvm-symbolizer`, the report and the HTML flame graph |
| `fmt.olang` | the formatter (B13): the layout, over the scanner's tokens, and `olang format` over files |
| `unparse.olang` | a syntax tree written back as source: the formatter's held branches, `dump roundtrip` |
| `runtime.olang` | the runtime's IR (`std/runtime/*.ll`) filled in for a build |
| `target.olang` | the machine a build is for (B12): clang asked, without clang for `-evaluate`; which clang (B12d: `OLANG_CLANG`, a release's own, the newest of LLVM 20, 19, 18 on PATH); another architecture's C library and emulator (B12a) |
| `build.olang` | objects named by their content, compiled side by side, the link, the modes, over a `Frontend` trait |
| `spin.olang` | the busy indicator (B25): six dots drawn on the terminal beside what is waited on, erased as the wait ends |
| `olang.olang` | the driver: the command line in words (B1), and the passes behind it |

## Subfolders

- `tools/` - the acceptance tools (below), all olang programs (the shell scripts they began as are gone):
  `tokdiff`, `astdiff`, `namesdiff`, `layoutdiff` and `modgraph` compare the passes with the recorded output
  `goldens/` stores (each tool's `-capture`, `layoutgold`, `diaggold_capture` and `rungold` capture the goldens
  again, from the port), and `toolkit.olang` is what they share
  (running a program without a shell, reading a tool's output as rows, a scratch directory, `diff`). Each is built and
  run by its make target (`make tokdiff`), or by hand from the repository root: `build/olang build
  compiler/tools/tokdiff.olang && build/compiler_tools_tokdiff [FILE...]`. Also `dump.olang` (prints what the passes
  make of a file), `checkdump.olang` (what the checker says of a program), `scopedump.olang` (what the
  scope pass says of a program, `-plan` for its placement), `drvdiff.olang` (the driver's command lines
  and whole builds against the goldens), `lowerdump.olang` (every function of a program lowered and verified, `-mir` to dump, `-standin`
  for the placement of before the scope pass), `evaldiff.olang` (the built runs
  against `OLANG_EVALUATE=1 olang test`'s and `OLANG_EVALUATE=1 olang FILE`'s, the interpreter's known differences listed by name - in
  `make verify`, a file a target: `interp@FILE`),
  `consistency.olang` (the parts that must agree, held to each other: `make consistency`, DEPENDENTS.md), `seed.olang` (writes the bootstrap seed, `make seed` - `seed/README.md`), `diaggold.olang`, `nesting.olang` (every function of compiler/ with its deepest block nesting and its length, worst first: `build/olang build compiler/tools/nesting.olang && build/compiler_tools_nesting [-n N] [FILE...]`), `memgate.olang` (the suite's memory gate: a command started once the machine has the memory its last run peaked at - `peaks.txt` the committed figures, `-table` the measured ones; docs/testmem.md).
- `goldens/` - recorded output: `drv.txt` (the driver's command lines and whole builds), `run.txt` (the
  corpus's and std's test runs and the checks' run cases, for the suite and evaldiff), `tokens.txt`/`tokens.full.txt` and
  `ast.txt`/`ast.full.txt` (a hash per file of the C tokenizer's stream and the C parser's tree, whole for small files
  with errors - a file edited since is stale, and `make tokgold astgold` captures it again from the port), `modgraph.txt` (module
  graphs per root), `diag.txt` (diagnostics per checks case), `layout.txt` and
  `layout.deferred` (type layouts per program).
- `testdata/lex/` - small inputs for the scanner's tests.

## Running

```
build/olang test compiler/scan.olang        # the tests of one module
make test                               # every module's tests, with the rest of the suite
make tokdiff       # the scanner's tokens equal the C tokenizer's, on every file of the repository
make astdiff       # the parser's trees and syntax errors equal the C parser's; each tree round-trips
make namesdiff     # load and name errors equal the goldens', on every checks case
make layoutdiff    # every type's size, alignment and offsets equal the goldens'
make modgraph      # the module graph equals the goldens', from every root program
make diagtest      # diagnostics (msgs, diag) against the goldens
make layoutgold    # capture layout.txt again from the port
make diaggold      # capture diag.txt again from the port
make drvgold       # capture drv.txt again; rungold run.txt (minutes); tokgold, astgold, modgold the rest
                   # (all from the port; GOLD_OLANG names its driver)
make fmtdiff       # every file formatted reads back as the same tree, keeps its comments, and is its own layout
make drvdiff       # the driver says what the goldens say: command lines decided before code generation, and whole builds
make lowerdump     # every body and helper of the corpus and the checks' run cases lowered to MIR and verified
make dumptool      # scopedump's own module compiled - the dump tools still check (in the suite)
make evaldiff      # the corpus, std's tests and the checks' run cases interpreted, compared with the built runs
```

The `*diff` targets build `build/compiler_tools_dump` first. `make verify` and `make quick` run tokdiff, astdiff,
namesdiff, layoutdiff, fmtdiff, drvdiff and dumptool beside the tests, with the compiler `make bootstrap` installs
(`OLANG ?= build/olang`).

## Platforms (SPEC B12-B12d)

```
OLANG_CLANG=clang-20 make quick    # the suite with another LLVM (18, 19 and 20 all pass it)
make cross                         # corpus, std and checks cases built for aarch64, run under qemu-user
make android-test                  # the same tests built for Android with the NDK (ANDROID_NDK_HOME), under qemu
make android-apk                   # the sample app examples/android as an APK (docs/android.md)
make windows-test                  # the same tests built for Windows with mingw-w64, under Wine (docs/windows.md)
make windows-example               # examples/windows built, and its -check run under Wine on a virtual display
make release                       # build/release/olang-VERSION-ARCH-linux.tar.xz with clang bundled, then releasetest
```

`make cross` needs clang 19 or newer (LLVM 18 cannot build the runtime's BF16 code for AArch64), the cross C library
and qemu-user - on Ubuntu 24.04: `apt-get install clang-20 lld-20 libclang-rt-20-dev libc6-dev-arm64-cross
libgcc-13-dev-arm64-cross gcc-aarch64-linux-gnu qemu-user-static` (`CROSS_TARGET` names another triple,
`OLANG_EMULATOR` another emulator, `OLANG_SYSROOT` another C library). `make release` bundles `RELEASE_LLVM`'s clang
(default `/usr/lib/llvm-20`, else 19); docs/install.md is the release's README.
