# pair/olang-keysnet

The spec side of Votum's (Votum's) two-agent check of olang's keys and network code: std/sha256, std/chacha,
std/x25519, std/ed25519, std/tls, std/http, std/http1 and std/https.

- `requirements.md`: what the modules must and must not do (K crypto, S secrets, N network). Copy it to
  `.votum/requirements.md` when the record is made (`votum pair init`).
- `interface.votum`: the modules' public items, as `proof pair rows` prints them. Modules are named by their file's
  last name (sha256, chacha, ...), as the pair check keys them.
- `vows.votum`: the promises, imported from crypto.votum (126), net.votum (113) and flows.votum (37, data flow); 239 NOW and 37 SOON on Votum main 880c69f; each file can be checked on its own. None refused.
- `GAPS.md`: what could not be promised, and what the writing turned up.

Both files were written from the documentation and the public declarations only; their writer read no function body.
The code side never edits them; it asks for changes through `votum pair` requests.
