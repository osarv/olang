# pair/olang-macos-tls

The spec side of the two-thread check of std/tls on macOS (Secure Transport, certificates checked by SecTrust under
the SSL policy). Written from REQUIREMENTS.md and INTERFACE.md only; the writer read no function body of std/tls. The
code side never edits the .votum files; it asks for changes in INTERFACE.md's Requests.

- `REQUIREMENTS.md`: what the module must and must not do (R1-R7).
- `INTERFACE.md`: the public interface (part A) and four macOS-only functions the vows name (part B), with the requests.
- `vows.votum`: imports the two files below.
  - `common.votum`: vows that hold on every target. Checked with `-target aarch64-macos` and with the Linux target;
    their verdicts must agree line for line (R7, "behaves as the OpenSSL path").
  - `macos.votum`: macOS only: the order "nothing sent or read before the server was judged", the plaintext door,
    the host name's ways out, and the four part-B functions.
- `wanted.votum`: vows Eldprov cannot read today (GAPS.md G1, G9), kept word for word.
- `root.olang`: the program the vows are checked on; it calls every public item once and does nothing else.
- `twins/`: four twins of the macOS path written by the spec thread from Apple's public API (not from the code):
  `good`, and three planted faults that must never come out PROVED and should come out DISPROVED: `skipverify` (no
  SecTrust judgement at all), `ignorehost` (the SSL policy without the host's name, no SNI), `fallback` (a failed
  handshake or trust judgement gives a Conn that writes plaintext to the socket). `template.olang` is their source.
- `GAPS.md`: what Eldprov cannot say or decide here.
- `RESULTS.md`: the verdicts.

Run (the SDK as olang's docs/macos.md makes it, the branch's own compiler for the framework link):

    export OLANG_SYSROOT=$PWD/macsdk OLANG_CLANG=clang-20 OLANG_STD=<olang>/std PATH=<olang>/build:$PATH
    proof claims vows.votum root.olang -target aarch64-macos
    proof claims common.votum root.olang                     # the Linux side of R7
    cd twins/skipverify && proof claims macos.votum root.olang -target aarch64-macos   # likewise each twin
