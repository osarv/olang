# pair/olang-keysnet

The spec side of Votum's (Eldprov's) two-agent check of olang's keys and network code: std/sha256, std/chacha,
std/x25519, std/ed25519, std/tls, std/http, std/http1 and std/https.

- `requirements.md`: what the modules must and must not do (K crypto, S secrets, N network). Copy it to
  `.eldprov/requirements.md` when the record is made (`eldprov pair init`).
- `interface.eldprov`: the modules' public items, as `proof pair rows` prints them. Modules are named by their file's
  last name (sha256, chacha, ...), as the pair check keys them.
- `guarantees.eldprov`: the promises. `proof spec guarantees.eldprov` reads 246 promises, none refused: 209 decided
  now, 37 data-flow promises the Flow check decides with eldcheck.
- `GAPS.md`: what could not be promised, and what the writing turned up.

Both files were written from the documentation and the public declarations only; their writer read no function body.
The code side never edits them; it asks for changes through `eldprov pair` requests.

## The program checked (code side)

`src/main.olang` is a harness that reaches each module (the claims need a root program); `.eldprov/pair.conf` names the
eight `std` files as sources (`source ../../std/NAME.olang`). Run from this folder: `eldprov pair view .` (the check, the
view), `eldprov pair gate .`. `proof claims` on this program is memory-heavy: run it with `ELDPROV_JOBS=1`.
