# Spec notes: ownership check (report-only)

Blind spec thread, 2026-12-19. Sources: only-optimal-compiles.md (option B, section 8), second-owner-report.md (the
lent category, the ancestor-move rule, stage 2). `proof spec`: vows.votum 102 NOW 3 SOON 0 REFUSED, plants.votum 21 NOW,
on votum main 318106e.

## Decisions

- Every decision lives in a pure module, compiler/ownership; free.olang only gathers facts per store into a Store and
  prints rows. This is what lets Votum state R1-R5 at all (see G1).
- Words are plain texts (place, source, verdict) so vows can name them.
- "moved" needs the local to be its value's only owner (built into it or moved into it), at its last owning use. A
  local read out of another place (`t :~ l.tail`) is "live". The `l.head ~ nd; l.tail ~ nd` idiom (tail weak) is legal.
- Unknown sources and unknown words are "unclear" and reported (Oscar 2026-12-19: unclear stores are rejected).
- Ancestor test: reported when the moved value's type reaches the destination's holder type AND the roots are equal or
  either is unknown. DestRoot is taken at the store, after earlier moves, so `a.next ~ b; b.next ~ a` is caught.
- A weak place given a fresh or moved value is "weakonly" (R2); null or an existing value into a weak place is fine.
- Lent only with Contained (R4); otherwise "second". Contained covers stack containment and the owner-tree case
  (stage 2, category B), whichever the gathering side can prove.
- Report-only (R5): Errors returns 0, Enabled only for "1", rows never reach files or network, and the cases compare
  the build with and without OLANG_OWNERS=1 byte for byte.

## Gaps (Votum roadmap)

- G1 No vow words for ownership in a program: "every instance has exactly one owner", "no ownership cycle", "never held
  only through weak links", "the holder lives inside the source's scope". So the TRUTH of the facts free.olang
  gathers (that a "fresh" source is new, that Contained is really proved, the roots) is not checked by Votum; only the
  decision over them is. The planted programs in cases/ check that side by running it.
- G2 `module X` + `never: fails` is SOON (Ranges/Bounded/Memory, votumcheck cannot check yet). Dropped; every
  function vows `never fails` instead.
- G3 Flow from a `data X: result of M.F` source is SOON (3 lines: rows/errs never reach files or network).
- G4 "the build writes the same bytes with and without OLANG_OWNERS=1" cannot be a vow (no word comparing two runs or
  fixing an environment value). Held by G3's flow lines plus the case runs.
- G5 Forest's acyclicity for paths of any length needs a reachability word over a list of edges; vowed for one, two
  and three edges and for one owner each.
- Interface gaps: none (every interface function has vows). compiler/free.OwnerReport is vowed by name from the report
  (effects only); if the code names it otherwise, the code thread says so under requests.
