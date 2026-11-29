# Hand-off: the no-leak guarantee (B18c) for every program (2026-11-29)

Goal (the user, 2026-11-29): olang must never keep memory it let go of; a compile error wherever the compiler cannot
place a free, ON FOR EVERY PROGRAM, and no reference counting ("I'd rather have a compiler error than silent reference
counting"). Intentional growth (Push/Put) is never flagged. Turning it on is one line in `keepsAsserted`
(compiler/olang.olang: treat main as asserted) - only once the compiler itself and the OAgent Pi core build under it.

Done: PR 5 (C threads no longer switch off freeing; `assert not main.Keeps`, B18c), PR 6 (a call's value copied into a
constructor's region is a kid of that region - `free.adopt`; a for-in's hidden collection per instance - `instPromoted`).

Measure: `cd oagent && olang build -memory core/main.olang` (513 places, 174 free, 339 keep);
`OLANG_FREEDUMP=1 olang build ...` prints each place's reason; count with
`grep '^place .* sole false lets [1-9]' | sed -E "s/.*why [0-9]+ //; s/'[^']*'/Q/g; s/: Q.*//" | sort | uniq -c | sort -rn`.
Reasons on the Pi core (places with let-goes): changed in place by a writable reference handed to a call 77; new value
not all new 64; a reference into it kept 62; a reference stored elsewhere 54+15; new value is existing storage 52; read
in this statement when X lets go 45; made with no store, by a call 21; changed by a store into it 13.

Next (compiler side, the biggest): "changed in place by a writable reference handed to a call" (free.olang, the args
walk calls `inOwner(..., "a writable reference to it handed to a call")`). Of the 66 distinct calls, 18 have a callee
that builds nothing into that parameter's scope variable (`Plans[b2].MayBuild[paramVar(b2, j)]` false: Clear,
Truncate, Stamp...), 48 build (Push, PushChar, NewId...). Design to build:
1. A per-body, per-parameter summary of stores through a writable reference parameter: none / fresh only (built in the
   parameter's scope variable) / other (existing storage), propagated through calls passing it on (fixpoint,
   pessimistic on cycles). Needed because the callee's stores through `s.items` are invisible to the caller's owner
   place, and an anchor given foreign storage would make the owner's release (anchorRegion, first anchor) drop a
   region that is not its own.
2. Where the summary is not "other" and the callee is known: no keep; record the call (like feedCalls/ors). Keep only
   where it does not fit: orVars < 0 with at = Passed(site, u), regOut[callee], a task's call, or the site already
   taking a region of another kind.
3. writePlans: a new RegionKind (4): the region the owner value lives in (anchorRegion with home), else a fresh region
   made in the parent; the callee's variable passed that region (SetPassed); after the call `Settle` drops a fresh one
   no anchor names. MayBuild-false callees need no region at all.
Oracles: checks' freeing/earlyfree scenarios (`CHECKS_SCENARIO=freeing OLANG=... build/olang test checks/checks.olang`),
`-free late` and `-sanitize` agreeing, `make quick` (regenerate tok/ast goldens: `make tokgold astgold`), a fixture
per shape with a peak under `ulimit -v`. Section-8 work: Opus, careful about soundness.

Program side (oagent, cheap, Sonnet): "existing storage" and "not all new" rows need an explicit Copy() / a
constructor - the language writes copies where they cost (PRINCIPLES), so these are the program's to fix; the
messages say what to write.
