# Gaps found while writing the promises

G1. Constant time on secrets (documented for chacha, x25519 and ed25519) cannot be promised: the `consttime` row is
    planned, not built. It is the property these modules exist for.
G2. No promise says TLS verification is always on (std/tls: no way to turn it off except a pin or DialToLearn).
G3. https sends http URLs in plain text (documented), so "headers reach the network only through TLS" cannot be
    promised; the door promise lets http1's plain transfer through. A promise conditioned on the URL's scheme has no
    words today.
G4. Security finding (documented behaviour, not proved): std/http hands request headers to curl as command-line
    arguments. On a shared machine other users read them from the process list (/proc/PID/cmdline), API keys
    included. Passing them on curl's standard input (`--config -` or `-H @-`) would close it.
G5. olang doc bugs: sha256's `Sum` is printed twice with Hasher.Sum's text (`proof pair rows` lists sha256.Sum twice
    as well); tls's HandshakeMs carries Conn.Dial's text; tls.Conn.Fd and http1's Set show two effects lines.
G6. (Closed by Eldprov ae5c2f6f: module names take `/`, std items are keyed by import path, `unclaimed` is gone.)
G7. The 37 data-flow promises read SOON: they are UNKNOWN until the Flow check and votumcheck both decide them.
G8. ed25519 exposes its curve arithmetic publicly (Pt and its builders, D, D2, SqrtM1, Base, Order). Kept in the
    interface for compatibility; making them private would shrink what must be promised.
G9. D307: under `reaches only`, olang's std is not counted as code the data reaches. With std itself under check that
    would excuse everything, so these promises use `never ... reaches` and doors only.
G10. (Settled: promises name std modules by import path.)
G11. (2026-12-12, stops round) Requests to Eldprov for what is still UNKNOWN after the requires + never fails + finishes
     lines (the stops design):
     a. chacha.Open, XOpen, x25519.Shared and ed25519.Pt.Decode return an error that depends on the key (forged tag,
        small-order point). That is one real bit, not a stop to drop, so the key flows past their calls stay UNKNOWN.
        No assume line is written for std. Wanted: a vow that bounds it, for example
        `cryptokey reaches network only through whether std/chacha.Open fails`.
     b. `finishes` over a loop as long as the data (Hasher.Push, Hmac, XorStream, Seal, Open) needs an ends line per
        loop, which the spec side cannot write without the bodies. Wanted: a function-level measure such as
        `finishes within length of params.data steps`, or the code side asks for the ends lines through the interface.
     c. The key enters these functions as a parameter and then reaches their private helpers (blocks, rounds,
        field arithmetic). The spec side cannot name private functions. The stop drop must also cover stops inside the
        source function itself once its own requires, never fails and finishes are PROVED, not only calls into a
        function with vows.
     d. std/tls `loads code` (OpenSSL's configuration modules) stays UNKNOWN: no assume line for std.
G12. The Hasher type rule names private fields (state, buf, used). They were added to the interface from the type's
     declaration line only (no body read); the code side keeps or renames them by request.
G13. `function std/chacha.Poly` promises the struct's builder (its key parameter). The code side confirms the checker
     reads that header as the builder, or asks for a rename.

Decision (2026-12-12, option 1): promises and interface name std modules as the program imports them (`std/sha256.Hmac`,
`module std/tls`), as the claim checker and, since Eldprov ae5c2f6f, the pair reader resolve them.
