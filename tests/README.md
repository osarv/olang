# tests/

The language's main regression suite: ordinary olang programs whose `test { }` blocks
(and, for one file, whose `main`) pin down what olang means. The compiler-level checks that a
test block cannot make (programs that must fail to compile, whole builds) live in
`checks/`; the standard library's own tests sit beside its modules in `std/`.

## Files

- `shared.olang` - the big test file. Foundational types and functions with no imports,
  and most of the suite's tests. The base of this directory's import graph.
- `worker.olang` - cross-module tests: it imports `shared`, `Base` and `runner`, and
  `runner` imports it back, forming a deliberate import cycle.
- `runner.olang` - the other half of that cycle. It has a `main`, and `make verify`
  builds it as a real program with `-b` and runs the binary, which exercises the
  production compile path as well as the tests.
- `Base.olang`, `Lib.olang` - small modules imported by the files above (`Base` is
  re-exported through `worker`, to test transitive re-export). Their capital
  letters are deliberate: a file's capitalization is part of its interface (M4), so
  an importer's alias is public and can be re-exported.
- `geom/` - `rect.olang` and `measure.olang`, two modules that import each other,
  imported by `runner`.
- `cycleorder.olang`, `cyclepartner.olang`, `cyclepick.olang` - an import cycle whose root re-exports a third module,
  the cyclic import declared first: the partner reaches the third module's generic through the re-export (M13).
- `condimport.olang`, `condimportx.olang`, `condimportcycle.olang` - a chain through an import that a top-level `if`
  only evaluation decides adds (B9c), alone and inside an import cycle: the importers are parsed again once it is decided (M13).
- `any.olang` - run-time trait values (`any Trait&`, T32-T34).
- `display.olang` - a type rendering itself richly (Display, B23): a small table shown as HTML in a notebook; checks' `jupyter` scenario imports it.
- `weak.olang` - weak references and generational types (T2d, T13d, O8e): a list, a tree and an LRU cache with weak
  links, a generational value held by reference, and weak places reading `null` once no owning place holds their node
  (removals, a subtree cut off, an eviction, a Map that grows, a Vec's pop).
- `reclaim.olang` - reclaiming generational instances (O8e): removed nodes' slots reused while weak places to them read
  `null`, an orphan kept by a local, a node in use across the call letting go of it, a cycle and a destructor type kept.
- `reclaimtasks.olang` - a program with tasks reclaims nothing early (O8e), clean under `-race`.
- `bench.olang` - benchmarks (std/bench, B19b): run once here, measured by `olang test -bench tests/bench.olang`.
- `errsets.olang` - error types declared as types, named error sets and the error a catch clause names (T19, T19a,
  R11b, R3a), each computation baked while compiling beside the same one at run time.
- `lanes.olang` - lane-by-lane array operators, totals (`Sum<A>` worked in a wider type among them), lane comparisons and masks (E39), baked and decided while
  compiling beside the run time.
- `axes.olang` - subscripts by axes (`m[0:2, :]`, `m[..., 1]`, E16f) and nested literals (`Matrix[[1, 2], [3, 4]]`,
  E21) on a matrix, a cube and a generic tensor, and indexing by any number of indexes with stores into slices (E31e: a
  variadic `At`/`SetAt`, `SetSlice`), decided while compiling beside the run time.
- `barelits.olang` - literals with no type before them (E19-E21, E27, S13h, E20): made as the type expected where they
  stand, else their own (`[1, 2]` an `Array<I64>`, `["a": 1]` a `Map<String, I64>`), beside the type-in-front form;
  generic calls, patterns, baked and decided while compiling beside the run time.
- `textplus.olang` - text joined with `+` (E11b): pieces and String values, `$` binding tighter, grouping, `+=`, a long
  chain (one join), joins over lines, generics and a trait seeing `String.Plus`; baked and decided while compiling.
- `utf8text.olang` - UTF-8 in comments and literals (L1): Swedish words in strings, raw text and comments, a literal
  its UTF-8 bytes (`Len` counts them), equality, joins and `$`; baked and decided while compiling beside the run time.
- `paramdefaults.olang` - defaults reading the parameters before them (D8a): the receiver, a reference, a
  constructor's, each argument evaluated once and in order, decided while compiling too.
- `viewdtor.olang` - a value made by a builder holding an outer reference, viewed by a local struct, destructed as its
  function returns; a view handed back keeps it (O17, R1, O15).
- `bf16int.olang` - BF16 values converted to integers across a loop the vectorizer widens, truncated toward zero
  (T4; the BF16 is widened to an F32 first, which LLVM 18 needs on AVX512-FP16 without AVX512-BF16).
- `intwidths.olang` - integers of every width, I1 to I128 and U1 to U128 (T4a), at compile time and at run time.
- `condnull.olang` - a conditional of an array reference and `null` (E28, T2c) given to a generic type's method, a generic
  function, a plain function and a typed local, both branches, decided while compiling beside the run time.
- `fnref.olang` - function types reference-only (`fn&`, `fn?&`, T21), declared function types (`Handler&`, T21b) and
  arrays that may be null (`String?&`, T2c), baked and decided while compiling beside the run time.
- `keyenums.olang`, `keyenummod.olang` - key enums (D4a): a type's keys declared as an enum among its members, read by a
  generic through `T.HasMember` and a case's `Value` (G32, G34), text raw values with no type written (T17e); functions
  reflected (G41) beside a router and a command table of function values, baked beside the run time.
- `members.olang`, `membermod.olang` - type members (D4a): the prelude's `T.Accumulator` default and its overrides, a
  program's own override, an extends type with and without one, a generic owner's member, members declared in place (an
  enum read by reflection with its text values, a struct with a method); baked and decided while compiling beside the
  run time.
- `fixedrows.olang` - T7d: rows an array of arrays lays out in place, stored where rows of a run-time length are
  held (a field, a Vec's element, a mutable global, a local assigned again, a returned value), copied in at the store.
- `paramgrow.olang` - a by-value parameter grown (a Vec pushed, a struct's Vec field pushed or given a new Vec) and
  handed back: what it grows is built where the result goes (O26a); run under the scope sanitizer by `make scopesan`.
- `valueparts.olang` - QCE: arrays of a run-time length held by value inside values (fields, elements, payloads, type
  arguments, a constructor's by-value parameter) - stores copy in, a copy of the whole copies them, a by-value argument
  is the callee's own copy; `Map<String, V>` owns its keys. Baked and decided while compiling beside the run time.
- `handover.olang`, `inplace.olang` - D9h: value results viewing what a function is given handed over uncopied where the
  caller only reads them, copied where it keeps them; locals holding views in place of copies where nothing could tell.
  `handoverglobal.olang` - the same with a global reaching writable storage, which keeps every such view a copy.
- `freshref.olang` - E12c, O6: a fresh value given to a read-only reference built where the reference goes - a
  conditional's chosen arm, a try's call (with a default too), a text or a call's result stored in a field with a region
  of its own (a Trim() of the callee's own text copied there) - read back after a churn.
- `fnvalues.olang` - T22a's open point 5: functions handing back what a reference argument refers to - whole, a view of
  it, through a lambda - as function values, a call through one landing where its argument lives; and a lambda passed
  as a value no call follows building through a captured helper's field, found where the field's referent lives (O29);
  baked beside the run time.
- `unique.olang` - unique types (T13b): fresh values land by value, any other copy is a reference, a by-value parameter
  handed on at its last mention, holders and collections following their parts; baked and decided while compiling.
- `drops.olang` - destructors run where the holder lets go (O15): a by-value variable's as its block is left, a
  parameter's at the callee's end unless handed on, a holder's parts, a store over a place; the
  whole order decided while compiling beside the run time.
- `textfields.olang` - a constructor's fields given text or an array by default (C2a, C2g): a literal, a joined text, a
  parameter's default punned, an array, a nested instance's text - each read back after an arena churn, baked and decided
  while compiling beside the run time.
- `heldfields.olang` - a `:=` field made by a builder's, a fallible call's `!` or a `catch default`'s value (D15, C11):
  its destructor runs once wherever its holder is held - a variable, a store, a Vec, a Map, an array.
- `kept.olang` - a local kept past its block or loop turn is built where it is kept (O28, O17, D9i): each turn's value its
  own, read back after an arena churn; decided while compiling beside the run time.
- `keptparams.olang` - a by-value parameter kept past the call copied at entry where it is kept (O28, O14, C2g): handed
  back, given as a function value, held by the instance or a reference parameter's Vec; a match binding kept past its
  clause (S13b); read back after an arena churn, decided while compiling beside the run time.
- `nll.olang` - a reference local typed per assignment (O25i): a cursor walking a widget's parents, a list's tail
  appended through one, an option kept from a parameter's array, an element of a constant literal (T25d), versions given
  in a catch clause, read in deferred code, captured by a lambda, given in a loop and read after it; read back after an
  arena churn, a baked global and top-level asserts deciding the same while compiling.
- `fnrel.olang` - a function value carries its relations (T22a): a named function and a lambda keeping what they are
  given, held in locals, handed back by calls, chosen by a conditional, given again in a loop, an adapter held in a
  local - each call through one judged as the direct call it is; read back after an arena churn, baked globals and
  top-level asserts deciding the same while compiling.
- `heldexact.olang` - a writable reference read out of a vector (`b := bs[i]` for a `Vec<mut N&>`) and kept by a
  local lives where the vector does (O25g, O26a): kept outside a block, linked to, pushed into, captured, given to a task;
  read back after an arena churn, decided while compiling beside the run time.
- `globalthrough.olang` - a writable reference a call hands back - a global's, an argument's - passed straight on to a call
  that stores through it (O18c): through wrappers, conditionals, matches, tries, function values, a task; read back after
  an arena churn.
- `globalparts.olang` - a global struct whose text and array fields are stored one at a time while in use, and which is
  given another value whole (O8f): what one field keeps is no region the struct lets go of.
- `callonce.olang` - a call an operator reads the result of more than once runs once (E16a, E31b, E32): slices with an end
  left off, stores through `At`, cases compared with their payload, counted for each form, while compiling too.
- `tasklambdas.olang` - lambdas given to functions that call them in tasks, and elements such calls keep: what is kept
  (the element itself, a lambda stored inside another, what tasks build through captures) read back after churn.
- `globalview.olang` - a method's local made from its receiver's array field (`d := f.data`) in a program with a mutable
  global of the type (D9h): read in place, the global's or a local's, where nothing its block runs may write a global;
  the copy it means where a call in it may.
- `viewplace.olang` - storage kept for a view (O27 as placement): a turn's text kept through views of it, a view handed
  back of what a function builds, a slice of a temporary kept in a parameter's field, a generator's views of a local it
  made, a closure over a turn's local kept in a field, a part of an instance kept past its turn; read back after an arena
  churn, a baked global and top-level asserts deciding the same while compiling.
- `litmut.olang` - a Vec and a Map literal of elements holding writable references (E19, T25c): walked writably, each
  reference still reaching its referent.
- `mapmut.olang` - a Map whose values hold writable references walked by `for e in m` (S9c, T25c): read-only through
  IterRef (each entry a read-only copy), writably through IterMut and ValuesMut, a write reaching the arrays the values
  refer to; a plain map as before; decided while compiling too.
- `cfnptr.olang`, `cfnptr/` - C function pointers (X13a) with a C file of the corpus's own, imported: a struct of them
  filled from export fns and called by C, C's own called through, and a table reached through a pointer to a pointer as
  JNI's is; a fresh struct's nulls and its layout decided while compiling.
- `feedpart.olang`, `feedpartsave.olang` - a local copied from a struct global, a field given an element of a global
  array, then stored back whole, in a module whose global's place keeps (an export fn handed to C reaches a global):
  every field the global holds afterwards is its own (D9i, O8d).
- `winspawn.olang` - a console program started from a program with no console (a GUI program) runs with
  CREATE_NO_WINDOW and its output still comes back; the Windows runtime's source held to that flag (B12f).

Imports are relative to the importing file. A module's identity is its path from the
working directory (M22), so these are `tests/shared`, `tests/geom/rect` and so on.

## Running them

From the repository root:

- `make test` - every `test { }` block in the repository, these files included, several files at a time
  (`PARALLEL=1` one at a time); the files that failed are named at the end.
- `build/olang test tests/shared.olang` - one file's tests.
- `make run` - build `tests/runner.olang` as a program; `make verify` then runs `build/tests_runner`.
- `make quick` - the edit-test loop: the whole suite (tests, checks, the runner, the port's diffs) on the compiler
  already built, rebuilt once by itself when its source changed. About three minutes.
- `make verify` - the full check before calling a change done, the gate before every merge: `make quick`'s suite after a
  clean build and the bootstrap from the seed.
- `make race`, `make scopesan` - the same suite under ThreadSanitizer and the scope
  sanitizer. They are not part of `verify`.
