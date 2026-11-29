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
Nested owners (`v.store.NewId` pushing to Store.ids), investigated 2026-11-29 after PR 8: not a summary tweak. An
owner value's region is its FIRST anchor's region (emit anchorRegion), and each sole inner owner (Store.ids) needs a
region of its own (its let-go drops the region its anchor names). So with the holder sole too, a Store with two inner
owners has two kid regions, and a release or kind-4 Settle (which moves out only the first anchor's kid, then drops r)
loses the other - a use after free; building the inner one in the holder's region instead makes the inner let-go drop
the holder's. The base rule keeps the holder for exactly this (a store into an owner its value holds, RInPlace).
Needed: a release of a value with several sole inner owners - every anchor's region, not the first (lower.releases,
emit anchorRegion, runtime settle over all anchors) - section-8 design, Opus, measured on owncalls with Store{ids,
names}. Until then innerOwner keeps the summary bad.
Tried 2026-11-29 (not merged): the cheap sound variant - accept the holder only where every inner owner keeps anyway, so
its storage is in the holder's one region (ownHolders after decide's other reasons). Owncalls' Store.ids/names are sole,
so the holder still keeps; the Pi core is unchanged (330): it has NO holder-of-a-changed-owner rows. Its remaining
writable-call rows (43) are `a.Resize` on a whole App local in render/ui test functions, and globals given a local
built before the call (`Calls.Push(h)`, h a HostCall local: orVars cannot build an argument made earlier - a feeder
for "pushed at its last mention" would). So the multi-anchor release is not the next lever for the Pi core.
Done 2026-11-29 (HISTORY "References lent to C's memory functions and to a builder's own instance are not kept"):
C library functions keeping no pointer (typed.NoKeepExtern) escape no argument; a callee's parameter stored into an
instance its own constructor call makes (json.Parse's reader) is a contained store (free.parStoredOut). Pi core 330 ->
324 kept. Tracing tool: OLANG_FREEDUMP prints `esc`/`escc`/`esc-store FN par J at LOC` for every parameter escape;
follow the chain from the kept call (the note's location) down to a leaf whose callee has no esc line.
Still open from that trace:
- 31 App fields kept at phone/app/ui.olang:6561 (`a.Resize` in App.phone): the only leaf left is Chat.Keys
  (phone/app/chat.olang:1257), a RECURSIVE generator: `captured` escapes every capture of a lambda; genFrameKeeps
  (which proves a generator frame keeps its capture) fails on the self-lend `for k in s.Keys()`. Fix: in fnValOf, a
  generator lambda's capture is no escape where its frame keeps it only (the result value carries the origins), with
  the recursion assumed (a fixed point: assume the generator's own function NoneKept-in-result, check, else revert).
  Biggest single lever left (~31 places). HAZARD: the capture escape is today also what keeps `for k in c.Keys() {
  ...let go of c's parts... }` safe - the generator views c across yields while the loop body may let go of what it
  views. Without the escape, that let-go must be judged against the live generator (holderIn / "what the loop walks
  is used here" for a generator's hidden local), else a use after free. Also genFrameKeeps' keepsNone refuses any
  local linked to the capture (`s :~ c.Subs.Ref(si)`), so it needs links followed too. Section-8 design, Opus.
- "stored here, in 'G'" (10, core/main.olang:1871 `G = group.Group.Open(...)`): Group holds a reference beside its
  parts (refsBeyondParts), so storeAs' ownParts is empty and the value's own part places count as references stored.
  Needs origins split into held parts and referenced storage - section-8 design.
- json.Parse from a field (core/main.olang:3395, chat.olang Shown): in a final walk the text's field place keeps
  ("stored here") because the reader instance holding `src` is not known to die with the body's frame.
Next biggest on the Pi core (2026-11-29, 330 kept, before the above): "a reference into it is kept here" 65, "not all new" 64,
"a reference into it is stored here" 54+15, "existing storage" 52, "read in this statement" 46. Before that: "new value not all new" / "existing storage" (program side, below), "a reference into it kept" (62).
Oracles: checks' freeing/earlyfree scenarios (`CHECKS_SCENARIO=freeing OLANG=... build/olang test checks/checks.olang`),
`-free late` and `-sanitize` agreeing, `make quick` (regenerate tok/ast goldens: `make tokgold astgold`), a fixture
per shape with a peak under `ulimit -v`. Section-8 work: Opus, careful about soundness.

Program side (oagent, cheap, Sonnet): "existing storage" and "not all new" rows need an explicit Copy() / a
constructor - the language writes copies where they cost (PRINCIPLES), so these are the program's to fix; the
messages say what to write.
