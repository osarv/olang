# Spec notes: olang `prove`, interface 3 (blind spec thread, 2026-12-20)

## Decisions (mine, within the requirements; the asks in interface.votum list the ones that need an answer)
1. One pure module decides over codes (as interface 2). Diagnostics that live on keep interface 2's numbers; the
   retired codes 2, 8-13, 22, 23, 63 (subject colons, head words, binders, `always`, same-file conditions) are never
   reused. New: 64 C1f, 65 C1g, 66 S3, 67 C2i, 68 C3c, 69 C4q, 70 C4r, 71-76 C5a-C5g, 77 C6g, 78 C10m, 79 C1h.
2. Recognition by one token: an item starting with a word, `NAME WORD` or a kind marker and a name is a word claim,
   anything else a condition (2.47). Outside prove the same shapes are C1g ("write prove:").
3. A bare condition is olang's S3 with the hint `prove:` (`expect` in a test). A pure Bool call statement is a bare
   condition too; any other call statement runs.
4. Word table: `returns` (7) and the lifetime words `noborrow borrows keeps` (8-10) join the table as compiler
   words; lifetime words are refused in prove items (C3c, A9) but keep T21c's signature grammar.
5. Events: a non-pure call, or a pure call that does not return Bool, standing as the whole condition or a direct
   operand of the top `and` chain (A2). Anything else non-pure in a condition is C5a; two events C5b.
6. entry/exit/result at the top level only beside an event (C6g in laws, C6c/C7e in invariants, constants, tests);
   params only in body claims (A3, A4). An event claim with only entry terms is an entry condition, else a guarantee.
7. Type instances (`Cues.Count`) at the top level only (C5f); a namespace member (`I64.Max`) stays ordinary.
8. Counting: a condition item, and a word item, signature or import tail with a prover-only word, count one each.
9. Prover interface: `olang-claims 1` file, one tab-separated line per claim (id, file:line, kind, scope, text);
   `olang-verdicts 1` back, PROVED/DISPROVED/UNKNOWN only; anything else leaves the claim NOT CHECKED.
10. `olang fix` moves only pins whose word the compiler checks (never `Terminates` to `terminates`, A8).
11. Kept from interface 2: places, lists and their item forms, phrases (C3a), reserved-word clashes and hints
    (`prove` added: reserved, refused as a field since it begins a statement, allowed as a method), signature wrap
    rule (now section 8 item 3), constants C11a/b, assumptions C12a.

## How the cases are checked
- Valid `v01`-`v06`: each twin in `cases/twins/` builds today on olang master 445282d and prints its EXPECT line
  (checked 2026-12-20; `olang test` of v05's twin passes 1 test when run from a local copy, the network mount made
  the test build fail). Once item A is built, case and twin must build to the same bytes (`cmp`), except v06 under
  `-check-claims` (status 2, names v06_check_claims.olang:15 and "x < 5").
- Invalid `e01`-`e67`: the build fails with exactly the marked rule at every marked line, and nothing else. With
  the marked lines, the `# fine` lines and other prove lines blanked, 51 of 67 build today; the other 16 mark a
  declaration, a signature or the import itself, so blanking removes code the rest needs.
- Format: `cases/fmt/in1.olang` formats to `out1.olang` byte for byte, and `out1` is a fixed point.
- Not run: `proof claims` against an implementation. No scratch implementation was written this time; the code
  thread's run is the first one. Vows and plants were generated from one reference reading of the interface, and
  every plant was checked to differ from it.
- Not covered by a case: C4b (two meanings), C11b (an undecided constant), C2a in an expression.

## Gaps in Votum met here (for the roadmap)
- G1 No vows about a compiler's input language (which source gives which error at which line); only the decision
  over gathered facts is vowed; the cases carry the rest. Still the main gap for a language feature.
- G2 No vow for "never executed" (same bytes with and without the prove lines): held by the twin runs.
- G4 No named constants: diagnostic codes are bare numbers in 3,600 vows.
- G8 Exhaustive tables are long: StatementClass, ItemKind, PlaceItem, CheckUse, WordFits are cell-by-cell
  (about 1,700 lines); a `for every a in 1..7, b in 1..13: result equals TABLE` row would state each in a few lines.
- G12 (new) An interface file has no section for open questions: the asks are comments after `requests`.
- G13 (new) No vow can say "a rule earlier in the list wins" (first-match order); each overlap is a cell.
