# olang card for agents

Read this before writing olang. Every `olang` block below is a complete program that compiles with the current compiler.
Build and run: `olang FILE.olang` (or `olang build -quick FILE.olang` for a fast check, `olang test FILE.olang` for its
`test` blocks). Read the rule code in an error (`E15`, `T25b`) and run `olang explain CODE` for the rule.

## Shape of a program

No semicolons, no parentheses around conditions, blocks always have braces (or `:` for one statement). Names of
functions, methods, types and fields are Capitalised or lowerCamel as you like, but the library's are Capitalised
(`Split`, `ParseInt`, `Push`, `Len`). Imports are quoted: `import "std/os"`. `Println`, `Vec`, `Map`, `Array`, `String`,
`I64`, `F64`, `Bool` need no import.

```olang
import "std/os"

type Point struct(x I64, y I64) { x, y }          # `{ x, y }` names which parameters are fields; one left out is only the constructor's. `$p`/`==` use them all
fn (p Point&) Sum() I64 { return p.x + p.y }       # method: receiver first, `&` = borrowed (read-only)
fn (p mut Point&) Move(dx I64) { p.x += dx }       # `mut ...&` = borrowed and writable

fn main() {
    n := 1                          # `:=` declares and infers
    total I64 = 0                   # or write the type: `name Type = value`
    p := Point(1, 2)                # no `new`, no struct literal braces
    p.Move(3)
    total += p.Sum()
    Println("total " + $total + " args " + $os.Args().Len())   # `$x` makes any value text; `+` joins text
    Println($(n + total))           # `$(expr)` for an expression; `$n + $total` would be TEXT "1" + "7"
    if total > 3: Println("big")    # one-statement body after `:`
}
```

## Types, numbers, text

`I8 I16 I32 I64 U8 U16 U32 U64 F32 F64 Bool String`. A number widens implicitly where nothing is lost; narrowing is
written: `I32(big)`, `F64(n)`. Integers wrap, indexing is unchecked, there are no run-time checks you did not write.
Text is `String`; there is **no `"…$x…"` interpolation**: write `"a" + $x + "b"`. `s.Len()`, `s.Split(",")`,
`s.ToUpper()`, `s.ParseInt()` (fails, see errors). `a if cond else b` is the conditional. `x in v` tests membership,
`[x * 2 for x in v]` is a comprehension.

## Ownership and memory (nothing to manage)

There is no `free`, no GC, no `Box`, no lifetimes written by you. Values live in the scope that makes them and are
reclaimed when it closes (or earlier, proved by the compiler). A reference type is `T&` (read-only) or `mut T&`
(writable); `T?&` may be `null`. The compiler checks that a reference never outlives what it names.

- **Returning a reference to a local is fine** (`fn mk() Vec<I64>&`): scopes are inferred. Do not "fix" it Rust-style.
- `a := b` **copies** a value (a Vec, a Map, a struct); `a :~ b` links `a` to `b` without copying (a writable reference
  where `b` may be written). Use `:~` for big values you only read or edit in place; reassign a link with `a ~ c`.
- Passing a collection to a function that changes it: declare the parameter `v mut Vec<I64>&`; the call just writes
  `fill(v, 4)` (no `&v`, no `mut` at the call). Writing through a plain `&` parameter is error T25b and says what to write.
- Unlinking: `n Node?& = null`, test with `if n is null`.

```olang
fn fill(v mut Vec<I64>&, n I64) {
    for i in range n: v.Push(i * i)
}

fn longest(a String&, b String&) String& { return a if a.Len() >= b.Len() else b }

fn mk() Vec<I64>& {                  # returning a reference to a local: allowed
    v := Vec<I64>()
    v.Push(7)
    return v
}

fn main() {
    v := Vec<I64>()
    fill(v, 4)
    w := mk()
    Println(longest("ab", "abc") + " " + $v.Len() + " " + $w[0])
    a Vec<I64>?& = null
    if a is null: Println("none")
}
```

## Errors: no exceptions, no Option, no Result

A function that can fail says so with `?` after its return type, optionally naming error words. A caller must handle
it: `try` passes the error on (the caller then needs `?` too), `catch` handles it. An error word may carry data, `Bad(why String)`:
raise it with `error E.Bad("...")`, read it with `catch E.Bad e { Println(e.why) }`.

```olang
import "std/os"

type RowError error {
    Bad
    Empty
}

fn parse(s String&) I64 ? RowError {          # `? RowError` names the errors; bare `?` infers them
    if s.Len() == 0: error RowError.Empty
    return try s.ParseInt() catch { error RowError.Bad }       # turn one error into another
}

fn sum(path String&) I64 ? os.Error, RowError {
    total I64 = 0
    for line in (try os.ReadFile(path)).Split("\n") {
        total += try parse(line) catch RowError.Empty { continue }   # handle one word, others pass on
    }
    return total
}

fn main() ? os.Error {                          # main may fail too
    try os.WriteFile("/tmp/olang-card.txt", "1\n\n22\n")
    a := try sum("/tmp/olang-card.txt") catch RowError default -1   # a value on error: `default v`; name a whole error type or one word
    Println($a)
}

test "parse" {
    assert (try parse("5")) == 5
}
```

Forgetting `try` is E15 ("this call can fail - write 'try'"); `main` that uses `try` needs `?` (R1d). There is no
`Option<T>`: absence is an error (`try m.Get(k)` fails with `Missing`) or a `T?&` reference that is `null`.

## Enums, `match`, generics, function values

Cases of an enum are written with the enum's name: `Shape.Circle(r)`. `match` is an expression whose arms start with
`case`, and must cover every case.

```olang
type Shape enum {
    Circle(r F64)
    Rect(w F64, h F64)
    Empty
}

fn area(s Shape&) F64 {
    return match s {
        case Shape.Circle(r): 3.14 * r * r
        case Shape.Rect(w, h): w * h
        case _: 0.0
    }
}

fn first<T>(v Vec<T>&) T { return v[0] }                    # generics: <T> after the name, no `impl`
fn twice(f fn&(x I64) I64, v I64) I64 { return f(f(v)) }    # a function type names its parameters

fn main() {
    Println($(area(Shape.Rect(2.0, 3.0))) + " " + $first(Vec<I64>[4, 5]))
    Println($(twice(fn(x I64) I64 { return x + 1 }, 5)))
}
```

## Loops, Vec, Map

`for` is the only loop: `for x in v`, `for i, x in v` (index first), `for i in range n`, `for cond { }`,
`for i := 0, i < n, i++ { }` (commas, not semicolons), `for { }` (forever). `break` and `continue` as usual.

```olang
fn main() ? {                                                  # bare `?`: main may fail with whatever it tries
    v := Vec<I64>[3, 1, 2]
    v.Push(9)
    for i, x in v: Println($i + "=" + $x)
    counts := Map<String, I64>()
    for w in "a b a".Split(" ") {
        counts.Update(w, 0, fn(n I64) I64 { return n + 1 })   # no `counts[w] += 1`; Update(key, start, fn)
    }
    for e in counts: Println(e.Key + " " + $e.Value)          # a Map gives entries (Key, Value) ...
    for i, e in counts: Println($i + " " + e.Key)             # ... and `i, e` gives the slot INDEX, not the key
    Println($(try counts.Get("a")))                           # Get fails with Missing when absent
    Println($(try counts.Get("zzz") catch default 0))
    counts.Put("b", 5)
}
```

## Concurrency

`join { spawn x = f(...)  spawn y = g(...) }` runs the spawned calls in parallel and waits at the closing brace. The
targets (`x`, `y`) are declared before the block. There is no `spawn { ... }` and no thread handle.

```olang
fn work(i I64) I64 { return i * 2 }

fn main() {
    x I64 = 0
    y I64 = 0
    join {
        spawn x = work(1)
        spawn y = work(2)
    }
    Println($(x + y))
}
```

## Habits from other languages that fail here

| You wrote | olang |
|---|---|
| `import std/io` | `import "std/io"` (and only if you use something from it; an unused import is M5a) |
| `let x = 1`, `var x`, `int x = 1` | `x := 1`, or `x I64 = 1` |
| `x = 1;` | no semicolons (L18) |
| `while c { }` | `for c { }` |
| `struct P { x: i64 }`, `impl P { }`, `impl<T>` | `type P struct(x I64)`; methods `fn (p P&) M()`; generics `fn f<T>(...)` |
| `match s { Circle(r) => ... }` | `match s { case Shape.Circle(r): ... }` (enum name required, else S13a "not covered") |
| `"hi {x}"`, `f"hi {x}"`, `"hi ${x}"` | `"hi " + $x` |
| `a, b := 1, 2` and `a, b = f()` | a function can return several values: `fn f() String, I64`; bind with `a, b := f()` |
| `m[k] = v`, `m[k] += 1`, `m.get(k)` | `m.Put(k, v)`, `m.Update(k, 0, fn)`, `try m.Get(k)` (E31: Map has no `[]=`) |
| `for k, v in m` | gives index and entry, not key and value: `for e in m` then `e.Key`, `e.Value` |
| `s.split(",")`, `v.push(1)`, `l.ParseI64()` | capitalised: `Split`, `Push`, `ParseInt` (the compiler suggests near misses) |
| `Vec::new()`, `Vec<T>::new()`, `vec![]` | `Vec<T>()`, `Vec<I64>[1, 2]` |
| `Option<T>`, `Some`, `None`, `Result<T, E>` | `T ? E` return types, `error E.Word`, `T?&` with `null` |
| `&mut x`, `&x`, `*p`, `&mut self` | no address-of or deref: declare `x mut T&`; receivers `fn (s mut S&) M()`; calls pass the value |
| `x.clone()` | assignment `a := b` copies; arrays are copied only by an assignment you wrote |
| `fn(I64) I64` type | `fn&(x I64) I64` (parameters named) |
| `spawn { ... }`, `go f()`, `t := spawn f()` | `join { spawn x = f() }` |
| `try`/`except`, `throw`, `panic` | `error E.Word`, `try`, `catch` (no exceptions) |
| `Box`, `Rc`, `free`, `defer free` | none needed; `defer: stmt` exists for resources (a file closing) |
| fixing a returned local reference | leave it; it compiles and is correct |

## Where to look next

Run `olang build -quick FILE.olang` after every few lines; one error at a time is normal, and the first parse error can hide
later ones. Before reading files or writing a new function in an existing tree, ask `olang graph`: `find WORD...` (what already
exists), `show NAME`, `callers NAME`, `calls NAME`, `outline FILE`,
`impact NAME` before a change, `path A B`, `unused` (B29).
`olang explain CODE` prints the rule; `olang doc std/os.olang` (from the olang checkout, or `olang doc FILE` for your own file) prints a module's API;
`std/README.md` lists the library; `std/prelude/*.olang` holds `Vec`, `Map`, `String` and the other always-available
names; `SPEC.md` is the full reference (about 1 MB; read only the rule you need, found by its code with `olang explain`).
`olang serve mcp` gives an agent `check`, `explain`, `doc`, `format` and `test` as tools.
