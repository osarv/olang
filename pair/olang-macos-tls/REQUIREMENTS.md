# olang std/tls on macOS - requirements and interface for the blind spec (2026-12-21)

Code: osarv/olang, branch claude/project-thread-5rxzrf (PR to master), file std/tls.olang, the block
`if TargetOs == "macos"`. The spec thread must NOT read function bodies; this file and the interface below are its input.
Build target for Eldprov: `-target aarch64-macos` (needs OLANG_SYSROOT: docs/macos.md in olang shows how to make the SDK
from Zig 0.14.1, plus the two stubs in olang/.github/macos/frameworks/; clang-20 + lld-20).

## What the module must do (requirements, from the coordinator's brief)
1. A TLS client over TCP for macOS, using only the system's own TLS (Security.framework + CoreFoundation), no OpenSSL.
2. Verification is ON and no weaker than the Linux (OpenSSL) path:
   - `Conn.Dial(host, port, ca = "", pin = "")` with no pin succeeds only if the server's certificate chain leads to a
     root the system trusts, or - when `ca` names a PEM file - to one of that file's certificates ONLY (system roots then
     do not count), AND the certificate is valid for the name `host` (SSL server policy: dates, usage, name). Otherwise it
     fails with `Error.Verify(why)`.
   - With a pin (SHA-256 of the server certificate's DER, 64 hex digits, `:` allowed, any case): the chain and name are
     not checked; the dial succeeds only if the server's own certificate hashes to the pin, else `Error.Pin`. A pin
     that is not 32 bytes of hex fails with `Error.Pin` before any network use.
   - A server that shows no certificate never yields a Conn from Dial (Verify, or Pin when pinned).
   - Protocol: TLS 1.2 or newer only.
   - `Conn.DialToLearn(host, port)` verifies nothing (trust on first use); its Conn is only for `Fingerprint()`.
3. Network: connects only to the address `host`:`port` resolves to (DNS lookup of host allowed). No other destination.
4. Files: reads at most the file named by `ca` (nothing when `ca` is ""); writes no file; starts no process.
5. Resources: a Conn closes its socket and frees the session when its holder lets go of it; a failed dial leaves no
   socket open.
6. Timeouts: the handshake waits at most HandshakeMs (10 000 ms) per server message; `SetTimeout(d)` bounds later
   reads/writes, 0 = wait for ever.
7. Errors: Verify(why), Pin, Handshake, Closed, Timeout, Failed (tls.Error) beside net.Error from the TCP dial.

## Interface (names and signatures only; same on every OS)
```
type Error error { Verify(why String), Pin, Handshake, Closed, Timeout, Failed }
HandshakeMs I64 = 10000
fn Conn.Dial(host String&, port U16, ca String& = "", pin String& = "") Conn ? Error, net.Error
fn Conn.DialToLearn(host String&, port I64) Conn ? Error, net.Error
fn (c Conn&) Fingerprint() String            # 64 lowercase hex of the server cert's SHA-256, "" when none
fn (c Conn&) Fd() I32
fn (c mut Conn&) Read(buf mut Array<U8>&) Array<U8>& ? Error
fn (c mut Conn&) Write(data Array<U8>&) ? Error
fn (c Conn&) SetTimeout(d time.Duration)
# macOS-only, called by the system's TLS library (C callbacks), not by programs:
export fn olangTlsMacosRead(conn U64, data CVoid?&, len CVoid?&) I32   # reads from socket `conn` only
export fn olangTlsMacosWrite(conn U64, data CVoid?&, len CVoid?&) I32  # writes to socket `conn` only
```
Write the vows to std/tls.macos.votum (or the name Eldprov's docs prescribe) in that branch; the code thread never edits it.
