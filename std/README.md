# std - the standard library

Ordinary olang on top of the C library's headers, imported as modules (SPEC §11, X17). No module has a privilege the language does not give. Imports are
written `import "std/name"`; a module is one file, and a directory only groups files (M22).

## Modules

| file | what it is |
|---|---|
| `digraph.olang` | a directed graph's shape: nodes and edges as numbers, walks and chains (`Add`, `Out`, `In`, `Walk`, `Chain`) |
| `io.olang` | file descriptors, `Print`/`Println`, `Show` (a value written with its place and given back), buffered `Writer`, `Lines`, buffered `Reader` (`Line`, `Word`, `Next<T>`, `Bytes`, `All`) |
| `os.olang` | arguments, environment, files and directories, `Exec`/`Start` without a shell (a clean environment, a session of its own, input written while it runs), `Exit`, `ReleaseMemory` (the pooled memory given back to the system) |
| `filepath.olang` | path text: `Dir`, `Base`, `Ext`, `Join`, `Clean`, `Rel` |
| `time.olang` | monotonic and wall clocks, `Duration` and `Sleep`, `Date` with RFC 3339 `Format`/`Parse`, the local zone (`LocalOffset`, `Date.Local`), `After`'s timers, and `Virtual(f)` - a virtual clock for tests |
| `rand.olang` | seeded xoshiro256** generator; draws over arrays: `Normals`, `Uniforms`, `Choice`, `Choices`, `Sample`, `Shuffle` |
| `list.olang` | `List<T>`: a growable sequence that never moves what it stores (chunks doubling in size) - for when a `Vec`'s growth copying its elements is what is to be avoided; `list.List.Of(a)`, `list.List.FromIter(it)`, `list.Error`, `list.Iter` |
| `set.olang`, `deque.olang`, `heap.olang` | `Set<T>` over Map, a double-ended ring `Deque<T>`, a binary `Heap<T>` ordered by a function |
| `pool.olang` | `Pool<T>`, a slotmap: `h := p.Add(v)` gives a `Handle` (slot and generation), `try p.Get(h)`, `Ref`, `RefMut`, `Remove`, `Take` fail with `pool.Error.Stale` on a handle whose value was removed (its slot reused under a new generation); `for x in p`, `p.Handles()` |
| `bench.olang` | benchmarks inside tests: `bench.Run(fn() { bench.Keep(work()) })` runs the work once in a plain test run and is measured by `olang test -bench FILE [WORD...]` (ns/op, allocs/op, B/op, instr/op where a counter exists); `bench.Measurement.Of(f)` measures in any build; `-bench` reports a median of seven runs with its spread (`487113 ± 2104 ns/op (7 runs)`); `bench.Time(f)` writes a `%timeit` line (`487 µs ± 3 µs per call (median of 7 runs × 2048 calls)`) in any build, `bench.Compare(a, b)` measures two interleaved and writes their ratio, `Series.Of` and `Comparison.Of` give the runs (B19b) |
| `bitset.olang` | `BitSet<T>`, the cases of a payload-free enum (at most 64) in one `U64`: `in`, `\| & - ^`, a walk in case order, `Bits`/`Flags` for C flag words |
| `order.olang` | `ByFields<T>`, a `less` function for a struct or enum made from its fields (`xs.Sort(order.ByFields<T>)`) |
| `pair.olang` | `Pair<A, B>`: two values of any types held as one (a map key when both are) |
| `stats.olang` | mean, variance, percentiles, histograms (sums, minima and maxima are the arrays' own, E39); `Bins(a, k)` - k equal bins over the values, counts and edges |
| `frame.olang` | data frames: tables of records as `ColumnVec<R>` (T7e) - `Read`/`ReadJson` (CSV, JSON), `Csv`/`Json`, `Head`, `Tail`, `Filter`, `SortBy`/`SortByDescending`, `GroupBy` (a `Group<K, V>` per key: count, sum, mean, min, max), `Join` (`Joined<L, R>`), `Describe` (a `Summary` per number column), `Table` (aligned text); a notebook shows a table as HTML |
| `plot.olang` | SVG charts: `p := plot.Plot(title = "T")`, `try p.Line(xs, ys, name = "a")`, `Scatter`, `Histogram(v, bins = 10)`, `Heatmap(cells, columns)`, `XRange`/`YRange`; `p.Svg()`, `try p.Save("a.svg")`, `try p.Show()` (temp file, default viewer); shows inline in Jupyter (`Display`) |
| `tile.olang` | `tile.AddDot(c, cld, rows, cols, a, ald, depth, b)`: `C += A . B` with BF16 operands summed in F32 (B in E39's pair layout), rows and columns multiples of 16, depth of 32 (`tile.Error.Shape`) - AMX's tdpbf16ps where the target has it, the same bits everywhere (SPEC E39a) |
| `arith.olang` | arithmetic that fails instead of wrapping: `try arith.Add(a, b)`, `Sub`, `Mul`, `Div`, `Rem`, `Neg`, shifts, `Pow`, and `Checked<T>` whose operators are these - `arith.Error`; `Saturating<T>`, an integer whose operators clamp at its limits instead of wrapping |
| `utf8.olang` | Unicode code points: `Rune`, `Decode`/`Encode`, `Valid`, `Count`, `Runes` |
| `base64.olang`, `hex.olang` | RFC 4648 base64 (standard and URL-safe) and hex, strict decoding |
| `image.olang`, `imgdecode.olang` | `image.Image` (Width, Height, Channels 1/3/4, row-major 8-bit Pixels) and `image.Format.Of(bytes)`, which tells PNG from JPEG by the first bytes; `try imgdecode.Decode(bytes)` picks the decoder; `imgdecode.Error` |
| `png.olang` | PNG decoding: `try png.Decode(bytes)` - every colour type, bit depths 1/2/4/8/16 (16 reduced to 8), all filters, Adam7, CRCs checked, tRNS ignored; `png.Error` |
| `jpeg.olang` | JPEG decoding: `try jpeg.Decode(bytes)` - baseline and progressive Huffman, any sampling up to 4, restart intervals, greyscale, libjpeg's IDCT, fancy upsampling and YCbCr formula (pixels match libjpeg); arithmetic, 12-bit and CMYK are `jpeg.Error.Unsupported` |
| `wav.olang` | RIFF WAVE audio: read PCM 8/16/24/32-bit and float 32/64 (incl. extensible) to interleaved F32, write 16-bit PCM or 32-bit float |
| `uuid.olang` | UUIDs (RFC 9562): version 4 random and version 7 time-ordered, canonical text, strict Parse |
| `sha256.olang`, `crc32.olang` | the SHA-256 digest (`Sum`, `Hex`, a streaming `Hasher`, `Hmac`) and the IEEE CRC-32 |
| `sha512.olang`, `sha1.olang` | the SHA-512 and SHA-1 digests (`Sum`, `Hex`, a streaming `Hasher`, `Hmac`, as sha256); SHA-1 is broken for collision resistance, kept for protocols that fix it (WebSocket, git) |
| `chacha.olang` | ChaCha20-Poly1305 authenticated encryption (RFC 8439 `Seal`/`Open`) and XChaCha20-Poly1305 (`XSeal`/`XOpen`), constant time |
| `subtle.olang` | constant-time `Equal` and `IsZero` for tags and secrets |
| `curve25519.olang`, `x25519.olang`, `ed25519.olang` | the GF(2^255 - 19) field, X25519 key agreement (RFC 7748) and Ed25519 signatures (RFC 8032), constant time on secrets |
| `p256.olang` | the curve NIST P-256: keys (`p256.Key.Of(bytes)`, never shown as text), ECDH (`Shared`), ECDSA with SHA-256 (`Sign`, its nonce RFC 6979's, and `Verify`), sums of points; every point from outside is checked to be on the curve; constant time on secrets; `p256.Bad` |
| `aes.olang`, `ccm.olang` | AES-128's block (`Block`, encryption only, no table) and AES-128-CCM authenticated encryption (`Seal`/`Open`, 13-byte nonce, 16-byte tag; SP 800-38C), constant time |
| `kdf.olang` | keys from other secrets on HMAC-SHA256: `Hkdf` (RFC 5869), `Pbkdf2` (RFC 8018, for passwords) |
| `spake2p.olang` | SPAKE2+ on P-256: two sides sharing a password agree on a strong key, a guesser gets one guess a try (`Registration.For`, `ProverShare`, `Answer.For`, `Finished.For`); the key schedules of RFC 9383 and of draft-bar-cfrg-spake2plus-02 (`KeySchedule`); `spake2p.Bad` |
| `flate.olang` | DEFLATE both ways (`Deflate(data, level = 6)`, `try Inflate(data)`: LZ77 with hash chains, dynamic Huffman, stored blocks when smaller), the zlib container (`Zlib`, `try Unzlib`, `Adler32`) and gzip (`Gzip`, `try Gunzip`, every member, CRC-32 checked); `flate.Error` |
| `zip.olang` | .zip archives in memory: `zip.Write(entries, level = 6)`, `try zip.Read(bytes)` - stored and deflate entries, CRC-32 checked, UTF-8 names, `time.Date` modification times, no zip64 or encryption; `zip.Error` |
| `flags.olang` | command-line flags declared with types, defaults and help, or read from a struct's parameters (`Read<T>`, `@flags.Help`, `@flags.Short`); `--help` text; `flags.Error` |
| `regex.olang` | RE2-style regular expressions, linear time (a lazy DFA and a Pike VM): `Compile`, `Matches`, `Find`, `FindAll`, `Replace`, `Split`, groups |
| `json.olang` | JSON parse into an immutable tree, and encode; `Encode`/`Decode<T>` of any value by reflection, keys by a `Naming` policy, `@json.Key`, `@json.Skip` |
| `csv.olang` | RFC 4180 records, read and written; structs as records (`Encode`, `Decode<T>`, `@csv.Column`, `@csv.Skip`) |
| `net.olang` | blocking TCP (`Listen`, `Accept`, `Dial`, `Conn`), unix domain sockets (`Listener.ListenUnix`, `Conn.DialUnix`, `RemoveUnix`; Linux and macOS) and UDP sockets, IPv4 and IPv6 addresses, names resolved (`Lookup`, `Resolve`), `net.Error`; `Readable` waits on several descriptors at once; the C library's sockets, Winsock's on Windows |
| `tls.olang` | a verified TLS client session over a TCP one (`tls.Conn.Dial(host, port)`, or pinned to a certificate's SHA-256 fingerprint with `pin`, learned on first use by `DialToLearn` and `Fingerprint()`, `Read`, `Write`, `SetTimeout`), through OpenSSL, on Windows through Schannel; opt-in - only a program importing it links libssl and libcrypto (secur32 and crypt32 on Windows); `tls.Error` |
| `zmtp.olang` | ZeroMQ's wire protocol (ZMTP 3.0, NULL mechanism) over TCP, no libzmq: a `Socket` per connection (`Accept`, `Dial`, `Send`, `Recv`) - what the Jupyter kernel speaks (B23) |
| `http.olang` | requests by running `curl` |
| `http1.olang` | HTTP/1.1 over `std/net`, no curl: `Request`/`Response` with header fields (`Header`, `Set`, case-insensitive), `Parse`/`ParseHead`/`Format` with head and body limits, `Dechunk`/`Chunked`; a client (`Response.Get`, `Post`, `Send`; redirects, `Connection: close`, http only - https is `std/https`); `Serve(listener, handler)`, a task per connection; `http1.Error` |
| `https.olang` | `std/http1`'s client over http and https (TLS by `std/tls`, so it links libssl): `https.Get`, `Post`, `Send`, redirects across both schemes, `ca` for a PEM bundle |
| `url.olang` | URLs (RFC 3986): `Url.Parse` into scheme, user info, host (IPv6 unbracketed), port, path, query, fragment and `$u` back; `PortNumber` (the scheme's default), `Target`; `EscapePath`/`EscapeQuery`, `Unescape`/`UnescapeQuery`; `ParseQuery`/`EncodeQuery` (form encoding) and `Lookup`; `u.Resolve(ref)` (5.2); `url.Error` |
| `chan.olang`, `cancel.olang` | bounded blocking channel, `Select` over two to four channels, sends (`SendOf`) and timers, cancellation tokens and deadlines |
| `sync.olang` | `Mutex<T>` (reached only inside `With`), `RWLock<T>` (asked for inside its own `Write`, it ends the program with a message), `Once` - no `Mutex<I64>`: a number is guarded by its atomic methods (`x.AtomicAdd(1)`), or kept in a struct a `Mutex` holds |
| `fuzz.olang` | fuzz targets: `fuzz.Check(fn(data Array<U8>&) { })`, run per input by `olang test -fuzz NAME FILE` (libFuzzer; `-fuzztime`, `-sanitize`), and on every saved input in `testdata/fuzz/SLUG/` by a plain `olang test` - which also takes words naming the tests to run (`olang test FILE Target`, B7a) (B19) |
| `prop.olang` | property tests: `prop.Check(fn(xs Array<I64>&, p Point) { assert ... }, cases = 100)` - values made by reflection, cases in child processes, a failure shrunk, printed, saved and replayed; driven by the fuzzer's bytes under `-fuzz` (B19a) |
| `ffi.olang` | a C function called by a name chosen at run time (for `-i`) |
| `jni.olang` | calls into Java from an Android program (or any program a JVM loads): `jni.Enter(env)` in a native method, `jni.FromActivity(activity)` in `ANativeActivity_onCreate`, then `FindClass`, `MethodId`, `CallVoid` and the rest by name; the runtime keeps each thread's env and attaches threads Java did not start; program memory crosses only as arrays |

## Data: a table of records

`std/frame` works on the prelude's `ColumnVec<R>` (T7e), a table held one column per field of a record, so a column is
an array and lane operators apply to it; `std/stats` and the arrays' own methods do the numbers.

```
import "std/frame"
import "std/os"

type Trade struct(Sym String, Price F64, Qty I64) { Sym, Price, Qty }

fn main() ? {
    t := try frame.Read<Trade>(try os.ReadFile("trades.csv"))
    Println((t.Price * 1.1).Sum())                                      # a whole column at once
    bySym := frame.GroupBy(t, fn(r): return r.Sym, fn(r): return r.Qty)   # Key, Count, Sum, Mean, Min, Max
    frame.SortByDescending(bySym, fn(g): return g.Sum)
    Println(frame.Table(frame.Head(bySym, 3)))
    Println(frame.Table(frame.Describe(t)))                             # count, mean, std, quartiles per number
    Println(t.Sym[t.Price.Argsort()[0]])                                # and Cumsum, Array<F64>.Linspace, Array<F64>.Range
}
```

In a notebook (`olang serve jupyter`) a table ending a cell is shown as an HTML table.

## Calling C: a header import, an extern block, or `std/ffi`

Call C through its header whenever one declares the function: `import c "unistd.h"`, `import z "zlib.h" link "z"`
(SPEC X17) - the declarations are translated while compiling, the compiler checks every call against them, the call
costs what C's does, and numbers, Bools, arrays, C's structs (at their exact size), handles, `void *` (`CVoid?&`) and
callbacks (`export fn`s) all cross; `import fast "fast.c"` compiles C of your own into the program, inlined both ways.
Where no header exists, `extern link "name" { fn ... type Handle }` declares the functions by hand (`olang bindgen
header.h` writes such a block from a header), and `extern { }` declares what is linked anyway (the runtime's
`__olang_` functions). `std/ffi` is for the rest: a function whose name, or whose kinds of arguments, are known only
while the program runs - what an interpreter needs. It looks the function up and builds the call each time, passes
only numbers and arrays of them, and links libffi into the program that imports it.

## Names

A name never repeats its module's: `io.Error`, not `io.IoError`; `os.Error`, `json.Error`, `csv.Error`, `stats.Error`,
`rand.Error`, `http.Error`, `chan.Error`, `ffi.Error` - the module is already written before the dot. Two exceptions:

- a module named for its main type keeps that type's name (`chan.Chan`, `json.Json`, `set.Set`, `heap.Heap`, `rand.Rand`,
  `list.List`, as Go's);
- a module with several error types names the others by subject (`http.HeaderError`,
  `regex.SyntaxError`), and the one for the module as a whole is still `Error`.

The prelude is the exception to the rule, since its names are bare everywhere (`VecError`, `MapError`, `TextError`,
`ArrayError`, `NumberError`, `CaseError`, `ArgumentError` keep their prefix) - and so it must never declare a plain `Error`, which would collide with
every module's own. `tools/stutter_rename.olang` renames the old names in other code (`olang fix` runs it).

## Deprecation

std deprecates by removing, between versions: `olang api OLD NEW std` says what breaks, and `olang fix` carries a rename
or a move in its migration tools. A doc comment paragraph beginning `Deprecated:` (SPEC L4b) is a courtesy before a
removal - `olang doc`, the language server and `olang api` show it, the compiler ignores it - never a state an item
stays in.

## Subfolders

- `prelude/` - the prelude: every file here is loaded before every program, and its types and methods are visible
  without an import. It holds the built-in types' methods, the protocol traits and errors, and the collections - `vec`
  (`Vec`, the growable array), `map`, `text`'s `StringBuilder` and `columns` (`Columns<T>` and `ColumnVec<T>`, a
  record's rows held as one array per field, T7e); every other container is a module above (QZ2). Vec,
  Map, StringBuilder, Set, Deque and Heap hold their storage by value - a copy is one of their own, shared only through
  `&`, an element changed in place with `Ref`/`RefMut` - and std/list's `List` is the one handle (a copy names the
  same list - its `Copy()` shares it, `list.List.FromIter(l.Iter())` builds a list of its own). Every value has a `Copy()` (E31d).
- **Every collection declares `FromIter`** (D19, E19): `fn C<T>.FromIter<I Iterator<T ? E> ? E>(it mut I&) C<T> ? E`,
  so it has a literal (`set.Set<I64>[1, 2]`, a Map's keyed `Map<K, V>[k: v]`) and a comprehension (`deque.Deque<I64>[x
  for x in xs]`) and any walk becomes one (`C.FromIter(it)`); a walk of an array (`ArrayIter`) may reserve its count
  first. One taking more than the iterator (Heap's ordering) has no literal. Its `Str` renders the literal making it,
  its type spelled by the compiler (`$Array<C<T>>(0)` cut to the type), so it reads `set.Set<I64>[...]` outside its module.
  `array`, `text` (`String`), `vec`, `map`, `iterator` (the helpers - `Map`, `Filter` and `ToVec` building a Vec - and the adapters `Take`, `Skip`, `Enumerate`, `Zip`, `Chain`, `TakeWhile`, `SkipWhile`, `StepBy`, `FlatMap`, `Sum`, `Min`/`Max`, `MinBy`/`MaxBy`, and `Partition` into two Vecs, `Scan`, `GroupBy`, `ChunkBy`, `Dedup`, `Unzip`, `Product`, `Last`, `Nth`; `Reversed`, `Cycle`, `LowerBound` and `BinarySearch` for a Vec or any type with `At` and `Len`; an array's `Reversed`, `Windows`, `TakeWhile`/`SkipWhile` views, `Partition`, `Cycle`, `LowerBound`, `BinarySearch` and `ChunkBy` views), `hash`, `number` (the numeric traits,
  the constants `Pi`, `Euler`, `Inf`, `NaN`, and the numbers' methods: every C math function on the floats -
  `x.Sqrt()`, `y.Atan2(x)` - and `Abs`, `Min`, `Max`, `Clamp`, `Pow`, `Sqrt` on the integers), `float`, `complex`, `f8`,
  `axis` (`Axis`, one item of a subscript by axes, `m[0:2, :]`, `m[..., 1]`, handed to a type's `Slice`, E16f),
  `argument` (`ArgumentError`, what a function's check raises where a requirement is false, D17), `enums`
  (`CaseError`, what an enum's `From` and an `as` of another case fail with, T17e, E32), `input` (`Scanln` and `Scan`, the buffer under them and `io.Reader` of descriptor 0), `print` (`Print(x)` and
  `Println(x)`, the two functions reached bare, writing `$x` and ending the program where a write fails, M19d), `display`
  (`Display`, a value's rich rendering - HTML, Markdown, LaTeX, SVG, PNG - and `Displayable`, met by a type declaring
  `Display()`, which the Jupyter kernel shows, B23). Only the prelude may give methods to built-in types (M19d).
  `prelude/tests/` holds the tests of some of its files; they are compiled only in test builds.
- `runtime/` - the runtime as LLVM IR text: `runtime.ll` (arena allocator, chunk pools, regions, worker cache),
  `san.ll` (scope sanitizer, linked only under `-s`), `prof.ll` (the sampling profiler, linked only into an
  `olang profile` build, B20), `dyncall.ll` (calls by name over libffi). The compiler
  fills it in for each build (`compiler/runtime.olang`).

## Tests

Each module has `test { }` blocks.

```
build/olang test std/json.olang          # one module
make test                            # all of std, with the rest of the suite
```
