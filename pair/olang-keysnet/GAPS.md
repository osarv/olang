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
G6. Pair interface: a method or builder cannot be `unclaimed` ("only an item may be unclaimed"), and a module name may
    not hold `/`, so std/sha256 is `sha256`: two modules with one last name (std/http and app/http) would collide.
G7. The 37 data-flow promises read SOON: they are UNKNOWN until the Flow check and eldcheck both decide them.
G8. ed25519 exposes its curve arithmetic publicly (Pt and its builders, D, D2, SqrtM1, Base, Order). Kept in the
    interface for compatibility; making them private would shrink what must be promised.
G9. D307: under `reaches only`, olang's std is not counted as code the data reaches. With std itself under check that
    would excuse everything, so these promises use `never ... reaches` and doors only.
G10. Promises name std modules by their last name (`function sha256.Hmac`); whether the claim checker resolves that to
    std/sha256 from a library root is for the code side's first run to show.

Decision (2026-12-12, option 1): promises name std modules as the program imports them (`std/sha256.Hmac`, `module
std/tls`), since the claim checker resolves only that. interface.eldprov still says `module sha256` until the pair
reader accepts `/` in a module name and `pair rows` keys std items by their import path (an Eldprov change, asked of the
Votum rename/MCP threads); until then `pair check` shows ORPHAN for every promise header. That change also closes G6's
collision of std/x with app/x.
