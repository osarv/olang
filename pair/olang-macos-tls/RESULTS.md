# Verdicts (2026-12-21, Eldprov main c159b4f, olang branch claude/project-thread-5rxzrf)

`proof claims FILE root.olang [-target aarch64-macos]`, OLANG_STD the branch's std, the branch's own compiler.

| Run | Code | PROVED | DISPROVED | UNKNOWN | REFUSED |
|---|---|---|---|---|---|
| macos.votum, aarch64-macos | 1253c15 (part B in) | 0 | 0 | 15 | 0 |
| common.votum, aarch64-macos | 1253c15 | 5 | 0 | 45 | 0 |
| common.votum, Linux (x86_64) | de40b6d (Linux path unchanged since) | 13 | 0 | 36 | 1 (HandshakeMs, since moved to wanted.votum) |
| twin good, macos.votum | twins/good | 3 | 0 | 12 | 0 |
| twin skipverify, macos.votum | planted | 3 | 0 | 12 | 0 |
| twin ignorehost, macos.votum | planted | 3 | 0 | 12 | 0 |
| twin fallback, macos.votum | planted | 3 | 0 | 12 | 0 |
| each twin, common.votum | | 13 | 0 | 37 | 1 |

No DISPROVED on the code. No planted twin came out PROVED on a line it breaks, and none came out DISPROVED (GAPS.md
G3, G4): on the order lines skipverify and fallback get "a path in the program's graph breaks the promise; no run was
shown to take it", the good twin and ignorehost get "SSLCopyPeerTrust has no known kind" - Eldprov sees the planted path
but cannot force a run through C's results. ignorehost differs from good under no vow that can be written (G4).

Parity (R7): common.votum differs between the targets on 8 lines, all UNKNOWN on macOS and PROVED on Linux - the 7
flow lines (tlsout/tlsin/tlspin never reach files, terminal, other programs) and `Conn.Fd never uses network`. The
cause is Eldprov's catalogue (G2: no Security.framework or CoreFoundation function has a kind), not a difference the
code shows; nothing is PROVED on one target and DISPROVED on the other.

On the code, the order lines read "a path in the program's graph breaks the promise; no run was shown to take it (a
function value is made in std/tls.Conn.over (outside code could run it))": the I/O callbacks handed to Secure Transport
are counted as callable by outside code at any time (G12 in GAPS.md).

Not observed on a real machine: no Mac is reachable from the cloud, so neither the code's nor the twins' behaviour was
run (the project's rule wants verdicts confirmed by real runs; a GitHub macOS runner can do it by hand).
