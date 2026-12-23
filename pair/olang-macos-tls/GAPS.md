# Gaps: what Eldprov cannot read or decide for std/tls on macOS (2026-12-21, Eldprov main c159b4f)

G1. **`never calls` and the order words refuse C functions.** `never calls SSLSetEnableCertVerify`,
    `never calls SSLWrite before calls SecTrustEvaluateWithError` are REFUSED ("a C function the program imports, not a
    function written in it" / "no function named ..."). So the switches that turn Secure Transport's checks off cannot
    be vowed absent, and the order "nothing sent before the server is judged" needs olang functions (INTERFACE.md part
    B). The wanted lines are in wanted.votum. Wanted: C functions as call targets (imported or not; one the program
    does not import is never called, PROVED).
G2. **Security.framework and CoreFoundation are not in the Effects catalogue.** Every SSL*, SecTrust*, SecPolicy*,
    SecCertificate* and CF* function is "unknown", which blocks every effects line that reaches them (module std/tls
    never starts programs / writes files ..., Dial, Read, Write, macosVerify, macosSend, macosRecv) and the order lines
    ("SSLCopyPeerTrust has no known kind"). On Linux the same lines meet OpenSSL's kinds instead. Wanted: catalogue
    entries for the 28 functions std/tls links (.github/macos/frameworks/*.tbd lists them).
G3. **A planted fault in network code cannot reach DISPROVED.** The skip-verify and fallback twins break the order
    vow on a real path (Eldprov: "a path in the program's graph breaks the promise; no run was shown to take it"), but a
    run that takes it depends on what C returns (getaddrinfo, SSLHandshake), which no check forces. So they stay
    UNKNOWN - with a different reason from the good twin's, which is the only signal. Wanted: DISPROVED (or a named
    verdict) for a path whose only conditions are results of external calls.
G4. **No positive flow.** "The host name reaches SecPolicyCreateSSL" (the name is actually checked) has no words:
    only `never reaches` / `reaches only`. The ignore-host twin (SSL policy with no name) is indistinguishable from the
    good one under every vow that can be written. Wanted: `X reaches function F` (must reach on every run that calls
    G), or a C-call argument word (`calls SecPolicyCreateSSL only with params.host`).
G5. **No vow on success of a call, per connection, or on a C function's result.** Fail-closed ("Dial returns a Conn
    only if SecTrustEvaluateWithError said true") cannot be said: order words count calls, not successes (also
    self/frontend G3), and are program-wide, not per value. "DialToLearn's Conn is the only one made unverified" needs
    a word over which function made a value (`values of type ... are made only by` exists for types, not for a state).
G6. **No cross-target word.** "macOS behaves as the OpenSSL path on Linux" is checked by running common.votum on both
    targets and comparing verdicts line by line; nothing in Eldprov states it.
G7. **Results and parameters of struct type.** Dial's pin vows are UNKNOWN ("Dial returns Conn; promises about results
    are read for integers, ... structs of them"), Read's length vow too ("parameter c is Conn&").
G8. **`some X in L:` is read by `proof spec` but its checking function does not build** (it is lowered to
    `exists ch in pin:`, which olang does not parse). Written as `not (every ...)` here.
G9. **`variable M.G stays between A and B` is PLANNED** (REFUSED at claims time), so HandshakeMs = 10000 is in
    wanted.votum.
G10. **No word for "only to the connected peer".** Data written goes to the network only through SSLWrite /
    macosSend, but which socket (the Conn's own) has no words; the C callbacks olangTlsMacosRead/Write are called by
    Security.framework, which no check follows.
G11. **getaddrinfo / dlsym load code** (D42): every flow line through std/net is UNKNOWN until env.votum carries an
    assume line signed by Oscar.
G12. **Callbacks handed to C make the order words undecidable.** On the code the order lines are UNKNOWN because "a
    function value is made in std/tls.Conn.over (outside code could run it)": the SSLSetIOFuncs callbacks. Wanted: a
    catalogue fact that Secure Transport calls them only from inside SSLHandshake/SSLRead/SSLWrite on the same thread.
G13. **The run's summary line can read 0/0/0/0.** The Linux run answered all 51 claims, then printed "claims: 0
    PROVED, 0 DISPROVED, 0 UNKNOWN, 0 REFUSED" and "the run of claim 51 ended with status 1 before answering them all".
