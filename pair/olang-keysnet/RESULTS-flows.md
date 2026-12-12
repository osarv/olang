# flows.votum results (Votum main, ELDPROV_JOBS=1, 4 cores, ~45 min, no memory kill)

Command: `ELDPROV_JOBS=1 proof claims ../flows.votum main.olang` from src/. Std read from the installed olang (/root/.local/lib/olang/std), not this branch's.

**8 PROVED, 0 DISPROVED, 29 UNKNOWN, 0 REFUSED** (37 promises).

Reasons for UNKNOWN: 'a possible path is shown in the certificate' (Flow finds a path, maybe imprecision), 'Flow could not decide', and 'may load code (SSL_get_verify_result)' (D42: needs an assume line).

| promise | verdict | reason |
|---|---|---|
| line 23  SOON  program: cryptokey never reaches network | UNKNOWN | it may load code (SSL_get_verify_result), which the claim covers and Votum has not read (D42; an assume line n |
| line 24  SOON  program: cryptokey never reaches files | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 25  SOON  program: cryptokey never reaches terminal | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 26  SOON  program: cryptokey never reaches system log | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 27  SOON  program: cryptokey never reaches other programs | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 28  SOON  program: madesecret never reaches network | UNKNOWN | a possible path is shown in the certificate above |
| line 29  SOON  program: madesecret never reaches files | UNKNOWN | a possible path is shown in the certificate above |
| line 30  SOON  program: madesecret never reaches terminal | UNKNOWN | a possible path is shown in the certificate above |
| line 31  SOON  program: madesecret never reaches system log | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 32  SOON  program: madesecret never reaches other programs | UNKNOWN | a possible path is shown in the certificate above |
| line 33  SOON  program: opened never reaches network | UNKNOWN | it may load code (SSL_get_verify_result), which the claim covers and Votum has not read (D42; an assume line n |
| line 34  SOON  program: opened never reaches files | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 35  SOON  program: opened never reaches terminal | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 36  SOON  program: opened never reaches system log | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 37  SOON  program: opened never reaches other programs | UNKNOWN | the Flow check could not decide (see its certificate) |
| line 38  SOON  program: httpshead never reaches files | UNKNOWN | a possible path is shown in the certificate above |
| line 39  SOON  program: httpshead never reaches terminal | UNKNOWN | a possible path is shown in the certificate above |
| line 40  SOON  program: httpshead never reaches system log | PROVED | the Flow check proved it and votumcheck agrees |
| line 41  SOON  program: httpshead never reaches other programs | UNKNOWN | a possible path is shown in the certificate above |
| line 42  SOON  program: httpsbody never reaches files | UNKNOWN | a possible path is shown in the certificate above |
| line 43  SOON  program: httpsbody never reaches terminal | UNKNOWN | a possible path is shown in the certificate above |
| line 44  SOON  program: httpsbody never reaches system log | PROVED | the Flow check proved it and votumcheck agrees |
| line 45  SOON  program: httpsbody never reaches other programs | UNKNOWN | a possible path is shown in the certificate above |
| line 46  SOON  program: tlsout never reaches files | PROVED | the Flow check proved it and votumcheck agrees |
| line 47  SOON  program: tlsout never reaches terminal | PROVED | the Flow check proved it and votumcheck agrees |
| line 48  SOON  program: tlsout never reaches system log | PROVED | the Flow check proved it and votumcheck agrees |
| line 49  SOON  program: tlsout never reaches other programs | PROVED | the Flow check proved it and votumcheck agrees |
| line 50  SOON  program: tlsin never reaches files | UNKNOWN | a possible path is shown in the certificate above |
| line 51  SOON  program: tlsin never reaches terminal | UNKNOWN | a possible path is shown in the certificate above |
| line 52  SOON  program: tlsin never reaches system log | PROVED | the Flow check proved it and votumcheck agrees |
| line 53  SOON  program: tlsin never reaches other programs | UNKNOWN | a possible path is shown in the certificate above |
| line 54  SOON  program: curlhead never reaches files | UNKNOWN | a possible path is shown in the certificate above |
| line 55  SOON  program: curlhead never reaches terminal | UNKNOWN | a possible path is shown in the certificate above |
| line 56  SOON  program: curlhead never reaches system log | PROVED | the Flow check proved it and votumcheck agrees |
| line 60  SOON  program: httpshead reaches network only through function SSL_write and module std/http1 | UNKNOWN | a possible path is shown in the certificate above |
| line 61  SOON  program: httpsbody reaches network only through function SSL_write and module std/http1 | UNKNOWN | a possible path is shown in the certificate above |
| line 62  SOON  program: tlsout reaches network only through function SSL_write | UNKNOWN | it may load code (SSL_get_verify_result), which the claim covers and Votum has not read (D42; an assume line n |
Full output: not committed (110 KB+).
