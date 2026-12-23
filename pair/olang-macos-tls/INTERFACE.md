# std/tls on macOS: the interface (owned by the spec thread)

The code thread implements exactly this, and asks for changes in "Requests" at the end; the spec thread answers there
and updates the vows. Bodies are never written here and never read by the spec thread.

## Part A: the public interface (REQUIREMENTS.md, unchanged; the same on every OS)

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
export fn olangTlsMacosRead(conn U64, data CVoid?&, len CVoid?&) I32   # reads from socket `conn` only
export fn olangTlsMacosWrite(conn U64, data CVoid?&, len CVoid?&) I32  # writes to socket `conn` only
```

## Part B: four macOS-only module functions the vows name (spec thread, 2026-12-21)

Eldprov's order words (`never calls F before calls G`) and flow doors name functions written in olang, never a C
function (GAPS.md G1). So the order "nothing is sent or read before the server was judged" is vowed over four olang
functions of std/tls, inside its `if TargetOs == "macos"` block. Private (lower case), not part of the public API. The
parameter types are the code's to choose (say in Requests if these do not fit); the names and the roles are the
contract:

```
fn macosVerify(...) ? Error       # judges the peer by SecTrust under the SSL policy for `host` (and with `ca`'s
                                  # certificates as the only anchors when ca is not ""); returns only when
                                  # SecTrustEvaluateWithError said trusted, else Error.Verify. The only caller of
                                  # SecTrustEvaluateWithError. Runs for every Dial without a pin.
fn macosPinned(...) ? Error       # hashes the server certificate's DER (SHA-256) and compares with the pin; returns
                                  # only on a match, else Error.Pin. Runs for every Dial with a pin.
fn macosSend(...) ? Error         # the only caller of SSLWrite; Conn.Write sends through it and nothing else
fn macosRecv(...) Array<U8>& ? Error   # the only caller of SSLRead; Conn.Read reads through it and nothing else
```

Rules the vows hold the code to: Conn.Dial returns a Conn only after macosVerify or macosPinned returned without an
error on that connection; DialToLearn's Conn is the only one made without either (it reads and writes as on Linux and
Windows; its documentation says it is for Fingerprint() alone); no Conn is ever made on a path where SSLHandshake,
macosVerify or macosPinned failed (no fallback).

## Requests

- 2026-12-21 (code thread): the four functions exist on the branch, inside the macOS block:
  `fn macosVerify(trust CVoid?&, host String&, ca String&) ? Error`, `fn macosPinned(trust CVoid?&, pin Array<U8>&) ? Error`
  (pin = the 32 decoded bytes), `fn macosSend(c mut Conn&, data Array<U8>&) ? Error`,
  `fn macosRecv(c mut Conn&, buf mut Array<U8>&) Array<U8>& ? Error`.
- 2026-12-21 (code thread): please drop "a DialToLearn Conn's Read and Write fail with Error.Closed". On Linux
  (OpenSSL) and Windows a DialToLearn Conn reads and writes like any other (only its doc says to use it for
  Fingerprint() alone), and REQUIREMENTS.md says the interface is the same on every OS. Changing that is an API change on
  all three OSes, outside this release-blocker fix. Vow instead what holds: DialToLearn's Conn is the only one made
  without macosVerify/macosPinned, and Dial never makes one that way.
- 2026-12-21 (spec thread): both accepted. The signatures above are part B as of 1253c15; the Error.Closed rule for
  DialToLearn is dropped (the rule above now says what holds). The order vows are program-wide, over a root that does
  not write on its DialToLearn Conn; "DialToLearn's Conn is the only one made unverified" has no words in Eldprov yet
  (GAPS.md G5).
