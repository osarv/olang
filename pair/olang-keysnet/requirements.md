# Requirements: olang's keys and network code (retrofit slice 1)

What std/sha256, std/chacha, std/x25519, std/ed25519, std/tls, std/http, std/http1 and std/https must and must not
do. Written from the owner's request and the modules' documented behaviour (`olang doc std/M.olang`, SPEC.md) only;
the writer of these requirements, of `interface.votum` and of `vows.votum` has not read the modules' code.

Owner's request (2026-12-12): "backtrack everything you built with the library checker and analyzer ... all code
should be Votum checked"; the spec agents do not see the code. Coordinator's brief: the crypto functions never touch
files or network; keys never reach the network or log output except through tls and https.

## K. Crypto modules: computation only

K1. std/sha256, std/chacha, std/x25519 and std/ed25519 only compute. No function of theirs uses the network, reads,
    writes or deletes files, starts programs, loads code, writes to the terminal or reads the clock. (Their docs:
    "this module reads no randomness"; every function's effects say "never blocks".)
K2. They never fail except where their docs name an error: chacha.Open and XOpen (Bad.Forged), x25519.Shared
    (Bad.SmallOrder), ed25519's Pt.Decode (BadPoint.Off).
K3. Output sizes are the documented ones: SHA-256 digests and HMACs 32 bytes, the hex digest 64 lowercase hex digits;
    ChaCha20 blocks 64 bytes, HChaCha20 subkeys 32, Poly1305 tags 16; a sealed message is the message plus a 16-byte
    tag; X25519 keys and secrets 32 bytes; Ed25519 public keys 32 bytes and signatures 64.
K4. Inputs have the documented sizes (keys 32 bytes, ChaCha nonces 12, XChaCha nonces 24, HChaCha nonces 16, X25519
    public keys 32, Ed25519 seeds 32). These are stated as the callers' duty (requires), not checked by the functions.
K5. Verify refuses a signature that is not 64 bytes long.
K6. X25519's shared secret through Shared is never all zero (Shared refuses a small-order public key).
K8. Every crypto function returns: for every input its requires allow, every run comes back (with a result or a
    named error), so whether the code after a call runs never depends on the key (needed for the data-flow promises,
    /mnt/project-files/votum/design/stops-not-key-dependent.md).
K9. A sha256.Hasher always holds a 64-byte block buffer with fewer than 64 bytes waiting in it and an 8-word state,
    whatever was pushed before; a Poly1305 state is made only from a 32-byte one-time key.
K7. Constant time on secrets (documented for chacha, x25519, ed25519) - WANTED but not stated: Votum's `consttime`
    row is planned, not built (gap G1).

## S. Secrets never leave through the side doors

Secrets: every key or seed handed to the crypto functions (sha256.Hmac's key; chacha's HChaCha, Block, XorStream,
Mac, Seal, Open, XSeal, XOpen keys; x25519's private keys; ed25519's seeds), and the secrets they make (X25519's
shared secrets, HChaCha20 subkeys, ChaCha20 key stream blocks, Poly1305 tags' one-time keys, opened plaintext).
S1. No secret reaches the network, a file, the terminal, the system log or another program anywhere in these modules.
    (The keys of these modules never go to TLS either: std/tls takes no key of theirs.)
S2. What a caller hands https as headers or body (where API keys and tokens travel) reaches no file, terminal, system
    log or other program, and reaches the network only through TLS's own write (OpenSSL's SSL_write on Linux and
    Android) or http1's plain HTTP transfer (documented: https makes http URLs over plain HTTP).
S3. What is written to a tls.Conn reaches the network only through TLS's own write: never as plaintext on the socket.
S4. What a tls.Conn reads reaches no file, terminal, system log or other program.
S5. std/http (curl) never writes headers or bodies to a file, the terminal or the system log. KNOWN RISK, documented
    behaviour: headers reach curl as command-line arguments, which other users of the machine can read from the
    process list (/proc/PID/cmdline). Reported to the owner (gap G4); not a promise.

## N. Network modules

N1. std/tls and std/https never start programs, write or delete files, or write to the terminal, and never load
    code (a TLS library that loads modules from a configuration file the environment names would run code the
    program did not ship). std/http1 never starts programs, writes or deletes files, or writes to the terminal.
N2. http1's message layer is pure: Request.ParseHead, Parse, To, Header, Set, Format, Response.Of, ParseHead, Parse,
    Header, Set, FormatHead, Format, Dechunk, Chunked, StandardReason, Dialed, Redirects and Redirected never use the
    network, files, programs or loaded code.
N3. Redirects(status) is true exactly for 301, 302, 303, 307 and 308.
N4. Redirected drops the Authorization field where the host changes (documented), whatever case its name is written in.
N5. Response.Of keeps the status and body given. StandardReason(200) is "OK".
N6. The functions that cannot fail by their signature never fail (no crash, no stop).
N7. TLS verification cannot be turned off except by pinning or DialToLearn (documented) - WANTED, not expressible
    today (gap G2).
