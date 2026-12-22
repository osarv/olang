# What changes with what

When one part of the project changes, these others must change with it. One section per kind of change; each lists the
places, in the order to touch them, and why. `make consistency` (compiler/tools/consistency.olang) checks the edges
marked **[checked]** and names the file that is out of step; the others are by hand. `CLAUDE.md`'s checklist says what a
language change needs in all; this is the map of where.

Records for every change: `SPEC.md` (the rule), `docs/settled.md` (current-state entry), `HISTORY.md` (the story),
`.claude/memory/decisions.md` (a question left open).

Every change to what olang means keeps the interpreter comparison green (`interp@FILE` and `interp@casesK` in the
suite): `OLANG_EVALUATE=1 olang test` and `OLANG_EVALUATE=1 olang FILE` run each test file and run case as the build does, held to `compiler/goldens/run.txt`. A test
added or a run case changing what it prints means `make rungold` (the built runs captured again, each difference
explained first); a difference the interpreter must have is listed in `compiler/tools/evaldiff.olang`'s `Expected`
(or, never ending interpreted, `Skipped`) with its reason - and fixed in `compiler/eval.olang`/`interp.olang` wherever it
is no B3e limit.

## A keyword

| place | why |
|---|---|
| `SPEC.md` L9 (the reserved list) and the grammar | the normative list **[checked]** |
| `compiler/token.olang`: `Tok` case, `Tok.Text`, `Keyword`, the test's list | the scanner; `Text` is the one table the check reads **[checked]** |
| `compiler/parse.olang`, `ast.olang` | the form it begins |
| `compiler/unparse.olang`, `fmt.olang` | the formatter's layout and spacing for it |
| `compiler/names.olang`, `check.olang`, `typed.olang`, `lower.olang`, `eval.olang`, `emit.olang` | meaning; the evaluator must agree with the run time (CLAUDE.md step 3) |
| `compiler/session.olang` `Keywords` | the language server's completion words **[checked]** |
| `editors/nvim/syntax/olang.vim` | highlighting **[checked]** |
| `compiler/goldens/tokens*.txt`, `ast*.txt`, `layout.txt` (`make tokgold astgold layoutgold`) | stored scanner/parser output; stale files are reported |
| `fuzz/gen.olang`, `fuzz/scopegen.olang` | the generators, if the form can occur in a program they write |
| `tools/*_migrate.olang` + `compiler/fix.olang` | when old code must be rewritten (see "A migration") |
| `tools/keyword_rename.olang` `Words` | a new word other people's code may use as a name: renamed with a `_`, its own place left |
| `tests/`, `checks/cases/` | a run test, an evaluator-decided test, a must-fail case naming the diagnostic |
| `docs/README.md` / `std/README.md` | only if a doc teaches the form |

## A promise word (`noalloc`, `noblock`, `nospawn`, `norecurse`, `noextern`, `pure`, `returns`, `keeps`, `borrows`, `noborrow`)

An ordinary keyword (one tier, L9): the "A keyword" section above, and the words of one place before it (`any`, `unique`,
`immut`, `packed`, `commutes`) are keywords too. Add: `SPEC.md` L9a's field list and the rule giving the word its place
(T21c, G42's table); `parse.olang` `keywordNamesField` and `promiseWord`; `token.olang` `EndsStatement` (a word that may
end a function type ends a line's statement); `ast.olang`, `unparse.olang` (the words), `types.olang` (`PromiseNames`, the
bits, identity, `Canon` and `PromiseText`), `generic.olang` (`promisesOf`'s misuses, `promiseBit`, `canonPromises`);
`scope.olang` (a relation word: `boundEdges`) or `effects.olang` (an effect word: its fact in `Fact.Named`, its row in
`Facts.Bound` and `Breaks`, SPEC G42's table; judged at the places `check.olang`'s E12 fit records, `judgeEffects`); `explain.olang`'s
`# fits:`; `msgs.olang` and `diag.txt`; `tools/keyword_rename.olang` (the word joins its list so other people's code is
renamed); `checks/cases`. `pure` and `keeps` are read beyond their own pass (docs/fnvalues.md 4.6): `types.olang`'s
`PromisesPure`, `ReachesImpure` and `ReachesWrite(t, clean)`, by `free.olang` (`valueCall`, `typeKeeps`), `lower.olang`
(D9h's `quietCall`), `check.olang` (E31b's `plainArg`, `pureFnArg`, `collWalk`, `settleInPlace`) and `views.olang` (M19g's
value calls) - a word that changes what `pure` or `keeps` lets a value do changes them too. A trait's method takes the words
too (T30c): `parse.olang` `sig`'s `ofTrait`, `generic.olang` `TraitSig` and `AnySlots` (`types.olang`
`ReceiverPromises`), `check.olang` `traitHeader` and `judgeTables`, `scope.olang` `anyTables` and a `Dispatch` call's
bound, `effects.olang`'s `Dispatch`.
A word is also read by the tools: explain's `# fits:` (`explain.olang` `fitsLine`, `scope.olang` `RelationWords`), the language
server's completion (`session.olang` `PromiseTargets`), `api.olang` (`EffectWords`, `wordsOf`: effect words and relations are
compared with their variance) and `checks/fixtures/apicaps`. **[checked]** by `make consistency`: every effect word of
`types.olang`'s `PromiseNames` has its fact in `effects.olang`'s `Fact.Named` and a row in SPEC's T21c and G42 tables
(`compiler/tools/consistency.olang` `PromiseFacts`).
A kind of code G42 counts as a failing way (`typed.Fails`, `effects.olang`'s `coldBlock`/`coldExpr`) changes SPEC G42's
paragraph on failing ways, `tests/factsfailing.olang` and the `noalloc` row of T21c; `Fact.Allocates` (every way, read by
lowering's task scopes) and `Fact.Running` (G42's) must stay apart.
A stack slot lowering gives a temporary or a reference local (`lower.olang` stackArg, slotted) is counted by G42 through
the same judgement (`typed.olang` `RefsKept.None`/`OwnSlot`, `effects.olang` `onStack`/`ownSlot`): a change to one
condition changes the other, SPEC G42's `Allocates` row and `tests/slotfacts.olang`. A value local the scope pass may
place where it is kept (`scope.olang` letMoved, paramLift, ownLifts: O26a, O28, R3) is counted by `typed.olang`'s
`RefsKept.Kept` (`effects.olang` keptLocals): a new reason to place a local off the frame changes Kept.
Exclusive parameters (O43, `effects.olang` `Exclusive`, written by `emit.olang`'s `exclusive` as noalias) rest on T36 and
on what a body may reach: a new way for code to reach storage - a kind of global, a call through something not followed,
a synchronisation (`Facts.Atomics`, `Blocks`), a type laid out or punned another way (`heldIn`) - changes `Exclusive`.

## What folds while compiling

`generic.olang`'s `FoldKnown` (through `check.olang`'s `knownInt`) decides T7c's lengths and E16h's proofs alike: widening
what folds widens which indexes, divisors and shift amounts are errors - SPEC E16h's list, `tests/proven.olang` (what stays
legal) and the checks cases `e16h*`. A way to cut a loop's turn short (`typed.CutsShort`) or a place an index is reached on
every turn (`typed.EveryTurn`) is E16h's too, and so is what makes a local fixed (S8c: `fixedInits`, `writes`, `noteWrite`),
which `fixedInt` reads through.

## An operator or punctuation

As a keyword, minus `Keyword`/session/nvim (those carry words only), plus: `Tok.Text` for its text; `parse.olang`'s
precedence table (Pratt) and statement-ending rules (`token.olang` `EndsStatement`, L18 in SPEC); the
operator method name (E31 in SPEC; `std/prelude` declares it for the built-ins; `check.olang` elaboration); the lane
operators (E39) if it applies to arrays; `eval.olang` and `emit.olang` for the computation, including the 128-bit and
odd-width paths (`tests/intsweep.olang`); `tools/precedence_migrate.olang` if precedence moves. `+` on text is
E11b's join (`check.olang` `textPlus`/`opAst`, `String.Plus` in `std/prelude/text.olang`); the parser's `Adjacent` reading
stays for `tools/textjoin_migrate.olang`, so a change to how `$` or a literal is read keeps it reading the old joins.

## A lane dot instruction (E39's LaneDot, LaneDots)

A shape the compiler gives a target's dot instruction: `check.olang` (`laneDotShape`, `laneBF16Shape`,
`laneDotGroups`), `mir.olang`'s verifier (the operand types LaneDots takes), `emit.olang` (`laneDotsFn`, `pairDotsFn`),
`eval.olang` (`laneDots`, `pairDots`: the same arithmetic, bit for bit), SPEC E39, `tests/lanes.olang`, and the checks
scenario `listing` (`checks/fixtures/listing/vnni.olang`, `bf16dot.olang`, the instruction grepped from `explain -asm`).
A feature turned off as IEEE-unsafe (`target.olang` `IeeeUnsafe`, B12c) that such a shape needs is carried beside the
attributes (`Target.PairDot`), into the emitter (`olang.olang` `emitter`) and the build records' key (`records.olang`).

## A declaration form (D4-D19; type members D4a)

A new top-level form - a case of `ast.Decl`, or a new spelling after `type`/`fn`: `parse.olang` (`typeDecl`,
`ownerAhead`), every exhaustive match over `ast.Decl` (`names.olang` `collect`/`bodies`, `generic.olang`
`addFns`, `check.olang` `decls`, `unparse.olang`, `session.olang`'s symbols, `doc.olang`'s items, and
`compiler/tools/dump.olang`, which `make` builds for the goldens); `load.olang` `typeNames`, a token scan of `type NAME`
that feeds the prelude's type set and the parser's oracle - a form whose name after `type` is no type of the module (a
member, `type U8.Accumulator`) must be skipped there; `explain.olang` `Item` and `doc.olang` `declAt`, which read a
dotted name as `Type.Method` first; goldens (`make tokgold astgold layoutgold diaggold modgold`); the seed when std
uses the form (seed/README.md).

## A literal form (E19-E21, E27, S13h)

A form of `[...]` - with a type in front or none (the type expected where it stands, else its own, E20): `parse.olang`
(`primary`'s `bareLit`, `arrayLit`, `comprehension`, `pattern`'s array patterns, `Subscripts` for every index's `[`);
`check.olang` (`row`/`litTarget`/`ownLit`, `madeLit`, `comprehension`/`comprOwn`, `invoke`'s bare arguments for G9a,
`elemsWritten` for patterns); `generic.olang` `Infer` (a `:=` field's or global's type, `ownLiteral`); `names.olang`;
`unparse.olang`; `fmt.olang` `markEntries` (an entry's `:` is any non-subscript `[`'s top-level colon, so the parser
must list every subscript); `eval.olang` only through the typed tree; `tests/barelits.olang`, `tests/literals.olang`;
`checks/cases/e19*`, `e20*`, `e21*`; goldens (`make tokgold astgold diaggold`, and `run.txt` for a new test). The
editors and the language server carry no list of literal forms.

## A rule number or a diagnostic

| place | why |
|---|---|
| `SPEC.md`: `**RULE.**` paragraph | `olang explain RULE` and the diagnostics' `error[RULE]` read it from here; a removed rule leaves a gap, never reused |
| `compiler/msgs.olang`: one function (`) r.Msg { return r.Msg(Diag.X, ...`) and a `Diag` case | the table's source; its rule must exist in SPEC (held by `checks/checks.olang`) |
| `compiler/goldens/diag.txt` (`make diaggold`) | the stored text of every failing case |
| `checks/cases/NAME.olang` | `# check: fail TEXT` names the diagnostic |
| `compiler/README.md`, `checks/README.md` | counts and descriptions |
| code that reworded a message | grep `checks/cases` and `checks/checks.olang` for the old text |
| a refusal that becomes accepted | its `checks/cases` become `# check: run` cases (saying what they were), `make rungold` |

A `-memory` row (B18) is said in one place and read in two: early freeing's in `compiler/free.olang`, a placement's
(O27, its destructor sentence, O15; a become chain's tail scope, S21, `Placement.Tail`) in `scope.olang`'s
`Placements`, which `olang.olang`'s `-memory` and `session.olang`'s `Placed` (the language server's hint) both print. A
change to one: SPEC B18's quoted text, the `checks` scenarios `memoryplaced` (its `tail.olang` for S21) and the
earlyfree fixtures that grep it. A gap row (O8f, B18a: `free.olang`'s `gap`, `unfollowed`, `libraryGaps`, counted in
`Gaps`, which `olang.olang` turns into `msgs.MemoryGaps` under `-check`): SPEC O8f and B18a, docs/freeing.md's gap
table, the `checks` scenario `freeing` (its `gaps.olang` greps the row; every earlyfree fixture must stay gap-free). A
turn row (B18a: storage built outside a loop's turn that no place lets go of - `lower.olang`'s `liftedCopy`, `turnKept`,
`keptResult` and `builtResult`, pushed to `LiftGaps`, which `olang.olang` prints and counts under `-check`) reads free's
facts (`PreservedSite`, `ResBuilds`) and the scopes lowering builds in (`keptArgs`, a call's result scope): a change to where lowering builds an argument's copy
or a call's value changes it, and docs/freeing.md section 4. A closure a call makes for a function value local kept on
some turns (`lower.olang`'s handsPlan, handMake, handCall, handCopy, handOver; docs/freeing.md 2.4) is built in a region
its handles name and released by `mir.Stmt.Drop` (emit's `__olang_region_drop`, the evaluator's `closeRegion`); it rests
on `free.ClosureResult` and the callee's relations (`scope.olang`'s ResultOwn, KeptInResult) and on where the plan puts
a lambda's environment and a by-value argument it captures - a change to any of them changes it, and `closureKept`
names what it leaves (checks' freeing closurekept, kept's closuresKept). A
part built in slots (a `Map` entry's text, an array's text element: `free.olang` SlotPlace, SlotParts) is released by
`mir.Stmt.ReleaseSlot` and modelled by the evaluator's slot scope (`eval.olang`, each allocation a region of its own):
a change to one changes the other. A part place's value (O8f: an array a struct holds by value that is no slot place -
a `Vec`'s buffer, a `Map`'s slots, a text field; `free.olang` PartPlace, PartSite, PartsOnly) is built in a part region
(`mir.Rvalue.Part`, the runtime's `__olang_region_make_part`, a flag in the region header) and released by
`mir.Stmt.ReleasePart` (`__olang_region_release_part`, which finds it from the array's address through
`__olang_chunk_of`); an owner's anchor in one is read as part of its parent (`__olang_region_home`, in `emit.olang`'s
`anchorRegion`): the evaluator's part scopes (`eval.olang` `releaseHeld`, `regionHomeOf`) and the C-driven region test
(`checks/fixtures/regions/drive.c`, its `part` mode) change with them. Several anchors' regions are joined
(`__olang_region_join`, folded in emit's `anchorRegion`; the evaluator's `regionJoin`, drive.c's `part` mode): a change
to one is a change to all three. A value settled where it is built in a part
region (`lower.settled`) is settled by the part's array (`free.PartLeaf`), whose `anchorRegion` climbs no home - a
struct's would climb past the part region and close it; a change to that home rule (emit's `anchorRegion`, the
evaluator's `settle`) changes which values settle by their array (checks' freeing secondval). A region's header names the home of the thread
that made it (`%olang.region`'s last word, set by `__olang_region_make`; the header's size in `__olang_region_hdr_new`
and its memset): `__olang_close_kids` gives a region another thread made back there, and `__olang_home_drain` (in
`__olang_new_chunk`, `__olang_region_blk_new`, a retiring worker) takes it - condition 3's narrowing for joined tasks
(`free.olang` ownBody, taskLets, joinTargets, handedAtWait) relies on it, and ownBody reads `effects.olang`'s facts as
ownGoes does, so a fact added or renamed there changes both; its `globReach` (a join's tasks' globals) reads
`effects.olang`'s `GlobalsOf`, which must list every global a body counts as ReadsGlobals, RefGlobals or WritesGlobals.
A let-go releasing what a D9h view handed back names is kept from it only by D9h's own judgement: `typed.olang`'s
`NothingAfter` (no view from a body running code after its return takes the value - a new kind of such code, beside
deferred code and destructors, joins it) and `StillParams` (the parameters a local handed back may view, Settle's mask -
check and lowering must pass the same one, or CtorViews and the scope pass disagree with the copies lowering makes). A slot release puts back only a slot - text in a
region is left to it - in the runtime (`__olang_slot_release`, the chunk's owner read first) and the evaluator
(`releaseHeld`'s `slotRegion`) alike. An element's let-go of a Vec it walks (O8f gap 17: `free.olang` VecWalks, PartsLet,
VecFields - the prelude Vec's `data` and `n` by name, so renaming them changes these and `emit.olang`'s and `views.olang`'s
`data`; a Map's walk, of its live entries, MapFields - its `ents`, `n` and `next` by name, the live test `next[i] >= -1`
the prelude's `live` - with EntryOnly, so renaming them or changing how a removal empties a slot changes these) is lowered
by `lower.olang`'s partReleases and textWalk; a copy made in a part region is split by its partCopy (free.PartSplit;
a Map's other parts and its live entries by partOf and entryCopy, as a Put builds an entry), so a part region holds one
array - a change to how a Copy helper builds parts, or to how `Map.add` builds an entry, changes it. An element's
owner fields (gap 22: `free.olang` ReleaseLeaves, the owner first) are released in that order by partReleases, and an
owner's own let-go records the same leaves (`goParts`) that `lower.olang`'s ownerParts and leafPaths release; a copy
made for an owner (free.OwnerSite) is split by ownerCopy, a constructor's instance of several owner leaves copied where
the call's value goes (free.olang viewCtor's parted, OwnersSite) by ownersCopy at the view call's site in `lower.olang`'s
call - its owners kept for RSplit alone, freed through their parts - and a move into a copy's region (free.MovesLeaves) is
lowering's movable - a change to one of each pair changes the other. A constructor's instance viewing a copy of a value
local (D9h) is copied where it is kept - a return's (`free.olang` retCtorOf) as a let's (letCtorOf) - so the local is
never lifted or moved where the instance goes (`scope.olang` viewedCopies, dropViewed) and its argument copy is left out
(`lower.olang` keptCtor, keptView, which mirror the view call's own copy - inPlace, freshCtor); a constructor's instance
made fresh some new way, or that copy made later than the call's return, changes all three (gap 17). The stores
`occupy` makes are listed in `typed.Body.Rooms` (check.suppliedOccupy) and are no let-go in free.olang or lower.olang.
A copy's text of a place built in slots is built in slots too (round 8: `lower.olang` copySlots in the Copy helper's
`copyAt`), and `free.olang`'s `untracked` then keeps no slot place for a copy lowering makes - a new copy path in
lowering that builds text elsewhere changes `untracked`'s `made` callers with it. A view call's value read where it
stands is lent in the free pass as lowering reads it (`free.olang` readOf and textOf set `readArg` as `lower.olang`'s
readOut and text's readHere mark `reads`, so `call` names no copy): a new read-in-place site in lowering, or one given
up, changes the free pass's lends with it (2.4, wt-checkfalse). Condition 6 per value (`free.olang`
instRoots, instNames, instReaches; docs/freeing.md 2.5) reads `typed.LocalUses`'s escapes and calls (EscHard, EscOwn,
RetRefs, the lends, references, gives, links and holds), `RefsKept.NoneKept`, `typed.LastCopies` (D9i's moves) and the
same `effects.olang` facts ownGoes does, and mirrors `lower.viewCand` (a local written, assigned or stored into holds a
copy, never a view read in place): a local made able to escape or be moved some new way without those records, or a
view local lowering reads in place another way, changes it. Origins per path (`free.olang` refView, refsOf, pathsKnown,
ownLeaves; 2.4, wt-origins) read `typed.LocalUses`'s WrOther, EscHard and LendAt for "nothing points a local's
references anywhere no give told", and plainCtor reads a constructor body's statements (only field declarations, each
holding a reference given a parameter): a new way to write through a local, or constructor bodies that build their
fields some new way, changes them. A local holding its constructor's instance (free.madeLocal) is released at its
block's end by `lower.olang`'s endMoved as a moved value is - unless lowering moved it at its last use (D9i: EndsMade
lets movable move it, movedAway skips its release) - and relies on check.ownCopy copying such a struct wherever it is
stored otherwise. A let-go's text (`goSp`) must cover the call or the place it
lets go through - a let-go given no source text is judged to reach everything. The owner rule's slot places
(free.decide, anchorPlace) rely on a key built through a slot scope over a region landing in that region and on
`__olang_slot_release` leaving text in a region it did not make for one value. A slot scope (`mir.Rvalue.Slots`) is
laid out by the runtime's `%olang.slotscope` and made in `emit.olang`'s `slotScope` (one over a slot scope builds into its
tail); an allocation in a scope a local holds goes through `__olang_held_alloc` (`arrayStorage`, `textStorage`), whose
slot path `__olang_slot_alloc` makes what `__olang_gen_buf` makes, to the byte: a change to the slot header, the class
table or the records changes all three.

A function's hidden scope arguments (`types.ScopeVarsOf`) are read off its type alone; a role that adds one (`RoleTail`,
S21's tail scope, given in `scope.olang`'s `giveTails` before any body is judged) changes every call's: the scope pass
(`call`, `retOne`), lowering (`passed`), `emit.olang`'s header and its function-value `thunk` (a scope made for the
call), `eval.olang`'s `enter` (the same, `frame.Tail`) and its `tail`.

## What a requirement is (D17)

A function's requirements are read off its body by one function, `compiler/ast.olang` `Requirements` (which leading
statements count: asserts and checks raising `ArgumentError`) and `ReqText` (how one is said). Its readers change with it:
`check.olang` (`ctSourceOf`, `hasContract`: the bodies the evaluator decides at a call, D17e), `explain.olang`
(`# requires:`, which doc and the language server's hover print), `api.olang` (`pushRequires`, `change.requires`, B21),
`tools/requires_migrate.olang` (the check it writes must be one `Requirements` reads), SPEC D17/D17e/B11b/B21, and the
cases `checks/cases/d17*.olang`.

## A command-line mode or option

| place | why |
|---|---|
| `compiler/olang.olang`: `ModeWords`, `ModeUsage`, `ModeWhat`, `OptWords`, `OptValues`, `OptModes`, `OptWhat` | the one table; `olang help` and the unknown/not-for-this-mode diagnostics read it |
| `SPEC.md` B1 grammar (`mode-word`, `option`) and its table (option, modes, rule) **[checked]** | the normative list; `olang FILE` is named "scripting mode" there, in `modeName` and in `compiler/tools/consistency.olang` `specMode` |
| every `olang MODE -option` written in a README, SPEC.md or `editors/` **[checked]** | an unknown option or one the mode does not take is reported |
| `compiler/doc.olang` (`Deprecation`, `DeprecatedNames`) / `api.olang` / `session.olang` (`DeprecatedUses`, `AddDep`) / `lsp.olang` | the `Deprecated:` doc-comment convention (L4b): doc's mark, hover, completion tag, use hints, api's `deprecated` row; SPEC L4b/B14/B15/B21, `checks` scenario `apicaps` |
| `compiler/mcp.olang` / `lsp.olang` / `session.olang` | when the mode runs the analysis (`-target`, `-define`, `-update` pass through) |
| `compiler/build.olang`, `target.olang` | the option's effect; `-bench`/`-runs` (B19b): `Config.Timed`/`Runs`, `Interpret`, `RunProgram`, `TestFile` (`runTests`), `TestFiles` and `compiler/measure.olang` (the line), `OptModes`/`OptWords`/`OptWhat` in `olang.olang` (help), SPEC B19b and the option table; the object-name hash if it changes code (`.quick`, `.debug`, `.checked`, B4); `-quick` and `-checked` apply to build, compile, scripting mode, interpret, the prompt, serve jupyter, a notebook run (`compiler/cells.olang` `Config`, `jupyter.olang` `Install`) |
| `tools/cli_words.olang` | rewrites old spellings; add to it only if an option is renamed |
| `compiler/goldens/drv.txt` (`make drvgold`), `compiler/tools/drvdiff.olang` | the driver's command-line behaviour |
| `compiler/prompt.olang` (`Session`, `pieces`, `HelpText`), `checks/fixtures/prompt/session.want`, `interp.want` | the prompt (B22): what a cell may hold, its commands, and the session the checks scenario `prompt` replays - a change to the build's diagnostics or `$` renderings changes `session.want` (and `interp.want`, its interpreted cells) |
| `compiler/cells.olang` (`WorkerSource`, `HelperIr`, `rewrite`), prompt.olang (`SayDecl`, `SayShown`, `CellEntry`, `globalSym`), olang.olang (`buildCell`, `Passes.Text`), `emit.olang` (`libInit`'s `__olang_lib_init`, `globalSym`), `std/runtime/runtime.ll` (`__olang_jmp_target`, `__olang_unwind_mark`, `__olang_worker_free`, `__olang_check_stream`) | compiled cells (B22-B24, DESIGN.md 1.12): the cell's object rewritten by the text of the library start and of a global's symbol, the worker calling the runtime's recovery point and resetting its task cache after a fork - a change to any of them changes the others; the checks scenarios `prompt`, `jupyter`, `notebook` |
| `compiler/lineedit.olang`, `compiler/paint.olang`, the checks scenario `promptkeys` | the prompt's editing on a terminal (B22): a key, a setting or the history's file changed changes SPEC B22's list, `HelpText` (and `session.want`, which prints it), README "Try it"; paint colours by `token.Tok`, so a token kind added (a keyword) is coloured by its spelling with nothing to change |
| `docs/agent-card.md`, `compiler/agentcard.olang`, `compiler/mcp.olang` (`resources/read`), `compiler/olang.olang` (`help agent`) | the card agents read (B26): embedded at build, so a change to the card is a change to the compiler's binary; its table of habits names the diagnostics (S13a/S12, E31, E11b, M3, D3, S9, P1) that say the same; the checks scenario `agentdiag` and `checks/cases/agent_*` |
| `compiler/diag.olang` (`Fix`, `Item.Fix`), `session.olang` (`DiagnosticsJson`, `CheckMode`), `mcp.olang` (`checkResult`), `lsp.olang` (skips fix items), `parse.olang` (`reportFix`), `check.olang` (`Diags.Fix` calls) | a fix a diagnostic carries for a tool (B26): `olang check` and serve mcp's check give it; Render and the LSP's related information never show it; SPEC B26 lists which diagnostics carry one |
| `compiler/jupyter.olang`, `checks/fixtures/jupyter/` (`client.olang`, `session.want`), `tests/display.olang` | the notebook kernel (B23) drives the prompt's `Session.Cell`: a change to what a cell shows or says, or to the prelude's `Display`, changes `session.want`; `README.md` "Notebooks" quotes `serve jupyter -install`; the kernel spec it writes runs `serve jupyter` |
| `compiler/notebook.olang`, `checks/fixtures/notebook/` (`in.ipynb`, `want.ipynb`, `want_continue.ipynb`) | `run FILE.ipynb` and scripting mode's `FILE.ipynb` (B24, `CommandLine.Notebook` in olang.olang) reuse jupyter.olang's `Capture`, `Data`, `Q` and prompt.olang's `Session.Cell`: a change to what a cell shows or says changes the two `want` notebooks as well as `session.want`; `README.md` "Notebooks" quotes `run FILE.ipynb` |
| `compiler/olang.olang` `Passes.Interpret`, `build.olang` `Interpret`, `InterpretTests` | scripting mode (B3g) builds as `build` does into `build.CacheDir("run")` (`-checked`: `Config.Checked`, the Lowerer's checks, the emitter's trace, the record key and the `.checked` name); `run` (B3e) is `build` plus running; `OLANG_EVALUATE` (read in `CommandLine.Parse`) runs the evaluator; the checks scenarios `interp` (the evaluator) and `interpbuilt` |
| `editors/nvim/` (`compiler/olang.vim` makeprg, `lua/olang/init.lua`), `editors/README.md` | commands the plugin runs |
| `docs/profiling.md`, `docs/install.md`, `makefile` | commands they quote |
| the test runner's two builds (P7a): `build.olang` (`TestFile`, `testBinary`, `raceBinary`, `runParts`, `racesSpawners`, `TestFiles`), `olang.olang` (`partOf`, `testBodies`, `emitter`), `emit.olang` (`harness`, `InPart`, the race hook), `target.olang` (`HasRaceRuntime`), `cond.olang` (`SetBool`) | which tests start a task (`effects.Facts.Spawns`), how the harness counts a part (`OLANG_TEST_COUNTS`) and fails a test a race was reported in; SPEC P7a, B3a; `docs/settled.md` "Concurrency"; the checks scenario `racetests` (`checks/fixtures/racetests/`); `makefile` `race`; tests of a file that read what an earlier test left in a global must start a task as it does (`tests/shared.olang`'s pair) |

## An environment variable the compiler reads

`OLANG_JOBS`, `OLANG_TIMES`, `OLANG_CLANG`, `OLANG_OBJECTS` and the like:

| place | why |
|---|---|
| where it is read (`compiler/build.olang` `width`/`Phase`, `target.olang`, `olang.olang`) | its effect |
| `SPEC.md` (B3j, B3m, B12d) | the normative text |
| `compiler/olang.olang` `help` ("environment:"), `compiler/goldens/drv.txt` (`make drvgold`) | `olang help` lists the build's variables |
| `README.md`, `docs/install.md`, `makefile` (the bootstrap sets `OLANG_TIMES`) | where users are told of it |
| `OLANG_AUTORACE`: `compiler/build.olang` (`racesSpawners`), `olang.olang` `help` ("environment:"), SPEC P7a, `checks/checks.olang` (`racetests`) | `olang test`'s race build of the tests that start a task, turned off by 0 |
| `OLANG_CLANG` and the clangs looked for on PATH: `compiler/target.olang` (`FindClang`, `Clangs`), `makefile` (`SEED_CLANG`), `checks/checks.olang` (`findClang`, each C compile as `"$CLANG"`, the `sidebyside` wrapper set as `OLANG_CLANG`) | the checks compile C with the clang the compiler uses; a hardcoded `clang` fails where only `clang-NN` is installed |
| `OLANG_EMULATOR` (B12a, B12f): `compiler/target.olang` (`Runner`, `wine`), `makefile` (`windows-test`, `windows-example`'s Wine), `docs/windows.md`, `docs/android.md` | what runs another machine's programs here: qemu-user, or Wine for Windows |
| `ANDROID_NDK_HOME`, `ANDROID_NDK_ROOT` (B12e): `compiler/target.olang` (`NdkClang`), `olang.olang` `help` ("environment:"), `makefile` (`android-test`, `android-apk`), `docs/android.md` | the NDK an Android build uses |
| `OLANG_SPINNER`: `compiler/spin.olang` (`Enabled`), `makefile` (`bootstrap`'s loop around clang), `checks/checks.olang` (the prompt's pty scenario sets it to 0; the `spinner` scenario drives it) | the busy indicator (B25) |

The busy indicator's frames are `Frames` in `compiler/spin.olang`; `makefile`'s `bootstrap` loop repeats them (a shell cannot import them).

## A std module or API

| place | why |
|---|---|
| `std/NAME.olang` (+ its `test` blocks; examples `test Target "..."` show in docs) | the module; `make test` runs `std/*.olang` automatically |
| `std/README.md` table **[checked]** | one row per module file |
| `SPEC.md` | only if the language rule changes (a std API is not specified there, except B14-B16 outputs) |
| `compiler/doc.olang` | `olang doc -html` writes all of std; nothing to add per module |
| `tools/stutter_rename.olang` | the naming rule (no module name repeated in a type: `io.Error`, never `io.IoError`) |
| `tools/io_rename.olang` | a std/io function renamed: no `io` function shares a name with a prelude one (D3a), `Put`, `PutLn`, `PutErr`, `PutErrLn` |
| `tools/putln_rename.olang`, `tools/file_migrate.olang` | std/io's output verbs end in `Ln` (`PutLn`, `PutErrLn`, `Writer.PutLn`); an open file is `os.File` (M19h) and io's Reader, Writer and Lines take an `io.Descriptor` (an `os.File`, a bare `I32` through the prelude's `I32.Fd`) - a change to either is a migration in `olang fix`'s table (`compiler/fix.olang`) |
| `std/runtime/*.ll` and `compiler/runtime.olang` | a new runtime function or C-library fact; `emit.olang` declares runtime functions from the runtime's text |
| `compiler/eval.olang` `runtimeFn` (and `callExtern`'s compile-time list) | a runtime function std calls (`__olang_*`): what the evaluator answers for it, under `-evaluate` and while compiling (B19b's `__olang_bench_*`) |
| `compiler/*.olang` that import it | `grep -l 'std/NAME'` - the compiler uses `std/os`, `std/io`, `std/json`, `std/filepath` and others |
| `docs/` / `tests/` | only where a note or corpus case teaches it |
| `std/frame.olang` | builds on `csv.Decode`/`Encode`, `json.Decode`/`Encode`, `stats.Percentiles`/`Mean`/`StdDev` and the prelude's `ColumnVec`, `Argsort` and `Display`: a change to one of those changes it |
| `tools/list_vec.olang` etc. | when a std type moves or is renamed: a migration (below) |

## A prelude name (a type, method or supplied function of a built-in type)

`std/prelude/*.olang` (reserved everywhere by D3a, so grep the whole repository for a clash first: `compiler/`
once had to rename `Place`); `std/prelude/tests/`; the compiler's hard-coded prelude names - `grep -n '"NAME"'
compiler/check.olang generic.olang explain.olang bindgen.olang` and `c.P.PreludeFn("std/prelude/...", "fn")` (the
compiler calls prelude functions by name: `caseIndex`, `attrGot`, `Generator`, `Place`; generic.olang's `viewNext` and
`viewGenTy` know `ViewGenerator` and `HoldingGenerator`'s `Next`, explain.olang writes their results as `Iterator<...>`); `eval.olang` for an
intrinsic; `std/README.md` if a file is added; `SPEC.md` (M19d) when the method set is a rule. An exported function of the prelude (`Print`,
`Println`, `Scanln`, `Scan`, M19d) is reached bare by M6 alone: `compiler/names.olang` reserves every exported prelude name (D3a) and the
language server's completion (`session.olang` `moduleNames`) lists it with the other exports.

A diagnostic is a headline row, then a `note:` row (its reason) and a `help:` row (what to write instead), both with no
source of their own and the help after every note (B11: `diagmsg.Msg`'s `Note` and `Help`, `diag.olang` `pushOwn`/`Render`/
`Items`); `compiler/lsp.olang` (relatedInformation, help as `help: ...`), `compiler/mcp.olang` (`notes`, `"kind":"help"`),
`editors/nvim/compiler/olang.vim` (`help:` rows) and `compiler/tools/diaggold.olang` (reads them back) change with the rows.

A diagnostic said as a warning in scripting mode (B3g: D3b, M5a, S8a) is named in `compiler/diag.olang` `Scripting`
(`Untidy` for the two the LSP also shows as warnings); the row
`warning[RULE]` is B11's, and `editors/nvim/compiler/olang.vim`'s errorformat reads it.

## A built-in type or supplied method

`compiler/types.olang` (`PrimInfo`, layout), `generic.olang`, `check.olang` (supplied methods: `Narrow`, `Len`, `Bits`,
`Value`, `Copy` - E31d, whose declared form `lower.olang`'s Copy helper calls and `types.MarkCopy` registers -, E36/E37), `eval.olang` (must compute it exactly at every width), `emit.olang`; the C boundary
(`compiler/cabi.olang`, `bindgen.olang`, SPEC X2); reflection (`TypeKind`, descriptors in `std/prelude/reflect.olang`);
`std/json`, `std/prop` (generate and encode by reflection); `$` rendering; `editors/nvim/syntax/olang.vim` type names
(widths are a pattern; named types are listed); `tests/intsweep.olang` for numeric types; `fuzz/` generators.

## An error type or word

Words are CamelCase and declared where raised (R3b); a word is also data: `SPEC.md` for the prelude's (R20, R22);
`std/prelude/*.olang` or the module declaring it; every `catch`/`? Type.Word` that names it (grep); `compiler/lower.olang`
`ErrQualifier` for how it prints; goldens `run.txt` (stored program output, `make rungold`) and `diag.txt` if a message
shows it; `tools/errorcase_rename.olang` is the migration for a renaming (reads declarations, rewrites uses).

## A runtime function

`std/runtime/runtime.ll` (and `san.ll`, `prof.ll`, `dyncall.ll`; `; @if`/`@@FACT@@` lines are decided by
`compiler/runtime.olang`); the call sites in `compiler/emit.olang` (it declares what it calls: `fe.E.declare(...)`);
`eval.olang` if the evaluator must do the same without it; `checks/checks.olang` scenarios that read the IR
(`irHas`, `gsym`) and the C-driven region test; `seed/` (the runtime is in the seed: regenerate when the runtime or
emit changes what a bootstrap needs, `make seed`); `docs/optsurvey.md` / `bench/` if it is a measured path.

## A target (an operating system or an architecture, B12-B12g)

| place | why |
|---|---|
| `compiler/target.olang` (`ResolveOn`, `windowsTriple`/`androidLevel`/`macosTriple`, `Runner`, `MacosSdk`, `MacosRenames`), `msgs.olang` (`TargetUnknown`, `TargetUnsupported`, `TargetNoEmulator`) and `compiler/goldens/diag.txt`, `drv.txt` | what `-target` accepts and says it builds for |
| `compiler/build.olang` (`SystemLibs`, `Link`'s flags, `CFlags`, `exe`), `olang.olang` (the Config: `Static`, `WinInclude`; `emitter`'s `Os`) | how it is compiled and linked |
| `compiler/runtime.olang` (`Ir`: `Bionic`, `Windows`, `Macos`, the facts rows) and `std/runtime/windows.ll`, `std/runtime/windows/pthread.h`, `std/runtime/macos.ll` | the runtime for its C library; a runtime.ll function calling something new of the C library needs its Windows form there |
| `compiler/emit.olang` (`abiArch`, `jmpBuf`, `setjmpCall`, `stderrLoad`, the location strings' comdat) and `compiler/cabi.olang` | the C ABI and what generated code asks of C |
| `compiler/bindgen.olang` (`llp64`, `plainCall`, `darwin`) | C's types as the target's headers give them |
| std's `if TargetOs == ...` branches (prelude `print`/`input`, `io`, `os`, `time`, `chan`) | the C library's calls where it differs |
| `makefile` (`cross`, `android-test`, `windows-test`, `windows-compiler`, `macos-build` and their SKIP lists; `.github/workflows/macos.yml` and `cross.yml`, whose SDKs get the framework stubs in `.github/macos/frameworks/` - a framework std links names its functions there), `tests/shared.olang` (the target constants test) | where it is tested |
| SPEC B10a, B12, the target's own rule (B12e, B12f, B12g), `docs/settled.md`, `docs/android.md`/`docs/windows.md`/`docs/macos.md`, `README.md`, `compiler/README.md`, `docs/README.md`, `examples/` | where it is described |

## A file format

| format | writer / reader | also |
|---|---|---|
| `compiler/goldens/*` | captured only by its own target: `tokgold astgold layoutgold modgold drvgold rungold diaggold`; read by `tokdiff astdiff layoutdiff modgraph drvdiff` and `checks/` | a stale file is reported until captured again; capture after any change to scanner, parser, layout, imports, driver, a diagnostic or a run output |
| `seed/*.ll.xz` | `make seed` (`compiler/tools/seed.olang`); read by `make bootstrap` | regenerate only when `compiler/` needs something the seed's compiler cannot build (QAQ); `seed/README.md` |
| `olang.lock` | `compiler/fetch.olang` (M23b) | SPEC M23; `-update` |
| `build/rec`, object names | `build.olang` (B3i hashes everything compiled against) | a new input to a module's key must be added to the hash |
| `build/spill/PID-XXXXXX/N.ll`, an object's IR spilled as it is assembled | written by `emit.olang` (`Emitter.spilled`, where `Config.Spill`: build and test), linked into a module record (`olang.olang` `keepPart`), read by `build.olang` (`Unit.Text`), removed by `Config.Objects` (`Program.Unspill`) or an error in `Analyze` | a unit's IR is read through `Unit.Text`/`Unit.Len`, never `Unit.Ir` ("" for a spilled one); a new driver building objects sets `Config.Spill` only where `Config.Objects` reads them |
| a whole-program fact code reads (B3i) | decided and read through `compiler/facts.olang`'s table only (`Decide` before any read, `Read` naming the reading module's file, from the checker or lowering) | its edit kind added to the checks scenario `incremental` and to `fuzz/editgen.olang`; `reuseall` (every run case under `OLANG_CHECKREUSE`) finds a read around the table |
| a front record, `build/rec/NAME.KEY.f...` (B3i, W3a) | `compiler/records.olang` (`KeepFront`, `FrontRecords`), read and written by builds (`olang.olang`) and the language server's analysis (`session.olang`), its summaries `compiler/views.olang` (`SummaryText`, `readSummary`, `BodyKeys`) | a new summary of checking kept per body: its text written and read in one place, `OLANG_CHECKINCR` (the `incremental` and `reuseall` scenarios, the edit fuzzer) comparing it with one found afresh; a new input to checking a module's own bodies added to its key |
| a scope record, `build/rec/NAME.KEY.s...` (B3i, W3b) | `compiler/records.olang` (`ScopeRecords`, `KeepScope`), its judgings `compiler/scope.olang` ("judgings kept in records": `RunRecord`, `ReadRuns`, `takeDisk`, the body names, `hiddenText`), plans `compiler/typed.olang` (`Plan.Text`, `Plan.Read`, `Nodes`) | a new input of a component's judging (something a judging reads of another body, the program, or a state a body's earlier judging leaves) logged (`Scoper.sum`, `readLog`) or written into the run, its state (`hiddenText`) or the whole-program words (`globalText`); a new part of a plan or summary written and read in one place; `OLANG_CHECKINCR` (the `incremental`, `reuseall` and `records` scenarios, the edit fuzzer) holding the pass with records to the pass without |
| `testdata/fuzz/SLUG/` | `std/fuzz`, `std/prop` | saved failures, replayed by plain runs |
| the C functions LLVM knows by name, `compiler/clib.olang` | read by `compiler/emit.olang` (`cHeader`, `cCall`) | a new LLVM may know more: its list is `llvm/Analysis/TargetLibraryInfo.def`; checks/cases/x3address*.olang |
| the cimport cache | `compiler/bindgen.olang` | key: import, clang, compiler, flags, and each file read by its hash (`compiler/load.olang`); a translation's text is read back by `compiler/load.olang` (`CTypeDecls`, `withoutCTypes`, `receiverWord`: X17's shared types): a new kind of declaration on a C type (X18a's accessors) is left out with the type |
| a cache's cap (B3i's caps) | `compiler/build.olang` (`Holdings`, `Trim`, `Touch`, `Fresh`; `RunCacheCap`, `AnalysisCacheCap`, `ThinCacheCap`), `records.olang` (`TrimRecords`: `RecKeys`, `RecCap`), `load.olang` (`CImportCacheCap`), `fix.olang` (`FixCacheCap`), `cells.olang` (`CellsCacheCap`) | SPEC B3i's paragraph on caps lists every cache with its cap; a new cache olang keeps for itself gets a cap there and in its own rule; a file a cache reuses is marked used (`Touch`) where it is taken |
| `OBJ.listing.yaml`, `build/listing/NAME/` | `compiler/build.olang` (clang's `-fsave-optimization-record`, the LTO plugin's `emit-asm`/`emit-llvm`/`opt-remarks-filename`) for explain -asm/-ir (B11d); read by `compiler/listing.olang` (remark YAML, `.loc`, `!dbg`) | LLVM's formats, not ours: a new LLVM is checked with the checks scenario `listing` (18, 19, 20 pass) |

## A migration (`olang fix`)

| place | why |
|---|---|
| `tools/NAME.olang` (+ tests; it may import `srcmask`/`diagedit`) | the rewrite; idempotent on code of today, or listed as not run |
| `compiler/fix.olang`: `ToolNames`, `ToolKinds` and `ToolTriggers` (same length; a trigger a superset of the tool's forms, `""` for always), in the order the changes were made **[checked]** | what `olang fix` runs; text tools first, driven ones after |
| `tools/README.md`: a table row, the order paragraph, the not-run list **[checked]** | |
| `SPEC.md` B17 | if the set of tools is described |
| `makefile` `OLANG_TESTS` | picks up `tools/*.olang` by wildcard already |
| the repository itself | run the tool over `std/ compiler/ tests/ checks/ fuzz/ bench/ docs/` and commit the migrated code with it |

## Everything that lists something

Each of these names the files of its folder and is checked **[checked]**: `std/README.md`, `docs/README.md`,
`compiler/README.md` (the modules and `compiler/tools/`), `tools/README.md`. `tests/README.md` and `bench/README.md`
group their programs and are by hand. Every top-level folder has a `README.md` (and `editors/nvim`) **[checked]**. The files the repository's root holds are listed in compiler/tools/consistency.olang and checked **[checked]**: a new root file goes into that list in the same commit.
`SPEC.md`'s MCP tool list (B16), `editors/README.md` and `compiler/mcp.olang`'s tool list agree **[checked]**; the LSP's
capabilities are described in SPEC B15 and `editors/README.md` by hand.

## What source text may hold (L1: UTF-8 in comments and literals)

`SPEC.md` L1, L13, L14, B11; `compiler/scan.olang` (`utf8`, `utf8Width`, `wideChar`, the L1/L13 diagnostics and their
twins in `msgs.olang`); `compiler/diag.olang` `putExcerpt` (the caret counts characters, the headline column bytes);
`compiler/fmt.olang` `width` (trailing comments aligned by characters); `compiler/session.olang` `Positions` (the
language server's UTF-16 units or UTF-8 bytes); `tests/utf8text.olang`, `checks/cases/l1*`, `l13utf8char`. The editors'
syntax files take any byte inside a comment or a literal and need no change.

## The editors

`editors/nvim/syntax/olang.vim` (keywords and types), `ftplugin/olang.lua` (indent 4, comments `#`), `indent/olang.lua` with `lua/olang/indent.lua` (the indent rule),
`lua/olang/init.lua` (format and LSP commands), `compiler/olang.vim` (makeprg `olang compile %` and errorformat: the diagnostic row
format `path:line:col: error[RULE]: message` of B11), `ftdetect/olang.lua`, `editors/README.md`, `editors/nvim/README.md`.
A change to the diagnostic row format, a mode name used there, or a keyword touches all of them. `make release` packs
`editors/` as is (`makefile` `release`). `make install` (`install-editors`) copies `editors/nvim` whole as a Neovim
package and its `syntax/olang.vim` and `compiler/olang.vim` for Vim, with a filetype rule of its own that follows
`ftdetect/olang.lua`'s: a new Vimscript file, or a change to what ftdetect recognises, changes it.

`editors/debug/olang_lldb.py` and `olang_gdb.py` read the layouts `-debug` describes (compiler/emit.olang, "debug
information": a run-time array's `{len, data}`, an enum's `{case, payload}` union, `Vec`'s `data`/`n`, `Map`'s
`ents`/`next`/`buckets`/`n`, MapEntry's `Key`/`Value`, the `olang.table.` symbol of an `any`): a change to one of them,
or to those prelude types' fields, changes the formatters and the `dwarf` check (checks/fixtures/dwarf).
`editors/nvim/lua/olang/debug.lua` finds `olang_lldb.py` beside the plugin or beside the `olang` on PATH (`make install`
copies `editors/debug` there) and builds into the name `olang build -debug` gives (`build/NAME.debug`) and `olang test
-debug`'s binary (`build/NAME_test.debug`).

olang's palette is one: `compiler/paint.olang`'s shades (the prompt, 24-bit and 256-colour) and
`editors/nvim/syntax/olang.vim`'s `s:palette` hold the same colours for the same kinds of token and the diagnostics' error and warning words (the plugin's olangDiag groups); a colour changed in one
changes in the other.
