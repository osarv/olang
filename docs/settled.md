# Settled decisions

The current-state design record of olang, one entry per area, read on demand (CLAUDE.md indexes it). Moved verbatim from CLAUDE.md's "Settled decisions" section on 2026-11-08 to keep the text every session loads small. New and revised entries go here.

The current state only, one entry per area, naming its rules (the spec is `SPEC.md`). Why each holds, what was tried
and reverted, the measurements and the bugs found on the way are in `HISTORY.md`; the entries this file held before
2026-10-17 that carried something HISTORY did not are copied there verbatim ("From CLAUDE.md's settled decisions,
moved 2026-10-17"). "(the user's call)" marks a decision the user made; the rest are mine within their direction.

### Syntax and statements

- **Statements end at a line break (L18), never `;`** (a `;` is one error). A `}` ends the statement before it (L20),
  so any block may be one line. Outside brackets a line starting with `if` starts a statement (L18b). Braces kept over
  indentation (the user's call, 2026-10-17, QN).
- **One listing rule (QY, L18a, the user's call 2026-10-17).** Everywhere a list appears (parameters, arguments,
  results, error sets, enum cases, constructor fields, type arguments, array literals, indexes, case alternatives,
  catch items) items on one line are separated by `,`, items on different lines by the line break; a comma before a
  line break or before the closing bracket is an error. `+` is gone from error sets and catch items (`? io.Error,
  ParseError`). A function type's or lambda's error set is one item or parenthesized. `x, y I64` (D12b) is unchanged.
- **`fn` is the function keyword (D7, the user's call).** Retired spellings (`func`, `while`, `&&`, `||`, `!`,
  `choice`, `+` on arrays, lowercase primitives) are simply unknown - their diagnostics were removed at the user's
  request.
- **Comments: `#` to the line's end, `## ... ##` a block (L4/L4a, the user's call).**
- **One-line bodies (S1b, the user's decision 2026-10-24).** `if x < 0: return 0`, `for x in xs: total += x`,
  `else: count++`: `:` and one simple statement (assignment, call, increment, `return`, `break`, `continue`, `error`,
  `unreachable`, `assert`, `spawn`) on the colon's line; a declaration, `if`, loop, `match`, `join`, `defer` or block
  there is an error naming the block form. `else`/`catch` may begin the next line. Not for the forever `for` or a `do`
  loop. **A lambda's body too (D16, the user's decision 2026-10-24):** `xs.Count(fn(x): return x > 3)`. **A catch
  clause's too (R11, 2026-11-16):** `try f() catch NotBuilt e: why = $e.why`, no default after it; its line's end ends
  the statement the try is in.
  **A top-level branch too (B9, the user's call 2026-11-16):** `if Debug: import "std/os"`, `else: Limit I64 = 2` - one
  declaration on the colon's line, the module's (a top-level branch is no scope); more is an error naming the braces.
  **Every block of statements too (the user's rule 2026-11-16: "any place where we can have {} should take :"):**
  `fn twice(x I64) I64: return 2 * x`, `test "t": assert f()`, `for: step()`, `do: n++ for n < 3` (its `for` on the
  same line), `join: spawn work()`, `defer: f.Close()`, `errdefer: ...`, a constructor's (its statement may be a field,
  `type Meters struct(v F64): V F64 = v`) and a destructor's. Lists that are no statements (enum cases, trait methods,
  extern blocks, a match's clauses) say "this takes a block here, not a one-line body: write { }".
- **The command line is words (B1, the user's call 2026-10-17, reversing one-character flags).** Modes `build compile
  test run format explain help doc lsp mcp fix bindgen profile`; options `-output -debug -race -sanitize -target
  -define -update -check -quick -checked -html -library -memory -fuzz -fuzztime -caps -asm -ir -bench`, each checked against
  the modes it applies to; old flags are gone. A word that is no mode is answered with the mode it misspells or
  shortens (`'fmt' is not a mode - did you mean 'format'?`), never taken as a second spelling of it.
- **`-quick` (B2g, the user's call 2026-10-24).** `-O2` without link-time optimization; an error beside `-debug` or
  `-race`. The default stays `-O3` + LTO (B2c).
- **`build -llvm DIR` (B27, 2026-12-23).** Writes the LLVM IR of every object of a program, unoptimized, and
  `sources.txt`, the SHA-256 of every file it was made from (modules, embeds, C headers), and compiles nothing. For a
  tool that checks a program by its IR and must know which source it is of. A directory with IR in it is refused.
- **`olang graph` (B29, 2026-12-28).** For agents and simple static analysis: a tree's definitions as nodes, `calls`,
  `uses`, `type` and `member` edges; `find`, `show`, `callers`, `calls`, `outline`, `path`, `impact`, `unused`, `export`.
  Read from tokens, not the checked program, so it answers for code that does not check; a guessed edge is marked `?` and
  drawn only to a method in the same file or one imported. Nothing is cached, so an answer is never stale.
- **The graph core is `std/digraph` (2026-12-31).** `olang graph` and the typed-network engine (oagent `graph/`)
  stand on one directed-graph shape (add, out, in, walk, chain), so a fault in a walk is fixed once for both (the
  user's call).
- **`olang prove` (B30, the user, 2026-12-29).** Starts Eldprov, found on PATH, with the words after it (`check` where there
  are none). olang holds nothing of how a promise is proved: Eldprov is a product of its own and reads the program through
  B27 and B28. olang's own prover (`docs/prover.md`) stays dropped. `compiler/prove.olang`.
- **`build -mir DIR` (B28, 2026-12-23).** Writes what each function does, step by step (mir.Fn's own lists as `$` renders
  them), with the types, globals and C functions they name, before early freeing (after it with `-free early` written out,
  2026-12-24), and `sources.txt` as B27's. For a tool
  that reads the program apart from the compiler's code (Eldprov's second checker). `compiler/mirtext.olang`.
- **`explain FILE NAME` (B11b, the user's call 2026-10-24).** Prints one top-level item of FILE as the compiler sees it
  once the program checks: a function's signature with an inferred error set written out and its scope obligations
  (`# scopes: a outlives b`), a generic's instances, a type's constructor, fields and methods, an enum's cases, a
  global's type and baked value. `Type.Method` names a method. `-target`, `-define`, `-update` apply.
- **Effects, needs and "not a value"; `explain -caps` (B11b, B11c, QBP 6, QBP 11, A2.3, B1.2, the user's "build it"
  2026-10-27 and "if it doesn't cost compile time" 2026-10-31; built 2026-10-31).** explain, doc and hover print
  `# effects: ...`, `# T needs: ...` and `# not a value: why` under functions; `olang explain -caps FILE` lists per
  module the capabilities (files, network, processes, environment, threads, C) its code may reach.
- **`# fits:`, twins, and the promise words in the tools (B11b, B15, B21, fnvalues round 11, 2026-11-10).** Under a
  function that can be a value, explain (so doc, hover and `mcp`) prints `# fits: fn&(a mut N&, b N&) noalloc ... keeps b in
  a` - the tightest function type it is a value of: the effect words its body breaks none of, then its relations
  (`borrows x`, `keeps x in y`); `# as a value` is folded into it (a trailing note), `# not a value` stays for a method,
  an extern, a generic and a per-length function. A function with twins lists them: `# followed for: f = 'link', at
  FILE:L:C`. Clones are decided only while the root's object is written, so explain does not list them. Completion
  offers the parameters of the signature being written after `keeps`, `borrows` and `in`. `olang api` compares a
  function's `fits` words (an effect word lost or a relation gained breaks) and the words of function types in a
  signature by polarity (parameter: a restricting word gained or a `keeps` lost breaks; result: the reverse); a
  declared function type's or a field's words changing is breaking either way. `make consistency` checks that every
  effect word has its fact in `Fact.Named` and its rows in SPEC's T21c and G42 tables.
- **The busy indicator (B25, the user's request 2026-11-15: "Wherever we wait on something those dots should be there").**
  On a terminal's standard error, after a 300 ms wait, six dots (three columns by two rows, braille `U+2806` each, the middle rows so they sit centred like `:::`) with
  the gap going clockwise, beside `compiling`/`linking`/`fetching X`/`running`; erased before any other output.
  `compiler/spin.olang`; `OLANG_SPINNER=0` turns it off; the seed's clang loop in the makefile draws the same frames.
- **`explain -asm FILE NAME` and `explain -ir FILE NAME` (B11d, QBP 7, the user's "build it" 2026-10-27; built
  2026-11-07).** A function's machine code or optimized LLVM IR as build compiles it, headed by source lines with
  LLVM's optimization remarks.
- **`olang api OLD NEW PATH` (B21, QBP 15/B1.6, the user's "do it" 2026-10-31; built 2026-10-31).** Compares the
  exported items of two versions (commits or directories): `breaking` or `ok` rows; status 1 where something breaks.
  Breaking: removed names, changed signatures, grown error sets, added enum cases, error words or trait methods.
- **Doc comments (L4b) and `olang doc` (B14).** Go's rule, no new syntax: the `#` lines directly above a declaration,
  member or global are its documentation (a member or global with none takes its trailing comment); a module's is the
  comment lines its file begins with. `olang doc FILE [NAME]` prints them with explain's signatures; `doc -html DIR
  [FILE...]` writes static HTML. Exported items only.
- **Deprecation is a doc-comment convention, read by tools only (L4b, QCW, the user's "add deprecation only as a
  comment and kind of surrounding tools thing. It should not break the compiler", 2026-11-07; built 2026-11-07).** A
  doc-comment paragraph beginning `Deprecated:` is marked by `olang doc`, the language server and `olang api` (a
  non-breaking row); the compiler gives it no meaning. Removing between versions stays the main way.
- **`olang serve lsp|mcp|jupyter`, notebooks run by `run` (B1, B15, B16, B23, B24; the user's call, 2026-11-16: "Yes, I
  want a serve LSP, MCP, Jupyter with notebooks run by run").** The three servers are one mode word, `serve`, and the
  protocol: `olang serve lsp`, `olang serve mcp`, `olang serve jupyter CONNECTION_FILE` (`-install` writes a kernel spec
  running `serve jupyter {connection_file}`). A notebook runs as a file does: `olang run X.ipynb` (`-output`, `-continue`)
  or scripting mode's `olang X.ipynb`, written back in place. The modes `lsp`, `mcp`, `jupyter` and `notebook` are gone
  with no alias (principle 4); `help serve` lists the servers, `help serve lsp` one server's options.
- **`olang lsp` (B15) and `olang mcp` (B16) - now `serve lsp`/`serve mcp`, 2026-10-24 (the user: "we need this, both for MCP and neovim
  integration").** LSP over stdio (diagnostics, hover, definition, symbols, completion, formatting); MCP over stdio
  (`check`, `explain`, `doc`, `format`, `test`). Unused names (D3b, M5a) are sent as warnings (severity 2), every other rule as an error (2026-11-15). Completion after `x.` works on an unfinished line, through field chains, with supplied methods and trait defaults; the Neovim plugin turns on Neovim 0.11's own completion (`vim.lsp.completion`, autotrigger on `.`) unless nvim-cmp or blink.cmp is loaded (2026-11-16). The Neovim plugin and notes are `editors/`.
- **A file is built and run (B3g; merged with `interpret`, the user 2026-11-15: "merge them. we dont need to reach the
  interpreter from CLI its more an internal compilation thing after all. make olang FILE not create a build directory and
  then olang run FILE builds and runs").** `olang [options] f.olang args...` builds as `build` does by default (unchecked,
  -O3, LTO - reversing 2026-11-13's -quick; `-quick` and `-checked` are options, as of build, compile, run, the prompt and the
  kernel) into `$XDG_CACHE_HOME/olang/run` (objects reused, B3i; nothing in the working directory; kept within 1 GiB, the
  oldest files going first; a program is linked aside and renamed into place, so runs side by side never start a
  half-written one, 2027-01-02), unread locals and unused imports warnings (D3b/M5a), then runs it (its status,
  `#!/usr/bin/env olang` scripts). **`olang run f.olang args...`** builds exactly as `build` does, into `build/`, `-output`
  (B3h) allowed, and runs it. The `interpret` mode and `-evaluate` are gone from the command line (B3e).
- **`olang format [-check]` (B13)** rewrites files in one gofmt-style layout, no options; only whitespace changes.
- **The bitwise operators bind tighter than the comparisons (E5, mine 2026-10-24).** `x & 1 == 0` is `(x & 1) == 0`:
  `| ^ &` sit between the comparisons and the shifts.
- **`**`, the power (E5a, QCG, the user's "Yes add the operator", 2026-10-31; built 2026-10-31).** `a ** b` calls the
  type's `Pow` (E31), tighter than the prefix operators and to the right (`-x ** 2` is `-(x ** 2)`), `**=` with it,
  lane by lane on arrays. A type with no `Pow` is an error naming it.
- **Logic is in words: `and`/`or`/`not`/`xor` (E7/E7a, the user's design).** `and`/`or` short-circuit; `not` binds
  looser than comparisons. No compound logic assignments. Comparisons stay symbols `== != < <= > >=` (the user's call
  2026-11-05, QCT, word forms declined).
- **One loop keyword, `for` (S9, S9a, the user's direction).** `for { }`, `for cond { }`, three clauses, `for x in e`,
  `for i, x in e`, `do { } for cond`. `for ... in` walks an array, a type with `RunFrom`, a type's own `Iter()`/`Next()`,
  else `At`+`Len` (S9d), in that order. **A loop's name is the element's value (S9a, S9g; the user's call, 2026-11-23, reversing 2026-11-21's references: "what we get from iterating over an array is exactly what that array contains ... like in C, an array of pointers, you get the pointer as a value ... if you want to update the entire array slot, you need to index the array")**: a struct or row element held by value is a copy - a snapshot taken when the turn begins, even where a reference the element holds writes the very slot - over any array, `ViewMut()` and `mut` parameters included; the slot or its fields are written as `a[i] = ...`, `a[i].f = ...`. A reference element is the reference, and a reference inside a by-value element keeps its meaning (`x.ref.f = 7` writes the referent). A unique element is a read-only reference where the array holds it (T13b; mine, 2026-11-23). Reading in place is the optimizer's, never a meaning. A store to a loop name, or into what it holds by value, that no later mention in the turn reads (in written order; any mention inside a loop around it, or in deferred code, a task, join clauses or a lambda counts) is an error (S9g, `LostLoopWrite`), whose help names `a[i]`/`a[i].f`. `range end` / `range s, e` / `range s, e, step` counts
  upward only (S9b; the user's call, confirmed 2026-11-16: "keep it upward only"). `for x in try c { } catch ...` covers the loop's own calls (S9e). A for-in's names are new (D3a).
  **An iterable whose values hold writable references (S9c, T25c; mine, 2026-11-23, wt-mapiter)** is walked as an
  array of them: by its `IterMut()` where reached writably (writable copies), by its `IterRef()` otherwise (a read-only
  reference to each, `x` its value as a read-only copy, writes through it refused); `Map` has both, and `ValuesMut()`.
  No labeled `break`/`continue` (the user's call, 2026-10-08).
- **An expression statement must do something (S3):** a call or an increment. `++`/`--` are statements only (S3a, the
  user's call). A bare `{ }` is a scope (S1a). **A call statement giving a value that does nothing else is an error
  (2026-10-26, the user's yes to docs/survey2.md's nodiscard replacement)**; a call giving nothing, a fallible call and
  a generic's body are never judged.
- **Every local is read and every import used (D3b, M5a, 2026-10-26, the user: "extend this to unused variables
  too").** A read is any appearance but as an assignment target (Go's rule); a place never read is written `_`.
  Exempt: parameters, constructor fields, catch names, destructor-typed locals, names in branches the build leaves out.
  Said only of a program with no other error. **Running a file, both are warnings (`warning[D3b]: ...` on the
  standard error) and the program runs (B3e, 2026-11-13, the user's ease items)**; the evaluator's `test` keeps them errors.
- **Assignment (S4, S4a, S4c, S4d).** Left to right: the target's place, then the value; a compound place is evaluated
  once. Assignment to a reference writes what it names (S4a); `~` links it (S4f). Parallel assignment `a, b = b, a`
  (and `a, b ~ x, y`, links) evaluates every value first;
  `a, b := 1, 2` and `x, y I32` declare several names (S4c/D12b, the user's call); `x[i] = v` on a type declaring
  `SetAt` stores through it. An assigned value borrowing storage within the place takes its old value as a copy (S4d). A store to a parameter or receiver - linking a reference one, or into a value one's copy - that
  nothing in the body reads after it is an error (S4e, `LostParamWrite`, S9g's walk over the body): `out ~ Box.Make(3)` on
  a `mut Box&` never wrote the caller's value; write through it (`out = ...`, its fields), or return the new value. Once a reference parameter is
  linked to storage the callee gives a value (`p ~ P()`) on every path, a write through it (`p.A = 5`, `p.A.B = 1`)
  is a store too, lost unless `p` is read after it; `p ~ q`, a conditional link, or a loop linking elsewhere keep it.
  A reference parameter or receiver linked to storage the callee gives a value (E12c: a constructor call, a literal,
  a call returning a value) is an error whatever reads follow (S4e, `FreshParamRepoint`): `if not ok: p ~ S(..)` then
  a read left the caller with the old value. A link to existing storage (`p ~ q`, `p ~ p.next!`, a call returning a
  reference) is a cursor and stays; loop names (S9g) keep the read-after rule.
- **Links and contents: `~`, `:~`, `is` (S4a, S4f, E10, E10c, E10d, the user's decision 2026-11-26: "Let's do the
  tilde"; supersedes the ledger's `p.Replace`).** Values: `a = b` assigns contents - through a reference too, writing the
  whole referent and ending the old value as a store does (a `?&` only where a test says it is not null, else
  `WriteThroughNull`) - and `a := b` defines a value (of a reference to existing storage, a copy of what it names; a
  unique or generational one stays a reference, T13b/T13d). References: `r ~ x` links `r` to `x` (a variable, a field,
  what a reference names; never to a reference itself; a new value is built where `r` is held - the user's call
  2026-11-26, "both r ~ and r :~ should be fine"), `r :~ x` declares a reference local (writable where `x` may be
  written; a new value is held by the declaring block as `r := x` would hold it, `r` a writable reference to it - the
  same call), `r ~ null` unlinks a `?&`. `==`/`!=` compare contents, through references too (a null equal only
  to a null; a reference held inside a value, to a type with no `Eq`, by identity - so back links and cycles end the
  walk, mine); `==` on two `any` is refused naming `is`; function values compare by identity. `a is b` / `a is not b`
  test one object, never calling `Eq`; `x is null` / `x is not null` the null test, `x is null` refused naming it. `is`
  binds as `==`. In a generic body, what a type argument stands for is a value of the body: `=` and `~` both store it,
  `:=` and `:~` both declare it, `==` compares a reference argument by identity (mine: one body, one meaning for every
  `T`). Parallel and destructuring `=` write through reference targets as `=` does; `a, b := ...` takes each part as it
  is. **Migrating old code:** `olang fix` rewrites `x is null` (an error now) as `x is null`; the links, the reference
  locals and the identity tests need the checker's types under the old meanings - run `tools/assign_migrate` built from
  olang 2f797cb98..a6d97410b (wt-assign's stage 1) over the repository, as stage 2 did here (HISTORY "links and
  contents").
- **Every path of a function with a result must return (D10a)** - structural, loops never count, `for { }` with no
  `break` of its own leaves, a leaving `join` and a `noreturn` call count. `unreachable` is checked, never assumed
  (S16d), and behaves as a failed assert. `os.Exit(code)` for any status (B5b).
- **`unreachable "why"` (S16d, mine 2026-10-24).** An optional message, any text expression, evaluated only where
  reached. **As a value (S16e, survey2 item 6, the user's yes 2026-10-27; built 2026-10-31)**: `d := t[k] if k in t
  else unreachable "checked above"` wherever a value of any type is expected; `:=` from it is an error.
- **A test passes by ending, fails by what fails (S15/S16, QU, the user's design 2026-10-17).** A test passes by
  reaching its end or a bare `return` (deferred code runs); it fails by a failed assert or check, `unreachable`, a `!`,
  or an error leaving its body. `done`, `fail` and `abort` are gone.
- **`noreturn` (D8e, QU, the user's design).** `fn Exit(code I32) noreturn`, `fn(I32) noreturn`: the body never
  returns (no `?`); a call leaves for D10a and fits where a value of any type is expected. Not a type: no variable,
  parameter or type argument is `noreturn`, and `:=` from one is an error. Lambdas, constructors, operator methods
  and `main` may not be `noreturn`; `extern fn` may (X1); a trait method is met only by a noreturn method (T31).
- **The error return trace (S18d, decided by the coordinator for the user).** Test and `-d` builds keep each thread's
  last 32 places an error went; printed after an error ends a test, escapes `main`, or reaches a `!`. Other builds
  print `(build with -debug to see where it came from)`.
- **`assert cond[, message]` is a statement (S17/S18, the user's call for the message).** Outside `test` a failure
  ends the program; in a test it fails that test. Every failed check prints `FILE:LINE:` and what failed (S18a).
- **No core dump by default (S18, E35, B6, 2026-11-16, the user's call: "there is gonna be a lot of failing with !
  whilst developing"; "Exclamation mark doesn't necessarily mean that something broke").** A failure ending the
  program never calls abort(): it prints its message and trace, os.OnCrash's message, then `_exit` - status 2 for a bug
  (failed assert, `unreachable`, a null reached, a guaranteed check), status 1 for an error a `!` took, as one escaping
  `main`; a task ending the program by what ended it. `OLANG_CORE=1` at startup restores SIGABRT and a core; the end is
  the runtime's `__olang_failure_end`. Interpret ends alike. Real crashes keep their signals. And the O29 slot range is
  `MADV_DONTDUMP`, each slot `MADV_DODUMP` as it is carved, so a core holds only what is used.
- **A top-level `assert cond[, message]` (S17a, docs/survey2.md 2.6, the user's "Yes" 2026-10-26).** A declaration
  decided while compiling and never run: false, aborting or undecidable is a compile error, true emits nothing.
- **`Place.Here` (E40, D8a, docs/survey2.md 2.2, the user's "Yes do that" 2026-10-26).** The prelude's `Place(File
  String&, Line I64, Column I64)`, `$p` `FILE:LINE:COLUMN`; `Place.Here` is the place it is written, and in a
  parameter's default the place of the call leaving the argument off. No keyword. D3a reserves prelude names.
- **`become f(x)` (S21, docs/survey2.md 2.3, the user's "Build it now" 2026-10-26).** A guaranteed tail call. Only a
  call of a function or method declared with `fn`, in one (never main, export fn, lambda, generator, test,
  constructor or destructor), with one signature and error set; nothing passed through memory; not in deferred code,
  a message, a task clause or a join. Its errors are the function's own, so no `try`. **The tail scope (the user's
  "Yes, do A" 2026-11-08, docs/refusals.md R5; built 2026-11-08)**: what a step makes and hands on, and a destructor
  value in a block the become closes, is built in a hidden scope bound by the chain's first ordinary call where its
  result lands and passed down unchanged (the result scope, or a `RoleTail` one) - memory as `return`'s, constant stack,
  `-memory` names each site; a by-value parameter holding a destructor value must be handed on.
- **`defer` is block-scoped (S19, the user's decision).** Last registered first, on every way out but the
  process-ending ones; deferred code runs before a join's wait and before the scope closes; it may not leave. One
  spelling (2026-11-16): `defer { }` or the one-line body `defer: stmt`; the bare `defer stmt` is refused (BareDefer).
- **`errdefer` (S19e, the user's decision 2026-10-18).** `errdefer: stmt` / `errdefer { }` (the bare form refused, as S19's): deferred code run only
  when an error leaves the block outward; one list with `defer`. None pending around a `yield` (S20).
- **`match` (S12-S13f).** Several values per case, guards (`case P if c`), nested patterns, literals in payload
  positions, `case _` (alone, last); exhaustiveness (S13a). `match T` dispatches on a type variable (G15). **`case _`
  is the one catch-all, `case P: v` the value form (S12, S12b, S13f; the user's QBQ "case _ is the best" and QBR "Ye
  agree", 2026-10-27)**: `nomatch` and `=>` are gone; a value match gives each clause's value on its `:`'s line (a
  clause may instead leave by one statement); a statement match's clause is a block or `case P: stmt`. A guard's test
  narrows in its clause (S13e, QBP 1, the user's yes).
- **Array patterns (S13h, QBP 10, the user's "Do it" and the rest spelled `...`, 2026-10-31).** `case
  Array<String&>["test", file, ...words]`: a literal compares an element, a name binds one, `...name` binds the rest
  as a slice, a bare `...` skips it, no `...` is the exact length; items after the rest count from the end. With no
  type in front (`case ["test", f]`) it takes the subject's (the user, 2026-11-13); a type written is the literal making
  the subject (QBU). Arrays, text and At+Len types.
- **Struct patterns by field name; payload fields by name too (S13i, S13b, the user's decision 2026-11-07: "structs
  by name, arrays by position, and enums by both").** `case Point(x = 0, y)`: a struct's parentheses list FIELDS,
  never constructor parameters, and nothing runs; `name = p` matches a field, a bare `name` binds it, unmentioned
  fields are ignored, only readable fields (M6a); no item by position. An enum case's payload by position, then by
  name (`Shape.Rect(w, h = 0)`). A struct is one constructor for exhaustiveness. A struct matched by a constructor's
  value (`case Point(1, 2)`) is gone.
- **Expressions read as words (E28-E30, E32, the user's designs).** `a if c else b`; `x in c`/`x not in c` call
  `Has`/`Contains`; comparison chains for `< <= > >=` only; `x as E.Case` gives the payload (fails with
  `CaseError.WrongCase`, so `try e as C` or `(e as C)!`).
- **The null test is `is null` (E10c, the user's decision 2026-11-26, 12:40 CET: an existence check is about whether
  there is something to reference, so it belongs with `is`; reversing the `is null` of 2026-11-15, which had reversed
  the `is null` of 2026-10-24).** `x is null` / `x is not null` (the literal on either side) is whether a `?&`
  reference, a function value or an error value holds none; it never calls `Eq` (mine). On an operand that cannot be
  null, and `null is null`, it is an error; narrowing keys on it as on any test (the parser makes it the same tree as a
  comparison with the null literal, mine). `is` is a keyword again. Until stage 2 `x is null` is the same test; then it
  is refused with a hint. `tools/nulltest_migrate` is out of `olang fix`'s table (it would undo today's form);
  `tools/assign_migrate` rewrites `is null`.
- **Case tests and narrowing (E32, S8d, the user's decision 2026-10-24: "I want == always. It generalizes better into
  the payload case").** `e == Shape.Circle` tests the case, `e == Shape.Circle(3.0)` compares its payload, `_` matches
  any part. After a case test a local or parameter is narrowed so `e.r` reads the payload field; a field read where
  nothing narrows is S8d's error. **One narrowing walk (2026-10-26, the user's "Do narrowing")** serves case, null and
  error-value tests: `and`/`or`/`not`, conditionals, after an assert, loops on the test; a narrowing holds until a
  statement assigns the local. **Field paths narrow too (S8d, the user's "yes this is normal narrowing rules",
  2026-11-15)**: `x.f`, `x.f.g` (x a local or parameter, each step a field) narrow as a local does, until an assignment
  to the path or a prefix, or any call (or `yield`) after the test - a call's arguments are read before it; a call in
  an `if`'s block is none in its `else`; a path narrowed before a loop that calls is not known inside it (an error);
  weak fields never narrow; `x.f!` stays allowed.
- **Comprehensions `[e for x in c if p]` (E27, the user's design)** - the type in front optional as for any literal
  (the user, 2026-11-13), brackets; `[k: v for ...]` makes entries; an array's reserved up front from a known length,
  else 100 and doubling (the user's numbers).
- **The type before a literal's `[` is the type it makes; `FromIter` builds the rest (E19-E21, E27, S13h, D19, QBU and
  QBW, the user's decisions 2026-10-27: "type in front for sure", "do only fromIter"; built 2026-11-07).**
  `Array<I64>[1, 2]`, `Vec<I64>[1, 2]`, `set.Set<I64>[1, 2]`, `Map<String, I64>["a": 1]`, `C[]` empty; a comprehension
  alike. An `Array<T>` is laid out as before; any other type is `C.FromIter(walk)`, the one protocol (D19), its errors
  the literal's; the walk is the literal's array's `Iter()`, or `IterMut()` (an `ArrayIterMut`, 2026-11-23, mine) where
  the element holds a writable reference (T25c). The prelude and std collections declare one. **`$` renders the literal making it (E11a)**. No trait
  requires FromIter. A primitive, reference or struct with no FromIter in front is an error naming `Array<T>[...]`.
- **Literals without the type in front (E19, E20, E20a, the user, 2026-11-13, partly reversing QBU's "type in front";
  constructors keep their names).** One rule for every literal form, as a number literal adapts (T6/T6a): `[a, b]`,
  `[k: v]`, `[]`, `[:]`, a comprehension, a nested literal make the type expected where they stand (declaration,
  argument, result, field, assignment, element, a reference's referent lent); with nothing expected their own (E20):
  `Array<T>` of the first non-literal item's type, else the literals' one own type (numbers meet at the widest; `[3, 'h']` is an error naming `Array<Char>[...]`, 2026-11-14), `Map<K, V>` for entries; `[]`/`[:]`/all
  `null` with nothing expected are errors naming the type to write. Mine: a bare literal argument of a generic binds
  after the others (E20a), made of its parameter where they bound it whole, else its own type binding it (`Vec<T>` left
  open is not inferred). The type in front stays allowed everywhere.
- **Nested literals (E21, the user's "yes, do them" 2026-11-13, for ML; built 2026-11-13).** A bracketed item of a
  literal is a literal of the element the outer one takes: `Array<Array<F32>>[[1, 2], [3, 4]]`, `Vec<Vec<I64>>[[1],
  [2, 3]]`, `Matrix[[1, 2], [3, 4]]` (each row the element its FromIter walks, e.g. `Array<F64>`). Mine: rows for a
  FromIter are each the element type itself (no shared layout); a reference element makes its referent, lent (E19,
  2026-11-13; it was an error).
- **Error words, enum cases and constructor fields follow the listing rule (T17/T19/C2, QY):** commas on a line, line
  breaks between lines; a named set's members are on its line (T19a).
- **Keywords as names (L9/L9a):** any keyword names a method after a receiver or `.`; statement-like and non-value
  keywords may name fields. `_` discards and is never a name. **One tier of keywords (L9, the user's decision
  2026-11-08, docs/fnvalues.md section 5; built 2026-11-08):** `any`, `unique`, `immut`, `packed`, `commutes` (once
  "words of one place", L9b/L9c, now gaps) and the promise words later rounds give meaning to - `returns`, `noalloc`,
  `noblock`, `nospawn`, `norecurse`, `noextern`, `pure`, `keeps`, `borrows`, `noborrow` - are ordinary reserved
  words; each may name a field or a method (L9a) and nothing else. `tools/keyword_rename.olang` (in `olang fix`)
  appends `_` to other people's names spelled like one.
- **Numeric literals (L10-L12b).** `_` only between digits; a decimal above `I64`'s max is `U64`, beyond 128 bits an
  error; a hex/binary pattern adapting to an unsigned type is its bits (L10a); a float literal beyond its target's
  range is an error (L12b). Escapes include `\0` and `\r`; a literal never crosses its line (L13).
- **UTF-8 in comments and literals (L1, L13, B11; mine, 2026-11-23, for natural language).** Source is UTF-8 text:
  a comment, a string literal and raw text may hold any character (`"hej på dig"`), a literal being its UTF-8 bytes
  (`Len` counts bytes); the scanner checks it is well-formed (no lone or overlong bytes, no surrogate, nothing past
  `10FFFF`) and reports one L1 error per comment or literal otherwise. Names and code stay ASCII. A `Char` is one byte,
  so `'å'` is an L13 error naming `"å"`. A diagnostic's column counts bytes (as editors' error lists do), its caret
  characters; `fmt` aligns trailing comments by characters; the language server counts UTF-16 units or UTF-8 bytes.
- **Text literals by number, and raw text (L13-L15, L14a, the user's decision 2026-10-24: "add all if they are
  standard").** `\x41` (a byte), `\u{1F600}` (a code point, UTF-8). `"""` is the one raw form: no escapes, one line or
  several; across lines the opening `"""` ends its line, the closing one stands alone and its indentation is removed
  from every line (Swift's rules).
- **Text is joined with `+`; `$x` renders any value (E11a/E11b; `+` the user's decision 2026-11-15: "remove adjacency
  and add +", reversing the join by adjacency).** `"n = " + $n + "\n"`: `+` with a String on either side is the
  prelude's `String.Plus` (generics, traits, `s += t` and the evaluator see it), a non-String operand an error naming
  `$x`, an `Array<Char>` beside a String one naming `String(chars)`. A chain however grouped is one join (every piece
  measured, one allocation, as the adjacency join was); literals alone are one literal. `$` binds tighter than `+`.
  Values render as source writes them; floats shortest round-trip; a type's `Str()` overrides (E11c, the user's call)
  and is called exactly once per rendering. `tools/textjoin_migrate.olang` rewrites old joins. `$x (y)` written apart is
  still a call of `x` (E13b); where `x` is no function the error is E11b's at the `(`, naming `$(...)` (2026-11-18).
- **More syntax rules worth knowing.** `catch` may begin a following line (R9b); a join continues onto a new line, as any
  binary expression, after a line ending in `+` or inside parentheses (E11b, L18); a shift of a literal by a value takes its target's type (E8b) and a literal shift is
  computed exactly (E4a); `x := 1 + 2` is an `I64`. A one-line declaration of several names shares one type (D12b).
- **Removed spellings, for anyone tempted to bring them back:** struct literals `T{...}` and field-list structs (T13);
  `T[]`/`T[N]`/`T[expr]` arrays and 2-D arrays (`Array<T>`); `len(a)` (`a.Len()`); scope names `&s` and scope
  declarations; UFCS method calls (M19); `same(a, b)` and the `atomicLoad`-style builtins; `compif` (B9); `while`
  (S9); `is` as `x is E.Case` (`a is b` identity and `x is null` came back 2026-11-26, "links and contents"); the helpers `Any`/`All` (`Some`/`Every`); a `size()` builtin;
  an `Iterable` interface (T35b: `xs.Iter()`); labeled break; interface switch dispatch (dropped by the user, "it gains
  very little and causes a lot of problems"); Str purity (E11c); `done`, `fail`, `abort` (QU); `own` and `take`
  (`docs/memory.md` round 3); `Array<T, N>`, constant type parameters `<N I64>` and `x as Array<T, N>&` views (QP1-
  QP4); `checked`, `CheckError` and the `Checked...` forms (`try a.Get(i)`, `x.Narrow<T>()`, `std/arith`); contracts
  (the bracketed block after the parameters, its guarantees, named results and `fits`: D17 reads requirements off the
  body); `error IoError { ... }` declarations (`type IoError error { ... }`, T19);
  `nomatch` and `=>` (QBQ/QBR); `Clone` (E31d: `Copy()`); text joined by adjacency (`"n = " $n`, E11b: `+`).

### Types

- **Numeric primitives `I8 I16 I32 I64 U8 U16 U32 U64 F16 BF16 F32 F64`, and `Bool` (T4/T5, the user's call).** F8
  (`F8E4M3`, `F8E5M2`, saturating, IEEE equality - the user's calls) and complex `C16 C32 C64` (the user's names) are
  prelude structs.
- **Integers of every width, `I1`-`I128` and `U1`-`U128` (T4a, docs/ideas.md #5, the user's decision 2026-10-18).**
  Ordinary members: wrapping at the width, the T6b lattice, literals adapting (up to 128 bits, E4a), `T.Max`/`Min`,
  `std/arith`, `Narrow`, `$`, `Hash`, `Format`, `T.Parse`, E37's bit operations. Storage is the next of 1, 2, 4, 8, 16
  bytes. A declared type may not be named `I2` (it is one now). Widths stay primitive (the user, 2026-11-08: a width is representation and layout - packed fields, C `_BitInt`, FPGAs - while wrapping, `arith.Checked` and `arith.Saturating` are behaviour, in std).
- **A literal's own type: an integer is `I64`, a float `F64` (T6a, the user's calls, 2026-10-08/10).** A literal adapts
  to a typed target (T6); an expression of literals only adapts as one literal, computed exactly (E4a).
- **Numbers widen implicitly toward their base, never narrow (T6b, the user's design).** Wider within a signedness,
  unsigned into strictly wider signed, F16/BF16 -> F32 -> F64; a declared type into its base. Narrowing is written
  (`I32(x)`), unchecked; `try x.Narrow<I32>()` checks it (E26b) - never a per-operation check (the user: "It's not even
  a question").
- **Integer arithmetic wraps (E6c, the user's call, re-confirmed 2026-10-09).** Division by zero and MIN / -1 are
  undefined (E6a); `std/arith` checks: `try arith.Add(a, b)`, `try arith.Checked(a) * b` (E15a), and clamps:
  `arith.Saturating(a) * b` (QCX 7, the user's yes 2026-11-07; built 2026-11-08: LLVM's saturating instructions, lanes vectorize).
- **Value or reference is decided by the `&` marker alone (T11, T25a); references by default declined (QCS, the user
  2026-11-03: "don't do the object thing ... references are always shown with ampersand").** `&` is scope-tagged heap
  indirection, not an address-of: no pointer type, no unary `&`, no reference to a reference, no primitive
  references. Value<->reference conversion is assignability at the outermost level only (E12). Write-through
  assignment was rejected: `x = y` must imply `x == y`.
- **Parameters: `p mut T&` may write the caller's, `p T&` is a read-only shared view, `p T` a value (a copy by
  meaning); globals immutable unless `mut` (QCK, the user 2026-11-01: "Yes, pause it and go back to mut", reversing
  QCC's "`&` on a parameter means it may write").**
- **A guarantee is declared by holding a value (QCE, the user's decision 2026-10-31).** An array of a run-time length
  may be a field, element, payload or type argument by value (T7a relaxed): the container's own, a store copying into
  it; `Map<String, V>` holds its own key text, `Map<String&, V>` shares. A by-value array of any size is copied at the
  call where something could tell (D9h, an optimization with no meaning).
  A value boxed for a reference parameter the callee may keep, in a scope other than the statement's own, is never only read: what it
  views is copied where the reference goes (2026-12-28).
  A value local made from what a reference names (`d := f.data`) is held as a view of it where nothing in its block
  can write it; a mutable global that may be that storage makes only a call that may store into a global (its
  whole-program fact, `D9h NAME`), a destructor run or an atomic store unquiet - no longer every call (2026-11-24,
  wt-fieldborrow: an 8 MB array copied per method call when the program had a `mut` global of the type).
  A view call's copy inside a temporary (`f(l.Ops[0].V)`, the element's copy that `At` hands back) is made where the
  scope pass built the temporary, never where the callee's result would live - the viewed collection's (2026-11-28).
  So too a conditional each of whose arms would be held alone (`src := a if c else b`, of locals or reference
  parameters), and what a body's read-only reference result names where its arguments are held (`a.Bytes()` of a
  reference parameter; lower.heldSrc, heldRefCall) - not copied per loop turn (2026-11-27, wt-condcopy, condviewloop).
  A value result is never handed back as a view of what a `mut` reference names (2026-11-24, wt-vecclear: `taken := a.Outs`
  then `a.Outs.Clear()` returned a view whose elements Clear had ended - typed.ViewWalk.refRoots).
  A held local whose value a store takes as it is (the write-back's `v[i].f = name(t)`, E31b) never holds a view in
  place of the copy (typed.LocalUses.StoredAs, 2026-12-15, writebackview).
  A held value that is a choice among calls giving text or arrays (`name(t) if c else other(t)`, a value match, with
  new or constant arms) is built where its one use puts it, each call's value there (scope.arenaChoice, writebackcond).
  A view is handed back only where nothing changes it before the caller copies: a body with deferred code or a
  destructor to run hands back none (`typed.NothingAfter`, check's settleViews), and a local handed back holding views
  (a constructor's field too) views only by-value parameters holding no reference that the body never writes
  (`typed.StillParams`, Settle's mask, the same for check and lowering); d9hstillret (wt-joinreach).
  A return's view call is handed back as it is whether or not its statement is quiet (lower.retReads): its callers pass
  the viewed argument's scope for the result, so a copy made there lived in the Vec's own region (2026-11-27,
  checks' viewreturns: `for o in v.Iter()` over structs of text grew v's region every pass).
- **Permission is part of a reference's type (T25b/T25c, the user's design; kept 2026-10-31: "knowing whether or not a
  function you pass things into mutates what you passed is valuable", and "globals shouldn't be mut unless you say
  so").** `mut T&` writable, `T&` read-only, at every level, shallow. Locals and parameters are always assignable
  (`mut` before a value type is an error), a field is assignable through a writable instance (C3). Writable converts to
  read-only only at the top. A copy taken from a place reached read-only is read-only (QC).
- **References are never null unless written `?&` (T2c, S8e, E35, the user's decision 2026-10-24).** `Node&` never is
  null, `Node?&` may be; `T&` flows into `T?&`, `T?&` into `T&` only where a test narrows it (locals and parameters,
  S8e), or `x!`, which ends the program with "null reached". A never-null reference has no zero value (D13c). **An
  array may be null where written `?&` (QCI 4, the user's "an array reference that isn't pointing at a valid array
  should be null", 2026-11-01)**: null distinct from empty, the zero of `Array<T>?&`; `null` given a never-null array
  is an error naming `?&`. Nothing is uninitialized: a declaration with no value takes its type's zero value (D13c, the
  user's design); a type whose constructor has effects has none.
- **Arrays: one type, `Array<T>`, a length never written (T7-T7d, QP1-QP4, the user's design 2026-10-01 and
  2026-10-17).** Storage is fixed, laid out in place wherever its length is known where it is made (T7c); inferred,
  never written. Arrays may be passed by value (D9a): a function is compiled once per argument length (G29) only where
  its body decides on the length. A run-time array stored into fixed storage is an error naming a slice (T7d). No 2-D
  arrays (the user's call). `x.Len()` is an `I64` (E23/T10). Rows held in place (T7c, 2026-11-21): a reference
  local `Array<Array<T>>&` given an array of known-length rows (a name, field or slice, not assigned again) takes
  their length, as an instance's parameter does; any other such reference is an error naming T7c (it had read the
  rows as pairs). Rows held in place stored where rows of a run-time length are held (a field, a `Vec` element, a
  mutable global, a local assigned again, which holds its rows' lengths at run time too) are copied in at the store,
  never refused (T7d, 2026-11-22, review8 F2).
- **What a place is reached through runs once (E16a, E31, E31b, E32).** An operator that reads its operand more than once -
  a slice with an end left off, `f()[i] += v` through `At` and `SetAt`, a case compared with its payload - holds what the
  place's calls and computed indices gave first (`oncePlace`, compiler/check.olang; an array's length `ToEnd`, in lowering).
- **Indexing is unchecked, slicing checked once per slice (E16, E16a-E16e).** `a[lo:hi]` is a borrow tagged with the
  base's scope and permission; `try a.Get(i)`, `try a.Set(i, v)`, `try a.SliceOf(lo, hi)` fail with
  `ArrayError.OutOfRange`. An out-of-range index, a wrong `extern` prototype and a data race are the three unchecked
  holes, stated.
- **Checked builds (E16g, the user's decision 2026-11-14; built 2026-11-14).** `test`, `-debug`, the evaluator (`OLANG_EVALUATE`) and any build or run given `-checked` (`build`, `compile`, `test`, `run`, scripting mode, the
  prompt, the kernel; the user, 2026-11-15: "checked and quick as options but not as default") stop, as a failed assert does, on an index, an integer `/` or `%`
  (a zero divisor, the least value by -1) and a shift (amount outside the width) the program wrote, printing
  `FILE:LINE:COLUMN: index out of range` (`division by zero`, `division overflows: the least value by -1`, `shift
  amount outside the width`). Indexes the language makes (for-in walks, comprehensions, lanes, patterns) and lane
  operations' divisions and shifts are never checked. Release builds (`build`, `run`, scripting mode, the prompt and the kernel by default, `-quick`, `-library`)
  are byte-identical to before: no check, no cost. Mine: the column (several per line), a check kind `typed.Check.Debug`
  lowered to a guaranteed check only when the Lowerer is `Checked`, so the evaluator stops with the built text.
  **Release stays unchecked (the user, 2026-11-14: "Keep it unchecked")**, after measuring every index checked in every
  build (docs/checks-measure.md): bench/ 4% slower on average, sorts 40-60%, and the checks moved out of loops did not pay.
- **Proven undefined while compiling is an error (E16h, the user's yes 2026-11-15; built 2026-11-15).** E16's, E6a's
  and E8a's literal checks widened to every integer known while compiling as T7c's lengths are (literal-only
  expressions, immutable globals and build constants that fold, `comptime for` variables - not a by-value array's
  length, which differs per instance and is often guarded): a
  known index outside a known length, a known zero divisor (`/`, `%`, `/=`, `%=`), a known shift amount outside the
  width. And an index by a `for i in range` variable with known bounds (`i`, `i + k`, `k + i`, `i - k`) that some turn
  puts outside, where every turn reaches it (the body's top level, no condition; no break, continue, return, error,
  yield, passed-on try or ending in the body; the variable never assigned). Only the proven: nothing else is checked
  and no run-time check is added. Mine: the rule number, the turn-reaching condition, `x /= 0` now E6a's error too.
  Through locals (2026-11-18, mine): an index, divisor or shift amount reading S8c's fixed locals (an integer declared
  with a value its function never writes, its initializer known so too) is known; any write anywhere - a loop, a
  branch, after the read - makes it unknown, and the error is held until the body is checked (`settleFixed`). Range
  bounds do not read locals.
- **Subscripts by axes, NumPy's (E16f, the user's "yes, do them" 2026-11-13, for ML; built 2026-11-13).** `m[0:2, :]`,
  `m[..., 1]`, `c[0, :, 1:]`: a range (`lo:hi`, either end off, bare `:`) or `...` among the items calls the type's
  `Slice` with one prelude `Axis` per item - `Index(i)`, `Range(lo, hi)` (an end off: 0, `I64.Max`), `Rest`; the
  type decides the meaning (`a.Bounds(n)` helps). Mine: one enum rather than a struct; a Slice of all-`Axis` parameters
  or one `...Axis`, which then takes `x[lo:hi]` as one Axis too; plain `x[i, j]` stays At; an array has one axis (an
  error); a slice result is never stored into (`m[0:2, :] = v` an error unless the type declares a `SetSlice`, E31e).
- **Structures of arrays: `Columns<T>` and `ColumnVec<T>` (T7e, QCS 3 and QCU, the user's decisions 2026-11-06/07:
  "Do the columns solution", "two column types", no computed types).** `Columns<T>` is laid out as one `Array<F>` per
  field of the record `T` (`c.x` is a column, lane operators apply); `ColumnVec<T>` grows like a Vec. T must be a
  record. A column view goes stale on growth as a Vec's does; `c[i]` reads/writes a row.
- **Lane operators (E39, docs/ideas.md #4, the user's decision 2026-10-18).** An array's operators work lane by lane
  (`a * b + c`, `x * 2.0`, `-a`, `and`/`or`/`not` on Bool lanes); a whole expression is one loop; `Sum`, `Min`/`Max`,
  `LanesEqual`/`LanesLess`, `mask.Select(a, b)`, `Some()`/`Every()` take one with no array made. Lengths checked while
  compiling or once per operation. `x op= v` is in place. Not for text; `a < b` on arrays is an error naming
  `LanesLess`. `Sum<A>` (the user's call, 2026-11-16) computes every lane in `A`, the operands widened first, and adds
  in `A`: `(x * w).Sum<I32>()` is the byte dot product (vpdpbusd), `(a * b).Sum<F32>()` over BF16/F16; `A` must be a
  number every element type widens to. An integer total in any order; a float one in order (no vdpbf16ps). `x += (a * w).Sum<F32>(2)` over BF16 into
  F32 lanes is the BF16 pair dot (mine, 2026-11-23): the second product then the first added into the lane, each exactly and rounded
  once, subnormals as zeros of their sign - vdpbf16ps's arithmetic, on every target. **The tile product (E39a, mine,
  2026-11-23):** `std/tile`'s `tile.AddDot(c, cld, rows, cols, a, ald, depth, b)` adds BF16 `A . B` (B in the pair
  layout) into F32 `C`, rows and columns multiples of 16 and depth of 32 (`tile.Error.Shape`, once a call); its meaning
  is tdpbf16ps's arithmetic everywhere (per 32-deep step: even and odd lanes in two fma chains from +0, summed, then C,
  each result flushed) - AMX where the target has amx-bf16 (runtime `__olang_tile_bf16`), std/tile's own steps elsewhere
  and while compiling. `Sum()`
  is `Sum<A Number = T.Accumulator>()` (G4a, G4b, the user's call 2026-11-16): the type the call is wanted as, else
  `T.Accumulator` - an `Array<U8>` sums to a `U64`, an `Array<I32>` to an `I64`; wrapping in the elements' type is
  `Sum<U8>()`.
- **Equality (E10, E10a, E10b, the user's decisions 2026-10-24 and 2026-11-26).** `==` compares contents: values
  structurally, two references written as operands by what they name; a reference held inside a value by identity -
  unless its type declares `Eq`, which `==` calls at every depth. The prelude declares `Eq`/`Hash` by contents on arrays, `String`, `List`, `Map`, `Vec`. A type declaring `Eq`
  must declare `Hash`.
- **Structs are built only by their constructor (T13, C2d, the user's call).** No struct literals. A constructor body's
  top-level locals are the fields (C2a); a bare name is a pun of a parameter; `return` is rejected. Defaults are
  compile-time expressions (D8a). `destruct { }` runs once per value where its holder lets go (O15); an empty one is
  an error (C7a); its type is declared `unique` (T13b).
- **`immut` types (T13a, the user's decisions 2026-11-03 "immut DECIDED", "unique vs immut settled").** `type Config
  immut struct(...)`: nothing of a value of it changes after its constructor (writing it or lending it writably is an
  error); `mut T&` of one is an error; a holder need not be immut; no Copy. **String is immut (the user's decision
  2026-11-03)**: `type String immut extends Array<Char>`; text being written is an `Array<Char>` or a StringBuilder,
  made a String by `String(chars)`; a type declared over an immut type is immut. `t.Bytes()` is the text's bytes as a read-only `Array<U8>&`, no copy (2026-11-14). Mismatch help names the way across: text given to `Array<T>(n)`, `Array<Char>`/`Vec<Char>`/`StringBuilder` given for a String, a write into a String.
- **`unique` types (T13b, the user's decisions 2026-11-03 "unique DECIDED", "Copy and unique DECIDED", "Collections
  DECIDED", "unique vs immut settled").** `type File unique struct(fd I32) { fd }`: a value exists in one place. A
  fresh value (constructor or call result) lands by value where put; any other copy is a reference (`w := f` is a
  `File&`). A slot laid out for the value given an existing one is an error naming `File&`. A walk's name over an array of them is a read-only reference (S9a). A by-value parameter hands
  its value on once at its last mention (a move). A unique type declares no Copy; a holder of a unique part is unique
  unless it declares a Copy; unique and immut are never one type's. Generics copying a unique T are refused at the
  program's call (G18a).
- **`weak` references and generational types (T2d, T13d, O8e; docs/genrefs.md, the user's decisions 2026-11-08
  evening; round 1 built 2026-11-09, rounds 2-3 2026-11-09, round 4 2026-11-10, rounds 5-6 2026-11-10).** `prev weak mut Node?& = null`: `weak` before a `?&`
  reference in a stored position (a field, a payload, a global, an element or type argument a type stores) makes a weak
  place - it reads `null` from the moment no owning place holds its node, by the count of owning places in the word
  before every instance (generation 16 bits, count 2 bits saturating at 3; constant data and stack instances pinned);
  a weak place holds the reference with the generation it saw in its top 16 bits. Owning places counted: fields,
  elements, globals, a value local's parts; a let-go not followed (an element overwritten in place, a dead value local)
  only puts the `null` later. While compiling such a read is refused, left to the run time (K1). **Reclaimed (O8e,
  round 4):** where no owning place holds an instance and no reference in use may reach it - after a let-go's old value
  and a reference's last use (a local, a call's result), the function's other plain references compared at run time,
  its callers' references across the call judged over the whole program (a link-time constant per body and type) -
  the slot goes on its scope part's free list for its class (found by address), its generation bumped (65,535
  retires it), what it owns let go of through a worklist. Never early with tasks, a destructor, a capture, a generator
  holding one, an `any` or C given one; -sanitize quarantines; interpret follows the same sites. **Its arrays (round
  5):** the run-time arrays a new instance holds in place, made by its copy through a slot scope, are slots of its scope
  part's class lists, each recorded in an "own" word after its fields and put back by its type's drop function while
  still its own - unless a view in use at the site points into it (compared at run time) or a caller holds a view
  across the call (a link-time constant per body and type, from views' origins and parameters' taint over the whole
  program); none anywhere where a view is stored, captured or held across a `yield`. The fuzzers (round 6) write weak
  lists with keys, Vecs, moves and views kept across calls. `-memory` adds the one-holder rule's classification per type (a whole-program fact). Errors: on a local,
  parameter, result or function type; before a never-null reference, an array, a function type, an `any` or an extern
  type; a constructor's new instance stored straight into a weak place; a weak reference to a type no owning place of
  the program holds. The type it names is **generational** over the whole program (any module's `weak`): held only by
  reference (`n := Node(1)` is a `mut Node&`; a by-value slot is an error, said at the `weak` when that is in another
  module), never `unique`, a destructor not making it unique, no Copy where it declares one. explain/doc/hover say
  `# generational: held by reference; weak from 'prev', 'tail'`; `-memory` gives a row per weak place.
- **Destructors run where the holder lets go - Rust's drop (O15, O16, C9, C11, T13b, the user's decision 2026-11-03
  "unique DECIDED"; `x.Destroy()` removed by the user 2026-11-08: "Yeah, remove dot destroy").** A value with a
  destructor is held by value in a variable, parameter, result, field or payload, and its destructors run once where
  that holder lets go (block exit, callee's end unless handed on, a store over a place after the new value is made);
  parts last first. A call's value no place takes is held where the call lands (O16); a `:=` from such a call is a
  holder of its block, and so is a temporary a statement's call is given writably (a hidden one; call 8 of 2026-11-08,
  refusals R7). A global holds one by value or by reference, ended as the program ends - the program's scope's
  destructors run when main returns or an error escapes it (O1b, C11; R8 2026-11-09, the user's yes to refusals
  question 3; before it they never ran); a generator's variables and by-value parameters hold one across
  a `yield`, ended where the walk is let go (S20); one in a block a `become` closes is kept in its chain's tail scope
  (S21). C9b is gone: the one-path early
  end is written with a block or a helper function, `Destroy` is an ordinary method name, and `tools/destroy_migrate.olang`
  (in `olang fix`) deletes `defer x.Destroy()` and a last-in-block `x.Destroy()` and lists the rest.
- **Collections hold values with destructors by value (C11 relaxed, O15, M19d, the user's "Collections DECIDED"
  2026-11-03).** `Vec<File>`, `Map<String, File>`, `Deque<File>` are unique as their elements are and end them (a
  removal giving nothing ends what it removes; the holder letting go ends the live elements last first). `vacate` as a
  statement ends the value, `occupy` stores into room; a generic struct of the prelude or std may declare a
  **conditional destructor** existing only in instances holding such values (its buffer no holder of its elements). An
  array of a run-time length ends its elements, the last first (R8, 2026-11-09, the user's yes to refusals question
  3): `Array<File>(n)`, comprehensions, copies, by-value parameters, a program's type holding one. `List<File>` (chunks
  behind a reference) and a Vec of copyable destructor values (its copy would copy room) stay refused.
- **Packed structs (T13c, X11a, X18, the user's QCX 2, 2026-11-07).** `type Header packed struct(version U4, ihl U4,
  length U16) { ... }`: no padding, fields from the lowest bit up, alignment 1. Fields: integers of any width, Bool,
  floats, payload-free enums, nested packed structs, fixed arrays; references, run-time arrays and ordinary structs
  are errors. No reference names a field. `build -library` and C imports handle them.
- **Holders ended before what they hold (O15, QCZ, the user's decision 2026-11-07: "let the compiler order them").** A
  block's by-value holders end last declared first, except that one holding a reference to another is ended before
  it; two that may hold each other (a cycle) is a compile-time error naming both.
- **Declared types are nominal (T29).** `type Meters I32`, `type Name Array<T>`; `extends` inherits the base's methods
  and operators (T29f) - a number's trait-bounded prelude methods too (`m.Abs()` on a `Meters extends I64` is a
  `Meters`: called as the base's, a result of the receiver's type variable given back as the declared type; 2026-11-16); `Name(x)` converts and names the argument's storage (T29a); a declared primitive may have a
  constructor, which a literal runs while compiling (T29d). Over a struct, enum or generic instance it is an error.
  `Char` extends `U8`, `String` extends `Array<Char>` (T29h/T29c); text written in the program is a `String`.
- **Enums carry payloads and may be recursive through `&` (T17, T17a, T17c, T17d).** A payload lives where its value
  does; an enum reference's zero is null. A case may carry one type written whole, `Round Circle` (the coordinator's
  decision 2026-10-24).
- **Enum raw values (T17e, the user's decision 2026-10-24).** `type Op enum String { Plus = "+" }`, `type Status enum
  U8 { Ok, Busy = 9 }`: a table of constants beside the cases, never their representation. `op.Value()` is supplied;
  `try Op.From(v)` fails with `CaseError.NoCase`, only where no case carries a payload.
- **Type-level builders (D19, D19a, T30b, QBT, the user's decision 2026-10-27: "I want it with a)").** `fn
  Color.FromHex(t String&) Color ? BadHex` is called `Color.FromHex(t)`, through an import, an instance
  (`List<I64>.Of(a)`) or a type variable (`T.Parse(t)`); its owner a type of its module or a trait-constrained
  variable; one result, a value of the owner; never inherited through `extends`. **D19a**: a top-level function
  returning a type its module declares with no parameter naming it is an error naming `fn T.Name`. **T30b**: a trait
  may require a builder. `T.Functions` walks them. The prelude: `String.FromC(p, max)` (X15), `F64.FromBits(u)` (E33),
  `T.Parse(t, base)` (integers), `T.Parse(t)` for every float and the F8 types (rounded to the type, `Overflow` where a finite
  number does not fit), `Bool.Parse(t)`.
- **Type members (D4a, the user's decision 2026-11-16).** A type declared in a type's namespace, owner-qualified as a
  builder is: `type U8.Accumulator = U64` names a type (an alias, no nominal type), `type Account.Json enum { ... }`
  declares one in place (a struct or an enum, of one non-generic owner; named `Account.Json` everywhere - `$`, symbols,
  reflection, doc and LSP). `Owner.Name` is usable wherever a type is written (G38). The owner is the builders': a type of
  its module, a built-in type in the prelude, a generic owner over its variables (`type Box<T>.Item = T`), or a
  trait-constrained variable, giving every satisfying type a default (`type T.Accumulator<T Number> = T`); the type's own
  member overrides the default. One member per name per owner, none named like a case, builder or reflected member;
  never inherited through `extends`; private by a lower-case name. `T.Accumulator` is the prelude's member, no table
  in the compiler.
- **Methods are declared with a receiver clause and called only as methods (M19, the user's call).** A method may not
  share a field's name. Built-in types get methods only from the prelude (M19d). Overloading by receiver only (M21).
  A declared type's methods are its own module's, for every kind of declared type (the prelude's files count as one
  module, 2026-12-13): no other module adds or replaces one.
- **A number written as a literal is a receiver like any other value (E13c, 2026-10-18, the user: "2.0.Sqrt() should
  be valid code. Don't make an exception for floats like that").** `2.0.Sqrt()`, `255.Format(16)` take the literal's
  own type (T6a); another type is a conversion (`F32(2).Sqrt()`).
- **`Copy()` makes a new value from an existing one (E31d, the user's decisions 2026-11-03 "Copy DECIDED", "Copy and
  unique DECIDED", "Collections DECIDED").** Every type has one supplied (deep through values, shared at references
  and function values); `x.Copy()` gives it. A struct or enum may declare its own, `fn (x T&) Copy() T`, called at
  every copy of a value; it may only build (allocation, no other effect). Inside a type's own Copy a copy of that type (a
  local returned, a local copied) is the supplied part-by-part one, never itself. `Clone` is gone.
- **Operators are methods named for them (E31, the user's design).** `Plus Minus Mul Div Rem MatMul Neg Less BitAnd
  ... Inc Dec At SetAt Slice Call`, lowercase being module-private (M6b); `> <= >=` derive from `Less`. Any operator's
  method but `Len`/`Eq`/`Str` may declare errors (E31a). `x[i, j]` calls `At(i, j)`. **`commutes` (E31c, the user's
  decision 2026-10-25)** after an operator's result lets `2.0 * v` call `v.Mul(2.0)`. A store through `x[i]` uses
  `SetAt` (E31b). **`x[i]` is the element in place (E31b, the user's decision 2026-11-29: "Referencing and
  dereferencing are implicit today either way")**: on a type with a plain `Ref` over `At`'s indices (a Vec), `x[i]`
  reached read-only is `x.Ref(i)`'s referent and, reached writably, lent read-only through it - so what it is given to
  decides, as for an array's `a[i]`: a value wanted copies, a reference wanted lends; `x.At(i)` by name is the copy. **Any number of indexes (E31e, 2026-11-15, for oann's rank-N Tensor)**: `At(i ...I64)` and `SetAt(i ...I64,
  v T)` are the operators for `x[i]`, `x[i, j]`, `x[i, j, k]` ... (the indexes the variadic array, nothing allocated); a
  SetAt's value is its last parameter, after the variadic one (the one parameter D8g lets follow it). A variadic At
  beside a SetAt of a fixed number of indexes (2026-11-18): reads take any number, stores and compound stores through
  `x[i, j]` exactly SetAt's, each index given SetAt on its own and evaluated once; another number is E31e naming both. **`SetSlice`
  (E31e)**: a store into a slice, `x[0:2, :] = v`, calls `SetSlice(axes ...Axis, v)` (or one `Axis` per axis, then the
  value); none declared keeps E16a's error, which names it. No user-declared operator symbols; `==` and `$` overridable only by `Eq`/`Str`.
- **Several results, no tuples (D8c/D8d, the user's call).** `return a, b`, `q, r := f()`, `f(g())`; `Pair<A, B>` in
  `std/pair`. **Results and error sets are written bare** (the user's call 2026-10-24): `fn divmod(a I64, b I64) I64,
  I64 ? A, B`. **Whole-item grouping (L18c, the user's call)**: a list item holding a top-level comma is parenthesized
  whole, `Map<String&, (fn(x I64) I64, I64 ? A, B)>`. Parentheses group nothing else.
- **Defaults and `default` (D8a/D8b/E14).** Trailing defaults, `default` in an argument slot. A default is built per
  call in its declaration's context. D8b's trailing rule is the parser's, for every parameter list (2026-11-17: it was
  never enforced on declarations). A default may read the parameters before it, the receiver among them (2026-11-27, mine: `tie Bool =
  qwen3`): each names what the call gives it, every argument before the default held in a hidden local first, so each is
  evaluated once and in order; a constructor's defaults the same. Every default is checked where it is written (a
  function or constructor no instance's arguments bind), whether or not a call leaves it off.
- **Defaults in function types (T21d, the user's "Yes, build this", 2026-11-16, reversing "keep function types without
  defaults for now"; built 2026-11-17).** `fn&(x F32, k F32 = 1.0) F32`: a call through a value leaves them off, gives
  `default` or names them (E14b); the type's defaults fill the call while compiling, checked where the type is written
  (D8a). A named function's or lambda's value carries its own declaration's defaults (`g := connect; g("h", port = 2)`).
  Defaults are no part of a type's identity (held with its parameter names; Unnamed drops both); a value assigned between
  function types takes the target's. A named function or lambda given to a type is refused (T21d's error, naming the
  parameter, both defaults and the one to write) only where both declare a default for one parameter and the two are
  different compile-time values: the same literal bits at one type, constant data, function, or one constructor's,
  function's, case's or tuple's call of such values are the same; anything else (a lambda, a global's value) only as its
  own declaration.
- **Tests name their targets (B7a, B3a, B14, B15, 2026-10-26).** `test Twice "doubles" { }`, `test Map.Get "..."`: a
  function, type or `Type.Method` of the test's own file; an unknown target or a duplicate is an error. `olang doc`
  lists tests as examples. `olang test FILE WORD...` runs the tests a word names; words naming none fail the file
  with status 3.
- **Fuzzing and property tests (B19, B19a, docs/survey2.md section 5, 2026-10-26).** `olang test -fuzz NAME FILE
  [-fuzztime SECONDS]` runs one test per input with libFuzzer. `std/fuzz` and `std/prop` (parameters made by
  reflection, failures shrunk and saved).
- **Benchmarks are tests (B19b, QCX 4, the user's "sure" 2026-11-07; built 2026-11-08).** `bench.Run(fn() { ... })` in
  a test runs the work once in every build; `olang test -bench FILE [WORD...]` grows the calls to a second (Go's rule)
  and writes ns/op, allocs/op, B/op (counted only in that build) and instr/op where a counter exists. `bench.Keep(v)`
  defeats dead-code elimination; `bench.Measurement.Of(f)` measures in any build. **Repeats, `bench.Time`, `bench.Compare` and
  `-bench` of a run (the user's timeit idea, 2026-11-15; one option, "I dont like how similar it is to -bench, can we merge
  them").** A measurement is seven runs (each grown to a seventh of the budget): `487113 ± 2104 ns/op (7 runs)`, the median
  and the median absolute deviation. `bench.Time(f)` prints `487 µs ± 3 µs per call (median of 7 runs × 2048 calls)` in any
  build; `bench.Compare(a, b, labels)` alternates the runs of a and b and prints the ratio b/a with its spread; `Series`
  and `Comparison` hold the runs. `olang -bench FILE` / `olang run -bench FILE` builds and runs a program once as normal and
  writes `bench: built in 0.42 s, ran in 1.24 s (1.20 s user, 0.03 s sys, 182 MB peak)` to stderr (`-runs N`: N runs, later
  ones' stdout discarded, the median with its spread); `test -bench` adds that line per file and a total for several.
- **`olang profile FILE [ARGS]` (B20, QBL, the user's decision 2026-10-26).** A built-in sampling profiler; prints
  self/total by function, hot lines and callers, and writes an SVG flame graph. docs/profiling.md.
- **Arguments by name (E14b, QBG, 2026-10-26 - reverses the 2026-09 rejection).** A defaulted parameter only, after
  every positional argument, in any order, each once (`connect(h, retries = 5)`); through a function value, a parameter
  its type gives a default (T21d).
- **Variadic parameters (D8g, QCF, the user's "yes, add variadic args", 2026-10-31).** `fn sum(xs ...I64)`: any number
  of arguments, held as a fixed array in the caller's frame, or `...a` passes an array on; inside a read-only
  `Array<T>&`. Last but defaulted parameters; not constructors, payloads or externs.
- **Lambdas (D16, the user's design).** `fn(x) { return ... }`, `return` always written; captures copied (plain values
  read-only, references still naming their instance, value arrays borrowed); types from the expected function type
  (D16a) or the body (D16b). A function value is `{code, environment}`. `(args)` after any postfix expression calls
  (E13b). `spawn fn() { }` runs a lambda as a task (D16e). A lambda assigned to a variable it captures is an error (D16c,
  2026-11-15, the AI study: it held the earlier value); recursion is a top-level `fn` or a captured holder. A lambda
  lives where its captures do (D16d) - built in a derived scope too (a reference read out of a receiver's field, O23a,
  passed or found at run time); where it cannot be built there it is built in its block and judged to live no longer
  than it (scope.fnVal; d16dfieldscope, wt-joinreach).
- **No shadowing (D3a, the user's call)**, types included: no local or parameter named like a global, function, build
  constant or type; a type and a function or global of one module may not share a name (D2).
- **`:=` declares any settled expression's type (D15, the user's call).** `null` and a call giving nothing are errors.
  A `:=` field the declaration cannot type alone takes its constructor's checked type, settled before any holder of it
  is judged (its destructors, C11).
- **Traits are constraints; `any Trait&` is the run-time form (T30-T35, G19, the user's calls 2026-10-08 and
  2026-10-24).** `trait` declares method signatures, satisfied implicitly (Go-style); a bare trait written as a type
  is an error naming `any R&`. Defaults are methods on a constrained type variable, overridable (M19e).
- **`any Trait&` (T32-T34, 2026-10-24, the user's design; layout confirmed 2026-11-01 "keep it that way").** Two
  words, the instance and a static table per (type, trait). A struct or enum variable is borrowed, a temporary built
  where the any lands, a number/Bool/Char/array copied. Calls dispatch through the table; `mut` only through `mut
  any`; `is` is identity, `==` refused (E10d). A closed trait's any is matched by type cases `case Button b`; an open trait's never (the
  user). **Promises on a trait's methods (T30c, the user's yes to fnvalues question 2, 2026-11-08; built 2026-11-10):**
  a trait's method may end with the promise words (its receiver unnamed, the method's home: `keeps x` keeps `x` in the
  instance); a call through an `any` relies on the method's bound (T22b's, the receiver first: its result may borrow
  from the receiver) - its relations discharged, its effect words' facts - and each method a type gives an `any`'s
  table is held to it, else an error naming the word. So a method handing back what its instance holds is callable
  through an `any`, one keeping its argument in the instance once the trait writes `keeps n`. One keeping it in what a
  field of its instance refers to (a derived scope of the receiver) is beyond every word, its error naming what it does.
- **No `volatile` (X3b)** - a foreign call is an opaque barrier, atomics cover threads, MMIO is inexpressible.
- **Parameters (D9, D9b).** `&` says whose instance, `mut` whether it can be written; an immutable lvalue never binds
  a `mut &` parameter. Arrays are passed by value as instances (D9a, G29).
- **Assignability (E12, E12c).** Value into reference borrows an lvalue (with a lifetime check) or builds a temporary
  in the target's scope; reference into value copies out; a reference to fixed storage is lent where a run-time one is
  wanted with no copy. A copy is written as an assignment to a value place (the user, 2026-11-01).
- **Function types are reference-only (T21, QCI 3, the user's "g Handler should not be possible because a function can
  never be a value" and "only function declarations don't have &", 2026-11-01).** A place holding a function value
  writes the marker on the `fn`: `fn&(e Event)` never null, `fn?&(e Event)` may be; a bare `fn(...)` on a place is an
  error naming the `&`. **Declared function types (T21b)**: `type Handler fn(e Event)` (no marker in the declaration),
  held as `Handler&`/`Handler?&`; nominal. A C function pointer is `fn?&` (the user, 2026-11-03). Reference-only types
  also: `any W&`, destructor types and extern types have no value form.
- **Function types (T22, T22a).** Errors compared in order, `mut` and permissions on T22's terms; a type's `Call` fits a
  function type (E31). **A function value carries its relations (T22a, QCR (1), the user's "build them all"
  2026-11-03)**: a function or lambda whose inferred obligations are more than its type says is a value wherever the
  inference follows it whole, judged as the direct call; at a boundary (argument, store, capture, task, `any`,
  `yield`, return no caller follows) only what the written type says may come, else T22a's error. **Followed into
  calls (T22c, round 7, built 2026-11-09, mine within the user's decision):** an argument whose known functions do more
  than its parameter's type allows is followed into a twin of the callee, keyed by callee and the functions' bodies,
  judged by a copy of the scope pass; captures of those functions are derived scopes of the parameter, resolved at the
  call (a temporary built there goes where the capture lives, a derived scope its caller passes - round 8; in a
  lambda's body still T22c's error); a lambda's captured local given one capture-less function value is followed
  into its one judging; limits 16 twins a body, 4 deep, 2%/256; twins with a plan of their own get code of their own
  (`_twinN`, the root object) and no early freeing; programs accepted before make no twin, their IR byte-identical.
  **Clones (round 9, built 2026-11-09, mine within the user's decision):** a call in the root's object (its code, the
  instances) giving a function parameter one known body's code - a named function, a lambda, a type's `Call`, at the
  parameter's very type - gets a clone of the callee with the calls through it direct (`_cloneK_CODE`), where the
  callee calls through it in a loop or hands it on unchanged to one that does (4 deep; the chain cloned with it, a
  self-call reaching the clone); limits 8 a callee, 3% of the program's IR but 256 KB in any program, deepest loops
  first; not for a callee under 32 MIR instructions calling it only itself; none under `-debug` or `compile`. Code
  only: no meaning changes. **What is followed and promised, read by the other analyses (round 10, built 2026-11-09,
  mine within the user's decision; docs/fnvalues.md 4.6):** early freeing judges a call through a value whose records
  the scope pass followed as direct calls of them, composes a call through a function parameter its body never
  assigns at each call by the argument (`letsVia`, `escVia`), and takes any other as keeping every argument and
  letting go of anything - but a `pure` value given nothing writable, which lets go of nothing; D9h's quiet statements, E31b's in-place calls and M19g take a `pure`
  value (or a function written for a `pure` parameter) as writing only through its `mut` arguments, and M19g follows a
  function written where it is called; `-memory`'s note names a value nothing is known of. The
  function-values
  work of 2026-11-08 (docs/fnvalues.md: function values followed and specialized where it pays) is decided and being
  built. **Promises (T21c, T22b; the user's decision 2026-11-08; built 2026-11-08, round 4):** words after a function
  type's signature - `keeps b in a`, `keeps b in a.f`, `keeps x`, `borrows a`, `noborrow` and the effect words `returns
  noalloc noblock nospawn norecurse noextern pure` (G42's facts, judged where a value is held since round 5) - written only on
  function types and (T30c, below) a trait's methods (a declaration's or lambda's is an error), part of the type's identity by position.
  They are the type's bound: a call through an unfollowed value discharges exactly its relations (`keeps x` against
  where the value lives, such a value held exactly), a value fits where its functions' obligations are within it, and
  T22a's error names the word to write. No promise says an argument is kept in a global. The boundary's coverage now
  matches what a call discharges (a hole: a result kept in an argument was accepted through a read-only result type).
  **Fixed fields followed with the instance (T22d, round 12, the user's yes to fnvalues question 1, 2026-11-08; built
  2026-11-10):** a field its constructor gives one parameter's value and no body assigns after (nor a whole instance
  through a reference) carries its functions with the instance - through constructor calls, locals declared once,
  temporaries, call results (`ResInst`), four levels of instances held by value - so a call through it is judged as the
  direct calls it is; an instance argument whose fields hold functions their types do not cover is followed into a
  twin (the receiver among them), keyed by each field's bodies; anywhere else the instance meets a boundary, its
  fields' functions are judged there by their types. Generators' walks stay D18's. The effect facts follow the same
  fields through per-parameter field slots: `for x in gen()` has its generator's facts, `TakeWhile(p)` its
  predicate's. So `xs.Iter().TakeWhile(fn(x) { kept.Push(x); ... })` and a `Heap` ordered by a keeping lambda compile.
- **Static literals (T25d).** A literal known while compiling reaching a read-only reference is the constant data
  itself; an immutable global no writable reference reaches is `constant`, and importers see its value (K2).
- **A number type's limits through its name (E36, the user's decision 2026-10-24).** `I64.Max`, `U8.Min`, `T.Max`, and
  a float's `Max`, `Min`, `Inf`, `NaN`, `Epsilon`, `SmallestNormal` - constants of the type, never literals.
- **Bit operations are supplied methods of every integer type (E37, the user's decision 2026-10-24).**
  `LeadingZeros TrailingZeros PopCount`, `RotateLeft(n) RotateRight(n)`, `ByteSwap`; inherited through `extends`.
- **Small type rules:** a type cannot embed itself by value (T16); a self-holding array type is an error (T29); an
  inherited array method is never overridden (T29e); `x.Bits()` and `F64.FromBits(u)` move a float's IEEE pattern
  (E33); a NaN renders `nan`. TBAA tags (T36) are an optimization.
- **Visibility details (M6a, M12, M4).** A member or error word is public by its own first letter; enum cases are
  alias-qualified across modules; an alias-less import takes the file's base name; capitalized aliases re-export,
  through chains of any depth; a cycle in public reachability, or one file reached two ways, is an error.
  The order of a module's imports never matters (M13): every module is loaded before any is parsed.
  An import a B9c condition adds is known once it is decided: the modules whose chains reach it are parsed again.

### Generics

- **Generic enums (G6b, the user's decision 2026-10-18: "generic enums go in for sure").** `type Tree<T> enum {
  Leaf(v T)  Node(l Tree<T>&, r Tree<T>&) }`; a case is written with its arguments (`Tree<I64>.Leaf(3)`) or bare
  (`Tree.Leaf(3)`, the instance inferred); `x := Opt.None` is an error naming the fix. `$` writes `Opt.Some(4)`. std
  has no `Option`/`Result` (the decision).
- **Explicit type arguments (G12, E3, the user's calls 2026-10-24 and 2026-10-25).** `big<I64>` names a generic
  function's instance, as a value or at a call; a method takes them at a call too (`x.Narrow<I32>()`). After a name, a
  `<` on one line touching the name, with `(` touching its `>`, is type arguments (C#'s rule); spaced, it compares. A
  generic is no value unless named so. A type name read as a value is an error.
- **Type parameter lists (QW, G3, G8b, the user's decision 2026-10-17).** A function's type variables are a list after
  its name, constraints in it: `fn max<T>(a T, b T) T`, `fn area<T Shape>(x T)`; a method gets its type's parameters
  from its receiver's type arguments, bare, plus a list for its own; a constructor's own variables are `struct<T>(...)`
  (G10d). Calls infer their arguments (G4); a function type is never generic of its own (G3a).
- **Monomorphized; the instantiation's name is its identity (G16a).** Rules about contents are re-checked per
  instantiation (G18); errors carry where the instantiation was asked for (G16b); G17 bounds depth.
- **A generic's needs are its requirement, said at the call (G18a, QBP 13/B1.4 option d, the user's "do D"
  2026-10-31).** What a body asks of a type variable's binding (a method, operator, index, slice, walk, membership,
  field) is its need; no constraint is required, and a call whose type lacks one is an error at the program's own
  call (`Max needs Less ('<'), and Point has none`), with a note where the body asks.
- **Default type arguments (G4a, G4b, the user's call 2026-11-16: "the default T.Accumulator is the type itself, and then we
  just apply it for the default types, and then we use type generic defaults").** A function's, method's, builder's or
  generic type's type parameter may declare `= Type`, trailing (as D8b's values), naming earlier parameters and their
  reflected types (`<A Number = T.Accumulator>`). A variable is bound by the written arguments, then the arguments, then the
  type the call is wanted as (only a variable that is the whole result: `t U64 = x.Sum()`, `f(x.Sum())`), then the
  default; written arguments may stop before the defaulted ones, and a type written short takes the defaults
  (`Box<U8>`). A default its constraint refuses is an error at the call. A constructor's own list takes none. The
  prelude's `Sum`, `Product` (iterators) and `Cumsum` (arrays) and E39's lane `Sum` take `<A = T.Accumulator>`; a variable a
  receiver-named variable's constraint names is the receiver's (G12), so `it.Sum<I32>()` writes `A` alone.
  `tools/total_migrate.olang` (not in `olang fix`) gives code written before its old types, from `OLANG_TOTALS=1`.
- **Inference (G9a-G9d).** Literals adapt after other arguments bind; text binds `String`; `null` takes no part; a
  value of a destructor type binds the reference; reference arguments of differing permission meet read-only.
- **Constructors infer type arguments (G10c)** and a plain type's constructor may introduce variables its fields do
  not name (G10d). **References as type arguments (G11)**, bare marker only (`<T>&`, G11a). **Constraints (G19)**
  checked where a variable is bound.
- **Instances per array length (G29-G31; constant parameters removed 2026-10-24, QP2, the user's call).** A by-value
  array parameter binds its length per call; each instance checks and decides asserts on lengths (S18c) - made only
  where the body decides something on the length. A run-time-length argument is the one instance for those.
- **Generics composition (G8a, G15).** A type variable may be a type argument (`Vec<T>`); `match T` is
  exhaustiveness-checked and compiles only the chosen arm. A literal default for a type-variable parameter is fitted
  per call (G18).
- **Error-set parameters (G1a, QAH, the user's decision 2026-10-18).** A list may end in `? E` (`type Iterator<T ? E>
  trait { mut Next() T ? E, Exhausted }`, `fn apply<T, U ? E>(x T, f fn(x T) U ? E) U ? E`). `E` stands only where an
  error set is written; a call binds it to the union of what the matched function values and iterators fail with, the
  empty set where nothing fallible binds it (then no `try`). Satisfaction is "held by" (T31). Not a stored error (T20).
- **Generators (D18-D18d, S20, QAG revised, the user's decision 2026-10-18).** A `fn` whose result is `Iterator<T ? E>`
  and whose body holds a `yield` is a generator - no keyword; a bare `return` or an error ends the walk. **Borrowed
  elements (D18c, QBB, 2026-10-26)**: `Iterator<String&>` yields read-only views. **Values holding views (D18c,
  2026-11-15, oann's genref)**: an `Iterator<Rule>` whose yields copy out of one reference parameter's referent gives a
  `HoldingGenerator`, each value its own, its references living where that referent does. Not allowed: `yield` in a lambda,
  deferred code or a join block. **A walk let go part way (S20, refusals question 2, the user's yes 2026-11-08; built
  2026-11-09)** leaves its open blocks as a `return` would - deferred code (not errdefers: no error leaves, nor at the
  walk's end), holders' and by-value parameters' destructors - where its storage is let go; one never started ends
  its by-value parameters (C11). Python's `close()` running a `finally`.
- **Compile-time reflection (G32-G38, G13, docs/ideas.md #2, the user's decisions 2026-10-18).** A type's structure
  read through its name while compiling: `T.Name`, `T.Kind`, `T.Base`, `T.Element`, `T.Length`, `T.Target`, `T.Accumulator`
  (G32: the type a total is worked in - a type member the prelude declares, D4a: itself by default, `I8`/`I16`/`I32`
  `I64`, `U8`/`U16`/`U32` `U64`, `F16`/`BF16` `F32`; a program's type declares its own),
  `T.Nullable`, `T.Size`, `T.Align`, and the lists `T.Fields`, `T.Cases`, `T.Params`, `T.Results`, `T.Errors`. A list
  is no value: a `for` over it is unrolled, `.Len()` and a constant index are constants. Elements are descriptors
  (`f.Name`, `f.Type`, `f.Offset`, `f.Of(v)`, `c(args)`); a descriptor's text is a value, indexed and measured as any
  text (`f.Name[0]`, 2026-11-17). Conditions over reflected constants decide `if`s, asserts
  and `match` per instance (G35); `match T` takes trait and generic cases (G36); `T(arg(p) for p in T.Params)` builds
  through the constructor (G37). A struct's private fields are in `T.Fields` only in its module. `json.Encode(v)`/
  `json.Decode<T>(text)` take any value; a struct with storage and no field Encode may read is a compile-time error
  (2026-11-15, the AI study: it was written `{}`).
- **Key enums and function reflection (G39, G41, D4a; attributes removed, the user's decision 2026-11-16).** Attributes
  (`@Type(args)`, `x.Attr<A>()`, `x.HasAttr<A>()`, `AttrError`) are gone. What a type says to a library is a key enum
  declared as its member, `type Account.Json enum { UserID = "id", Name }`: a case names a field (an enum's case), its
  text the key (its name where written bare); unlisted fields are skipped and read back as their defaults; a case
  naming no field, or an unlisted parameter with no default on a read, is the library's decided assert (S18c). A
  generic reads it through `T.HasMember("Json")` (G32, a decided Bool) and `c.Value` (G34: the raw value, else the
  name). An enum naming no raw type with a text-literal value has text raw values (T17e). std reads `Json` (policy as a
  call argument, `naming = json.Snake`), `Csv` (column names and order), `Flags` (help) and `Short` (one-letter
  names). `alias.Functions` and `T.Methods` give `FuncInfo` descriptors; `f(args)` calls one; a table of function
  values replaces `@Route`-style collection. `olang fix` (tools/attrs_migrate) turns json/csv/flags attributes into the
  enums.
- **Function facts (G42, QBP 9, B1.1, the user's "yes build with item 6" 2026-10-27; sharper rule item 27, "do the
  sharper rule" 2026-11-03).** `mix.Allocates`, `Blocks`, `WritesGlobals`, `CallsC`, `Spawns`, `Recursive`,
  `Terminates`, `Pure`, `Returns` through a function's name or a descriptor: a Bool constant, true where the function or
  anything it may call may (the last three where nothing is known against them); so `assert not mix.Allocates` (S17a)
  pins one. A C call is "anything" only in a program that hands an export fn to C, is built `-library`, or links C of
  its own, and then not for libc's I/O, string, memory and time functions. **Through function values (round 5 of
  docs/fnvalues.md, 2026-11-08)**: a call through a value does what the functions it may hold do where followed, through
  a parameter what each call gives it (`Twice(inc, x)` is `inc`'s), else what its type's effect words promise (no word:
  anything); read through the name, a parameter by its written type. The effect words are judged where a value comes to
  be held (T22b), `returns` and `norecurse` with no call through an unfollowed value relied on.
  **Precision (2026-11-15, oann's allocfacts/methodfacts; mine, by the user's "decide whether ... it should")**:
  `Allocates` counts the ways that run on - a block every way through which raises an error or ends the program, an
  `unreachable`'s or an `assert`'s message, and the calls made there allocate for the failure, not the work (the
  build's own bookkeeping still counts them: a task's scopes, `Fact.Allocates` in effects.olang, `Running` is G42's);
  a fixed array held in place (`Array<F32>(8)`) allocates nothing; a method is named through its type,
  `Point.Move.Allocates`, `Box<I64>.Fill.Allocates`. explain prints `allocates only where it fails`. **Stack slots
  (2026-11-15, oann's tempfacts/reassignfacts; mine)**: a call's value lent to a read-only reference of a body keeping
  nothing of it (`Sh.Make(n).Count()`) and a value given storage for a reference local that is its slot's one name
  (`u = u.Inner()`, now built in one stack slot written over each time, not an arena a loop grows) allocate nothing -
  lowering and the facts read one judgement (typed.RefsKept). **Kept locals (2026-11-15, wt-freeing6; mine)**: a value
  local or parameter whose storage may be named past its block - handed back by a reference result (`s :=
  Sh.Make(n); return s`), a reference to it escaping, lent to a body that may keep it - is placed where it is kept
  (O26a, O28) and allocates (typed.RefsKept.Kept); before, G42 said it did not, and a task calling such a function was
  given no scopes to build in (P2's stand-ins read `Allocates`). **Kept, followed (2026-11-16, wt-factsreg; mine)**: a
  callee keeps what it is given only where it stores it, hands it back by reference, or gives it on to a keeper - not
  by writing through it, aliasing it, or handing a view of it back in a value; a value made of a reference to a local
  (a constructor's, `Mat(acc, 0)`, nested or not) keeps it exactly where that value goes; a fixed array converted, a part
  sliced, a parameter or an outer local given a joined task (P1a), an extern's argument and one a function value's
  type writes no `keeps` for (O17) are followed the same way - so oann's kernels and settle read allocation-free again.
  An atomic's or E39's LaneDots's written place is lent for that operation alone, as a call's writable argument, and a
  writable borrow a reference local holds (a lane `x op= v`'s target) is that local's alias (2026-11-17, wt-lanedst);
  an atomic load's operand likewise. A reference local whose value names two locals (`r mut T& = a if c else x`, a
  default, a match's arms) escapes both - its later uses may reach either (2026-11-17, wt-g42fix, found by the G42 review). A
  local lent or given to a body is kept only where that body keeps its storage - not where it keeps what a reference
  read out of it names (a job holding a workspace whose panels a deeper body's tasks take; RefsKept's storage question,
  2026-11-21, wt-chunkfacts).
  **Copies counted (2026-11-16, wt-facts3; mine)**: an array of a run-time length held by value copied out of existing
  storage (`pre := h.S`, `into.S = h.S`) or widened from a fixed one (T7b, T7c), a return copying one into its result's
  scope, and a call of a function handing back a view kept by its caller (D9h) allocate - each counted wherever written,
  lowering's views of stable storage in place of the copy not proved by the facts; a view read where it stands with
  nothing run before the read (`s.pops[i].In`, typed.Call.QuietRead) allocates nothing, lowering and the facts
  reading one judgement. The facts see D9h's views settled for the attempt (check.viewsForFacts).

### Errors

- **Error sets and `?` (R1-R8).** `fn f(params) Ret ? ErrA, ErrB`: result first, error set after `?` (the user's call).
  `error T.WORD` raises; a bare unhandled fallible call is a compile error.
- **Errors declared where raised; `?` always written; no flags (R3b, R1d, R23, R23a, T19; the user's decisions
  2026-10-31, QBZ).** `error NotFound` with nothing of that name declared declares an error of its module (one value:
  `catch NotFound`, `? NotFound`, `$e`); capitalized exported, lower case private. Named sets list them (`type
  LookupError error NotFound, Ambiguous`). Every error name is CamelCase. A function that can fail writes `?` (R1d). A
  raised name one edit from another error of the module is an error with did-you-mean. A `Bool` among several results
  (R23) and a `Bool` result beside a `mut T&` parameter (R23a) are errors naming `? E`.
- **`?` alone infers the set (R1a, the user's call 2026-10-17: "Do 2", Zig's); every error has a type (R3, R22).** A
  bare `?` is what the body can fail with - a least fixed point over calls; it may come out empty. `? E` is a promise
  the body is held to. A function type and a trait method write their set (R1b); a named function fits a superset
  list. The default error and bare `error` are gone (the user: "error should always require an actual error"). **Words
  in a set (R1c, 2026-10-17):** `? ListError.EMPTY` names one word, and `catch` is judged word by word (R14).
- **`try` handles what fails as written, and nothing else is checked (R8, E15a, E24, the user's design; `checked`
  removed 2026-10-25, the user: "one error system: try").** A `try` takes the whole expression after it, up to its end
  or the first `catch` (E24, the user's call 2026-10-25); it covers every fallible call and operator in it and never
  turns a check on; one covering nothing is an error (not in a generic's body). To cover less, parenthesize. What
  `checked` checked is now a call that fails: `try a.Get(i)`, `try a.SliceOf(lo, hi)`, `try x.Narrow<I32>()`, `as`
  (`CaseError.WrongCase`), and `std/arith`. Plain `/ %`, indexing and conversions stay unchecked. `for x in try c` and
  `try join` stay; no `try { block }`.
- **`!` ends the program on what fails as written (E35, the user's decision QV).** `f(x)!`, `(f(x) + g(y))!` - `try`'s
  reach, no checks; a failure fails the running test, else prints `FILE:LINE: io.Error.W` and ends with status 1
  (no core, S18); needs no `?`.
  While compiling it is an abort. `spawn f(x)!` ends the program from the task's thread.
- **Operators may fail (E31, E31a, the user's calls).** A plain operator method (all but `Len`, `Eq`, `Str`) may
  declare errors, making the operator fallible as written (`try a - b`, `try x[i]`).
- **The prelude's errors of the language's own operations (R20, 2026-10-25):** `ArrayError.OutOfRange`,
  `NumberError.Overflow`/`Invalid`, `CaseError.WrongCase`, `ArgumentError.Invalid` (a function's check of a requirement, D17);
  `Exhausted` is the loop protocol's. Nothing else is built in (QO3 withdrawn by the user).
- **std fails with its own errors, never ends the program on a caller's mistake (R22, QO4, the user: "No std function
  may ever exit").** `ListError`/`VecError`, `MapError.Missing`, `TextError`, `ArrayError.NotFound`, `ChanError.CLOSED`,
  `StatsError`, `RandError`, `JsonError.UNEVEN`, `NumberError.Negative`. Language guarantees still abort.
- **Catch clauses (R9a/R9b, R11, the user's calls).** Any number, in order; an item-less `catch` takes the rest; in
  value position each clause leaves or gives its own `default`; errors no clause names propagate. `try f() default d`
  is gone. **A default takes the whole expression after it (R9a, 2026-11-15, the user's decision via the
  coordinator)**, as a `try` does: `catch default "none: " + $k` is the joined text; `(try f() catch default 0) + 1` adds.
- **Error types are declared as types; named sets; a clause names what it took (T19, T19a, R11b, R3a, 2026-10-25, the
  user's decisions QAM and the clause-only names of the same day).** `type IoError error { Full, Denied }` (at least
  one word); `type LoadError error os.Error, ParseError { Timeout }` is a **named set** - members (flattened in order)
  plus words of its own; the same set as its members written out. **`catch os.Error e { }`, `catch A, B e`, `catch
  e`** name the error the clause took: `$e`, `e == Word`/`Type`/`Set`, narrowing as S8d, `match e`, `error e` (R3a, held
  to the function's set). A spawned call's clause names no error.
- **Errors as values (T20, R3a, R11b, 2026-10-26, the user's option (b)); kept: QCY "keep errors as built then",
  2026-11-07.** An error type or named set is a value's type everywhere but a function's result: parameters, fields,
  locals, globals, elements, type arguments. Values: words written, `null` (no error, the zero value), a catch name.
  `==`/`!=`, narrowing, `match` with `case null`, `$e`, a supplied Hash, `error e` raising a held value; raising null
  stops the program. No arithmetic, ordering or number conversion. A value of a wider set fits a narrower one only
  after narrowing.
- **Errors carry data (T19b, R3b, T20, D17, S13b; docs/errdata.md, the user's decisions of 2026-11-07 "Yes, sure. Let
  errors hold values." and the three after).** A word may carry plain data, `type ParseError error { Bad(line I64, col
  I64), Eof }`, raised `error ParseError.Bad(l, c)`, read where the error is named (`catch ParseError.Bad e { e.line
  }`), matched as an enum payload, rendered by `$e`, compared and hashed by word and payload. **An error raised by
  name carries data too** (`error NoKey(key)`), field types settled by the module's first raise. **Methods on error
  types** (`fn (e ParseError) Where() String`). **`ArgumentError.Invalid(what String)`** carries the failed condition.
  Programs without payloads pay nothing. std errors carry paths, positions and keys.
- **Errors are errors (the user's rule).** Nothing returns a value beside a flag: iterators fail with `Exhausted`
  (`Next() T ? Exhausted`), `Map.Get`, `Find`, `Pop` fail with their errors.
- **`main`**: no parameters or result, any error set or none (QU); an escaping error leaves main's blocks as any
  function's, then prints `unhandled error: T.W` (and its trace, S18d) and exits 1. `os.Args()`/`os.Env()` give the
  command line (B4a).
- **Where errors may be raised (R3, R10, R14).** `error` is valid in an ordinary function and a constructor, never in
  a `test` or `destruct`; the `try ... catch { }` statement discards the value. A run-time array length out of range
  aborts (D14b), out of memory aborts (D14c).

### Memory and scopes (§8)

- **Memory lives in scopes (O1, O2).** Each block is an arena, reclaimed in one step at its close; globals live in the
  program's scope (O1b). The arena aligns by size, 64 at 64 bytes (O8a). The chunk pool is per-thread size classes
  bounded by 256MB (RAM/8 where less) with an LRU (O8b); `os.ReleaseMemory()` gives the caller's and the shared pool back to the system at once, for a program that has just let something large go (29 Dec 2026).
- **Scopes inferred, none written (QCB, O28, the user's decision 2026-10-30: "Yes, do this scoping rework").** Every
  scope marker is gone (`&x`, `&return`, scope arguments, `outlives`); the compiler places each value in the
  shortest-lived scope every use allows (region inference over the whole program), a value kept longer built directly
  where it is kept (QCR (1) reversed the no-extension rule), never a hidden copy. **No manual scopes at all (the user,
  2026-10-30: "make manual scopes impossible")**. A block stays a scope (the user, 2026-10-31): what it built that
  nothing outside keeps is freed at its close. explain/doc/hover print the obligations as `# scopes: a outlives b`.
  A reference is a bare `&`; every reference parameter has an implicit scope (O4b); a result lands where the call's
  result is put (O18a) or, handed back from what an argument refers to, lives where that does (O13). Scope analysis is
  compile-time only except the address lookup below (the user, 2026-11-01: "keep scope analysis compile-time only").
- **The scope of storage is found at run time from its address only where no call knows it (the user 2026-11-08: "Yeah,
  do runtime building scope findings with just looking up the base address"; "Never do program scope callbacks").**
  Aligned chunks, a lookup for large allocations, nothing stored per object; no program-scope fallback anywhere, and
  derived scopes (O23a) go where the hidden scope argument and the lookup cover them. **Built as O29 (round 6 of
  docs/fnvalues.md, 2026-11-08):** chunks up to 128 KB in aligned slots of one reserved range, each header naming its
  scope, larger ones in a sorted table, `__olang_scope_of`; a build into a scope of several (O12, O25i), a derived one
  (O23a), an untraced one (O11) or a reference `Str` receiver's (E11c) is placed `Found` and built where the storage
  it goes through is found - from a reference read again with no effect, or the call's own argument. **Derived scopes
  passed (O23a, C1, round 8, built 2026-11-09, mine within the user's decision):** a directly called function or a
  destructor building into a derived scope takes it as a hidden scope parameter after its type's (`typed.Scope.Passed`,
  `VarKind.Derived`); a call that knows the argument's binding, or a holder's drop knowing its value's, passes it, any
  other call null, and the body then finds it (`__olang_scope_or`). Generators, lambdas, `export fn`s and become chains
  take none. The measured loop (docs/fnvalues.md 11.1): 183 MB to 1.7 MB. **The fallbacks closed (2026-11-09, wt-fallbacks,
  mine within the user's decision):** a derived scope with no root of its own is found from its field read through the
  parameter (a value argument holding two references included); a twin's capture its caller's records disagree on, from
  the adapter's instance or lambda capture written at the call; a task's result into a place of several scopes
  (o12spawntarget) is placed `Found` as the plain assignment is, looked up in the spawner. **The last ones (2026-11-13,
  wt-leftA):** a field of a parameter the body assigns is the derived scope of the parameter whose argument the version
  read holds (O25i - another parameter's after `h = other`), its root read as the body is entered; a capture of a
  function value held in a local never assigned again is found from what the value was made of; an `Inert` scope is
  the frame's. None remains.
- **A generator's walk is built where it is held (D18b, S20; 2026-11-09, found by R6+R7).** `g := gen(r)` lands in
  `g`'s block, never in `r`'s referent's scope by the call's obligations, so a walk left part way is let go as that
  block is left.
- **A reference never narrows (O25, the user's decision).** A local's type says where it lives (O25a); `:=` takes its
  initializer's scope; exactness is required only where something can be stored through (O25g). Copies of
  reference-holding values keep their references where the source's are (O25h) - a `:=`, a walk's name and a match
  binding owning storage beside them included: the copy's own storage is its block, its claim the source's references'
  term (scope.ownCopy's copyLocal; wt-walkref, 2026-11-25), so an element referring into its own array is copied out;
  what is stored into a part of the copy holding no reference is built in that block too (scope.ownPart; wt-revfix1).
- **A reference local typed per assignment (O25i; NLL DECIDED 2026-11-03, the user: "Yes, there's no point in omitting
  this").** A reference local, parameter or function-valued local gets a version at its declaration and every whole
  assignment, holding the value's exact scope; each read is judged by the versions reaching it.
- **Storage kept for a view (O27 as placement, the user's QCR (1a) 2026-11-03).** A view of storage (slice, borrow of a
  part, what a callee hands back of an argument, closure) kept where that storage does not live has the storage built
  where the view is kept. A value holding a destructor whose storage is placed this way goes with it, its destructor
  run where that storage's scope closes (O15; the user, 2026-11-08; built 2026-11-08, ViewKeptDestructor and
  PartKeptDestructor gone). `-memory` lists each placement (B18), saying where such a destructor runs.
- **Obligations (O10b/O10c).** Inferred from the body, held at every call to the callee's whole body; temporaries built
  where the obligation says (O18b/O18c).
- **A returned local lives where the result goes (O26a).** A value or reference local the function returns, or that
  flows into what it returns, lives in the result scope (Go's escape analysis, static), including through a returned
  lambda's captures; one returned only whole, by value, whose storage nothing names past the body keeps its own slot
  in the frame (Plan.RetFrame, freeing gap 19, 2026-11-15). **A by-value parameter the body returns** follows it (below):
  returned only whole, its slot stays in the frame (RetFrame) and its growth goes to the result scope. A constructor field given a conditional or a match is the
  instance's slot (C2d, E28). **A call's writable reference result lands in a parameter's derived scope** where its
  obligations say (O18c, oann's learnerarg, 2026-11-15), a field so landed in going back where its callers cannot show
  what that asks. **A call read a part of on the spot** (`f(x).Efforts`) is a temporary of its statement where nothing
  keeps its own result, not landed where an argument lives (`scope.ownResult`, 2026-12-22, mine). **A getter's writable reference to a global** is the program's scope wherever the call stands: a callee
  whose summary holds its result scope exactly to the program's (and builds nothing there) binds it so (O10c, oann's
  device.Dev, 2026-11-18), the call asking nothing of its caller. Its value is existing storage, never a temporary
  (O18c, `scope.staticCall`, 2026-12-23, mine), so a call it is passed straight to builds there, and a getter handing on
  another's, a trait's method among them, holds its own result to the program's too - which makes such a method refused
  through an `any` (T32a), where it was accepted and what was stored through it freed early. **A choice of calls given as an
  argument** has each land by its own obligations (`scope.choiceVal`, 2026-12-23, mine). **A value built by a call that holds
  such a reference** is built in the program's scope (`scope.heldToProgram`, 2026-12-23, mine).
- **A kept local is built where it is kept (O28, O17, D9i; item 17, the user's decision 2026-11-03: "creating it at
  the scope of the thing we're storing it in").** A value local kept by reference past its block or turn, or copied
  whole at its last mention into longer-lived storage, has its storage placed where it is kept, a new value each time
  its declaration runs - but not one a constructor's instance views (D9h, `S(m)`): that instance is copied where it is
  kept, the local only read for the copy and left in its block (O8f, gap 17, 2026-11-25). What such a copied instance
  views of its arguments the constructor only reads - a value local's copy, a call's value - is built in the innermost
  scope open, read only until that copy is made, never where the instance's local lives (wt-liftcopy, 2026-11-25).
  Early freeing's feeder (a local built from its declaration on in the region of the place its last-mention copy goes
  to, moved there) is never one a part of which is given storage after its declaration (`s.Model = Models[i]`): that
  value is built where the local lives, and the move left it there (wt-winglobal, 2026-11-27).
- **A fresh value given to a reference is built where the reference goes (E12c, O6; 2026-11-23, mine).** A text
  (`v.Push($s)` into a `Vec<String&>`) or a call's result whose callee hands back no view of its arguments
  (`v.Push(b.ToString())`), promoted to a read-only reference to a run-time-length array, is built in the reference's
  scope and the reference is its pair - not built and then copied there, the first copy left until the scope closed
  (a text adopts the reference's scope; a call's result only where the plan already passes that scope for it; in the
  region of early freeing's the reference is the value of, a text the plan builds there, or a call's result from a body
  that hands back the start of an allocation - `StartsAlloc`, a function fact derived while lowering, least fixed
  point: a text, an array made, a local holding one, a copy or conversion of one, such a call - as the region is found
  from the word before it; a callee's `Trim()` of its own text stays copied). A conditional's value is each arm promoted
  (`promotedCond`), so its chosen arm is built in place where it is fresh; a try's call (`try f()`, `f()!`, no default - into a region of early freeing's too, the plan following it to its call)
  is taken as its call is, and a try with a default is its call and each default promoted (`tryAt`). Lowering only
  (`promotedFresh`); a by-value argument never had the double copy.
- **Lending (O17, O17a, O17b; R1 of docs/refusals.md, 2026-11-08, mine within the user's decisions).** A split value
  (references living elsewhere than its storage) is lent where its references live, so a callee builds where they hang;
  its own storage is lifted there too only where the callee keeps it (stores, captures, returns or hands on the
  parameter itself), a local built there each time its declaration runs - not "always lift", which would hold a copy's
  header per call. A constructor keeping the storage in its instance but neither storing into it nor building through
  it (a view, `View(r, 0)`) is lent the storage as it is (2026-11-28): a keep past it fails a relation at the call, which lifts it;
  lifted where its references live, a destructor-bearing local ran its destructor only as the outer scope closed.
  Held by reference or sliced (O17a), its local is lifted likewise. Refused only where nothing can be
  placed (a by-value parameter's storage); where its references live is one of several, O29 finds it.
  A local declared from a constructor's instance holding a parameter (`w := W(v)`) is no keep by itself (O17c,
  2026-11-18): what is done with it is done with the parameter's region; a lambda capturing it keeps the region (review3).
  A reference converted to `?&` or made an `any` is the reference itself where it is kept (review3).
  **What a call's tasks are handed is not kept past it (D16d, D16e, O17; 2026-12-23, mine; `transient`, `ocLambda`,
  `ueLambda`).** A lambda or a Call adapter made for a callee that calls it in tasks it joins, hands it to them or wraps
  it in a lambda of its own lives in the caller's frame, one spawned where it is written in the join's scope; a value a
  task or such a lambda uses keeps its own storage only as their bodies do; a call through a value whose functions are not
  all known keeps the argument's own storage only where its type's bound or the argument's own type could
  (`valueKeepsSelf`, `reachesOwn`).
- **Binding halves and moved field bindings (O17, O25g, O25h, O28, O15; review A's over-rejections, 2026-11-09, mine
  within the user's decisions).** A callee keeps a lent value's own storage only by storing, returning, capturing or
  handing on a reference to it or a part of it - a reference local or slice of a part used only so (Vec's room), an
  element moved out or ended in place keeps nothing. The slot's half of an exact store (`Push` of a value holding a
  writable reference) is a binding (a relation marked Bind): it moves where the lent local's references live, never its
  storage, so `vv.Push(mkv(i, t))` leaves `vv` in its block and its destructors run as the block closes (they ran as
  main closed). A Mark.Of field of a value local this function's constructor made, given a longer-lived reference
  (`lg.log = out`), moves its binding: the constructor's argument is placed where the new referent lives (O28) and the
  instance bound there, the local's storage and end staying put - which answers the refusal audit's question 4 for
  locals by placement, o25gfieldbinding now a program; aliases through elements (o23aliaswrite, o23aliasmethod) by
  field sets (below). `w := v` of a unique by-value parameter stays O17a's error (its storage is the call's), now saying to take
  the value at its last mention (`w T = v`, T13b).
- **Field sets (O23, O23a, O25g, B3i; W4 of docs/wholeprog.md, 2026-11-10, the user's yes to question 4).** Through an
  element or another instance's field, a field viewing its constructor argument's referent is bound where the storing
  body's own constructor calls bound it - one scope or an O12 set: reads judged against the shortest, stores against
  the longest (placed there where they can, O28), builds found at run time (O29); a call through such an instance
  resolves its callee's derived scope the same way. Known only where every instance the body reaches is its own (no
  parameter, capture, global, call result or writable call argument reaching the struct), else O23's error. A module
  compiled apart into the object store is precompiled: a store through such a path into its field is refused at the
  store, naming the field.
- **Kept through an obligation, a store or a payload (O28; R2 of docs/refusals.md, 2026-11-09, mine within the user's
  decisions).** O28's "built where it is kept" is reached through every way a statement keeps a value, not only a
  store: a callee's obligation (O10c) - a value the statement holds for itself included (E31b's held index, a borrow
  held for an inner list's SetAt, a call's value copy a callee keeps a view of) - a part read off a call's result (the
  call lands where the part is kept, O18c), an instance's argument a store keeps (C2d), a closure local, an array copied
  into an `any` (T32a), and two target locals of one `spawn` (P1g: lengthened to the longer). Only what was refused moves;
  compiler/'s and bench's IR are unchanged. rv3roclone stays refused: a read-only list's elements pushed into a new
  writable list is what T25c refuses outside a generic, and the instance's lower side is untraced, not too short.
- **By-value parameters and match bindings kept longer (O28, O14, C2g, S13b; R3 of docs/refusals.md, 2026-11-09, mine
  within the user's decisions).** A by-value parameter kept past the call - returned as borrowed, given as a function
  value through its Call, held by the instance or by what a reference parameter reaches - has the callee's copy made at
  entry where it is kept (the result scope, the instance's, a parameter's, the program's), deep through what it owns:
  one body, no change to how it is called, so it works through function values. A match binding kept past its clause
  has its copy made where it is kept, as a local. A generator's parameter and one holding a destructor value keep their
  frame. compiler/'s and bench's IR are unchanged. The caller building a fresh argument there directly (the copy
  left out) is not built: an optimization. A by-value parameter the body hands back whole, holding storage, lives
  where the result goes as a returned local does (O26a, `Scoper.paramsReturned`), so what the body grows it by outlives
  the frame (2026-12-13, found by Eldprov): handed back only whole with its slot named nowhere past the body, its slot
  stays in the frame (RetFrame); else its copy is made there at entry (R3).
- **Tasks' storage at the join's level (O28, P2, P4a, D16e, E31b; R4 of docs/refusals.md, 2026-11-09, mine within the
  user's decisions).** Storage declared inside a join that a task is handed, calls through or captured (an argument, a
  lambda and its captures, a clause's captures, a closure held in an instance, an enum payload) is built at the join
  block's level, a new one each turn, as is a call's value copy lent to a task and a handle `x[i]`'s copy a task calls
  on (refused then only for what the unspawned call is). A destructor value placed so ends as the join's block closes.
  A for-in's copy of an element stays refused (the loop's own slot). Found on the way: a call's value copy lent by
  reference to a task was built in the loop turn's block (a use after scope). compiler/'s and bench's IR are unchanged.
- **Constructors (C2d, C2g).** A bare field lives with the instance; an argument binds the instance only where the
  body can make it hold it; a constructor's top level allocates into the instance scope. A field given a lambda or an
  adapter lives where what it captured does.
- **A shared field has a binding of its own (C2d, O28, O23a, O23b; field scopes option B, docs/fieldscopes.md, the
  user's call 2026-11-23: "Yes, build this").** A helper's writable reference to a context it stores through (a bare
  pun such as `lowering`'s `L`, `Pass`'s `C`) no longer pins the instance where its referent lives: where C2d's equality
  would lift an instance above what its other uses need, the field inference gives the field the argument's own scope,
  the instance asks only to be outlived by it, and the exactness O25g needs is the field's - stores through it held to
  the binding, builds through it built there (a hidden scope argument; a temporary argument built in a callee's derived
  scope through it), O29's lookup only where no caller knows it. O23b: where an instance is reached through an element,
  another instance's field, a global, an `any` or an unfollowed capture and a store, build or call there needs the
  binding, the declaration keeps none, for the whole program (today's equality) - a superset of the programs accepted
  before, never placing anything later; except a build through an unfollowed capture's field (a lambda passed as a
  function value no judging follows), built where the field's referent is found at run time (O29, wt-fnvalbuild). Per
  instance where the instance is held in an element (the user's call 2026-11-26; wt-o23bi, docs/freeing.md 2.4): the
  declaration is pinned instead - each store of one of its instances anywhere but into a whole local asks its binding
  exactly where the place's references are (a by-value parameter's binding a derived obligation its callers discharge,
  O22), so a read through an element, a copy of one or a result handing one back knows it, and instances held
  elsewhere keep their own binding; no scope word, no run-time cost. Still given back for the whole program: a reference
  held in a field (the self-build's ten), a payload, an `any`, a capture. A closure's capture scopes are the plan's (`caps`) in the evaluator as in
  the native code, never the environment's for a capture held by value. The compiler's helpers: `lowering` holds the scope pass's plan by reference
  (`Lowerer.planFor`), `explain Lowerer.LowerKey` says "lw outlives return" alone, and the cold self-build's lower+emit
  peak fell 3814 -> 2990 MB. What a call, a match or a temporary argument builds for a place in such a scope is built there (`buildable`,
  2026-12-22), and a value local lent to a constructor keeping it is lifted to where its references live where something
  can be stored through the parameter.
- **Scopes belong to one thread (P2, decision 48).** A task's scope arguments are private stand-ins folded at the join. A stand-in is made in the join block's own scope (P2b, 2026-11-17, mine), so a loop of joins keeps nothing; what
  may outlive the join - a closure, a generator, a scope handle - holds its keeper, a forwarder made in the stand-in's
  storage (handed to the parent at the fold) - a closure built in the function's own frame or blocks, gone before the
  task ends, the stand-in itself (`fnEm.closure`, 2026-12-23: a keeper cost 4 kB a task) - and regions made in a stand-in become the parent's at the fold.
- **Letting go (O8d, round 3 of `docs/memory.md`, 2026-10-18; the user's QAB: "the user should not have to deal with
  it").** Storage a place lets go of while it was its only holder may be reclaimed then rather than at the scope's
  close - the compiler's optimization, unobservable but in memory, never running a destructor early (O15). `own`,
  `take`, loans and borrowed copies are removed. Early freeing keeps wherever a fact is missing (function values,
  externs, tasks, destructors - a function value not followed is any function of its type the program makes values of, O8d1);
  `-memory` (B18) lists what keeps and why. **In every module (W2, wholeprog 2.1,
  2026-11-08):** the decisions are the whole program's, and each module's code reads its places' as link-time constants
  (weak `false` where read, `true` defined by the root's decisions object, folded by LTO), so objects stay the same in
  every program; code in the root's object has them written in **A global is a place like any other (2026-11-09):** a mutable
  global holding an owner or a reference, given another value in a function, builds each value in a region of its own,
  released as it is given another; a local copied whole into one at its last mention stays in its block (no O28 lift
  into the program's scope, which never closes). **Feeders (2026-11-09):** a local stored whole at its last mention
  into an owner field or global by a statement of its own block is built in that place's next region from its
  declaration, its calls' growth there too, and moved in - no copy; elsewhere (a conditional store) as before. A copy
  made for an owner part beside other owned parts (a `Map` entry's value beside its text key) is split: the part in
  its region, the rest where the region's parent is. **A text alone (2026-11-13):** where an entry's text key (or text
  value) is the only storage it owns, the text is built in a slot of the map's scope's class lists and put back where
  the entry is removed - no region per small text. **Freeing is a guarantee, O8f (the user, 2026-11-15: "It's
  important that we do actually free when we can, and I want this to be provably the case"; no free or destroy
  keyword; docs/freeing.md):** where O8d's conditions hold, a let-go IS reclaimed - an assignment of a local, field,
  global or element, a removal, a `Put` or `SetAt` replacing, a turn left, a destructor value ended (a mutable global is a
  candidate place in every program, assigned there or not, so its module is reused between programs - B3i, 2026-12-27); a place keeps only
  for a condition (not made for it, kept elsewhere, a view in use, a task or C calling back, a destructor to run). **A writable reference handed to a call (2026-11-29, mine):** an owner whose value a call changes in place
  (`a.Store.NewId()`, `v.lines.Push(x)`) stays sole where the callee's summary (free.parSumOf, a fixed point over
  the calls passing the reference on, a cycle pessimistic) shows that what it stores through the reference is only new
  storage built in that parameter's scope or the referent's own; the call's scope variable is then passed the owner
  value's own region (RegionKind 4, MIR OwnerRegion: anchorRegion, else a fresh kid region settled after the call). A
  store of existing storage, of a nested owner or of the whole referent, a lend to code that is not a body, a task or a
  site claimed by another region kind, or a struct a split array's element may hold (splitHeld; its parts go by their own paths) keeps it. A store
  into a part of a global's value (`S.text = x`) changes it in place as one into an owner local's does (`free.reach`,
  2026-12-23, mine). **References that are not kept (2026-11-29, mine):** an argument of a C library function that keeps none of the pointers it is given (typed.NoKeepExtern: memmove, strlen, read, ...) does not escape; nor does a callee's parameter it stores into an instance a constructor call of its makes (`reader(text)` in json.Parse) - judged as that constructor's own store, as a non-parameter argument already was (free.parStoredOut). **Captures kept in the frame (2026-11-29, mine):** a lambda's or generator's capture of a reference or function value is no escape where the lambda keeps it in its own frame alone (free.genCapStays); the function value carries what it views, judged where it goes and as a viewer after a let-go; a generator's Next on a for-in's hidden local lets go of what that generator's body does (genAt), and a lambda local given one lambda is called as its body (fnAt). **Tasks, condition 3 by origins (2026-11-21, mine;
  docs/freeing.md):** a program with tasks frees what no other thread can reach - what a task's code (destructors,
  Str, Eq, Hash among it, a spawn's target) gives a value or lets go of keeps, and a let-go in a join's code keeps
  where that join's tasks are handed a reference (a by-value argument its callee keeps nothing of is the task's own
  copy, made in the join's arena - before, in main's frame, ~63 B a spawn for the run) or store into anything but a
  local, or a task of that join reads or stores into a global that may reach the place (by type: the global's own
  place, the containers its value holds by value or through a reference, the places holding by value a type a
  reference in it names; a non-`mut` global whose initializer reaches no other global reaches nothing where its
  references are read-only - 2026-11-24, mine); a task calling through an `any` or a C function pointer, and C given a
  function value, keep everything, as all tasks did; one calling through a function value, or that is one, runs any
  function of its type the program makes values of (O8d1, `free.made`/`fits`, 2026-12-22, mine). **A joined task's results handed to the spawner at the wait (the
  user's call, 2026-11-23, option (c) of docs/freeing.md 2.4's question 1):** the regions a task makes in a stand-in go
  with it as the wait folds it back (runtime.ll's kids_move; a part's too, folded at its root's close), and a region
  released on another thread than its maker's gives its storage back to that thread's **home** - a lock-free list per
  thread, pushed by any thread, taken whole as its pool runs short (O8b, P2). So condition 3 narrows: a task's code lets
  go of what it likes where it lets go only of what it builds (`free.ownBody`: plain values or read-only references to
  values holding no reference, no global, no write through what it is given, no function value, no spawn - its calls
  and nested spawns cut from what a task passes on, `taskLets`); a spawn target's type places keep only where the join's
  own code lets one go (`joinTargets`), unless the result is built where no wait hands it over (the program's scope, a
  scope found at run time, a clause's default that may build beside its value - writing through its captures, a global, a function value, a spawn; a
  default is built in a stand-in of one local target's storage, or for several of the call's result scope, handed over at the wait - `mir.Task.Default`, `free.ownDefault`, 2026-11-25; the handler itself built at its join, or where the targets are where its default hands back its capture - `scope.fnVal`, wt-revfix2); only a
  body an entry reaches starts tasks. Places are by type: one task-shared value of a type keeps every value of it.
  **A spawn's target local declared outside its loop (review12 F3, 2026-11-23, mine):** an owner local, given each
  task's result as an assignment's target is - its let-go the spawner's, at the spawn, before the task starts, judged
  against its own join's tasks reaching the spawner's storage (`spawnGoes`), not what they build. Where every task
  writes it (none fails into its join, P4d; no clause default that could be existing storage) and spawns alone give it
  values, and it is sole, the spawner releases its old value's region (by its anchors, or the handle kept beside it
  where it holds nothing) and hands the task the region made for the new value whole (`mir.Task.Fresh`,
  `__olang_standin_or`), adopted as the worker's (its storage goes back there, O8b); else it keeps, and `-memory`
  names it (before, it grew ~9 KB a turn with `-check` counting no keep). A text or array target keeps (named). Only a
  region whose making is decided sole is handed whole - where a place's decision guards it (code outside the root's
  object), `mir.Task.FreshGuard` is read at the spawn, else the scope is the region's parent and gets a stand-in. A
  value's region let go of empty while its anchors name a region made inside it (a builder's part built by a callee
  where the result goes, `Box(build(i), i)` returned) first has that kid moved out to its parent
  (`__olang_region_settle_in`; the evaluator's `settle` likewise), so the part is released with the value, not with
  the empty region (checks' freeing `builtinside`). An owner's region is the one its anchors name together
  (`__olang_region_join`: the outer where one is inside another, else the nearest region both are inside; the
  evaluator's `regionJoin`), never its first anchor's alone - a field given a value of its own after the build lives
  in a region made inside the value's, its other fields where the value was built (checks' `ownerfieldsjoin`). **C calling back, condition 3 narrowed (2026-11-24, mine; docs/freeing.md):** the export fns C may call (given to C, a
  library's, or with C of the program's own) run as tasks' code with no join - one reaching a global or code not known
  keeps every place, else what it lets go of on storage it did not build keeps; only a function value given C that is no
  export fn keeps everything; `os.RunOnStack`'s function is a call (`f()`). A lambda's call through what it captured (its
  maker's parameter or capture, never assigned) is judged where the lambda is written as an argument, as the maker's
  call through it; functions named as values and lambdas are no task roots (the walks judge every call through a
  value). The compiler's self-build frees 538 of its 1007 places at once: spin's ticker task beside `drive`'s join
  reads only numbers, a text and constant text.
  **Condition 6 and the owner rule per value (the user, 2026-11-23: "do vectors and views not per type, but per
  instance"; 2026-11-25, the design mine; docs/freeing.md 2.5):** places and their decisions stay per declaration
  (one link-time constant, B3i); what is judged per value is why one keeps. A view of a by-value local's own storage - a
  root reached by nothing but its names in the body's text: nothing of it escapes or is kept by a call, it is never
  moved out, its storage its own - is in use across a let-go only where that let-go's call or place names the root or a
  local holding a view of it: `for x in base: other.Push(x)` no longer keeps every `Vec<I64>`'s growth. A view across its
  own value's let-go keeps the place for every value (no run-time mark: the per-value pin is a cost on every store into
  the place, not built). An owner's slot place no anchor of its type is at (a `Map`'s keys) no longer keeps with the
  owner: its keys are built in the owner's region, which the slot release leaves them to. O23b is per instance for
  instances held in elements (2.4, wt-o23bi); through a reference held in a field, per declaration. The pin and per-value views rooted at a parameter, field or global:
  not built, kept so (the user, 2026-11-26).
  From the let-go's side too (2026-12-06, Eldprov's arithmetic engine): a call writing through its receiver alone,
  reaching nothing else, whose receiver is such a contained root, lets go only of the root's own storage - a viewer, or
  a read in the statement, through a local that is not one of the root's names is not in use across it, whatever that
  local views (a parameter's element included): `t :~ s.rows[r]` across `m.Push(t.C[k])` of a fresh `m` no longer keeps
  every `Vec<Rat>`'s growth (free.instOwned).
  A let-go the compiler does not follow is a gap:
  `-memory` names it and `-memory -check` (B18a; `-check` alone in a build) fails the build on it. **Memory that does
  not grow (2026-11-28, the user: "this has to be a guarantee"; B18c):** `assert not main.Keeps` (any function's
  `Keeps`, G42) fails the build on every place kept, gap or turn row in code that function may run - declared by a
  program, not the default (switched on for all by treating main as asserted in `keepsAsserted`). **C's threads and
  C calls (2026-11-28, mine; O8d condition 3):** an export fn C may call keeps what a global it reaches may reach
  (globReach), not every place; a C call that may call back is a call of each export fn - an OAgent core using
  OpenSSL from a pthread freed nothing (501 places) and frees 174. **Captures and local copies
  (2026-11-21, mine; docs/freeing.md):** a value a lambda captures is the lambda's own copy, its parts split, made in
  the innermost scope open where a lambda held in the frame is made (before, the frame's scope: one copy a turn for the
  run); a plain local given a copy of a Vec of structs or a field of a view call's value has its parts split too; a
  trait value of a read-only reference is an alias of the reference. **Owners holding themselves (2026-11-21, mine;
  docs/freeing.md):** a struct holding itself in a Vec (`T{a Vec<I64>, kids Vec<T>}`) is PartsOnly, found as the
  greatest answer; its split copy and its let-go's release recurse at run time through two helpers of the type's
  (Split, Release); a field read into a local assigned again (`nm = v[k].n`) splits that copy at each assignment; a call
  given plain data alone and reaching no global lets go only of what it built (no view of the caller's is judged
  against it), nor does a call let go through a place lent to it writably; an empty array left in a part region is made
  zero bits so its region is released at once. **The oracle, `-free late` (B18b, 2026-11-19, mine):** a build with early freeing off (no
  root decisions: every place keeps until its scope closes); its output must equal the usual build's - checks'
  earlyfree and freeing compare both at a small size, and reviews run their probes both ways, since the build,
  `-sanitize` and the evaluator share the releases and agree on a wrong one (review5 F1). Built 2026-11-15:
  text and array locals and globals are places (`s = s + $i`: 850 MB to 13 MB), an immut array replaced whole (a slice
  of its old value had read the new), a task whose callee builds nothing given no stand-ins (oann's joinleak), the
  joiner sharing its pool at each join, a temporary only a call needs built in the block (oann's tempref); round 2: a
  struct local's constructor copy built for its parts (`d.text`, `m.w`), a local declared with no value a place, a `Map`
  entry's text parts (a key beside a Vec, a text value) and an array's text elements each built in a slot and freed
  alone (a removal, a `Put`, `a[i] = v`, `SetAt`); round 3: **part regions** (docs/freeing.md 2.1) - an array a struct
  holds by value (a Vec's buffer, a Map's slots, a text field) is built in a part region, released through its address
  only where it is one, and an owner's release reads its anchors' part regions as its own: a Vec's growth frees in every
  program (an owner holding a Vec whole, a copy: no reason to keep), with no cost per operation or per copy (the
  400-byte-per-copy design, asked of the user, was not needed); an element owning storage only as such arrays of plain
  values (`Array<Vec<I64>>`) frees them where it is given another; a returned value local keeps its slot in the frame,
  its parts where the result goes (gap 19; text and values holding a run-time array too), and the locals a returned
  choice lowering copies reads whole stay in their blocks (`scope.dropCopied`), its copy built in part regions of its own;
  a region made in a slot scope (a returned text local given a second value) is released by the slot's let-go (gap 19,
  docs/freeing.md 2.4); a value built whole in a part region - a constructor's instance made for its text field's part
  place - is settled where it is built by that field's array, never by its anchors' home, the region the part region is
  a kid of (`free.PartLeaf`; a local given a second value, 2.4); a constructor's copy made where its result goes keeps
  no part place it holds (a struct's text beside its Vec), and an owner leaf held by value is no reference stored and no
  view, as a part place's value is (2.4, wt-checkfalse); one of several owner leaves (`return S2(a, b)`, two Maps) has
  each part place's array in a part region of its own, freed at the let-go, and one built in one region is a gap
  `-memory -check` names, never condition 1 (2.4, wt-twoowners); a view call's value read through a Len or a slice
  (`$v[0].name.Len()`, `v[0].name[0:8]`) is lent as a read where it stands, in use at no let-go, and a by-value
  argument's copy a callee may hand back a view of has its parts in part regions (2.4, wt-copygaps). A struct local whose
  type holds a reference beside its owners: what its references may view is told from the leaves it holds by value
  (origins per path), so a read of it after a store into it is no view of those, and a local holding its declaration's
  constructor instance lets go of its leaves where its block ends (2.4, wt-origins). A local lowering
  surely copies a view call's value into owns its parts (a `Map` value copied and changed frees, gap 18). Round 6
  (wt-freeing6): an element holding a Vec of text or a Vec of Vecs frees it all where it is given another - each live
  element's slot or parts released (a walk at the let-go, none per operation), a copy built in a part region split so
  the region holds its one array (its elements' storage in slots or part regions of their own), an occupy letting go of
  nothing (gap 17: 150 MB to 13 MB, 376 MB to 13 MB at 80,000 turns). Round 7 (wt-freeing7, docs/freeing.md 2.3): an
  element holding a Map frees it all (each live entry's key and value, then its arrays; a Map copied into an element
  split as a Put builds an entry - a removal from one had put back text that was no slot); a view read in an expression
  copies nothing (`v[i][2][0]`, gap 20), a copy it needs is the reading block's; a by-value argument's copy reads
  nothing in use. Round 8 (wt-freeing8): a copy's text is built in slots of where the copy goes, as the place's own
  stores build it, so a program copying a Vec of text frees it (copytext 50 MB to 12 MB) - made cheap enough first: a
  slot scope's allocation one call (`__olang_slot_alloc`) where it was a failed bump, two calls and 128 bytes cleared a
  string; 1,000,000 copies of 20 strings 152 ms in the arena, 156 ms in slots (238 ms in round 7). Gap 22
  (2026-11-18, wt-freegaps, wt-gap22): an element holding a struct with a Vec field by value frees what the field held
  where it is given another, in an array or through `SetAt` (`free.ReleaseLeaves`, `lower.partReleases`): the owner
  field's own region where its place is decided sole (released first, the field left empty), else its part leaves one
  by one; the free pass counts both among the element's let-goes, so a view in use across one keeps. A copy made for an
  owner place (`SetAt`'s) builds its parts in part regions (`free.OwnerSite`, `lower.ownerCopy`); a local lifted where
  its last use's copy goes (item 17) is moved there though that copy has a region, where the region is made only for
  its own owner or part fields (`free.MovesLeaves`), and keeps its own slot in the frame (`homeKept`); an owner's
  direct or field let-go judges views of its parts too (`goParts`) and releases them where it is not sole - an
  owner kept only for a change in place whose parts are flat and sole frees (`partsFree`). checks' freeing ownerelems,
  soleelems: 777 MB, +64 B and +1.2 KB a turn to flat, under `-memory -check`. A by-value argument's copy its callee only
  reads (`Preserves`) keeps no place - made for none, never let go through one (`free.preservedArg`); a fill builds each
  element's owner fields as stores into their places do (`lower.fillCopy`, `ownerField`: a region of its own where the
  place is sole, parts in part regions) - a run-time array's always, a fixed array's where it is a plain local's value
  built in a block, or a temporary built in a block and only read or lent through (an owner's region around it would
  be hidden by one inside, `free.plainFillOf`, `blockFillOf`); a fill of text or of arrays of plain elements builds each
  element as its place's stores do (a slot, a part region or a region of its own: `free.FillText`, `lower.fillText`);
  a conditional of new values stored is a store of each branch (`free.made`); and a fill of a value owning storage is its own copy, no
  view of what its item's owner places hold (`free.makeOf`, as a copy's); a by-value
  argument's read is no view in use across its statement's let-goes (`free.copiedArg`); a temporary lent read-only
  through its fields is no copy kept (`tempPlaceCall`). checks' freeing structelems, copyelems under `-memory -check`
  (wt-freecopies); fillelems (wt-fillcopy). A view call's value given as it is to a by-value parameter its callee only
  reads, of a call whose value holds no reference (`v[i] = v[j]`'s At, `put(v, i, v[j])`), is a copy made in the
  statement's own scope or a view dead within the callee's quiet window (`lower.readHere`): no value a store gives a
  place, no view in use across the statement's let-goes (`free.call`'s viewArg); elemcopies (wt-checkshapes). So is a
  view call's value a fill owning storage copies (`Array<Q>(n, v[j])`: `lower.fill`'s readHere, `free.makeOf`'s
  readFill); fillread. A copy of a value with several owner leaves, or a fixed fill no block holds (one returned),
  builds each part place's array in a part region (`free.ownersSplit`, `fillParted`; `lower.ownersCopy`): its owners keep
  only for that (RSplit), freeing through their parts; an owner kept for a change in place or RSplit whose value holds
  only part places, owners of such (an `R`'s `Q`) and Vecs of such frees through everything its let-go releases -
  nested owners' regions first, its Vecs' live elements' own, its parts (`partsFree` over `PartsLet`, `goParts`,
  `lower.ownerParts`); ownerpair, fillreturn, nestedowners, ownervecs (wt-checkshapes2). A view of one owner field kept
  while a sibling of the same type is reassigned keeps that type's part place (places are by type): a named view keep,
  never a gap. A temporary is lent read-only through its fields (`tempPlaceCall`) only to a call whose value holds no
  reference, or to the call a reference local holding its view only in its own block is declared with
  (`free.BlockCopy`): `x := v[i].a.View()` read, lent to bodies keeping nothing of it, read in a deferred block - At's
  copy (D9h), where one is made, goes into that block, dead with the local (viewlocals, wt-d9h); so too where the
  local is captured by a lambda a value local of its block holds and only calls, the lambda's body keeping nothing of
  the capture (`typed.LocalUses` holds, `free.keepsNone`), or given a task spawned in a join of its block (viewholders,
  wt-splitfield). The same holds for a value local holding the view through what its declaration's call hands back - a
  generator walking it (`g := each(v[i].a.View())`, review4 a6), its for-in walk too - where it is lent only to bodies
  keeping nothing of it and the call keeps the view only in its result, a generator's Next only in its frame, yielding
  no reference (`free.blockHolder`, `keptInResult`; genviews, wt-genview) - and for a view call's value given as it is
  to a by-value parameter its callee only reads, whose result the local holds (`z := filled(v[j], 2)`; argholders). A
  callee only reads a parameter (`Preserves`) also where its only escape is read-only references to it given calls
  keeping none past the call (`x.a[0]`, `x.a.Len()`: `lower.refsOnly`, typed.RefsKept.None).
  A plain value local declared with a view call's PartsOnly value (`c := v[j]`) has its copy built split
  (`free.splitLetOf`, `lower.ownersCopy`): its owners keep for RSplit; where what the call views is a local something
  writes, stores or lends to a body changing it while the local lives, lowering surely copies, and the pass takes the
  copy for no view (`free.unheldViews`), so a read after the element's let-go keeps nothing (copyread, wt-genview);
  captured by a lambda it still keeps as a named view (review4 a5).
  An array's run-time array elements of plain elements or of PartsOnly structs (a `Vec<Array<I64>>`'s, a
  `Vec<Array<Q>>`'s) are a part place by type (`free.elemArray`): each built in a part region, its elements' parts split
  (every copy of such an array, `arraysCopy`), released - its elements' parts first, by its length - where an element is
  given another or the Vec's walk lets it go (`arrayBuffer`); a walk's let-go of a Vec's live
  elements counts as a let-go of their place (`partWalked`), so a `Vec<String>` or `Vec<Array<I64>>` pushed to and
  given another value frees (arrayelems, wt-arrelems). A struct field holding such an array (`S{qs Array<Q>}`) is a
  split field (`free.SplitField`): its values built split, its let-go releasing its elements' parts by its length, then
  the array (splitfield, wt-splitfield); a struct holding one beside other parts is PartsOnly as an element, walked by
  the array's length (`VecWalk`'s SplitCount), its copy split part by part (splitelems, wt-freeopen). An owner local
  holding such an array is a split local (`free.SplitLocal`), let go of the same way (splitlocal, wt-gapsb18); a view of
  a place a split array's elements hold, in use across its let-go, keeps the array (`splitInside`, splitviews). A fixed
  fill or literal widened to a local's run-time array (`rows := Array<I64>(4)`, T7c) is the Make's store
  (`free.WidenedMake`), widened into the region its site is given (`lower.widenAt`; widenlocal, wt-gaps2); a literal's
  items are built there too, a local's value copied in, never moved (`typed.LastUses.Literal`; litstores, litlocal), and
  a mutable global's initializer copies its widened value into a region of its own (`lower.storeHome`; globalinit). A
  `:=` local of a call's value given a call's result in its block is declared without its first value where nothing
  reads it (`check.deadLet`; againkept), else split into a second local of the name where nothing holds the first past
  the assignment (`check.splitLet`, D9i; againread). An argument
  for a read-only parameter of a call whose result views no argument and holds no reference beyond its own storage
  (`lower.viewsNoArg`: `y := make(ps[0])`) is read where it stands, and a call given only such references or plain data,
  writing through no parameter and reaching no global, lets go only of what it built (`free.ownGoes`; elemarg).
  A local moved at its last mention into an element may own several parts' arrays (a Map filled by `Put`) where every
  place it holds is sole (`free.MovesLeaves`; mapfill); a local the scope pass built outside a loop's turn for such a
  move that lowering copies is a B18a gap (`lower.liftedCopy`), as is a call's closure built outside a loop's turn for a function value kept there (`lower.closureKept`) - but where the local is given only that call's closures and only called through, each run of the call builds into a region of its own handed to the local on the turns it is stored and released otherwise (`lower.handMake`, `mir.Stmt.Drop`; closurekept). A text local given existing text by an assignment (a place read, a slice, a view call's value) holds lowering's copy made for it, in a region of its own where its place is sole, released at its next value (`free.SCopy`, `lower.copyStore`) - as does a mutable global of text, and either given a by-value parameter (`walker.copiedParam`); an owner local given a value not made for it is reported where it keeps; a call's built reference pushed onto a Vec local that only grows is no turn row (`lower.pushedInto`; wt-revfix3). A Map copy's entries split as Put builds them, an
  entry's owner value not sole copied by its parts (`lower.regionCopy`; mapcopies, wt-gaps3).
  A view call's value given to a by-value parameter its callee keeps nowhere but in what it hands back
  (`lower.HandsOnly`), the result held by a value local of no reference beyond its parts (`h := giveField(v[j])`): At's
  copy made in that local's block (`free.resultArgs`), the local holding lowering's copy of the result - a call's value
  is never stable storage (`free.unheldViews`' heldShape) - resultargs. One its callee preserves and hands back no
  view of, whatever its result holds (`v[i] = plus(v[i], i)`, `lower.unviewedArg`), and the temporary a copy of its
  part reads (`p.a = v[j].a`, `lower.make`'s readHere, free's readCopy), are read where they stand or copied into the
  statement's innermost scope; E31b's write-back stores its own copy (`check.writeBack`), given the place where it is
  stored (`free.made` through heldCopy) - ownvalues. A temporary is lent for reading through fields, elements and
  payloads (`free.readCall`, as lowering's readPlace). A fill of values owning storage holds each element's own copy,
  so the scope pass judges its item as a copy's (`scope.valMake`), not built where the fill goes (wt-freeopen).
  An argument for a by-value parameter is read where it stands only where the callee writes nothing of it
  (`lower.writesParam`, D9a; wt-freeopen).
  A value moved out of a collection (Pop, TakeAt, SwapTake) lets go of what it holds where a statement drops it
  (`free.DroppedMove`; an element that is no candidate place, a `Vec<Vec<I64>>`'s, by its leaves - `MovLeaves`,
  `free.DroppedLeaves`) or where a value local holding it to its block's end ends (`free.EndsMoved`, `lower.endMoved`:
  declared at the top level of the root, a block, a loop's body or a branch, written, lent, aliased, handed back and
  escaping nowhere but to calls keeping nothing of it, nothing after it leaving the block but its end, no deferred code
  in the block, no value registered with a scope in the program); a local holding only such a value is handed back
  with no copy (`lower.movedRets`). Anywhere else - an argument, an operand, another local - it is a row of the report
  (`walker.movedGaps`). The prelude's shifts move each element's leaves (SMove), and a value local holding a moved value
  is no view of its place for another let-go (movedvalues, wt-freeopen2). Text moved out of a `Vec<String>` (a value
  of no struct, which carries no origins) is let go of whole, by the callee's must-fact, where it is dropped or its local
  ends (`free.EndPlace`, `lower.movedPath`), and counted (poptexts, wt-freeopen3). A view call's value read through a try
  (`v.Get(j)!.a[1]`) is read where it stands, as lowering's readHere passes a try on (`free.readCall`; tryreads). A
  reference or `any` local given storage for a call's value (`s any Summer& = Box(v[j].b)`) holds its view copy in its
  block (BlockCopy through `promotedCall`); a read-only reference given through an any's table whose signature writes no
  keeps is no escape (`typed.LocalUses.tableRef`; anyholders). A copy stored whole into an owner place, or a
  constructor's instance copied for its one owner leaf (a `Map<K, Q>`'s Put and add), is built with its parts in part
  regions and its owners judged RSplit (`walker.ownerSettle`, `viewCtor`, `lower.ownerCopy`, `free.LeafParts`); a view
  call's value given through a try to a by-value parameter its callee only reads is read where it stands (`argCall`;
  mapowners, wt-mapput). A call that is itself a temporary lent for reading lends its read-only reference arguments
  too (`v[i].a[0][1]`), and `-memory -check` counts an array place kept only because a sole owner's region holds it as
  freeing where each let-go of it comes with that owner's own (`free.ownerCovered`; ownertexts).
- **No reference counting (the user, 2026-11-08: "doing ref counting is a bad idea"; QCR (2) answered).** Truly shared
  ownership keeps memory until its scope closes; for structures that churn, `weak` back links (below) - the count they
  use is of owning places, in a header only generational types carry, never per copy. The memory model may grow by
  additions with no run-time cost (the user, 2026-11-03).
- **Back links are `weak` (T2d, T13d, O8e; the user's decisions 2026-11-08 evening, docs/genrefs.md 0.1; decided, being
  built: rounds 1-4).** `prev weak mut Node?&` in a stored position holds without keeping; every other holding place owns. A type
  any module names weakly is generational: held only by reference, one header word (generation and a count of owning
  places, 0-3). A weak read gives `null` as soon as no owning place holds the node (the user: "the entire point of
  having weak links"); reclaiming where the last owner lets go, in every module. Errors: a fresh node stored only into
  weak places; a weakly named type no owning place of the program holds. Nodes only ever held by one owning link are
  freed at compile time alone (the one-holder rule - classified, its reclaiming not built yet). `unique` and `weak` stay (alternatives declined); `std/pool` beside.
- **Recorded limits:** long-lived mutated structures holding values a task can reach still only grow (ledger QF); a
  `List<String&>` has one scope for chunks and referents (G11); a few over-rejections are left (the refusal audit,
  docs/refusals.md, 2026-11-08, sorts them by cause; the user's yes the same day, rounds R6/R8: what a global keeps
  lives in the program's scope, deferred code pending at a `yield` runs when an unfinished generator is let go, and C11
  accepts run-time-length arrays of destructor values, a program's own conditional destructor and a global holding one
  by value; and storage passed at a `become` is built in a tail scope shared by the chain, as `return`'s would be).
  **R8 (2026-11-09, mine within those answers):** what a global keeps of a scope variable's storage is the callers'
  obligation to build it in the program's scope (O1b); a default naming existing storage is judged as the call's result
  is - a task's (P4a), a by-value one holding references (R11), and a reference default nothing can be stored through
  need only outlive where the result lands (O25g); a view reads a payload-free enum field as a number (E31b); a
  generator's own variable owning storage is yielded as a copy (D18b). Left: t22alatelambda (a loop judged to a fixed
  point over its versions) and c11keptvec (a conditional Copy).
- **The unique hand-on is a move (T13b, O8d, D9i, 2026-11-07).** A unique value handed on out of a by-value parameter
  at its last mention is moved, never copied; a lambda keeps its own copy; a named function moving a unique value into
  what outlives the call is no function value (T22a).
- **More scope rules (O2d, O13a, O13c, O14b/O14c, O16, O18a, O20, O26).** Each return in a loop is judged again by
  later assignments; a call's result carries its callee's result bindings; a by-value parameter's references returned
  are an obligation; a by-value parameter's own storage is never returned as borrowed (O14); a reference field's scope
  is its container's; a slice or view of a temporary borrows it in the block it is written in (E16a).
- **A match binding lives in its clause's block (S13b) and takes the matched place's permission.** A conditional or
  match of references lives where its values share a scope, else "not known here" (E28, O12).

### Concurrency

- **`join { }` with `spawn` calls inside (P1-P1b).** Binding is lexical, one level; the join waits on every way out; a
  task's arguments must outlive the join block (P2), storage declared inside it built at its level (R4). P3/P5 (no shared writes) were withdrawn - a spawning program owns
  its races, which `-race` (ThreadSanitizer, P7) detects - Go's position.
- **`olang test` catches data races by itself (P7a, B3a, the user's decision 2026-11-15: "do it only for calls that
  actually use spawn, not the other calls in files that use spawn").** The tests whose bodies can reach a `spawn` -
  the function fact `Spawns` (G42) of the test's body, through anything it calls - run in a `-race` build of the file;
  the others in the ordinary test build, as before. A file with such a test is built twice, each binary's harness
  holding only its share of the tests (`Config.TestPart`: 1 the others, found by the facts; 2 the spawning ones, named
  by their numbers among the file's tests - `RaceBuild` being true in the second, the facts could differ); the driver
  runs the first, then the second, and says one `N passed, M failed` (each binary writes its counts to the file
  `OLANG_TEST_COUNTS` names). A race ThreadSanitizer reports fails the test it was reported in (`FAIL - NAME: data
  race`, counted by a `__tsan_on_report` the race harness defines). A file whose tests start no task is built once.
  Without clang's TSan runtime (`libclang_rt.tsan-ARCH.a`) the note is said once and everything runs plain;
  `OLANG_AUTORACE=0` turns it off; `-race`, `-sanitize`, `-fuzz`, `-bench`, another target and `-evaluate` leave it
  alone (`test -race` still means everything under `-race`). A call through a function value or an `any` the effects
  do not follow does not make a test one that spawns (`Unknown` is not read), so a task started only behind one is
  not looked at. Tests run plain-first, then race-build, not in file order.
- **`spawn x = f()` binds a result (P1g)**; parallel map is `spawn out[i] = f(i)`.
- **A spawned call may fail (P4-P4d, decision 50, the user approved).** `spawn try f()`, clauses run on the task's
  thread; `try join { } catch ...` fails with the earliest-spawned failure; a failing task's target is unwritten.
- **Memory model (P8-P8c):** three happens-before edges (globals, spawn, join); a data race is undefined.
- **Atomics are methods on integer places (P9, E10c, the user: "I don't like built-ins very much"):** `AtomicLoad`,
  `AtomicStore`, `AtomicAdd`, `AtomicSwap`, `AtomicCompareSwap`, sequentially consistent.
- **Runtime:** 1:1 threads, cached (at most 64 idle); no fixed pool and no M:N (P1e/P1f). A thread of C's or Java's
  gives back what it kept here as it ends (P2a, a `pthread_key`'s destructor, `__olang_thread_ended`; 2026-12-22, mine). Cancellation and timeout are
  `std/cancel` (the user's call: "both"); channels are `std/chan`, ready as made (`chan.Init` removed 2026-11-15, the AI
  study: a channel made without it hung). A wait given a token (`RecvUntil`, `SendUntil`, `Process.WaitUntil`) blocks
  until what it waits for, `Cancel()` or the deadline - never woken on a timer (2026-11-23: cancel's waiters, woken by
  `Cancel()` and by the channel; a pidfd and an eventfd in poll for a process). `spawn` is for parallelism, not I/O concurrency.
- **A program started to be talked to (`std/os`, 29 Dec 2026, mine).** `Process.Start` takes `env` (the program's whole
  environment), `session` (setsid: no terminal, one group to end) and `open` (standard input stays open for `Write` and
  `CloseInput`); `Printed(from)` reads captured output while it runs, `Exited()` asks without waiting. The input is a
  socket pair so a write to a program that has gone fails instead of raising SIGPIPE. None of the three on Windows.


### Modules and the build

- **A module is a file (M1/M22/M23, the user's design 2026-10-06).** Imports name a file without `.olang`: `std/x`,
  `host/owner/repo[@ref]/path`, or relative to the importing file. Identity is the path. Capitalized names are
  exported, members and words too (M6/M6a); a protocol method follows the same privacy (M6b). An import's alias is
  reserved in its module (M20). The prelude (`std/prelude`) gives built-in types their methods and types by bare name
  (M19d). No package-private visibility for now (the user's call). The unit of import is the module.
- **Remote packages** are fetched with git into a cache keyed by commit and pinned by `olang.lock` (M23b, the user's
  call); `-update` updates (M23c). Versions DECIDED 2026-11-07 (the user: "Yeah, go with the cargo model"): `olang get
  pkg` takes the newest same-major version and records it in olang.lock; `-update` moves all; `pkg@v1.2` pins.
- **Separate compilation; facts with readers (B1-B8, B3i; the user's decision 2026-11-08 evening, docs/wholeprog.md:
  "If we are going to do it eventually, just do it now").** `compile` one module, `build` build and link, `test` each
  file's tests in a process of its own (B3a), a file built into the cache and run (B3g). Imports are resolved from source;
  globals initialize imports first, then in dependency order (B5a). No interface file: records are a cache of what
  the source says. **Decided, being built** (docs/wholeprog.md section 10): facts with readers replace "one module at a
  time" - the front end may use whole-program facts, each recording the modules that read it, reaching code as a
  link-time constant (a choice at a site, folded by LTO), in the root's object (code for this program), or in a
  module's object keyed by the facts it read; an object is reused unless its module, its imports or a fact it read
  changed, and stays shared between programs where no program fact reaches it. Early freeing in every module through
  the constants; field sets of two scopes; the front end incremental on the same records, tested against clean builds
  in the suite. **Built (W1)**: the table of facts (`compiler/facts.olang`: G42's, E31b's, D9h's mutable globals),
  each module's record taken only where every fact it read holds, and the harness - checks scenarios `incremental`
  (each edit kind against a clean build), `records` (damaged, foreign and side-by-side records), `reuseall` (every run
  case under `OLANG_CHECKREUSE` in one directory, two orders), and the edit fuzzer (`make editfuzz`, a fixed set in
  verify). **Built (W3a)**: front records beside the IR's, under the same key and facts read - each body's M19g
  summary (a taken body is not walked again), signatures with inferred error sets and baked values - written from a
  program that checked cleanly; `OLANG_CHECKINCR` compares every record taken with checking afresh (in `incremental`,
  `reuseall`, `records` and the edit fuzzer). Keyed by the texts a module reaches and the runtime's files (whose inlined
  bodies every module's IR carries); D9h's mutable-globals fact is the globals' types and the shapes of the types they
  reach, so an edit changing none of them (a comment, a body) keeps every other module's IR record (2026-11-21). **Built (W3b)**: scope records
  (`build/rec/NAME.KEY.s...`, `compiler/records.olang`): every judging of a component of section 8's call graph,
  in every round of the field inference, kept with what it read (other bodies' summaries, marks, the whole-program
  sets, the judgings of its bodies before it, by name) and the state it leaves its bodies in; taken where all of it
  reads alike, generics' instances included (keyed by the modules of their type arguments too) - the compiler's scope
  judging of a no-op build 4.9 s to 1.0 s. `OLANG_CHECKINCR` holds the whole pass with records to the pass without.
  A lambda's judging taken from a record gives back its captures followed (T22c) as one made now does; a judging that
  asked for twins is never recorded (judged in every build); a module record naming a twin keeps a `twin SYMBOL HASH`
  line, the hash of the twin's key in stable body names, and is taken only where this program's twin of that symbol has
  it (review B2, 2026-11-10).
  **What C gives a build is in its keys by content (2026-12-22)**: a header an imported one includes, the runtime's
  files, a library named by path; a library found by `-lNAME` by size and time, from the linker's own list of what it
  read (Linux, Android; elsewhere it is not followed). checks' `cinputs`.
  Effects are not kept (found on demand, ~20 ms on the compiler); early freeing is judged afresh (W3b's next step).
  `olang lsp` and `olang mcp` keep and take the same front and scope records as `olang test` in their directory. **At a precompiled module's boundary the defining module decides (B3i)**: its decisions from its own
  code, a store of the program's widening its field refused at that store. Compiling the program as one unit:
  declined.
- **Optimization (B2c-B2e):** ThinLTO links with `-propagate-attrs=false` (`KeepRead`): LLVM would make a read-only constant
  private to its object though another declaring it with its value (K2) still names it. `-O3` and full LTO by default (ThinLTO for a program of 32 MB of IR or more, `ThinFrom`,
  raised from 8 MB 2026-11-16: ThinLTO inlined a kernel's helpers in other objects only up to its import limit, oann's
  gemm 3x slower in a 10 MB program, and neither a higher limit nor vectorizing at the link closed it; full LTO did, its
  link 1.4x ThinLTO's on oann's largest program; objects are still cut into parts from 8 MB, `SplitFrom`, and under
  ThinLTO each object's functions a backend may import apart from the bulky ones, `identity-bK`, so an edit to a large
  function redoes one backend, 2026-11-21); under full
  LTO a module's own compile neither vectorizes nor unrolls a loop by a factor, so the link inlines across modules before
  it vectorizes (2026-11-15);
  `-debug` is `-O0` with DWARF describing olang's values (types by olang's names, payload cases by name, lexical blocks;
  `editors/debug`'s lldb and gdb formatters, Neovim through nvim-dap and lldb-dap: `:OlangDebug`, `:OlangDebugTest`,
  the user's request 2026-11-15); `-race` ThreadSanitizer; `-sanitize` the scope sanitizer (B2f).
- **Caches capped (B3i's caps, 2026-11-16).** Every cache olang keeps is bounded, least recently used first (a reused
  file is marked used), never what the running build uses nor anything used in the last ten minutes: `build/rec` keeps
  each module's records for its four inputs keys used last, 1 GiB in all, and drops half-written temporaries; `run`
  1 GiB, `cells` 512 MiB, `analysis` 1 GiB, `fix` 128 MiB, `cimport` 256 MiB (counted in 4 KiB blocks), ThinLTO's cache
  512 MiB; remote checkouts are kept.
- **Compiles at once and the bootstrap (B3m, the user's approval 2026-11-14, before v1.0.0).** A build runs
  `OLANG_JOBS` compiles at once, else one per core but no more than `MemAvailable` holds at 512 MB each (at least
  one); a ThinLTO link's back ends as many. `OLANG_TIMES` says each phase with its time and the compiler's memory, and
  each compile as `n/m`. `make bootstrap` is two stages - the seed builds the compiler, which builds itself again,
  installed - each saying its start and duration; the byte-for-byte self-build is `make fixedpoint`,
  run by `make verify`. `make install` copies olang into `PREFIX/lib/olang` (bin, std, SPEC.md; default `~/.local`),
  links `PREFIX/bin/olang`, adds `PREFIX/bin` to PATH in the shell's startup file once, installs editors/ as Neovim and Vim packages
  (`pack/olang`, `EDITORS=none` skips); `make uninstall` undoes it.
- **Targets (B12, the user's call):** native CPU by default, `-target NAME` to cross-compile; target constants
  `TargetOs TargetArch TargetCpu TargetVectorBits TargetHasFma TargetHasTileDot` (the last 2026-11-23, for tile.AddDot). No fast-math or contraction (the user's call).
- **Android (B12e, 2026-11-23):** `-target aarch64-linux-android[LEVEL]`, API level 29 by default (the first with ELF
  TLS), a lower one refused; `TargetOs` `"android"`. Built by the NDK's clang alone (`ANDROID_NDK_HOME`, else
  `ANDROID_NDK_ROOT`; r28c, clang 19), C imports from its headers (bindgen skips clang's nullability words). `build`
  gives a dynamic PIE (what `/system/bin/linker64` runs), `-library` a NativeActivity's library; `test`/`run` link
  statically and run under qemu-aarch64 (`make android-test`). The runtime is glibc's aarch64 runtime transformed
  (runtime.Bionic: `__errno`, sysconf's numbers, sigaction's layout, heap pointer tagging off at start) - not Fill's
  facts, which the seed would not know. A library's C imports are compiled `-fPIC` (a PIE mark made LTO reach TLS
  local-exec). The sample app (examples/android, `make android-apk`: build-tools 36.1.0, android-36, committed debug
  key, byte-reproducible) checks running shipped programs from nativeLibraryDir and through linker64. docs/android.md.
- **macOS (B12g, 2026-11-30):** `-target aarch64-macos` (`arm64-apple-macosx11.0.0`), `TargetOs` `"macos"`, Apple
  silicon alone. Built by the build's own clang (19 or later) against a macOS SDK (`OLANG_SYSROOT`, else `xcrun`),
  linked by ld64.lld against libSystem, signed ad hoc. The runtime is the aarch64 one transformed (runtime.Macos:
  std/runtime/macos.ll's shims translate glibc's numbers and layouts - sigaction, sigaltstack, sysconf, mmap, madvise,
  rlimit, errno - and sign a lock still all zero bytes before libSystem's call, by renaming those calls in every
  object, target.MacosRenames); bindgen strips Darwin's leading `_` and refuses block types. std: os (unlinked temp file
  for memfd, `_NSGetExecutablePath`, napping waits), net (BSD numbers and sockaddr). tls (Secure Transport, its certificates checked by SecTrust under the SSL policy, frameworks
  linked by `link "NAME.framework"`, X9; 2026-12-21). Not yet: ffi,
  `-library`, profile, race. Tested by building the cross tests on Linux and running them on GitHub's M1 (docs/macos.md).
- **Windows (B12f, 2026-11-24):** `-target x86_64-windows` (`x86_64-w64-windows-gnu`), `TargetOs` `"windows"`, x86-64
  alone. Built by the build's own clang with mingw-w64's headers and import libraries, linked by lld, static but for the
  system's DLLs, into `NAME.exe`; `test`/`run` under Wine. The runtime is the x86-64 one transformed (runtime.Windows:
  std/runtime/windows.ll's functions replace their namesakes - VirtualAlloc, CreateThread, SRW locks and condition
  variables, the clocks, CreateProcess - and msvcrt's spellings glibc's), with its own 16-bit float conversions (libgcc's
  disagree with clang) and binary standard streams. C imports: `long` is `I32` (LLP64); `pthread.h` is the runtime's
  own header (std/runtime/windows). Win64 C ABI in cabi. std works but prop and ffi; `-library` is not built.
  net is Winsock (ws2_32, declared by hand behind net's `sys*` branch; WSAStartup per socket and lookup; WSAPoll;
  WSAGetLastError's codes onto net.Error; no SO_REUSEADDR, which lets a port be taken there), so zmtp follows; tls is
  Schannel (secur32, crypt32: the system's TLS, no library shipped): the chain built by crypt32 and checked by its SSL
  policy (roots, dates, the name), a `ca` file its only anchors, pins by std/sha256; Read and Write take a `mut Conn&`
  on every target. SSPI's structures are bytes holding arrays' addresses (memcpy hands its first argument back).
  examples/windows: Win32 window, message loop, WGL, clipboard. docs/windows.md.
  An optimized full-LTO link there is three steps (2026-11-28, build.linkMerged): lld merges the bitcode objects
  (`--Xlink=-lldemit:llvm`), clang compiles the merged module at -O3, and the link runs again with that object - lld's
  COFF linker (LLVM 18 to 20) optimizes without the SLP vectorizer and no option turns it on. ThinLTO links for Windows
  and `explain -ir` there still show lld's own.
  A program that reads programs with olang's own front end (compiler/ imported, as Eldprov's analyzer does) builds
  for Windows (2026-11-29): target, interp, build and measure keep their POSIX calls behind `TargetOs` (Host names
  windows/x86_64; interpret loads no libraries; -bench measures nothing there); the dynamic call is
  std/runtime/windows/dyncall.ll, which finds no function (std/ffi's Call fails NotFound), so no libffi is linked.
  std/os gained `SetEnv` and `Executable` on every target. A path holding a zero byte is refused (`Failed`), never cut short.
- **Conditional compilation is a top-level `if` (B9-B10c, the user's design).** `-define Name=value` build constants;
  an immutable top-level global is a default `-define` replaces (B10c); a local `if` the build decides is conditional
  compilation too (S8b); a constant condition not depending on the build is a dead-branch error (S8a). **A comparison
  of two literals (`true == false`, `1 < 2`, `"a" == "a"`) is S8a's error wherever it is written** - top-level
  conditions, `assert`, any expression - naming the answer to write (the user's call 2026-11-16: "true is never false");
  a lone `true`/`false` at the top level and a comparison reading any named or build constant stay legal. **In scripting
  mode, the prompt and the notebook S8a is a warning** and the program runs (the user, 2026-11-16: "this is an error,
  but it should just be a warning in scripting mode"); build, run, test and the LSP keep it an error. A lone `if false`
  inside a function is still S8a's error.
  `-define` is one word (the user's call): `-define Name` alone is `true`; `-define IO = true` is an error saying to
  write it with no spaces; a bare name for a non-Bool default is an error asking for a value (B10c).
- **Options go before the file (B4a, the user's call 2026-11-16: "then do defines first").** Running a file, `run` and
  `profile` give the program every word after the file; one of olang's own options there is an error ("options go
  before the file"), never silently the program's; `--` right after the file passes the rest unchecked. `test`'s words
  are unchanged.
- **Diagnostics are one row each (B11/B11a, the user's design).** `path:line:col: error[RULE]: headline`, the source
  line and a caret, `note:` rows; one error per cause; `olang explain RULE` prints the spec rule. **Did you mean
  (2026-10-26, the user's request):** every name that names nothing ends with the nearest allowed name. **Typed holes
  (E41, QBP 3, the user's "yes build it", 2026-10-27)**: `_` where a value is wanted is an error naming the type
  wanted and the names in scope that fit.

### Compile-time evaluation

- **A long diagnostic is split into headline, note and help (B11, the user's decision 2026-11-13: Rust/Elm-style, within
  the one-row format).** The error row is a headline of about 80 characters saying what is wrong; the reason is a `note:`
  row and the fix a `help:` row, after every other note, both at the error's place with no source of their own. A
  `diagmsg.Msg` carries `Note` and `Help` (empty by default); every message over about 100 characters in
  `compiler/msgs.olang` was rewritten (median headline 85 -> 55, 90th percentile 162 -> 83; rows over 120: 314 -> 2).
  The language server sends a note or help as `relatedInformation` (help written `help: ...`), `olang mcp check` lists
  them under `notes` (a help has `"kind":"help"`), the nvim errorformat reads `help:` rows. `checks/cases` name a
  diagnostic by a substring of its headline.
- **Anything computable at compile time may be (K1/K1a, the user's request); no function colouring.** The evaluator
  interprets the checked program with the run time's semantics and refuses only what it must (effects skipping would
  show, externs but libm, undefined behaviour, a step and memory budget). Whether a function is evaluable is a
  property of the function (K1a); it must handle everything it can (the user's rule). While compiling, a function is
  lowered for the evaluator where a request first reaches it (`eval.Machine.Supply`, 2026-11-21), never ahead for all
  it could reach.
- **`comptime e` and `comptime for` (K3, K3a, survey2 item 8, the user's decision 2026-10-27: "comptime is a good
  word").** A keyword at the use site only: `comptime e` takes the whole expression after it, is computed while
  compiling and is constant data; what the evaluator cannot compute is an error at it. `comptime for x in e` (a range
  or an array of integers up to 64 bits, Bool or Char) is unrolled, each copy's `x` a constant, so it decides `if`s,
  asserts and lengths (G35, T7c); at most 4096 copies.
- **Constant contexts:** immutable globals are baked as data, references and arrays included (K2, K2b); an assert it
  can decide is checked while compiling (S18c); a condition the build decides (B9c, S8b); fixed locals (S8c).
- **Decided asserts (S18c, 2026-10-27, mine).** A true one loses its run-time check; a false (or aborting) one is a
  compile error only where every run of its body reaches it; in a branch the build does not decide, an arm, a clause,
  deferred code or after something that may leave, it stays a run-time check.
- **Refusals and agreements.** Refused: mutable-global reads, global writes, externs (but known libm, X8), process
  endings, undefined behaviour, destructor-bearing values outside a global's own frame (K2c), anything past the step
  and 256MB budgets; tasks run in sequence at the join. Every disagreement with the run time is a bug fixed in the
  evaluator. Tests the evaluator runs sit beside run-time tests for every language change (the checklist above).
- **Scripting mode (running a file) builds and runs; the evaluator is internal (B3e, B3g, named scripting mode by the user 2026-11-16; the user 2026-11-15: "make olang interpret fast
  as well, we might run some data science work in it"; built 2026-11-15; `interpret` merged into scripting mode the same day).** `olang FILE` builds as `build` does
  (unchecked, -O3 and LTO; `-quick` and `-checked` are its options, as of the prompt's and the kernel's - 2026-11-15) with the error trace (S18d) under `-checked`, into `$XDG_CACHE_HOME/olang/run` (objects reused, B3i;
  nothing beside the program; the cache is kept within 1 GiB, the oldest files going first), D3b/M5a/S8a warnings, then execs it: a 1e8-iteration loop 56 s -> 0.5 s, a 200x200 matmul
  11.4 s -> 0.09 s; hello world 0.05 s -> 0.08 s cached, ~1.2 s on a cold cache. Mine: no fallback without clang (the
  prelude's C imports need it either way); **`OLANG_EVALUATE=1`** (environment only, the testing tools': evaldiff, the fuzzers, the checks scenarios; no option, not in help) runs a file's program or `test`'s tests
  through the evaluator as before (M8;
  compared in the suite 2026-11-07, interp@FILE). Scopes reclaimed as they close, destructors run where holders let go; tasks run one after another at
  their join. Every test file and the checks' run cases are compared with the built runs; listed differences only
  (std/chan's waits for a task, std/net's getaddrinfo, memory-measuring cases, an export fn handed to C).
- **The prompt (B22, QCX 6, the user 2026-11-07 and 2026-11-13 "as easy to use as python"; built 2026-11-14).** Plain
  `olang` reads cells from the standard input into one session. Mine: the session is one program checked again for each
  cell (the latest declaration of each name; the cell's statements a function of its own); a cell's top-level locals
  are kept as mutable globals of the session, which later declarations' names may stand in front of (a D3a exception);
  a cell with errors changes nothing, a failing run keeps its declarations but not its new locals; the last
  expression's value is shown with `$`. `:type`, `:load`, `:help`, `:quit`. compiler/prompt.olang's `Session.Cell`
  (text in; diagnostics, shown value, failure out) is what the Jupyter kernel drives.
- **Cells run compiled (B22-B24, the user 2026-11-14: "the notebooks have to run the optimized code. There's no way
  around that").** Each cell is built as the run form builds a program (-quick, release semantics) into a shared object
  (compiler/cells.olang) that a worker process loads; std's and the prelude's objects are the cache's
  (`$XDG_CACHE_HOME/olang/cells`), the runtime the worker's. Mine: a kept value's storage stays in the object of the
  cell that made it, later cells naming it (`RTLD_GLOBAL`), so nothing kept is copied or moved and only a value whose
  type is laid out anew is let go (function values and `any`s are kept); each cell runs in a fork of the worker - one
  that ends in order goes on as the worker, one that crashes, exits or is interrupted (Ctrl-C, Jupyter's interrupt)
  leaves the session as it was before it, with no check in compiled loops; no early freeing across cells (O8d decides
  per program, and a cell's values outlive its program); the error trace is not kept (a debug build's). A small cell
  answers in ~0.3 s, a 240x240 hand matmul runs in 11 ms against 19 s interpreted. `OLANG_CELLS=interpret` (and no
  clang, or another machine's target) interprets them as before: values saved from each cell's machine and restored
  into the next (eval.Snapshot).
- **Editing at the prompt (B22, the user 2026-11-14: "we need a way to scroll up the last commands and edit one to run
  it again", then colour, Ctrl keys and a vi mode).** On a terminal the prompt edits each entry itself -
  compiler/lineedit.olang over termios, no readline or libedit, raw mode only while an entry is read: emacs's keys by
  default (every arrow also a Ctrl key), vi's by `:set vi` (remembered in `~/.config/olang/prompt`) or `OLANG_EDIT`;
  a bracketed paste one entry, run when it ends complete; the history walked whole per entry, searched, kept in `~/.local/state/olang/history` (1000 entries). Colour from the
  compiler's own scanner (compiler/paint.olang), 16 ANSI colours, off for `NO_COLOR` and non-terminals. Mine: the
  editor lives in compiler/, not std (its one user is the prompt and it colours with the scanner); it is a state
  machine fed bytes, tested without a terminal, and a pty scenario (promptkeys) runs it whole.
- **`olang jupyter` (now `serve jupyter`) and rich display (B23, QCX 6, plan.md's "rich-display convention beside the notebook", 2026-11-13;
  built 2026-11-14).** A Jupyter kernel (messaging protocol 5.3) over std/zmtp - ZeroMQ's wire protocol written in
  olang, no libzmq - signed with HMAC-SHA256; cells run as the prompt runs them (compiled), output relayed from the
  worker and streamed, the shown value an execute_result, errors with a traceback, interrupts on the control channel
  ending the cell's process, is_complete, complete,
  shutdown; `olang jupyter -install` writes the kernel spec. Rich display is a prelude convention, no language rule:
  `Display` (Html, Markdown, Latex, Svg, Png) and the trait `Displayable`; a type declaring `Display()` is shown by it
  beside its `$` text.
- **Running a notebook - `olang notebook run FILE.ipynb` until 2026-11-16, now `olang run FILE.ipynb` (B24, the user's approval 2026-11-14; built 2026-11-14).** Runs a notebook's code
  cells in one session as the kernel runs them and writes the notebook back (or to `-output`) with each code cell's
  outputs as Jupyter stores them - `stream`, `execute_result` (text/plain plus the Display's MIME type), `error` - and
  `execution_count` 1..n; the rest of the notebook is kept, `kernelspec` set to olang if absent. Stops at the first
  failing cell with status 1 (the cells after it cleared); `-continue` runs the rest. compiler/notebook.olang reuses
  prompt.olang's `Session.Cell` and jupyter.olang's capture and `Data`.
- **`embed PATH` (E38, the user's decision 2026-10-18).** A file's bytes read while compiling: a read-only
  `Array<U8>&` of constant data; text is `String(embed "f")`. PATH is a literal or an expression reading no local,
  resolved like a relative import, kept inside std or a remote repository.

### std

- **Text is plain `String` with methods, no wrapper type.** A literal, a slice and every rendering already are one.
  `Eq`, `Find` (fails on a miss), `Split`, `Trim`, `Replace`, `ParseInt(base)`, `ParseFloat`, `PadStart`, `Lines`, `<`
  by bytes. A String never changes (T13a): text being written is an `Array<Char>` or a StringBuilder.
- **Math is the numbers' methods (M19d, 2026-10-18, the user: "Yes let's do this. I want an integer power as well",
  "Also abs for integers"; std/math removed).** Every C math function is a method of every float (`x.Sqrt()`,
  `y.Atan2(x)`, `x.Pow(y)`). `Abs`, `Min`, `Max`, `Clamp` over `Number`. Integers: `x.Pow(n U32)` (wrapping),
  `Sqrt()` (signed fails with `NumberError.Negative`). Constants `Pi`, `Euler`, `Inf`, `NaN` are the prelude's.
  **`x.Mod(n)`, `x.DivFloor(n)`, `x.DivCeil(n)` (QBP 2, the user's yes, 2026-10-27)** on every integer; `%` stays
  truncated.
- **The prelude's collections are Vec, Map and StringBuilder; List is `std/list` (M19d, QZ2, the user's decision
  2026-10-17).** `Vec<T>`, `Map<K, V>` (`Get` fails on a miss, `Take`, `Update`) and `StringBuilder` are the prelude's;
  every other container is std: `list.List<T>`, `pair.Pair` (the user's call: "Pair goes in Std not prelude"), set,
  deque, heap. Iterators and arrays have `Some Every Count Fold Map Filter ToVec`. A Map keeps its chain links and its
  entries in two arrays (a link in the entry measured 1-4% on k-nucleotide for 24->32 B entries; not taken
  (2026-11-22)). `FindByte` skips 32 bytes at a time by a lane total (E39). An array's methods are picked by
  element type (M19): `Array<String>` and `Array<String&>` each have their own `Join` (2026-11-23).
  `a.Permutations()` (on `mut Array<T>&`, T ordered by `<`) walks every arrangement once, lexicographically, in the
  array itself - each step a read-only view, nothing allocated, the array sorted after a full walk (2026-11-23).
- **Vec, Map, Set, Deque, Heap and StringBuilder are values (QCE, "Handles DECIDED 2026-11-01"; QCL's
  reference-only form declined 2026-11-03).** Each holds its storage by value: a copy is a collection of its own,
  shallow at every `&`; sharing is written `&`. Collections are ordinary types with a Copy, unique exactly when their
  elements are. List stays a handle with `Clone()`.
- **`Vec<T>` is the default growable array (M19d, the user's QAB).** Growth doubles; the old buffer stays until the
  scope closes, so a stale view reads old elements, never freed memory - or, where the buffer grew in place (the last
  storage of its part region, room or reserved address space behind it: the run time's `__olang_grow_in_place`, never
  under -sanitize; 2026-11-21), the buffer itself. `View()`/`ViewMut()` give the elements as an
  array. **M19g**: using a view or Ref after the same Vec may have grown is a compile-time error where the compiler
  sees the same Vec on both sides - a lambda growing a capture grows what the capture was made of, where it is called
  or given to a call (2026-11-22, review7). Array and Vec stay two types (QCV, the user's "Yeah, okay, keep them" 2026-11-06).
- **Printing (M19f, 2026-10-17, the user's decision):** one pathway, `std/io`: `io.Put`, `io.PutLn(t = "")`,
  `io.PutErr`, `io.PutErrLn` fail with `io.Error` and are written with `try`. `io.Show<T>(v T, at Place =
  Place.Here) T` (QBP 4) writes `FILE:LINE:COLUMN: $v` to the standard error and gives `v` back. `io.Writer` buffers
  (errors at `Flush`); `io.Lines` reads lines; **`io.Reader(fd)` (M19f, the user's request 2026-11-15; no public size, an adaptive buffer - 4 KiB, doubling while reads fill it up to 64 KiB, beyond for a long line - 2026-11-16: a reader's size changes nothing a program sees, unlike Writer's)** is the buffered read counterpart of `Writer`, sharing Lines' buffer: `Line`, `Word`, `Next<T>` (integers by `T.Parse`, floats, Bool; errors `io.Error`, `Exhausted`, `ParseError`), `Bytes(n)`, `All`, `Available` (for streams: the buffer's contents, else one read's, never splitting a UTF-8 character). **Scanln and Scan, the user's call: the opposite of Println** (2026-11-16, "read is opposite to write"; named for Go's Scan/Scanln): prelude `Scanln(prompt = "")` and `Scan<T>(prompt = "")` (std/prelude/input.olang) write the prompt, then give the next line or the next word parsed as T; `Exhausted` at the end, a failed read ends the program as Print's write does; one shared stdin buffer with io.Reader/io.Lines of fd 0; the evaluator refuses them while compiling. **`Print(x)` and `Println(x = "")` (M19d, the user's "make the language
  as easy to use as python", 2026-11-13; capitalized 2026-11-13, "no carveout for them")**: the prelude's two exported functions reached bare, any value as `$x` renders it, no
  `try` - a failed write ends the program as `!` does (status 1, an error: `output.Refused` carrying the caller's place; Scanln/Scan's failed read `input.Refused` alike, 2026-11-16), reported at the caller's place (`at Place = Place.Here`; in a test, fails it); reserved by D3a. **std/io's printing functions renamed (M19f, mine 2026-11-13, for the user's no-carveout and no-shadowing rules - D3a would reject `io.Put` beside the prelude's `Print`)**: `io.Put`, `io.PutLn`, `io.PutErr`, `io.PutErrLn`, same signatures, still `? io.Error`; **they take any value (the user, 2026-11-15: "any printable type really")**, written as `$` renders it, as Print does; the buffered `io.Writer` has `Put`/`PutLn` of any value too (`io.Write`, the coordinator's first choice, is the raw `Write(fd, data)`); tools/io_rename migrates.
- **File.Append and std/tls (2026-11-17):** `os.File.Append(path)` opens to write at the end (O_WRONLY|O_CREAT|O_APPEND), created when missing, kept when there. `std/tls` is a TLS client over OpenSSL's headers (`import ssl "openssl/ssl.h" link "ssl"`, X9/X17), opt-in: only a program importing it links libssl/libcrypto. `tls.Conn.Dial(host, port, ca = "", pin = "")` dials TCP, handshakes with SNI, and always verifies the chain (system store, or the PEM file `ca`) and the name `host` (`tls.Error.Verify(why)`) - except under `pin`, a SHA-256 fingerprint of the peer certificate's DER (64 hex digits, `:` allowed), which replaces the chain and name checks and fails with `tls.Error.Pin` on a mismatch or a malformed pin; `Read`/`Write`/`SetTimeout`/`Fd`; a unique `Conn` whose destructor shuts the session down and closes the socket; `Conn.DialToLearn(host, port)` verifies nothing (trust on first use: unauthenticated, only for reading `Conn.Fingerprint()`, the peer certificate's SHA-256 as 64 lowercase hex, then `Dial` with it as `pin`); errors `tls.Error` (Verify, Pin, Handshake, Closed, Timeout, Failed) beside `net.Error` from the dial.
- **os.File and io's descriptors (M19h, the user's call 2026-11-16: "this makes sense"):** an open file is `os.File`, `unique`, its
  destructor closing the descriptor as net.Conn's does - no close is ever written (`os.Close` gone); made by the builders
  `os.File.Open`/`os.File.Create` (D19a makes a function giving its module's type a builder, so not `os.Open`), with
  `Read`, `Write` and `Fd()`. A failure only the close would report is lost; `Writer.Flush` stays explicit. `io.Reader`,
  `io.Writer` and `io.Lines` take an `any io.Descriptor&` (`trait { Fd() I32 }`), met by `os.File` and by `I32` through
  the prelude's `I32.Fd()` - mine: olang has no overloads, io cannot name os.File (os imports io), and keeping Stdin/
  Stdout/Stderr the bare `I32`s means io.Write, os.IsTerminal and every pipe's end stay as they are; a non-owning File
  would have changed all of those. The number is read once at construction (one `any` per reader or writer, no cost per
  read). A literal descriptor there is an I64 (an `any` gives no target type): `io.Stdout`, `I32(3)`. tools/file_migrate.
- **PutLn (the user's call 2026-11-16: "PutLine should probably be called PutLn"):** the output verbs end in `Ln` as
  Println/Scanln do - `io.PutLn`, `io.PutErrLn`, `Writer.PutLn`; the nouns stay (`Reader.Line`, `io.Lines`).
  tools/putln_rename.
- **Libraries:** `std/os` (`f.Sync()`, `os.SyncDir(path)` put a file and a folder's names on the disk, `File.Lock(path)` one
  holder at a time until closed, failing `Locked`, `os.FreeSpace(path)`; 2026-12-22), `std/json` (immutable recursive enum tree), `std/http` (over curl), `std/csv`, `std/stats`, `std/plot` (SVG charts, 2026-11-14: line, scatter, histogram, heatmap on a `Plot` value built by calls, `Svg()`/`Save`, `Display()` for notebooks; errors `plot.Error`),
  `std/rand`, `std/time` (`time.LocalOffset(wall)` seconds east of UTC with daylight saving, through localtime and strftime `%z`; `time.Date.Local(wall)`), `std/filepath`, `std/cancel`, `std/chan`, `std/ffi` (libffi), `std/jni` (calls into Java: one runtime function per JNI entry, `__olang_jni_NAME`, the env kept per thread by the runtime and never by the program, arrays the only memory crossing; 2026-12-13, so a checker reads each call by name), `std/sync` (`Mutex<T>` reached
  only in `m.With(fn(v mut T&) { })`, `RWLock`, `Once`; every answer of a lock's call is checked, so an RWLock asked for inside its own Write ends the program with a message), `std/net` (blocking TCP, UDP and unix domain sockets: `Listener.ListenUnix(path)` makes the file 0600, replaces a stale socket file, never a plain file; `Conn.DialUnix(path)`; `RemoveUnix(path)`; Linux and macOS, Failed on Windows; no network port), `std/set`, `std/deque`, `std/pool` (a slotmap of generational handles: `Add`, `try p.Get(h)`/`Ref`/`RefMut`/`Remove` failing with `pool.Error.Stale`; the user 2026-11-08),
  `std/heap`, `std/utf8`, `std/base64`, `std/hex`, `std/sha256`, `std/crc32`, `std/flags`, `std/regex` (RE2's syntax,
  linear time) - survey items 7-8, the user: "Yes all of that", 2026-10-24; names mine, by the user's naming rule.
  Prelude iterator adapters `Take Skip Enumerate Zip Chain Sum Min Max MinBy MaxBy`.
- **Quick data science in std (the user's "ye, do the items the way you proposed", 2026-11-13; built 2026-11-14,
  names mine).** `std/frame` is a data frame over the prelude's `ColumnVec<R>`, no type of its own: `Read<R>(csv)`,
  `ReadJson<R>`, `Csv`, `Json`, `Head`, `Tail`, `Filter`, `SortBy`/`SortByDescending` (in place, stable, key called once
  per row), `GroupBy(t, key, value)` giving a `ColumnVec<Group<K, V>>` (Key, Count, Sum, Mean, Min, Max; keys in order
  of first appearance), an inner `Join` giving `Joined<L, R>`, `Describe` giving a `Summary` per number column (NaN
  where a statistic has no value, never an error), `Table` as aligned text; callbacks' errors propagate. The prelude:
  `a.Argsort()`, `a.Cumsum()`, `Array<T>.Linspace(lo, hi, n)`, `Array<T>.Range(start, stop, step)` (`[step != 0]`),
  and `Columns`/`ColumnVec` display as HTML tables (B23). `stats.Bins(a, k)`; std/rand `Normal(mean, sd)`, `Normals`,
  `Uniforms`, `Choice`, `Choices`, `Sample` (`rand.Error.Empty`/`TooFew`). Tensors stay oann's.
- **`extern fn` and C interop (X1-X16; v2 the user's design 2026-10-24).** Across the boundary: Bool, numeric
  primitives, arrays of them, **extern types** (`extern type Db`, held as `Db&`/`Db?&`, X10), plain-data structs by
  reference and by value (X11). An address crosses as a `U64`/`I64` too (X3): `compiler/clib.olang` lists the C functions
  LLVM knows and which of their places are pointers, so the call is declared with `ptr` there. `link "name"` only on an extern block or a C import (X9). **Callbacks are `export
  fn`s only** (X13). **C function pointers** (X13a, 2026-11-23): `extern fn&(...)`/`extern fn?&(...)` - one word, no
  olang function value - in plain structs (callback tables), as extern parameters and results; made only of an export
  fn named, `null` an `extern fn?&`'s zero value; called as a function value is (`p!(x)`), a call of C taken at its
  word (X1a); no task, the evaluator and the interpreter refuse by name; C imports type function-pointer fields and
  results so (a variadic one `CVoid?&`); a table behind a pointer (JNIEnv) is copied out with `memcpy`. `build -library` (X14) makes `libNAME.so` and `NAME.h`. `t.ToC()` and `String.FromC(p, max)`
  (X15). `olang bindgen HEADER.h` (X16). No extern variables; the X1a hole (a wrong prototype) stands. C math functions
  with exact prototypes are evaluated while compiling (X8). C's `T*` is `mut T&` (borrowed, no copy), `const T*` is
  `T&`; a source that cannot be borrowed writably (constant data, a bare parameter) is copied for C (the user,
  2026-11-01).
- **C headers and C files are imported as modules (X17-X22, X9, X3a, QBE, 2026-10-26, the user's design).** `import z
  "zlib.h" link "z"` gives a module of what clang reads, translated while compiling and cached; `import fast "fast.c"`
  compiles the file's C as IR so the LTO link inlines across; `extern link "golib" { fn ... }` declares a header-less
  library, `extern { }` what is already linked. Variadic C calls pass C's default promotions. `void *` is the prelude's
  `CVoid?&` (X22). A C type two C imports translate alike (same name, same declaration: one header included by both)
  is one type, the first module's, through either alias (`ssl.X509` is `x509.X509`, 2026-11-23); a tag translated
  differently stays two types. A struct with anonymous members (C11) is a plain struct of the members C reaches by
  name, an anonymous struct's in place, at clang's offsets; an anonymous union's bytes are opaque words `c_gapOFFSET`
  (T36: no overlapping fields). A union's members of a number or `_Bool` type - a named union's, an anonymous one's -
  are reached by copy through accessors the translation declares (X18a, the user's call 2026-11-25): `m()` and
  `set_m(v)`, C's names with `set_` before (C names are not M6's: the accessors are public), the bytes gathered from and
  put into the opaque words with shifts and masks (little-endian), so the evaluator runs them as written; no reference
  to a member, `u.m` an X18a error naming them; pointer, record and array members none. Left: C extern variables and
  cast macros have no form.
- **std/linalg is gone (2026-10-26, the user: "No linalg in stdlib ... Tensors are part of oann and they declare
  everything themselves").**
- **std names never repeat their module's (the user's naming rule, 2026-10-24: "we don't integrate the knowledge that
  modules have namespaces"; refined: "chan.Chan can stay no?").** `io.Error`, `os.Error`, `json.Error`; a module named
  for its main type keeps that type's name (`chan.Chan`, `json.Json`, `set.Set`); a module with several error types
  names the others by subject (`http.HeaderError`). The prelude must never declare a plain `Error`. Names in std are
  mine unless marked; the user's: `Map` (not Dict), `Mul`, `extends`.

### Codegen and runtime

- **The runtime is `std/runtime/*.ll`, compiled once per configuration and linked once (B3, X7).**
- **On Windows a chunk's slot is committed only as far as the chunk reaches (O29, 2026-12-26).** Windows charges what is
  committed; a whole 128KB per 4KB chunk was gigabytes in the Odysx PC app.
- **Cold paths, inferred (survey2 item 9, the user's decision 2026-10-27).** No syntax. What ends the program or a test
  calls `cold noreturn` runtime functions; a call's error edge carries weights.
- **No per-operation run-time checks (the user's rule).** Checks are per construction (slice bounds, array length) or
  opt-in by a named call that fails (`try a.Get(i)`, `try x.Narrow<I32>()`, `std/arith`); in release builds - a
  checked build (E16g: test, -debug, interpret) checks indexes, divisions and shifts the program wrote, where speed does
  not matter.
- **Optimizations are mine to decide (the user, 2026-10-27).** Those that change no meaning are never a question
  (docs/optsurvey.md lists what was built). Benchmarks against C are in `bench/` (not in verify; the Benchmarks Game set with peak memory, HISTORY.md "the Benchmarks Game set", 2026-11-21). No loop alignment
  (`-align-loops=32` measured 2026-11-21: one row's layout bought back, others moved both ways, +2% code) and no SLP off at the
  link (sha256 level with C, the opaque-call rows 25% slower) - HISTORY.md, "after the back end's cut". E39's byte dot
  product (`(x * w).Sum<I32>()` over `U8` x `I8`, `LaneDot`) is one helper over every lane: vectors of `I32` lanes
  carried to the end and reduced once, four steps a turn, the short last step masked (AVX-512BW) or byte by byte; a step
  is vpdpbusd, called by name where the target has avx512vnni or avxvnni, else a widening multiply-add; on aarch64 (`U8` x `U8` or `I8` x `I8`) it is one sdot/udot step
  where the processor has dotprod, chosen at run time from HWCAP where the target does not (2026-12-28); an `I64` total
  reduces every 8192 steps so no lane overflows (2026-11-17). The **grouped total** `a.Sum<A>(n)` (E39, mine,
  2026-11-17, no syntax added) is an `Array<A>` of a lane per `n` lanes, an operand of exactly `n` lanes one group's,
  shared by every group; `x += (a4 * w).Sum<I32>(4)` over bytes (`LaneDots`) is vpdpbusd acc, broadcast(a4), w where
  the target has VNNI, x's lanes loaded and stored, else on AVX2 a vpmaddwd step (bytes widened to 16 bits, pairs
  summed, exact; 2026-11-28), else the plain sum; any other use builds the array.
  `x += (a2 * w).Sum<F32>(2)` over BF16 is the same LaneDots, vdpbf16ps where the processor has avx512bf16 (written
  as inline assembly: the feature stays off in function attributes, B12c, so `Target.PairDot` carries it), else
  per lane by two fmas with subnormals flushed - bit for bit the instruction's (2026-11-23).
- **Exclusive parameters (O43, mine, 2026-11-17).** A writable reference parameter passed as one pointer is written
  `noalias dereferenceable(size) align(a)` where the compiler proves nothing else the call reaches can reach its
  storage: by T36 two places overlap only where one's type holds the other's in place, so no other parameter, the
  result built through memory, nor the referent's own references may reach a type holding the referent or held by it;
  and the body, through all it may call (effects), reads no global that changes or holds a reference, calls nothing
  unknown, no C but its math, starts no task, waits on nothing, makes no atomic operation. Lambdas and generators get
  none. A whole-program fact (B3i, "O43 NAME"). LaneDots' helper tags its loads and stores (T36). `writable` is added
  only where no task can run beside any call (2026-11-18, the user's "unless the compiler proves we are the only one"):
  nothing in the whole program starts a task and C cannot call back in (effects.Alone, bit 62 of the fact) - elsewhere
  another task writing another field of the referent is legal, which a store LLVM adds would lose. Changes no meaning. Kept so beside tasks (the user, 2026-11-23): a writable reference parameter does not hold its whole referent for the call; a kernel accumulates in a local and copies out.
- **An assignment reads its own place first (O46, mine, 2026-11-22).** `P = e` with P a number or Bool place (not
  packed, not weak) and e made only of constants, reads of plain places (locals, globals, fields, elements; no `.Get`),
  arithmetic, comparisons, conversions and choices - no call, no `try`, nothing that leaves - reads P once into a local
  before e where e reads P (written the same way: one local or constant index, one reference local, or a compound
  assignment's old value), and e's reads of P use it. e cannot write P and the store follows, so P is read where it is
  written anyway: changes no meaning. LLVM then makes `p[l] = v if c and p[l] == k else p[l]` a select instead of a
  load under a branch it cannot speculate (3-9x in oann's Potts pick loop).
- **Slice bounds tested before the loop (O44, the user's choice over a `mut` exclusivity rule, 2026-11-18).** A
  counted loop (`for k in range`, `for x in a`) that calls nothing, starts no task, defers nothing and stores only
  scalars is versioned where its checked slices' bounds are `start + step * k`, start and step computed from what the
  loop does not change (parameters and locals no reference reaches, locals it declares, literals): before the loop each
  bound is computed at the first and last turn and tested (count under 2^31, starts under 2^62, steps under 2^31, so
  nothing wraps and a bound is linear between), the copy run when all hold leaving those slices unchecked, the loop as
  written otherwise. A base read through a reference local is read before the loop only where that reference is never null (review3). A slice span is unchecked only where every slice written there (comptime copies) is proven.
  Changes no meaning: the checks left out cannot fail, and a loop whose test fails runs as written.
- **BF16 widening stays integer (O45, mine, 2026-11-18).** A BF16 widened is its bits `zext` to i32, `shl` 16 and
  `bitcast` to float (`widenBF16`), never `fpext bfloat`, and a BF16 converted to an integer is widened so first (2026-11-28: LLVM 18 cannot select a vectorized `fptosi <N x bfloat>` on AVX512-FP16 without AVX512-BF16): LLVM 18 scalarizes `fpext bfloat` (no SLP, a scalar FMA a lane) and
  its vector form stops the X86 backend ("Do not know how to soft promote"). The integer form vectorizes (vpmovzxwd,
  vpslld, a zmm FMA a vector); what took apart BF16 dot products with more than two sum chains is LLVM's SLP order, not
  the IR: it visits a loop's exit block before its header, so a total of two chains' own lane sums (or two rows' results
  stored side by side) seeds a 2-wide tree pairing the chains' last lanes, back through the loop - unprofitable for F32
  (gathered floats), profitable by one for BF16 (the zext/shl it saves). No form of the widening and no narrow LLVM
  option changes it (`-slp-vectorize-hor=false` does, for every program); a kernel adds its chains lane by lane before
  one lane sum (oann kernels/gemm `dotRow`).
- **Testing.** `make verify` runs the corpus, std's tests, `checks/` (must-fail cases and whole-build scenarios) and the
  port's diffs; `make race`, `make scopesan`, `make fuzz`, `make scopefuzz` stand apart. Old tests are kept (the
  user's rule). The suite runs side by side, at most a job per core, each test build, interpreted run and heavy tool
  build behind the memory gate (compiler/tools/memgate.olang, 2026-11-14, the user's "machine-agnostic"): it starts
  once the memory the machine, container or cgroup has now leaves room for its measured peak beside what the running
  ones may still take - never a fixed size or core count (docs/testmem.md); `make quick` is the edit-test loop; `make
  verify` stays the gate. `make` and `make quick` rebuild build/olang by itself from newer source and bootstrap it
  again from a seed newer than it (2026-11-17); `make seed` leaves build/olang newer than the seed it wrote.

### The C compiler and the port

- **The C compiler, stage 0, is removed (2026-10-23; the user's decision).** Its last commit is tagged `stage0-final`.
  The oracle is `compiler/goldens/`; building from nothing is the generated seed (`seed/`, `make seed`, `make
  bootstrap`, with clang alone - the user, 2026-10-18). The compiler is `build/olang`. No splitting files for size (the
  user).
- **The port is a redesign (the user's rule):** a hand-written scanner, recursive descent with Pratt expressions, a
  demand-driven checker over an AST of enums, §8 as its own pass, MIR, one evaluator for comptime and the evaluator, LLVM
  IR emission per module (`compiler/DESIGN.md`). Acceptance is the test suite plus stage 1 rebuilding itself. Compile
  speed is a first-class goal (the user, 2026-10-23). The port builds itself (stage 1 == 2 == 3).
- **Numeric traits: `Float`, `Integer`, `Number` (T35c, T31, 2026-10-17, the user's decision).** Closed prelude traits
  satisfied by the four floats, the eight integers, and all twelve; `Bool` none. **A declared type never satisfies
  one, `extends` included (mine)**. 
- **A literal reaching a constrained variable takes a type its constraint allows (G9a, G19, T35c, 2026-10-18, the
  user: "math.Sqrt(4) should not be an error").** A variable only numeric literals reach binds the widest of their
  types unless that fails the constraint, then the first of `F64, I64, U64, F32, I32, U32, F16, BF16, I16, U16, I8, U8`
  that meets it. A typed argument binds its own type.
- **Traits: extends, closed, intersections (T30a, T31a, G19, T35c, 2026-10-24, the user's decisions).** `type Dwelling
  trait extends Shape, House { ... }` has its methods and every extended trait's. `type Float trait for F16, BF16, F32,
  F64 { }` is **closed**: met by the very types it lists and nothing else. `<T Shape House>` is an intersection. A
  `match T` over a closed trait's types needs no `case _`.
- **Requirements, read off the body (D17, D17e; contracts removed, the user 2026-11-15: "Remove contracts yes").** A
  function's, method's or constructor's requirements are the asserts and checks its body begins with - a check being
  `if not C: error ArgumentError.Invalid("f: C")` (or `if C: ...`, requiring `not C`); no syntax of their own, the body
  checks them as it checks any statement. explain, doc and hover show `# requires: C`; at a call whose arguments the
  evaluator computes each is decided while compiling (D17e: a false one an error at the call, unless it is a check's and
  a catch there takes ArgumentError); `olang api` reports a gained or changed requirement as breaking. A trait method
  states none. `olang fix` (requires_migrate) turns each old contract item into such a check. **E26c**: a conversion
  the evaluator computes that does not fit (`U8(300)`) is a compile error naming `x.Narrow<T>()`.
- **`olang fix FILE|DIR...` (B17, B1, 2026-10-24, the user: "runs every idempotent migration tool in order; no version
  marker").** Runs the migration tools of `tools/` over the files in the order the changes were made; `-check` lists
  what would change, status 1 where any would, 2 on failure. Not every tool is idempotent (tools/README.md). Each tool
  is built once into olang's cache, keyed by its sources, std and the compiler; one runs only where a trigger text of
  its forms stands in the files, the driven ones only over files the compiler reports an error in (2026-11-15: oann 555 s
  to 128 s cold, 408 s to 49 s warm).
- **The std a compiler reads (B1a, 2026-11-15).** `OLANG_STD`, else the std it was built from (`-define BuiltStd=...`,
  given by the makefile's self-builds) while it is there, else `../std` beside it; `fix`'s tools beside that std.
- **Error names print qualified (B5, S16, S18d, E35, 2026-10-24).** Wherever the compiler or runtime prints an
  error's name it is written as source writes it outside its module (`io.Error.Failed`).
- **Definite initialisation; arrays written once with no clear (D13d, D13e, D14d, E27, T7c, 2026-10-26, the user's QBA
  and QBJ).** A local or constructor field with no value whose type has no zero value must be assigned on every path
  before any read. **Globals (D13e):** a global declared with no value is assigned by `NAME = expr` inside a top-level
  `if` below it. **Arrays:** a comprehension never clears its storage; `Array<T>(n)` filled by the very next `for i in
  range n` storing `a[i]` once is not cleared (D14d).
- **The formal specification (`SPEC.md`) and the spec-first process.** `SPEC.md` is the normative, current-state-only
  reference manual (rules numbered `<prefix><n>`; EBNF grammar) - no narrative, no history, and no mention of
  CLAUDE.md, Claude, or the design process. A language change is made spec-first: write the rule in `SPEC.md`,
  implement so the code conforms, then record the *why* here (and in HISTORY.md).
- **std/http keeps secrets out of curl's arguments (2026-12-12):** the header fields reach curl as a configuration on its standard input (`--config -`, values quoted for it) and a request body in a file made with `os.File.CreateNew` (owner-only 0600, O_EXCL so nothing at the path is followed or reused), removed when the request ends; arguments show in every user's process list. `File.CreateNew(path)` fails with `Error.Exists` when anything is at `path`.
- **std/p256, aes, ccm, kdf, spake2p (2026-12-22):** constant time on secrets without tables: AES's S-box computed on a block at once in a U128, P-256 in four-word Montgomery form with one complete addition formula and a masked add at every bit; points from outside checked to be on the curve, only the 65-byte form taken; ECDSA nonces are RFC 6979's; `p256.Key` renders as `Key(secret)`; SPAKE2+ has both RFC 9383's and draft-bar-cfrg-spake2plus-02's key schedule. The vectors are `tests/crypto_vectors.olang`, written apart from the modules. How the timing was checked: HISTORY "std/p256, std/aes".
