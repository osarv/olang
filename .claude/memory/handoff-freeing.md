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

Done (compiler side): "changed in place by a writable reference handed to a call" - free.ownCall/ownJudge, the
callee summary parSumOf, RegionKind 4 (mir OwnerRegion, `__olang_region_or_make`, lower.ownSettle); HISTORY "An owner
changed in place by a call stays sole". Pi core 339 -> 330 kept, writable-call rows 77 -> 43. What still keeps there: a whole owner handed by
reference whose callee changes a nested owner (`v.store.NewId` pushing to Store.ids, `a.Resize` on App: innerOwner
makes the summary bad - next step: per-field summaries, each nested owner judged against its own place); structs a
split array may hold (splitHeld: their parts go by part paths, kind 4 hung widenlocal), owner LOCALS changed by a call
(`lines.Push`, `w.PushChar`: placeOfPlace gives no owner place for a local - they keep through other rows), and sites
another region kind claims.
Next biggest: "new value not all new" / "existing storage" (program side, below), "a reference into it kept" (62).
Oracles: checks' freeing/earlyfree scenarios (`CHECKS_SCENARIO=freeing OLANG=... build/olang test checks/checks.olang`),
`-free late` and `-sanitize` agreeing, `make quick` (regenerate tok/ast goldens: `make tokgold astgold`), a fixture
per shape with a peak under `ulimit -v`. Section-8 work: Opus, careful about soundness.

Program side (oagent, cheap, Sonnet): "existing storage" and "not all new" rows need an explicit Copy() / a
constructor - the language writes copies where they cost (PRINCIPLES), so these are the program's to fix; the
messages say what to write.
