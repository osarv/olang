# net.votum results (Votum from votum.bundle main, `proof claims ../net.votum main.olang`, ELDPROV_JOBS=1, 2026-12-12, ~2 h on 4 cores)

Totals: 113 verdicts: 47 PROVED, 0 DISPROVED, 66 UNKNOWN, 0 REFUSED. Full output: net-run.txt. Vows not edited, code not changed.

## Why the 66 are UNKNOWN
- 39: the Effects check could not decide. Mostly the module-level "never starts programs / writes files / deletes files / writes to terminal / loads code" lines on std/tls, std/https and std/http1.
  Real reasons seen: (a) std/tls.sh calls std/os.Run, so a launch-kind C function (`system`) is reachable from std/tls.* (a true finding: the module does start a program on some path); (b) OpenSSL calls (SSL_new, SSL_connect, SSL_write, SSL_set_fd, SSL_ctrl, X509_free ...) and getaddrinfo are uncatalogued, each needing an `assume the code X loads keeps every promise` line.
- 10: Bounded could not decide (std/http1 Request/Response builders `never fails`, Conn.Read length, Fingerprint length).
- 9: effects path shown in the certificate (Chunked "never uses network / reads files" etc.).
- 2 each: promise does not build (Failed.Errors), preconditions (requires) not wired, results of type Conn& / String& / Array<U8> not readable by the promise forms.

## Votum gaps for the roadmap
1. Promise forms cannot read results of String&/Array<U8>/struct-reference type or parameters of type Conn& (StandardReason, Chunked, Conn.Read/Fingerprint).
2. `requires` preconditions not wired to Bounded for these functions.
3. `Failed.Errors` checking function does not build (http.Response / Redirected promise).
4. Uncatalogued OpenSSL and getaddrinfo functions block every effects line on std/tls and std/https until assume lines exist.
5. The known std/http argv-to-curl header leak was NOT reported as DISPROVED: no promise in net.votum covers argv/proc exposure, and the http module lines stay UNKNOWN via the tls/os.Run path.

## Per promise
Line-by-line verdicts: see the `== line N` headers and `=>` lines in net-run.txt (tab list: net-verdicts.tsv).
