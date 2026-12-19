# Ownership check (olang, report-only stage): blind spec

Written by the spec thread "Write blind vows for olang ownership check" from
`/mnt/project-files/olang/only-optimal-compiles.md` and `second-owner-report.md` only; no function body of the pass was
read. The code thread implements `interface.votum` exactly and never edits the vows files; it asks for changes with a
`request:` line at the end of `interface.votum`.

Place in osarv/olang: copy this folder to `spec/ownership/` (`.votum/pair.conf` points at `../../compiler/ownership.olang`).

| File | What |
|---|---|
| `interface.votum` | the pure module `compiler/ownership`: Store, Row, Edge; Owning, Known, MayCycle, Classify, Reported, Report, Line, Enabled, Forest, Errors; the words for places, sources and verdicts |
| `vows.votum` | R1-R5 as vows (102 NOW, 3 SOON on votum main 318106e) |
| `plants.votum` | 21 wrong twins; every line must come back DISPROVED |
| `cases/` | 13 olang programs, each with its expected report in its first lines (`# EXPECT:`) and the reported lines marked |
| `spec-notes.md` | decisions and gaps |

## Run

From the olang root, with Votum built (`make build/proof OLANG_SRC=<olang>` in osarv/votum):

    proof spec spec/ownership/vows.votum           # parse: 0 REFUSED expected
    proof claims spec/ownership/vows.votum compiler/olang.olang
    proof claims spec/ownership/plants.votum compiler/olang.olang   # every line DISPROVED

The cases are run for real, not trusted: for each `cases/cNN_*.olang`

    OLANG_OWNERS=1 olang build -memory cases/cNN.olang 2>rows.txt   # rows match the # EXPECT line and the marked lines
    olang build -memory cases/cNN.olang                              # then compare: same exit status, same bytes of
                                                                     # every file the build wrote (R5)

| Case | Shape | Expected |
|---|---|---|
| c01 | doubly linked list, `prev` and `tail` weak | no rows |
| c02 | same list, `prev` not weak (hidden second owner) | `second` at `nd.prev ~ t` |
| c03 | `a.next ~ b; b.next ~ a` (cycle) | a row (`ancestor` or `second`) at a marked line |
| c04 | root moved into its own grandchild | `ancestor` at `d.next ~ root` |
| c05 | fresh value only into a weak place | compile error T2d, with and without the report |
| c06 | fresh local handed only to a weak place | `weakonly` at `w.prev ~ x` |
| c07 | loops over a Map and its Keys | no rows (iterators are lent) |
| c08 | service struct built from the function's own local, not escaping | no rows (lent) |
| c09 | service struct built from a local, stored into a global | `second` at the marked line |
| c10 | one node pushed into two owning Vecs | `second` at a marked line |
| c11 | fresh, null and moved values into one tree | no rows |
| c12 | move between two separate trees | no rows |
| c13 | a parameter's value stored into another parameter's owning field | `second` at the marked line |

All 13 compile and run on olang master 445282d (c05 fails with T2d as expected).
