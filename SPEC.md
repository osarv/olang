
# olang Language Specification

This is the reference manual for olang: a precise, current-state description of the language.

## Structure

The specification is organized into thirteen numbered sections below, ordered so that each section
only depends on concepts already introduced by earlier ones:

| § | Covers |
|---|---|
| 1 Lexical Structure | Source encoding, comments, tokens, literals, automatic statement termination |
| 2 Types | The type system: primitives, structs, arrays, enum, error, function, and scope types; type identity |
| 3 Declarations | Type, error, variable, and function declarations; scope of names |
| 4 Modules | Files as modules, imports, visibility, cross-module name resolution, re-export |
| 5 Expressions | Operators, precedence, literals as values, calls, member/index access |
| 6 Statements | Control flow: if/for/do/match, assignment, return, assert, unreachable, defer |
| 7 Error Handling | Error sets, the error-union return convention, try/catch |
| 8 Scopes | Scopes, scope tags, reference markers, results, the static scope checker, letting go |
| 9 Constructors and Destructors | Constructor-bearing struct types, bare-pun fields, destructors |
| 10 Compilation Model | Compilation units, the `compile`/`build`/`test`/`run` modes, `main`, the command line, test blocks, process exit, targets |
| 11 External Functions | `extern fn` declarations, linkage, the restricted C-ABI type boundary, and the runtime's own functions |
| 12 Generics | Type parameters on functions and struct types, inference, `match` over a type, monomorphization, instances per array length |
| 13 Compile-time evaluation | What the compiler computes while compiling, what it refuses, constant contexts |

Each rule is named by a letter for its area and a number, `T7`, sometimes with a lowercase letter for a later rule
that refines it, `O25h`. Numbers are given in the order rules are written and are never reused, so a removed rule leaves
a gap and a name always means the same rule. Diagnostics print the name (`error[O25]`) and `olang explain O25` prints
the rule. The letters:

| Letter | Area | Letter | Area |
|---|---|---|---|
| L | lexical structure (§1) | R | error handling (§7) |
| T | types (§2) | O | scopes (§8) |
| D | declarations (§3) | C | constructors and destructors (§9) |
| M | modules (§4) | B | the build: compilation model and command line (§10) |
| E | expressions (§5) | X | external functions (§11) |
| S | statements (§6) | G | generics (§12) |
| P | concurrency (§6.8) | K | compile-time evaluation (§13) |

Cross-references between sections exist only where a rule genuinely cannot be stated without one,
and always name the target section and rule, never an internal implementation detail (a function
name, a struct field).

## Notation

Grammar is given in EBNF:

- `::=` defines a rule.
- `|` separates alternatives.
- `[ x ]` — `x` is optional.
- `{ x }` — zero or more repetitions of `x`.
- `( x y )` — grouping.
- `"literal"` — a literal token spelled exactly as shown.
- `UPPER_CASE` — a lexical token class defined in §1.
- `lower-case-with-hyphens` — a grammar rule defined somewhere in this specification.

Each section's normative rules are numbered `<prefix><n>` (e.g. `L1`, `T4`, `S12`) so other
material — future spec amendments, or implementation comments — can cite a rule precisely. The
prefix is the first letter of the section's topic (Lexical, Types, Declarations, Modules,
Expressions, Statements, Errors, Scopes, Constructors, Compilation, eXternal functions, Generics). A
numbered
rule is never renumbered; a superseded rule is marked superseded in place rather than deleted, so
citations never dangle.

"Implementation-defined" marks behavior that is deliberately not fixed by the language (e.g. exact
struct layout beyond what's stated). "Unspecified" marks behavior no program should depend on.
"Error" (unqualified) always means a compile-time diagnostic that stops compilation; where a rule
produces a run-time failure instead, it says so explicitly (e.g. "run-time panic").

## Status

This specification covers the full language, including the static scope checker and generics. It does not cover a
general borrow checker or a standard library — neither exists in the language. A rule marked *(not yet implemented)*
says what the compiler does instead.

The array rules - lengths known while compiling and fixed storage (§2.3 T7a-T7d, T8, T12, D15a), arrays by value (D9a,
D9b), inline array fields (C2e) and instances per length (§12.7 G29-G31) - are implemented
but for these, each marked where it is stated: a result's inferred length (D8f; a declared function's array result
has a length known only at run time); a constructor taking an array by value (G29; a constructor's
array parameter is taken by reference, D9a); and two sources of a known length (T7c, T7d) - a reference local and a
mutable private global, whose lengths are known only at run time.

## 1. Lexical Structure

### 1.1 Source files

**L1.** A source file is a sequence of 8-bit bytes, read as UTF-8 text. Its tokens - names, keywords, numbers,
operators - are ASCII; any character beyond ASCII (`å`, `€`, `😀`) is written in a comment (L4, L4a) or a string or
character literal (L13, L14, L14a), where its bytes must be **well-formed UTF-8**: each character the shortest sequence
of two to four bytes that encodes it, no surrogate (`D800`-`DFFF`) and nothing above `10FFFF`. A byte there that begins
no such sequence - a lone lead or continuation byte, an overlong form, a surrogate - is a compile-time error, reported
once per comment or literal; a byte that is no text is written in a literal as `\xHH` (L15). Outside a comment and a
literal, a byte that begins no token, whitespace or comment - a non-ASCII character, a control character, a NUL - is a
compile-time error, reported once for a run of such bytes and then passed over, so the rest of the file is read as
though it were not there. The file ends where its bytes do: a NUL byte inside it is one more byte, never its end.
Checking the text costs nothing at run time: a literal is the bytes written (L14), and `Len` counts bytes.

**L2.** A source file's name conventionally ends in `.olang`. A file is the unit of tokenization,
parsing, and (per §4) the unit of module identity.

### 1.2 Whitespace and comments

**L3.** Space (`' '`) and tab (`'\t'`) are insignificant except as token separators. A carriage return is not
whitespace: a line ends at a newline alone, and a file with CR-LF line endings is a compile-time error (reported once per
file).

**L4.** A line comment begins with a single `#` and runs to the end of the line (exclusive of the newline), or of the
file. It is treated as whitespace, except that it counts as a newline for the purpose of L18 (automatic statement
termination).

**L4a.** `##` opens a **block comment**, which runs to the next `##` (block comments do not nest). It is treated as
whitespace, and as a newline for L18 exactly when it spans one - so `x := 1 ## note ## + 2` is one statement. A block
comment never closed is a compile-time error. Within a line comment, `##` is only text.

**L4b.** A **doc comment** is documentation, and means nothing to the program: the line comments on the lines
directly above a declaration, each line holding only its comment and no blank line between them and the declaration -
a top-level declaration, a struct's field, an enum's case, an error type's word or a trait's method. A field, a case, a
word or a global with no comment above it takes the line comment that ends its own line instead. A comment line whose
`#` stands in the column of a line comment ending the line above it continues that comment, and is no doc comment of
what follows. A module's documentation is the comment lines that begin its file - after a first line beginning `#!` -
when they are no declaration's. The text is each line with its `#` and one space after it removed; a line holding `#`
alone is a paragraph break. A block comment (L4a) is never documentation. `doc` prints it (B14) and `serve lsp` shows it
(B15). A paragraph of a doc comment beginning `Deprecated:` marks its declaration **deprecated**: a convention for tools
alone - the checker, the diagnostics (all of them errors, B11), the builds and the evaluator give it no meaning. `doc`
marks the item (B14), `serve lsp` hovers its note, tags its completion and hints at its uses (B15), `serve mcp`'s `doc` shows what
`doc` shows (B16), and `api` lists an item newly marked (B21). The usual way to deprecate is to remove between versions.

**L5.** A newline (`'\n'`) is otherwise insignificant except for L18.

### 1.3 Identifiers

**L6.** `identifier ::= ( letter | "_" ) { letter | digit | "_" }`, where `letter` is `A`–`Z` or
`a`–`z` and `digit` is `0`–`9`.

**L7.** An identifier that exactly matches a keyword (L9) is not a valid identifier.

**L8.** Identifiers are case-sensitive. An identifier's first character's case is meaningful beyond
spelling: see §4.3 (visibility).

### 1.4 Keywords

**L9.** The following words are reserved and may not be used as identifiers:

```
if        else    try     catch   return  assert  noreturn
for       do      in      range   match   case    break   continue
as        is
and       or      not     xor
type      struct  enum    fn      error   mut     extends
trait     spawn   join    defer   errdefer yield   become
import    test    destruct embed  comptime
unreachable
extern    default
any       unique  immut   packed  commutes
returns   noalloc noblock nospawn norecurse noextern pure
keeps     borrows noborrow weak
```

`true` and `false` are not keywords; they are the two spellings of `BOOL_LIT` (L11). `null` is not a
keyword either, for the same reason: it is `NULL_LIT` (L11a).

**L9a (a method's or a field's name).** A method is reached only through its receiver (M19), so where a method's name is
written - after the receiver clause of its declaration, and after `.` where `(` follows - nothing else can stand, and
any of the words above is a method's name there: `fn (w mut World&) spawn() I32`, `w.spawn()`, `p.test(tok)`.

A field may be named by a word above that is a whole statement by itself - `break`, `continue`, `unreachable`,
after which nothing can follow on its line - or that begins no statement and no value: `in`,
`as`, `and`, `or`, `xor`, `range`, `case`, `type`, `struct`, `enum`, `trait`, `extends`, `import`,
`test`, `extern`, `default`, and the words `any`, `unique`, `immut`, `packed`, `commutes`, `returns`, `noalloc`,
`noblock`, `nospawn`, `norecurse`, `noextern`, `pure`, `keeps`, `borrows`, `noborrow`, `weak`, `is` (each stands only in the
one place its rule gives it: `any` before a type's name where a type is written, `weak` before a reference type (T2d), `immut`, `unique` and `packed` before a type
declaration's body, `commutes` after an operator method's result, the others after a function type's signature). It is declared with its type or `:=` (`break I64 = 0`, `in Bool`, `type := Kind.A`), never
as a pun, and is reached only after `.` (`s.break`, `s.break++`) - a word after `.` is always a member's name, and a line
ending in one ends its statement there. In its constructor's body such a field is no name: it is set by its initializer,
and a later statement reading it by the word alone is a compile-time error (a constructor's other fields are its locals,
C2a). Anywhere else - a parameter, a local, a function, a type - the words stay reserved.

**L9b** and **L9c** are removed (the numbers are not reused): the words they named are reserved everywhere now (L9), and
a local, parameter, function, type or global may not be named by one (L7).

### 1.5 Literals

**L10.** `INT_LIT ::= decimal-int | hex-int | bin-int`, where
`decimal-int ::= digit { digit-sep digit }`. No unary minus is
part of the literal itself (negation is the unary `-` operator, §5). An `INT_LIT`'s own type follows its
written value: `I64`, and `U64` for a decimal value above `I64`'s maximum (T6a). A larger one, up to `U128`'s maximum,
`340282366920938463463374607431768211455`, has no type of its own: it adapts to a type wide enough for it (T6, T4a). A
decimal literal beyond `U128`'s maximum is a compile-time error - it is never saturated or wrapped - and so is a
hexadecimal or binary one needing more than 128 bits.

**L10a.** `hex-int ::= ( "0x" | "0X" ) hex-digit { digit-sep hex-digit }`, where `hex-digit` is `0`-`9`,
`a`-`f` or `A`-`F`. At least one digit is required, so `0x` alone is an error. A hexadecimal literal
denotes a **bit pattern** of at most 128 bits. One needing more than 64 bits is worth its bits read unsigned wherever it
adapts (`x U128 = 0xFFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF_FFFF` is `U128`'s maximum), and fits a signed type only where
that value does. One of at most 64 bits has two readings. Adapting to an unsigned type (T6) it is worth those bits read unsigned, so
it fits any unsigned type wide enough to hold the pattern - `x U64 = 0x9E3779B97F4A7C15`, `0xFFFFFFFFFFFFFFFF` as
`U64`'s maximum; everywhere else it is worth its `I64` reading, so the full width of `I64` is writable:
`0xFFFFFFFFFFFFFFFF` is `-1` in an `I64` and does not fit an `I32`. A literal-only expression (E4a) built from such
literals is computed from the same reading: `u U64 = 0xFF00000000000000 | 0xFF` holds the unsigned value, `i I64 = ...`
the signed one.

A leading `0` on a decimal literal is **not** an octal prefix — `07` is seven. C's bare-`0` octal is
widely held to be a mistake, and there is no octal syntax at all.

**L10c.** `bin-int ::= ( "0b" | "0B" ) bin-digit { digit-sep bin-digit }`, where `bin-digit` is `0` or
`1`. At least one digit is required. A binary literal is a bit pattern exactly as a hexadecimal one is (L10a).

A character that is a digit or a letter immediately after a `0x` or `0b` literal's digits is an error,
rather than the start of the next token: `0b12` is a mistake in the literal, not a binary `1` beside a
stray `2`.

**L10b.** `digit-sep ::= [ "_" ]` — a `_` inside a numeric literal is a **separator with no meaning**,
removed before the value is read, so `1_000_000`, `0xFF_FF`, `0b1010_1010`, `1_000.5` and `1e1_0` are all
ordinary literals. The rule is that a `_` **stands between two digits** of the same base: one is needed after it,
which is what makes `1_`, `1_.5`, `1_e5` and `1__0` errors, and one before it, which is what makes `0x_FF`, `0b_1` and
`1e_5` errors. Before a decimal literal a leading `_` is a letter, so `_1` is an identifier and never reaches the
number path at all.

**L11.** `BOOL_LIT ::= "true" | "false"` — of type `Bool`.

**L11a.** `NULL_LIT ::= "null"` — the absent reference. It has no type of its own and adapts to whichever
nullable type it is used against; see §2.1 T2a.

**L12.** `FLOAT_LIT ::= digit { digit } [ "." digit { digit } ] exponent
| digit { digit } "." digit { digit } [ exponent ]` — at least one digit is required on *both* sides of
the `.`; there is no leading-dot (`.5`) or trailing-dot (`5.`) form, and no more than one `.`. A `.` followed by a
letter or `_` is not part of a number at all - `7.Hash()` is the integer literal `7`, a member access and a call
(on `I64`, the literal's own type: E13c), and `2.5.Fixed(1)` is the float `2.5` and a call.

**L12a.** `exponent ::= ( "e" | "E" ) [ "+" | "-" ] digit { digit }`. An exponent makes the literal a
float whether or not a `.` appeared, so `1e3` is a float literal and equals `1000.0`. The exponent is
recognized only when the whole of it is present: `1e` is an `INT_LIT` followed by an identifier, exactly
as it was before exponents existed, so no program changes meaning. A `FLOAT_LIT`'s own type is `F64` (T6a); written
against another float type, it adapts to that type (T6).

**L12b.** A `FLOAT_LIT` denotes the `F64` nearest its decimal value. One beyond `F64`'s range, whose nearest `F64` would
be an infinity (`1e400`), is a compile-time error: no literal is an infinity. One too small for `F64`'s range denotes
zero or a subnormal, and is valid.

**L13.** `CHAR_LIT ::= "'" char-content "'"`, where `char-content` is exactly one of:
- any single ASCII byte other than `'`, `\`, or newline (including `"`, which needs no escaping here), or
- an escape sequence (L15): `\n`, `\t`, `\r`, `\0` (a zero byte), `\\`, `\'`, `\xHH`, or `\u{H}` for a code point below
  `0x80` - a character literal holds one byte.

A character beyond ASCII (`'å'`) is several bytes of UTF-8 and no `Char` (T29h): it is a compile-time error naming
this, and the character is written as text, `"å"`.

A `CHAR_LIT` is of type `Char` (T29h). An empty (`''`), unterminated, or newline-containing `CHAR_LIT` is
a compile-time error. A character or string literal never extends past its line: a newline - after a `\` too - stops
it there, unterminated, and that line's end then ends the statement as any other does (L18).

**L14.** `STR_LIT ::= '"' { str-content } '"' | RAW_LIT`, where each `str-content` element is:
- any single byte other than `"`, `\`, or newline (including `'`, which needs no escaping here), or
- an escape sequence (L15): `\n`, `\t`, `\r`, `\0` (a zero byte), `\\`, `\"`, `\xHH`, or `\u{H...}`.

A `STR_LIT` is text (T29c) whose length, `N`, the number of bytes after escape processing, is known while
compiling (T7c). A character beyond ASCII written in it (L1) is its UTF-8 bytes, as `\u{...}` would write it:
`"på" == "p\u{E5}"`, and `"på".Len()` is 3. A `STR_LIT` is not implicitly nul-terminated; `N` reflects exactly its own content. An unterminated or
newline-containing `STR_LIT` is a compile-time error.

**L14a (raw text).** `RAW_LIT ::= '"""' { byte } '"""'` is text written as it stands: no escapes - a `\` is a `\` - and
it ends at the first `"""` after its opening one (text holding `"""` is written as an ordinary `STR_LIT`). On one line,
`"""C:\dir\"""` is the bytes between the quotes. Across lines, the opening `"""` ends its line and the closing `"""`
stands on a line of its own, after nothing but spaces and tabs - its **indentation**. The text is the lines between,
each with that indentation removed, joined by line breaks: the line break after the opening `"""` and the one before
the closing `"""` are not part of it. A line between that is not blank must begin with the closing line's indentation,
exactly; one indented less, a character after the opening `"""` on its line, or a closing `"""` with anything before it
on its line, is a compile-time error. A blank line holds nothing (its whitespace is not part of the text).

```
usage := """
    olang build FILE
        builds FILE
    """                         # "olang build FILE\n    builds FILE"
```

A `RAW_LIT` is one token, a `STR_LIT` in every other respect: it joins with other text (E11b), and a line break inside
it ends no statement (L18).

**L15.** The escapes are `\n`, `\t`, `\r`, `\0`, `\\`, `\'` (in a `CHAR_LIT`), `\"` (in a `STR_LIT`), and two that
name a byte or a character by number:
- `\xHH` - the byte of the two hexadecimal digits `HH` (`\x41` is `A`, `\xFF` the byte 255);
- `\u{H...}` - the Unicode code point of one to six hexadecimal digits, written as its UTF-8 bytes (`\u{1F600}` is four
  bytes, `\u{E9}` two); a surrogate (`D800`-`DFFF`) or a value above `10FFFF` is a compile-time error. In a `CHAR_LIT`
  only a code point below `0x80` - one byte - may be written.

Hexadecimal digits are `0-9`, `a-f` and `A-F`. No other escape sequences exist: `\` followed by anything else, `\x`
not followed by two hexadecimal digits, and `\u` not followed by `{`, one to six hexadecimal digits and `}`, are
compile-time errors.

### 1.6 Operators and punctuation

**L16.** The following are single tokens (maximal munch: the tokenizer always consumes the longest
valid token starting at the current position):

```
+  -  *  **  /  %  ,  .  ?  =  :=  :~
+=  -=  *=  **=  /=  %=  <<=  >>=  &=  |=  ^=
++  --  !
==  !=
<  <=  >  >=
&  |  ^  ~  <<  >>  @
(  )  [  ]  {  }
```

`@` is the matrix product's operator (E31's `MatMul`) between two operands.

`and`, `or` and `xor` (keywords, L9) are the boolean and/or/exclusive-or operators, and `not` is boolean negation
(E7a); `&`, `|`, `^`, `~`, `<<`, `>>` are the bitwise operators - `~` in prefix position; after an operand, at the head
of a statement, it links a reference (S4f), and `:~` declares one. `is` and `is not` ask whether two references name
one object (E10d), and `is null` / `is not null` is the null test (E10c). The logic words have no compound assignment. There is no ternary conditional operator, no null/optional-coalescing operator,
and no `;`.

### 1.7 Automatic statement termination

**L17.** olang has no statement-terminating character. A statement's end is instead recognized
either by an explicit grammar construct (some statements end in a token the grammar itself
requires, e.g. a block's closing `}`) or by an implicit end-of-statement, synthesized by the
tokenizer under L18.

**L18.** Immediately after producing a token whose type is one of:

```
IDEN, INT_LIT, FLOAT_LIT, CHAR_LIT, STR_LIT, BOOL_LIT, NULL_LIT,
++, --, !, ), ], return, error, break, continue, unreachable
```

if the next non-whitespace input is a newline or a comment (L4), the tokenizer synthesizes an
implicit end-of-statement token before continuing - inside brackets too, where it separates a list's items (L18a). This
token has no literal spelling; it exists
only in the token stream produced by the tokenizer, and appears in the grammar as `STMNT_END`
wherever a rule below requires it. It stands at the end of the line it ends - just past that line's last token - and
a diagnostic about one names that line, as "end of line". There is no `;`: one written as C writes it is a compile-time
error, which - after one of the tokens above - also ends the statement, so what follows it on the line is read as the
next statement and not reported again.

**L18a (the listing rule).** The items of a list are separated by a comma where they stand on one line and by the
line break where they stand on different lines - every list in the language: a function's parameters, results and
arguments, an index's arguments, an array literal's items, a type parameter or type argument list, an error set and a
catch clause's items (§7), a `case`'s alternatives and a payload pattern's positions (§6.4), an enum's cases (T17), an
error type's words (T19) and a constructor's fields (C2). In the grammar `list(X)` stands for this:

```
list(X)  ::= [ X { sep X } [ line-sep ] ]
sep      ::= "," | line-sep
line-sep ::= STMNT_END | (a line break after an item ending in "}", ">" or a bare "&" - L20a)
```

A line break separates exactly where it would end a statement (L18), so a line ending in an operator continues its item
on the next line, and a line ending in a name, a literal or a closing bracket ends it. A comma is never the last token on
its line: one that is is a compile-time error - reported once, and then read as the line break it stands before. A list
running over several lines may end with a line break before its closing bracket; a comma there, on the bracket's own
line (`Array<I32>[1, 2,]`), is a compile-time error.

```
xs := Array<I32>[
    1, 2, 3
    4, 5, 6
]
total := add(first
             second)
ok := assertAll(a +
                b)               # a line ending in an operator continues the item
line := ("n=" $n
         " of " $total)          # a parenthesized expression is one item, not a list
```

A parenthesized expression (`( expr )`, E1) holds one item and no list, and so does a comprehension (E27): inside them
a line break separates nothing, so an expression - a text join (E11b), a conditional (E28), a chain of operators - may
run over several lines there. A block opened inside brackets (a lambda's body, a `match` used as a value) holds
statements again until its `}`, and a `}` closes every bracket left open inside its block. A declaration starting a
line - `type`, `test`, `import`, `extern`, or `fn` followed by a name - ends a bracket still open from before it
outside any block, so a missing `)` is one error and not one per declaration after it.

**L18b (a line beginning with `if`).** Outside brackets, an `if` that begins a line begins a statement: it never
continues a conditional expression (E28) on the line before, even where nothing ends that line's statement - after a
`}` closing a lambda's body or a `match` value, which synthesizes no end (L18). A conditional runs over several lines
only inside a parenthesized expression (L18a):

```
f := fn() I32 { return 1 }
if ready { start() }          # a statement of its own, never "f := (fn ... if ready else ...)"
x := (small
      if n < 10 else big)     # inside parentheses a line may begin with "if"
```

**L18c (grouping an item).** Where an item of a list would hold a comma at its own top level - a function type, or a
lambda, with several results or several error items - the item is written in parentheses, whole:

```
m Map<String&, (fn&(x I64) I64, I64 ? io.Error, ParseError)>
fn apply(f (fn&(x I64) I64, I64), n I64) I64
total := apply((fn(x I64) I64, I64 { return x, x + 1 }), 3)
fn adder() (fn&(x I64) I64, I64)                         # one result, a function of two
```

Written as an item without them, a function type or a lambda takes one result and one error item, and a `,` after
it separates the list it stands in: `Map<K, fn&(x I64) I64, I64>` is three type arguments. The lists are those of L18a;
a function type or a lambda anywhere else - a field's, a local's or a global's type, a lambda written as a statement's
value - takes its results and error items as a declaration does, comma by comma (`g fn&(x I64) I64, I64 ? A, B = h`).
A type is parenthesized nowhere else: parentheses around a type that is no function type holding such a comma are a
compile-time error, with one exception - a function type with no error set of its own, written as a declaration's or a
function type's result before that signature's `?`, is parenthesized so the `?` is not read as its own: `fn f()
(fn&() I64) ? E` returns an infallible function and may fail with `E`, where `fn f() fn&() I64 ? E` returns a function
failing with `E`. Inside the parentheses the item is no item of the list: its commas are its own. A parenthesized
expression (E1) groups as it always does, so a lambda is grouped by one.

**L19.** Consequently, outside a parenthesized expression (L18a), an operator or continuation that is meant to extend
an expression onto the next line must appear at the *end* of the first line, not the start of the next - in a list as
in a statement:

```
x := 1 +
     2        # valid: '+' ends the line, no STMNT_END is synthesized after it
x := 1
     + 2      # invalid: the first line ends in INT_LIT, so a STMNT_END is synthesized
              # after "1", making "+ 2" the start of a new, invalid statement
```

**L20.** Wherever the grammar writes `STMNT_END`, a statement is also accepted as ended when the very
next token is a `}` — the one that closes the enclosing block or body. L18 synthesizes nothing there
(no newline precedes it), and nothing but the block's end can follow a statement inside a block, so
this can never absorb a token a longer parse would have wanted. It is what makes a whole block
writable on one line:

```
fn g(a I32) I32 { return a }
type Point struct(x I32) { x }
if n > 3 { n = 3 }
```

**L20a.** Three further, narrower positions accept a statement's end with no `STMNT_END` token at all,
because the grammar never expects one there and L18 never produces one there either:
- immediately after a `}` that closes a block, or a constructor, enum or error body;
- immediately after the `&` of a bare reference marker (§8),
  when that `&` is the last token of an otherwise-complete statement. (An `&` used as the bitwise-and
  operator can never be the last token of a complete statement, since a binary operator is always
  followed by an operand; the two are therefore never ambiguous in this position. A marker naming a
  variable (`&x`) ends in an identifier, which does trigger a synthesized `STMNT_END` under L18, so this
  exception concerns the bare form only.);
- immediately after the `>` closing a type's argument list that ends a declaration with no initializer
  (`q Pair<I32, I64>`). A `>` used as "greater than" is always followed by its right operand, so it is never a
  complete statement's last token.

Each of the last two applies only where its token is the last on its line (or of the file): a token after it
on the same line continues the statement, so `s Array<I32>(4)` is a syntax error at the `(`, not a declaration
followed by a parenthesized expression.

**L21.** Every construct that nests - a parenthesized or otherwise nested expression, a block, a `not`, each operator
of a chain such as `a + b + c` applied to what the operators before it built - adds a level, and a program nested more
than 20,000 levels deep is a compile-time error, reported once where the limit is passed.

## 2. Types

### 2.1 Kinds of types

**T1.** Every olang type is exactly one of: a primitive type (§2.2), an array type (§2.3), a struct
type (§2.4), an enum type (§2.5), an error type (§2.6), or a function type (§2.7). A trait (§2.11) is
declared like a type but is only ever a constraint. A scope
(§2.8) is not among them — it is not a type at all. There is no `void`/unit type available to user
code; a function either declares a success type or declares none (see §3.4).

**T2.** A type expression — anywhere a type is written (a variable's declared type, a field's type,
a parameter's type, a return type, an array's element type) — is one of:

```
type-expr ::= [ "weak" ] [ "mut" ] ( enum-body | struct-body | trait-body | func-type | c-func-type | type-ref | any-ref )
                                           ("weak" only before a type-ref with the marker "?&", T2d)
func-type ::= "fn" reference-marker func-sig { promise }   (T21, T21c; bare - "fn" func-sig - only as a type declaration's base, T21b)
c-func-type ::= "extern" "fn" reference-marker func-sig   (X13a: a C function pointer)
```

A leading `mut` makes a reference type writable (T25b); it is valid on a reference-shaped type and on a type
variable (which then stands for a writable reference when bound to one). Written at the top of a **global**, it also
makes the global assignable (D11); everywhere else it says nothing about a binding.

`enum-body`, `struct-body`, `trait-body`, and `func-type` are anonymous type *shapes*,
constructible inline anywhere a type expression is expected (§2.4, §2.5, §2.7, §2.11). `type-ref`
(§2.9) names an existing primitive, or a previously declared struct, enum, error, or (in a constraint) trait,
with optional type arguments (G8) and a reference marker. A type variable (§12.1 G1), introduced by a type parameter list
or a method's receiver, is written as its bare name, a `type-ref` (G8b).

**T2a (`null`).** `null` is a literal denoting the **absent reference**. It has no type of its own: like a
numeric literal (T6), it adapts to whatever type it is used against, and the types it may adapt to are
exactly the **nullable** ones — a reference marked `?&` (T2c), an array's included (`String?&`), and a function type
marked `?&` (`fn?&(...)`, T21). Used against any other type - a reference or a function type marked `&` without `?`
included - it is a compile-time error naming the nullable form (`Node?&`, `fn?&(e Event)`); used against an array
written `&` or held by value, it is one naming the empty array and the nullable form (`""`, `Array<T>(0)`, T2c).

**T2c (nullable references).** A reference marker is `&` or `?&` (T24): `Node&` is never null, `Node?&` may be -
`mut Node?&`, `List<Node?&>`, `Array<Node?&>&`. The two are different types of one representation: a
`T&` fits wherever a `T?&` is wanted (E12), and a `T?&` fits a `T&` only where it is known not to be null - narrowed
by a test (S8e), or unwrapped by `x!` (E35), which ends the program on a null. Through a `T?&` nothing is read or written
- no field, element, slice, method call or `Len()` - and it is not passed for a `T&` parameter, until it is known not to be
null; `==` (`is null` among them, E10c), assignment and passing it on as a `T?&` need nothing. So a `T?&` meets no trait (G19): bound to a
type variable a trait constrains (`Map<String?&, V>`, whose key must be `Hashable`), it is a compile-time error at that
binding naming the type that is never null. `x is null` and `x is not null` on a
reference that is never null are compile-time errors (always false, always true). Where `null` and a `T&` meet - the
values of a conditional or a match (E28, S12b), a `catch default null` beside a call giving `T&` (R11) - the result is
`T?&`. A function value follows the same rules where its type is written `fn?&(...)`, and is never null where it is
written `fn&(...)` (T21). A type whose zero value would hold a reference or a function value never null - an enum whose
first case carries one, a struct whose constructor has no value for one - has no zero value (D13c).

**An array may be null only where its type says so.** An array written `&` - and an array held by value - is never
null: its zero value is the empty array. One written `?&` - `Array<T>?&`, `String?&`, `Array<Node&>?&` - may be absent,
and its null is not the empty array: `x is null` is false of an empty one, a null renders as `null` and an empty one as
`""` or `Array<I64>[]` (E11a), and a null equals only a null (E10). It follows every rule of a `T?&` above: nothing is read
through it - no element, slice, `Len()` or method - until it is known not to be null (S8e, or `x!`, E35). Its **zero
value is null**, as every `?&`'s is (D13): a declaration with no value starts as null - a local, a global, a field, a
constructor parameter's zero, each element of an `Array<T>(n)` with no fill (written there, since null is not its
all-zero bits) - where an array written `&`, and one held by value, starts empty. `null` given for an array written `&` is a compile-time error naming its empty array
(`""` for a `String`, `Array<T>(0)` otherwise) and `?&`, and `x is null` / `x is not null` on one is an error naming
`x.Len() == 0` / `x.Len() > 0` and `?&`.

Its representation is **all-zero bits**, at every nullable type but an array. For a single-pointer type that is the null
pointer; for a function value the pair of words zeroed. An array's all-zero bits are its zero value, the empty array
`{ 0, null }` — `Len()` (E23) of it is `0` and it reads as genuinely empty - so a null array is the length `-1` with no
storage, `{ -1, null }`, which `x is null` tests; a null array, text included, renders `null` wherever it stands, an
element of another's rendering too (E11a).

`null` carries **no scope** (§8): there is nothing for it to outlive, so it flows into a target of any
scope without a containment check. Whether a reference holds none is asked with `p is null` (E10c). A null equals
only a null (E10).

**T2b (memory safety).** A reference is null only where its type says it may be (T2c), and the compiler holds every
read through one to a test (S8e) - of a field path, too, ended by any call after it (S8d). Reading or writing a field or element through a null reference **traps**: the program ends there with the platform's fault signal (`SIGSEGV`), as when a stack overflows -
writing `os.OnCrash`'s message first if one is set (std/os) - and nothing after the access runs. It costs nothing
per access: null is the all-zero representation and the lowest addresses are never mapped, so the access itself
faults, and the compiler never assumes that a reference it sees read through is not null, so it never deletes or
moves code on that assumption. A field further into a struct than the unmapped range reaches (64KB on Linux) is
not covered, and reading it through null is undefined as an index out of range is (E16e); an element of a null
array is out of range already, its length being 0. While compiling (K1) and under the evaluator (§10 B3e), a read through
null is reported where it is written. This is the cost of `null`: §8 continues to guarantee that a reference
never outlives what it points at, and no longer guarantees that it points at anything. A weak place (T2d) also reads
`null` once no owning place holds its referent (O8e), with no store to it: read it into a local and test that (S8e).

**T2d (weak references).** A reference type written with `weak` before it - `weak Node?&`, `weak mut Node?&` - is a
**weak reference**, written only where a value is stored: a struct's field (C2a), a payload field of an enum case, a
global, or an element or type argument a type stores (`Array<weak Node?&>`, `Vec<weak Node?&>`, `Map<String, weak mut
Node?&>`) - at any depth of a type argument, wherever the type it is an argument of is written. A place of that type is
a **weak place**: it holds its referent without keeping it - it is no owning place (O8e). Reading it gives an ordinary
`T?&`: the referent while some owning place holds it, `null` from the moment none does (O8e) - narrowed by a test of a
local (S8e)
as any other - a weak field is no field path that narrows (S8d), its referent let go with no call or store to it; while compiling, a read that would give `null` is not evaluated (K1). In
everything else it is a `T?&`: it is given any `T&` or `T?&`, compared by `==` (E10), rendered by `$`, its permission
the reference's (T25b). The referent's type becomes generational (T13d). Compile-time errors: `weak` before a reference
that is never null (`weak Node&`) or before no reference, naming `?&`; on a local, a parameter, a receiver, a result or
a function type's parameter or result, naming the ordinary reference; before an array, a function type, an `any`, an
extern type (X10) or anything else that is no struct or enum; a weak place given a **new instance** - a constructor
called right there (`n.prev = Node(0)`, a field's `prev weak Node?& = Node(0)`) - which nothing owning would hold, so the
place would read `null` at once (store it into an owning place first); and a weak reference to a type that **no owning
place of the program holds** - no field, payload or global holding it other than weakly, and no element or type
argument holding it by an ordinary reference, in any module - said at the first weak reference to it, as it is judged
over the whole program. A weak reference to a type variable (`weak T?&` in a generic) is judged per instance.

**T3.** An anonymous struct or enum shape (written inline rather than through a `type` declaration)
is a valid type, but has no name and so can never be the target of constructor-call or enum-value
construction syntax (both require a named type — see §9,
§5.7). A variable declared with such a type can therefore never be given a value directly; this is
legal but useless, and exists only because the grammar constructing a named type's body
(`type Name struct { ... }`) is the same grammar as any other struct-body type expression.

### 2.2 Primitive types

**T4.** The primitive types are:

| Name | Description |
|---|---|
| `Bool` | boolean, `true` or `false` |
| `I1` to `I128` | signed (two's complement) integers of that many bits: `I8`, `I16`, `I32`, `I64` and every width between 1 and 128 (T4a) |
| `U1` to `U128` | unsigned integers of that many bits, `U8`, `U16`, `U32`, `U64` among them |
| `F16` | 16-bit IEEE 754 floating point (binary16) |
| `BF16` | 16-bit "brain" floating point: `F32`'s exponent range with 8 bits of precision |
| `F32`, `F64` | 32- and 64-bit IEEE 754 floating point |

A primitive's name is the language's own: declaring a type of that name is a compile-time error, as for `Array` (T7).

**T4a (integers of any width).** `I` or `U` followed by a width from 1 to 128, written with no leading zero, names the
signed or unsigned integer type of that many bits - `I1`, `U7`, `I24`, `U63`, `I65`, `U128`; `I0`, `I129` and `I08`
name nothing. The eight of 8, 16, 32 and 64 bits are ordinary members of the family, and every integer rule holds at
every width: arithmetic wraps modulo 2^w (E6c), `I1`'s values are -1 and 0, the T6b lattice widens one width into
another (`U7` into `I8`, `I24` into `I65`), a literal adapts where its value fits (T6), `T.Max` and `T.Min` (E36),
`std/arith` and `x.Narrow<T>()` (E26b), `$` (E11a), the supplied `Hash` (E10b), `Format`, `T.Parse` and E37's bit
operations, and the `Integer` trait (T35c). A value is held in the bytes its width needs, rounded up to 1, 2, 4, 8 or
16 (as LLVM lays `iN` out and C a `_BitInt`): a `U12` takes two bytes, an `I24` four, an `I65` sixteen, aligned to its
size; packing bits closer is a declared layout's work, not a type's. The compiler computes every width exactly, at
compile time (K1) as at run time - a division of more than 64 bits through the C library's 128-bit routines, which every
program links. Three operations stay with the widths the machine has: an atomic operation (P9) takes 8, 16, 32 or 64
bits; `ByteSwap` (E37) a width of whole bytes; and only the eight cross the C boundary (X2), C having no other.

**T5.** The `I` and `U` types are the integer types, the `I` ones signed and the `U` ones unsigned; `F16`, `BF16`,
`F32` and `F64` are the float types; together they are the numeric types. `Bool` is not numeric. An unsigned type's
arithmetic wraps modulo 2^w (E6c), and its division, remainder, ordering, right shift and conversions treat its value
as unsigned. `F16` and `BF16` round every result to their own precision, as the hardware does; where the target has
no instructions for them the arithmetic is carried out in `F32` and rounded back, with the same result. A float's bit
pattern is read and written as an unsigned integer of its width (E33). A literal holds at most 128 bits (L10):
`x U128 = 340282366920938463463374607431768211455` and `x I128 = 1 << 100` are written as they are (E4a), and one past
64 bits adapts only to a type wide enough for it, having no type of its own (T6a).

**T6.** There is no implicit conversion between any two distinct types except the two T6b states - a number
widening within its family, and a declared type flowing into its base - and the adaptation of a literal. A
**numeric literal** (§5.1
E4 — a token literal, or one negated
by a single leading unary `-`, §5.2 E11) is the one exception: it implicitly **adapts** to whatever
numeric type it is used against, wherever that type would otherwise have to match exactly - an
assignability context (§5.3 E12: a var-decl initializer, an assignment, an argument, a returned
value), a `case` value (S13), or a binary operator requiring both operands to be the same type (§5.2 E6, E8, E9,
E10) - **provided the value written is representable in that type**. An integer literal is representable in any
integer type whose range contains its value (`U8` is unsigned, 0-255; T4) and in any float type it does not
overflow; a float literal is representable only in a float type, and only in one it does not overflow. A value
**overflows** a float type when, rounded to that type as a conversion rounds it (to nearest, ties to even, T5), it
would be an infinity: `F32`'s largest finite value is about 3.4028e38, `BF16`'s about 3.3895e38 and `F16`'s 65504,
so `f F32 = 1e39`, `b BF16 = 3.4e38` and an `F16` parameter given `70000` are compile-time errors, while `65519.99`
rounds to `F16`'s 65504 and fits. A value too small for the type rounds to zero or a subnormal, and fits.
Adaptation is therefore never a silent truncation or overflow, and never turns a float literal into an integer - but
it is not restricted to widening either: `x U8 = 65` and `b == 'a'` are as valid as `n I64 = 1`, because the literal
has no representation of its own yet and the value written fits. A **literal-only expression** (E4a) adapts exactly
as the one literal holding its value would. Where both operands of a same-type-requiring binary operator are literals
(or literal-only expressions) of differing numeric types, the narrower adapts to the wider (`Char` < `I64` < `U64` <
`F64`, the types T6a gives them), subject to the same representability rule - so beside a `U64` literal an `I64` one
adapts to `U64` where it is not negative (`18446744073709551615 & 7` is `U64` arithmetic), and a negative one does not
fit, which is an error. Beside an operand whose type cannot
represent its value, a literal does not adapt: the two meet at the literal's own type (E6d). A non-literal value of a
different numeric type requires an **explicit** conversion (§5.11 E26) unless T6b lets it flow.

**T6b (numbers flow toward their base).** A number flows implicitly into a type that holds every value of its own,
so nothing is lost: into a wider type of the same signedness (`I8` → `I16` → `I32` → `I64`, `U8` → `U16` → `U32` →
`U64`), an unsigned one into a strictly wider signed one (`U8` → `I16`, `U16` → `I32`, `U32` → `I64`), and a float
into a wider float (`F16` → `F32`, `BF16` → `F32`, `F32` → `F64`; `F16` and `BF16` each keep something the other
loses, so neither flows into the other). Integers and floats never flow into each other. A declared type over a
numeric type (T29) flows into that type and on from it. Nothing flows
the other way: an `I64` into an `I32`, an `I32` into a `U32` or a `F64`, and an `I32` into a declared `Meters` are
each written as a conversion (E26, or the declared type's own, T29/T29d).
Where a value flows, it is converted at that point - sign-extended, zero-extended for `U8`, or extended to the
wider float - wherever a value fits a target (E12: an initializer, an assignment, an argument, a returned value).
Two numeric operands of an operator requiring one type (E6, E8, E9, E10) **meet** when one flows into the
other's type, and the operation is then the other's: `I32 + I64` is an `I64`, `U8 < I32` compares two
`I32`s, and a `Meters` beside an `I32` is an `I32`. Two that neither flows into - two declared types over one
base, an integer and a float - do not meet, and that is a compile-time error. A literal has no fixed type of its own
to meet with: beside a number it adapts (T6), or, where that number's type cannot hold it, meets it at the literal's
own type (E6d).

**T6a.** Where nothing adapts it, a literal's own type is: `I64` for an integer literal, `U64` for a decimal one above
`I64`'s maximum (L10; a hexadecimal or binary literal is a bit pattern, read as an `I64` unless it adapts to an unsigned
type, L10a), none for one past 64 bits - it adapts to a type wide enough for it, and where nothing adapts it, as in `x :=
1 << 100`, it is an error naming the type to write - `F64` for a float literal, `Char` for a character literal, and `Bool` for `true`/`false` - the widest
signed integer and the widest float, so a value nothing types is never narrowed or wrapped by a type nobody chose. This
is the type `:=` infers (§6.2 D15: `x := 0` is an `I64`) and the type such a literal carries into a context that
requires no particular type of it - a range of literals (S9b), a type variable only literals reach (G9a), a `-define` build
constant (B10). A literal of a collection with no type before it has an own type as a number does - an `Array<T>` or a `Map<K, V>`
of its items' own types (E20) - and makes the type a typed target expects (E19). A literal written against a typed
target still adapts to it (T6): `b U8 = 3`, an `I32` argument `5`,
`i32 + 1` and `case 5` against an `I32` are as before. Where an `I64` made so meets a narrower integer it does not flow
into (T6b) - `x := 0` handed to an `I32` parameter - the type it should have is declared (`x I32 = 0`), or the value
converted (`I32(x)`). A literal-only expression (E4a) that nothing adapts
is an ordinary expression of its literals' own types, computed as it is written (E6c's wrapping included).

### 2.3 Array types

**T7.** `Array<T>` is the array type: a sequence of `T` values whose length is decided when the array is built and
fixed for that array thereafter. The length is **never part of the type** — `Array<I32>` is every array of `I32`, of
any length — and is read with `....Len()` (§5.8). Where the program fixes a length while compiling, the compiler knows
it and uses it (T7c), and storage may then be laid out with that length (T7d), but no type is ever written with one.
`Array` is a built-in name taking exactly one type argument; declaring a type named `Array` is a compile-time error.
The element type may carry a bare reference marker (`Array<Point&>`, an array of references to `Point`), which belongs
to the array's own scope (§8 O5); a marker naming a variable on the element is a compile-time error, since an element
never has a scope of its own.

**T7a.** An array held **inside another value** — a struct field, an array's element, an enum's payload, a type
argument — is held either by reference, `Array<T>&` (it names an array that lives elsewhere, which another name may
share and change), or **by value**, as **its container's own**. By value, its storage is laid out in the value where a
length every such value shares is given (T7d): an inline field whose declaration gives its length, or the elements of
an array made with a fill or a literal of one known length. Otherwise it is an array of a run-time length held by
value - a field `name String`, an element of `Array<String>` or `Array<String>["a", "bc"]`, a payload `A(s String)`, a type
argument (`Vec<String>`, `Map<String, V>`), the rows of `type Grid extends Array<Array<I64>>` - whose elements are
storage of the container's, living where the container's references do (§8), which nothing another name holds
changes. A store into such a part - an assignment, a constructor's field, a case's payload, an element of a literal, a
fill (each element its own copy of it) or a comprehension's element - copies what it is given in where that is
existing storage (a place read, a slice, constant data, a choice of such), and takes new storage as it is; a copy of a
value holding such parts - a local declared or assigned from existing storage, an argument for a by-value parameter
(D9) - copies them too, deep through values and shallow at references (a reference it holds names what it named); a
read of one by value copies it out (T7b). So `Map<String, V>` keeps its own key text, copied in where `Put` adds a key
(an update or a lookup copies nothing), and `Map<String&, V>` shares the caller's, which the `&` says. There is no
multi-dimensional array: an array of arrays is `Array<Array<T>>` or `Array<Array<T>&>`, each element an array of its
own length; `Array<Array<F32>>(4, Array<F32>(4))` is four rows of four laid out in place; and a rectangular block
whose size is known only at run time is one array indexed `r * width + c`.

**T7b (arrays are held by reference).** An array is held **by value only where its storage is created** - a
declaration of a value array (a local, a global, an inline field or element, T7d), a function's result, which is built
where the call's result is put - and in a **by-value parameter** (D9a), which is the callee's own copy. Everywhere else
an array is held through a reference - a reference parameter or receiver, a field, element or payload holding an
`Array<T>&` (T7a), a lambda's capture (D16c) - and handing a value array to one of those **borrows** it rather than
copying it (E12c). So an array is copied only where a new one is declared with a value written into it
(`b Array<T> = a`), which is a copy because `b` is new storage, and where it is passed to a by-value parameter (D9a),
a copy left out where nothing could tell (D9h); and a destructured result (S4b) is not copied at all - each declared local takes
the array the call built for it. A function returning an array value that already lives somewhere - a local of its own, a parameter's
array - builds its result from it: the elements are copied into the result scope (§8 O13) before the function's own
scopes close, so the caller takes an array no one else holds, and nothing those scopes do as they close (a destructor
allocating, say) can reach it. A local the result scope already holds (O26a) is the result as it is **only where nothing else can name its
storage**: the local is only read, indexed and measured, its elements copied out, sliced or viewed only into values that
are gone by the return, and lent only to calls that provably keep nothing of it: a function whose body is checked and settled
(not one still being judged in a cycle of calls), whose obligations hold nothing of it (O10b), none of whose results, in
any position, hands back storage of it (O13), and none of whose obligations relates it with another parameter's
scope. Anything else - a borrow of
it stored in a field, a list or a local reference, pushed through one, handed to a method on another value, to a call
that may keep it or whose body is not known, a lambda, a task or a destructor-bearing value of its block - may be a
second name of its storage, and the local is copied then too, so the caller's value is its own and writing it writes neither (`log.Push(s); return s`).
Which of the two a return is never changes what the program computes: the compile-time evaluator, which always copies,
gives the same value. A result whose length is known (D8f) is a value as a struct is, its elements returned in
it.

**T7c (known lengths).** An array's length is **known** while compiling exactly where the program fixes it:

- an array literal (E19): its item count; written text: its characters; a `$` rendering, or a join, the compiler
  computes (K1) whole - a constant's rendering: the text it is;
- `Array<T>(n)` and `Array<T>(n, v)` (E13a) where `n` can be evaluated at compile time (§13 K1) - a literal, a
  literal-only expression (E4a), an immutable global or build constant, a call the evaluator can run, arithmetic on
  these - computed as the program computes it, in its operands' types and wrapping where the program wraps (so with
  `B U8 = 255`, `Array<I32>(B + 1)` has 0 elements); one that cannot be evaluated gives a length known only at run
  time;
- a slice (E16a) whose bounds give a known length: both bounds evaluable at compile time (an omitted `lo` is 0, an
  omitted `hi` the base's length when that is known), or `hi` written `lo + k` (or `k + lo`) with `lo` the same name,
  or the same chain of field reads, written twice and `k` evaluable at compile time - `raw[off:off + 784]` has length
  784;
- a comprehension (E27) with no `if`, over an array of known length or a `range` whose bounds are evaluable at compile
  time (its count: `(end - start + step - 1) / step` with a positive step, 0 when `end` is not above `start`);
- a conditional (E28) or `match` value (S12b) all of whose values have one known length;
- a conversion (`String(x)`, a declared array type, T29a) of an array of known length;
- a read of **fixed storage** (T7d): a local, a global, an inline field, an element of an array of inline arrays;
- *(not yet implemented)* a reference local (`Array<T>&`) every value given which has one known length, judged as T7d judges a value local;
- a call whose result's length is inferred (D8f);
- in an instance (G29), a by-value array parameter, and a value of a type variable bound to an array of known length.

Nothing else knows a length: a function value's result (T21: a function type is written without lengths), a reference
field, an element of an `Array<Array<T>&>`, a reference parameter outside an instance, a mutable exported global
(T7d), and anything built with a length read from those, are arrays whose length is known only at run time. That is never an
error, except where an array is passed by value (D9a). Where a length is known, `Len()` is that constant (E23), an index
out of range is a compile-time error (E16), and a condition the length decides is decided (S8a; per instance, G30).

Rows laid out in place are not rows of a run-time length: an array of arrays whose rows have one known length holds
them in place, where an `Array<Array<T>>` holds each row as its length and storage elsewhere. A reference local
declared `Array<Array<T>>&` and given such an array - a name, a field, a slice of one - that nothing assigns as a whole
afterwards names it with its rows' length, as an instance's parameter does (G29): `rows mut Array<Array<I64>>& = m`
with `m := [[1, 2], [3, 4]]` reads `rows[1].Len()` as 2 and writes `m`'s rows where they are. Any other reference to
an array of arrays of a run-time length given rows held in place - a field, a reference local assigned again, a
reference converted from another - is an error naming T7c.

**T7d (fixed storage).** Storage for an array value is **fixed** - laid out with a known length, its elements in
place - exactly where every value it can hold has one known length:

- a **local**: when every value stored in it - its initializer or zero value (an empty array, D13), each assignment,
  destructuring, parallel-assignment and `spawn` target naming it - has one known length. Otherwise it holds its
  length beside its storage at run time, and a later store may give it any length (D15a). Which a local is never
  changes what the program does: no store into a local is refused or checked for its length;
- a **global**: an immutable one when its initializer's length is known; *(not yet implemented)* a mutable private one (M6) when every value
  stored in it in its module has one known length; a mutable exported one never, since a module importing it may store
  any length;
- a **field**: when its declaration gives it a known length the same for every instance - an initializer that reads no
  constructor parameter (`pos := Array<F32>(3)`, `m Array<F32> = Array<F32>(16)`, `lock := Array<I64>(MutexWords)`),
  in a generic type one each instantiation computes. A value array field given none - no initializer, one reading a
  parameter, a pun of a by-value array parameter - holds an array of a run-time length, the instance's own (T7a);
- the **elements** of an array of arrays held by value (`Array<Array<T>>`): their length is given where the outer
  array is made - by the fill (`Array<Array<F32>>(4, Array<F32>(4))`) or by a literal whose items all have one known
  length - whatever the outer array's own length is. One made with no fill, or with items of different lengths, holds
  elements of run-time lengths, each its own (T7a).

Fixed storage is laid out in place, wherever it is: a local's own storage, a global's data, the struct holding it, the
array holding it as an element, a function's result - so copying it copies the elements, `==` compares them (E10), and
a struct holding one is still plain data, laid out as C lays out `T x[N]` in a struct (X3a). A local's storage - a
fixed array's, or a struct's holding one - larger than a stack frame should hold (64KB) is taken from its block's arena
instead, reclaimed when the block closes as the frame's would be (a constructor's from its own scope, closed as it
returns, never its instance's - §9.1 C2g): a local of any size is declarable, and nothing else about it differs.

A value stored into **fixed field or element storage** must have its length known and equal to the storage's: one of
another known length is a compile-time error naming both lengths, and one whose length is known only at run time is a
compile-time error saying to copy it explicitly through a slice of that length, `s.m = v[0:16]`, whose bounds are
checked once where it is evaluated (E16b; `v.SliceOf(0, 16)` fails instead, E16c). No store is ever checked for its length
implicitly. A local assigned as a whole after its declaration holds its elements' lengths at run time as well as its
own, so a later store may give it rows of any length. An array whose rows are laid out in place, stored where rows of
a run-time length are held - a field or element whose declaration gives its rows none, a `Vec`'s element, a mutable
global, such a local, a by-value parameter - is copied in at the store, each row its own copy (T7a: a store copies the
parts it is given in); it is never refused.

**T8.** An array is built by `Array<T>(n)` — `n` elements, each `T`'s zero value (D13, D13c) — or `Array<T>(n, v)`,
each element `v` (§5.4 E13a), or by an array literal (§5.6 E19). `n` is any integer expression; a negative `n`
aborts the program (D14b), and a negative `n` evaluable at compile time is a compile-time error. The fill is **one
value copied into every element**: an element type whose value holds a reference - a `List` (a handle to its
storage, §11), a struct holding a `&` field - gives every element the same reference, so `Array<list.List<T>>(n,
list.List<T>())` is `n` names for one list; a value holding its storage by value - a `Vec`, a `Map`, a struct of
text - is copied into each element, so `Array<Vec<T>>(n, Vec<T>())` is `n` separate `Vec`s. Whether the array's length is known while
compiling is T7c's: `Array<T>(3)` is fixed storage (T7d), `Array<T>(n)` with `n` a parameter is not.

**T10.** Every array has a length, queryable at run time via `....Len()` (§5.8); where it is known while
compiling (T7c) `Len()` is a constant and an index out of range is a compile-time error.

**T11.** **Whether an array is reference-shaped is decided by its reference marker (T24) and by nothing
else.** `Array<T>` is a value: `==` compares element-wise (E10) and assignment gives the target its own copy
of the elements. `Array<T>&` is a reference: assignment writes the elements it names (S4a), `~` links it (S4f), and `==` compares the elements it names, as it
does through any array (E10), arrays declaring `Eq` by contents. How an `Array<T>` is stored -
a length paired with storage elsewhere, or fixed storage laid out in place with its length known while compiling
(T7d) - is a difference in *representation* only and never in behaviour.

**T11b (assigning a value in place).** Assigning to an array **value** that already holds one writes the new
elements into the storage it has when the length is the same - whatever the new value is: another array, a literal,
a call's result - so a borrow taken earlier (a slice, a reference, E12c) sees them. When the length differs the
target is given new storage, and an earlier borrow goes on naming the old storage, unchanged; it stays valid until
its scope closes. A value of an immut type (T13a: `String`) is never written into: it is given the new value's storage
- a copy of it where it is existing storage - whatever the lengths, and an earlier borrow goes on naming the old value,
unchanged. A struct or enum value is assigned in place the same way, field by field, so a reference to one of
its fields sees the new value.

**T11a.** A reference to an `Array<T>` takes its length from the array it points to, every time it is assigned
(D15a): the length is held beside the pointer, whatever is known about it while compiling.

**T12.** Two array types are the same type (§2.10) exactly when their element types are the same and they agree on
reference-shapedness (T25a). A length is never part of an array's type, so two arrays of different lengths are of one
type; where storage is fixed, T7d says what may be stored in it.

### 2.3.1 Structures of arrays

**T7e (`Columns<T>` and `ColumnVec<T>`).** The prelude's `Columns<T>` is a table of rows of type `T` held as one array
per field of `T` - a **column** - rather than one array of `T`, and `ColumnVec<T>` the growable one: as `Array<T>` and
`Vec<T>` are two, so are these.

- **The rows' type** is a **record**: a struct whose constructor declares exactly its fields, each a parameter written
  bare (C4: `type P struct(X F32, Y F32) { X, Y }`) - no other statement, no error set, no destructor (C7), at
  least one field, and a zero value (D13c: no never-null reference field, T2c), which an empty table starts as. Any other type argument - a number, an enum, a struct whose constructor computes a field or checks
  what it is given - is a compile-time error where the instance is asked for, naming why: a column is written element
  by element, so nothing would keep such a type's rows as its constructor made them. So is a field named like a method
  of the table type (M19), since the column is a member of that name.
- **`Columns<T>`** is a struct the compiler lays out: one field per field of `T`, in order and named as it, of type
  `Array<F>` for the field's type `F`, a run-time length every column shares. `Columns<T>(n)` makes `n` rows, each `T`'s
  zero value (D13c), and `Columns<T>(n, v)` `n` rows
  each `v`; a negative `n` aborts the program (D14b). Its length never changes. It is a value, as an array is: a copy
  (a `:=`, an assignment, a field, a by-value argument) is a table of its own (T7a), `==` compares the columns, so the
  rows, `Hash` follows (E10b).
- **`ColumnVec<T>`** holds a `Columns<T>` as its buffers and a count: `ColumnVec<T>(cap)` starts empty with room for
  `cap` rows; `Push`, `Insert`, `Pop`, `RemoveAt`, `SwapRemove`, `Swap`, `Truncate`, `Clear`, `Reserve`, `Cap` act as a
  `Vec`'s (M19d, failing with `VecError` as it does), moving every column together; growth replaces every buffer as a
  `Vec`'s does (twice the size, 8 at first, the old ones retired - B2f). It is a value, `==` and `Hash` by its rows.
- **Columns.** `c.x` is the column of `T`'s field `x`: an `Array<F>` place of a `Columns`, and for a `ColumnVec` a view
  of its buffer's first `Len()` elements carrying the table's permission (E16a) - good until it grows, as a `Vec`'s
  `View()` is, and a use of one after a growth is M19g's error where the same `ColumnVec` is visible on both sides. Elements are read and written through it, lane operators apply (`c.x += c.vx * dt`, E39), and it is lent
  as any array is. A column is visible where `T`'s field is (M6a: a private field's column only in `T`'s module).
  Assigned whole, `c.x = v`, a column is written in place element by element (T11b) - `v` an array or lanes of the
  table's length, checked once and aborting as lanes of different lengths do (E39), or one value for every element; in a
  parallel assignment (S4c) a column is an error, there being no one place for that check.
- **Rows.** `c[i]` is row `i`, a `T` assembled from the columns (`At`, E31; unchecked as an index is, E16), `try
  c.Get(i)` checked (`ArrayError.OutOfRange` for a `Columns`, `VecError.OutOfRange` for a `ColumnVec`), `c[i] = v`
  writes `v`'s fields into the columns (`SetAt`, E31b), `for p in c` walks the rows (S9d), `c.Len()` counts them;
  `Sort(less)` sorts the rows stably, every column moved together; `$c` renders the rows as an array of them with the
  type in front (`Columns<P>[P(1, 2)]`), and `c.Display()` (B23) shows them as an HTML table, a column per field headed
  by its name, the first 50 rows numbered.
- **Conversions**: `c.ToArray()` and `c.ToVec()` give the rows; `c.ToColumnVec()` and `v.ToColumns()` copy between the
  two; `a.ToColumns()`, `a.ToColumnVec()` on an `Array<T>` or a `Vec<T>` of records lay rows out as columns.
- Reflection (G32) sees a `Columns` as the struct it is - `T.Kind` is `Struct`, `T.Fields` its columns - and `T.Element`
  of either type is its rows' type.

### 2.4 Struct types

**T13.** Every struct type is declared with a constructor (§9): `type Name struct[ fn-type-params ]( params ) [ error-list ]
{ ctor-body } [ destruct-block ]`. Its fields are the ones its `ctor-body` declares (§9.1 C2), and every
instance is built by calling it (§9.3 C6). There is no field-list form and no struct literal. A struct
whose fields are meant to be set by its user declares an empty parameter list and fields that take their zero
values (D13) — `type P struct() { x I32 }`, built as `P()` - and sets them through a writable instance (C3).

**T13a (`immut`).** A type declared with the word `immut` before its body - `type Config immut struct(name String, n
I64) { name, n }`, an enum or a type over another alike - holds values that **never change after their constructor**:
nothing of one is written - a field, an element of an array it holds by value, a payload's field, at any depth through
what it holds by value - and nothing of it is lent writably (a `mut` method's receiver, a writable reference
argument), each a compile-time error naming the type; a `mut` reference to an immut type (`mut Config&`, a writable
receiver `fn (c mut Config&)`) is a compile-time error where it is written. A slice of an immut value is read-only. A
value **holding** an immut part need not be immut itself: its part is replaced whole (`s.cfg = Config(...)`), never
written into. A copy of an immut value is the same value - nothing can tell it from the original - so an immut type
declares no Copy (E31d), an error at its name. A conversion to an immut type from an existing value of a type that is
not (`Name(a)` over an `Array<Char>`, T29a) is a copy of what it converts, which nothing else can change after - left
out where nothing could tell (a fresh value, a local at its last use, D9i); and so is a conversion the other way, to a
type that is not immut from an immut value (`Chars(s)` over a `String`), whose writes would otherwise change what never
changes. A type declared over an immut type (`type Label extends String`) is immut itself: its values are the base's.
A `mut` global whose type is a reference to an immut type (`Name mut String&`) is a binding that may be assigned, and
the reference it holds is read-only - nothing is written through it, so any reference to that type fits it. A
read-only reference to an immut type given where a writable one is wanted - a `String` or a slice of one handed to a
`mut Array<Char>&` - is this rule's error, naming what may be written. The prelude's `String` is immut (T29c): text
written into is an `Array<Char>` (or a declared type over one, or built by a `StringBuilder`), made a `String` with
`String(chars)`. `immut` is a keyword (L9); it begins a type's body only in that position.

**T13b (`unique`).** A type declared with the word `unique` before its body - `type File unique struct(fd I32) { fd
}`, an enum or a type over a number or an array alike - holds values that **exist in exactly one place**. A **fresh
value** - a constructor's or a call's result, a value made (E31d), and so one a `try` or a `!` gives of such a call, its
catch defaults each such a value - lands by value where it is put: a local (`f :=
File(3)`), a field or an element typed `File` (`Box(File(3))`, `v.Push(File(3))`), a by-value parameter (`use(File(3))`),
a result. **Any other copy of a unique value is a reference to it**: a unique place read where nothing written says what
holds the value - a `:=` (`w := f` makes `w` a `File&` naming `f`), a `for` walk's name over an array of them (S9a), a
match's binding (S13b), a lambda's capture (D16c) - is a reference to that place, writable where the place may be
written (a local, a by-value parameter, a part reached writably), read-only otherwise - a walk's name always read-only
(S9a: it is the element's value); an element `x[i]` of a collection
holding unique elements is the element where the collection holds it, through its `RefMut` (where `x` is reached
writably) or its `Ref` (E31b). A slot laid out for the value - a local written `x File`, a field, an element or a payload
of a value made, a by-value parameter or receiver, a result - given an existing one is a compile-time error naming the
reference form (`File&`): the slot cannot hold a reference instead. Two places hand on what they hold, since nothing
reads it after: a **by-value parameter**, given a fresh value at every call, may land once more where it is mentioned
**last** - stored, given to a by-value parameter, made a part of a value, returned (`fn (v mut Vec<T>&) Push(x T)` stores
`x` so) - and a **local returned whole** (`return f`) is the result itself (O26a). A by-value parameter's hand-on is a
**move**, never a copy: the parameter is the caller's value, what it owns (its arrays, T7a) where the caller built it,
so the place it lands in becomes the value's one holder - a `Map`'s slot, a `Vec`'s element, an instance's field - and
§8 holds the parameter to outlive that place (an obligation of the function, O10b, its callers building the argument
where the value is kept, O18b). A function moving a value so into what outlives the call therefore carries that
relation as a function value (T22a): held in a local, `f := keepIt; f(v, File(3))` builds the argument where `v`'s
storage lives, as the direct call does, where `fn keepIt(v mut Vec<File>&, f File) { v.Push(f) }`; at a boundary (a
parameter of a written function type, a field, a capture) it is T22a's error. A lambda,
which is called only through a function value, keeps its own copy of what it hands on instead, as a by-value argument
of any other type is copied (D9) - unobservable but in memory, the value being nowhere else. Last is judged on every
path from the landing, in the order the function evaluates: another branch's mentions are not after it, a loop running
again reaches its body's mentions before it, and a mention in deferred code, a task or a join's clauses runs after
everything; a mention after the landing is a compile-time error. So a landing in deferred code that runs once - no loop
around it or in it, no task or join clause - is the last mention where nothing else in deferred code, a task or a join's
clauses mentions the parameter (`defer v.Push(l)`, `errdefer v.Push(l)`, the parameter ended at the callee's end where an
errdefer does not run): the body's own mentions all run before it. A **name made from** the parameter - a reference local
or a binding naming it (`alias := t`), a lambda capturing it, a value lent to a call that is also given a reference to
it (`seen.Push(t)` into a `Vec<Res&>`) - counts as a mention of it, so using that name after the
landing is the same error, naming it; and a landing that is one argument of a call (or one part of a value made) whose
other arguments reach the same parameter - lend it (`both(s, s)` with `fn both(r Res&, x Res)`), slice it, or go through a
name made from it - is a compile-time error too: the value would be in two places at once. A plain read of a part beside
it (`tagged(t.id, t)`) reaches nothing of the value and is no such mention. `Array<T>(n, fill)` copies its fill into
every element, so a unique `T` is a compile-time error there, fresh fill or not (a comprehension makes each element:
`Token[Token(i) for i in range n]`); in a generic, at the call that bound it, as below. A unique type declares no Copy (E31d), an error at its
name, and `x.Copy()` of a unique value is an error: a new value from an existing one is made by an ordinary function
or constructor (`File(dup(f.fd))`). A struct or an enum holding a unique part by value - a field, a payload, an element
of an array it holds by value - is **unique itself**, unless it declares a Copy (E31d), which then makes that part anew
(copying it there is this rule's error); an array of unique elements is unique, and so is a collection holding them by
value (`Vec<File>`, `Map<String, File>`) - each follows its elements (E31d). A type declaring a destructor is declared
`unique` (C11), and its value's one place is the holder that runs its destructor as it lets go (O15). `unique` and `immut` (T13a) are never one type's: written together, written over one another (`type L
unique extends String`, `type Fs immut Array<File>`) or an immut type holding a unique part - an instance of a generic
immut type too, whose type argument makes it hold one (`Box<Token>` of `type Box<T> immut struct(x T)`), refused where
the instance is asked for -, each a compile-time error -
an immut value is copied freely, a unique one never. `unique` on a trait, an extern type or a function type is an error:
none has values of its own. A generic whose body copies a value of a type its call's binding makes unique - a `:=` or `=`
from an existing value, a by-value argument, a store, a part, a result (but a by-value parameter handed on as above, and
a walk's or a binding's name, which are references) - is refused at the program's call that bound it, as a generic's
needs are (G18a): `Push needs a copy, and File is unique`, the note where the body copies. `unique` is a keyword (L9); it
begins a type's body only in that position.

**T13c (`packed`).** A struct declared with the word `packed` right before `struct` - `type Header packed struct(version
U4, ihl U4, length U16) { version, ihl, length }`, after `immut` or `unique` where one is written (`type Reg immut packed
struct(...)`) - is laid out with **no padding, each field at its exact width in bits**: its fields in declaration order
from the lowest bit up, field k starting at the bit after field k-1 ends, bit b of the value being bit `b % 8` (the
least significant first) of its byte `b / 8` - the layout GCC and clang give a `__attribute__((packed))` struct of
bitfields on little-endian x86-64 and AArch64 (X11a). Its size is its bits rounded up to whole bytes, its alignment 1,
and the bits above its last field are always zero. A field's **width** is:
- an integer type of any width (T4a) and a type declared over one - `Char` (8) included - its width; `Bool` 1;
- `F16`, `BF16` 16, `F32` 32, `F64` 64: the float's bits (E33);
- an enum carrying no payload: its raw type's width where it declares integer raw values (T17e) of a type of at most
  64 bits, the field holding the case's raw value; else - text raw values or none - the fewest bits that count its cases
  (`⌈log2 n⌉`, at least 1), the field holding the case's position from 0;
- a packed struct: its fields' bits - not rounded to bytes, so packed structs nest bit by bit;
- an array laid out in place with a length known while compiling (T7c) of any of these: its length times its
  element's width, element i at i times that width.
Any other field type - a reference (`&`, `?&`), an array of a run-time length (text included), a function value, an
`any`, an error value, a struct that is not packed, an enum carrying a payload - is a compile-time error at the field
naming this rule. A packed struct takes no type parameters
(its layout is its declaration's) and declares no destructor (it holds plain data), each an error naming the rule;
`packed` before anything but `struct` - `enum`, `extends`, `trait`, `error` - is an error saying so.

A field of a packed value is **no place a reference can name**: it lies at a bit offset, so reading it is a shift and a
mask of the value, and storing into it - `h.ihl = 5`, `h.length += 20`, `h.flags.syn = true`, `h.lanes[i] = x` - writes
that field's bits alone (the value read, the bits replaced, the value stored; the place up to the packed value
evaluated once, S4). Lending such a field to a reference - a reference parameter or receiver, read-only or writable, a
reference local, a slice of an array field, a walk of one by reference - is a compile-time error naming this rule and
saying to copy it into a local (`lanes := h.lanes`), the copy written where it is wanted (principle 2); a method with a
by-value receiver and an argument by value read the field as any value. A packed struct is otherwise a struct: it is
built only by its constructor (T13), compares (`==`, E10), hashes, renders (`$h` is `Header(4, 5, 20)`), copies and
reflects (G34) by its fields, and is computed while compiling as at run time (K1). `packed` is a keyword (L9); it
begins a type's body only in that position.

**T13d (generational types).** A struct or enum type that any weak reference of the program names (T2d) - `type Node
struct(v I64) { v  next mut Node?& = null  prev weak mut Node?& = null }` - is **generational**: each of its values is
an instance with an identity of its own, **held only by reference**. `n := Node(1)` makes `n` a `mut Node&` (read-only
for an immut type) naming a new instance, built where O28 places it, and `m := n` names the same instance; a slot laid
out for a value of it - a local written `x Node`, a field, an element, a payload, a parameter, a receiver or a result
typed `Node`, a type argument holding it by value (`Vec<Node>`, `Array<Node>`) - is a compile-time error naming `Node&`.
It may not be declared `unique` (T13b), an error naming T13d, and a destructor does not make it unique (C11): no value of
it is ever copied, only referenced, so each instance's destructor runs once (O15, O16). `x.Copy()` makes a new instance
(E31d), except of a type declaring a destructor, where it is a compile-time error. Whether a type is generational is a
fact of the whole program, decided from every module's weak references before any body is checked; where the `weak`
and a by-value slot are in different modules, the error is at the `weak` - the code that made the type generational -
with a note at the slot. Its layout, `T.Size` and C's view of it (X11)
are a struct's or enum's as ever.

**T14.** A struct type is a value type: assignment, parameter passing, and return copy the whole value
member-wise, and `==`/`!=` compare structurally (see §5.2 E10), unless referenced through a marker
(§2.9).

**T16.** A struct or enum type can only embed itself, directly or through any chain of plain (non-reference)
member or payload types - an inline array (T7d) included, since it holds its elements in the value - if that
chain passes through a reference marker (§2.9) at least once; an unmarked, unbroken self-embedding cycle is a
compile-time error, reported at the member that closes it. A generic type is judged per instantiation: `x N<T>` in
`type N<T>` makes every `N<...>` hold itself, reported once each instantiation is made.

### 2.5 Enum types

**T17.** `enum-body ::= "enum" "{" list(IDEN) "}"`. An enum type declares a
**closed, ordered set of named cases**, of which a value holds exactly one. It has no numeric
representation available to a program: it supports only equality (`==`/`!=`) and structural matching
(`match`/`case`, §6.4) — no ordering, no arithmetic, no explicit conversion to or from any integer type. A table of
constants beside the cases may be declared (T17e), which changes none of this.

Cases follow the listing rule (L18a), as every list does: on one line they are separated by `,` (`enum { North, South
}`), on different lines by the line break, and two on one line with nothing between them are a compile-time error.

An enum may declare type parameters, its payloads then written over them (§12.3 G6b).

**T17a.** A case may carry a **payload**, written as a parameter list after its name, or as one type written whole:

```
enum-body ::= "enum" [ type-ref ] "{" list(case-decl) "}"
case-decl   ::= IDEN [ "(" param-list ")" | type-ref ] [ "=" expr ]
```

(The `type-ref` after `enum` and the `= expr` are T17e's.)

`Round Circle` carries one value of the type `Circle`, which is the payload: it is built as `Shape.Round(c)`, bound
whole by `case Shape.Round(c)`, given whole by `s as Shape.Round`, and where a test narrows a local to that case (S8d)
the local is that value - `s.r`, `s.Area()`. `Round(c Circle)` is a parameter list of one field, as any is.

A case with no parameter list is a bare tag — what every case was before payloads existed. A value of the
type holds exactly one case, so its size is the largest payload plus a tag, not the sum of all of them. A
enum **none** of whose cases carries a payload has no payload storage at all.

A case's **name is its own**, independent of any type in its payload: two cases of one enum may carry the
same payload type and remain distinct, which is what makes an enum a *disjoint* union rather than an
overlay. `Celsius(I32)` and `Fahrenheit(I32)` are two different cases of one type.

`==`/`!=` compare the **tag first, then the live case's payload** — two enum values are equal when they
hold the same case and that case's payload compares equal. The payload is an ordinary struct, so each of
its fields follows E10's own rule for its kind: a reference compares by identity, a value struct
memberwise, a nested enum through this same rule. Two cases that happen to share a payload type are
still distinct (an enum is a *disjoint* union), because the tag is compared first.

**T17b.** An enum value is created by **naming a case**, and by nothing else: `Type.Case` for a bare tag
and `Type.Case(args)` for one carrying a payload (§5.7 E22). The arguments are checked against the case's
declared parameters exactly as a call's arguments are checked against its parameters. An enum type
declares **no constructor** (§9 C1) — selecting a case is what an ordinary function does, fallibly or not,
and a private case name (M6a) already restricts who may construct one, at finer grain than a constructor
could.

**T17c.** A payload parameter written with a reference marker is a **reference parameter** of its case, and what it
refers to lives **where the enum value does**, as a constructor's bare field lives with its instance (§9 C2d). A
temporary argument is built there: wherever the value lands (O18a), so every temporary in its payload, at any depth,
is built in that one scope - a tree written as one expression lives in one scope. An argument that already lives
somewhere is stored as it is, and the value may not outlive it: it must live in exactly the value's scope where
something can be stored through it (O25g, O25c), and otherwise outlive it. That is checked wherever the value lands - a
declaration, an assignment, a return, an argument, another payload - and two such arguments from two scopes hold the
value to the shorter-lived where only outliving is asked, and are an error where exactness is. Where exactness asks a
local holding the value - declared or assigned as it (a reference local's written type included), or a collection it
is pushed into - to live where a longer scope's
argument does (a by-value parameter's references, `m := Maybe.Some(r)`), the local's references are placed there (O28),
its own storage staying in its block. A payload parameter may name nothing - where each lives is inferred (O28).

A reference read out of a payload (a match binding, S13b, or `as`, E32) lives where the payload does: exactly in the
reference's scope for an enum held by reference (T17d), and for one held by value where the argument it was built from
lives, or where it was built.

**T17d (an enum held by reference).** An enum type may carry a reference marker, as a struct type may (T24): `Expr&`
is a reference to an enum value held in a scope's storage (§8) - nullable (T2a), compared by identity unless the type
declares `Eq` (E10), rendered by following it (E11a). A payload may hold a reference to an enum, its own included,
which is how an enum holds itself (T16):

```
type Expr enum {
    Lit(v I64)
    Add(a Expr&, b Expr&)
    Neg(e Expr&)
}
e Expr& = Expr.Add(Expr.Lit(1), Expr.Neg(Expr.Lit(2)))
```

An enum value becomes a reference as a struct value does (E12): a temporary is built where the reference lands
(E12c) - `e` above, with every node of its tree (T17c) - and an lvalue is borrowed. A reference to an enum is read
through wherever its value is asked for: by a pattern (S13b - a null reference holds no case, so no pattern matches
it), by a case test and `as` (E32), and by a copy into a value (E12). Nothing is ever written through one: a payload is
never assigned, so a reference to an enum whose payloads hold only read-only references can be stored through
nowhere (O25g), and may be held wherever it outlives the holder. An enum may also hold itself through a struct
holding it by value, reached by reference (`type Node struct(e Expr) { e }` beside a case `Add(a Node&, b Node&)`),
in either declaration order.

**T17e (raw values).** A declared enum may name a **raw type** after `enum` - `String`, or an integer type (a primitive,
or a declared type over one, `Char` included) - and then every case has a **raw value**, a constant of that type:

```
type Op enum String {
    Plus = "+"
    Minus = "-"
    Times            # "Times": text defaults to the case's name
}
type Status enum U8 {
    Ok               # 0: an integer defaults to 0 for the first case, one more than the case before for the others
    Busy = 9
    Gone             # 10
}
```

An enum naming no raw type one of whose cases writes a text literal has text raw values, as if `String` were written
(`type Account.Json enum { UserID = "id", Name }`, G39); an integer raw value needs its type written. A written value is
a literal: a text literal for `String`; an integer literal-only expression (E4a) or a character literal (its code) for an
integer type. Counting on past `U64`'s maximum is a value that does not fit. Values must fit the type and be distinct; an error otherwise, at the
case. A raw value is a table beside the cases, not their representation: an enum value still holds its case and nothing
else, and compares, matches, hashes and renders as before (`$Op.Plus` is `Op.Plus`).

- `x.Value()`, on a value of the enum, is the raw value of the case it holds - a method the compiler supplies (as E23's
  `Len`), computed while compiling where the case is known. A text value is constant data (T25d), a `String&` read
  only. A raw-valued enum may not declare a method named `Value`.
- `Op.From(v)`, reached through the type's name, is the case whose raw value is `v`, failing with the prelude's
  `CaseError.NoCase` where no case has it - so it is written under `try` (R8): `op := try Op.From(s) catch default
  Op.Plus`. It exists for an enum none of whose cases carries a payload, a case of which may not be named `From`.

Cases carrying payloads may have raw values; `Value()` then gives the case's whatever its payload. An anonymous enum
(a `type-ref` shape) declares no raw type.

**G8a (composition).** A type argument (G8) may be a **type variable**, so one generic can be written in terms
of another — `Vec<T>` inside a declaration that has a `T`. This is what makes a generic type's own
helpers and methods writable once rather than once per instantiation.

**G8b (the introduction rule).** A generic's type variable is
**introduced** by a type parameter list, or by a method's receiver, and written as its bare `IDEN` everywhere in its
declaration:

- In a struct type or a trait, the `type-params` list (G6) introduces every parameter, so the rest of the declaration -
  the list's own constraints (`type Map<K Hashable<K>, V>`), the constructor, the fields, the destructor, a trait's
  method signatures - writes each bare: `type Buf<T> struct(cap I64) { items mut Array<T>& = Array<T>(cap) }`.
- In a function, its `fn-type-params` list after its name introduces its variables (G3) - `fn max<T>(a T, b T) T` -
  for the whole declaration, receiver included, in any order, and for its body. A method on a generic type takes the
  type's variables from its receiver's type arguments (`fn (l List<T>&) Push(x T)`, G3b) and lists only variables of
  its own (`fn (l List<T>&) Map<U>(f fn&(x T) U) List<U>&`). A list item carries the variable's constraint (`<T Shape>`,
  G19).
- A constructor's list after `struct` introduces the variables a plain type's constructor writes (G10d).
- A function type (G3a) and a lambda (D16) introduce nothing: a variable written in one is the enclosing
  declaration's.

`<` never opens a type, so no type is a type variable written in brackets. A bare name that is no variable in scope is a
type's name, as always, so a misspelled type stays an unknown type rather than becoming a variable - except in a
receiver's type arguments, where a name no type has is the variable it introduces (G3b). A type variable is written
bare wherever a type's name is: in a type, as a type argument (`Cell<T>`, `Pair<K, V>`), as an array literal's element
type (`Array<T>[a, b]`, E19), after `as` (E32), as a type `match`'s operand (`match T`, G13), and called: `U(x)` is, in each
instance, the call the bound type's name is - a conversion (E26) where it is a number type, its constructor where it is
a struct type (C1), and an error otherwise. The closing `>>` of
a nested type-argument list lexes as the shift token and is split where a type-argument list is being parsed, and only
there, so `x >> 1` is unaffected. A type parameter or type argument list follows the listing rule (L18a).

An application whose arguments are not all known is a **pattern**, not a type: it has no layout, nothing is
emitted for it, and its constructor is not monomorphized — the same treatment G16 gives a generic function's
body. Substituting into it re-derives the application, so `Cell<T>` inside `Wrap<T>` becomes `Cell<Point>`
when `Wrap<Point>` is built; rewriting only its field types would leave a name derived from the old
arguments, which nothing would match.

A method declared over a still-generic application is a method of **every** application of that generic. A
method declared over a concrete one (`Cell<I32>`) applies only to that one and takes precedence, so M21's
overloading by receiver type is unaffected.

**G16a.** An instantiation is identified by its generic and its type arguments, and distinct type
arguments always name distinct instantiations. A declared type argument is distinguished by its **owner
and name** (T29), matching the identity rule the type itself has, so two modules each declaring a `Point`
give two instantiations of `Vec<Point>` rather than one. An array argument is distinguished by its element
type and whether it is reference-shaped — every part of what makes an array type distinct (T25a) - and, bound by
inference to an array value of known length (D9b), by that length, which lays it out. An instance (G29) is
distinguished the same way by the lengths it was compiled for. An error-set argument (G1a) is distinguished by the set it
stands for - the error types and words it holds, in no order - so `Iterator<I64>` and `Iterator<I64 ? io.Error>` are two
instantiations, and a function's instances at two error sets are two. A function type argument is distinguished by its parameters (each one's `mut` included), result and errors,
and where its references live (T22); a reference argument by its permission (T25b), so `List<Node&>` and
`List<mut Node&>` are two; and a declared array type from the array it is declared over (T29a). No argument is too long to tell
apart: there is no limit on how deeply type arguments nest short of G17's.

Instantiations are emitted by every object that uses one and deduplicated at link time, so several modules
instantiating one generic over one type is ordinary and costs nothing beyond the duplicate compilation.

**G18.** Every rule about what a type **contains** is re-checked against each instantiation's substituted
types, not only against the generic's own declaration. A generic cannot answer such a question about
itself: a type variable contains no reference and no destructor-bearing struct, so a rule
asking what a field of type `T` holds is answered vacuously at declaration, for every `T`, and would stay
answered vacuously forever. The instantiation is where the question has an answer.

**G18a (needs).** What a generic's body asks of a type variable - a method of a value of its type, an operator (its
method: `Less` for a comparison, `Plus` for `+`), an index (`At`, `SetAt`), a slice, a walk, a membership test, a field,
a call, a builder through its name (`T.Parse(t)`, D19) - is the variable's **need**, and a generic requires nothing more of a type than its needs and its written
constraint (G19); no constraint has to be written for a need. A call binding a variable to a type lacking one of its
needs is a compile-time error **at that call** - the program's own call that began the chain of instances, where the
type it gave became the variable's binding: `Max needs Less ('<'), and Point has none`, with a note where the body
asks for it - never an error inside the generic's body. What an arm of a `match` on a type variable (G15) or a branch
decided by reflection (G35) asks is a need only of the instances that check it, as each instance's body is its own.
The needs are read by `explain`, `doc` and the language server (B11b).

**G19 (constraints).** A type variable may carry a **constraint**, a trait (§2.11) its type must satisfy, written
after its name in the list introducing it: a function's (`fn area<S Shape>(s S)`, `fn drain<I Iterator<E>, E>(it mut
I&) E`) or a generic type's (`type Map<K Hashable<K>, V>`). Several traits written side by side are their
**intersection**: `<T Shape House>` is met by a type satisfying both, and the binding is checked against each - a
comma, as everywhere in the list, begins the next variable. Each `type-expr` must name a trait; it is a requirement,
not a value, so it carries no reference marker. Every occurrence of the variable is its bare name (G8b).

Where the variable is bound - by inference at a call (G9), by written type arguments (G7), by a constructor's
inferred ones (G10c) - where only literals reach it, G9a first picks a type that meets the constraint - or by substitution into another generic's signature or fields, reported at the call or type that
asked for it - its type must satisfy the constraint's trait, with every variable in the constraint
substituted; otherwise it is a compile-time error **there**, naming the type, the constraint and the method that is
missing, and the instantiation's body is not checked - nor the body of any method or function instantiated for it
(a parameter or receiver of that instantiation), which would only repeat the one error inside the generic's own code.
Satisfaction is T31's - the same rule for a constraint as for an `any` (T32a), `mut` included: a type whose method
writes its receiver (`mut T&`) does not meet a trait method that only reads it, in generic code as through an `any`. A
method the compiler supplies counts as one declared: a `Hash` it supplies (E10b),
every array's `Len() I64` (E23) and a float's or unsigned integer's bit methods (E33), as does a method a type inherits
through `extends` (T29e).

A type variable may carry a reference marker (`x T&`, `it mut I&`): a reference to whatever the
variable is bound to, which must then be a struct, an enum or an array - a number or another type that cannot be a
reference is a compile-time error where the variable is bound (G11a).

A variable named only in a constraint (`E` in `<I Iterator<E>, E>`) counts as appearing in the signature (G4): it is
bound through the methods of the type its constrained variable is bound to (G9c).

A constraint changes nothing else: the body is still compiled per instantiation (G16), with direct calls.

**T18.** Case names must be unique within an enum type. An enum declaring **no case** (`type Never enum { }`) has no
values: nothing makes one, it has no zero value (D13c), so a local, field or global of it cannot be read, and a case
of another enum carrying one is never the value matched (S13g) - what a generic's parameter left unused can be bound to
(std/chan's Select). A
enum's zero value (D13) is its **first declared case**, by representation: a zero tag selects it, and any
reference in a later case's payload is unreachable without a `match` whose tag test selects that case
(S13b). A first case carrying no payload therefore makes the type's zero value a complete, meaningful one —
which is exactly `Option`-shaped when the other case holds a reference. A reference in the first case's payload is
null (T2a), as a reference to the enum itself is (T17d) - which a nested pattern does not match (S13d) - and each other
payload field holds its own type's zero value: an array that may be null is null (T2c), a struct its constructor on its
defaults (D13c).

### 2.6 Error types

**T19.** `error-decl ::= "type" IDEN "error" [ error-list ] [ "{" list(error-word) "}" ]`, `error-word ::= IDEN [
"(" params ")" ]` (the `error-list` on the
declaration's line, D8), with at least one of the two written and the braces last, is a **top-level** declaration, and
the only form an error type is declared in: `error` after the name says what the type is, as `struct`, `enum` and
`trait` do, and an error type is never reached from a general `type-expr` position (T2). With braces it declares an
**error type**: a closed, ordered set of named words, `type IoError error { Full, Denied }` - shaped like an enum
body, at least one word, the words following the listing rule (L18a) as an enum's cases do (T17): `type E error { A,
B }` on one line, one per line otherwise; a word declared twice is a compile-time error. A word is always written
qualified by its own type (`IoError.Full`) and is public by its own first letter (M6a). Every error name is
CamelCase - a word as a type is (`ListError.OutOfRange`, a private `notFound`) - so an error reads one way whether it is
declared in braces or raised by name (R3b). An error type takes no type parameters and extends nothing; one of a
single word named as itself is no declaration (R3b: an error raised by name is that).

**T19b (payloads).** A word may carry a **payload**, its fields in parentheses as an enum case's are (T17): `type
ParseError error { Bad(line I64, col I64), Eof }` - names and types, the listing rule inside, at least one field, no
defaults. A word carrying a payload is raised with its fields given by position, each fitted as an argument is (E12):
`error ParseError.Bad(line, col)` (R3); written as a value it is called the same way (`x ParseError =
ParseError.Bad(3, 7)`). A word carrying a payload written bare, a word carrying none called (`ParseError.Eof()`), and a
count of fields that differs, are compile-time errors naming the form. A payload holds **values only**: numbers,
`Bool`, `Char`, text and arrays held by value (its own copy), error values, and enums and structs of those - a field
whose type holds a reference, a function value, an `any`, a unique value (T13b) or a value with destructors to run
(O15), at any depth through values, is a compile-time error at the field naming the rule. The payload travels **beside
the error's code, never in it**: a fallible call still returns `{ i32 code, T }` (R6), so the success path and the ABI
are as without payloads. Raising pushes the payload, its own copy, on the raising thread's **payload stack**; a `try`
passing the error on touches nothing; whatever takes the error takes the payload - a clause (R11), copying it into the
error value it names (R11b) and popping it, named or not; a join (P4b), keeping the earliest-spawned failure's and
dropping the others'; an export fn's entry (X12), dropping it before it returns the code to C. Errors in flight nest
(deferred code lets no error leave, a destructor raises none), so the error in flight always holds the top record. An
error of an error type none of whose words carries a payload pushes nothing: such types cost exactly what they cost
without payloads. A payload is read where the error is named: a field of an error value narrowed to one word, `e.line`
after `if e == ParseError.Bad` (T20) or in `catch ParseError.Bad e { e.line }` - a field read where the value may hold
another word is a compile-time error naming the test, and a payload field is never written (an error is what was
raised); in a `match` on the error value a local or a clause's name holds (R11b, T20) a payload is matched as an enum
case's is (S13b) - `case ParseError.Bad(line, col = 0)`: fields by position, then by name, a name binding its field in
the case's block, `_` anything, a value compared by `==` - a case comparing a field's value covering nothing for
exhaustiveness (as a guard), a name bound only in a match statement and in a case of one alternative; `$e` renders the payload after the word as an enum case's (`ParseError.Bad(3, 7)`, text quoted, E11a); a "!"
(E35), an error escaping `main` (B5) and a test's FAIL line (S16) say the error so too.

**T19a (named error sets).** With an `error-list` after `error` the declaration names an **error set**: `type
LoadError error os.Error, ParseError`. Its members are what an `error-list` names (D8) - error types, single words
(`ParseError.Empty`) and other named sets - and the set **stands for** its members, flattened: a set among the
members stands for its own, and the words of one type are one entry (R1c). A set with braces as well, `type LoadError
error os.Error, ParseError { TIMEOUT }`, is also an error type of its own words (`LoadError.Timeout`), a member of its
own set after the others. A named set is written wherever an error set is - after a signature's `?` (`fn load() Config
? LoadError`), in a function type and a trait's method (`fn&(I64) ? LoadError`), as a member of another set, and as a
catch item (R11: `catch LoadError` takes every member) - and is **the same set as its members written out**: `?
LoadError` and `? os.Error, ParseError` promise the same errors, and two function types differing only in that
spelling are one type (T27). It is never a code space of its own: codes stay per member type (R6), so a set adds
nothing to the error-union ABI. A set may not reach itself through its members, and none of its own words may share a
name with a word of a member (both compile-time errors): words are qualified, so the second rule is only against
confusion. A member naming no error type, word or set is a compile-time error (R1).

**T20 (error values).** An error type, or a named error set (T19a), is a **value's type** everywhere but a function's
result: a parameter, a local, a global, a field, an array's element and a type argument may be one (`List<LoadError>`,
`Map<net.Error, I64>`). Its values are the set's words, written qualified (`ParseError.Empty` is a value wherever a
value of a set holding it is wanted), and `null`, which says "no error" and is the type's zero value (D13). An error
value holds no reference: it is a number to the scope rules (§8), with the payload of the word it holds where a word
carries one (T19b) - a value of its own, copied where it is kept (QCE). Writing an error type or a set
as a function's result - alone or among several results, or in a function type - is a compile-time error naming `?`,
which says a function fails; the error-union return convention, `try`/`catch` and the `error` statement are §7. A set
of several types used as a value's type is a named set; an unnamed list is written only after a signature's `?` and
as a catch clause's items. An error value is made by a word written, by `null`, or by a catch clause naming what it
took (R11b), and it is used in these ways and no others:

- `==` and `!=` with a word (`e == ParseError.Empty`), with an error type or a named set (`e == ParseError`: true
  where it holds a word of that type, or of what the set stands for), and with another error value (the same word and,
  where it carries one, an equal payload - E10, text by its contents);
  whether it holds no error is `e is null` (`e is not null` its negation), the null test (E10c). Each side names something the
  other can be, else the test is a compile-time error (it could never hold); two error types or sets are never
  compared. A number, a text or any other value compared with a word or an error type is a compile-time error;
- narrowing (S8d): where a condition `e == X` holds (an `if`'s block, the right of `and`, after `assert`, after `if e
  != X { leave }` - every place S8d lists) `e` holds what of `X` it can be; where it fails, its set less `X`; a test for
  `null` narrows as it does a reference (S8e). A local, a parameter or a field path of one narrows, until a statement
  assigns it, a field path until a call too (S8d);
- `match e` (S12, S13): each case's items words, types, named sets or `null`, tried in order; without an unguarded `case _`
  the cases must cover every error `e` can be, and `null` where it can be null. A case naming nothing `e` can be is a
  compile-time error, `case null` where `e` holds an error included - a catch clause's name, a word written, a value a
  test has shown is not null (known by the program's structure, never by evaluation). A case's block narrows `e`;
- `$e`: the error's name as an unhandled error prints it (B5, E11a) - `ParseError.Empty`, another module's type by
  its module's name - and `null` for none;
- hashing: the compiler supplies `Hash` (E10b), so an error value is a `Map` key - by the error it holds (its type and
  word, then its payload's fields), whatever set it is held as, so two error values `==` across sets hash alike;
- a value fits where its set is expected only when every word it can be is in that set (a wider set's value after
  narrowing has shown it is): `l LoadError = e` with `e` a `ParseError` fits; the other way is a compile-time error
  naming the test that narrows;
- `error e` raises it (R3a);
- a method of its type (M19): an error type and a named set may have methods of their own, declared in their module as
  any type's are (`fn (e ParseError) Where() String`), called on a value of that type - a set's value calls its set's
  methods and none of its members', a value of one error type (a clause's name taking it or some of its words) the
  type's. A method may not be one the language gives every error value - `Eq`, `Hash`, `Str` or `Copy` - which is a
  compile-time error naming T20.

It has no arithmetic, no ordering and no conversion to or from a number. At run time a value is the 32-bit code of
the error-union convention (R6) under its own set, `0` for `null`; a value going where a wider or narrower set is
expected is recoded (R7). A value of a set holding an error type some of whose words carry payloads (T19b) is that code
followed by one payload part per such type, in the set's order, laid out as an enum of the type's words is - the part
of the code's type holding the payload of its word, every other part its zero (so `null` is all zero); recoding moves
the payload into the target set's part.

### 2.7 Function types

**T21.** `func-type ::= "fn" reference-marker func-sig { promise }`, where `reference-marker` is T24's (`&` or `?&`,
written directly after the `fn`), `func-sig` is the parameter list, optional return type, and optional error list
described in §3.4 (D8), and each `promise` is T21c's. Written after `extern` it is a C function pointer instead (X13a),
which is no function value.
A function type is **reference-only**, as an `any` (T32) and an extern type (X10) are:
every place holding a function value - a variable's, field's, parameter's or result's type, an element's, a type
argument - writes its marker, `fn&(e Event)` a function value that is never null and `fn?&(e Event)` one that may be,
making a function (named or, wherever a value of function type is otherwise obtained, referenced by that value) a
first-class value that can be passed and called through it. Written with no marker on a place (`f fn(e Event)`) it is a
compile-time error naming the `&` (`fn&(e Event)`) - only a type declaration's base is written bare (T21b). A
function's own declaration (D7) and a lambda (D16) are no types and carry none. Nothing writes through a function value,
so its marker says nothing of permission (T25b) and `mut` has nothing to say on one. A value of function type refers to
the function together with whatever a lambda captured (D16c), and §8's rules for references apply to it (D16d). A
`fn&` value is never null - it has **no zero value** (D13): a place of one is given a value, or assigned on every path
before it is read (D13d) - and a `fn?&` value may be, with every rule a `T?&` has (T2c): `null` is its zero value, a
`fn&` fits wherever a `fn?&` is wanted, a `fn?&` fits a `fn&` only where it is known not to be null - narrowed by a test
(S8e) or unwrapped by `f!` (E35) - and nothing is called through it before (`f!(x)` calls one, ending the program on a
null); `f is null` on a `fn&` is a compile-time error (always false). The two are different types of one
representation - two words, the code and the environment, a null one's code null. `==` compares by identity: a named function is one value however
often it is named, and each evaluation of a capturing lambda makes a new one. A **global** of function type is a
variable like any other, holding a function value: `F(x)` calls the function `F` holds, `F` read is that value, and
a `mut` one may be assigned another - a named function's value, or a lambda's capturing nothing, is made once for the
whole program and so lives in the program's scope (O1b).

**T21b (declared function types).** `type Handler fn(e Event)` declares a function type of its own - the one
place a function type is written with no marker: a type declaration writes none (T29's form, its base a `func-type`
written bare). Like every function type it is held only by reference: a place writes `Handler&` (never null) or
`Handler?&` (may be null), with every rule T21 gives `fn&` and `fn?&`, and a bare `Handler` as a place's type is a
compile-time error naming `Handler&`. It is **nominal** (T29): a `Handler&` is not a `Filter&` of the same signature,
which `Filter(h)` makes it (T29a, a conversion that changes nothing of the value); a function value of its signature
otherwise - a lambda, a named function, a `fn&(e Event)` - fits a `Handler&` directly, nothing converted, and a
`Handler&` fits a `fn&(e Event)`, its base. Its methods are its own (M19: `fn (h Handler&) Fire(e Event) { h(e) }`);
it takes no type parameters (G6) and does not `extend` (T29f). A value of one is a function value - two words, called
as `h(e)` - and renders as its signature (E11a); its type is spelled `Handler&`.

**T21d (defaults in function types).** A function type's parameters may declare **defaults**, as a declaration's do
(D8a, trailing by D8b): `fn&(x F32, k F32 = 1.0) F32`, `type Scaler fn(x F64, k F64 = 2.0) F64`. A call through a
value of the type may leave them off, give them by `default` (E14a) or by name (E14b): the call takes the **type's**
defaults - the caller supplies them, as for a declaration's (D8a: computed while compiling, its names meaning what they
mean where the type is written, built where the call builds its arguments). A named function made a value, and a
lambda with nothing expected, have their own declaration's defaults in their value's type, so `g := connect` calls
`g("h", port = 2)`. Defaults are no part of a function type's identity: two types differing in them alone are one type
to every other rule, and a value assigned from one function type to another takes the target's defaults (a type with
none takes none). A **named function or lambda** given to a function type (stored, passed, returned) is refused only on
a **conflict**: it declares a default for a parameter the type also gives one, and the two are different values. They
are compared as the values they compute while compiling - the same literal at the same type, the same constant data,
the same function, or one constructor's, function's, case's or tuple's of such values; a default not so compared (a
lambda, a global's value) is the same only as its own declaration. A function declaring no default, or a default the
type does not give, fits as before; the error names the parameter, both defaults and the one to write.

**T21c (promises).** A function type may end with **promises**: words after its signature, separated by spaces, each
saying what every call through a value of the type does not do, or does only as far as it says:

```
promise ::= "returns" | "noalloc" | "noblock" | "nospawn" | "norecurse" | "noextern" | "pure"
          | "noborrow" | "borrows" IDEN | "keeps" IDEN [ "in" IDEN [ "." IDEN ] ]
```

```
onClick fn?&(e Event&) noalloc noblock pure
type Linker fn(list mut Vec<Node&>&, n Node&) keeps n in list
find fn&(a Node&, k String&) Node& ? Missing borrows a
onEvict fn?&(k String&) keeps k
```

They are written only on function types - a place's (`fn&`, `fn?&`), a declared function type's base (T21b), a type
argument's: the type of something that holds a function value and calls through it - and on a trait's method signatures,
whose calls through an `any` rely on them (T30c). A function the program writes - a declaration, a method, a lambda, a
constructor - writes none (a word after its signature is a
compile-time error naming T21c): what it does is read off its body (its obligations O10b, its facts G42), and it is a
value of such a type where what it does is within what the words say (T22b). `noreturn` (D8e) stands where it stood,
before the promises (`fn&(I32) noreturn nospawn`); it is no promise.

The promises are read for as long as a token on the signature's line begins one - a word, `borrows NAME`, `keeps NAME`
and an `in NAME` and a `.NAME` after it - so the list ends at the first token that does not: a list's `,`, `)` or `>`, an
initializer's or a default's `=`, a declaration's `{` or `?` (a function type's own error set comes before its
promises, so `fn adder(names mut Vec<String&>&) fn&(k String&) keeps k ? Full { ... }` reads `? Full` as the
declaration's), a line's end. They hold no comma, so they never make a type need L18c's parentheses. In `keeps b in a`,
`in` is part of the type, where the membership operator (E29) cannot stand.

| word | every function a value of the type can call ... | a call through the type relies on |
|---|---|---|
| `returns` | always comes back to its caller, with a value or an error: G42's `Terminates` (every loop counted, not recursive, waits for nothing, calls no C not known to return), and no ending it writes - no `noreturn` call, no `unreachable`, no `!`, no `assert` (but one whose condition is the literal `true`); the language's own checks aside (a slice or an array length out of range, running out of memory or stack: E16b, D14b, D14c) | the call comes back (G42's `Returns`) |
| `noalloc` | asks the runtime for no storage on a way that runs on (G42's `Allocates` false: an error's or an ending's own may) | no allocation where it comes back |
| `noblock` | waits for nothing (`Blocks` false) | no wait |
| `nospawn` | starts no task (`Spawns` false) | no task |
| `norecurse` | never calls itself, directly or through others (`Recursive` false) | no re-entry |
| `noextern` | calls no C - no `extern fn`, no C import's function - but C's math functions (X8) and the runtime's own (`CallsC` false), and reaches no class of B11c but threads | no C |
| `pure` | writes nothing but through its `mut` reference parameters (an adapter's receiver, E31, and a lambda's captures are none): it stores only into storage it builds and storage a `mut` reference parameter reaches; reads and writes no mutable global; calls no C but C's math and the runtime's own; calls only what is pure, destructors included. It may allocate, wait and start tasks whose calls are pure | the call changes nothing it was not given writably (G42's `Pure`) |
| `borrows a` | gives a result that refers only into what `a` refers to, or into what the function builds or the program's scope holds; one word per such parameter | the result needs nothing of the other arguments |
| `noborrow` | gives a result that refers into nothing its parameters refer to | the result needs nothing of the arguments |
| `keeps b in a` | may keep `b` - what it refers to, the references it holds - in what `a` refers to, beyond the call | `b` outlives `a`, exactly where something can be stored through `b` (O25g) |
| `keeps b in a.f` | may keep `b` in what `a`'s field `f` refers to - where `f` has a binding of its own (O23a), there; else where `a`'s referent is, as `keeps b in a` | `b` outlives where that field refers |
| `keeps x` | may keep `x` in what the function value itself holds: what a lambda captured, an adapter's receiver (E31) | `x` outlives where the function value lives (D16d) |

Without `borrows` or `noborrow` a result holding references may refer into what every reference parameter refers to
(T22). Without a `keeps` a call keeps nothing of its arguments beyond the call but what its result refers to (O17). The
words `returns`, `noalloc`, `noblock`, `nospawn`, `norecurse`, `noextern` and `pure` promise facts of every call (G42);
without one, a call through the type may do anything of its kind, and with none at all, anything.
A function type writing `keeps x` is one something can be stored through (O25g): a value of it is held exactly where it
lives, and a lambda held as it is built where its captures live, never in a caller's frame (D16d). The words are kept by
position: `fn&(a mut N&, b N&) keeps b in a` and `fn&(x mut N&, y N&) keeps y in x` promise the same.

It is a compile-time error naming T21c: a word naming no parameter of the type; a word written twice; `keeps a in a`; a
`keeps` whose kept parameter holds no reference and is not unique (a copy is kept, which needs no word); `keeps b in a`
where `a` holds no reference; `keeps b in a.f` where `f` is no field of what `a` refers to, or one holding no reference,
or a path of more than one field; `borrows` or `noborrow` where the result holds no reference, `borrows a` where `a`
holds none, and the two together; `returns` after `noreturn`.

**T22.** Two function types are the same type (§2.10) only if they agree on parameter count, each
parameter's type, permission included (T25b), in order, presence and identity of a return type, `noreturn` (D8e), their error lists - the
same error types **in the same order**, since a fallible call reports an error by its position in the
callee's own list (§7) - and their promises (T21c), each by the position it names. A function value **fits** a function
type that differs from its own only in promises, at the outermost level (E12; inside a type argument no fit crosses
them, G16a), where everything its functions do is within that type's bound (T22b). A function value **fits** a function type that differs only in permission where reading for
writing is safe: a parameter may be read-only where the type passes a writable reference (it reads what it may write), and
the result writable where the type gives a read-only one - so `fn&(acc I32, b Box&) I32` is accepted for
`fn&(acc I32, b mut Box&) I32`. A **named function** used as a value fits a type whose error list holds every error
the function can fail with, in any order and with more beside them (§7 R1b): its value re-encodes its codes for the
type's list. A `noreturn` function value also fits a type with the same parameters, no result, no error
list and no `noreturn`: never returning, it does all such a type promises (D8e). Every other part must be the same. A
function type says nothing more of where its references live (QCB) than its promises do (T21c): every parameter its own
scope, and a result holding references may hand back what its reference parameters refer to - whole, or a view of it
(T22a) - but those `borrows` and `noborrow` leave out. So a call through a
value of the type holds each reference argument to outlive the scope the result lands in (§8 O10c), exactly that scope
where something can be stored through both the parameter and the result (O25g), and as a view: an argument's storage
the caller builds is built where the result lands (O27). A value the inference follows - held in a local, given by a
call - is held instead to the relations its function has (T22a).

**T22a.** A function's inferred relations (§8 O10b) - between its parameters' scopes and its result's, and, for a
lambda or a type's `Call` (E31), between those and what it captured (its receiver) - are carried by the function value
it becomes wherever the inference follows that value whole: through the locals of the body holding it (each version,
O25i, whatever type the local is written with), a conditional's or a `match`'s value, a `catch` default, a conversion
to a nullable or a declared function type (T21b), and a call's result (what every `return` of the callee gives, O13c).
A call through such a value is held to each relation its value may carry as a direct call is held to its callee's
obligations (O10c) - its temporaries built where they say (O18b), what a lambda captured taken where it lived when the
lambda was made, what the callee may keep of an argument counted as a direct call's is (O17) - and a value whose
relations are not followed (a parameter's, a field's, an element's) by what its type says of every call (T22). A
**boundary** is a place where the value meets code judged once for many values: an argument for a parameter that is
not followed into its callee (T22c), a store
into anything but a whole local (a field, an element, a payload, a global, a constructor's field - but a fixed field of
an instance the inference follows, T22d), a value an array, a
tuple or an enum case is made of, a capture that is not followed into the lambda's body (T22c), a task's function,
argument or result, an `any` (T32a), a `yield`, a
binding of a pattern, a `return` of a function whose result is not one function value or that calls itself (O13c), and
a call a cursor's version reaches before it is given (a loop's next turn, O25i); a type variable's binding is an
argument. At a boundary a value may carry only what the place's function type says of every call - its bound (T22b):
with no promise, each reference parameter's scope outliving its result's - exactly where something can be stored
through both - so a function whose obligations are only these hands back what an argument refers to and is a value
anywhere (`fn first(a Array<I64>&) Array<I64>& { return a[0:1] }`, `g := first`); and so must every function a call of
it may give, by the type's result. A value carrying more there is a compile-time error naming the function (a lambda by
the parameter it keeps), what it does and the place, and, where one promise on the place's type would say it, that
promise (`'link' keeps 'b' in 'a', and the function type of this argument says nothing of that - write 'keeps b in a'
after its signature`) - `g := link; g(x, N(5))` compiles, `put(link, x)` with `put(f fn&(a mut N&, b N&), ..)` does
not, and does with `put(f fn&(a mut N&, b N&) keeps b in a, ..)`; and `olang explain` says of every function carrying
more than a type writing no promise says that it is a value held in locals and results only, and why (B11b). What no
promise says - a result kept in an argument, a capture given back or kept in an argument, an argument kept in a global
- is said with its fix, as above. The exception is a function type whose result is written as
a **type variable** bound to a reference, or to a value holding references (a callback's `fn&(acc U, x T) U`):
such a result may hand back one of the arguments (O14b), so the type itself requires each reference argument to
outlive its result scope - and to be exactly it where something can be stored through the argument (O25g) - and a call
through a value of it is held to that as a direct call is held to its callee's obligations (O10c). A lambda written for
such a type may require that much and no more: `l.Iter().Fold(l[0], fn(best, w) { return w if w.Len() > best.Len() else
best })` keeps the longest element.

**T22b (a function type's bound).** A function type's promises (T21c) are a **bound** on every call through a value of
it: its relations - what its result may borrow (T22, narrowed by `borrows` and `noborrow`) and what its `keeps` words
keep - are the obligations a call may require (§8 O10c) and all it may keep of its arguments (O17); its effect words and
`pure` are facts every call has (G42), each judged where a value comes to be held as the type by what each function it
may call does: a named function's facts read through its name, a lambda's with what each capture holding a function
value is where the lambda is made, an adapter's with a write through its receiver no `pure` one, a local's by every
value given it, a call's result by what its callee's returns give where each is a named function. A function judged
for `returns` or `norecurse` may call through no value whose functions are not followed - whatever that value's type
promises, as the call could reach the very function judged. A call through a value whose functions are not followed (T22a) discharges
exactly these relations, the value's own home (`keeps x`) taken where the value called through lives (D16d). Where a
value comes to be held as a function type - an argument, a store, an initializer, a `return`, a conversion - it fits
only if each function it may call does what the bound allows: its obligations, in the type's positions (a parameter's
scope as its parameter, the result scope as the result, a lambda's capture's or an adapter's receiver's as the value's
home, a derived scope as its parameter's field), are each one of the bound's relations or follow from them (O10b's
closure), exact only where the bound has both halves - judged where the value meets a boundary (T22a); and a value whose
functions are not all followed fits only where its own type's bound is within this one's (each promise of this type
promised by it, each relation of its bound one of this one's), else a compile-time error naming T22b and the promise -
for an effect word, with a note at what in the function breaks it (`its call of 'Println' may allocate`).
So a function promising more (keeping less, borrowing less) fits a type allowing more, and a type writing `keeps b in a`
holds functions keeping `b` in `a`. A lambda held as a type writing `keeps x` keeps `x` only in a capture living exactly
where the lambda does - one capturing from a longer-lived scope than its own is a compile-time error naming T22b. A
named function keeping an argument in a global is held by no promise: the program's scope outlives every place a value
lives. Nothing at run time changes: a value is two words whatever its type promises.

**T22c (function values followed into calls).** An argument whose functions are followed (T22a: every one of them
known, and judged before the call) given for a parameter of a function type - written (`fn&`, `fn?&`, a declared
function type, T21b) or a type variable bound to one (G16) - where some of its functions do more than that type's bound
allows (T22b), is **followed into the callee**: the callee is judged again as though the parameter held those very
functions (a **twin** of it, one for each set of functions its arguments bring). There, a call through the parameter is
judged as the direct calls it is (O10c, O17, O18b), a `return` of it gives those functions back to the caller (O13c),
an argument of it for another such parameter follows them on, and every other place it reaches - a store, a capture,
a task - is a boundary (T22a) judged by that place's type; a capture of one of those functions' is where the caller's
value had it, and a temporary the callee builds there is built where that capture lives - a derived scope of the twin
(O23a), passed by its caller; a caller whose argument's functions disagree on where the capture is passes the scope
found while the program runs (O29) from the reference the value is made of, where it is written at the call or in
the declaration of a local never assigned again that the call reads (an adapter's instance, a lambda's captured
reference, itself a local never assigned again) - except in a lambda's body (below), where it is a compile-time
error naming T22c. Likewise a
lambda capturing a local of the body making it, given one value and never assigned again, whose functions capture
nothing (named functions, lambdas capturing nothing) and do more than the capture's type allows, has that capture
followed into its body (D16c's copy is never linked elsewhere). An argument whose functions its parameter's type covers takes
no part: the callee's one judgment serves it, as before. An error found in a twin is said with a note at the call that
asked for it. Following stops - the argument then a boundary, its error naming the stop - at a callee in a cycle of
calls with its caller (but a twin calling its own body with what it was given, judged to its fixed point), at sixteen
twins of one function, at twins judged inside one another four deep, and at twins numbering 2% of the program's
functions (and at least 256). Generators and lambdas have no twins. Nothing is written for any of it, and nothing
changes at run time but which compiled code a call reaches (B2c): a program means the same whichever functions are
followed.

### 2.8 Scopes

**T22d (functions a constructor fixes in a field).** A field of a struct is **fixed** where its constructor gives it one
parameter's value - the parameter's pun, or a field initialized by reading the parameter (`pred fn&(x T) Bool ? E =
keep`) - and assigns it nowhere after, and no function of the program assigns it after construction or writes a whole
instance of the struct through a reference. A fixed field holding a function value holds, for the instance's life, what
its constructor was given; one holding an instance by value holds that instance's fixed fields in turn (to four levels).
So an instance carries its fixed fields' functions as T22a's records, where the inference follows it whole: a
constructor's call, a local declared with it and never assigned whole (a reference to one too), a temporary, a call's
result (what every `return` of the callee gives, O13c - none for a callee in a cycle of calls or a generator), and, in a
twin (T22c), an instance followed into it. A read of a fixed field of such an instance carries the field's functions
(T22a), so a call through it is judged as the direct calls it is. An argument whose instance carries functions some
fixed field's type does not cover (T22b) - a method's receiver among them - is followed into its callee as a function
argument is (T22c), the twin keyed by each field's functions, a capture of one of them where the caller's value had it.
A constructor's argument for a fixed field is no boundary (T22a) where its instance is followed; wherever the instance
meets a boundary instead - a store, an argument not followed, an `any`, a task, a `yield`, a `return` no caller
follows - every function its fixed fields may hold is judged there by its field's type. A generator's walk (D18) is not
followed by scope: its type says what a call of it does, as before. The effect facts (G42) follow the same fields: a call
through a fixed field of a parameter's instance is a call through that parameter's **field slot**, given at each call by
what the argument's instance holds there (a constructor's argument, a local's every value, a field slot of the caller's,
what a callee's returns put there) - a function value made by some function counted where it is made - so a `for x in
gen()` has its generator's facts and `xs.Iter().TakeWhile(p)` its predicate's. Nothing is written for any of it, and
nothing changes at run time but which compiled code a call reaches.

**T23.** A **scope** is a region of memory (§8 O1). It is not a type and not a value, and it has **no
name**: there is no `scope` type, no expression of scope kind, and nothing of scope kind may be declared,
stored, compared, or passed as an argument. A program never names or writes one: where every reference lives is
inferred by the compiler from what the program does with it (§8 O28). The full semantics are specified in §8.

### 2.9 Type references and reference markers

**T24.** `type-ref ::= alias-chain IDEN [ type-args ] [ reference-marker ]`, where
`reference-marker ::= [ "?" ] "&"` (`?&`: nullable, T2c), `type-args` is defined in §12.3 G8 (required when, and only when, the
named type is generic, and always for `Array`, T7), and `alias-chain IDEN` (§4.4 M8) names a primitive
type, `Array`, or a struct/enum/error type (or, in a constraint, a trait) declared in the referencing module or reached through
an import alias chain. This is the `type-ref` alternative of `type-expr` (T2). A struct, enum or array type may
carry a reference marker, making that type **reference-shaped** instead of embedded (an enum: T17d). A primitive type
may never carry a reference marker; doing so is a compile-time error.

```
Point&                 a reference to a Point
Array<Point>           an array of Point values
Array<Point&>&         a reference to an array of references to Point
Array<Array<I32>&>   an array of references to arrays, each its own length
```

There is no reference-to-a-reference: at most one marker may be written on a type, so two in a row
(`Point&&`) is a compile-time error rather than a double reference — it is one position written twice.

A marker names no scope: a name after the `&` is no part of the type, so `x Node&a = n` is a syntax error, as any
unknown form is.

**T25.** A marker makes the type reference-shaped. Which region of memory the reference belongs to - its scope - is
never written: the compiler infers it (§8 O28), and it has no effect on type identity (T12, T27) or on which
operations are valid.

**T25a.** Reference-shapedness itself **is** part of type identity (T27): `Point` and `Point&` are
different types, one an aggregate and the other a pointer to one, and likewise `Array<Cell>` and
`Array<Cell&>`, `Array<U8>` and `Array<U8>&`. Converting between a value and a reference to it is an
*assignability* rule (§5.3 E12), not a statement that the two are the same type: a marker always changes
the type.

**T25b (reference permission).** A reference type is either **writable**, written with `mut` before it
(`mut Point&`, `mut Array<U8>&`), or **read-only**, written without it (`Point&`). Through a read-only
reference nothing it refers to may be written: no field or element of the referent may be assigned, and the
reference may not be passed or stored where a writable one is wanted. The permission is part of the type at
every level - an array's element type, a type argument, a function type's parameters and result, a function's
result:

```
Array<String&>         an array of read-only references - it may be filled; what they refer to may not be written
Array<mut Point&>      an array of writable references
List<mut Node&>        a list of writable references
fn first(l List&) Node&            a read-only result
fn grab(l mut List&) mut Node&     a writable one
```

It is **shallow**: a reference stored inside a referent keeps the permission its own type gives, whichever
reference it was reached through. A **copy** of a value holding such references, made out of a place reached
read-only, is read-only itself (T25c) - the place's own references stay as their types say.

**`mut` speaks only about what a reference reaches**, in every position: a type argument or element, a field, a
local, a parameter, a receiver, a result. Whether a **binding** may be assigned is never written: a local (D11) and a
parameter or receiver (D9) always may be, and a field may be wherever its instance is reached writably (C3). So `mut`
before a type that is not reference-shaped (a number, a struct or enum held by value, an array value, a function
value) is a compile-time error everywhere but one place: the **top of a global**, where `mut` is the binding's and,
for a reference, also its permission (D11) - `X mut I32` may be assigned and `X I32` not, and `v mut Point&` is a
writable global reference. A global that may be assigned while holding a read-only reference cannot be written.

A local's **written type** says what its reference permits: `x T& = e` is read-only and `x mut T& = e` writable, which
`e` must then be (T25c); one declared with no initializer is null, read-only or writable as written. `x := e` gives it
`e`'s type, permission included. A function's reference result is as writable as it is written - `T&` read-only,
`mut T&` writable - whether its body builds it (§8 O13) or hands back storage it was given (O14); a **constructor's**
instance, new storage only its caller holds, is writable. A result written as a **type variable** (`U`) is neither: it may hand back existing
storage (O14b), so it has the permission its type argument has - in a function type too, a callback's
`fn&(acc U, x T) U` with `U` bound to `String&` returns a read-only `String&` - and a lambda written for such a
type with a result of its own (`fn(a String&, w String&) String& { ... }`) has the expected type's.

**T25c (converting permission).** A writable reference converts to a read-only one wherever a value is
assigned, passed or returned (E12); a read-only one never converts to a writable one, which is a compile-time
error - so nothing read-only can be written by being passed to something that writes. The conversion is at the
outermost level only: inner levels (`Array<mut T&>` against `Array<T&>`) must agree exactly, since letting
them differ would let a read-only reference be stored where a writable one is later read back out.
A value **borrowed** into a reference (E12c) gives a writable one only if the value may itself be written - a
local, a parameter's copy (D9), a `mut` global, or a field or element of one of these or of a writable reference - and
a read-only one otherwise. A slice (E16a) has its base's
permission; a conditional or a match value (E28, S12b) is writable only when every value it can give is; `as` (E32)
gives the payload's own permission, and a checked index (`c.Get(i)`, E16d) the element's, as `c[i]` does. A **fresh** value - a literal, a constructor call, `$x` and joins (E11a/b), `Array<T>(n)` - is
writable, and an array literal's elements take the target's permission when every one of them may be written.

**Read-only copies.** A value whose type **holds writable references** - a `mut` reference among its fields, its enum
payloads or the elements of its fixed arrays held by value, never looked for through a reference (O25g's walk) - shares
those references with every copy of it. So a copy made out of a place reached **read-only** is **read-only** itself:
otherwise copying a read-only `List` (whose state is reached through a writable reference) and pushing to the copy
would change the list the read-only place holds. A place is reached read-only when it is an immutable global; what a
read-only reference names, and any field, element, slice or payload reached through one; a captured value (D16c); or a
read-only copy, and what is held in it by value. The copy is read-only whichever way it is made: a `:=` local
(`x := G`), a local the language makes for its own use, a for-in element (exactly when the collection walked is reached
read-only), a match binding (exactly when the matched place is, any alternative reading one making it so), a by-value
parameter (below). A read-only copy:

- is not **lent writably**: not as a `mut` receiver, not to a `mut &` parameter, not borrowed into a `mut T&` (E12c);
- **writes nothing through** its writable references - no assignment through one, and none passed on or kept where it
  may be written through. Its own plain parts are its own storage and may be assigned, and the local itself may be
  assigned anew;
- is not **stored where it can be written**: assigned into writable storage held by value, made an array literal's
  element, an array's fill or an enum case's payload, or returned as a by-value result (which its caller holds
  writably).

A **written type declares a writable value**, so `x List<I64> = G` from a read-only `G` is an error: `x := G` is the
read-only copy, `x List<I64>& = G` a read-only borrow, and a copy of its own is made by the type's own Copy (`G.Copy()`,
E31d) or from its parts. A fresh value - a literal, an instance a constructor makes - is writable as always, a call's result as its
callee's result is written (T25b; save the call results below), and so is a copy of anything reached writably. A **mutable global's initializer** is stored where it can be
written, so it is never a read-only copy (`Copy mut List<I32> = G` is an error; an immutable global may hold one). A
**slice** of a read-only copy, and a loop's walk over one, read the copy: what they
give is read-only, as indexing it is. So does a walk over a reference a read-only copy holds (`for d in mods[i].deps`,
`mods` read-only): the loop borrows it read-only, and a collection whose walk writes - a `mut` `At`, `Len`, `RunFrom` or
`Iter` - is refused at that call.

A **by-value parameter** is the callee's own copy (D9), and whether that copy must be writable is read off the
callee's **body**: a parameter whose copy the body writes through, lends writably or stores - or passes to a callee
that does, settled over every call once every body is checked - takes only a writable argument, and passing a
read-only copy to it is an error at the call; any other accepts either. A function used as a **value** - a named
function, a lambda (D16), a type's `Call` (E31) - may have no such parameter, since a call through a function value
cannot see whose body it reaches. A constructor is a callee like any other: a field punning a parameter keeps it, so
the argument must be writable.

A **generic's read-only reference parameter** (`fn (l List<T>&) At(i I64) T`) reaches values that hold writable
references in some instantiations and not in others, and its declaration cannot say `mut` for some only. In an
instantiation, what is copied out of what such a parameter reaches - through any number of references and of locals
(by every value assigned to them), and through calls handing back what their own such parameters reach - is as
read-only as the **argument** a call gives it: a by-value **result** copied out of it is a read-only copy at a call
whose argument is reached read-only, and writable where the argument is (so `ls[0]` on a read-only
`List<List<I32>>&` is a read-only copy, as `for x in ls` gives, and `Map.Get` on a read-only map likewise); and where the
body **keeps** such a copy writable - stores it where it can be written (`From`, `ToArray`, `ToVec`, `Filter`), lends
it writably, or passes it to a callee that does - the parameter takes only a writable argument, an error at a call
passing a read-only one. Settled once every body is checked; where the element type holds no writable reference,
nothing of this applies.

This is permission in the type checker only: it changes no value and no run time, and the evaluator (K1) is
unaffected by it.

**T25d (static literals).** Nothing is written through a read-only reference, so a literal known while
compiling - text, or an array of constants - that reaches one (a read-only parameter, local, field or element, or a
conditional's or a match's value whose type is a read-only reference, E28/S12b) is the constant data itself: no storage is allocated and nothing is copied, at every evaluation. The
plain data an immutable global holds is read-only data the same way. Any other target - a value, which is
storage of its own, or a writable reference - gets a copy of its own. Which happens is not observable except as speed, and as identity:
each **site** - a literal as written once in the source - is one instance however often it is reached, so the same
site reached twice is the same storage, and two sites are two instances even when they hold the same data. An
element of a static literal is static data too: walked by `for ... in` (`for nm in Array<String&>["ann", "bob"]`), read by an
index or a slice, or bound by an array pattern (`Array<String&>["a", "b"][k]`), it lives in the program's scope (§8 O1b) and
may be stored anywhere.

**T26.** A reference-shaped struct, enum or array is heap-indirect: the value held by a variable, field,
or parameter of that type is a pointer, not the aggregate itself, and `==`/`!=` on it compare
pointer identity rather than structural content, unless its type declares `Eq` - as every array does (see
§5.2 E10). An unmarked struct or array is a plain value.

### 2.10 Type identity

**T27.** Two types are the **same type** if and only if:
- both are the same primitive (T4), or
- both are array types and satisfy T12 (element types and reference-shapedness agree), or
- both are function types and satisfy T22, or
- both are struct, enum, error types or traits declared with the same name in the same module,
  *and* agree on reference-shapedness (T25a) and, inside another type, on permission (T25b) — `Point` and `Point&` are different types, one an
  aggregate and the other a pointer to one, and converting between them is an assignability rule
  (§5.3 E12), not an identity one, or
- both are **anonymous** enums (`x enum { A, B }`, written where a type is) with the same cases in the same order,
  each case's payload of the same types, position by position (a payload's field names do not matter), or both are
  several results of the same types (D8c).

Any other pairing (different primitives, an array against a non-array, two structs with the same
field shape but different declared names, a declared enum against an anonymous one, etc.) is not the same type.
olang has no structural typing for declared struct, enum, or error types: identity is always by declared name and
declaring module, never by shape; only what has no name is identified by its structure.

**T29.** A **declared** type is nominal, including one whose underlying shape is a primitive (T4).
`type Meters I32` and `type Feet I32` are different types, and both differ from `I32`: a value of one
is not assignable to the other, and only an explicit conversion crosses between them. `Meters(x)` converts
into such a type exactly as `I32(x)` converts out of it (§5.11 E26); where the two share a representation
the conversion moves nothing. An undeclared primitive has no owning module and no name, so two occurrences
of `I32` remain the same type.

Nominality is what gives a named type an identity to attach methods to (§4.4 M19).

A type may be declared over a primitive, an array, a function type (T21b: `type Handler fn(e Event)`, held as
`Handler&`), or another declared type over one of those (`type Pct2 Pct`):
it is then a new name over the same representation and takes **none** of the other type's constructor (T29d),
destructor, `extends` (T29f) or methods. Declaring one over a struct, an enum, a trait or a generic type's instance
(`type Names List<String&>`) is a compile-time error - such a type has no representation apart from its identity; a
struct holding it as a field is the way to name one. A type declared over an array may not hold **itself** through its
elements - `type Nest Array<Nest&>`, or two such types each over an array of the other: its representation would be
spelled in terms of a type not yet declared, and it is a compile-time error at the declaration. A struct holding the
array (`type Nest struct(kids Array<Nest&>&)`) is how a value holds others of its own type.

**T29d (a constructor for a declared primitive type).** A type declared over a primitive may declare a
constructor, written after the type on the same line: `type Percent I32(v I32) [? errors] { ... }` (its checks D17).
It takes exactly **one** parameter, of the primitive it is declared over: the value being constructed. The
body is an ordinary block that may check it (failing through its own error list, so the call is then written
with `try`) or change it, and the parameter's final value is the result; `return` is rejected in it, as in any
constructor (C13). `Percent(x)` calls it **in place of** the plain conversion (T29), so it is the only way a
value enters the type. A **literal** entering the type - an initializer, an assignment, an argument, a returned
value - goes through it too: `p Percent = 150` is `Percent(150)`, the constructor run on the literal **while
compiling** (K1) and the literal standing for the value it gave, so nothing runs when the program does. A
constructor that fails on the literal, or that cannot be evaluated at compile time at all (it writes a global, say),
makes that a compile-time error at the literal - there is no `try` to write on a literal. The constructor written out
on a literal, where it can fail - `Radix(10)` - is the same: run while compiling, no `try` written, a failure a
compile-time error there; one that cannot fail is an ordinary call. And where the type **extends** its base (T29f), the base's arithmetic produces it
**without** running the constructor: the constructor checks how a value enters, not what arithmetic later makes of
it.

```
type Percent I32(v I32) {
    if v > 100 { v = 100 }        # Percent(150) is 100
}
type Checked I32(v I32) ? RangeError {
    if v < 0 { error RangeError.Negative }        # try Checked(x)
}
```

A declared primitive type takes no destructor and there are no references to primitives (T24): the value is
always copied, so there is no single instance for a destructor to release or a reference to name.

**T29a (a declared type over an array).** Nominality reaches an **array** too: `type String extends Array<Char>` is a
distinct type from `Array<U8>`, with its own identity and therefore its own methods. Its *representation* is
unchanged, so it indexes (E16), slices (E16a), reports `Len()` (E23), joins as text (E11b) where it is a `String`, renders under `$`
(E11a) and marshals across the `extern` boundary (X3) exactly as the array it is declared over. This is how
a built-in array type is given methods at all.

Three rules govern getting values in and out, and they are deliberately asymmetric:

- **A literal adapts**, exactly as a numeric literal adapts to a named numeric type (T6):
  `s String& = "hello"`. A literal is written at the point of use and has no type worth preserving.
- **A value does not.** One that already has a type keeps it; `String(v)` is how it changes, and the
  conversion is admitted whenever `v` would fit the underlying type — so it covers E12's promotions, not
  merely identical shapes. It moves nothing. **A conversion names its argument's storage**: where `v` is a
  variable, a field, an element, a slice or a reference a call gives (`Name(v.View())`), `Name(v)`
  is that storage read as `Name` - it may be written exactly
  where `v` may (T25c), a reference made from it borrows `v`'s storage and is checked against how long that storage
  lives (E12c), and a value declaration from it copies as any value declaration does (T7b). It is not a place an
  assignment may name. Fixed storage (T7d) is lent as a slice of it, and the conversion keeps a known length
  (T7c). Only a temporary `v` makes the conversion a value of its own - a conditional or a `match` of references
  among them (E28, S12b), whose values keep their own types. A conversion between an immut type and one that is not
  (`String(chars)`) is the exception: a copy (T13a).
- **A named type flows freely into its own underlying type**, with no conversion written: a `String` is
  usable wherever a `Array<U8>` is wanted. That direction discards a claim rather than making one, which is
  always safe — and it is the same latitude `I32(m)` already gives a named numeric, without needing a
  spelling for it.

**T29e (inherited array methods).** A declared type **extending** an array (T29f) has every method of the array it
is declared over (M19, M19d) beside its own: `s.Count(...)` on a `String` is `Array<U8>`'s `Count`, and a
`type Nums extends Array<I32>` sorts with `Sort`. An inherited method whose result is its receiver's own array
type gives the declared type instead: a `String`'s `Filter` is a `String`. An inherited method is never overridden:
declaring a method whose name an inherited one already has is a compile-time error - except the protocol methods the
compiler consults, `Eq`, `Hash` and `Str` (E10a, E10b, E11c), which a type extending its base may declare to replace
its base's. An inherited method meets a trait (G19) exactly as it answers a direct call - except an inherited `Hash`
beside an `Eq` the type declares itself, which could not agree with it: such a type declares its own `Hash` (E10b).
The same holds for a number extending its base (T29f).

**T29f (`extends`).** `type Name extends Base`, for a `Base` that is a numeric type or an array type, declares a type
that **inherits** its base: the base's methods (T29e; for a number, the prelude's methods on it - an `ExId extends
I64` has `Hash`, and the methods a numeric trait gives it, `fn (x T) Abs<T Number>() T`: the closed trait lists the
base and not the declared type (T31a), so the call is the base's, on the value read as its base, and a result of the
receiver's type variable is the declared type - `m.Abs()` on a `Meters extends I64` is a `Meters`; a `Char` (T29h) is
padded as text, never as its `U8`) and its built-in operators, each giving the declared type where it gives the base (`a + b` on two
`Meters extends I32` is a `Meters`). There is no dynamic dispatch and nothing is overridden. `extends` on a struct,
enum, trait or function type is a compile-time error: none has a base.

A declared type **without** `extends` inherits nothing it does not declare. It still reads as its base: it flows into
it (T6b), so it compares with `<` and `==`, and beside a base value or a literal it is its base (`p + 1` on a
`type Percent I32` is an `I32`). But no built-in operator makes a value of it: `+ - * / % & | ^ << >>`, unary
`-` and `~`, and `++`/`--` on it alone or on two of it are a compile-time error unless the type declares the
operator's method (E31). An array type's own operations - indexing, slicing, `Len()`, `for ... in`, `$` - are what
its value is, and belong to it with or without `extends`.

**T29h (`Char`).** The prelude declares `type Char extends U8`: one byte of text - a UTF-8 code unit, not a Unicode
character - and the type of a character literal. It renders as the character it is (E11a), as does a declared type
over it, where a `U8` renders as a number, has `U8`'s arithmetic (`'a' + 1` is `'b'`, T29f) and flows into `U8` and on (T6b), and has `IsDigit`,
`IsLower`, `IsUpper`, `IsLetter`, `IsSpace`, `ToUpper` and `ToLower` (ASCII). Unicode is a library's.

An array whose element type is a declared number with **no constructor** flows into an array of that number (E12) -
the same bits, and no constructor a write could bypass - so an `Array<Char>`, and a `String`, go wherever an
`Array<U8>` is wanted, as a reference (a view of the same storage) or a value; and `Name(x)` converts the other way
between two such arrays as it does between a declared type and its base, copying nothing - but to or from an immut
type (`String(bytes)`, T13a), where it is a copy. A `String` goes where an `Array<U8>` is wanted only as a value or a
read-only reference: nothing of a `String` is written (T29c).

**T29c (`String`, text).** The prelude (§4 M19d) declares `type String immut extends Array<Char>`, the text type, and
the text operations are its methods. A `String` **never changes once it is made** (T13a): no character of one is
written, and no `mut String&` is written; text that is written is an `Array<Char>` - text written in the program adapts
to one, a value its own copy (`chars Array<Char> = "abc"`) - or is built by a `StringBuilder`, and becomes a `String`
by `String(chars)`, a copy (left out where nothing could tell, D9i). An `Array<Char>` is no `String`: it goes where a
`String` is wanted only converted (`String(chars)`; a `StringBuilder`'s `b.ToString()`), and the diagnostic says so. `t.Bytes()` is the text's bytes as a read-only `Array<U8>&`, a view of the text itself with nothing copied (T29h: a `Char` is a `U8` of one layout). Text given as `Array<T>(n)`'s length is E12's mismatch, with help naming `t.Bytes()` and `c Array<Char> = t`. Text written in the program — a string literal, a `$` rendering
(E11a), a join (E11b) — **is a `String` by type**: where nothing adapts it, its type is `String`, as an integer
literal's is `I64` (T6a) - as a declaration's initializer with `:=`, as a method's receiver (`"  x ".Trim()`),
bound to a type variable (G9a), as the other operand of a `String` value in `==` or `!=` (`unit == "cm"`), and as an
operand of an operator a type declares (E31), so `"a" < s` calls `String`'s `Less` as `s > "a"` does.
Like a literal (T29a) it is a temporary with no type worth defending, so it still **adapts** to any other array of
bytes it is written against - an `Array<U8>`, an `Array<Char>`, or a declared type over one, in `==` too (`chars ==
"ab"`). Any other bytes become a `String` only by `String(bytes)`, a copy (T13a). A slice of a `String` is a
`String` (E16a), read-only, and a `String` goes wherever an `Array<U8>` is wanted to be read. A `String` is bytes: no encoding is checked. `String` declares `Eq`
(E10a), so `==` compares what two texts say, through a reference too.
A search that finds nothing fails rather than giving a position that is not one: `t.Find(sub)` and `t.FindByte(c)` give
where the first occurrence starts (`t.FindLast(sub)` the last), and fail with `TextError.NotFound` when there is none -
`try t.Find(sub) catch default -1` writes a fallback - as an array's `FindIndex(keep)` fails with
`ArrayError.NotFound` for no element `keep` holds for.

**T29b.** An array satisfies a trait (§2.11 T31) on the same terms as any other type, whether it is a declared
array type or a built-in one, whatever is known of its length.

**T28.** Nothing in this specification defines implicit conversion between types beyond T6. Where a
context (assignment, argument passing, return, comparison) requires two operand types to match, it
requires the same type under T27 unless a specific rule elsewhere states an exception.

### 2.11 Traits

**T30.** A trait declares a set of named method signatures and nothing else — no fields, no constructor, no
destructor, no storage:

```
trait-body ::= "trait" [ "extends" type-ref { "," type-ref } ] [ "for" type-ref { "," type-ref } ]
               "{" [ STMNT_END ] { ( method-sig | builder-sig ) STMNT_END } "}"
method-sig ::= [ "mut" ] IDEN func-sig { promise }      (promises: T30c)
builder-sig ::= IDEN "." IDEN func-sig                  (T30b)
```

`func-sig` is the parameter list, optional return type and optional error list of §3.4, written without a leading
`fn`. A signature ends at its line's end - one whose last token is a type's `>` or a reference marker's `&` too, as
L20a's declarations do - or at the body's `}`; two on one line are a compile-time error. Method names must be unique within the trait. A trait may declare no methods at all; such a trait is
satisfied by every type, built-in types included. The leading `mut` marks a method that needs a **mutable
receiver**, one that writes through to the value it is called on - the receiver half of D9's two axes.

A trait is a **constraint** (G19): it is written where a type variable is constrained - `fn area<S Shape>(s S)`,
`fn drain<I Iterator<E>, E>(it mut I&) E`, `type Map<K Hashable<K>, V>` - and, after `any`, as a run-time value's type
(§2.12, T32). Written bare it is never the type of a value, a reference, a parameter, a field, a local, an element or a
result, and writing it as one is a compile-time error naming `any`.
Code over a trait is generic (§12): compiled for each type it is used with, every call a direct one. A value of one
of several types is an enum of them (T17) where the set is closed and known, an `any` of a trait (T32) where it is
open; one thing that can be called is a function value (T21).

**T31.** A type `T` **satisfies** a trait `R` when, for every method signature in `R`, `T` has a method (§4.4 M19)
of that name whose

- receiver's type is `T` up to reference-shape (`T`, `T&` or `mut T&` — the latitude E12 gives any argument),
- receiver is a writable reference (`mut T&`) only if the signature is declared `mut` - a method that only reads its
  receiver meets a `mut` signature too, promising more than it asks,
- remaining parameters agree in count, order and type (T27), a parameter differing only in reference-shape
  included, since the call is a direct one and E12 borrows - and in each parameter's `mut` and a reference's
  permission (T25b), so a method never writes through what its trait only lets it read,
- return type agrees — both absent, or both present and the same type, a reference's permission included,
- error set (§7.1) is held by the signature's: every error the method can fail with - written or inferred (R1a) -
  is one the signature lists (R1b),
- `noreturn` agrees (D8e): a `noreturn` signature is met only by a `noreturn` method - generic code counts a call to it
  as leaving (D10a) - and a `noreturn` method meets a signature with no result and no errors, which it does all of by
  never returning (T22),

and, for every builder the trait requires (T30b), the type its parameter names has that builder (D19), a default
builder of a trait it satisfies included (M19e).

A private method name (M6) belongs to the module that wrote it, so only a type declared in *that* module, or a
built-in type it gives the method, can supply it - a type declared elsewhere that inherits the method through
`extends` (T29f) supplies nothing. A trait with a private method is therefore **sealed**: no other module's type can
satisfy it.

Satisfaction is **structural and implicit**: a type declares no intent to satisfy a trait, a trait names no
satisfying types, and satisfaction is decided from the two declarations alone, where a type variable is bound
(G19). Implicit satisfaction is what lets a module fit a type it did not declare to a trait of its own: under M19
only a type's declaring module can write its methods, so a declaration of intent would have to be made there too,
and could name only traits that module already knows; a built-in type has no declaring module at all.

**T30b (a builder required).** A trait may require a **builder** (D19) of a type its parameters name: `IDEN "."
IDEN func-sig`, the first name one of the trait's type parameters - `type Parsed<T> trait { T.Parse(t String&) T ?
ParseError }`. Its application `Parsed<X>` requires `X` to have a builder of that name whose signature agrees, on T31's
terms for everything but a receiver: parameters, result (the trait's variables substituted), errors held by the
signature's, `noreturn` alike. Generic code constrained by it calls the builder through the type variable: `fn read<T
Parsed<T>>(t String&) T ? ParseError { return try T.Parse(t) }`. A builder requirement is no method: a value's method
does not meet it, nor a builder a method's. A trait requiring a builder has no run-time value (T32): there is no
instance to dispatch on; writing `any` of it is a compile-time error.

**T30a (extends).** A trait may name traits it **extends**, after `extends`: `type Dwelling trait extends Shape, House
{ Name() String }`. Its methods are its own and every method of the traits it extends, at any depth, so a type
satisfies it exactly when it satisfies each of them and has its own methods too; satisfying `Dwelling` is satisfying
`Shape House` (G19) and more. An extended trait's application takes the extending trait's arguments
(`type Walk<T> trait extends Iterator<T> { }`). Each name after `extends` must be a trait - a type gives a trait
methods by declaring them, never by being extended - and a trait may not reach itself through what it extends; both are
compile-time errors at the declaration.

**T30c (promises on a trait's methods).** A trait's method signature may end with promises (T21c), as a function type
does: `type Shape trait { Area() F64 noalloc pure }`, `type Sink trait { mut Put(n Node&) keeps n }`. They name the
method's written parameters; its receiver has no name and is the method's home, so `keeps x` says the method may keep `x`
in the instance, as an adapter's receiver is its value's home (E31). Misuse is T21c's error, at the trait. The method's
**bound** is T22b's for its function type with the receiver first: without `borrows` or `noborrow` its result may borrow
from the receiver and from every reference parameter, `keeps x` adds that `x` outlives the instance, and the effect words
promise their facts. Every call through an `any` of the trait relies on the bound (T32b): it discharges the bound's
relations (O10c) and has the effect words' facts (G42) - with no effect word, anything. Each method a type gives the
trait's table where an `any` of it is made (its own or the default it takes, T32b) is held to the bound - its
obligations within the relations (T22b), its facts within the effect words - and a method doing more is a compile-time
error at the conversion naming T30c, the method and the word, with a note where an effect word is broken. A method
keeping a parameter in what a field of its instance refers to (the field's own binding, O23a) does what no word of the
trait can say, the receiver having no name: the error names what it does. A type meets a
trait as T31 says whatever the words: a constrained generic's call (G19) is a direct call, judged by the method's body.

**T31a (closed traits).** A trait may **list the types that satisfy it**, after `for`: `type Float trait for F16,
BF16, F32, F64 { }`. Such a trait is **closed**: a type satisfies it when it is one of the types listed - the very type,
so a type declared over one or extending it (T29, T29f) is not - and has the trait's methods (T31, T30a), and no other
type satisfies it, whatever methods it has. A closed trait listed takes in the types it lists (`type Number trait for
Integer, Float { }`), at any depth, each once; an open trait has no types to list and is a compile-time error there.
Each listed type must have the trait's methods, checked at the declaration (for a trait with no type parameters) - a
listed type without one is an error naming the type and the method. An instance of a generic type is listed with its
arguments (`for Box<I64>, Dot`); a generic type listed without them is G7's error at the declaration. Where a type variable is constrained by a closed
trait, a `match` on it (G15) whose cases cover every listed type needs no `case _`: only those types can bind it. A
trait with no `for` is **open**, met by any type with its methods, as T31 says.

**T35.** A method signature in a trait may not introduce type parameters of its own (§12): a type satisfies a trait
with one method per name, and a generic signature names a family of them.

**T35a (generic traits).** A trait may declare type parameters, after its name exactly as a struct type does
(G6): `type Source<T> trait { mut Next() T ? Exhausted }`. Its method signatures may use them, including in a
result alone. An **application** such as `Source<I32>` is an ordinary trait — its methods concrete — and two
applications are the same trait exactly when their arguments are (G16a). A constraint may name the application's
arguments as type variables, bound through the constrained type's methods (`<I Iterator<E>, E>` binds `E`, G9c). A
method of a generic type (`fn (b mut Box<T>&) Next() T ? Exhausted`) satisfies a trait through the
instantiation the receiver determines.

**T35b (built-in traits).** The prelude (M19d) declares `type Exhausted error { End }` and `type Iterator<T ? E> trait {
mut Next() T ? E, Exhausted }`, visible in every module: `Next()` gives the following value, and fails with
`Exhausted` once there are none - running out is an error like any other, never a flag beside a value - and with what
`E` holds where it can fail on its way (G1a): a file's lines are an `Iterator<String ? io.Error>`. `Iterator<T>` is an
iterator failing with nothing but `Exhausted`, and one failing with more does not meet it. It is what
`for ... in` walks besides an array and a range (S9a); code calling `Next()` itself writes
`v := try it.Next() catch Exhausted { break }`.
The prelude declares `type Indexable<T> trait { At(i I64) T  Len() I64 }` and, as its default (M19e), `Iter()`
giving an `IndexIter<T, C>` over positions `0` to `Len() - 1` of the collection `C` - so a type with `At` and `Len`
and no `Iter` of its own reaches the iterator defaults (`g.Iter().Count(f)`).

Every array has `Iter()`, giving an `ArrayIter<T>` - a fresh position at its start that satisfies
`Iterator<T>` - so code written over `Iterator<T>` takes an array as it takes any other collection
(`total(a.Iter())`); its `Rest()` is a view of the elements it has still to give, and `Advance(n)` moves it past at
most `n` of them, as that many `Next` calls would, giving how many it passed. An array reached writably also has
`IterMut()`, giving an `ArrayIterMut<T>` - the same walk over a writable view, so it may hand out elements holding
writable references, which a read-only walk may not (T25c); its `Rest()` is `ArrayIter`'s. There is no `Iterable` trait: a function wanting "anything that can be walked" takes
`it mut I&` with `I Iterator<T>` in its list and its caller writes `.Iter()` (G9c infers `T`). The prelude's defaults for
`Iterator<T>` (M19e) are `Some`, `Every`, `Count`, `Fold`, `Map` and `Filter` - the last two building a new `Vec` -
and `ToVec()`, a new `Vec` of every value left - `m.Keys().ToVec()`; each fails with what the iterator and its callbacks fail with - `E`, bound to their union
(G1a) - so it is called without `try` where neither can fail. `Sum`, `Count`, `Min` and `Max` go through `Fold`, which
`Take` and `Skip` give a fold of their own over an array's iterator (`Take` over an `Indexable`'s too) - a counted loop
over what it has left, the same values, the iterators left where `Next` would leave them. The adapters (`Take`, `Skip`, `Enumerate`, `Zip`,
`Chain`) fail as the iterators they wrap do. So do the walks of the same shape, each failing also with what its callback
fails with: `TakeWhile(keep)`, the values up to the first `keep` does not hold for (which ends the walk and is not
given); `SkipWhile(keep)`, the values from that first one on; `StepBy(n)`, the first value and every `n`-th after it,
`n` a `StepSize` - a declared `I64` whose constructor fails with `StepError.BadStep` below one, a literal checked while
compiling (T29d) as a `ChunkSize` is; `FlatMap(f)`, the values of the iterator `f` gives for each value, one walk after
another, each made when the one before it has run out; and `Partition(keep)`, two new `Vec`s as two results (D8c) -
the values `keep` holds for and the rest, each in order. A third round: `Scan(init, f)`, each running value `f` gives
from `init` (`f(init, x0)`, then `f` of that and `x1` ...; `init` itself not given); `GroupBy(key)`, a new `Map` from
each key to a new `Vec` of the values that have it, in order, the keys in the order first met (`key` called once per
value); `ChunkBy(same)`, the runs of consecutive values `same(previous, next)` holds for, each a new `Vec` built where
its `Next`'s result lands; `Dedup()`, the values with each run of equal ones (`==`, E10) given once; `Unzip()`, a walk
of `Zipped<A, B>` taken apart into two new `Vec`s as two results; `Sum()` and `Product()`, every value added from `0`
and multiplied from `1` in `A` - `<A Number = T.Accumulator>` (G4a, G4b), so the type the call is wanted as, else `T.Accumulator`
(G32), or the one written, `it.Sum<U8>()` - wrapping in `A` as `+` and `*` do; a sum of none is `0`, a product `1`; `Last()`, the last value; and `Nth(n)`, the value at position
`n` counted from `0` - the last two failing with `Exhausted` where there is none (and `Nth` for a negative `n`). A type
with `At` and `Len` has, beside `Iter()`, the default `Reversed()`, a `ReversedIndexIter<T, C>` over positions
`Len() - 1` down to `0`, read at each step (so `for x in v.Reversed()` walks a `Vec` backward); `Cycle()`, a
`CycleIndexIter<T, C>` over positions `0` to `Len() - 1` and round again without end (an empty one gives nothing);
`LowerBound(x)`, in elements sorted by `<`, the first position whose element is not below `x` (`Len()` where all are) -
a binary search; and `BinarySearch(x)`, the first position whose element is `==` to `x`, failing with
`ArrayError.NotFound` where there is none.
The prelude also declares `type Generator<T ? E> struct(next (fn&() T ? E, Exhausted)) { next }`, whose `Next()` calls
`next`: what a generator gives (D18), and an iterator made of any such function value. A copy of a `Generator` is a
second name for the same walk, as a `Vec`'s copy is the same `Vec`. Beside it, `type ViewGenerator<T ? E> struct(next
(fn&() T& ? E, Exhausted)) { next }`, whose `Next() T& ? E, Exhausted` gives a read-only reference living where the value
it is called on does (the one result the compiler knows to be handed back from its receiver, which its body - a call
through a function value - cannot show): what a generator whose elements are borrowed gives (D18c). And `type
HoldingGenerator<T ? E> struct(next (fn&() T ? E, Exhausted)) { next }`, whose `Next() T ? E, Exhausted` gives a value
whose references live where the value it is called on does, known the same way: what a generator whose elements are
values holding views of what a parameter refers to gives (D18c).

**T35c (the numeric traits).** The prelude declares three closed traits (T31a) naming the built-in numbers (T4):
`type Float trait for F16, BF16, F32, F64 { }`; `Integer`, every integer type of every width, `I1` to `I128` and `U1` to
`U128` (T4a), listed one by one, a line of sixteen widths at a time; and `type Number trait for Integer, Float { }`. `Bool` satisfies none of them, and no type a program declares
satisfies one - `Char`, `type Meters extends I32` and `type Dist extends F64` are types of their own - so code
constrained by a numeric trait may pick its behaviour with `match T` over the built-in types alone, with no `case _`.
Generic numeric code says which numbers it takes - `fn mean<T Float>(a Array<T>&) T`, or a default on the numbers
themselves, `fn (x T) Sqrt<T Float>() T` (M19e) - so a call with any other type is an error at the call naming the
trait (G19); a literal reaching such a variable takes a type that meets it (G9a), so `root(4)` with `fn root<T
Float>(x T) T` is `root` at `F64`. The prelude's own methods on
the numbers are listed in §4 M19d.

**T36 (no type punning).** Storage is never read as a type other than the one it was written as. There is
no union, no cast between a reference and anything else, and no reinterpretation of one type's bytes as
another's: a numeric conversion (E26) produces a value, a float's bit pattern (E33) is read from a value and is a
value, never a view of the storage holding the float, an `enum` (§2.5) reaches a payload only through
the case its tag selects, and `&` (T24) is typed. Two accesses of different types therefore never overlap,
except where an external function writes storage handed to it (X3b), which this language does not
describe. A declared type over a number (T29) is stored as its base is - T29h's view of an `Array<Char>` as an
`Array<U8>` reads what was written - while every numeric primitive (T4) is a storage type of its own, two of one
width included: `U8` storage is never read as `I8`, nor `F16` as `BF16` or `U16`. A reference (T24) is a storage type too:
storage holding one is never read as a number, a descriptor or anything else, nor theirs as a reference.
A C union's members (X18a) are no exception: they are no places, only values copied out of the union's bytes and
into them, so a member is read as the type it is read as, never through a view of the storage.

This is a property an implementation may rely on when deciding whether two accesses can refer to the same
storage.

### 2.12 Run-time trait values (`any`)

**T32 (`any`).** `any-ref ::= "any" type-ref` names a **run-time trait value**: `any Shape&`, `any Iterator<I64>&`,
`mut any Widget&` (writable: its `mut` methods may be called, T31), `any Shape?&` (nullable, T2c). The `type-ref` names a
trait - an application of one, with its arguments (T35a) - and carries the reference marker, which is required: an
`any` is always a reference, and `any Shape` with no marker is a compile-time error, as is `any` before anything but a
trait. The marker is the instance's, as on any reference: `&`, or `?&` for one that may be null; where it lives is inferred (§8).
`any` is a keyword (L9); it begins a type only where a type is written.

An `any R&` is a reference to an **instance** of some type satisfying `R`, decided when the value is made, with the
methods `R` declares: its value is two words, a reference to the instance and a reference to a static **table** - one
per pair of a type and a trait, holding for each method of `R` (and of every trait it extends, T30a) the function the
instance's type meets it with, its own method or the default it takes (M19e). It is a reference type everywhere: a
parameter, a result, a local, a field, an element (`List<any Shape&>`), a type argument (G11); it lives where its
instance does, and §8 holds it as it holds any reference - its instance is never reclaimed while it is in use, and
nothing about where the instance lives is decided at run time. Two `any` types are one type exactly when their traits
are one trait, with the same marker and permission (T27, T25a).

**T32a (making one).** Where an `any R&` is wanted - an initializer, an assignment, an argument, a stored element, a
returned value, wherever E12 fits a value to a type - a value of a type `T` that **satisfies** `R` (T31; a closed trait's
member, T31a) becomes one, `T` its instance's type:
- a **struct or enum variable** - a place: a local, a parameter, a field, an element - is **borrowed** (E12c): the
  `any` names that very instance, sees the changes made to it, and lives no longer than it (§8); a `mut any` needs a
  place that may be written (T25b). A reference to a `T` gives what it names, the same way;
- a **temporary** - a constructor call, an enum case, a call's result, any other expression - is built where the `any`
  lands (O18a), as a temporary given a reference is;
- a **number**, a `Bool`, a `Char`, a type declared over one (T29), and an **array** (text among them) are **copied**:
  their value, from a variable too, is put in new storage built where the `any` lands - there are no references to
  numbers (T24), and an array's elements are copied with it (T7b). An array is copied unless it is provably new
  storage built where the `any` lands - an array literal, a fill, a comprehension, written text, a call's array result
  (T7b), a conversion of one of these - so a variable, a slice, a conversion of either to a type declared over it
  (`Lab(s)`, which elsewhere names its argument's storage, T29a), and a conditional, a match or a `try` any of whose
  values (a `catch default` among them) is one of those, or constant data, are copied. The
  copy's elements still name what they named, so what they refer to must outlive where the `any` lands, as an array
  literal's elements must (O25c) - a compile-time error at the value otherwise;
- `null` into a nullable `any`, and an `any R&` of the same trait, which is itself (a reference copied, S4a).
An `any` of another trait is never converted - not to a trait its trait extends, nor from one: a value is made an `any`
from its own type, once. A type that does not satisfy `R` is a compile-time error at the conversion naming the first
method it lacks.

A call through the table knows only `R`'s signature, so where `T` meets `R` for an `any`, each method the table holds
must do no more than the signature's bound (T30c): one carrying a scope obligation the bound does not allow (O10b -
storing an argument into its receiver where no `keeps` says so, handing back storage of an argument `borrows` leaves
out), or doing what an effect word of the method rules out, is a compile-time error at the conversion naming the method
and the word that would say it; called directly, or from generic code (G19), it is fine. A default of `R` introducing type variables of its own (M19e) is not
in the table (T35): it is reached as T32c says. A default whose result holds its receiver by value - an adapter that
keeps a copy of the iterator it is made from (`Take`, `Skip`, `Enumerate`, `Zip`, `Chain`, `TakeWhile`, `SkipWhile`,
`StepBy`, `FlatMap`), a `List` of it, which
holds its elements behind its reference to its state, or a function value giving it (`fn&() G`) - has no copy to keep of an
`any`, whose instance is of a type not known there: calling one through an `any` is a compile-time error at the call,
naming the instance's own type as where to call it. A default the table holds is instantiated for `T` only where some call
through an `any` of `R` in the program reaches it: so a type a default does not fit - its constraint (a `T
Number` in its list) or its body (`Min`'s `<`) - is an instance for every other method, and where a call does reach that default
it is a compile-time error at the conversion, with a note at the call. Which defaults some call reaches is a fact
about the whole program, so a table's functions are defined with the instantiations, in the root's object (B3d): an
object of another module, reused by a later program that reaches another default (B3i), never holds one of them.

A trait's type argument may be a type variable (`any Iterator<T>&`, in a generic function or a generic type's field):
it is substituted with the rest of the type in each instantiation, binds `T` at a call (G9), and counts as the
variable's appearance in a parameter (G4).

**T32b (calls).** `s.M(args)`, `s` an `any R&` and `M` a method of `R` or of a trait it extends, calls the function the
table holds for `M`: one indirect call, its arguments, result and error set those of `R`'s signature, its receiver the
instance - an argument left off takes the default `R`'s signature writes (D8a), whatever the instance's own method's
says. A `mut` method is called only through a `mut any R&` (T31). A default of `R` (M19e) is called the same way,
through the table, so the instance's type's own method of that name is the one that runs. Nothing else is reached
through an `any`: no field, no method `R` does not declare, no operator (`is`, T33, is no operator of the instance's), no `Len()` or `[i]`. A task
calls a function or a function value (P1), never through a table: `spawn s.M()` is a compile-time error naming
`spawn fn() { s.M() }`.

A trait's method states no requirement (D17): the method the instance's type supplies - its own, or a default's -
checks its own, as every call of it does.

**T32c (an `any` satisfies its trait).** The type `any R&` satisfies `R`, and every trait `R` extends (T30a), and
nothing else, whatever its instance's type does: a type variable constrained by such a trait may be bound to it (G19),
so generic code takes an `any` - `fn total<S Shape>(xs Array<S>&) F64` with `S` the `any Shape&`, each call inside
dispatched through the table. A default of `R` introducing type variables of its own (`Fold<U>`) is instantiated with
its constrained variable bound to the `any`.

**T33 (identity and text).** `a is b` on two values of one `any` type is **identity**: the same instance, whatever `Eq`
the instance's type declares (E10d); `a == b` is a compile-time error naming `is` - instances of two types have no
contents in common (E10); `s is null` asks whether a nullable one holds none (E10c). `$s` renders the instance, as `$` renders a value of its type (E11a) - a `Str` it declares included. An `any`
has no `Hash` (E10b): it is no `Map` key.

**T34 (closed traits: `match` and `as`).** The instance's type of an `any` of a **closed** trait (T31a) may be asked
for. A `match` on one takes **type cases**, `case-alt ::= path [ type-args ] ( IDEN | "_" )` - a member's name, with
its type arguments where it is an instance of a generic type (`case Box<I64> b`; written without them it is G7's error
at the case), then the name it binds:

```
match w {
    case Button b { b.Press() }
    case Slider s { s.Move(1) }
}
```

`case T b` is selected when the instance's type is `T`, a member of the trait, and binds `b` to the instance itself -
a reference to it with the `any`'s permission (`Button&`, `mut Button&` from a `mut any`; for an array its storage in
the `any`), or, for a number, a `Bool` or a `Char`, a copy of its value - visible to the clause's guard (S13e) and
body; `_` binds nothing. A type case binding a name is its clause's only alternative; type cases binding `_` may share
one (`case Button _, Slider _`). The type cases must cover every member of the trait, or the match carries a
`case _` (S13a's rule, S13f); a type that is not a member, or one named in two unguarded clauses, is a compile-time
error. A null `any` matches no type case (S13: it aborts where nothing else takes it). `w as Button` gives the instance
as a binding would, and fails with `CaseError.WrongCase` when the instance is of another type (E32's rule), covered by
a `try` or a `!` as an enum's `as` is.

An `any` of an **open** trait is used through its methods alone: a type case or an `as` on one is a compile-time error -
its set of types is not written down, and a method the trait lacks is what to add.

## 3. Declarations

### 3.1 Top-level structure

**D1.** A module (source file) is a sequence of zero or more top-level declarations, in any order:

```
top-decl ::= type-decl | import-decl | error-decl | func-decl | builder-decl | var-decl | test-decl
           | extern-decl | export-func-decl | top-if | top-assert
```

`import-decl` is specified in §4; `test-decl` in
§10.4; `extern-decl` and `export-func-decl` in §11 (X1, X10, X12); `top-if`, conditional compilation, in §10.5 (B9). The remaining four are covered below.
Declaration order within a module is not significant: any top-level declaration may refer to any
other, declared earlier or later in the same file, and to any name reachable through an import
(§4).

### 3.2 Namespaces

**D2.** Each module has three independent sets of names, each requiring uniqueness only within
itself:

- **types** — struct, enum, and error type names (§2.4–§2.6);
- **vars** — function, external function (§11 X1), and global variable names, sharing one set (no
  two of these may share a name; see D7);
- **imports** — import alias names (§4.2).

Declaring two entries with the same name in the same set, within the same module, is a compile-time
error. So is a type sharing its name with a function, an external function or a global of the same module, or with
the prelude's types (§4 M19d) or a built-in one (a primitive, `Bool`, `Array`): within a module a name means one
thing, which is what lets a case written be told from a value exactly when its name names a type (E32). An import alias's
name is reserved apart (§4.6 M20).

**D3.** A local variable (a parameter, or a variable declared inside a function or test body, §3.5)
occupies a nested scope, distinct from its module's own `vars` set. A local declaration must not
reuse a name already declared by an *enclosing* local scope of the same function (including that
function's own parameters) — that is a compile-time error, not shadowing.

**D3a.** There is **no shadowing** at all: a local declaration or a parameter may not reuse a name its
module declares in its `vars` set (a global, a function or an external function), the name of a build
constant (B10), a constant of the prelude (`Pi`, `Euler`, `Inf`, `NaN`, §4 M19d), or the name of a type it sees -
one its module declares, one of the prelude's (§4 M19d), or a built-in one (a primitive, `Bool`, `Array`); each is a
compile-time error. A module is what keeps a namespace small enough to manage,
so within one a name means one thing everywhere — which is also what lets a condition be read before its
scopes are known (S8b), and a case written be told apart from a value (E32). Names another module declares are reached only through an import alias, so they
never collide with a local.

**D3b (every local is read).** A local declared in a body - by a declaration (`x := e`, `x T = e`, `x T`), one of
several names declared at once (`q, r := f()`), a `for` loop's or a comprehension's names, or a case's binding (S13b) -
is read somewhere in its scope: its name written anywhere but as what an assignment, a compound assignment or an
increment changes (`n = 1`, `n += 1` and `n++` read nothing; `n.f = 1` and `n[i] = 1` read `n`, the place written
through it). One never read is a compile-time error naming it, saying to leave the declaration out - or, for a name that
holds a place only (a loop's, a case's, one of several results), to write `_` there: `for _ in range n`, `for _, x in
xs`, `_, r := divmod(a, b)`, `case Shape.Rect(w, _)`. Not judged: a parameter (a function type or a trait method may
name what an implementation does not read), a constructor's fields (C2a), a catch clause's name (R11b), a declared
local whose type has a destructor (C7) - the close of its scope is what it is held for - or whose declaration did not
check (its error said already), and a local of a body nothing checks (a branch the build leaves out, a generic never
instantiated). A name in the text of a branch the build leaves out (S8b) counts as read. These errors are said only of a
program in which no other error is found - by the checker or by a later pass (section 8's, M19g's): a read may be what another mistake left out, or sit in code that mistake
keeps from being checked. In scripting mode (B3g) one is a warning instead, and the program runs.

### 3.3 Type and error declarations

**D4.** `type-decl ::= "type" IDEN [ type-params ] [ decl-word ] [ "packed" ] [ "extends" ] type-expr [ prim-ctor ] [ STMNT_END ]`
(`extends`: T29f; `decl-word ::= "immut" | "unique"`, T13a, T13b, and `"packed"` right before a struct body, T13c -
keywords, L9), with
`prim-ctor ::= "(" param-list ")" [ "?" error-list ] block` valid only over a primitive (T29d), where `type-params`
(§12.3 G6) declares type parameters and is valid only for a
struct type, and `type-expr` is defined in
§2.1; the struct shape (T13) is specified fully in
§9. A name followed by `error` begins an `error-decl` instead (D5, T19). The declared name enters
the module's `types` set (D2) and is visible throughout the module, and, per §4.3, outside it if
capitalized.

**D5.** `error-decl` (`type Name error ...`) is specified in §2 T19 and T19a. Its declared name also enters
the module's `types` set (D2) — an error type and a struct/enum type may not share a name within
one module.

**D6.** A named struct or enum type may embed itself (directly or through a chain of other named types) only
through a reference marker at some point in the chain (T16, T17d). An error type references nothing but, as a named
set, error types, their words and other sets (T19a).

**D4a (type members).** A **type member** is a type declared in another type's namespace, written after its owner
and a `.` as a builder is (D19):

```
member-decl ::= "type" owner "." IDEN [ type-params ] "=" type-expr [ STMNT_END ]     (an alias)
              | "type" IDEN "." IDEN [ decl-word ] [ "packed" ] type-expr              (declared in place)
owner       ::= IDEN [ type-args ]
```

```
type T.Accumulator<T Number> = T     # the prelude: a default for every Number
type U8.Accumulator = U64            # the prelude: U8's own, overriding it
type Percent.Accumulator = U64       # a program's type, in Percent's module
type Box<T>.Item = T                 # every Box's, each instance reading it with its own T
type Account.Json enum {             # a type declared in place, named Account.Json
    UserID = "id"
    Name
}
```

The **owner** is what a builder's is (D19): a struct, an enum, a type declared over another or an extern type its own
module declares; in the prelude (M19d) also a built-in type or one of the prelude's; or a type variable constrained by
a trait the module declares (the prelude: any of its traits), which makes the member a **default** of that trait
(M19e): every type satisfying it has the member, `type T.Accumulator<T Number> = T` every number's. A generic owner is
written over its variables, one name per parameter (`type Box<T>.Item = T`); the member is every instance's, each
reading its type with its own arguments. A declaration anywhere else - another module's type, a built-in type outside
the prelude, an owner with types for arguments - is a compile-time error naming the rule.

The **alias** form names a type; it declares none. `Owner.Name` is that type wherever it is written, read with the
owner's variables (or the trait's) bound to the type it is read through: `U8.Accumulator` is `U64`, `F8E4M3.Accumulator`
`F8E4M3`. The form **declared in place** declares a new nominal type named `Owner.Name`, of one owner that is no generic
and no type variable, with a struct or an enum body: it has everything a type declared by D4 has - its rendering by `$`,
its symbol name, reflection (its fields and cases read by G32-G35), its methods (`fn (j Account.Json) ...`), and its
place in documentation and an editor's symbols.

A member lives in its owner's namespace beside the builders (D19), an enum's cases and what the language reads through a
type's name, and in no set of D2's: a member named like a case, a builder or one of those names is a compile-time
error, and so are two members of one name of one owner. **A type's own member overrides a trait's default** of that
name, as its own method overrides M19e's default (`U8.Accumulator` is the prelude's `U64`, not the default's `U8`);
two defaults reaching one type with one name are an error where it is read. A member is never inherited through
`extends` (T29f): `Percent extends U8` has `T.Accumulator`'s default (`Percent`) unless it declares its own. Its first
letter makes it public or private (M6). `Owner.Name` for a member the type has none of is an error naming the members it
has (G38).

### 3.4 Function declarations

**D7.** `func-decl ::= "fn" [ receiver ] IDEN [ fn-type-params ] func-sig body` (`body`, S1b: a block, or `:` and one statement on its line), with
`receiver ::= "(" param ")"`.
The declared name enters the module's `vars` set (D2). `block` is specified in §6.1. `fn-type-params` lists the
function's own type variables (§12.2 G3).

A `receiver` makes the declaration a **method** (§4.4 M19): its `param` becomes parameter 0 of `func-sig`,
ahead of those in the parameter list, and is in every other respect an ordinary parameter — `mut`, a
reference marker and a scope tag read exactly as they do there. A declaration without a receiver is never
a method, whatever its first parameter's type.

**D8.** `func-sig ::= "(" param-list ")" ( [ ret-type ] [ "?" [ error-list ] ] | "noreturn" )`, where:

```
param-list      ::= list(param)                         (L18a)
param           ::= IDEN ( type-expr | "..." type-expr ) [ "=" expr ]   ("...": D8g)
ret-type        ::= result { "," result }                (on one line; several results, D8c)
result          ::= type-expr
error-list      ::= error-list-item { "," error-list-item }     (on one line)
error-list-item ::= alias-chain IDEN [ "." IDEN ]
```

The return value comes first (`ret-type`, bare - no marker of its own), and the error set (if any)
follows it, marked with a leading `?`: the marker attaches to the error set, not the return type, so
`fn f(...) T { }` (a return value, no errors) and `fn f(...) ? ErrA { }` (errors, no return
value) are both unambiguous with nothing but an optional bare type-expr ever appearing before the
`?`. `ret-type`, when present, is the function's success type (the type of a normal `return`ed
value); a function with no `ret-type` returns no value (bare `return`/fall-through only).
`alias-chain IDEN` (§4.4 M8) never carries an array suffix or reference marker in this position
(§2.6's error types are never array or reference-shaped, unlike the general `type-ref`, T24). Each
`error-list-item` must name a declared error type (§2.6), one of its words (`ListError.Empty`, R1c), or a named set
(`LoadError`, T19a), which stands for its members. `?` with
nothing after it declares an **inferred** error set (§7.1 R1a); a list declares those types and words and nothing else.
See §7 for what a `error-list`'s combined set means. A function type or a lambda (T2, D16) written as an item of a
list takes one result and one error item, and a function type of several is parenthesized whole there (L18c):
`f (fn&(I64) I64 ? ParseError, io.Error)` as a parameter, `g fn&(I64) I64 ? ParseError, io.Error` as a field or a local.

**D8e (`noreturn`).** A function whose signature writes `noreturn` where a result would stand (`fn Exit(code I32)
noreturn`) **never returns to its caller**: no path through its body may reach a `return` or fall off its end. Its body is
checked as D10a checks a body owing a result - every path must leave - with no `return` admitted: a path leaves by a call
to a `noreturn` function or through a `noreturn` function value, by `unreachable` (S16d), or by a `for { }` with no
`break` of its own. It declares no error set (an error is a way back to its caller), so whatever can fail inside it is
handled there. A call to a `noreturn` function, written as a statement, leaves for D10a; and as an expression it fits
wherever a value of any type is expected - `catch default os.Exit(2)`, `x I64 = Fatal("no x") if bad else 3`, an
argument, a `match` value (`case 1: os.Exit(5)`) - since control never arrives where the value would be used; so does
`unreachable` written as a value (S16e). Beside
other values (E28, S12b) it gives way to theirs, and a conditional or `match` all of whose values are such calls fits
wherever a value is expected too; as a generic argument it takes no part in inference (G9a), as `null` takes none. A
`noreturn` call written in a value position has no type of its own, so no diagnostic names one: where it does not fit
(`:=`, below) it is said that it gives no value. `noreturn` is not a type: no variable,
parameter, field, element or type argument is `noreturn`, and `:=` from such a call is a compile-time error (D15). A
function type may write it too (`fn&(I32) noreturn`, T21); a `noreturn` function fits such a type, and also one with the
same parameters, no result and no error set, which it satisfies by never returning (T22). A method and an `extern fn`
may be `noreturn`, and so may a trait's method signature (T31); a constructor, a destructor, an operator method (E31), a
lambda (`fn() noreturn { ... }` is a compile-time error - a lambda's type is inferred, D16b, and a function type
expected of one says no more than its parameters and result) and `main` may not.

**D8c (several results).** A `ret-type` of two or more types, written bare - `fn divmod(a I64, b I64) I64, I64` -
declares that the function returns **several values**, one per type, in that order. Each result is an item of the
results' list (L18a), so a result that is itself a function type of several results or error items is parenthesized
whole (L18c): `fn adder() (fn&(x I64) I64, I64), I64`. They are not one value: there is no
tuple type, and a call returning several values may appear only

- as the right-hand side of a **destructuring** statement (S4b),
- as the `expr` of a `return` in a function declaring the same results (S15), which passes them on whole,
- after `spawn` with one target per result (P1g),
- as the **only** argument of a call (D8d), or
- alone as an expression statement (S3), discarding them.

Anywhere else — an initializer, an operand, one argument among others — it is a compile-time error. Two values
held together as one value are a `pair.Pair` (standard library `std/pair`, M19d); there is no tuple type and no anonymous struct type. Each result is
checked on its own terms everywhere a single value would be: its type, its scope tag (§8: every built
result is in the one result scope, O13/O14), and its fit at the target.

**D8d (passing several results on).** A call returning several values written as the only argument of a call
— a function, a method, a constructor, an enum payload or a conversion — passes its results as that call's
arguments, the first result to the first parameter and so on: `add(divmod(17, 5))`. The inner call is evaluated
once, before the outer one. There must be exactly as many results as the outer call takes arguments (a
parameter's default is not used), and each result is checked against its parameter as any argument is (E12),
including the scope its parameter gives it (§8 O18a: a result built in the inner call's result scope lands where
the outer call's parameter says). The inner call may be a `try` (E24), though several defaults stay confined to
destructuring and `return` (R9a). To pass some results, or others beside them, destructure first.

**D8f (a result's length is inferred).** *(not yet implemented: a declared function's array result has a length known
only at run time.)* A declared function's array result - a value `Array<T>`, a reference to one,
or one of several results - has a **known length** (T7c) when every `return` in its body gives one of the same known
length; it is inferred from the body, never written, as a function's error set is read off its body. Calls are
followed: a `return f(x)` gives what `f`'s result gives, and a set of functions calling each other settles together,
a result that only such calls give before any other return has decided it counting for nothing, so a recursion
ending in a fixed length has that length. A return of a length known only at run time, or two returns of different
lengths, make the result's length a run-time one. A generic function's, and an instance's (G29), is its own. The
caller then holds the result as fixed storage (T7d) where it keeps it, and a result of known length is returned in
place, as a struct is (T7b). A function made a **value** (T21) has its written signature, which carries no length: a
call through the value gives a result whose length is known only at run time, built where the call's result lands.

`_` is not a name: it discards a value in a destructuring or `spawn` target list, and declaring a
variable, parameter or global named `_` is a compile-time error.

**D8a.** A parameter may declare a **default value** with `= expr`. `expr` must be **computable at
compile time** (§13 K1): a literal, or any expression the compile-time evaluator can compute, including a
constructor call (`p Point = Point(0, 0)`). It is evaluated on behalf of callers the declaration cannot
see, so it must have a value and no other behaviour - it reads no mutable global, calls no `extern fn`,
and builds nothing with a destructor. It is checked in the declaring module, and one that cannot be
computed is a compile-time error naming what stops it. A literal default fits its parameter's type where it is written,
whether or not any call leaves it out (`n Node& = null` is an error, T2c). A literal default for a parameter whose type is a type
variable (`alpha T = 1`) has no type to fit there: it is fitted at each call against the instantiation's type, adapting
as a literal argument does (G18), and a call whose instantiation it does not fit is the error. A default may read the
length of a by-value array parameter before it (`k I64 = a.Len() * 2`), which is a constant in each instance (G29): it
is then each instance's, computed with that instance's length and checked where a call omits it. A `null` default refers to nothing, so it fits whatever scope a call
binds its parameter to. A default may also read the **parameters before it** (the receiver among them), and only
those: `fn Tiny(qwen3 Bool, seed U64, tied Bool = qwen3)`. Each such name is the value the call gives that parameter -
written, or its own default - and the call evaluates every argument before the default once, in order, before the
default (a constructor's defaults the same, C1). Such a default is computed at each call, as its arguments are. Every
default is checked where it is written, whether or not any call leaves it off; one of a generic or an instance's
method is checked at each call that leaves it off (G16). At each call that omits it, a default is that call's argument as if written there: a temporary
it builds is built where that call builds its argument (§8 O18a). Its names still mean what they mean at the
declaration, whichever call it stands in: a name the declaration's module gives a meaning - a global, a type - is
never one the calling code has in scope, so a caller's own local of that name is not the default's. The one thing a
default reads of the call is where it is: `Place.Here` in a default is the call's place (E40).
A lambda in a default captures nothing (a default has no locals); the calls of one module (or of one instantiation,
G16) share the one made for them, which is a function of that module's code wherever the default was declared.

**D8b.** Defaulted parameters must be **trailing**: once one parameter declares a default, every
parameter after it must too. A call may then omit any number of trailing arguments (E14), and may reach
past a defaulted parameter with the `default` keyword (E14a). The same rules apply unchanged to a
constructor's own `param-list` (§9.1 C1) and to a function type's (T21d).

**D8g (variadic parameters).** A parameter written `xs ...T` is **variadic**: a call gives it any number of arguments
of type `T`, none included - `fn sum(xs ...I64) I64` is called `sum()`, `sum(1)`, `sum(1, 2, 3)` - and inside the body
`xs` is a read-only `Array<T>&` holding them in order (T25b), its length the count given. It is the last of its
function's parameters but the defaulted ones (D8b), which then follow it and are given by name (E14b) -
`fn Exec(args ...String&, dir String& = "")` is called `Exec("ls", "-l", dir = "/tmp")` - so a function has at most one,
it has no default, and the parameters before it are required. (The one parameter that may follow it without a default is
the value of a `SetAt` or `SetSlice`, E31e: `fn (t mut T&) SetAt(i ...I64, v E)`, called `t.SetAt(1, 2, v)`.) Every argument by position from its place on, up to the
first argument by name, is one of its arguments; each is checked against `T` as an argument is (E12, a literal adapting
as it would there, T6). They are evaluated in the order written, after the arguments before them and before those by
name (S4, E14b), and held as a **fixed array in the caller's frame** (T7c) - no storage made, lent to the call (E12) for
as long as it runs. An existing array of `T` - of a known length or not, a slice, `v.View()` of a `Vec` - is passed on
whole with `...a` written as all of the variadic parameter's arguments: `sum(...xs)`; `...a` beside other arguments
there, or anywhere but a variadic parameter's place, is a compile-time error. A generic's `T` is inferred from the
arguments as from any (G9: `fn largest<T>(first T, rest ...T) T` gives `largest(3, 9, 2)` an `I64` and
`largest("b", "a")` a `String`). A method, a lambda and a function type may have one (`fn&(xs ...I64) I64`, T21); a
function type's says how a call through it is written, and the value either way is a function taking the array, so a
function fits a function type of either form (T22). A constructor, an enum case's payload and an `extern fn` (whose
variable arguments are C's `...`, X21) have none - a compile-time error naming an array parameter. `explain`, `doc` and
`$` of a function type write it `...T`.

### 3.4.1 Requirements

**D17 (requirements).** What a function, a method or a constructor **requires** of its callers is read off its body:
the asserts and **checks** its body begins with, up to the first statement that is neither, each whose condition
reads a parameter or the receiver, are its **requirements** (one reading neither - a reflected member of a type
variable, a constant - asks nothing of a call, and S18c decides it where it is written). A check is an `if` with no `else` whose branch does nothing but raise the prelude's `ArgumentError` (§7.6), in either
form (S1b):

```
fn pick(x I32, y I32) I32 ? {
    if not y > x: error ArgumentError.Invalid("pick: y > x")
    return y - x
}
fn half(n I64) I64 {
    assert n % 2 == 0
    return n / 2
}
type Percent struct(v I64) ? {
    if v < 0 or v > 100: error ArgumentError.Invalid("Percent: v in 0..100")
    v
}
```

An assert's requirement is its condition; a check's is its condition false - `if not C` requires `C`, `if C` requires
`not C`. Nothing is written for a requirement besides the statement itself, and it means nothing more than the
statement does: the body checks it at run time as it checks any statement, in every build, an assert failing as S17
says and a check raising its error as any `error` statement does (R3, its `ArgumentError.Invalid` carrying the text it
was given, T19b). A function whose check raises `ArgumentError` can fail, so it writes `?` (R1d), and a written set
lists it (R3). `olang explain`, `olang doc` and the language server show each requirement under its function as
`# requires: C` (B11b), and `olang api` compares them (B21). A scope relation is never a requirement: what a body
needs of its parameters' scopes is inferred from it (§8 O10b) and held at every call (O10c).

**D17e (deciding a requirement while compiling).** At a call whose arguments are all values the evaluator computes -
literals, constants, immutable globals, calls of such - and no local, each requirement of the function called, of a
function or a constructor (a generator's are its first `Next()`'s, D18, which no call runs), is decided while
compiling (K1), in order: a false one is a compile-time error at the call naming the requirement, with a note at its
condition - unless it is a check's and a `catch` at the call takes its `ArgumentError` (`try pick(5, 3) catch
ArgumentError { }`, an item-less `catch` among them, a clause of an enclosing `try` of the same body too), when the
call fails at run time as written: a test of the failure path is such a call. An assert's false requirement is an
error whatever catches the call, as nothing takes what an assert does. Where the evaluator runs a call itself - a global
it bakes (K2), an assert it decides (S18c) - the body checks its requirements as at run time, failing the same way. A
requirement the evaluator cannot decide, or one whose condition does not check on its own, is the run time's. One
cause is one error: an assert's false requirement at a call a global's initializer (K2) or a decided assert (S18c)
evaluates whole is said there, as the assert's failure, and a function with an error of its own decides none.

**D9a (arrays by value).** A parameter whose type is an array may take it **by value** (`a Array<F32>`, a declared
array type such as `s String` among them) or by reference (`a Array<F32>&`, T24). A by-value array parameter is the
callee's own copy of the argument as it was at the call (D9), whatever its length: one known only at run time is
copied at the call - a copy left out wherever nothing could tell it from the argument (D9h: the callee writes the
parameter nowhere, keeps it nowhere and hands it back nowhere, and nothing changes the argument while the call runs).
Where the body **decides something on the length** - `a.Len()` in the condition of an `if`, an `assert` or a `match`,
after a conditional's or a guard's `if`, in a `comptime`, or giving an array its length (`Array<T>(a.Len())`, a
comprehension over `range a.Len()`), or hands the array on whole, as an argument, to a function of its module whose
parameter there decides something on it - the function is compiled once for each length its calls give it (G29), and in
each it is fixed storage (T7d) whose `Len()` is a constant (T7c), so that decision is made while compiling (G30); a call
giving a length known only at run time has an instance of its own, in which the decision is made at run time. The same
holds for every array level held by value beneath the parameter - the elements of an `Array<Array<F64>>&` parameter,
rows laid out in place, take their length from the argument too, though the reference level above them takes none. A
reference level makes no instance: inside the function an array reached through a reference has a length known only at
run time.

This applies to the array itself, not its elements: `Array<Handle&>` is an array of references passed by value, and
`Array<Handle&>&` a reference to it. It does not apply to an `extern-param` (§11 X3), which marshals to a raw pointer
and so never copies anything to begin with. A **function type** (T21) carries no length, so one whose parameter takes
an array by value is a compile-time error naming `Array<T>&` - unless that parameter's type is a type variable an
instantiation binds to an array of known length, which gives it one. A lambda (D16) is a value of a function type, so
the same holds for its parameters; one whose type is not written (D16a) is the expected function type's - a generic's
by-value parameter bound to an array, say (`a.Some(fn(x) { ... })` over an `Array<Array<I32>>` of rows laid out in
place) - and has that type's meaning there.

**D9b.** A generic's by-value parameter (`x T`) instantiated with an array is a by-value parameter as for a struct -
the callee's own (D9). Bound to an array of known length (T7c), that length is part of the binding (G16), and the
parameter is D9a's. Bound to an array whose length is known only at run time - two `String`s of different lengths given
to `Pick<T>(a T, b T)`, say, which meet at the run-time length as two numbers meet at the wider (T6b) - it is one
instantiation, and the callee
gets its own copy of the elements exactly when its body may write the parameter: assigns it or one of its elements,
or makes a writable reference to its storage (a slice of it, a borrow into a `mut` reference parameter). Otherwise it
reads the caller's array itself - storage that outlives the call, so it may be borrowed like any value the callee
holds (passed to a `T&` parameter, compared by `Eq`) - and sees a write another reference to that array makes during
the call. The compile-time evaluator (K1) gives both the same meaning.

**D9c.** *(Removed: a by-value parameter's size is not bounded. What a by-value pass costs is a copy the call makes
where something could tell it from the argument (D9, D9h) - a parameter written `p T&` shares it instead.)*

**D9.** A parameter is the callee's own: a by-value parameter is its own copy, which it may assign and write
without the caller seeing it (a value holding arrays of a run-time length by value, T7a, is copied with them at the
call), and a reference parameter (T24) its own cursor, which it may link elsewhere (S4f). What a
reference parameter names - the **caller's own instance** - may be written only when its type is a writable
reference, `p mut T&` (T25b), and only a writable argument may be passed to it (T25c). `mut` before a by-value
parameter's type is a compile-time error: the copy is always the callee's to write, so it would say nothing - though
where it holds writable references and the body writes through them, lends it writably or keeps it, the argument
may not be a read-only copy (T25c). A value with a destructor given by value is the callee's to end: its destructors
run as the callee's body is left, unless the callee handed it on (O15, T13b). Whether a call writes to the caller's value is therefore readable from the
signature alone: `&` says whose instance it is, `mut` says whether it may be written, and the two are independent. Where
a parameter's referent lives is its own scope variable (§8 O4b); what the body relates them by is inferred (O10b).

**D9h (a value result handed over).** A value result is the caller's own: it may write it and what it holds. Where a
function's value result holding storage of its own by value - an array (text included), a struct or an enum holding
such arrays as parts (T7a), a constructor's instance - is, or holds in its parts, views of what its arguments reach
(never of what a `mut` reference names: the body may change it before it hands the view back - `taken := a.xs` then
`a.xs.Clear()` - so that copy is made where it is taken), the views may be handed back with no copy and the caller copies them where it keeps them - unless it reads the result
where it stands (an argument for a read-only parameter of a call whose result holds no reference, or of a call itself
read where it stands - `v[i][2][0]` - a text piece, a discarded value) and nothing the statement does
can change what it views - no call in it given a writable reference, a value or a read-only reference holding one at any
depth of its fields (judged by the type of the storage viewed where a local holds the views), or a value reaching a
function value or an `any` - a function value whose type promises `pure` (T21c) aside, which writes only through the
`mut` arguments it is given: a call through one, or one given it (a lambda written there for such a parameter, a value
held as one), is judged by its parameters' types as a body's call is,
in a program no global of which can be written so (a `mut` global of anything but a number, a `Bool` or an enum of no
payload, or a global reaching a writable reference, a function value or an `any`) - or holds it in a local that nothing could tell from a copy: a local never written but in a
scalar field, lent writably only to bodies that keep its parts as they are (a walk's `Next`), never escaping, never
handed back, whose views are of storage nothing changes while it lives and that outlives it - constant data, an
immutable global's, a local's own storage nothing writes, lends or keeps, or another such local's - or what a reference
names (a parameter's, a receiver's) where nothing in the local's block can write it: no store into it, no call given it
writably, and, where a `mut` global may be or reach that storage, no call that may store into a global through anything
it calls (C but its math functions and the runtime's own counts as one), no destructor run and no atomic store, so
`d := f.data` in a method reads the receiver's array in place whether the receiver is a mutable global or a local, and
is the copy it means where a call in its block may write the global. The same holds for
the copies a function makes itself where nothing could tell: a value local made from existing storage, a walk's
element, a temporary lent whole to such a body, and the part stores and fields of a value the function hands back made
of its parameters' views. Nothing could tell only where nothing changes what the views name before the caller copies
them: a function with deferred code, or a value with a destructor to run as it returns, hands back no view (`defer:
c.out = saved` after `return c.out` would replace what the caller is about to copy); and a local handed back holding
views - a constructor's field among them - holds views only of by-value parameters holding no reference that the
function never writes: what a reference parameter names may change under any name for it while the local lives (`r :=
c.out` then `c.out[0] = 9`, or a write through another parameter naming the same storage), so such a local is a copy.
A function value, an `any`'s table and an
operator's adapter copy at the call, since their caller cannot know. A value result owning parts that is no such view - existing storage of another's, a global's - is
copied by the function itself where it hands it back. A result read where it stands that is copied, since something
the statement does could change what it views, is copied into the innermost block the statement stands in: it is dead
by the statement's end (O8f). Unobservable in what a program computes: the compile-time evaluator copies every time and
agrees.

*Reads by evaluation order.* Whether something can change what such a view names is judged over what is evaluated while
the view is alive, not over its whole statement: a view read where it stands by a call given it read-only whose result
holds no reference lives until that call returns - the call's other arguments and its body are all that run meanwhile -
and one read out into a value owning nothing (`v[i].w`, `v[i].xs.Len()`) lives while the place's indices are evaluated.
What runs then is judged by the storage the view covers - the types of its by-value parts: a call writing only what
can reach none of them (a writable `Rand&` beside a read of a `Vec<Node>`'s element), with no mutable global reaching
them, leaves it as it is - so `at = u.nodes[at].kids[r.roll(u.nodes[at].kids.Len())]` copies no element, and
`total(v[0].kids, grow(v))`, whose second argument changes the first's element while the view is alive, copies it. A
reference local given what a call hands back from such a view (`kids := v[i].xs.View()`) reads the element in place
where nothing changes what the view covers while the local lives. A value given storage only for a call's read-only
parameter that the callee keeps nothing of, whose result holds no reference, is given it in the frame (`inside(v[k],
x, y)`), not in an arena of the block - but never a spawned call's argument, which its task reads beside the spawner
(and each turn's task its own): a by-value one its callee keeps nothing of, of a task handing back no reference beside
the arrays it owns, is copied into the `join` block's arena, the task's alone until the wait (P2). Where a copy is
made, it is built where the value is kept: a local's copy in the
local's block - so a loop turn's copy is reclaimed with the turn (O2) - whatever storage it was read from; and the copy
of a temporary a read-only reference local's declaration lends to the call it is given (`r := v[i].a.View()`), where
that local takes what it names out of its block by no store, return, capture, task or lend to a body keeping it, in
that local's block.

**D9i (a value moved at its last use).** A value local's copy made where it is handed on - a by-value argument, a store,
a part of a value made (QCE) - is left out where that copy is the local's last mention, in the order the function
evaluates, and the destination takes the local's own storage: `t := mk(n)` then `p := P(t)` costs what `p := P(mk(n))`
costs. Only where nothing could tell: no mention of the local comes after (deferred code, a task, a join's clauses and a
loop around the copy but not around the local's declaration count as after), no other argument of the same call - or
other part of the same value made - mentions the local (`peek(t, t)` lends `t` beside its copy, `part(t.a, t)` reads
in it, `t.Peek(t)` is its receiver: those stay alive for the very call the copy is given to), the local's storage is its own - no view
held in place of its copy (D9h) - named by no other local, escaping nowhere, never assigned whole (but by the one assignment giving its first value: a
local declared with no value, D13d, or declared with a call's value nothing reads before a call's result is assigned
to it by a statement of the same block - that declared value computed and dropped where it stands; where the declared
value is read first, that assignment declares a second local of the name for the rest of the block, the same meaning
where nothing holds the first past it - no reference kept, no deferred code of the block reading it, no destructor), in no region early
freeing made (O8d), and lives at least as long as where the copy would be built - a local whose copy at its last
mention goes into storage outliving its block is built there (O28), so `rows.Push(rec)` in a loop moves each turn's
`rec` into `rows` rather than copying it out of the turn - but not one whose copy is a global's whole new value
(`cache = v`), which the global lets go of again (O8d): the copy is built for the global, the local reclaimed with
its block, rather than built in the program's scope, which never closes - nor one whose copy is an item of an array
literal an assignment's value widens (`rows = Array<Vec<I64>>[v, Vec<I64>[7]]`), copied into the literal's storage as
each item is built there. A local whose copy at its last mention is the
whole new value of a place that lets go (O8d) - a field or a global - by a statement of the very block declaring it is
built for that place from its declaration, and moved there; a constructor's instance viewing only
such moved locals - or unique values a by-value parameter hands on (T13b), moved too - is its own (no D9h copy where
it is kept). Unobservable: the evaluator copies and agrees. Neither
D9h's left-out copies nor D9i's moves apply to a value whose copy runs a declared Copy (E31d), which may make what the
value refers to anew: it is copied wherever the program copies it. A copy D9h's caller makes of a view a callee handed
back is the callee's own copy of what it was given - the parts it views copied, never the value's declared Copy.

**D16 (lambdas).** A **lambda** is a function written as an expression, with no name:

```
lambda       ::= "fn" "(" list(lambda-param) ")" [ ret-type ] [ "?" [ error-list ] ] body
lambda-param ::= IDEN [ type-expr ]
```

Its value has the function type its signature describes (T21), and it is checked and behaves as a function
declaration's body does: `return` leaves the lambda, and is required to give a result - a lambda's body never
yields one implicitly - and `error` and an uncaught `try` leave it with an error of its own.

Its body may be a **one-line body** (S1b): `xs.Count(fn(x): return x > 3)`, `f := fn(a I64, b I64) I64: return a *
b`. Its statement ends at the end of its line, or where the bracket the lambda is written in closes, or at a `,` of
that bracket's list - so a lambda that is an item of a list returns one value there (L18c: a lambda returning several
is parenthesized whole). The `return` is written, as in a block.

**D16a.** Where a lambda is written against an **expected function type** - an argument for a parameter of
function type, the initializer of a declaration with a written type, the right-hand side of an assignment,
or the value of a `return` - that type supplies whatever the lambda leaves out: an omitted parameter type,
the result type and the error list. Whatever the lambda writes must agree with it. A parameter of a generic
function (§12) supplies what its type arguments already fix; a type variable reached only through the
lambda's result is then inferred from it, as from any argument (G9).

**D16b.** Without an expected type - a lambda called where it is written (`fn(x I64) I64 { return x * 2 }(3)`, E13b) has
none - every parameter's type must be written, and the result and errors not
written are taken from the body: the result is the type of the first `return`'s value - text is a `String`
(T29c) and a numeric literal its own type - or none when the body returns no value; the errors are those its
`error` statements and uncaught `try`s produce - inferred as a function written `?` alone infers its set (R1a), with
nothing written: a lambda's type is taken from its body as its parameters' and result's may be, and its set is in R1a's
canonical order, whatever order its errors appear in.

**D16c (captures).** A lambda's body may use the variables - locals and parameters - of the body it is
written in. Each one it uses is **captured** when the lambda is made, as though passed to a parameter of its
own type:

- a **value** is copied, and the lambda's copy is **read-only**, unlike a parameter's - changing the variable
  afterwards does not change the lambda, and writing to the copy is a compile-time error. The copy is the lambda's own
  as `x := v` makes one: what the value owns by value - an array of a run-time length in a field, a `Vec`'s or a `Map`'s
  storage - is copied with it, by the type's declared Copy where it has one (E31d), made where the lambda lives; a value of a unique type
  (T13b), never copied, is borrowed as a value array is, and so is a value with a destructor to run (O15), whose holder
  is the variable;
- a **reference** keeps naming the very instance it names (the copy is of the reference), and may be written
  through exactly when its type is writable (T25b) - this is how a lambda changes state outside itself;
- a value **array** itself - text included - is **borrowed**, not copied, since copying one is never implicit (T7b):
  the lambda holds a read-only reference to the variable's own storage, sees later writes to it, and lives no
  longer than it (D16d);
- a value **holding references** is copied too, read-only, with the scope its references live in - as a by-value
  parameter holding references has one (O4b) - carried with the copy: the references in the copy still name what
  they named, and the lambda lives no longer than that (D16d). Only reading it is ever possible, so nothing is built
  through it: `x := Reading(name, 1.5); m.Update(k, 0.0, fn(v F64) F64 { return v + x.Value })`.

A captured function value is followed into the lambda's body where T22c says - its copy never linked elsewhere, what it
calls is what it called where the lambda was made.

A lambda's parameters and locals may not reuse the name of a variable it could capture.

A lambda assigned to a variable it captures (`fib = fn(n I64) I64 { ... fib(n - 1) ... }`) is a compile-time error: the
capture is made as the lambda is, so it would hold the variable's earlier value, never the lambda. A recursive function
is a top-level `fn`, or reaches itself through a captured reference holding it (`h.f = fn(n I64) I64 { ... h.f(n - 1)
... }`).

**D16d (where a lambda lives).** A lambda's value is a reference to what it captured (T21). One capturing no
reference is built where it lands, as any temporary is (E12c). One capturing references - or values holding them
(D16c) - lives where they do:
in their one scope (one found from a field it was read out of too, O23a), or - when they live in several - in the innermost block among them, or else the block it is
made in; one capturing what a `Str`'s receiver reaches, where nothing is built (E11c), lives in the block it is made in;
one **returned where it is made** (`return fn(x I64) I64 { return g(f(x)) }`) is built in the result scope
instead, each scope it captures from required to outlive that - an obligation of the function (O10b) where it is
another of its scope variables, as returning a parameter's function value is (O14a). Every rule for a reference (§8)
then decides where it may be stored, passed and returned, so it can never be called after something it captured is gone. A function named as a value captures nothing and fits
anywhere. Nothing is written through a function value itself, so it need only outlive where it is put: the
exactness O25 requires of a reference does not apply to one - but to one held as a type writing `keeps x`, which keeps
what it is given where it lives (T21c), and which is never kept in a caller's frame. Where the lambda lives is
unobservable beyond that, so an
implementation may keep one made as an argument for a callee that can keep nothing of it - no obligation of the
callee names that parameter's scope, its result does not, no other parameter shares it, no lambda captures it, and every
read of it as a value is an argument of a direct call to a named function keeping nothing of that parameter (a call
through a function value, which records no obligation, may keep what it is handed) - in the caller's frame, where its
captures are seen through: a function value it captured is then known at the call through it.

**D16e (spawning a lambda).** `spawn fn() { ... }` starts a task running the lambda's body (§6.8 P1). The lambda
takes no parameters; its captures are made when the `spawn` runs, so a loop spawning one per iteration hands
each task its own copy of the loop's variables. A lambda called where it is spawned, `spawn fn(k I64) { ... }(10)`, is
the same task with arguments: its captures are made when the `spawn` runs and it lives as the uncalled form does.
Either way the lambda lives until the join (P2): where D16d would put it in the block it is made in because what it
captured lives in several scopes, or where a `Str`'s receiver lives, it is built in the join block when each of those
lasts until the join.

**D10.** A function's body is a block (D7); control leaving the block without an explicit `return`
is equivalent to a bare `return` with no value, which is only valid when the function declares no
`ret-type`.

### 3.4.2 Generators

**D18 (generators).** A function whose result is written `Iterator<T ? E>` (T35b) and whose body holds a `yield`
(§6.10) - its own: one in a lambda written in it is the lambda's - is a **generator**. Calling it runs none of its body:
it gives a `Generator<T ? E>`, a value whose `Next()` runs the body on from where it last stopped to its next `yield`,
whose value that `Next()` gives. `Iterator<T ? E>` is where the declaration says what its caller is given; the
`Generator<T ? E>` it stands for is the call's type (`g := evens(10)` declares one; a field holds one as
`Generator<I64>`) - a `ViewGenerator<T ? E>` where its elements are borrowed, a `HoldingGenerator<T ? E>` where they are
values holding views of what a parameter refers to (D18c). A generator may be a method, and
generic.

```
fn evens(n I64) Iterator<I64> {
    i I64 = 0
    for i < n {
        yield i
        i += 2
    }
}

for x in evens(10) { ... }        # 0 2 4 6 8
total := evens(10).Sum()          # 20
```

Its errors are its `Next()`'s: `E`, written in its result (`Iterator<String ? io.Error>`), and `Exhausted` - an error
a `try` in its body lets out ends it as its end does, `Exhausted` among them, so `a := try it.Next()` in a generator
over another iterator ends the walk where that one ends. A `?` after its result is a compile-time error naming
`Iterator<T ? E>`. Its parameters are its own locals from its first `Next()` on: set from the arguments when it is
called, written as a function's are. Its requirements (D17) are checked as its first `Next()` begins, its body's first
statements - the call making it checks nothing, and D17e decides nothing at it - so a false check is that `Next()`'s
`ArgumentError.Invalid`, every `Next()` after it failing with `Exhausted` (D18a), and `E` lists `ArgumentError` (R3).
A function whose result is written `Iterator<T ? E>` and whose body does not yield is T30's error: a
trait is no type.

**D18a (how a generator ends).** Its body's end, and a `return` - which takes no value, a `return v` being a
compile-time error - end the walk: that `Next()` fails with `Exhausted`, and so does every `Next()` after it. An error
leaving its body ends it the same way: that `Next()` fails with the error, every one after it with `Exhausted`.

**D18b (where a generator's storage is).** A generator's storage - its locals, what its body builds in its blocks, the
scopes it has open while it is stopped - is made where the generator lands, as a function value's environment is
(D16d): `for x in evens(10)` makes it in the loop's block, and `g := evens(r)` in the block declaring `g` - never where
an argument's referent lives, which only outlives it. Its arguments must outlive it (O14a): they are held in it for
as long as it is walked. A walk stopped part way and never finished is let go with the scope it lives in: it leaves every
block it holds open as S20 says, innermost first, their deferred code and destructors running (S19, O15). The value a `yield` gives is built where
that `Next()`'s result goes, which no local of the generator outlives - but where its elements are kept by its walk
(D18c) - and no local is moved into the result scope (O26a). A value read out of a variable of the generator's own
whose value owns storage it may change (an array of a run-time length held by value, in it or its parts - a `Vec`) is
yielded as a copy built where it goes, as a value read out of a place is (E31d): `yield l` of a list the walk goes on
pushing to gives the list as it was. Any other yielded local whose references are the generator's own storage is
O26's error, and the value to yield is a copy (`$x`, `x.Copy()`). A value array yielded is copied there (T7b).

**D18c (what a generator may yield).** Where a generator's elements live is inferred from what its `yield`s give -
read off its body before it is checked, nothing written (QCB) - and a `yield` is judged as a `return` of that kind (O13,
O14):
- **Values, built per value**: an element type with no scope in it (`Iterator<I64>`, `Iterator<String>`,
  `Iterator<Node&>`). A yielded reference is judged as a result: new storage, built where the `Next()`'s result
  goes, or storage that outlives every place a `Next()` result may go. Values (`Iterator<String>`, `Iterator<I64>`) are
  the caller's own.
- **Borrowed from a parameter**: a read-only, never-null reference element every `yield` of which gives a view of
  what one reference parameter `p` refers to - `fn words(t String&) Iterator<String&> { ... yield t[i:j] ... }`. Each
  element is a reference living where what `p` refers to does, as a result handed back from `p` (O13): a yielded value
  must outlive that (`yield t[i:j]`, constant data, a global's), and a temporary yielded
  is built there. Where a `for` or a comprehension walks such a generator called right there (D18e), each element lives
  where the argument for `p` does: `for w in words(t) { kept.Push(w) }` keeps them as long as what `t` refers to lives.
- **Kept by its walk**: a read-only, never-null reference element some `yield` of which gives storage the generator's
  own locals hold (a local yielded, a view of one, what is stored into one - `all.Push(p)` then `yield p`), or views of
  two parameters'. Each element is a reference living where the generator does - its result scope (D18b) - and so do
  those locals, what is built into them and a temporary yielded; what its arguments refer to outlives it. What is kept there stays
  until the generator's scope closes, however many values the walk gives, and no element outlives the generator. A local
  it yields a view of is built where the generator lives (O27).

- **Holding views of a parameter**: a value element type holding references (`Iterator<Rule>`, `Rule` an enum one of
  whose cases holds a reference) every `yield` of which gives what one reference parameter `p` refers to - a copy of an
  element of it, a part of one: `for g in s.rules { if g.When == c: yield g.What }`. Each element is a value of its
  own, built per value as the first form's, whose references live where what `p` refers to does, as a result handed back
  from `p` (O13); a `for` or a comprehension walking such a generator called right there has them live where the
  argument for `p` does. It gives a `HoldingGenerator<T ? E>` (T35b), whose `Next() T ? E, Exhausted` gives a value
  whose references live where the generator value it is called on does.

Either borrowed form gives a `ViewGenerator<T ? E>` (T35b), `T` the elements' referent: its `Next()` gives a reference
borrowed from the generator value it is called on, so wherever else it is walked - held in a local, a field, given to
the iterator helpers - an element lives where that value does. Its elements are read-only, and never null; a by-value
parameter's own storage is the walk's copy (O14), so a view of it is storage the walk keeps. A `ViewGenerator` is no `any Iterator<T&>&`: its `Next()` says where
its references live, as the trait's does not (T32a).

**D18d (a generator's cost).** A `Next()` is a call through a function value that resumes the body where it stopped -
no thread, no stack of its own, no allocation per value: the generator's storage is made once, where it lands, and its
state is a number saying where it stopped. Its value is a function value's two words.

**D18e (a walk made and finished in one place).** Where a `for` or a comprehension walks a generator called right
there (`for x in evens(10)`, `Array<I64>[x for x in evens(10)]`), nothing else can reach the walk: it ends where the loop's
block is left, by its end, `break`, `continue`, `return` or an error, and its storage is made only if the optimizer
cannot keep it in the caller's own frame - in registers, as a hand-written loop's. What D18b says of where values are
built and when scopes close holds unchanged: the difference is cost alone. A local declared from such a call (`g :=
evens(10)`) whose elements are built per turn (D18c's first form) is the same walk where one `for` or comprehension
walks it, later in the local's block and in no loop or deferred code there, and nothing else names the local - it is
not walked again, passed, stored, returned or captured: the walk is then made where the local is declared and
finished as its block is left. A generator held anywhere else - a local named otherwise, a field, a result, an
argument, an `any` - is walked as D18b says. In a test build every walk is, since a failed check closes a test's
scopes from outside the function (S18b). Such a walk lives in the block the loop's statement is - a held local's in the
local's block - whatever the generator was given: the generator is made there - not where something it was given
lives, a constant's text or a global's array in the program's scope - and dropped as that block is left (D18b), its
storage reclaimed and the scopes it holds closed, their destructors run - unless what it yields is a view of what the
walk keeps (D18c's third form) and the loop's body keeps an element longer: the walk is then made where that is kept
(O27), and walked as D18b says.

### 3.4.3 Builders

**D19 (builders).** A **builder** is a function of a type rather than of its module: one more way to make a value of
the type, found under its name.

```
builder-decl ::= "fn" owner "." IDEN [ fn-type-params ] func-sig block
owner        ::= IDEN [ type-args ]
```

```
fn Color.FromHex(t String&) Color ? ParseError { ... }       # called Color.FromHex("#ff8000")
fn List<T>.Of(a Array<T>&) List<T> { ... }                    # list.List<I64>.Of(a), list.List.Of(a)
fn T.Parse<T Integer>(t String&, base Radix = 10) T ? ParseError { ... }   # I64.Parse("12"), U8.Parse(t)
```

The **owner** before the `.` is the type the builder makes: a type its own module declares - a struct, an enum, a type
declared over another or an extern type (X10); in the prelude (M19d) also a built-in type or one of the prelude's
(`F64.FromBits(u)`, `String.FromC(p, max)`); or a type variable constrained by a trait the module declares (the prelude:
any of its traits), which makes
the builder a **default** of that trait (M19e): a builder of every type satisfying it, `fn T.Parse<T Integer>(...)`
being every integer type's `Parse`. A generic owner is written with its arguments, and a name among them that is no
type introduces a variable, as a receiver's does (G3, QW): `fn List<T>.Of(...)`; one written with types is a builder of
that instance alone (M21), `fn Box<String&>.Of(...)`. Its own type variables are listed after its name.

A builder gives **a value of its owner**: one result (D8c), the owner itself, a reference to it (`T&`, `T?&`) or an
instance of it, with any error set; and it takes **no value of its owner** - no parameter's type names the owner
anywhere, as a value, a reference, an element or a type argument (one that does is a method, D7, or a function of the
module, D19a). It has no receiver. Anything else declared so is a compile-time error naming what is wrong.

A builder lives in its owner's namespace, beside an enum's cases and what the language reads through a type's name (a
number type's limits, E36; reflection's members, G32-G41; `From`, T17e; `Here`, E40), and in no set of D2's: two
builders of one owner and name, a builder named like a case of its enum or like one of those members, are compile-time
errors. Its first letter makes it public or private (M6): `Color.fromHex` is its module's alone.

It is reached **only through its owner's name**: `Color.FromHex(t)`; `gfx.Color.FromHex(t)` through an import's alias
(M8); `List<I64>.Of(a)` through an instance, which gives the owner's variables (a bare `list.List.Of(a)` infers them from
the arguments, as G9 infers a generic call's); `T.Parse(t)` through a type variable in generic code, the builder of the
type each instance binds it to (§12: a need of the variable, G18a, or a trait's requirement, T30b). A value never
reaches one: `c.FromHex(t)` is a method call (M19), and a builder is never found by a bare name. A call is in every
other respect a call of a function (§5.4): defaults, arguments by name, explicit type arguments after its name
(`Vec<I64>.FromIter<ArrayIter<I64>>(it)`, G12), `try`, `!`, the evaluator (K1). A builder that is no generic one (its
owner's variables and its own) is a function value where it is written without a call, as a function's name is (T21):
`texts.Map(Color.FromHex)`. A builder is never inherited through `extends` (T29f): it makes its own owner, which the
extending type is not.

A builder named **`FromIter`**, taking an iterator of its owner's elements (`fn Bag<T>.FromIter<I Iterator<T ? E>, ?
E>(it mut I&) Bag<T> ? E`, or a concrete iterator type), is what its owner's literals and comprehensions call (E19,
E27): any type declaring one has `Bag<I64>[1, 2]`, and its keyed form where the elements are `MapEntry`s. Nothing else
marks it - no trait names it, so none needs a builder generic over its iterator (T35) - and a `FromIter` taking more
than the iterator (a heap's ordering) is an ordinary builder its owner's literal cannot call.

**D19a (where a function goes).** A function making a value of a type its module declares is that type's builder: a
top-level function - not a method, an `extern fn` (X1), an `export fn` (X12), a test or `main` - whose one result is a
struct, an enum or a type declared over another that its module declares (the type itself, a reference to it or an
instance of it, with any error set) and none of whose parameters' types names that type is a compile-time error naming
the builder to declare, `fn Color.FromHex(...)`. So a reader finds a type's ways to be made under the type - in its
documentation, its completion, its reflection - and never among the module's other functions.

### 3.5 Variable declarations

**D10a.** A function declaring a result type must produce one on **every** path: control may not reach
the end of its body without returning. Falling off the end is a compile-time error.

Whether a path leaves is decided **structurally**, with no dataflow analysis and no constant folding. A
`return` leaves, and so does a `become` (S21), an `error` (§7), `unreachable` (§6.6) and a call to a `noreturn` function or through a
`noreturn` function value (D8e), written as a statement. An `if`
leaves only when it has an `else` and both sides leave; a `match` only when every clause leaves and it is
either exhaustive by §6.4 S13a or has an unguarded `case _` that leaves; a block written as a statement (S1a) when its statements
do; a `join` (§6.8) when its block leaves and, for a `try join`, every clause does (P4c - what no clause takes leaves
by propagating). **A loop counts only as `for { }` - no condition - with no `break` of its own** (one in a nested loop is that
loop's): it is left only by what leaves the function, never by falling through. Any other loop never counts, even one
whose body always returns — `break` (S11) makes a body leaving and the loop leaving different questions, and
answering the second needs a reachability pass this rule does not have.

So the rule rejects some functions that do in fact always return, which is what `unreachable` (S16d) is
for. That is the deliberate trade: a structural rule a reader can apply by eye, plus one word for the
cases it cannot see. Before it, falling off the end returned a silently zero-valued result — `0` for a
number, an all-zero struct, or a **null reference**.

**D11.** A variable declaration, at module level (a **global**) or inside a function/test body (a
**local**), has one of three forms:

```
var-decl ::= IDEN [ "mut" ] type-expr [ "=" expr ] STMNT_END
           | IDEN [ "mut" ] ":=" expr STMNT_END
```

At the top of a **global**, `mut` is the binding's: a global declared without `mut` is immutable (assignment to it
is a compile-time error, and a reference global is read-only, T25b); a global declared with `mut` is mutable, and a
reference one writable. A **local** - a `for` loop's own variable (§6.3), a pattern's binding (S13b) and a
constructor's field (C2a) included - may always be assigned, so there is nothing to declare about it; a `mut` written
on it belongs to its type, `x mut T&` a writable reference and `x T&` a read-only one (T25b).

**D11a.** `mut` before a local's value type (`x mut I32`), or before `:=` (`x mut := e`, which gives the local `e`'s
permission already), is a compile-time error: it would state nothing, and its absence elsewhere would read as
immutability that does not exist. Before a type variable written bare (`x mut T = v`) it is T2's "writable when bound
to a reference", as on a parameter or a field, and states nothing where an instantiation binds `T` to a value type.

**D12.** In the first form (explicit type), `= expr` is **optional for every declared type**: a
declaration with no initializer is D13's zero value, or, for a type with none, definitely initialised (D13d). When present, `expr`'s type must fit the declared type
(assignability, defined per-context in §5 and §8).

**D12b.** `IDEN "," IDEN { "," IDEN } [ "mut" ] type-expr [ "=" expr { "," expr } ] STMNT_END` declares several
names with one type: it is one declaration per name, in the order written, each `name [mut] type-expr [= expr_i]`
taking the i-th value - so each initializer sees the names declared before it, as in C. There is one value per name,
or none (each then its zero value, D13); any other count is a compile-time error. It is valid wherever a declaration
of that kind is - a local, a global (`X, Y mut I32 = 0, 0`) - and as constructor fields (C2), where the names may
also be puns (`x, y`) or inferred (`p, q := a, b`).

**D13.** A declaration with no initializer is its declared type's **zero value**: `false` for `Bool`,
`0`/`0.0` for numeric types, `null` (T2a) for anything nullable - a `T?&`, a `fn?&(...)`; a `T&` and a `fn&(...)` have **no
zero value**, so a declaration of one with no initializer that is not definitely initialised (D13d), an `Array<T&>(n)`
with no fill, and a struct field of one with no default or parameter to give it are compile-time errors naming `T?&` -
an empty array (0 elements, T7c) for `Array<T>` and an array written `&`, `null` for an `Array<T>?&` (T2c),
the first-declared case for an enum — an enum has no other meaningful "zero", so this is the type's
first case by representation, not by any declared meaning - and `null`, no error, for an error value (T20). A type with a **constructor** - every struct (T13), and a
declared number with one (T29d) - makes its own zero value (D13c). Nothing is ever uninitialized. For a **global**
whose zero value is zero bits this is the loader's zeroed storage — real BSS, costing nothing at run time.

**D13c (a constructor's zero value).** The zero value of a type with a constructor is that constructor called with
each parameter's declared default (D8a), or that parameter's own zero value where it declares none - evaluated
**while compiling** (K1), once the program has checked. It must evaluate: a constructor that fails on those
arguments, or that cannot be evaluated at compile time at all (it writes a global, calls an `extern`, ...), or that
introduces a type variable (G10d), which no zero binds, leaves the type with **no zero value**, and a declaration of
it with no initializer - or `Array<T>(n)` of it with no fill, or a constructor field of it with none - is a
compile-time error naming why. So a constructor with an effect runs
exactly as often as `T(...)` is written. One that evaluates is pure, so how often it runs cannot be observed: a zero
value that is all zero bits is the zero fill (nothing runs), and any other is the constructor's value - a
constant, or, where it holds references, a constructor call for each declaration, each with storage of its own.
`Array<T>(n)` copies one value into every element, so a `T` whose zero value holds references is an error there:
the elements would share it; such an array takes a fill or is built element by element. `Array<T>(0)`, its length
the literal `0`, has no element and needs no zero value of `T`. The prelude's containers never ask for one: a `Vec`
fills each new buffer with the element being pushed (as `std/list`'s `List` fills each new chunk), and `ToArray`, an
array's `Map` and `Filter` fill with an element,
so a type with no zero value is an element of them as any other.

**D13d (definite initialisation).** A local declared with no value - a constructor's field among them (C2a) - whose
type has a zero value holds it: a read before any assignment reads the zero. One whose type has none - a reference never
null (T2c), a type whose constructor gives none (D13c) - must be **definitely initialised**: every path from its
declaration assigns it whole (`x = e`) before any read of it, and a constructor's field before the constructor's end,
where its instance is assembled from it. A read on a path that has not assigned it is a compile-time error naming that
path. Paths are judged structurally, as D10a judges them: an `if`'s two branches meet, one with no `else` meeting its
condition failing, one the build decides (S8b) only the branch taken; a `match` meets each arm and what no arm takes
(S13a); a `try` meets what its operand gives with each of its clauses, each run from where the `try` began; a loop's body
never counts as assigning - a loop may run no times - and is read with what held before the loop; `return`, `error`,
`break`, `continue`, `unreachable` and a call of a `noreturn` function (D8e) leave the path. Every mention of the local
but a whole assignment's target is a read: a borrow (E12c), a capture (D16c, read where the lambda is made), a field or
element store into it, a compound assignment. Deferred code (S19) is read where it is registered and assigns nothing; a
`spawn` target (P1g) assigns nothing. Wherever every path assigns before any read - whatever the type - **no zero value
is made**: nothing is written for the declaration and nothing is asked of a constructor (D13c), so a zero value that
would allocate costs nothing. Two keep their zero, which allocates nothing: an array value of a length known only at run
time (its zero is the empty array, and an assignment may write into the storage it holds, T11b) and a value that owns
what it holds (an assignment lets the old value go, §8.8).

**D13e (a global's value given below it).** A global declared with no value may be given its value by an assignment at
its module's top level, inside a top-level `if` (B9) and below the declaration - `top-set ::= IDEN "=" expr STMNT_END`,
a declaration of a `top-if`'s branch:

```
Backend String
if TargetOs == "linux" { Backend = "epoll" } else { Backend = "kqueue" }
```

The build decides those `if`s while compiling, so the assignment its branches take is the global's **initializer** -
ordered by what it reads (B5a), baked where the evaluator can (K2) - and nothing is written before it. Each build gives a
global at most one: two such assignments in the branches one build takes are a compile-time error. A global whose type
has no zero value is assigned in **every** branch of each `if` assigning it, a missing `else` being a branch that does
not - judged by the branches as written, decided or not, nested `if`s by every one of their branches - else a
compile-time error at the branch; a global with a zero value takes it in a build whose branches assign it nowhere. A
condition of an `if` may not read the global the `if` assigns. Any other top-level assignment - outside every top-level
`if`, of a name that is no global of the module declared above it with no value, of a global given a value in its
declaration - is a compile-time error.

**D14.** Storage for an array is set aside by building one: `Array<T>(n)` or `Array<T>(n, v)` (T8, E13a),
written anywhere an expression may be. Like any value with no storage of its own it is built in the scope of
whatever it lands in (§8 E12c): a local's block, a reference's tagged scope, the instance a constructor
field belongs to (C2d). Every element is `T`'s zero value, or `v`. Where `n` can be evaluated while compiling the
length is known (T7c), and a value it is stored as is fixed storage (T7d). A global's initializer builds into the
program's own scope, which is never closed (§8 O1b).

**D14b.** `n` must evaluate to a length in range: **non-negative**, and no larger than the largest whose byte
count (`n` times the element's size) fits an `I64`. One out of range aborts the program, the same hard abort an
out-of-range slice bound produces (§5.5 E16b), with the message `array length out of range`. A length of `0` is valid and produces a genuinely empty array.

The check is cheap for the same reason E16b's is and E16's was not: it is paid **once per allocation**,
never per element access. A negative length multiplies out to a negative byte count, which the allocator's
unsigned comparison would read as an enormous free capacity, and a too-large one wraps to a small byte count
the array would then run past.

**D14c.** Storage the system declines to provide - the allocator returning nothing - aborts the program with the
message `out of memory`, as a task the system declines to start does (P1c). It is never an error a program
handles: no `try` reaches it.

**D14d (an array the next loop fills).** `Array<T>(n)` with no fill, declared as a local (`a := Array<T>(n)`, `a
Array<T> = Array<T>(n)`), is not cleared when the statement after its declaration is `for i in range n` or `for i in
range 0, n` - `n` the same name or the same integer literal - whose body has `a[i] = e` among its own statements (not
inside a nested block) and mentions `a` nowhere else, never assigns `i` (`i = 0`, `i += 2`, `i++`, anywhere in it), nor
holds a `break`, `continue` or `return`: the loop writes every element before anything can read one. Any other shape -
another bound, a conditional store, a second mention, a counter the body moves, a loop that may stop early - keeps the
clear (T8), as does an element type that is an array or owns what it holds. A program cannot
tell the two apart.

**D15.** In the second form (`:=`), no type is written; the declared type is the type of `expr`, which may be any
expression whose type is settled where it is written - a literal, a variable, field or element read, a call, a
slice, arithmetic, a comparison, a conditional, a `match`, a conversion, text. Two have no type to give, and are
compile-time errors: `null`, which has none until it meets one (T2a) - and so any expression whose type is null's,
`null if c else null` - and a call that returns nothing. A call's several results are destructured instead (D8c).
An expression of numeric literals alone (E4a), `x := 1 + 2`, is computed while compiling and declares what its value
written as one literal would (T6a: `I64`, else `U64` for an integer; `F64` for a float) - so `x := 1 + 2` is the `I64` 3
and `x := 9223372036854775807 + 1` the `U64` 9223372036854775808, exactly as `x := 9223372036854775808` is; one whose
value no type holds is an error.
Text declares a `String` (T29c). An array declares an `Array<T>` (T7) - from a literal, `Array<T>(n)`, a variable, a
call, a field or a conditional of arrays alike: a length is never part of a type, so `x := Array<U8>(4)` and
`x Array<U8> = Array<U8>(4)` declare the same local, and whether its storage is fixed is T7d's, decided by every value
stored in it. A reference-shaped result writes
no scope tag into the declaration: the local takes its
initializer's exact scope (§8 O25a). A call's value with a destructor to run (O15) declares its value, as `x T = expr`
does: the local is its holder, ending it as its block is left in its block's order (O15) - and a constructor's `:=`
field so given is the instance's slot (C2d), the instance its holder. A reference written for it, `x T& = expr`, names
the value registered where the call lands instead (O16), destructed when that scope closes. An existing value of a unique type (T13b) - a place's, read where the initializer
names it - declares a reference to that place, writable where the place may be written (`w := f` is `w mut File& =
f`); a fresh one (a constructor's or a call's) its value. In a generic, a `:=` copying a value of a type its binding
made unique is the generic's need, said at the call (T13b).
A global declared with `:=` has its initializer's type wherever it is read - above its declaration too, which B5a
allows, since the global is set after the globals its initializer reads; `:=` globals whose initializers read each
other are B5a's cycle, reported as one.

**D15a.** A later assignment may give an `Array<T>` local an array of any length: a value `Array<T>` gets its own
copy of the new elements (T11b), a reference `Array<T>&` is linked by `~` (S4f). A local some store gives another length, or a
length known only at run time, holds its length beside its storage (T7d); one every store gives one known length is
fixed storage. Neither is ever visible to the program but as speed. Fixed field and element storage is given only
arrays of its own length (T7d).

## 4. Modules

### 4.1 Modules

**M1.** A module is **one `.olang` file**. A directory is never a module: it only groups files, and its name
is part of their import paths (M23). Two imports reaching the same underlying file, however spelled or
reached, refer to the same module (see §4.6).

**M22.** A module sees exactly what it declares and what its **own** imports name. Files in one directory
share nothing: a file using a name another file in its directory declares imports that file, as it would
any other, and its imports are its own.

**M22a.** A module has an **identity**, from which its symbols and object files are named (§10 B3b): its
path without the `.olang` extension. For a std module it is `std/` followed by its path within the standard
library (`std/chan`); for a remote module, the repository and the path within it as the import names them
(`example.com/me/tools@v1/mathx/add`); for a local module, its path relative to the working directory the
compiler was run from (`geom/rect`), or its file name alone when it lies outside that directory. A relative
import (M23) is identified by the importing module's identity with its last element replaced by the
relative path - so `import "io"` written in `std/os` names `std/io`, the module `import "std/io"` names,
and each version of a repository has its own copy of what it imports relatively.

**M2.** Module imports may form cycles: module A may import module B while B imports A. This is
legal without restriction as long as neither side needs the other's own top-level names to be fully
resolved before *its own* top-level declarations can be scanned (in practice: cyclic imports work
because scanning a module's own declared type names never requires parsing or resolving anything in
an imported module first; the order of a module's imports never matters, M13).

### 4.2 Imports

**M3.** `import-decl ::= "import" [ IDEN ] STR_LIT [ "link" STR_LIT ] [ STMNT_END ]`. `STR_LIT` names the imported
module in one of the forms of M23. `IDEN`, when present, is the alias other code in this module uses to refer to
the imported module's exported names (§4.4). A path ending in `.h` or `.c` names a C header or source file instead,
imported as a module of its declarations (§11 X17); `link` and the library after it (X9) are written only on such an
import - on an olang module's they are a compile-time error, since an olang module's code is part of the build.

**M23.** An import path names a **file, without its extension**, in one of three forms told apart by shape
alone:

- **std**: `std/PATH` - a file of the standard library, which is located by the implementation (in this one,
  the `OLANG_STD` environment variable, else the standard library the compiler was built from while it is there,
  else `../std` beside the compiler - B1a); `std/chan` is the file `chan.olang`
  at the standard library's root;
- **remote**: `HOST/OWNER/REPO[@REF]/PATH`, where `HOST` contains a `.` - the file `PATH` within a remote
  version-controlled repository, at the branch or tag `REF` (its default branch when omitted);
- **relative**: any other path - a file relative to the **importing module's own directory**, never the
  working directory, so a module means its own neighbours wherever it was found. It may descend into
  directories (`geom/rect`) and climb out of them (`../shared`). Within the standard library or a remote
  repository a relative import stays within it: `import "io"` in `std/os` is `std/io`. A local module reached by
  climbing out of the working directory (its identity beginning `..`, M22a) is local all the same - its own
  relative imports are its neighbours, so what a program means never depends on the directory it is compiled from.

A path ending in `.olang`, a path naming no file, and a first element `std` naming anything outside the
standard library are compile-time errors (a path ending in `.h` or `.c` is X17's). The first element of a relative path is therefore never `std`
and never contains a `.`.

**M23a.** A remote repository is **fetched once** and kept in a local cache (in this implementation, a git
checkout under `OLANG_CACHE`, default `~/.cache/olang`, one directory per commit: `HOST/OWNER/REPO/COMMIT`). Every
later compilation reads the cached copy and needs no network; nothing is ever re-fetched implicitly, so a build
does not change because the remote did. Two different `@REF`s of one repository are two separate
fetches and two separate sets of modules. A fetch that fails is a compile-time error, reported against the
import, and leaves nothing in the cache: a repository is placed there only once it holds the commit it should, so an
interrupted or failed fetch is never later taken for a fetched one. `HOST`, `OWNER`, `REPO` and `REF` may hold only
letters, digits, `.`, `_` and `-`, none may begin with `.` or `-`, and none may hold `..` - anything else is a
compile-time error, since they name the repository to the version-control tool and the cache's directories.

**M23b (the lock file).** `olang.lock`, in the root module's directory, names the commit each remote repository is
built from: one line per repository, its `HOST/OWNER/REPO[@REF]` and the commit, sorted, `#` beginning a comment. A
repository with a line is built from that commit and no other - fetched by it when it is not cached, however the
ref has moved since. A repository without one is resolved to its ref's current commit (the default branch's, with no
`@REF`), fetched, and its line written. So deleting a line, or the file, updates that repository on the next build,
and committing the file makes every checkout build the same code. A commit names its exact content, so the lock needs
no separate checksum. A locked commit that cannot be fetched is a compile-time error naming the lock, and so is a line
whose commit is not a commit name (40 hexadecimal digits, or 64 in a repository using SHA-256).

**M23c (updating).** `-update` is an **option** of every mode that loads a program (§10 B1). Every remote
repository the compilation reaches is resolved as though the lock file had no line for it - fetched at its ref's
current commit (M23b) - and its line is rewritten; one whose ref has not moved keeps the line it had. A repository is
updated at most once per compilation, however many of its modules are imported. Lines for repositories the
compilation does not reach are kept as they are, since several programs in one directory share one lock file. Deleting
a line (M23b) remains the way to update one repository alone.

**M4.** When `IDEN` is omitted, the alias is derived from the import path's **last element**: any leading
path is stripped, and a C file's `.h` or `.c` (X17). `import "shared"` and `import shared "shared"` are equivalent, as are `import "std/chan"`
and `import chan "std/chan"`. If the derived alias is not a legal identifier
(L6 — e.g. the file name contains a hyphen or starts with a digit), that is a compile-time error;
such a file must be imported with an explicit alias instead.

A file's own capitalization is therefore part of its interface: because the derived alias is the file's
base name and M6 makes a capitalized alias public, `import "Base"` yields an alias importers may
re-export (§4.5) while `import "base"` yields one they may not. An explicit `IDEN` overrides this
in either direction, so a lowercase file can still be given a re-exportable alias by writing one.

**M5.** Two imports in the same module may not use the same alias (D2). Two imports in the same
module may not resolve to the same underlying file either, whether both are written directly or one
is reached transitively through re-export (§4.5) — see §4.6.

**M5a (every import is used).** An import whose alias nothing in its module reaches through - no name, member, type
or error written with it, the text of a top-level or local branch the build leaves out (B9, S8b) included - is a
compile-time error naming it, saying to remove it. An import re-exported (its alias capitalized, M14) is its importers'
and never one. The imports of a module with a top-level condition only evaluation decides (B9c) are not judged. Under
scripting mode (B3g) one is a warning instead, and the program runs.

### 4.3 Visibility

**M6.** A name is **public** (visible outside the module that declares it) if and only if its first
character is an uppercase letter (`A`–`Z`); otherwise it is **private** (visible only within its own
declaring module). This single rule governs every kind of name: types, error types, functions,
global variables, and import aliases (§4.5) alike. There is no separate export keyword, export list,
or visibility modifier.

**M6a.** The rule reaches *inside* a declaration as well as across the top level: a **struct member**
(§6.6), an **error word** (§7.6) and a **enum case** (§5.7) are each public or private by their own first character,
independently of the type that declares them. An exported type may therefore keep some of its members
to itself — `t.Id` crosses the module boundary where `t.secret` does not, and `catch Lib.Err.Quiet`
names a word that `catch Lib.Err.quiet` may not. Privacy is about the boundary only: inside the
declaring module a private member is entirely ordinary, and code there may expose it through a
function of its own.

A private word does not make its **type** uncatchable. `catch Lib.Err` (no word) matches every word of
that type, including ones the catching module could not name — a caller can handle "some `Err`" without
being told which ones exist.

**M6b (the methods the compiler calls).** The methods the compiler calls by itself for an operation written in the
program - the operators' (E31: `Plus` ... `MatMul`, `Neg`, `Less`, `At`, `SetAt`, `Slice`, the bitwise ones, `Inc`,
`Dec`, `Call`, `Len`), `Eq` (`==`, E10a), `Hash` (E10b), `Str` (`$`, E11c), `Next`,
`Iter` and `RunFrom` (`for ... in`, S9a), `Has` and `Contains` (`in`, E29) - follow M6 as every name does. A type
declares each under its capitalized name, public, or with its first letter lowercase (`plus`, `eq`, `hash`, `str`,
`next`), private to its module; never both, which is a compile-time error. A method has one of these roles only when it
takes the role's parameters besides its receiver (E31) - in either spelling, and then it is held to the rest of the
role's shape; a method of another number of parameters is an ordinary method whatever its name (two such, or one and a
method of the role, may share the type in either spelling). An operation reaches whichever the type declares: written
in the declaring module it calls the private one; written anywhere else the private one cannot be found, and the
operation is a compile-time error naming it - never the built-in operation, a part-by-part `==`, a supplied `Hash` or
the default rendering in its place. So `a == b` on a
type with a private `eq` calls `eq` in its own module and is an error in any other.

The module an operation is judged from is the one whose code it is written in. In a generic's body that is the
generic's own module, wherever it is instantiated (§12 G16): a generic of the declaring module reaches the private
method, and one of another module does not - the prelude's included, so a `Map` whose key's `eq` is private, or `x in a`
over an array of such keys (an array's `Has` is the prelude's), is an error, reported at the program's use of the
prelude's code (§10.6). What the language itself defines is judged where it is written, for every method it reaches,
whatever code carries it out: `==` comparing a struct, an array or an enum part by part (E10), the rendering of a value's
parts (E11a), the `Hash` the compiler supplies (E10b). A trait's method (§2.11) is met only under its own name, so a
private spelling meets no constraint.

**M19.** A **method** is a function declared with a receiver (§3.4 D7): `fn (p Point&) Norm() I32`.
Methods live in a namespace of their own, keyed by receiver type, and a method is reached **only** as
`receiver . IDEN ( args )` — a **method call**, resolved against the methods declared for the receiver
value's type (up to the value/reference conversions of §5.3 E12). A method is never found by a plain name:
`Norm(p)` is a compile-time error, as is taking a method as a function value. So a method and an ordinary
function may share a name, and `x.f` and `f` never mean the same declaration.

The receiver type may be:

- a **declared** type (T29) — a struct, an enum, an error type, a named primitive or a named array — in
  which case the method must be declared **in that type's own module**;
- a type variable constrained by a **trait**, declared in the trait's module - a default (M19e);
- a **built-in** type: a numeric primitive, `Bool`, or an unnamed array. Its methods are declared by the
  **prelude** (M19d) and by no other module, and are visible everywhere. An array receiver
  is identified by its **element type** alone — `Array<I32>&` and `Array<I32>` are receivers of the same
  method, the call's E12 conversions deciding whether a given array reaches it, whatever its length — and an element that is a type
  variable (`Array<T>&`) makes the method one of every array. A method over a specific element type is a
  different receiver from the generic one and takes precedence where both apply, as G8a's concrete
  application does.

Once resolved, the call is exactly a call of that function with the receiver as parameter 0.

The receiver is `IDEN`'s whole `alias-chain`, not just a single name: every identifier before the final one
is read as a member-access chain rooted at a local or parameter, so `a.b.f()` calls `f` with receiver `a.b`,
and `a.b.c.f()` with `a.b.c`, to any depth. M20 is what keeps this unambiguous against a cross-module call written through the
same grammar (`lib.f()`, `a.b.Name()`): a leading identifier naming a value in scope is never also an import
alias, so the two readings can never both apply. A chain whose members do not resolve is not a method call
at all and is diagnosed as whatever name it actually was; a chain that resolves to a value whose type has
no method `IDEN` is a compile-time error.

The receiver is an ordinary first parameter, so every rule about it applies unchanged — D9's `mut` and `&`
axes, E12's conversions, and §8's containment check. Whether `x.f()` writes through to `x` is read from the
function's own signature, exactly as it would be at a plain call.

Requiring a declared type's methods to live in its own module is a coherence rule: no module can attach
one to a foreign type and no two modules can disagree about what `x.f` means. No module is exempt from it. A type's
builders (D19) are held to the same rule and live in a namespace of their own, keyed by their owner, reached only
through the owner's name (`Color.FromHex(t)`), never through a value.

**M19d (the prelude).** Every program includes the **prelude**: the files of the standard library's
`prelude` directory, each an ordinary module, loaded before any other module. Their exported types and
their exported immutable globals - the **constants of the prelude** - are visible in every module by their bare names,
with no import, and no module may declare a type, a global, a function, a local or a parameter of the same name
(D2, D3a). So are its two **printing functions**, `Print(x)` and `Println(x = "")`, exported like any
other prelude name (M6) and reserved the same way: each writes `$x` (E11a) - `Println` with a line end after it, a line end alone
with nothing - to the standard output in one write, and a write the system refuses ends the program as `!` does (E35: an error, status
`1`, never a broken promise's `2` - the error `output.Refused` carrying the caller's place, the trailing parameter `at Place = Place.Here`, E40; in a
test, the test fails), so neither is fallible and no `try` is written. A program that handles a failed write uses
`std/io`'s `Put` and `PutLn` (M19f), which fail with `io.Error`. Their reading counterparts are `Scanln(prompt = "")`
(the prompt, if any, written with no line end, then the next line of the standard input without its line end and without a
carriage return before it) and `Scan<T>(prompt = "")` (the prompt likewise, then the next whitespace-separated word as a `T`,
as `io.Reader`'s `Next<T>` parses it); both fail with `Exhausted` at the end of the input (`Scan` also with `ParseError`, the word
taken all the same), and a read the system refuses ends the program as a failed write does (`input.Refused`, status `1`). They and `io.Reader(io.Stdin)`
and `io.Lines(io.Stdin)` read through one buffer, so a program mixing them sees every byte once, in order. The evaluator
refuses them while compiling, as it refuses any extern call (K1); under `interpret` they read for real. They are the only modules that may declare methods on a built-in type, which is how the built-in
types get their methods; those methods are visible in every module. So with builders (D19): the prelude declares those
of the built-in types and of its own - `String.FromC(p, max)` (X15), the floats' `FromBits` (E33), every integer type's
`Parse` (`I64.Parse(t)`, `U8.Parse(t, 16)`), every float's and the F8 types' (`F32.Parse(t)`, as `ParseFloat` reads, rounded to the type, `Overflow` where a finite number does not fit) and `Bool.Parse(t)` ("true" or "false" exactly) - visible in every module. The prelude's traits are `Iterator` and `Indexable`
(T35b), `Hashable` (E10b) and the numeric `Float`, `Integer` and `Number` (T35c); its `Axis` enum is what a subscript by axes passes to `Slice` (E16f); its `TypeKind` enum is what
reflection's `T.Kind` gives (G32), and its `FieldInfo`, `CaseInfo`, `ParamInfo` and `ResultInfo` are the types of
reflection's descriptors (G34), made only by the compiler. Its collections are `Vec` (the growable array), `Map`,
`StringBuilder` and the structures of arrays `Columns` and `ColumnVec` (T7e) - `String` and `Array` are built in - and every other container is a module of the standard library,
imported by name: `std/list`'s `List`, `std/pair`'s `Pair`, `std/set`, `std/deque`, `std/heap`. A program wanting methods over a built-in type declares a type of its own over it
(T29) and gives that its methods. The prelude's methods taking a callback - an array's `Some`, `Every`, `FindIndex`,
`Count`, `Map`, `Filter`, `Fold` and `Sort` (its comparator), a `Vec`'s `Sort` (and `std/list`'s `List.Sort`), the iterator helpers
(T35b) - fail with what the callback fails with, an error-set parameter (G1a) bound to it, and stop where it fails
(a `Sort` leaving its elements permuted): `try a.Fold(0, fn(acc I64, x I64) I64 { return acc + try parse(x) })`; with
a callback that cannot fail they cannot either, and are called without `try`.

**The numbers.** The prelude's constants are `Pi`, `Euler` (e), `Inf` (the positive infinity) and `NaN` (the quiet NaN
with no sign and no payload), each an `F64`: `F32(Pi)` is the `F32` nearest pi, and other constants are computed where
they are wanted (`F64(2).Sqrt()`, `F64(2).Log()`), which a constant context does while compiling (K2). Every float
(`F16`, `BF16`, `F32`, `F64`) has the C math library's functions as methods, each a default over `Float` (T35c, M19e)
with what C passes as its first argument as the receiver: `Sqrt`, `Cbrt`, `Exp`, `Exp2`, `Expm1`, `Log`, `Log2`,
`Log10`, `Log1p`, `x.Pow(y)`, `x.Hypot(y)` (the length of `(x, y)` with no overflow on the way), `x.Fma(a, b)` (`x *
a + b` rounded once), `Sin`, `Cos`, `Tan`, `Asin`, `Acos`, `Atan`, `y.Atan2(x)` (the angle of the point `(x, y)`, `y`
first as in C), `Sinh`, `Cosh`, `Tanh`, `Erf`, `Erfc`, `Floor`, `Ceil`, `Trunc`, `Round` (a half away from zero),
`RoundEven` (a half to the even one), `x.CopySign(s)`, and `SignBit()`, `IsNan()`, `IsInf()` and `IsFinite()` giving a
`Bool`. An `F64` or an `F32` is computed by the C library's function for its type (X8, so a call is evaluated while
compiling where a value is needed then, K1, by the very function the program calls), an `F16` or a `BF16` in `F32` -
`F64` for `Fma` - and rounded once to its own type. A result outside a function's domain is what IEEE 754 says
(`(-1.0).Sqrt()` and `(-1.0).Log()` are `NaN`, `0.0.Log()` is `-Inf`, `1000.0.Exp()` is `Inf`), never an error: a NaN
carries the failure through the rest of a computation and is asked about once, with `IsNan`. `x.Pow(y)` is C's `pow` but for
these exponents, decided by `y`'s value wherever it comes from: `0` (either sign) gives `1`, `1` gives `x`, `2` gives
`x * x`, `-1` gives `1 / x` - each `pow`'s own result; `0.5` gives `x.Sqrt()`, except `+0` for `-0` and `+Inf` for
`-Inf`, as `pow` has them; any other whole number `n` with `|n| <= 16` gives `x` multiplied by itself by squaring (the
bits of `n` from the lowest, the result, starting from `1`, multiplied by each square whose bit is set), and for a
negative `n` `1` divided by that - a result that may differ from `pow`'s in its last bits. The compile-time evaluator
computes the same operations, so a constant exponent's power is one value while compiling and at run time.
Every number has `Abs()`, `a.Min(b)`, `a.Max(b)` and `x.Clamp(lo, hi)`, defaults over `Number`: on a float `Abs`
clears the sign bit, and `Min` and `Max` are IEEE 754's minimum and maximum - a NaN if either is one, and `-0.0` below
`0.0`, so `a.Min(b)` and `b.Min(a)` are one value; on an integer `Abs` negates a negative value (the most negative one
staying as it is, as negation wraps, E6c), and an unsigned one is its own. `x.Clamp(lo, hi)` is `x.Max(lo).Min(hi)`, so
`hi` when `lo` is above `hi`. A type other than a number that wants them declares its own. Every integer has `x.Pow(n
U32)`, `x` to the `n`th power, wrapping as `*` does (E6c) - `std/arith`'s `Pow` fails with `arith.Error.Overflow` where
the true power does not fit (E15a); `x.Mod(n)`, the floored modulo - `x - n * x.DivFloor(n)`, its sign the divisor's
(`(-7).Mod(3)` is `2`, where `-7 % 3`, `Rem`, is `-1`) - `x.DivFloor(n)` and `x.DivCeil(n)`, the quotient rounded down
and up (`(-7).DivFloor(2)` is `-4`, `7.DivCeil(2)` is `4`, where `/` truncates), each undefined where `/` is (E6a); and
every integer of every width (T4a) `Sqrt()`, the
integer square root - the largest whole number whose square is not above the value (`17` gives `4`), in the receiver's type,
exact for every value: an unsigned integer's cannot fail, a signed integer's fails with `NumberError.Negative` (an
error type the prelude declares) for a negative value, so it is written with `try`.

`Pair` is not part of the prelude: `std/pair` declares `type Pair<A, B> struct(First A, Second B)`, two values of
any types held as one, named `pair.Pair` once imported, its type arguments inferred at construction (G10c). It has
`Hash()` - with `==`, what a map key needs - for every instantiation whose two parts have it (a declared one, so a
`pair.Pair` is a key even where E10b would not apply).

`std/list` declares `type List<T>` (`list.List<T>` once imported), a growable sequence whose storage **never moves** -
the container to choose over a `Vec` where that matters: an element is never copied by a growth, and no run of them a
walk holds is ever replaced: `Push(x)` and `PushAll(a)`
(every element of an array, in order) add at the end, `Len()` counts, `ToArray()` copies the elements into one new
array in the caller's scope, and `Has(x)` asks by `==` (E29); `list.List.Of(a)` is the other way, a new `List` of an array's elements
(`list.List.Of(Array<I32>(n, v))` for `n` copies of one value), and `list.List.FromIter(it)` a new `List` of every value an
iterator gives. It indexes (E31): `l[i]` is `At(i)`, a copy of
the element, and `l[i] = x` is `SetAt(i, x)`, which replaces one - both unchecked, as an array index is (E16), with
`try l.Get(i)` checking `i` against `Len()`, failing with `list.Error.OutOfRange`. Every one of these costs the same whatever
the length: storage is a run of chunks, each twice the size of the last, so a position's chunk is found by arithmetic
rather than by a search, and nothing stored is moved by a later `Push`. `RunFrom(at)` gives the elements stored next
to each other from position `at` - a read-only slice of the chunk holding it, to that chunk's end or the list's - and
fails with `Exhausted` at `Len()`, so `for x in l` walks a `List` run by run (S9f), not through `At`. `Iter()` hands
out a fresh position (S9c), a `list.Iter<T>` whose iterator helpers (`Some`, `Every`, `Count`, `Fold`, `Map`, `Filter` -
M19e overrides, `Map` and `Filter` building a `Vec` as the defaults do) walk the rest of the list run by run too,
leaving it where `Next()` would.
`First()`, `Last()` and `Pop()` (which removes the last) give an element, failing with `list.Error.Empty` when
there is none; `Clear()` removes every element, and `Truncate(n)` all but the first `n` (nothing when the list holds
`n` or fewer, every element for an `n` of `0` or less). None moves anything, and the chunks they
empty are kept and filled again by the `Push`es that follow. `TakeAt(i)` removes the element at `i` and gives it,
`RemoveAt(i)` removes it and gives nothing, and `Insert(i, x)` puts `x` at `i` (`Insert(Len(), x)` is `Push(x)`); each
moves the elements after `i` one place, so costs their number, and takes `i` from `0` to `Len() - 1` (`TakeAt`,
`RemoveAt`) or `Len()` (`Insert`) - another fails with `list.Error.OutOfRange`, checked once per call. `Reverse()` reverses the elements in place, and `Sort(less)` sorts them as an array's `Sort` does, stably,
through one contiguous copy. `IndexOf(x)` gives the position of the first element equal to `x` by `==` (E10a), failing
with `list.Error.NotFound` when there is none; `Remove(x)` removes that element as `RemoveAt` would and says whether
there was one; `SwapTake(i)` removes the element at `i` and gives it, the last element taking its place - one element
moved whatever the length, the order not kept - and takes `i` as `TakeAt` does, and `SwapRemove(i)` does the same
giving nothing. A `List` of texts has `Join(sep)`, as an array of texts does. `$` renders a `List` (E11c) as an
array of its elements renders, with the `List`
named in front as source outside `std/list` writes it, the literal making it (E19): `list.List<I64>[1, 2, 3]`,
`list.List<String&>["a"]`, `list.List<I64>[]` - each element as it renders inside any other value; `List<T>.FromIter(it)`
(D19) builds one of every value an iterator gives. Changing a `List` other than by `Push` while a walk of it is under way
leaves which elements the rest of the walk gives unspecified - but a walk only ever gives elements the list holds or
held, and it ends: once the list holds no more than the walk has given (after a `Clear()`, or `Pop()`s below its
position) the next step is its end.
A `List` is a **handle**: its chunks and its counts are one record, made where the `List` is constructed (C2d), and
a `List` value is one reference to that record. So a copy of the value - `b := a`, an assignment, a field, an element,
a by-value argument - is a second name for the same list: a `Push` through either is seen through both, as through
two references (and as with a Go map) - its supplied `Copy()` (E31d) shares the record, as a copy of a value holding a
reference does. `list.List.FromIter(l.Iter())` builds a new `List` with the same elements in the same order and storage of its
own, built where its result lands; elements are copied as values (each by its own Copy), so a list of references
gives a list of the same references. `std/list` says nothing of the positions it empties (it uses no `vacate`): a position past a
`List`'s end may still hold what was there, so early freeing (O8d) takes a `List`'s removals for no let-go, and what they
removed is reclaimed with the list's scope - and so a `List` holds no value with a destructor by value (C11).

The prelude declares `type Map<K Hashable<K>, V>`, values found by key, keys compared with `==` (E10) and hashed
with `Hash()` (E10b): `Put(k, v)` sets the value for `k`, replacing the one it had; `Get(k)` gives it, failing with
`MapError.Missing` when there is none; `Update(k, init, f)` makes the value for `k` `f` of the value it had - or,
where `k` has none, puts `f(init)` for it - with one hash and one search; `Has(k)` asks (E29), `Remove(k)` removes `k`
and says whether it was there, `Take(k)` removes `k` and gives its value, failing with `MapError.Missing` when there is
none (`Get` and `Remove` in one), and `Len()` counts. `Iter()` hands out a fresh position (S9c), each step a copy of a
`MapEntry<K, V>` holding `Key` and `Value`, in no specified order; the entry just given may be removed while the walk
goes on, and any other change to the map during a walk leaves which entries the rest of it gives unspecified.
Everything a `Map` stores lives where the `Map` does, and a key's slot, once the key is removed, holds the next key
put - so a map whose keys come and go stays the size of what it holds. `Keys()` and `Values()` hand out iterators over
one part of each entry, in `Iter()`'s order and under its rule for changes made during a walk. A map reached writably
also has `IterMut()` and `ValuesMut()`, the same walks over a writable map, so they may hand out values holding writable
references, which a walk of a map reached read-only may not (T25c); `IterRef()` walks the entries where the map holds
them, each a read-only `MapEntry<K, V>&`, whatever `V` holds - `for e in m` picks among them as S9c says. `Clear()` removes every
key, keeping the slots and buckets for the keys put next. A `Map` holds its storage **by value**, as a `Vec` does (QCE): a
copy of a `Map` value (`b := a` of a place, a field, an element, a by-value argument, a capture, a task's argument) is a
map of its own with the same keys and values, walked in the same order, and two names for one map are written with `&`
(`m mut Map<K, V>&`). `Ref(k)` and `RefMut(k)` give the value for `k` in place - `V&` and `mut V&`, living where
the map does - failing with
`MapError.Missing` - so a collection held in a map is changed where it is (`(try m.RefMut(k)).Push(x)`), a value that is
no reference's referent (a number) through `Update`. `$` renders a `Map` (E11c) as the keyed literal making it (E19):
its entries in `Iter()`'s order, each `key: value` with the key and the value rendered as inside any other value, in
brackets after its type: `Map<String&, I64>["a": 1, "b": 2]`, `Map<I64, Bool>[]`. `Map<K, V>.FromIter(it)` (D19) puts
each `MapEntry` an iterator gives, a later key replacing an earlier one's value: `Map<String&, I64>["a": 1]` is its
literal.

The prelude declares `type Vec<T>`, the **growable array**. Its elements lie next to each other in one buffer, so
indexing it and walking it cost what an array's do, past one load of the buffer the `Vec` names. A `Vec` holds its
buffer **by value**, as a `Map` does (QCE): a copy of a `Vec` value (`b := a` of a place, a field, an element, a by-value
argument, a capture, a task's argument) is a `Vec` of its own with the same elements, copied as values (shallow at a
`&`); two names for one `Vec` are written with `&` (`v mut Vec<T>&`, a `Vec<T>&` field); `Array<Vec<T>>(n, Vec<T>())` is
`n` separate `Vec`s (T8). `Ref(i)` gives element `i` in place, `T&`, and `RefMut(i)` writably, `mut T&` - unchecked as
`v[i]` is - so an element holding storage of its own is read and changed where it is: `v.RefMut(i).xs.Push(x)`. Like a
view (below), such a reference is good until the `Vec` grows or shrinks. A copy no program can tell from the value it
copies is not made (D9h): an element read where it stands (`v[i].xs.Len()`), a `for x in v` whose body changes nothing
`v` reaches, an argument a callee only reads. It is
an ordinary value - a type argument (`List<Vec<T>>`, `Map<K, Vec<V>>`, `Vec<Vec<T>>`), a field, a global - and its
element type needs no zero value: a new buffer is grown from the old, its room past the count never filled (M19d). `Vec<T>(cap = 0)` is empty, with
room for `cap` elements before its buffer is replaced, made by its first `Push`; `Push(x)` adds at the end, and when the
buffer is full first replaces it by one twice as large (8 at first), every element copied into it; `Reserve(n)` makes
room for `n` more the same way; `Len()` and `Cap()` count. It has the operations of `std/list`'s `List` by the same
names and on the same terms but `RunFrom`, failing with `VecError`'s words (`Empty`, `NotFound`, `OutOfRange`) - `v[i]` and `v[i] = x` (E31,
unchecked), `Get` (checked), `First`, `Last`, `Pop`, `Insert`, `TakeAt`, `RemoveAt`, `SwapTake`, `SwapRemove`,
`Clear`, `Truncate`, `Reverse`, `Sort`, `IndexOf`, `Remove`, `Has`, `PushAll`, `Join` (of a `Vec` of texts, `Vec<String&>`
or `Vec<String>`) and `ToArray` - a `List` built by `list.List.FromIter(l.Iter())` is a `Vec`'s copy; an array's `ToVec()` is a new `Vec` of its elements (`Array<I32>(n, v).ToVec()` for `n` copies of one
value), and an iterator's `ToVec()` one of every value it gives; `Pop`, `Clear` and `Truncate` keep the buffer. `for x in v` walks it by `At` and `Len` (S9d), reading the
`Vec` each step, so a walk that pushes sees what it pushed; `v.Iter()` is an `Indexable`'s (M19e). `View()` is the one
way to have its elements as an array - `Array<T>&`, `ViewMut()` writably - a window on the buffer as it is now, good
until the `Vec` grows (a `Push`, `PushAll`, `Insert` or `Reserve` that replaces the buffer). The buffer a growth
replaces is kept where the `Vec` lives until that scope closes, so a view (or a `Ref`/`RefMut`) used after a growth
reads that retired buffer - the elements' plain data as it was, but each element owning storage of its own (an array of
a run-time length by value, a struct holding one) emptied, since the growth moved it out into the new buffer - never
storage that was freed; and what the elements refer to lives where the `Vec` does, not in the buffer,
so an element read out of it (`s := v[0]`) is kept across growth. Such a stale view is a compile-time error where the
same `Vec` is seen on both sides (M19g), and elsewhere a mistake the compile-time evaluator stops on (K1) and the scope
sanitizer reports (B2f). `==` compares its elements (E10), it hashes as they do
(E10b), and `$` renders it as the literal making it (E19), an array's items with `Vec` named in front: `Vec<I64>[1, 2,
3]`, `Vec<Char>['a']` (each `Char` a character literal, an array of them rendering as text); `Vec<T>.FromIter(it)` (D19)
is a `Vec` of every value an iterator gives. A `Vec` is the growable array; `std/list`'s `List` is for
what its chunks give - a `Push` never moves what is stored, so no view of it is ever stale. The library's
collections (the prelude's and std's) say what they stop using, and how a buffer grows, with operations only the
library has:
`a.grown(n)`, a new array of `n` elements whose first `a.Len()` are `a`'s, moved out of it as `vacate` moves them, and
whose rest is never filled - the prelude's claim that it writes each of those before reading it, as a `Vec`'s room past
its count is, so a doubling writes each byte once - and, where `a` is all of what a part region built for a place
(O8f) and ends its storage with room after it, that storage lengthened where it lies, nothing moved or copied (as a
realloc grows; never under `-sanitize`): a view of `a` kept across it, the hazard M19g and the sanitizer report, then
reads the new array; for elements owning storage it always builds a new array; `a.retire()`, where they stop using an
array - nothing at run time, it is what the evaluator and the sanitizer learn a replaced buffer from - `p.vacate()`,
which gives what the place `p` holds and leaves `p` empty, and as a statement lets go of it (O8d) - a value with a
destructor to run ended there (O15) - and `p.occupy(x)`, which stores `x` into a place holding no value - room past a
count, a position a removal vacated - and so ends nothing there, where a store over a place ends what it held (O15):
for a value with no destructor it is the assignment it was. A removal (`Pop`, `TakeAt`, `RemoveAt`, `SwapTake`,
`SwapRemove`, `Clear`, `Truncate`, a `Map`'s `Remove`, `Take` and `Clear`) vacates the positions it empties, and a
shift moves each element with it into the room the last one left (occupy), so a position that no longer holds an
element of the collection is left empty; a collection's destructor (C11) vacates its live positions. These are no part
of the language; they say which of a collection's positions are live, which the compiler cannot infer.

**M19g (a Vec's views).** A **view** is what `v.View()` or `v.ViewMut()` gives - the elements of `v`'s buffer as it is
when the view is taken - and so is a reference into the buffer, what `v.Ref(i)` and `v.RefMut(i)` give (and a `Map`'s
`m.Ref(k)`, `m.RefMut(k)`, a reference into its slots, which a `Put` that grows them replaces just as a `Vec`'s growth
does; and a `ColumnVec`'s column `cv.x`, T7e, a view of the buffer its `Push` replaces), and what is made of one: a slice of it, a conversion of it (`String(v.View())`), an
element of it borrowed in place by a reference parameter (E12c), a value holding one (a struct built from it, a lambda
capturing it, a collection a call is known to keep it in), and a function's result where the function's body hands
back a view of a `Vec` its argument reaches. A view is **stale** from a growth of its `Vec` on: a `Push`, `PushAll`,
`Insert` or `Reserve`, or any call whose body may make one of those - the buffer is replaced, and the view goes on
showing the retired one (M19d: its owning elements moved out). Using a stale view - reading it, writing through it, calling a lambda holding it - is a
compile-time error **where the same `Vec` is visible on both sides**, and nowhere else:

1. **In one function**: between the view and its use - on any path, a loop's next turn included - the function grows
   the `Vec` the view is of, by the name the view was taken through (`v`, `l.toks`) or through a second name of it the
   function made (`w := v`, `r Lexer& = l`).
2. **A call given both**: a call between the view and its use is given that `Vec` - or a value or writable reference
   holding it - through a parameter its body may grow; or a call is given the view itself and, through another
   parameter, its `Vec`. A body may grow a parameter when it grows it as in 1, or hands it (or a part of it) to a callee
   that may - read off the bodies, over calls to any depth. A call through a function written where it is called (a
   lambda, a named function) grows what its body grows; a lambda's body growing what it captured grows what the capture
   was made of (`r` captured, a second name of `v`, grows `v`), wherever the lambda is called - written there, through
   a local given it, or by a call given the lambda, which may call it; a call through any other function value, whose body is not
   known here, may grow what it is given by value or writably, and nothing it is not given - one whose type promises
   `pure` (T21c) only what it is given writably, a value it is given that reaches no writable reference being its own.
3. **A global by name**: the `Vec` is a global's, or reached from one by fields, and a call between the view and its
   use runs a body that may grow that global by name.
4. **A task**: while a task given a view (as an argument, or captured by the lambda it runs) may still run - until its
   `join` - the spawner grows that view's `Vec` as in 1-3.

Where the `Vec` is reached is compared by root, fields and elements: an element of a `Vec`'s or a `Map`'s buffer reached
through a call handing one back (`Ref`, `RefMut` - so `x[i]` made in place, E31b) is any element of it, `vs[...]`, so a
growth through `vs.RefMut(j)` makes a view taken through `vs.RefMut(i)` stale whatever `i` and `j` are; through any
other call's result it is not known which `Vec` is meant, so no growth there makes a view stale; and **never by element
type** - another `Vec` of the same
element type growing is no growth of this one. Two places of different roots are different `Vec`s here, even where a
second name stored in a structure makes them one: that hazard is not refused. It is never a memory error - the buffer a
growth replaces stays where the `Vec` lives until that scope closes (M19d) - and the compile-time evaluator stops on such
a use (K1) and the scope sanitizer reports it (B2f). The error names the view and the `Vec`, with a note at the growth:
take the view after it, or copy the elements first (`v.ToArray()`; a `Map`'s value, `m.Get(k)`) - one error for one
stale use, however many holders of the view it is read through. The prelude's own `Vec` methods, which read a
replaced buffer on purpose while copying it, are not held to it.

The prelude declares `type StringBuilder`, text gathered piece by piece and handed back whole: `Push(t)` adds a
`String` at the end, `PushChar(c)` a `Char`, `Len()` counts the characters, and `ToString()` copies them into one
new `String` in the caller's scope, independent of the builder afterwards. A value goes in as its rendering,
`b.Push($n)`. It holds its text in a `Vec`, so a copy of a `StringBuilder` value is a builder of its own holding the
same text, as a copy of a `Vec` is a `Vec` of its own. `$` renders a `StringBuilder` (E11c) as the text it holds.

Every array has `CountOf(sub)`, how many times the run `sub` occurs in it, counted from the start without overlapping
(`"aaaa".CountOf("aa")` is 2; the empty run occurs `Len() + 1` times, at every position); `Replace(old, new)`, a new
array with each of those occurrences of `old` replaced by `new` (an empty `old` puts `new` before every element and
after the last); `Repeat(n)`, `n` copies of its elements one after another (none for `n` at most `0`); and
`Reverse()`, which reverses them in place; `Reversed()`, a `ReversedIter<T>` walking the elements from the last to
the first, building nothing; `Windows(size)`, every run of `size` consecutive elements, overlapping - `Len() - size +
1` of them, none for an array shorter than `size` - each a read-only slice of the array's own storage, held in an
array that lives where the receiver does, `size` a `ChunkSize` as for `Chunks`; `TakeWhile(keep)` and
`SkipWhile(keep)`, read-only slices of the leading elements `keep` holds for and of the rest from the first it does not
hold for (`keep` not called past it); `Partition(keep)`, two new arrays as two results, of the elements `keep` holds for
and of the rest, each in order - these three failing with what `keep` fails with; `LowerBound(x)`, `BinarySearch(x)`
and `Cycle()` as on a type with `At` and `Len` (T35); `ChunkBy(same)`, the array cut into runs of consecutive elements
`same(previous, next)` holds for, each a read-only slice of its own storage held in an array that lives where the
receiver does, failing with what `same` fails with; `Permutations()`, of an array reached writably, every arrangement of
its elements once in lexicographic order by `<` (equal elements give no repeats; an empty array gives the one empty
arrangement) - the walk rearranges the array itself, each step a read-only view of it valid until the next, nothing
allocated beyond the first step's `Sort`, O(1) amortized a step, the array left sorted by a walk run to its end; and `Chunks(size)`, the array cut into consecutive pieces of `size`
elements, the last holding what is left (fewer, never none; an empty array has none) - each piece a writable slice of
the array's own storage (E16a), no two sharing an element, held in an array that lives where the receiver does (the
receiver is written `mut`, so the pieces may be written). `size` is a `ChunkSize`, a declared `I64` whose constructor
fails with `ArrayError.BadChunk` below one: a literal size is checked while compiling (T29d, `a.Chunks(0)` is a
compile-time error) and a computed one is made one with `try ChunkSize(n)`, as a base is a `Radix`. A `String` has them as every array method (T29e), the new ones being
`String`s. An array of texts, `Array<String&>` or `Array<String>`, has `Join(sep)` (two methods, one per element
type, M19): its texts one after another with `sep` between each
two, built once at its length - `$` writes such an array as source instead (E11a). Text has `TrimStart()` and
`TrimEnd()`, borrows of it as `Trim()` is; `ToUpper()` and `ToLower()`, new text with the ASCII letters changed and
every other byte as it was; `FindLast(sub)`, where the last occurrence starts, failing as `Find` does (an empty `sub`
is found at `Len()`); `Lines()`, a `LineIter` giving each line as a borrow of the text - what comes before each
newline, one carriage return just before it dropped, the last line needing no newline after it, so `"a\n"` is the one
line `"a"` and the empty text has none; and `Less`, so `<` and the comparisons derived from it (E31) order two texts
bytewise, as `Compare` does; and `Plus`, so `+` joins two texts into a new one (E11b).

Text has `t.ParseFloat() F64 ? ParseError`: the `F64` nearest the decimal number `t` writes, correctly rounded (a tie
to the even one) - an optional `-` or `+`, digits with an optional `.` (`.5` and `5.` are numbers, `.` is not), and an
optional exponent, `e` or `E` with an optional sign and digits; or `inf`, `infinity` or `nan` in any case with an
optional sign, so the text `$x` writes reads back as `x`. Nothing else is accepted: no surrounding space, no `_`, no
hexadecimal. It fails with `Empty` for no text, `Invalid` for text that is not a number and `Overflow` for a number
beyond `F64`'s range; one below the smallest is a zero of its sign. Every `F64` has `x.ShortestDecimal() U64, I64 ?`:
the fewest decimal digits `d` and the exponent `e` with `|x| = d * 10^e` and no zero at `d`'s end that read back as
`x` - of those, the closest to it - `0, 0` for a zero, failing with `TextError.NotFinite` for a NaN or an infinity. Both
are ordinary computation in the prelude, evaluated while compiling (K1) as at run time.

Text has `t.ParseInt(base Radix = 10) I64 ? ParseError` and `t.ParseUint(base Radix = 10) U64 ? ParseError`: the integer `t`
writes - an optional sign (`ParseUint` takes `+` only), then digits of `base`, `2` to `36`, the digits past `9` being
the letters in either case, and nothing else: no surrounding space, no prefix, no `_`. Base `0` reads the digits as an
integer literal is written (L10): `0x`/`0X` before hexadecimal digits, `0b`/`0B` before binary ones, decimal otherwise,
with a `_` between two digits as L10b allows it; a hexadecimal or binary literal is a bit pattern, read by `ParseInt`
as an `I64` (L10a: `"0xFFFFFFFFFFFFFFFF".ParseInt(0)` is `-1`, a `-` before it negating that reading as `-` does,
E6c) and by `ParseUint` as the `U64` it is. Each fails with `Empty` for no text, `Invalid` for text that is not such a
number (a sign alone included) and `Overflow` for a number beyond its type's range; the base is a `Radix`, below, refused
where it is made, so a literal base cannot fail. Every integer type `T` of every width (T4a) has the builder (D19)
`T.Parse(t String&, base Radix = 10) T ? ParseError`, a default of the `Integer` trait: the integer `t` writes, read as
`ParseInt` reads it for a signed `T` and `ParseUint` for an unsigned one, failing with `Overflow` outside `T`'s range
(`U7.Parse("128")`) and `Invalid` for a `-` before an unsigned one's digits; a type wider than 64 bits takes digits up to
its own range (`U128.Parse("340282366920938463463374607431768211455")`),
and base `0`'s prefixed literal is read as a program reads one (L10a): a pattern of at most 64 bits as `ParseInt` or
`ParseUint` reads it, then fitting `T`, and a wider one - up to 128 bits - worth its bits read unsigned, fitting `T`
where that value does (`U128.Parse("0x1FFFFFFFFFFFFFFFF", 0)` is 2^65 - 1; a `-` before it negates that value). Text has
`PadStart(width, fill = ' ')` and
`PadEnd(width, fill = ' ')`: new text `width` characters wide, `fill` repeated before or after it - the text whole,
never cut, when it is that wide already. Every integer type of every width (T4a) has the same two, padding its decimal
rendering, with `PadStart`'s `'0'`s going after a `-` sign as a number is written (`(-7).PadStart(4, '0')` is
`"-007"`); a `Char`, which inherits `U8`'s own methods (T29f), has neither - it is no `Integer`, and `U8`'s two are the
`Integer` trait's default, which a `Char` does not reach - so a `Char` padded is written `($c).PadStart(n)`, its
character. Every integer type of every width, `U8`
included, has `n.Format(base Radix = 10) String`: new text writing `n` in `base`, `2` to `36`, the digits past `9` being the
lowercase letters, with a `-` before a negative number's digits and nothing else - no prefix, no padding, no `_`
(`(255).Format(16)` is `"ff"`, `(-255).Format(16)` is `"-ff"`, `I64`'s most negative is written whole). It is what
`ParseInt` and `ParseUint` read back in the same base, and in base `10` it is `$n`; an unsigned value's text is its
bits read unsigned (`U64(-1).Format(16)` is sixteen `f`s), and a `Char`'s is its code (`'A'.Format(16)` is `"41"`, the
method a `Char` inherits from `U8`). The base is a `Radix`, the prelude's `type Radix I64` whose constructor fails with
`TextError.BadBase` (`? TextError.BadBase`, R1c) for a number outside `2` to `36` other than `0` - the base the text
says, which `ParseInt` and `ParseUint` read as any of a literal's three forms and `Format` writes in decimal: a literal
base is checked while compiling (T29d), so `(255).Format(16)` and `t.ParseInt(16)` cannot fail for it and `Format(40)`
is a compile-time error, and a base computed while the program runs is made one with `Radix(b)`, which can fail - one
error, for every function taking a base.

The prelude declares the complex numbers `C16`, `C32` and `C64`, named by the width of each part (two
`F16`s, two `F32`s, two `F64`s): structs `(Re, Im)` with `Im` defaulting to `0`, the operators `+ - * /` and unary `-`
(E31), `Conj()`, `Norm()` (the squared magnitude) and `Scale(k)`, each computed in the part's own type - except
division, which never squares a part of the divisor, so a quotient is as accurate as the type allows wherever it is
representable: `C16` and `C32` divide in `F64` and round once, `C64` divides by Smith's method.

The prelude declares two 8-bit float formats as storage types: `F8E4M3` (4 exponent bits, bias 7, 3 mantissa bits;
no infinity, one NaN, largest value 448) and `F8E5M2` (5 exponent bits, bias 15, 2 mantissa bits; IEEE-style, with
infinities and NaNs, largest finite value 57344). Conversion into either **saturates**: a value beyond the largest
finite one, an infinity included, becomes that value with its sign, NaN stays NaN, and a zero keeps its sign (as does
a value rounding to zero). `==` compares values as IEEE 754 does: a NaN
equals nothing, itself included, and `-0` equals `0`. Each is a struct holding its `Bits` (a `U8`), built
from a number - `F8E4M3(x)` rounds `x` to nearest, ties to even - and read back with `F64()`; it renders as the value
it holds. They are for storing values compactly, not for computing in: arithmetic is done after converting.

Every float type has `x.Fixed(n)`: `x` as text with `n` digits after the point (none, and no point, for `n` at most
`0`), rounded to the nearest such number, a tie to the even one - exactly, as C's `"%.*f"` rounds - with a `-` where
`x`'s sign bit is set, so `(-0.04).Fixed(1)` is `-0.0`. A NaN is `nan`, an infinity `inf` or `-inf`, as `$` writes them
(E11a). It is ordinary computation in the prelude, so it is evaluated while compiling (K1) as at run time.

**M19f (writing text).** Writing text is `std/io`'s - beside the prelude's `Print` and `Println` (M19d), which end the
program where a write fails - with no words of the compiler's own:

```
fn Put<T>(x T) ? io.Error             # x as $ renders it, to the standard output
fn PutLn<T>(x T = "") ? io.Error      # x as $ renders it and a line end, to the standard output
fn PutErr<T>(x T) ? io.Error          # x as $ renders it, to the standard error
fn PutErrLn<T>(x T = "") ? io.Error   # x as $ renders it and a line end, to the standard error
```

Each takes one value of any type and writes it as `$` renders it (E11a) - text as it is, `try io.PutLn(n)`, `try
io.PutLn("n is " + $n)` - as the prelude's `Print` and `Println` do.
`PutLn` and `PutErrLn` write the text and its line end as one write. Each call writes at once, with nothing held
back - a buffered writer for much output is `std/io`'s `Writer`. A write the system does not complete fails with
`io.Error`, as `io.Write` does, and is written with `try` like any other fallible call. A write is an effect, so a call
of one is never evaluated while compiling (K1) and is performed under the evaluator (B3e).

Beside them, `fn Show<T>(v T, at Place = Place.Here) T` writes `FILE:LINE:COLUMN: $v` - the place of the call (E40)
and the value rendered (E11a) - and its line end to the standard error, then gives `v` back, so a value is looked at
where it stands: `y := io.Show(f(x)) + 1`. A failed write is ignored, the one call of std that does not report one:
a look that could fail would need a `try` at every use, and a lost look changes nothing the program computes.

The output verbs end in `Ln`, as `Println` and `Scanln` do (the user's call, 2026-11-16): `io.PutLn`, `io.PutErrLn`,
`Writer.PutLn`; the nouns keep `Line` (`Reader.Line`, `io.Lines`).

**M19h (files and descriptors).** An open file is a `std/os` `File`: `type File unique struct(fd I32)` whose destructor
closes its descriptor (C9, O15) - where its holder lets go of it, as `net.Conn` closes its socket - so no program writes
a close (the user's call, 2026-11-16; principle 1: a resource has a destructor). `os.File.Open(path)` (to read) and
`os.File.Create(path)` (to write, created or emptied) are its builders (D19), failing with `os.Error`; `f.Read(buf)` and
`f.Write(data)` read and write it as `io.Read`/`io.Write` do, and `f.Fd()` gives the descriptor's number for a C function
(the `File` still closes it). A failure the system reports only at the close is not reported - a destructor has no
caller; a buffered `Writer`'s `Flush` is where a write's failure is seen, and stays explicit. `io.Reader`, `io.Writer`
and `io.Lines` take what they read or write as an `any io.Descriptor&` (T32): `type Descriptor trait { Fd() I32 }`, met
by `os.File` and by `I32` itself (the prelude's `fn (fd I32) Fd() I32`), so they take a `File` by reference and a bare
descriptor alike - `io.Stdin`, `io.Stdout` and `io.Stderr` stay the `I32`s 0, 1 and 2, closed by nothing, and a pipe's
end is an `I32`. The descriptor's number is read once, when the reader or writer is made; the `File` must outlive it, as
it must outlive any use of its `Fd()`. An integer literal given there is an `I64` (an `any` gives a literal no target
type), which has no `Fd`: a literal descriptor is written `io.Stdout` or `I32(3)`. `io.Write(fd, data)` and
`io.Read(fd, buf)` stay on the bare `I32`.

The read counterpart of `Writer` is `io.Reader(from)`, a buffered input (4 KiB at first, doubling while a read fills it up to 64 KiB, and for a longer line; a reader's size changes nothing a program can see, so it is not a parameter) also behind `io.Lines(from)`: `Line()` (the next
line, as `Lines.Next` gives it), `Word()` (the next run of non-whitespace, line ends skipped), `Next<T>()` (the next word as
a `T`: an integer by `T.Parse`, a float by `ParseFloat`, a `Bool` from `true`/`false`; failing with `io.Error`, `Exhausted`
or the prelude's `ParseError`), `Bytes(n)` (exactly `n` bytes; `Exhausted` if the input ends first, the bytes read
dropped), `Available()` (for streams - a terminal gives a line for each Enter, a pipe or socket what came in one piece: what the buffer holds, else what one read brings, blocking until a byte comes; the bytes of a UTF-8 character not yet whole stay for the next call; `Exhausted` at the end) and `All()` (everything left). A read that fails is `io.Error.Failed`; the end of the input is `Exhausted`, as it
is now, so a later call reads again.

A method may not share a name with a **field** of its receiver type; such a call is a compile-time error, so
`x.f` names exactly one thing.

**M19e (defaults).** A method whose receiver is a type variable constrained by a trait - `fn (s S) Describe<S Shape>()
I32`, `fn (it mut I&) Count<I Iterator<T>, T>(keep fn&(x T) Bool) I64` (G3b) - is a **default** of that trait: a method of
every type that satisfies it, written once. It is declared in the trait's own module, and may not reuse the name of a
method the trait requires. `l.Iter().Count(f)` calls the `Count` declared for `Iterator<T>`, since a `List`'s
iterator satisfies it: the call is an ordinary generic one (§12), its receiver's variable bound to the value's type
and its other variables through the trait (G9c), compiled for that type with direct calls throughout. A default
applies only where the value's type has **no method of its own** by that name - a type's own method always wins,
from a direct call and from generic code alike - and is looked for among the traits declared in the calling module,
in the modules it imports, and in the prelude. When two such traits each declare a default of that name and the type
satisfies both, the call is a compile-time error: it cannot choose.

A type's own method of a default's name **overrides** it, and must have the default's signature (with the trait's
variables bound for the type, and receiver mutability included); one with the same name and another signature is a
compile-time error at the type's method, for every trait the type satisfies among those M19e looks in, since it
could not answer both. A default generic in a type of its own (`Fold`'s `U`) is compared by its parameter count.

**M19b.** A method call's receiver need not be a name at all. Wherever a postfix `.` member access (§5.5)
is followed by an argument list, everything to its left is the receiver: `items[i].Area()`, `f(x).Size()`.
This is the only spelling that reaches a method on an indexed or returned value, since the
`alias-chain IDEN ( args )` call form (E13) reaches only identifiers. Resolution is M19's and M19e's,
unchanged; a name that is neither a method of the receiver's type nor a default of a trait it satisfies is a
compile-time error here rather than a member access.

**M7.** A private name is a compile-time error to reference from outside its declaring module, even
if the referencing code otherwise has a valid path to it (e.g. through a correctly-resolved import
alias chain, §4.4).

### 4.4 Cross-module name resolution

**M8.** `alias-chain ::= { IDEN "." }` — zero or more import aliases, each already followed by its
own `.`. A name, from the referencing module's own or from another module, is written
`alias-chain IDEN`: `Name` (zero hops, `alias-chain` empty), `alias.Name` (one hop), `a.b.Name` (two
hops), and so on to any depth. Every rule elsewhere in this specification that names a possibly
cross-module type, function, error type, or variable is built on this same `alias-chain IDEN` shape,
so it is cited here once rather than repeated at each site.

**M9.** Resolving an alias chain is a left-to-right walk: the first alias is looked up among the
*referencing* module's own imports (M3) — always permitted, regardless of that import's own
visibility (M6 does not apply to your own directly-declared imports). Each *subsequent* alias in the
chain is looked up among the *previously reached* module's own imports, and requires that import's
own alias to be public (M6) — this is exactly what re-export (§4.5) means. The final identifier in
the chain is looked up, and its own visibility (M6) checked, in the module the walk arrives at.

**M10.** If, at any hop, the named alias does not exist among the relevant module's imports, or (for
a hop past the first) is private, or the walk would revisit a module already visited earlier in the
same walk, that is a compile-time error.

**M11.** An alias chain of any length is accepted in every position that names a type, a function
(including a constructor, §9),
an error type, or a global variable: type references (§2.9), call targets
(§5.4), the `error` statement
(§7), `catch` clauses
(§7), a bare variable read or write
(§5, §6.2), and
array literal construction (§5.6).

**M12.** An enum value (`Type.Case`, §5.7) is alias-qualified like any other cross-module name: the
identifiers before the trailing case name are an alias chain (M8) followed by the enum type's own name, so
`Lib.Dir.North` names a word of an imported type to any chain depth. Both the type and the word are subject
to M6/M6a — a private type is unreachable, and a private word is unnameable even where its type is public. A case
with no payload written as a chain is a value like any other, so it may be a method call's receiver
(`Color.Red.Hash()`, `lib.Dir.North.Hash()`, M19).
A private word's *value* still crosses the boundary normally; only its name does not. The same holds wherever a case
is named - in a case test or after `as` (E32) and in a pattern (S13b): the chain is resolved, and the type it reaches must be
the very enum of the value (its module and name), so another module's same-named enum is a different one.

**M13.** Resolving a multi-hop alias chain (M8) needs every intermediate module's imports known. They always
are: every module the program reaches is loaded and its imports resolved before any module is parsed, so in a raw
import cycle (M2) the order in which a module declares its imports never decides whether a chain through them
resolves. An import in a top-level `if` that only compile-time evaluation decides (B9c) is known once the condition
is decided: every module whose chains reach the deciding module is then read again with it, before the program is
checked again, so such a chain resolves as any other.

### 4.5 Re-export

**M14.** An import is **re-exported** exactly when its own alias (explicit or derived, M3–M4) is
public (M6). A module importing *this* module can then reach the re-exported module through it, by
chaining through the alias (§4.4) — this is the only mechanism for transitive visibility; there is
no separate opt-in re-export declaration.

**M15.** Re-export composes to any depth: if A re-exports B and B re-exports C, a module importing A
can reach a name declared in C as `a.B.Name` (M9).

### 4.6 Reachability restrictions

**M16.** Within one module, the set of modules reachable from it — its own directly-declared
imports (M3), together with, for each such import, everything transitively reachable from it purely
through re-exported (public) aliases (§4.5) — must contain no underlying file more than once. If the
same file would be reachable two different ways from one module (whether by importing it twice
directly under different aliases, or once directly and again through another import's own
re-export), that is a compile-time error.

**M17.** A cycle in the *public*-reachability graph specifically (as opposed to an ordinary raw
import cycle, M2, which is unrestricted) — a module re-exporting something that, through a chain of
further re-exports, eventually re-exports that same module back — is a compile-time error.

**M18.** M16 and M17 do not restrict two *unrelated* modules from both directly importing the same
third module; each module's own direct import is a single path from that module's own perspective,
and only overlaps *within one module's own reachable set* (M16) are restricted.

**M20.** An import's **alias name is reserved** in the module that wrote the import. No type, function,
global variable, local variable, or parameter declared in that module may reuse it; doing so is a
compile-time error, reported against the reuse. (The alias is reserved only in its own module — an
unrelated module is free to declare that name, and two modules may import the same third module under
different aliases.)

The reservation is what makes the left of a `.` mean exactly one thing. Both a cross-module name
(`lib.f()`, M8) and a method receiver (`m.Add(n)`, M19) are written as an `alias-chain`, so without it a
name that was both an alias and a declaration would have two valid readings with no stated tiebreak.

**M21.** A module may declare several **methods** with the same name, provided no two have the same
receiver type — where a receiver's reference marker does not count (`(p Point)` and `(p Point&)` both
declare a method of `Point`), and an array receiver is identified as M19 says. A method may also share its
name with at most one ordinary function. Any other reuse of a name is a compile-time error. A method whose receiver
names one instance of a generic type (`fn (b Box<String&>&) Describe()`) is that instance's method alone: another
instance (`Box<I64>`) has no such method of its own, and takes the trait default of that name where there is one
(M19e). Several instances may each declare one (`Box<String&>`'s and `Box<I64>`'s `Describe`), each found for its own
instance, and beside them one written with variables (`fn (b Box<T>&) Describe()`) serves every other instance: a
receiver naming the instance exactly is chosen before one written with variables, whichever is declared first (G8a's
precedence). Two methods of one name that some one instance would take alike - two for the same instance, or two written
with variables that one instance meets (a variable matching anything, so `Box<T>` and `Box<U>` meet) - are a
compile-time error at the later declaration, with a note at the earlier; a method of a type that is not generic
declared twice is the same error, and a receiver naming a type not known meets no instance (one error, where the type is
written). Whatever the compiler asks of a type's own methods - whether it declares `Eq` or `Hash` (E10a, E10b), its own
methods before its base's (T29f) - it asks of the instance: `Box<I64>`'s `Eq` is not `Box<Bool>`'s, which keeps the
supplied `Hash` and part-by-part `==`.

This is what lets two types declared in one module both satisfy one trait (T31): without it a given
method name could be written only once per module, and two shapes in one file would not compile. It
involves no overload resolution: a method is reached only through its receiver (M19), which names the type
and therefore the method.

## 5. Expressions

### 5.1 Grammar overview

**E1.** Expressions are built in four layers, tightest-binding first:

```
expr     ::= binary [ "if" binary "else" expr ]   (E28)
binary   ::= unary { bin-op unary }          (precedence-climbing, see E5)
unary    ::= "not" binary | rendering | "embed" unary | { unary-op } power   (embed: E38)
power    ::= postfix [ "**" unary ]                                    (E5a)
unary-op ::= "-" | "~" | "++" | "--"
rendering ::= "$" [ "-" | "~" | "$" ] postfix                         (E11a)
postfix  ::= primary { index | member | call-on | "++" | "--" | "!" }
primary  ::= literal | try-expr | comptime-expr | call-expr | struct-literal
           | array-literal | comprehension | enum-value | lambda | match-expr | unreachable-expr | IDEN | "(" expr ")"
```

`match-expr` is a `match` used as a value (§6.4 S12b); `unreachable-expr` is `unreachable` where a value is expected
(§6.6 S16e); `comptime-expr ::= "comptime" expr` is a value computed while compiling (§13 K3). `index ::= "[" sub-item { sep sub-item } [ line-sep ] "]"`
with `sub-item ::= expr | [ expr ] ":" [ expr ] | "..."` (several indices only for a type's `At`/`SetAt`, E31, E31e; one
range alone is a slice, E16a; a range or `...` among several items a subscript by axes, E16f), `member ::= "." IDEN [ "(" list(arg) ")" ]`. A `member` carrying an
argument list is a **method call** on everything to its left (§4.4 M19b), not a member access.
`call-on ::= "(" list(arg) ")"` calls the function value everything to its left gives (E13b). Every one of these lists
follows the listing rule (L18a); a parenthesized expression, `"(" expr ")"`, is no list.
Postfix `++`/`--` and unary `++`/`--` are the same
two operators in prefix and postfix position (E5); both require the operand to be an assignable
lvalue (§6.2).

**E2.** A `primary` that is a bare `IDEN` is a variable or function read: a local, a parameter, a
module-level global, a module-level function name, a build constant (B10) or a constant of the prelude (M19d),
resolved by innermost-scope-first lookup (D3).
A bare `IDEN` immediately followed by `member` is additionally checked, before ordinary member
resolution, against every rule in §4.4 for a cross-module alias
chain; if it resolves as one, ordinary member resolution does not apply to that leading identifier.

**E3.** `call-expr ::= alias-chain IDEN [ type-args ] "(" list(arg) ")"`, and
`arg ::= expr | "default" | expr "for" IDEN [ "," IDEN ] "in" binary [ "if" binary ]` (E14a; the last, an argument
comprehension, G37) (§4.4 M8),
covered in §5.4. The optional `type-args` (§12.3 G8) is valid only when the name is a generic struct
type, where it names the instantiation whose constructor is being called (G10a), or a generic function, where it names
the instance being called (G12). A method call takes them too, after the method's name: `x.Narrow<I32>()`,
`xs.Map<U>(f)` (G12). Where `IDEN <` begins type arguments rather than a comparison is decided by the name - a type,
or a generic function, the module declares or reaches through its imports' aliases - and otherwise, after any name,
by what follows (C#'s rule): a `<` written directly after the name, whose tokens up to its matching `>` are those a
type is made of (names, `.`, `,`, `&`, `?`, `mut`, `fn`, `return`, parentheses), on one line, with `(` directly after
that `>` - no space on either side - begins type arguments of a call. So `f<I32>(x)` and `x.Narrow<I32>()` are calls,
whatever `f` is, and `a < b and c > (d)`, `k < m > (0)` and `p.n < m > (d)` - spaced as comparisons are written - are
comparisons (E30's chains among them). Written with spaces and an empty `()` after, which no comparison has
(`x.Narrow <I32> ()`), it is a compile-time error naming the touching form.

**E4.** `literal ::= BOOL_LIT | NULL_LIT | INT_LIT | FLOAT_LIT | CHAR_LIT | STR_LIT`. An expression `op` is a
**literal expression** (relevant to D15's `:=`, to T6's numeric adaptation, and to §5.6) exactly
when it is one of these token literals, an array literal (§5.6), or a
numeric (`INT_LIT`/`FLOAT_LIT`) token literal negated by a single leading unary `-` (§5.2 E11) — the
sign folds into the literal's own value at that point (a negated `U64` literal is the `I64` it then is, so
`-9223372036854775808` is `I64`'s minimum, and one below that minimum is an error), the same way T8's compile-time-constant array
size already treats this one shape as effectively still a literal - recursively including one whose
own sub-expressions (array elements) are themselves literal expressions where
required. A parenthesized literal, a variable read, and a function call are never literal
expressions, even if their value is known at compile time.

**E4a (literal-only expressions).** An expression built only from numeric literals (`INT_LIT`, `FLOAT_LIT`,
`CHAR_LIT`), parentheses, prefix `-` and `~`, and the binary operators `+ - * / % & | ^ << >>` is a **literal-only
expression**. It is not a literal expression (E4) - with no target, `x := 1 + 2` declares what its value as one literal would (D15) -
but wherever a literal adapts
(T6: an initializer, an assignment, an argument, a returned value, a `try` default, a `case` value, an operand beside
a typed one) it adapts exactly as one literal does: its value is computed while compiling, and it is then the one
literal holding that value. The value is computed **exactly** - an integer as a mathematical integer, never wrapped
(E6c is the run time's arithmetic, not this), and a float in `F64`, its literals' own type (T6a), each operator
rounding once as `F64` arithmetic does, the result rounded once more to the target. Each operator applies to its
operands as their types say, two literals of differing types meeting as T6 ranks them: `7 / 2` is `3` and
`(1 + 2) * 0.5` is `1.5`. A shift is exact too - `x << n` is `x` times 2^n and `x >> n` the floor of `x` over 2^n,
the amount bounded by no width - so `x I64 = 1 << 40` is 1099511627776 and `x I32 = 1 << 31` is an error, the value
2147483648 not fitting (E8a's width check is for a shift nothing adapts). The exact computation holds every value an
integer type holds, from `I128`'s least, -2^127, to `U128`'s greatest, 2^128 - 1, at every step - so `x I128 = 1 <<
100` and `x U128 = 0xFFFF_FFFF_FFFF_FFFF << 64` are as written (T4a), while a value past that range - `1 << 128`, or
`340282366920938463463374607431768211455 + 1`, even where a later step would bring it back - has none, and is an error,
as is a negative amount (E8a). A value past 64 bits adapts only to a type wide enough for it: with nothing adapting it (`x := 1
<< 100`) it is an error naming the type to write, since a literal's own type is at most `U64` (T6a). Beside a value past
64 bits, in `<<` and `& | ^`, a pattern of at most 64 bits (L10a) is its bits. So `b U8 = 1 + 2`, `f F32 = 0.5 * 2.0` and `u U64 = 9223372036854775807 + 1` are valid,
`g < 1.0 / 3.0` with `g` an `F32` compares two `F32`s as `g < 0.333` would, and `b U8 = 200 + 100` and
`x I32 = 2147483647 + 1` are compile-time errors: the value does not fit. It is likewise an error where the value
has none - a float computation whose finite operands give an infinity (`1e308 * 10.0`) - and an integer `/` or `%` by
a literal-only divisor whose value is zero is an error wherever it is written (E6a). A float divided by zero is an
infinity or a NaN (E6a), which are values of every float type. Only literals take part: a name - an immutable global
or a build constant included - does not, nor does a conversion or a call. With nothing adapting it, a literal-only expression is an
ordinary expression of its literals' own types (T6a).

A **conditional of literals** - `a if c else b` (E28), or a `match` used as a value (S12b), every value of which is a
numeric literal, a literal-only expression or itself such, as `1.0 if x > 0.0 else 0.0` - adapts wherever a literal
does, as a literal-only expression does: beside the values of a conditional or match it stands in (E28, S12b), beside
a typed operand (E6d), to a target, in an inference (G9a). Every value it can give adapts, or - one of them not
fitting - none does, and the error is that value's. Its condition still runs, so it is no constant; only its type is
its literals'. With nothing adapting it, its type is its values', the widest of them (E28).

### 5.2 Operators

**E5.** Binary operators, loosest to tightest (all left-associative — a chain of same-precedence
operators groups left-to-right):

| Precedence | Operators |
|---|---|
| 1 (loosest) | `or` |
| 2 | `xor` |
| 3 | `and` |
| 3½ | prefix `not` (E7a) |
| 4 | `==` `!=` `is` `is not` (E10d, E10c) |
| 5 | `<` `<=` `>` `>=` `in` `not in` (E29; the four ordering comparisons chain, E30) |
| 6 | `\|` |
| 7 | `^` |
| 8 | `&` |
| 9 | `<<` `>>` |
| 10 | `+` `-` (`+` on text joins it, E11b) |
| 11 (tightest) | `*` `/` `%` `@` (`@` only as a type declares it, E31) |

The bitwise operators bind tighter than the comparisons and looser than the shifts, as in Go and Rust: `x & 1 == 0`
is `(x & 1) == 0`, `a | b < c` is `(a | b) < c`.

Unary prefix operators (`-`, `~`, `++`, `--`, `$`) bind tighter than every binary operator; `not` is the
exception (E7a), and `**` binds tighter than they do (E5a). The conditional `a if c else b` (E28) binds looser than
every binary operator.

**E5a (`**`, the power).** `a ** b` is `a` raised to the power `b`: the call of `a`'s type's `Pow` with `b` (E31), so
on a number it is the prelude's method - `x ** 2.0` is `x.Pow(2.0)` for a float, its exponent of the float's own type,
and `n ** 3` is `n.Pow(3)` for an integer, its exponent a `U32` (M19d) - and a type declaring `Pow` takes it as it takes
`+` through `Plus`. It binds **tighter than the prefix operators** and **to the right**, as in mathematics: `-x ** 2`
is `-(x ** 2)`, `2 ** 3 ** 2` is `2 ** 9`, and the exponent is a `unary`, so `2.0 ** -1.0` needs no parentheses; a
`$` renders the `postfix` after it, so `$x ** 2` raises the text and `$(x ** 2)` is written. The exponent adapts to
`Pow`'s parameter as an argument does (T6: a literal, a literal-only expression); a literal base adapts to the number
type wanted where one is (an initializer's, an operand's beside a typed one, E6d), and is otherwise of its own type
(T6a), as a literal receiver is (E13c) - so `e F32 = 2.0 ** 3.0` is an `F32` and `2.0 ** f` with `f` an `F32` an
`F64`. An integer exponent that is no literal is a `U32` or converted to one (`n ** U32(k)`), as `n.Pow(k)` asks. A
type with no `Pow` - a `Bool`, a struct declaring none - has no power, a compile-time error naming `Pow`. On arrays
`**` works lane by lane (E39), each lane its element type's `Pow`. `x **= y` is `x = x ** y` (S4), its exponent adapting
as `**`'s does. `Pow` folds where its exponent is constant (M19d), so `x ** 2.0` is `x * x`.

**E6.** `+ - * / %` require both operands to be of one numeric type (T5, T27) and produce that
type, subject to T6's numeric-literal adaptation and T6b's meeting of two numbers at the wider. `%` requires both operands to be integer types.
Mixing distinct numeric types that do not meet - by T6b, or with a literal by E6d - is a compile-time error;
see §5.11 E26 for the explicit conversion this requires instead.

**E6a.** Integer `/` and `%` have **undefined behaviour** for two operand pairs, and neither is checked
at run time in a release build (a checked build stops on both, E16g):

- a **zero divisor**, for either operator and either signedness;
- the **most negative value divided by `-1`**, for a signed type, whose true quotient is one past the
  type's maximum. `%` is included: its result is mathematically `0`, but the instruction is the same one.

Where the divisor is a literal, or a literal-only expression (E4a), whose value is zero the check is made at
compile time and is an error there, which costs nothing to apply; so is one known zero while compiling otherwise
(E16h). Float `/` is not undefined at all: IEEE 754 defines division by zero as an
infinity and `0.0/0.0` as a NaN, which are values.

Unlike E8a and E26a, both shapes here fault on common hardware — `#DE` on x86, reported as SIGFPE — so
they are usually fatal rather than silent. That is a property of the target rather than a guarantee: being
undefined, the operation may be removed or transformed before it ever executes.

**E6c.** Integer arithmetic **wraps**. The result of `+`, `-`, `*`, unary `-`, `++`, `--`, their compound
assignments and `<<` on an integer type is the true result reduced modulo 2^w, `w` being the type's width: a
signed type (`I32`, `I64`) is two's complement, so `I32` 2147483647 + 1 is -2147483648 and `-` of the most
negative value is itself; `U8` is unsigned, so 255 + 1 is 0 and 0 - 1 is 255. `<<` discards the bits shifted
out; `>>` shifts in the sign bit for a signed type and zeros for `U8`. Overflow is never undefined, never
checked and never trapped, and compile-time evaluation (§13 K1) wraps identically - so hashing and checksums may
rely on it. A program wanting overflow detected checks for it itself, or calls `std/arith` (E15a), which checks it there;
one wanting results clamped at the type's limits instead writes `arith.Saturating` (E15a).
Wrapping is deliberate, not a gap: it is the one defined result that costs nothing, where a check on every operation
would be a cost the code does not show. Division is the exception, by E6a.

**E6d (a literal another operand cannot hold).** Beside an operand whose numeric type cannot represent its value
(T6), a literal - or a literal-only expression, E4a, taken as the one literal holding its value, or a conditional of
literals (E4a), every value of which must fit - does not adapt; the two **meet at the literal's own type** (T6a: `I64`, or `U64` for one above `I64`'s maximum, for an integer; `F64` for a
float; for a conditional, the widest of its values' own types, each value - a literal-only expression, a shift among
them, computed exactly as E4a computes it - then adapting to that type) as two numbers meet (T6b), losing nothing: the other operand flows into that type and the operation is that
type's. So with `b` a `U8`, `b + 300` is an `I64` (and `b + 3` stays a `U8`, the literal fitting); with `one` an
`I32`, `0x7FF0000000000001 * one` is an `I64`; with `u` a `U32`, `u - (-1)` is an `I64`; with `g` an `F32`,
`g + 1e300` is an `F64`. Where the other operand's type does not flow into the literal's own type - `u - (-1)` with `u` a
`U64`, since a `U64` flows into no signed type; an integer beside a float literal - the two do not meet, and that is a
compile-time error: one is converted.

**E6b (withdrawn).** `+` on arrays is E39's lanes; on text (a `String`) it is E11b's join.

**E7.** `and or xor` require both operands to be `Bool` and produce `Bool`. `and` and `or`
**short-circuit**: the left operand is evaluated first, and the right one only when the left has not
already decided the result — `and` stops at a false left operand, `or` at a true one. So
`p is not null and p.x > 0` never reads through a null `p`. `xor` always evaluates both operands, since its
result depends on both.

**E7a.** `not-expr ::= "not" binary` (its operand at the precedence of `==` and tighter). `not` requires a
`Bool` operand and produces `Bool`. It binds **looser** than every comparison and bitwise operator and
tighter than `and`/`or`, so an expression reads as the sentence it spells: `not a == b` is `not (a == b)`,
and `not a and b` is `(not a) and b`.

**E8.** `& | ^` require both operands to be of one integer type (T5) and produce that type, subject
to T6's numeric-literal adaptation and T6b's meeting at the wider; `~` is unary and requires one integer operand, producing that
type. `<< >>` each require their *shifted* (left) operand and their *shift-amount* (right) operand to
independently be integer types, but the two need not be the same type as each other (T6's adaptation is
therefore never relevant between them specifically - there is no "match" requirement to adapt into);
the result is the shifted operand's own type.

**E8a.** A shift amount outside `[0, w)`, where `w` is the **shifted** operand's width in bits, is
**undefined behaviour** — the two operands need not share a type (E5), and it is the left one's width that
bounds the right one. Nothing is checked at run time in a release build (a checked build stops on it, E16g). Where the amount is a literal or a literal-only expression
(E4a) - or any value known while compiling, E16h - the check is made at compile time and an out-of-range one is a compile-time error, which costs nothing to
apply - at every width (T4a: `u << 7` on a `U7`, `x >> 128` on an `I128`), in a compound assignment (`x <<= 9`) and
lane by lane (E39) alike. The one exception is a shift that is itself part of a literal-only expression something adapts (E4a): it is
computed exactly while compiling, so only its result must fit (`x I64 = 1 << 40`); a negative amount is still an error,
and with nothing adapting it the shift is its literal's own type's and the amount is judged against that width.

This is not merely undefined in the abstract: the result is architecture-dependent. x86 masks the count
to the low bits of the operand width, so `1 << 32` yields `1`; other targets yield `0` or trap. A program
that shifts out of range has no portable meaning.

**E8b (a shift of a literal).** A shift whose shifted operand is a literal (or a literal-only expression, E4a) and whose
amount is not - `1 << s` - has the type that literal would have standing where the shift stands: where the shift
lands in a target of an integer type (an initializer's, an argument's, a return's, an assignment's - T6), or beside an
operand of one in a binary operator (T6's adaptation to the other operand), the literal adapts to that type, and the
shift is computed at its width. So `x I64 = 1 << s` and `i64 + (1 << s)` shift an `I64`, as their `1` alone would have
been one. The same holds through arithmetic of such shifts with literals - `mask I64 = (1 << s) - 1` - every literal in
it adapting together. With nothing adapting it, the literal keeps its own type (T6a): in `y := 1 << s` the shift is an
`I64`'s. The literals must hold values of the type they adapt to, as T6 requires of any literal; only a primitive
integer type is adapted to (a declared type is entered through its constructor, T29d).

**E9.** `< <= > >=` require both operands to be of one numeric type (subject to T6's numeric-literal
adaptation and T6b's meeting at the wider) and produce `Bool`; there is no ordering on any non-numeric type.

**E10.** `== !=` accept operands of any single type `T27`-matching pair (subject to T6's own
numeric-literal adaptation) and produce `Bool`; `a != b` is always `not (a == b)`. They compare **contents**: two
references written as the operands compare what they name, by the rules below for values (a null equal only to another
null); inside a value - a field, an element, a payload - they compare what it stores, except where a type says what it
is equal by:
- a type that **declares `Eq`** (E10a) is compared by it wherever it stands - as a value, as a part of one, or behind a
  reference: `a == b` is `a.Eq(b)`. Through references a null equals another null and nothing else - `Eq` is never
  called with a null. The prelude declares `Eq`, by contents, for every array (`Array<T>`, a declared array type with no
  `Eq` of its own, `String` - lengths first, then each element by this same rule), `List` (the same elements in the
  same order), `Map` (the same keys, each with an equal value, whatever order they were put in) and `Vec`; two arrays
  of known, different lengths (T7c) meet at the run-time length both flow into, and are unequal;
- otherwise, a primitive by value; an enum value by its case first, then its payload's fields by this same rule; a
  struct value field by field by this same rule;
- a reference held inside a value, to a type with no `Eq`: identity - two are equal exactly when they name the same
  storage, or are both null (so a back link or a cycle ends the walk); the same where the operands are what a type
  argument stands for (S4a: `Vec<Node&>`'s elements);
- two `any` values (T33): a compile-time error - instances of two types have no contents in common; `is` (E10d) asks
  whether they name one object;
- a function value: identity (T21).

A reference compared with a value of its referent's type (`r == N(1)`) compares the value it names with that value, by
the rules above - a value has no storage of its own to be the same as (E12's copy out). A case written as an operand
(`e == Shape.Circle`) is a test of the case, not a value (E32), and a comparison with the `null` literal by `==` or
`!=` is a compile-time error: the null test is `x is null` (E10c).

The comparison takes no shortcut through identity, and it walks only what these rules say: a value whose parts reach
values of its own type through what declares `Eq` - a struct holding an array of its own type, `type S struct(xs
Array<S>&)` - is compared level by level, to whatever depth the data has. Data that holds **itself** that way (an element
naming the array it is in) is compared without end, as any unbounded recursion runs, until the stack is exhausted; a
comparison evaluated while compiling (K1), or under the evaluator (B3e), stops with a message instead, each level it descends
counting as a call does against the evaluator's depth limit. A struct or enum reference with no `Eq` held inside a value
(identity) ends any such walk.

**E10c (the null test).** `x is null` is the **null test**: whether a reference, or a function value, holds none, or
whether an error value (T20) holds no error; `x is not null` is its negation, `null is x` and `null is not x` the same
tests, and `not x is null` the same question (E7a). It stands at precedence 4 (E5) and never calls a type's `Eq` or
`eq` (E10a): it compares what the operand stores with null, whatever the type declares. `x is null` and `x is not null`
are compile-time errors whose help names `x is null` and `x is not null` (`olang fix` rewrites them). The null test of an `x` that cannot be null - a number, a `Bool`, a struct or enum
value, an array not marked `?&` (T2c), a reference or a function value never null (T2c, T21), an error value a test
or a word written says holds one (T20) - and `null is null` are compile-time errors. Where it holds, or fails, it
narrows a local, a parameter or a field path of one (S8e, S8d).

**E10d (identity, `is`).** `a is b` is whether two references name **one object** - the same storage, or both null -
and `a is not b` its negation. It never calls a type's `Eq` (E10a) and never follows a reference into what it names: two
distinct instances equal by `==` are not one object. An operand that is a value is the object its place is (a variable,
a field, an element): `r is v` is whether `r` names `v`; a value with no place of its own (a literal, a call's result)
and two values (`a is b` of two `I64`) are compile-time errors - a value has no storage of its own to be the same as;
`==` compares contents. Both operands are of one type, references' permissions and `?` aside. Two function values are
one object where `==` says they are (T21). `is` and `is not` stand at precedence 4 (E5), with `==`:

```
is-expr ::= expr "is" [ "not" ] expr
```

**E10a (`Eq`).** A type takes over `==` by declaring the method `Eq`, or `eq` to keep it to its own module (M6b): then
`==` on it is an error anywhere else, the prelude's `Map` and an array's `Has` included. It takes one parameter, of the
receiver's own type in either shape (`T` or `T&`), result `Bool`, no errors, and neither the receiver nor the parameter
`mut`. Any other method named `Eq` or `eq` taking one parameter is a compile-time error; one taking another number is an
ordinary method (E31), and `==` on the type is the language's.
`Eq` must behave as an equality - reflexive, symmetric, transitive - which nothing checks. Everything that compares
values goes through `==`, and so through `Eq`: `match` on a value (S13), `x in c` (E29), and a `Map`'s keys - but a case
written as an operand is a test of the case (E32), and `Eq` is not called for it. A
built-in type declares none; its `==` is the language's.

**E10b (`Hash`).** A value hashes in agreement with `==`: values that compare equal hash equally. A type may declare
`Hash() I64` itself - or `hash`, private to its module (M6b) - and must when it declares `Eq` or `eq`. Otherwise the
compiler supplies one for every other integer width (T4a) - the eight's mix of the value, a width past 64 bits its low
word mixed with its high word's hash - for an error value (T20: its code, under its own set's numbering), and for a **struct, enum or array value** whose type declares neither (in
either spelling) and every part of which has a hash: the parts' hashes
combined in order (an enum's case first, then the payload of the case it holds; an array's elements through the
prelude's `HashElements`). The prelude declares `Hash` for `Bool`, the eight integer types of 8 to 64 bits, `String`, and - agreeing with their `Eq` - `Vec` and `Map`
(its entries' hashes summed, so the order they were put in does not count), as `std/list` does for `List`; a float has none,
so neither does a value holding one. A **reference** has a hash exactly where `==` compares what it names: one to an
array whose elements have one (its elements' hashes, as an array value's), or one whose type declares `Eq` and `Hash`;
one compared by identity has none. `Hash` never sees a null: `x.Hash()` on a null reference is `0`. A supplied `Hash`
is called as `x.Hash()` and meets a constraint (G19) such as a `Map`'s key - so a type declaring a method named `Hash`
(or `hash`) of another shape, an ordinary method (E31) holding the name, has none supplied.

**E11.** Prefix `-` requires a numeric
operand and produces that type (negation). `++`/`--`, prefix or postfix, require an integer- or
float-typed, mutable (§6.2) lvalue operand, and both read and write it: postfix yields the
pre-increment/decrement value, prefix yields the post-increment/decrement value, exactly as in C.

**E11a (`$` — a value as text).** Prefix `$` produces text — an `Array<U8>`, which is a `String` wherever
one is wanted (T29c) — holding its operand's textual rendering. It
is a **value** and a **temporary**: it has no storage of its own to borrow, so it is built in the scope of
whatever it flows into (E12c) — the current block for a local it initializes, the target's scope for a
reference it is assigned to or returned as. It binds as the other prefix operators do, tighter than any
binary operator, so `$a.b` renders `a.b`. Its operand is evaluated where the `$` stands: a value built only to be
rendered (`$Wrap(x)`) is built in the block the `$` is in and held to every rule there (C2d, O25c), never where the
text lands, which may outlive what that value holds. An instance of a type declaring a destructor built so is
destructed once, when that block closes (O16).

A type may say how it renders by declaring **`Str`** (E11c); every other value has exactly one rendering, fixed by
its type: the value written the way it would be in source:

- `Bool` — `true` or `false`.
- an integer type (`I8` ... `I64`, `U8` ... `U64`) — decimal, with a leading `-` for a negative value; an unsigned
  type's value as unsigned.
- a float type — the **shortest** decimal text reading back as the same value of the value's own type: the fewest
  significant digits (1 to 17) of a decimal that, read and rounded to the value's type (nearest, ties to even), is the
  value again; of the decimals that short, the one closest to the value (where two are as close, the one ending in an
  even digit) - so `0.1` renders `0.1` whether it is an `F64`, `F32`, `F16` or `BF16`, and `F64(F32(0.1))` renders
  `0.10000000149011612`. These are the digits the prelude's `F64.ShortestDecimal` gives, and Python's `repr` and
  JavaScript's `toString` write. At a power of two the values below lie closer than those above, so the shortest
  decimal may not be the nearest of its length: `2^-1017` renders `7.120236347223045e-307`, the one 16-digit decimal
  reading back, though `7.120236347223044e-307` is nearer. With `x` its decimal exponent, the digits are written positionally
  when `-4 <= x < 17` - padded with zeros (`100`, `10000000000000000`) or split by a `.` (`123.456`, `0.0001`) - and
  otherwise as `d.ddde+XX`, the exponent signed and at least two digits (`1e+17`, `1e-05`, `1.5e-07`), with a leading
  `-` for a negative value (`-0` for negative zero). An infinity renders `inf` or `-inf`, and every NaN `nan`, whatever its sign and payload
  (E33a).
- `Char` (T29h) — at the top level, the **character** it denotes, one byte long. Inside another value, that
  character written as a character literal: `'c'`, with `\n`, `\t`, `\r`, `\0`, `\\` and `\'` escaped (L11).
- an array of `Char` itself (a `String` included), in any of its shapes — at the top level, its characters unchanged
  (copied: the result is a new value, never a second name for the operand's storage). Inside another value, its bytes written as
  a string literal: `"text"`, with `\n`, `\t`, `\r`, `\0`, `\\` and `\"` escaped. Any other byte is
  written as itself.
- any other array — as an array literal writes it (E19): `Array<` and its element type, `>`, then its items:
  `Array<I32>[1, 2, 3]`, `Array<Point&>[Point(1, 2)]`, `Array<I32>[]` when empty. The element type is written whole -
  an array of arrays writes each element as an array of its own, `Array<Array<I64>>[Array<I64>[1, 2, 3],
  Array<I64>[4, 5, 6]]` (E21) - with every inner level's `mut` (T25b), `Array<List<mut Node&>>[...]`, but not the
  element's own, which a literal's elements take from where the literal goes: an `Array<mut Node&>` renders
  `Array<Node&>[...]`. An array of a declared type over `Char` is such an array: `Array<Letter>['a', 'b']`. So every
  rendering of an array, as every rendering of a collection the library declares (a `Vec`, a `Map`, a `List`: E19's
  literals, through their `Str`), reads back as the literal making it.
- a struct — its name, then its fields in declaration order in parentheses: `Point(1, -2)`.
- an enum — `Type.Case`, followed by the payload's fields in parentheses when the live case carries one:
  `Shape.Rect(3, 4)`.

  A struct's, an enum's or any declared type's name, in a value and in a rendering's type alike (a literal's made type,
  a type argument, an element type), is written as source writes it outside its module: its module's alias before it
  (`pair.Pair("k", 0.5)`, `list.List<json.Json>[json.Json.Null]`), the prelude's and the running program's own bare -
  as an error's is (B5).
- an error value (T20) — the error's name as an unhandled error prints it (B5), `ParseError.Empty`, `os.Error.Denied`
  with another module's type by its module's name; `null` for no error. An error type or a named set written as part
  of a rendering's type - an array literal's element type, a type argument - is qualified the same way:
  `Vec<os.Error>[os.Error.Denied]`.
- a declared type over a primitive or an array — as the type it is declared over (a `type Meters I32`
  renders as a number, a `type Letter Char` - `extends` or not - as a character).
- a value of a type declaring `Str` (E11c) — whatever `Str` returns, at the top level and inside another value
  alike, written unchanged (never quoted).
- a function — its signature, `(params) results ? errors`, every type written as source writes it, permissions
  included (`(l mut List<mut Node&>&) mut Node&`), preceded by its name when the operand names a
  declared function directly (`add(a I32, b I32) I32`) and by `fn&` for a function value, whose name is
  not known where the `$` is written (`fn&(a I32, b I32) I32`). A null function value is `null`.
- a reference — `null` when it is null, otherwise its referent. References are followed at most **8**
  deep along any one path from the operand; the next one is rendered as `...`, which is what makes a cyclic
  structure's rendering finite. An `any` (T33) is a reference and counts as one.

- a call's several results (D8c) — `(r0, r1, ...)`, each rendered by these rules. This is the one place the
  results are taken together rather than destructured.

Only a call that returns nothing has no rendering.

**E11b (joining text).** `+` with a `String` on either side joins text: `"n is " + $n + "!"`, `$a + ", " + $b`,
`name + ".olang"`. Each operand is text - a string literal, a `$` rendering (E11a), a `String` value, a slice of one,
a reference never null to one; a value of any other type is made text only through `$`, and `+` with one is a
compile-time error naming the rendering to write (`"n = " + n` asks for `$n`). An array of `Char` that is no `String`
(`Array<Char>`, text still being written, T13a) keeps its lane `+` (E39) beside another array; beside a `String` it is
a compile-time error naming `String(chars)` or a `StringBuilder`. `+` binds as it does on numbers (E5) and `$` tighter,
so `"a" + $x.Len() + "b"` renders `x.Len()`; as any binary expression, a join continues onto the next line after a line
ending in `+`, or anywhere inside parentheses (L18, L18a); a catch's `default` takes the whole join after it (R9a),
`catch default "none: " + $k`. `s += t` on a `String` place is `s = s + t`. A parenthesized piece written after a rendering with a
space between is still a call of what is rendered (E13b: `$alpha (" x")` is `$(alpha(" x"))`); where what is rendered
is no function the error says so at the `(` and names `$(...)` - or `+` - as the way to join it.

`+` on text is the prelude's `String.Plus` (E31: an operator is a method, M19d), so a generic's `a + b` (G18a), a
trait requiring `Plus` and the compile-time evaluator (K1) see it as any operator. A chain of them, however grouped -
`a + (b + c)` included - is **one join**: a join of literals alone is the literal it writes, constant data as text
written in the program is (T25d); any other join is a text **value** (T29c) and a temporary, exactly as `$` is (E11a).
Its operands are evaluated left to right, each to its value as any expression's is - a number, a `Bool`, a `Char`, a
struct, an enum or a function value as it is then, a value holding storage of its own (a `Vec`, a `Map`, a struct
holding text, QCE) as its own copy of what it is then, a reference as the instance it names, an array as the array it
names (T7b) - and only then are the pieces rendered, left to right, each once, and copied into one allocation of the
total made in the scope the result flows into, so the cost is linear in the result however many pieces there are, with
no text made in between. So a later operand changing what an earlier piece holds shows in that piece only through what
a reference or an array names: in `$g + $bump()`, a `bump` writing `g`'s elements shows in `g`'s piece if `g` is an
array, and does not if `g` is a struct or a `Vec` value. A `:=` declaration takes its type from a join or a `$`
rendering (D15), since both are text by construction.

**E11c (`Str`).** A type takes over its rendering by declaring the method `Str`, or `str` to keep it to its own module
(M6b): then `$` on it, or on a value rendering it as a part, is an error anywhere else. No parameters, result `String`,
no errors, and a receiver that is not `mut`. Any other method named `Str` or `str` taking no parameters is a
compile-time error; one taking parameters is an ordinary method (E31), and `$` renders the type's values as it would
with none declared. Otherwise `Str` is an ordinary method: it may write what it reaches, a global, through an `extern`.

`$` calls it **exactly once per rendering** of a value of its type, where the rendering reaches that value, in
**rendering order**: a join's pieces left to right, after every operand of the join is evaluated (E11b), a value's parts
depth first - fields in declaration order, an
array's elements in index order, an enum's payload fields, what a reference names - and a `List`'s elements, a
`Map`'s keys and values and a `StringBuilder`'s text as their own `Str` renders them, each once. What a rendering reads,
it reads where it reaches it, so a `Str` changing the value being rendered changes what is rendered after it and
nothing before - except that an array's length and storage are read where its rendering starts, and an enum is read
whole (its case and payload) before any of its payload is rendered, so a `Str` giving the array new storage, or putting
another case where the enum is, leaves the rest of that rendering on what was read. Text computed while compiling
(K2, S18c) calls it exactly as the running program would; and since an evaluation that would be observable if it were
skipped at run time is refused (K1 - a global written, a mutable global read, an `extern` called), a `Str` with such an
effect leaves its rendering to run time.

`$` does not know while compiling where a part it renders lives, so it passes a `Str` taking its receiver by reference
the scope that receiver is **found** in while the program runs (O29): `Str` may build there and store what it builds
into what the receiver reaches, as any function given that scope may. What the receiver's references reach beyond its
own storage is built through as any reference whose scope is not known here is (O12, O29). A `Str` taking its receiver
**by value** is passed the program's scope for where the receiver's references live: it may read and walk what they
reach, and build what it uses in its own blocks or its result's scope (one `$` opens for the call and closes once the
text is copied), but may build or store nothing there, and may require nothing of such a scope (an obligation, O10b,
naming one) - each a compile-time error at `Str`, the same through a function it passes a part to, a closure capturing
one (D16d), a task handed one (P2) or a function value adapting one (E31).
And since `$` renders read-only values too (an immutable global, a part of a read-only reference, T25c), a by-value
receiver of `Str` is one that takes a read-only copy: one whose body lends what it holds writably, or keeps it, is a
compile-time error.

### 5.3 Assignability ("fits")

**E12.** A value of type `S` **fits** a target of declared type `T` (used uniformly for a variable
declaration's initializer, D12; an assignment's right-hand side, §6.2; a function or constructor
call's argument, §5.4; and a `return`ed value, §6.5) exactly when one of:

- `S` and `T` are the same type (T27); if both are additionally reference-shaped (T24), an
  additional scope-compatibility rule applies — see
  §8;
- the value is a numeric literal expression (E4) and `T` is a numeric type it can implicitly adapt
  to (T6);
- `S` and `T` are the same type but for reference-shapedness at their **outermost** level (T25a) — a
  conversion in either direction, and a real operation rather than a retag: a value flowing into a
  reference-shaped target is **promoted** (allocated in the target's scope and pointed at, §8 O6), and a
  reference flowing into a value target is **copied out** (the aggregate is loaded), which is how a callee
  takes its own copy of a `Array<T>&` parameter (D9a). Both apply only at the outermost level; nested levels
  differing in reference-shapedness are simply different types, with no conversion between them. See E12c
  for the array case, which borrows rather than allocating.

A length is no part of an array's type (T12), so arrays of every length fit one another by the rules above - a value
copied into a value (into fixed storage laid out in place, or storage beside its length, T7d), a value borrowed by a
reference (E12c), a reference copied out into a value. One more condition applies where the target is **fixed field or
element storage** (T7d): the value's length must be known while compiling (T7c) and equal to the storage's - otherwise a
compile-time error naming both lengths, or, for a length known only at run time, saying to copy it through a slice of
that length (`s.m = v[0:16]`). The same holds for a by-value array parameter, whose argument's length must be known
(D9a). A local's storage takes whatever length it is given (T7d).

Any other pairing does not fit, and is a compile-time error.

**E12b.** An ordinary call copies an array only into a **by-value** parameter (D9a; where nothing could tell, D9h,
no copy is made): an array argument passed to a `&` parameter is either already reference-shaped, or an lvalue that is
borrowed, or a temporary with no storage to borrow.

**E12a.** In a **call argument** position, an *lvalue* argument crossing into a reference-shaped
(`&`-marked, T24) parameter is **borrowed** (E12c): the parameter names the very instance the caller
passed, no copy is made, and the borrow's lifetime is checked like any other. A freshly built temporary —
a literal, or a constructor call's own result — has no storage to borrow and is allocated in the
parameter's scope instead, exactly as at a variable declaration or a return.

Because the callee may therefore write through to what the caller named, D9's `mut` half is enforced here:
binding an **immutable** lvalue to a `mut` reference parameter is a compile-time error. Without that,
passing an immutable value on to a `mut &` parameter would launder its immutability away, letting the
callee write what the caller may not.

**E12c.** When the value flowing into a reference-shaped target is an *lvalue*, the reference **borrows**
that value's storage: it names the very instance the value is, and no copy is made. This holds for every
type — a struct and an array behave identically here, since `&` means "this instance" regardless of what is
behind it — and for an array it is also what keeps a copy proportional to the array's length from being
inferred from a marker rather than written down. The borrow is therefore a claim about lifetime, and the
claim is checked: the scope the borrowed storage belongs to must outlive the target's own scope (§8 O10),
which is derived as the declaring block's for a local, the function's own for a value parameter, as the enclosing reference's scope for a field or
element reached through one - where that reference is itself a field or an element with no scope of its own, the scope
of the container it is read through (O20: `g.arr[0]`, `arr` a bare reference field of a reference parameter `g`, lives
where `g`'s instance does) - and as unbounded for a global. Handing storage in this function's own scope to
a reference tagged to a longer-lived scope is a compile-time error — that, and not the absence of a copy, is
the defect in such a program. A value that is *not* an lvalue (a literal, a call's result) has no storage to
borrow and is allocated in the target's scope instead (§8 O6), which is construction rather than copying and
needs no check.

The three directions therefore read the same for every type: **value into value** copies (that is what a
value type means), **reference into value** copies out (D9a's way for a callee to take its own copy), and
**value into reference** borrows. A fourth, reference into reference, is neither — it links (S4f). A store `=` into a
reference place is none of these: it writes what the reference names, value into value (S4a).

### 5.4 Function calls

**E13.** A call's target is resolved as `alias-chain IDEN` (E2–E3,
§4.4 M8) against: a local variable or parameter of function type; a
module-level function; or a struct type's own constructor
(§9) — a bare type name (or
alias chain naming a type) in call position is a constructor call exactly when that type declares
one. When that type is generic (§12.3), it may carry a type argument list (G10a), or leave it to be inferred (G10c).
Where its result lives is the compiler's (E25).

**E13b.** A `call-on` after any postfix expression of function type calls the function value it gives:
`id(dbl)(3)`, `fs[i](x)`, `(pick(c))(x)`. The expression is evaluated first, then the arguments, and the call
is checked as a call through a variable of that type would be (E14, E12). A fallible one needs `try` as any
call does; a `try` written before the chain covers its last call only. A `(` beginning a new line begins a new
statement (L18), never a `call-on`. Calling a value not of function type is a compile-time error. `x.f(args)` where
`f` is a field of `x` is such a call too - the function value the field holds is called, as `(x.f)(args)` - since a
method may not share a field's name (M19), so the spelling has that one meaning.

**E13c.** A number written as a literal is a method call's receiver like any other value - a numeric literal (L10,
L12), in parentheses, or an expression built only from numeric literals (E4a): `2.0.Sqrt()`, `7.Hash()`,
`255.Format(16)`, `(1 + 2).Hash()`. A method call is no place a literal adapts to (T6), so the receiver has the
literal's own type (T6a) - `I64` for an integer, `F64` for a float, `U64` for a decimal integer above `I64`'s largest -
and the method is that type's; another type is written as a conversion (`F32(2).Sqrt()`, `U8(7).Hash()`). A minus
sign before such a call negates its result (`-2.0.Sqrt()` is `-(2.0.Sqrt())`: a unary operator applies to the postfix expression after it, E1); a negative receiver is written in
parentheses (`(-2.0).Abs()`).

**E13a.** `Array<T>(n)` and `Array<T>(n, v)` build an array (T8): `n`, of any integer type, is its length,
and every element is `T`'s zero value or `v`, which must fit `T`. It is a value with no storage of its own,
built in the scope of whatever it lands in (§8 E12c, D14), and is the only expression that sets aside
storage for an array of a length decided at run time. Where `n` can be evaluated while compiling the length is known
(T7c) - `Array<F32>(16)` - and storage the array is kept in is fixed (T7d). `Array` takes exactly one type argument;
nothing else may be called as `Array`.

**E14.** Argument count must be at least the number of the target's parameters that declare no default
(D8a) and at most its total parameter count; there are no variadic parameters. Arguments bind
positionally, in order, and each must fit (E12) the corresponding parameter's declared type. Any
parameter left without an argument takes its declared default, which is evaluated as the literal it is —
one value per call, with no evaluation order to observe. The same holds for a generic function or constructor: its
type arguments are inferred from the arguments written (G9), a `default` slot binding nothing, and each default then
fits the instantiation's parameter.

**E14a.** An argument may be the keyword `default`, which supplies that one parameter's declared default
in place of a written value, letting a call reach a later parameter without restating the values before
it: given `connect(host Array<U8>, port I32 = 80, timeout I32 = 30, retries I32 = 3)`, a call
`connect(h, default, default, 5)` sets only `retries`. As an argument, `default` is valid **only** as a direct argument of
a call (its other use, introducing a `try`'s fallback value, is §7 R9a), and only where the corresponding parameter declares a default (D8a); it is not an expression and
may not be assigned, nested, or used as a value anywhere.

**E14b (arguments by name).** A **defaulted** parameter (D8a) - a declaration's, or a function type's for a call
through a value of it (T21d) - may be given by name: `connect(h, retries = 5)`,
`connect(h, 81, retries = 5, timeout = 9)`.

```
arg ::= expr | "default" | IDEN "=" expr
```

Arguments by name follow every argument by position (one by position after one by name is a compile-time error), in
any order among themselves, each naming a parameter at most once; a parameter given by position is not named again,
and one with no default is never named - it is given by position, so that a call's required arguments always read
the same way. The parameters the arguments by name skip take their defaults, as `default` in their place would
(E14a), and `default` may still stand by position before the names. A name naming no parameter is a compile-time error
naming the nearest defaulted one. Every argument is **evaluated in the order written**: where names reorder them, each
but a literal is evaluated into a hidden local where it is written, and the call reads those, so moving an argument
by name moves when it runs. Functions, methods, constructors (C2), generic functions and constructors (their type
arguments inferred from the arguments written, G9), and a trait's methods called through an `any` (T31b) take
arguments by name, and so does a call through a function value, for the parameters its function type gives defaults
(T21d) - through a type giving none it does not - and a name anywhere else (a conversion, a case, a built-in) is a compile-time error. The names of a function's defaulted
parameters are therefore part of what it promises its callers: renaming one changes every call naming it; a required
parameter's name stays the declaration's own.

**E15.** A call to a function that can fail (§7 R1, R1a) must be covered by a `try` or a `!` (R8, E35) -
written before it, or before an expression or chain it is part of; a bare, unhandled call to a fallible function is a
compile-time error.

**E15a (checking an operation).** No operation is checked by the language at run time beyond what it states as
guaranteed (a slice's bounds, an array's length, an `as`; and in a checked build, an index, a division and a shift
the program writes, E16g): each behaves as its rule says - wrapping (E6c), IEEE's results, or undefined (E6a, E16,
E26a). A check is asked for by calling something that fails, covered by a `try` or a
`!` as any fallible call is:

| to check | write | fails with |
|---|---|---|
| an index | `try a.Get(i)`, `try a.Set(i, v)` (E16d) | `ArrayError.OutOfRange` (a `List`'s and a `Vec`'s `Get`: their own `OutOfRange`) |
| a slice | `try a.SliceOf(lo, hi)` (E16c) | `ArrayError.OutOfRange` |
| a narrowing conversion | `try x.Narrow<I32>()` (E26b) | `NumberError.Overflow`, `NumberError.Invalid` |
| arithmetic | `try arith.Add(a, b)`, `try arith.Checked(a) * b` (standard library `std/arith`) | `arith.Error.Overflow`, `DivideByZero`, `Invalid` |

`std/arith` gives each operation as a generic function over the number types (`Add`, `Sub`, `Mul`, `Div`, `Rem`, `Neg`,
`ShiftLeft`, `ShiftRight`) and a struct `Checked<T>` whose operators are those functions, failing where the true result
does not fit (`Overflow` - never `Rem`, whose result always fits: the least value's remainder by `-1` is `0`), on a zero divisor (`DivideByZero`) and on IEEE's invalid operation or a shift amount out
of range (`Invalid`). They are ordinary olang, so the compile-time evaluator computes them as the program does.

`std/arith` also gives `Saturating<T>`, an integer of any width (T4a) whose operators **clamp** instead of wrapping:
`arith.Saturating(a) + b` is the true sum where it fits, else `T.Max` above the range and `T.Min` below it - so is
`-` and `*` (each step clamped, the next going on from the clamped value), unary `-` (the least value's negation is
`T.Max`, an unsigned value's is `0`), `/` (the least value divided by `-1` is `T.Max`), `<<` (the true value `a *
2^n` clamped; an amount outside the width is undefined as E8a says) and `**`. The other operand is a plain `T`; `+`
and `*` commute (E31c). Nothing fails and nothing is checked beyond the operation itself, which is one of the
target's saturating instructions where it has them; an array of `Saturating<T>` takes lane operators (E39) as one
vector loop. The compile-time evaluator computes the same results.

### 5.5 Indexing and member access

**E16.** `base [ index ]` requires `base` to be an array type and `index` to be an integer type - any one: a literal
index is an `I64`, a conditional or a `match` of `U64`s a `U64`; its result type is `base`'s element type. **The index is not checked at run time** in a release build (a checked
build stops on one out of range, E16g). An `index` outside
`[0, base.Len())` (E23) reads or writes storage the array does not own, which is **undefined behaviour** —
the same reading C gives it, and one of exactly two places in this language where a program can reach
storage it does not own (the other is `extern fn`, §11 X1a).

Where the index and the length are **both known at compile time** — a constant index into an array whose length is
known (T7c), or a range's variable every turn reaches (E16h) — an out-of-range index is a **compile-time error**. That check costs nothing at run time and is not
affected by the above. `base.Get(index)` (E16d) is the checked form, whose failure is defined: it compiles, and fails
with `OutOfRange` where it runs - in a function over a by-value array (`fn third(a Array<I32>) I32 { return try
a.Get(2) catch default -1 }`) one instance (G29) may have the element and another not.

**E16d.** `base.Get(index)`, a method the compiler supplies on every array (as it supplies `Len`, E23), **checks the
index**: against `[0, base.Len())`, an out-of-range one failing with `ArrayError.OutOfRange` (the prelude's) rather
than reading storage the array does not own - covered by `try` or `!` as any fallible call is, so `try a.Get(i) catch
default 0` is a checked index with a fallback and `a.Get(i)!` one that ends the program. The index is of any integer
type, as `base[index]`'s is; the result is the element, as `base[index]` gives it. `base.Set(index, v)`, supplied
beside it, **stores** `v` there with the index checked the same way - the index first, then `v` (S4's order), nothing
stored where the index is out of range: `try a.Set(i, v)` is `a[i] = v` checked, `base` a place written as `a[i] = v`'s
is (S6). This is the mirror of E16c, which makes a *slice* fail instead of aborting. An index written `base[index]` is
unchecked and costs nothing. A declared array type has `Get` and `Set` as it has `Len`, and may not declare a method of
those names (T29e).

**E16e (memory safety).** An out-of-range index written `base[index]` is, with `extern fn` (§11 X1a) and
a data race (§6.8 P8b), one of the places where memory safety rests on something the compiler does not
check (a null dereference is not: it traps, T2b). This is deliberate: the check E16 used to make cost about 50% on indexing whose bounds the optimizer
cannot establish, and nothing at all where it can. Every other guarantee in this specification — §8's scope
containment above all — is stated as holding for programs that do not index out of range. What remains
checked costs nothing or is asked for: a constant index is a compile-time error (E16), a slice is always
checked (E16b), and `a.Get(i)` (E16d) checks where the program asks it to.

**E16g (checked builds).** A **checked build** - `test` (B3a), a `-debug` build (B2c), the evaluator (B3e), and any build or run given `-checked` (`build` B3, `run` B3e, scripting mode B3g, the prompt B22, the notebook kernel
B23, B24) - stops where these operations the program wrote are undefined, as a failed
`assert` stops it (S18a: a test fails, any other run aborts), printing `FILE:LINE:COLUMN: ` (where the operation's
expression starts) and what failed:

| the operation | where it stops | prints |
|---|---|---|
| an index `base[index]` of an array, a slice's base or text (E16), read or written | `index` outside `[0, base.Len())` | `index out of range` |
| an integer `/`, `%`, `/=` or `%=` (E6a) | a zero divisor | `division by zero` |
| the same, of a signed type | the least value divided by `-1` | `division overflows: the least value by -1` |
| `<<`, `>>`, `<<=` or `>>=` (E8a) | an amount outside `[0, w)`, `w` the shifted operand's width | `shift amount outside the width` |

Only an operation the program writes is checked: an index the language makes - a `for ... in` walk (S9), a
comprehension (E27), a lane operation (E39), an array pattern (S13h), a type's `At` (E31) - and a lane operation's `/`,
`%` and shifts are never checked, in any build. A **release build** - `build`, `run`, scripting mode (B3g), the prompt and the kernel without `-checked`, `-quick`,
`-library`, `compile` without `-debug` - checks none of them and costs nothing for them: the operations are undefined
there, as E6a, E8a and E16 say. `-checked` beside `-debug`, or given to `test`, is allowed and says nothing more (those builds are checked already). A checked build changes no program's meaning: what it stops is undefined in a release
build. The compile-time evaluator (K1) refuses the same operations as undefined.

**E16h (proven undefined while compiling).** Where the compiler proves from values known while compiling that an
operation the program writes is undefined (E6a, E8a, E16), it is a **compile-time error** where it is written - the
literal cases of E6a, E8a and E16 widened to the integers known while compiling as T7c's lengths are: a literal-only
expression (E4a), an immutable global whose value folds (K2; a build constant as the build gives it, B10c), a `comptime
for` copy's variable (K3a), and arithmetic on these - the same in every instance of the body it is written in, so not
a by-value array's length (G29), which an instance of one length is often guarded against by what the others need.
For an index, a divisor and a shift amount (not a range's bounds) a **fixed** local (S8c) of an integer type whose
initializer is itself known so - through other fixed locals included - is known too, its value its initializer's
(`n := I64(0)` then `a[n + 4]`, `7 / n`): a local written anywhere in its function - in a loop, on one branch, after
the read - is not, and a parameter never is. It
is an error where

- **an index** `base[index]` into an array whose length is known (T7c) is known, and outside `[0, base.Len())`
  (`acc[Size]` with `acc := Array<F32>(Size)`);
- **an index by a range's variable** is outside it on some turn: `index` is the variable of a `for x in range ...`
  whose bounds are all known, plus or minus a value known (`i`, `i + 1`, `k - i` is not one), the array's length is
  known, and some value the variable takes puts it outside - where every turn of the loop reaches the index: it is
  written at the top level of the loop's body or of a block in it (never under an `if`, in a conditional's branch, an
  arm, a clause, a nested loop or a lambda), and the body cuts no turn short (no `break`, `continue`, `return`,
  `error`, `yield`, a `try` passing an error on, or an ending: an `assert`, `unreachable`, `!`, a `noreturn` call) and
  never assigns the variable (`for i in range 9: s += acc[i]` with 8 elements);
- **a divisor** of an integer `/`, `%`, `/=` or `%=` is known to be zero;
- **a shift amount** of `<<`, `>>`, `<<=` or `>>=` on an integer is known to be outside `[0, w)`, `w` the shifted
  operand's width.

Only what is proven counts: an operand or a bound not known while compiling, an index under a condition or in a loop
that may stop early, is left as written - unchecked in a release build, stopped in a checked one (E16g) - and no
run-time check is added for it. An index of a type's `At` (E31) and a lane operation (E39) are no operation this rule
judges. A literal-only operand stays E6a's, E8a's and E16's error.

**E16a.** `base "[" [ lo ] ":" [ hi ] "]"` is a **slice**. `base` must be an array, value or reference, of any
length; `lo` and `hi` must be integer types, and either may be omitted, defaulting to `0` and
`base.Len()` (E23) respectively. The result is a **borrow** of `base`'s own storage with the pointer and
length adjusted — never a copy and never an allocation — so its type is a runtime-length reference
`Array<T>&` whose element type is `base`'s (keeping `base`'s declared type, T29a: a slice of a `String` is a
`String&`, with every method a `String` has - those it inherits by `extends` included, T29f), tagged (§8) to the
scope `base`'s storage belongs to: slicing a
local yields a reference in that local's block, slicing an array reference yields one in its referent's scope. The result has
length `hi - lo` - known while compiling where T7c says (constant bounds, or `lo` and `lo + k`), which is how a
length known only at run time is made a known one, its bounds checked once (E16b) - and writing through it writes
`base`. So it carries `base`'s permission (T25b): a slice of an array reference is writable where the reference is,
and a slice of an array held by value is writable where a store into that place is allowed (S6) - a slice of an
immutable global's array (`G[0:2]`, `G.a[:]`), or of an array reached through a read-only reference, is read-only, and
lending it writably or storing through it is an error (T25c, T25b). Slicing a local borrows its storage as a reference
to it does (E12c): a constructor's field kept a slice of is stored where the instance lands (C2d).

Slicing a value with no storage of its own - an inline array of a call's result held by value (`mk(n).a[0:2]`), of a
constructor's instance, a literal, a new array (`Array<T>(n)[0:2]`), a payload read with `as` from an enum held by value
(a copy, E32), the value a `try ... catch` gives (the element or what a clause gives, a copy either way, R9a:
`(try a[0] catch default Array<I64>(2))[0:2]`) - borrows the **temporary** that value is made as,
which is made in the block the slice is written in: the slice lives in that block, and goes nowhere that outlives it
(at a constructor's top level, in the constructor's own frame, which its instance outlives). Two values are not
temporaries made there: a call's run-time-length array result, whose storage the call builds in its result scope, which
lands where the slice is put (O18a) - `h.r = mk(n)[0:2]`, `mk` giving an `Array<I64>` - and text written in the program,
which is constant data as long-lived as the program (T25d) and read-only.

A slice is not an lvalue and may not be assigned to. It does carry `base`'s **mutability**: a slice of an
immutable array is itself immutable, and so cannot bind to a `mut` reference parameter (E12a) — without
that, slicing would launder immutability away.

**E16b.** A slice's bounds **are** checked at run time: `0 <= lo <= hi <= base.Len()` must hold, and a
violation aborts the program (the behaviour of a failed `assert`, §6.7 — it never returns, so no
execution continues with an out-of-range slice). **Indexing is not** (E16), and the asymmetry is the whole
point: a bad index is a single wrong access at the point it is written, while a bad slice produces a
*value* that remains wrong for as long as it lives — it can be returned, stored in a field, passed on, and
read any number of times — so the failure surfaces arbitrarily far from the mistake. The check is also
cheap exactly where a per-index check is not, since a slice is taken once and read many times: its cost is
paid per slice expression, never per element access.

**E16c.** `base.SliceOf(lo, hi)`, a method the compiler supplies on every array (beside `Get`, E16d), is the slice
`base[lo:hi]` made **fallible** instead: an out-of-range bound fails with `ArrayError.OutOfRange` rather than
aborting, covered by `try` or `!` as any fallible call is. It is the slice in every other respect - a borrow of
`base`'s storage, its type, scope and permission `base[lo:hi]`'s (E16a) - and both bounds are written.

**E16f (subscripts by axes).** A subscript whose items include a **range** `lo:hi` (either end may be left off; a bare
`:` is the whole axis) or a bare `...` (the axes not written, at most once), among several items or as its one `...`,
calls the base's type's `Slice` with **one value of the prelude's enum `Axis` per item**, in order: an index `i` is
`Axis.Index(i)`, a range `Axis.Range(lo, hi)` - an end left off `0` for `lo`, `I64.Max` for `hi` ("to the axis's end")
- and `...` is `Axis.Rest`. Each index and bound is an integer that widens to an `I64` (T6b). `m[0:2, :]` is
`m.Slice(Axis.Range(0, 2), Axis.Range(0, I64.Max))`, `m[..., 1]` is `m.Slice(Axis.Rest, Axis.Index(1))`. What each
item means - whether an index drops its axis, how many axes `Rest` covers, whether the result is a view or a copy - is
the type's: the language gives the items and nothing else. `a.Bounds(n)`, supplied on `Axis`, gives the bounds an item
takes on an axis of `n` elements (`i, i + 1`; `lo, hi` with an end left off at `n`; `0, n`), checking nothing.

The `Slice` taking them is a method whose parameters besides the receiver are **all `Axis`**, one per axis, or **one
variadic `...Axis`** (D8g) taking any number; such a type slices by axes everywhere, so its one-range `x[lo:hi]` is
`x.Slice(Axis.Range(lo, hi))` too. The written items must be as many as a fixed list of `Axis` parameters, else a
compile-time error naming both counts; a type with no such `Slice` is an error naming the forms it may declare. A plain
`x[i, j]` with no range and no `...` is `At` as before (E31). An **array has one axis**: a subscript by axes of an array
is a compile-time error naming `a[lo:hi]`. What `Slice` gives is a value with no place of its own (E16a): it is read,
indexed, called on and passed on, never assigned or stored into - `m[0:2, :] = v` is an error naming `SetSlice`, unless the
type declares one, which a store into a slice calls (E31e). It composes as any call
does: under `try` where `Slice` can fail (E31), through a type variable as a need (G18a), and in the compile-time
evaluator (K1).

The two forms divide the two cases cleanly. Bounds that come from the program itself (`a[:]`, `a[0:a.Len()]`,
a loop index already checked) cannot fail, cost nothing, and force no error onto the signature. Bounds that
come from somewhere that can legitimately be wrong — a parsed length, a protocol field — are written with
`SliceOf`, and the caller handles them. Making *every* slice fallible was rejected for that reason: it would
put `try` on slices that provably cannot fail and make "this function can fail" depend on whether it
slices, cascading through every caller.

**E17.** `base . IDEN` requires `base` to be a struct type with a field named `IDEN`; its result
type is that field's declared type.

### 5.6 Literals of collections

**E19.** `array-literal ::= [ made-type ] "[" [ list(arr-item) | list(entry) | ":" ] "]"` (L18a), where
`made-type ::= alias-chain IDEN [ type-args ]` (§4.4 M8) is **the type of the value the literal makes**, stated at most
once regardless of nesting depth (E21), or left off where the type is expected (below) - `Array<I64>[1, 2]`, `Vec<String&>["a", "b"]`, `set.Set<I64>[1, 2]`,
`Map<String&, I64>["a": 1]`, a type variable of the generic the literal is written in included (`C[a, b]`, §12 G8b) -
and `entry ::= expr ":" expr`. It is never a reference or an `any` (T24, T32): those are elements' types, written inside
the made type's arguments - `Array<Handle&>[a, b, c]` builds three instances, each with its own allocation and its own
scope tag, and `Array<any Shape&>[c, s]` makes an array of run-time trait values, each item made an `any` as T32a says -
the form `$` renders such an array in (E11a). A primitive type in front makes nothing: `I64[1, 2]` is a compile-time
error naming `Array<I64>[1, 2]`. What the literal is depends on the made type:

- **`Array<T>`** (T7): an array of `T`, its items laid out in order, built where it lands. An element type may itself be
  an **array**: an `Array<T>` as a reference (T7a) - `Array<Array<I32>&>[r0, r1]` has two elements, references to the
  arrays `r0` and `r1`, each with its own length - and an `Array<T>` as a value: items of one known length are laid out
  in place (T7d), `Array<Array<F32>>[Array<F32>[1, 2], Array<F32>[3, 4]]` two rows of two; items of different lengths
  are each the array's own copy (T7a), `Array<String>["a", "bc"]`.
- **`Vec<T>`** (M19d) and **any other type `C`** declaring a builder `FromIter` (D19, below): `C.FromIter(it)`, `it` a
  walk of the items - `Array<E>[items].Iter()`, an `ArrayIter<E>` over an array made where the call is (`IterMut()`, an
  `ArrayIterMut<E>`, where `E` holds a writable reference: the array is the literal's own, T25c), so the builder
  may read their count before the first (`it.Rest().Len()`; a `Vec` reserves it, its buffer made once) - where `E` is
  the element type its `FromIter` takes: the element its parameter's type is an `Iterator` of (a type variable
  constrained by `Iterator<E ? Err>`, or an iterator type whose `Next` gives `E`). `Vec<I64>[1, 2, 3]`, `Vec<I64>[]`.
  Each item is checked against `E` as an array literal's is, a literal adapting to it. What `FromIter` can fail with is
  what the literal can: `try lib.Strict<I64>[1, 2]`. A type with no `FromIter` - a struct, a primitive, a declared array
  type - is a compile-time error naming the builder.

The **keyed form** `C[k: v, ...]` is for a made type whose `FromIter` takes `MapEntry<K, V>` elements (a `Map`'s):
each entry is `MapEntry<K, V>(k, v)`, the key checked against `K` and the value against `V` -
`Map<String&, I64>["a": 1, "b": 2]`. Every item of a literal is an entry or none is; entries in the literal of a type
whose elements are no `MapEntry` are a compile-time error, and so are plain items where they are. `C[]` is empty in
either form. An entry's `:` is no slice's (E16): a slice has its base before the `[`.

**Written or expected.** With no made type before its `[`, a literal makes the **type expected where it stands**, as a
numeric literal adapts to it (T6): a typed declaration's or an assignment's target, an argument's parameter, a
`return`'s result, a constructor's argument or a field's declared type, an element or a value of an enclosing literal
(E21), a `case` subject's (S13h) - exactly as that type written in front would make it: `v Vec<I64> = [1, 2]` is
`v Vec<I64> = Vec<I64>[1, 2]`. Where a reference is expected the literal makes its referent, lent as that literal with
its type in front is there (E12): `total([1, 2])`, its parameter an `Array<I64>&`. An expected type no literal makes -
a number, `Bool`, a function type, an `any` - expects nothing of it. With nothing expected - `xs := [1, 2]`, an operand,
a receiver, a `for`'s source - the literal takes its own type (E20). `[]` and, for the keyed form, `[:]` are the empty
literals; a type whose elements are no `MapEntry` expected of `[:]` is the entries' error above. The type in front
stays allowed everywhere; it is what is written where nothing is expected and the own type is not the one meant.

The literal is the one way to write a collection's values in place; `C.FromIter(it)` is an ordinary call (D19), so
any walk becomes any collection: `set.Set<I64>.FromIter(words.Iter().Map(len).Iter())`. The prelude's `Array<T>`
declares `FromIter` too - a walk of unknown length gathered as a `Vec` gathers - though its literals and comprehensions
are laid out directly; a `Vec<T>`'s are its `FromIter`'s call, as above.

A literal made through `FromIter` hands it a walk of references to its items (S9a), so a made type whose elements are
unique (T13b) - `Vec<File>[...]`, `Map<I64, File>[1: f]` - has no literal: a compile-time error naming the calls that
add each value (`v.Push(File(3))`, `m.Put(1, File(5))`), each value then handed on fresh. An `Array<File>[...]` is laid
out and has one.

`arr-item ::= expr | "[" [ list(arr-item) ] "]"` - a plain expression, or a nested bracketed group with no restated
type, a **nested literal** (E21).

**E20.** A literal's length is the number of items written - zero items, zero - and is known while compiling,
whatever the literal is checked against (T7c). An `Array<T>` literal's type is an `Array<T>` (T7) everywhere - a `:=`
(D15), a bare type variable (G9), a parameter (an instance of its length, G29) - and storage it is kept in may be fixed
with its length (T7d). Any other literal's type is its made type.

**A literal's own type.** A literal with no type before it and nothing expected of it (E19) makes its **own type**, as
a numeric literal takes its own (T6a): `[a, b]` an `Array<T>`, and `[k: v]` a `Map<K, V>` (M19d), each entry its
`MapEntry(k, v)`. `T` - and `K` of the keys, `V` of the values - is the type of the first item that is no literal or
literal-only expression (E4a), the others fitting it as an argument fits its parameter (T6, T6b); where every item is a
literal, their own type where all share one, or the widest where all are numbers (T6: `I64` < `U64` < `F64`) -
`[1, 2.5]` is an `Array<F64>`; a number literal beside a `Char`, text or `Bool` literal, or any mix with no common own type, is
an error naming the type to write in front (`[3, 'h']`: write `Array<Char>[3, 'h']`, where the number adapts, T6) - written text being a `String` (T29c), each of its own length (T7a): `["a", "bc"]` is an
`Array<String>`. A nested literal takes its own type too: `[[1, 2], [3, 4]]` is two rows of two laid out in place
(T7d), rows of different lengths each their own copy. `[]`, `[:]` and a literal of nothing but `null` have none: each
is a compile-time error naming the type to write in front (`Array<I64>[]`).

**E20a (literals in generic calls).** A literal with no type before it given to a generic function (G9) binds as a
numeric literal does (G9a): after the other arguments - it makes its parameter's type where they bound that type whole
(`pick(U8(1), [2, 3])`, `fn pick<T>(fallback T, xs Array<T>&) T`, makes an `Array<U8>`), and otherwise takes its own
type (E20), which then binds the parameter's variables (`first([3, 4])` binds `T` to `I64`). A parameter whose type is
a collection other than an array, left open by the other arguments (`Vec<T>`), is bound by nothing the own type gives:
the type is written in front, or given explicitly (`count<I64>([1, 2])`).

**E21 (nested literals).** An item of a literal written as a bracket group, `[a, b]`, is a literal with no type before
it (E19) where the **element the outer literal takes** is expected: the element of an `Array<T>`, or the element a made type's
`FromIter` walks. `Array<Array<F32>>[[1, 2], [3, 4]]` is `Array<Array<F32>>[Array<F32>[1, 2], Array<F32>[3, 4]]`;
`Vec<Vec<I64>>[[1], [2, 3]]` builds each row through `Vec<I64>.FromIter`; a type whose `FromIter` walks rows -
`fn Matrix.FromIter<I Iterator<Array<F64> ? E> ? E>(it mut I&) Matrix ? E` - is written `Matrix[[1, 2], [3, 4]]`, each
row an `Array<F64>` handed to it as one element. Rows nest to any depth, each level by its own element type, and the
lengths of rows are what their items make them (an `Array<T>` element held by value is its own copy, T7a; rows made
for a `FromIter` are each the element type itself, never laid out at a shared length). An element that is a reference is
made as its referent and lent (E19): `Array<Array<I32>&>[[1, 2], [3]]` holds references to two arrays made where the
literal lands; one no literal makes - a primitive, a struct with no `FromIter` - is E19's error for that type. There is still no multi-dimensional array (T7a): a nested literal of arrays
is an array of arrays.

### 5.7 Enum values

**E22.** `enum-value ::= alias-chain IDEN "." IDEN [ "(" [ arg { "," arg } [ "," ] ] ")" ]` (§4.4 M8), where the
argument list is present exactly when the named case carries a payload (T17a), and the identifier before the final
`"."` names an enum type — in this module, or in one reached through the alias chain (M12) — and the final
`IDEN` is one of that type's declared cases (T17). Its type is the named enum type. Across a module
boundary both the type and the case must be public (M6, M6a).

### 5.8 An array's length

**E23.** `arr.Len()` — every array type, declared ones like `String` included, has a method `Len()` giving
its length as an `I64`. It is supplied by the compiler rather than declared, since the length lives in the
array's representation; in every other respect it is a method (§4.4 M19). It is every array type's own, with or
without `extends` (T29f), and a declared array type may not declare a `Len` of its own. An `I64` converts to a narrower
integer type only by an explicit conversion (`I32(a.Len())`, T6).

### 5.9 `try` as an expression

**E24.** `try-expr ::= "try" expr { catch-clause }`: a `try` covers the **whole expression after it** - up to that
expression's end, or the first `catch` - and that expression holds something that can fail as written (R8). Every
fallible call and operator in it is covered, arguments and every link of a chain included: `try a.Get(i) + b.Get(j)`
covers both calls, and `x := 2 * try f() + 1` multiplies by what `try f() + 1` gives. Inside a list the expression ends at the list's
`,` (`g(try f(x), y)`), as any item does. After the clauses the expression around the `try` goes on, a `default`
taking the whole expression after it in turn (R9a): `try f() catch default 0 + 1` gives `1` on an error. To add to
what the `try` gives, or to cover less, the `try` is
what is parenthesized: `(try f() catch default 0) + 1`, `2 * (try f()) + 1`. Parentheses directly around the whole expression a `try` covers - `try (a
+ b)` - group nothing, and are a compile-time error saying to leave them out. Usable anywhere a value of its success
type is expected; its full semantics (error propagation, signature requirements, and catch clauses in value position)
are specified in §7.

### 5.10 Where a call's result lives

**E25.** A call names no scope: there is no scope argument, and nothing between a call's target and its `(` says where
its result is built. A call's result is built where it is put (§8 O18a) - the place a declaration, an assignment, a
store, an argument, a `return` gives it - or, where nothing puts it anywhere, where its callee's obligations need it to
be (O18c); a result its callee hands back from what it was given lives where that does (O13). Which, the compiler
infers (O28). `f&x(a)` is no form of the language: it reads as `f & x(a)`, the binary `&` (E5).

### 5.11 Explicit numeric conversion

**E26.** `TypeName(x)`, where `TypeName` is one of the numeric primitive types (T4/T5) and `x` is a single expression of any numeric type, converts
`x`'s *value* to `TypeName` and produces a value of that type - the explicit counterpart to T6's
literal adaptation and T6b's widening, covering everything they do not: a value moving toward the narrower end
of its family or across families, a literal whose written value the target type cannot represent, and any
float-to-integer conversion at all (`F64` → `F32`,
`I64` → `I32`/`U8`, a float type → an integer type). Converting a value to its own type is accepted, producing that same value
unchanged. Exactly one argument is required; anything else (zero, two or more, or a non-numeric
argument) is a compile-time error. `TypeName` in this position is never shadowable by another
declaration of the same name - a primitive type name is never otherwise a valid
call target, so this introduces no ambiguity with an ordinary function or constructor call.
An integer converted to a float type is **rounded once**, from its exact value, to the nearest value of that type
(ties to even) - an infinity where it is beyond the type's range - never through a wider float first, which would
round twice; an integer literal adapting to a float type (T6) is rounded the same way.
Unlike an ordinary function, `TypeName(x)` is never fallible and needs no `try`/`catch` - a numeric
conversion cannot itself produce an error (`try x.Narrow<T>()`, E26b, is the form that can). A value the evaluator
computes that does not fit (E26c) - `U8(300)`, `I32(G)` with `G` an immutable global beyond `I32` - is a compile-time error; one computed at run
time that does not is unchecked, an integer narrowing wrapping (T6), the same well-defined, unchecked behavior this
language accepts at every other point a value can silently lose information, such as E16's own unchecked array
indexing.

**E26a.** A **float-to-integer** conversion of a value the target cannot represent — outside its range,
NaN, or an infinity — is **undefined behaviour**. Nothing is checked at run time.

Note that this differs from an integer narrowing conversion, which **wraps** and is defined (T6). A
float-to-integer conversion out of range has no defined result at all: not a wrap, not a saturation,
nothing. In practice x86 yields the target's most negative value and sets a masked floating-point flag,
but that is the hardware's behaviour rather than the language's.

**E26b (`Narrow`).** `x.Narrow<T>()`, a method of every number in the prelude (`fn (x S) Narrow<S Number, T Number>()
T ? NumberError`), is the conversion `T(x)` **checked**: it fails with `NumberError.Overflow` where `x`'s value does
not fit `T` - an integer out of `T`'s range (a sign change between types of one width included), a finite float whose
value truncated toward zero is out of an integer type's range, a finite value made infinite by a narrower float type -
and with `NumberError.Invalid` for a NaN or an infinity made an integer; otherwise it gives `T(x)`. It is ordinary
olang (written over `T(x)` and E36's limits), so the compile-time evaluator computes it as the program does.

**E26c (conversions decided while compiling).** A conversion to a number type `T(x)` (E26) whose argument the evaluator
computes - a constant, an immutable global, a call of such - and whose value does not fit `T` is a compile-time error at
the conversion naming `x.Narrow<T>()`; elsewhere it is unchecked, wrapping or undefined as E26 and E26a say. `try
x.Narrow<T>()` (E26b) checks it at run time.

### 5.12 Comprehensions

**E27.** `comprehension ::= [ made-type ] "[" ( expr | entry ) "for" IDEN [ "," IDEN ] "in" ( binary | range ) [ "if" binary ] "]"`
is a new value of the made type (E19) - written, or with none written the type expected where it stands, else its own
(E19, E20: an `Array<T>` of its element's own type, or for an entry `k: v` a `Map<K, V>` of the key's and the value's,
the first element deciding them; a fixed array where the source's count is known and there is no `if`, T7c) - holding the first `expr` once for each value `for ... in` (S9a/S9b) would walk,
in order — only those for which the condition after `if` is `true`, when there is one. It is a literal (E19) whose one
item is followed by the `for` clause; every element must fit the made type's element type as a literal's items must,
an entry `k: v` making its `MapEntry(k, v)` where the made type's `FromIter` takes them (E19's keyed form):
`Map<String, I64>[w: w.Len() for w in words]`, or `[i: i * i for i in range 4]`, a `Map<I64, I64>` of its own.
It is no list: a line break before its `for`, or anywhere in its clause, separates nothing (L18a). The names are bound
for each value exactly as in a `for ... in` loop (copied out of an array, an index counting from 0 for the two-name
form) and are visible in the element expression and the condition only. What may follow `in` is what a `for ... in`
takes: an array, a range, an iterator or an iterable.

Made into an **`Array<T>`**, its type is `Array<T>`, a value - of known length (T7c) with no `if` and a source whose
length is known while compiling. Like `Array<T>(n)` (T7) it is a temporary, built in the scope of whatever it lands in.
The element expression and the condition are evaluated once per value, the condition first, in the order the values
are walked.

Its storage is allocated before the first element where the source's length is known before the loop - an array's
length or a range's count, at most - and otherwise grows: room for 100 elements, then double whenever full. Storage
is never cleared: each element is written once, as it is computed, and nothing reads an element not yet written. With
no `if` and a known length, the storage allocated is the array itself, exactly its length. A comprehension that keeps
nothing is an empty array - whose storage, as every empty array's, nothing can tell apart from another's: there is
nothing in it to read or write, and arrays compare by what they hold (E10).

Made into a **`Vec<T>`**, it is built as the array would be and handed to `Vec`'s `FromIter` as an array literal's items
are (E19), its count reserved once. Made into **any other type** declaring `FromIter` (E19), it is
`C.FromIter(walk)`, the walk a generator (D18) of the elements - each element computed when the builder asks for the
next, the condition first, no array made: `set.Set<I64>[x % 7 for x in xs]`. A comprehension made so may not fail by
calls of its own (a walk handing errors to a builder is written as a generator function and its `FromIter` called). A
`FromIter` taking a concrete iterator type rather than any iterator (`fn Bag.FromIter(it mut ArrayIter<I64>&)`) is handed
the array the elements make, as a literal's items are. A comprehension of unique elements made into anything but an
array is E19's error, as its literal is.

An element type that is or holds a reference (T24) is not admitted: a comprehension's elements are values.

`Array<I32>[x * 2 for x in a if x > 3]`, `Array<I64>[I64(i) * I64(i) for i in range n]`, `Array<U8>[c - 32 for c in t]`,
`Vec<I64>[x * x for x in a]`.

The source after `in` and the condition after `if` are each a `binary`, not an `expr`: an `if` there belongs to the
comprehension, so a conditional (E28) in either position is written in parentheses. The element may be one freely:
`Array<I32>[x if x > 0 else 0 for x in a]`.

### 5.13 Conditional expressions

**E28.** `binary "if" binary "else" expr` is a conditional: the condition after `if` (a `Bool`) is evaluated first,
then exactly one of the two values - the first when it is `true`, the one after `else` otherwise - and that is the
expression's value. It binds looser than every binary operator and groups to the right: `a if c else b if d else e`
is `a if c else (b if d else e)`. An `if` with no `else` after its condition does not begin one.

The two values have one type: the same type, or one of them a literal (numeric, `null`, or text written in place -
E11a/E11b) that fits the other's type and adapts to it as a literal does (T6, T29c) - a conditional or match of
numeric literals counting as one (E4a), so `(1.0 if x > 0.0 else 0.0) if c else f` with `f` an `F32` is an `F32`;
two numeric literals take the wider of their types, two texts written in place are two `String`s, and two array literals of one element type are
two arrays of it, whatever their lengths (T7: the length is no part of the type). A reference and a **new value** of its
referent type (a temporary, E12c: a call's value, a constructor call, an enum case, an array built here - not existing
storage) meet at the reference type, the new value built where the conditional lands (E12c, §8 O18a):
`n if c else Node(1)`. Nothing else is converted. Wherever the conditional lands, each value must fit there on its
own, under every rule a value landing there meets (E12, §8). It is text written in place (T29c) when both values are.
`:=` declares its type (D15). A conditional of values is a value - a copy of the one it chooses - so given for a
writable reference parameter or receiver while any value it can give is a place (a variable, a field or an element
reached through no reference, `x[i]` or a field of it, E31b), `bump(l[0] if k > 0 else l[1])`, it is a compile-time
error: the call would write the copy and the place would never see it. A field or an inline element of such a
conditional is the same, and so is a `match` giving values (S12b). Make the call on the place itself (`if k > 0 {
bump(l[0]) } else { bump(l[1]) }`), or hold the values by reference. A conditional of references lives where the values it can give share a scope (§8 O25a) -
`null` fits any, and a new value is built there (text written in place being constant data or a copy made there) - so
`x := p.one() if c else p.two()` lives where both do and `x := p.leaf() if b else null` where `p.leaf()` does. One
none of whose values is existing storage - new values and constants (text written in place, `null`) - is a temporary
like any of them: passed as an argument its new value is built where the parameter's scope variable is bound (§8 O18a,
O18b) - for a constructor, where the instance lands (C2d) - so `E($t, mk(t) if at >= 0 else "")` returned holds text
that lives with the instance. Values
that already live in different scopes share none: where such a conditional lives is **not known here** (§8 O12) - it is
no temporary, so nothing is built for it and it is shown to outlive nothing. Declared - with `:=` or a bare `&` - it is
held where it is declared, as a reference's block is (every value it can give is visible there, so outlives it), and read
there, never built into or stored through. Stored into a field or an element, each value that already lives somewhere
is judged as though it were stored alone, so `b.last = x if c else "z"` is refused when `x` does not live as long as
`b`'s referent, and accepted when every value does; anywhere else a known scope is needed - an argument determining a
scope variable (O25e), an array literal's element (O25c), a global (O1b), a local's exact scope (O25) - it is refused.
A `match` giving values (S12b) is held the same way.

### 5.14 Membership

**E29.** `x in c` and `x not in c` (one operator spelled with two words, at the ordering comparisons' precedence)
ask whether `x` is in the collection `c`. When `x` has the collection's own type (references aside - or is text
written in place and `c` is text), it is `c.Contains(x)`: whether `x` occurs in `c` as a contiguous run, a
substring for text. Otherwise it is `c.Has(x)`, whether `x` is one of its elements (a key, for a `Map`). The method
must exist and give a `Bool`. `not in` is `not (x in c)`. `x` is evaluated before `c`. `Has` and `Contains` may
declare errors - a question whose answer can fail, like a set kept elsewhere - and are then reached under `try`, which
covers them as it covers an operator (R8): `if try x in c catch default false { }`.

The prelude gives every array `Has` and `Contains`, both comparing elements with `==` (E10) - so by `Eq` where the
element type declares it, and text is found by what it says; `List` and `Map` have `Has`.

Where a `for` declares its names (`for x in c`, a comprehension's `for x in c`, S9a), `in` belongs to the loop and
never means membership: since the names are new (D3/D3a), `for x in c` with `x` already declared is a compile-time
error, not a loop while `x` is in `c`. That loop is written `for { if x not in c { break } ... }`.

### 5.15 Comparison chains

**E30.** A run of the ordering comparisons `<`, `<=`, `>`, `>=` with no parentheses between them, `a op1 b op2 c
...`, is a chain: `a op1 b and b op2 c and ...`, each operand evaluated once, left to right, and evaluation stopping at
the first comparison that is `false`. So `0 <= i < n` asks whether `i` is in range. A literal (a literal-only
expression, E4a) has no evaluation to share, so in each comparison it takes part in it adapts to that comparison's other
operand as in one comparison (T6, E6d) - exactly as the chain written out with `and` does: in `f < 0.1 < g`, `f` an `F32`
and `g` an `F64`, the first `0.1` is an `F32` and the second an `F64`; `a < 5 < b`, `a` an `I8` and `b` a `U64`, compiles
as `a < 5 and 5 < b` does; and `5 > u >= 2` with `u` a `U64` compares `U64`s. A conditional of literals runs (its
condition is evaluated), so it is evaluated once, and adapts to the nearest operand that is no literal, its left
neighbour first. `==` and `!=` do not chain:
`a == b == c` is `(a == b) == c`, a comparison of `Bool`s.

### 5.16 Operators declared by types

**E31.** An operator written in the program calls a **method named for it** on its left operand's type, when that
type declares one:

| Written | Calls | Shape (besides the receiver) |
|---|---|---|
| `a + b`, `a - b`, `a * b`, `a / b`, `a % b` | `Plus`, `Minus`, `Mul`, `Div`, `Rem` | one operand, a result |
| `a @ b` | `MatMul` | one operand, a result |
| `a ** b` | `Pow` | one operand, a result (E5a) |
| `-a` | `Neg` | none, a result |
| `a < b` | `Less` | one operand, a `Bool` |
| `x[i]`, `x[i, j, ...]` | `At` | one operand per index (at least one), or one variadic parameter taking them (E31e), a result |
| `x[i] = v`, `x[i, j, ...] = v` | `SetAt` | the indices, then the value (the indices one variadic parameter, E31e); no result |
| `x[lo:hi, :] = v`, `x[lo:hi] = v` (E31e) | `SetSlice` | one `Axis` per item (or one `...Axis`), then the value; no result |
| `x[lo:hi]` | `Slice` | two operands, a result |
| `x[i, lo:hi, :, ...]` (E16f) | `Slice` | one `Axis` per item (or one `...Axis`), a result |
| `a & b`, `a \| b`, `a ^ b`, `a << b`, `a >> b` | `BitAnd`, `BitOr`, `BitXor`, `ShiftLeft`, `ShiftRight` | one operand, a result |
| `~a` | `BitNot` | none, a result |
| `x++`, `x--` (either side) | `Inc`, `Dec` | none, a result |
| `f(args)` on a value `f` | `Call` | any parameters, any result |
| `x[lo:]`, `for x in c` (S9d) | `Len` | none, an `I64` |

A method is the operator **only when it takes the operator's parameters** besides its receiver - the number in the
table (for `At` and `SetAt`, any number from it up; `Call`, any) - and the methods the compiler calls for other
operations alike (M6b): `Eq`, `Has`, `Contains` and `RunFrom` take one, `Str`, `Hash`, `Next` and `Iter` none. A method
of another number of parameters, whatever its name, is an **ordinary method**, called only by its name: a graph builder's
`g.Mul(a, b)` or `g.MatMul(a, b, transA, transB)` is no operator. The operation is then as though the type declared no
method of that name, and where it has nothing else to do - `a * b` on a struct, `x[i]` on a type with no `At` of that
shape - it is a compile-time error naming the method and the parameters it takes. A method that does take the
operator's parameters is held to the rest of its shape: the result the table names.

The same name with a **lowercase first letter** (`plus`, `at`, ...) is the operator too, private to the declaring
module (M6b): there the operator calls it, and anywhere else the operator is an error naming it. A type declaring an
operator by both names is an error. Any of them but `Len`, `Eq` and `Str` may **declare errors**: the operator then
fails as written, as a call to the method would, and is covered by a `try` (R8) - `try a + b`, `try x[i]`, `try x[i]
= v` (R21), `try f(x)` for a fallible `Call`; written without one it is a compile-time error naming the method.

**E31c (`commutes`).** An operator method for `+`, `*`, `&`, `|` or `^` - `Plus`, `Mul`, `BitAnd`, `BitOr`,
`BitXor` (or their private spellings, M6b) - may write the word `commutes` after its result: `fn (v Vec2) Mul(s F64)
Vec2 commutes { }`. The operator then applies with its operands written the other way round too: `2.0 * v` - whose
left operand's type has no such operator for a `Vec2` - calls `v.Mul(2.0)`, as `v * 2.0` does. The operands are still
evaluated in the order they are written, the left first; a literal on the left adapts to the method's parameter as it
would on the right. `commutes` is written only on those five methods, of the operator's shape (one parameter besides
the receiver), whose parameter's type is not the receiver's (where they are the same, `a * b` already reads both
ways); anywhere else it is a compile-time error. A type `A` whose `Mul` takes a `B`, beside a `B` whose `Mul` takes an
`A` and commutes, would give `a * b` two meanings: the commuting declaration - the later of two that both commute -
is a compile-time error naming the other. `commutes` is a keyword (L9); it stands only in that position.

**E31d (`Copy`).** `Copy()` is the one method that makes a new value from an existing one. **Every type has one
supplied**: the value's copy, part by part - deep through what it holds by value (a value array's elements, a struct
or an enum held by value, each by its own Copy), shared at references (a reference copies as itself, naming the same
instance; so does a function value). `x.Copy()` written gives that copy - of a reference's referent where `x` is a
reference - a value of its own: `r.Copy()` of an `Array<I64>&` is an `Array<I64>`. A **struct or an enum** the program
declares - not a unique one (T13b), whose values are never copied - may declare its own, `fn (x T&) Copy() T`: reading its receiver through a read-only reference, taking nothing
else, giving a value of its type and never failing (no `?`, never `noreturn`) - with the receiver by value, written,
another result or an error set it is a compile-time error naming that form, and on any other type (a declared
number, an array type) an error naming the supplied one; a method `Copy` taking parameters is an ordinary method
(E31). **Every copy of a value calls its type's Copy** - its own where it declares one, else the supplied one, which
calls its parts' own in turn: a declaration or an assignment from an existing value (`b := a`, `b = a`), a compound
assignment (`x op= y` is `x = x op y`), a by-value argument, a store into a field, an element or a payload, a value
put into a collection, a collection's copy (a new buffer, each element copied by its Copy), a capture, a rendering's
operand. A **fresh value** - a constructor's or a call's result, a value made - is no copy: it lands where it is put,
and no Copy runs for it. A declared Copy **only builds**: allocating the value it gives is its one effect - writing a
global or through what it is given, calling C, a function value or an `any`, starting tasks, waiting or ending the
program is a compile-time error at its name, read off its body's effects (B11b's). A collection's **room** - a Vec's
slots past its count, a Map's empty slots, held as zeros (M19d) - holds no element and is copied as its bytes: a
declared Copy is never run on a value whose first never-null reference there is null. Where a type's copy runs a
declared Copy, the copy is made wherever the program copies a value of it - none is left out (D9h, D9i); the
compile-time evaluator makes the same calls (K1).

**E31e (indexing by any number of indexes, and storing into a slice).** A type's `At` and `SetAt` may take their indexes
as **one variadic parameter** (D8g) instead of one parameter each: `fn (t Tensor<T>&) At(i ...I64) T`, `fn (t mut
Tensor<T>&) SetAt(i ...I64, v T)`. They are then the operators for any number of indexes, one or more: `t[i]`, `t[i, j]`,
`t[i, j, k]` call `At` with the indexes, each of the parameter's element type (E12, a literal adapting as in an
argument), held as D8g holds a variadic parameter's arguments - a fixed array in the caller's frame, nothing allocated -
so a tensor whose rank is data, not type, is indexed as a fixed-arity type is. A parameter or two before the variadic
one are indexes too (`At(i I64, rest ...I64)`). The element type is any type an index may be; the compiler gives the
indexes and nothing else. The `SetAt` of a type takes the **value as its last parameter, after the variadic one** - the
one parameter that may follow it (D8g); a `SetAt` with its variadic parameter anywhere else is an error naming that.
Everything else is as for a fixed number of indexes: the indexes are evaluated left to right and then the value (S4); a
compound store `t[i, j] += v` and an increment read through `At` and store through `SetAt` with the place held once
(E31b), each index evaluated once. The two need not be declared in the same form: a variadic `At` beside a `SetAt` of a
fixed number of indexes reads `t[i]`, `t[i, j, k]` with any number, and stores - `t[i, j] = v` and through `t[i, j]`
alike - with exactly the number `SetAt` takes, each index then given `SetAt` as its own argument; a store of another
number is a compile-time error naming both counts. Either may declare errors (E31a); `t.At(i, j)` called by name
gathers its arguments as any call does (D8g). A type declares one `At` (M21), so a fixed `At(i, j)` and a variadic one
never meet; an item written `:` or `...` makes the subscript a `Slice` (E16f), never an `At`. The operators are named by their roles, so the private spellings `at` and `setAt` do likewise
(M6b).

A store into a slice - `x[lo:hi, :] = v`, `x[..., 0] = v`, and `x[lo:hi] = v` where the type declares a `SetSlice` taking `Axis` values - is the call
of the type's **`SetSlice`**, the store counterpart of `Slice` (E16f): its parameters besides the receiver are **one
`Axis` per axis written, then the value**, or **one variadic `...Axis`, then the value** (the value last, as `SetAt`'s
is): `fn (t mut Tensor<T>&) SetSlice(axes ...Axis, v T)`, `fn (m mut Matrix&) SetSlice(r Axis, c Axis, v Matrix)`. The
items are made `Axis` values as E16f says, evaluated left to right, then the value, which fits the last parameter as a
`SetAt`'s does. The written items must be as many as a fixed list of `Axis` parameters, else a compile-time error naming
both counts. A type declaring no such `SetSlice` keeps the error E16a gives for a store into a slice, which now names
`SetSlice`. A compound store into a slice, `x[a:b, :] += v`, is that error as before: `SetSlice` is a store, and a slice
is no place to read-modify-write. `SetSlice` may declare errors (E31a) and is covered by `try` as any operator method is
(R21), through a type variable it is a need (G18a), and the compile-time evaluator runs it as a call (K1).

**E31b (writing through `x[i]`).** `x[i]` names the element where the collection holds it, as an array's `a[i]` does,
wherever the type declares `Ref` over `At`'s indices giving a reference to the element and failing with nothing (a
Vec's; an element that is itself a reference is what `At` gives already): where `x` is reached read-only, `x[i]` is
`x.Ref(i)`'s referent; where it is reached writably, `x[i]` lent read-only - returned as a reference result, given to a
read-only reference parameter or receiver, bound to a reference local - is lent through `x.Ref(i)` (a field of it,
`x[i].f`, and a level of it, `x[i][j]`, the same way). What it is given to decides, as for any place: where a value is
wanted the element is copied (`n := v[i]` as `n := a[i]`), where a reference is wanted it is lent - nothing is copied
to be lent. `x.At(i)`, written by name, is the copy. Otherwise `x[i]` on a type declaring `At` gives a copy of the
element - but an element of a unique type (T13b), never copied, is the element where the collection holds it: `x[i]` is `x.RefMut(i)`'s referent where
`x` is reached writably and the type declares `RefMut` over `At`'s indices giving a writable reference, else
`x.Ref(i)`'s (a read-only one), so a read, a store and a method call through it act on the element in place, and a
type declaring neither copies through `At` (the generic's need, T13b). A **store** through
it - a field (or an inline element) of it assigned, `x[i].f = v` or `x[i].f op= v`; an increment `x[i].f++`; an
element of it assigned, `x[i][j] = v` - is a **read-modify-write** with nothing run between the read and the write:
first the place is held - `x` as a place and each index evaluated once, left to right; then the value is evaluated (a
compound assignment's operand, held); only then is the element read through `At` into a hidden local as `t := x[i]`
would read it, the store made into that local, and the local written back through `SetAt` (`x[i] = t`). A collection
read out of another (`l[i][j].f = v`, `rows[0][1] = v`) is read and written back the same way one level out, after the
inner write-back. Where the collection also declares `RefMut` over `At`'s indices, giving a writable reference to the
element (`fn (v mut Vec<T>&) RefMut(i I64) mut T&`) and failing with nothing, a level whose element can be a
reference's referent (T24) is taken **in place** instead: after the value is evaluated, `x.RefMut(i)` gives the element
where the collection holds it, the store is made into it, and nothing is written back - so a Vec of values holding
storage of their own (`v[i].n += 1`, `v[i].xs = ys`) copies no element. A write through a reference read out of `x[i]`
is not a write into the element and is unchanged (it goes where the reference points). Under `try` (R21) they are the plain `At` and `SetAt`, covered where those can fail
(E31). A type declaring `At` and no `SetAt` has nothing to write the copy back with, and such a store is a
compile-time error naming `SetAt`. The element is read and written after the value is computed (S4), so a value that
shrinks the collection leaves the held index out of range when the access runs - the program's out-of-range index
(E16e), unchecked. A compound store whose operator is a method - `x[i].f += v` on a declared type with its own `Plus`,
`x[i].f++` through its `Inc` or `Plus`, an array of such elements in place lane by lane (E39) - would run that method
between the read and the write-back, and is a compile-time error naming the written-out form (`t := x[i]`, the store
into `t`, then `x[i] = t`).

**A call writing through `x[i]` is made in place** where it can be, by the store's rule above: a method with a writable
receiver called on `x[i]` itself, `x[i].M(args)` (or on `x[i][j]`, every level taken in place), or on a field of it at
any depth, `x[i].f.g.M(args)` (the field of the element in place), where the collection
declares `RefMut` (as a store needs) and is reached writably - a writable place, or a writable reference - and every
other argument of the call is a **plain value**: a literal, constant data, a read of a local, a global or a field of
them (an element of an array indexed by such), an operation over plain values, a constructor called on plain values -
none of them holding a writable reference, a function value or an `any` (through which the callee could reach the
collection: `l[0].Mark(l)` lends `l` itself) - and where nothing the call runs before its write lands could change the
collection either: the element's type reaches no function value or `any` (a closure the element holds over its own
collection) and no writable reference to storage a collection it is in may be or hold (by type), and neither the method's body nor that of a constructor an argument calls - with
everything each may call - writes a global (or what a global refers to), calls through a function value or an `any`, or
reaches a body that did not check. A function value whose type promises `pure` (T21c) is no such way: it writes only
through the `mut` arguments it is given - the element, what the method gives it - so it may be an argument (a value
held as `pure`, or a function or lambda written at the call for a parameter whose type promises `pure`), a part of the
element, and called through by the method (`accs[i].Add(x, fn(v): return v * 2)`). Judged once every body is checked (B1.1's effect summaries); where it does not hold,
the call is the copy's, and the error below.
The receiver is then `x.RefMut(i)` (or its field), taken before the arguments are evaluated, which nothing they do can
change: `v[i].Push(x)`, `accs[i % 3].Add(2 * n)`, `grid[0][0].Push(4)`, `rows[k].Truncate(0)`, `u.nodes[p].kids.Push(c)`.
**Two-phase:** an argument that is no plain value but whose value owns nothing and holds no reference - a number, a
`Bool`, a plain struct a call gives (`t.nodes[0].kids.Push(t.add(k))`, `add` growing the collection) - is evaluated
first, into a local of its own, before the receiver: the element is reached after it, so whatever it ran, the
reference names the element where it now is. Then the element's indices (of one level) must be plain values, evaluated
after such arguments, and the element shares no reference (all it holds is its own): one that does is written through
by the copy's call as the original's would be, so its call stays the copy's, as left to right reads it. Not in a spawned call (a task holding the element's reference while the collection could grow
under it), not for an argument owning storage or holding a reference that is read through `x[i]` (a call of `At`) or
given by any other call - hold such an argument in a local first.

**A call that could write the copy is an error** otherwise: a method with a writable receiver called on `x[i]` (or on a field or
an element of it), `x[i].M()`, or `x[i]` passed for a writable reference parameter, `g(x[i])` - where the element is not a **handle** (O17b) - the callee runs between the read and the write-back and may reach the collection another way,
so one of the two writes would be lost. The error names the written-out form, `t := x[i]`, the call on `t`, then
`x[i] = t`, which says which write wins, or holding the elements by reference (`List<mut T&>`). A method with a
read-only receiver, and a read-only parameter, take the copy as any value. The same holds for a spawned call. A call
through a function value - a local's, a parameter's, a field's (`h.fv(x[i])`), an element's (`fs[0](x[i])`), a call's
result (`mk()(x[i])`), a lambda called where it is written - has a body no check can read, so it takes no copy of an
element for a writable reference parameter at all, a view's or a handle's included: each is the error. So is `try a.Get(i)
catch default v` (or a field of it) for a writable reference parameter on any collection, a built-in array's included:
it is the element or `v`, a value either way, which the write would be lost in (R9a). A conditional or a match choosing an element, or any other place, is a value too, and the same error (E28).

**A view element** - a struct element, no handle, lent to a callee that writes **nothing of the instance's own
storage** - is lent the same way, as a copy held in a hidden local with nothing written back: `m.Scale(c[g, h], ...)`
over a batch of matrices, `b[i].Fill(0)`. Nothing the callee does through the copy is lost by not writing it back,
since it writes none of the copy's own storage. The copy is not the element, though: it names what the element referred
to when it was read. A callee that replaces the element while the call runs - through the collection reached another
way (a second argument, a global, a capture), or a later argument of the same call doing so before the callee runs
(`l[0].Put(replace(l))`) - leaves the copy naming the old element's storage, and the callee's writes through the copy
reach what the old element referred to, not the new element (from a built-in array, where `x[i]` is the element
itself, they reach the new one). That is memory-safe - the old storage lives where the collection's elements live -
and is what a handle's copy does too (below). Whether a callee qualifies is read off its checked body: the parameter is
used only through its references (a reference field read out, and anything done through it - an element of `c.Data`
written, a field of what a reference names assigned), its numeric and `Bool` fields, its fields of an enum with no
payload (matched or compared - its ordinal) and function values read, and the
parameter, or a struct it holds by value (`c.w`), handed on to a read-only reference parameter, to a by-value one (a
copy), or to a writable one of a callee that itself qualifies (a fixed point over the program's calls, cycles
included); a handle it holds by value may be handed to a writable parameter using it only through its reference
(O17b). Any other use says no: a field of the instance's own storage assigned or incremented at any value depth, a
reference field linked, the parameter linked, a value field lent to a writable parameter of a callee that does
not qualify, sliced or walked, a value field that is neither a number, a `Bool`, an enum with no payload, a function
value nor a reference read at all (an enum with a payload matched, an inline array's element, a struct rendered), the
parameter read into a local,
captured, compared or handed to a function value, an extern or a lambda; a callee whose body is not checked says no
too. A callee whose body has errors is no view either, and its own error is what is said. What such a callee builds
into what the copy holds is judged as for any copy (O17, below).

**A handle element** (O17b: a `List`, any value whose only state is a reference) is shared
by every copy of it, so for a callee that uses it only through that reference (O17b's reading of the callee's checked
body) a call on `x[i]`, on a field of it, an element of one read out of another, or on any call's value result giving
one - `users[i].Push(v)`, `boxes[i].items.Push(v)`, `(try m.Get(k)).Push(v)` - is made on a copy held in a hidden
local, lent as its reference: what the callee builds is built where the handle's state lives, and nothing is written
back. The hidden copy is held as `h := x[i].f` would be, its references where the call it is read out of lands (O18c), so
a handle field of an element (`bs[i].S.Push(v)`, `f.Blocks[b].inner.S.Push(v)`) is pushed where the collection's
elements are. A store into an element of a handle element (`names[i][j] = v`, `names[i][j] op= v`) is likewise the inner
collection's `SetAt` on such a copy. A callee that uses the handle otherwise - assigning its own field (`b.s =
State()`), keeping it - would write the copy, and is E31b's error as for any element. Spawned, such a copy would be
held in the spawner's block, which closes (or is made again by the next turn of a loop) before the join, and is a
compile-time error: the task is a function taking the collection that calls `x[i].M(...)` itself. What a copy's
references hold is checked as for any such copy (O17): a store that lends the copy to a call that can build into what
the element holds (an element type's `SetAt` pushing onto a `List` field of the copy) would build where the copy is,
and is an error saying to hold the elements by reference or to take the element in place (`x.RefMut(i)`). Written by name (`x.At(i).f = v`) the element is still a copy no one holds, and writing it an error.

A type declaring `SetAt` and no `At` is stored into (`x[i] = v`) and not read. A method named `CheckedAt`,
`CheckedPlus` or the like is an ordinary method: no operation calls one by itself. A type whose index can be checked
declares a `Get` that fails, as arrays, `List` and `Vec` have one.

A value whose type declares `Call` is also accepted **where a function value is expected**, when `Call`'s parameters,
result and errors fit the function type as a function value's would (T22: the same, but for a read-only reference
parameter where the type passes a writable one, or a writable result where it gives a read-only one; its errors the
type's, in the same order - a `Call` is no named function, whose codes R1b re-encodes - so a `Call` whose check
raises `ArgumentError` (D17) is no value of an infallible function type), and a generic
function type's variables are inferred from them:
the function value calls that very instance's `Call`, so the instance must outlive it as a reference to it would -
passed, stored or returned (O14: a function's own instance is not a value it may hand back) - and
state `Call` changes is visible through the instance afterwards. A temporary is built where the function value lands. The
methods are ordinary methods otherwise, callable by name (`a.Plus(b)`), and M19's coherence rules apply, so the
built-in types' operators stay the language's. A result may be any value; a built one follows the ordinary rules for
a built result (§8).

Where the left operand's type declares the operator, the operator is that call - in generic code (G16) too, and in
`a op= b`, which is `a = a op b`; otherwise it is the
built-in operation, which for `@` does not exist (an error), and for indexing and slicing exists only on arrays.
`a > b` is `b < a`, `a <= b` is `not (b < a)`, `a >= b` is `not (a < b)` - `Less` looked up on the type of the operand
that becomes the receiver, `a` still evaluated before `b` - and they chain (E30).

`x[i] = v` is `x.SetAt(i, v)`; `x[i] op= v` is `x.SetAt(i, x.At(i) op v)`, with `x` and `i` evaluated once. Several
indices are passed in the order written, after `x` and before `v`: `m[i, j] = v` is `m.SetAt(i, j, v)`, and
`m[i, j] += v` evaluates `m`, `i` and `j` once each. A built-in array takes one index; several on one are a
compile-time error. An `At`
returning a writable reference into its receiver (`At(i I64) mut T&`) makes `x[i].f = v` write the element; with an `At`
returning a value, `x[i].f = v` is a compile-time error, since it would write only a copy - as is any write into a
value a call returned. In `x[lo:hi]`
an absent `lo` is `0` and an absent `hi` is `x.Len()`, which the type must then declare.

`x++` is `x = x.Inc()` when the type declares `Inc`, and otherwise `x = x + 1` through its `Plus` - so a type whose
`Plus` takes the literal one needs nothing more - and `x--` likewise with `Dec` or `Minus`, the place evaluated once as
a compound assignment's is (S5): `a[next()]++` calls `next` once. A type with neither is an
error, as for any other non-numeric type. An element of a type indexed through `At` and `SetAt` is incremented as it
is added to: `x[i]++` is `x[i] += 1` and `x[i]--` is `x[i] -= 1` (`x` and `i` evaluated once).

`==` and `!=` are a type's `Eq` (E10a) and `$` its `Str` (E11c); `and`, `or`, `not` (they short-circuit, E7), `=`,
`.`, `try` and `match` are never declared.

### 5.17 Case tests and `as`

**E32.** A **case written** as an operand of `==` or `!=` - `Type.Case`, or `Type.Case(...)` with a part for each of its
payload's fields - is a **test** of the case the other operand holds, an enum value or a reference to one, read through
(a null holds no case, so the test is false): `e == Shape.Circle` is whether `e` holds that case, whatever its payload;
`e == Shape.Rect(_, 2.0)` is whether it holds `Rect` with a second field equal to `2.0`. In the parts, `_` matches
anything, a case written is a nested test of that field (`e == Expr.Add(Expr.Lit(1), _)`), and any other expression is
compared with the field by `==` - so the test is what `match e { case P: true case _: false }` asks, its parts
values rather than names to bind. A case written so is never a value of the type, and an `Eq` the enum declares is not
called for it. A case of another enum, or one the type does not have, is a compile-time error.

`as-expr ::= postfix "as" type-ref` (binding as tightly as a postfix, so `-x as T` is `-(x as T)`) gives the payload of
an **enum value** (T17) - or of what a reference to one names (T17d): `type-ref` names one of its cases, `Shape.Circle`,
and `x as Shape.Circle` is its payload - its one field, the payload written whole (T17a), or, for several fields, as many
results as it has, received as a call's several results are (`w, h := s as Shape.Rect`, D8c). `as` on a case with no
payload is an error (`==` is the question it asks). On anything else - an array included, whose known length a slice
gives (T7c, E16a) - `as` is a compile-time error. What follows `as` is a `type-ref`, so an `&` touching it is that
type's reference marker (§2.9): `(b as Box.Val) & mask` applies `&` to the result.

An `as` **can fail as written**: one whose answer is no fails with `CaseError.WrongCase` (the prelude's), so it is
covered by a `try` or a `!` (R8, E35) as a fallible call is - `try e as Shape.Circle catch default c0`, `(e as
Shape.Circle)!` - and one covered by neither is a compile-time error naming both. A case test never fails. A null
reference to an enum is no case: a test is false and `as` does not hold. The safe forms are a test that narrows (S8d),
and a `match` (S13).

A part of an array of a known length is a **slice** with known bounds (T7c, E16a), checked once where it is taken:

```
w := raw[off:off + 784]       # one check here; w's length, 784, is known while compiling
s := Dot(w[0:4], x)           # Dot at length 4 (G29), if it takes its arrays by value
```

### 5.18 A float's bits

**E33.** `x.Bits()` — every float type has a method `Bits()` giving the IEEE 754 bit pattern of `x`'s value as the
unsigned integer type of the same width: an `F16` or a `BF16` gives a `U16`, an `F32` a `U32`, an `F64` a `U64`. The
other way is a builder of the float (D19): `F16.FromBits(u)` and `BF16.FromBits(u)` take a `U16`, `F32.FromBits(u)` a
`U32`, `F64.FromBits(u)` a `U64` (an argument of another type is an error naming the one to convert to first), each
giving the float whose bit pattern `u` is.

```
F64(1).Bits()                 # 0x3FF0000000000000
F16.FromBits(0x3C00)          # 1.0
```

Both are **total**: every bit pattern is a float of the type — an infinity, a subnormal, a negative zero, a NaN of
any sign and payload — and every float has one. Each reads one value and produces another of the same width with the
same bits; nothing is computed, and nothing is checked. It is a reinterpretation of a **value**, never of storage:
no place is read as a type other than the one it holds (T36).

They are supplied by the compiler rather than declared, since nothing else in the language reaches a value's
representation; in every other respect they are a method (§4.4 M19) and builders (D19). A declared type extending a
float (T29f) has `Bits` as it has its base's other methods, and may not declare a method of the same name (T29e); a
declared type that does not extend its base has none, and no declared type has the builders (D19: never inherited).

**E33a (NaN bits).** A NaN keeps its sign and payload while it is only **moved** — assigned, passed, returned, stored
and read back, chosen by a conditional expression (E28), or converted to its own type — with one exception: a
**signalling** NaN (one whose payload's top bit, the quiet bit, is clear) may be **quieted** wherever it is moved,
its quiet bit set and the rest of its bits kept. Whether that happens is unspecified, and may differ between builds of
one program. A NaN that an **operation** makes — arithmetic, negation, a conversion between float types — has an
unspecified sign and payload: it is a NaN, and which one is not specified. So `F32.FromBits(u).Bits() == u` holds for
every `u` except a signalling NaN's pattern, which may come back quiet; and the bits of a NaN computed from other
values are some NaN's.

### 5.19 A number type's limits

**E36.** A numeric type's limits are read through its name: `I64.Max`, `U8.Min`, `F32.Inf`. Each is a **constant** of
that type, known while compiling (it is baked and decides asserts there, §13), and a type variable bound to a numeric
type reaches them as the type does: in an instance where `T` is `I32`, `T.Max` is `I32.Max`. This is the type's own
namespace, the one compile-time reflection reads through (§12.8). Every integer type has `Max` and `Min`, its largest and
smallest values. Every float type has `Max`, its largest finite value; `Min`, which is `-Max`; `Inf`, positive infinity;
`NaN`, the quiet NaN with a clear sign and a payload of zero; `Epsilon`, the difference between 1 and the next larger
value (2^-52 for `F64`, 2^-23 for `F32`, 2^-10 for `F16`, 2^-7 for `BF16`); and `SmallestNormal`, its smallest
positive normal value.

```
I32.Max                       # 2147483647
U8.Min                        # 0
F16.Max                       # 65504
fn span<T Integer>(x T) T { return T.Max - T.Min }   # 255 at U8, -1 at I8 (wrapping, E6c)
```

A limit is a value of its type, not a literal: it does not adapt (T6), so `x I32 = I64.Max` is a compile-time error,
while it flows as any value of its type does (T6b: `x I64 = I32.Max`). A declared type that extends a numeric type
(T29f) and declares no constructor of its own (T29d) has its base's limits, as constants of the declared type - `Char`
has `Char.Max`, 255. A declared type that does not extend, or whose constructor decides what its values are, has none.
Any other name read through a numeric type, and a limit of a type that is not numeric, is a compile-time error naming
the limits the type has.

### 5.20 Bit operations

**E37.** Every integer type has six methods the compiler supplies, as it supplies E33's:

| method | gives |
|---|---|
| `x.LeadingZeros()` | how many zero bits are above `x`'s highest one bit, as an `I64` |
| `x.TrailingZeros()` | how many zero bits are below `x`'s lowest one bit, as an `I64` |
| `x.PopCount()` | how many of `x`'s bits are one, as an `I64` |
| `x.RotateLeft(n)` | `x`'s bits rotated `n` places toward the top, the bits leaving the top coming in at the bottom |
| `x.RotateRight(n)` | the same toward the bottom |
| `x.ByteSwap()` | `x`'s bytes in the reverse order; an 8-bit value is itself; only a width of whole bytes has it (T4a) |

Each reads `x` as the bit pattern of its width - a signed type's sign bit is a bit like any other - and gives a value of
`x`'s own type but for the three counts. A zero's leading and trailing zeros are its width. A rotation's `n` is of any
integer type and is taken modulo the width, so every `n` is defined and a negative one rotates the other way:
`U8(1).RotateLeft(-1)` is `128`. Nothing is checked, and each is one machine instruction where the target has one.

```
U32(1).LeadingZeros()         # 31
I64(-1).PopCount()            # 64
U16(0x1234).ByteSwap()        # 0x3412
U8(0x81).RotateLeft(1)        # 0x03
```

In every other respect they are methods (§4.4 M19). A declared type extending an integer type (T29f) has them as it has
its base's other methods, and may not declare a method of the same name (T29e); a declared type that does not extend
its base has none of them. They are not supplied for a float, whose bits E33 reads.

### 5.21 Embedding a file

**E38.** `embed PATH` gives the bytes of the file PATH names, read **while compiling**: a read-only `Array<U8>&` whose
length is the file's, and which is constant data of the program, as text written in it is (T25d) - no file is read
when the program runs, and the evaluator reads the same bytes (K1), so a table parsed from one bakes (K2). `embed`
binds as a prefix operator does: its operand is a `unary`, so `embed "a.bin"[0]` is the embed of `"a.bin"[0]`, and an
embed read through is parenthesized (`(embed "a.bin")[0]`). PATH is text known while compiling - a literal, or an
expression reading no local (a global, a build constant, a call), evaluated once the program checks; one that cannot
be is a compile-time error. It names a file as a relative import does (M23): against the directory of the source file
the `embed` is written in (an absolute path as itself), and inside `std` or a remote repository it may not leave it -
neither as written nor as the file it really is, a link inside the repository naming a file outside it a compile-time
error too (its real path is under the repository's real root, or std's). A
path naming nothing, a directory, or a file that cannot be read is a compile-time error. Text is a view of the bytes,
`String(embed "help.txt")` (T29a: no copy). Each `embed` written is one instance, as each literal is (T25d); a file
embedded at two places is in the program twice - embed it once, in a global, to share it. An object holding an embed is
made from the file as from its source: a build after the file changes rebuilds it (B3, B3i). Only files: no directory
or pattern.

```
Help := String(embed "help.txt")
Weights := embed "model.bin"           # an Array<U8>&, the file's bytes
```

### 5.22 Lane operators

**E39.** An array's operators work **lane by lane**: `a + b`, `a * b + c`, `-a`, `x * 2.0`. An operand of one of
`+ - * / % & | ^ << >>` (binary), of `-` or `~` (unary), or of `and`, `or`, `xor`, `not`, that is an array -
`Array<T>`, or a declared type extending one (T29f), never text (`String`, nor a declared array type that does not
extend: its operators are its own, E31) - gives an array whose element `i` is the operator applied to the operands'
elements `i`; an operand that is not an array is shared by every lane (`a * 2.0`, `2.0 * a`); `@` is no lane operator. Each lane is the
operation on its elements exactly as written on two values (E31, T6b, E6c, E6d): a lane of `Array<I32>` times an `I64`
is an `I64`, `U8` lanes wrap, a type's own `Plus` or `Mul` is called per lane (`C64`, `F8E4M3`, a user's type), a
literal adapts to the elements' type. An element type that is or holds a reference is an error: build such an array
with a loop. The result's type is `Array<E>` with `E` the lane's type; where every array operand is of one type that
extends an array and `E` is its element type, it is that type (`v + v` with `v` a `Vec3 extends Array<F64>`).

A whole expression of lane operators is **one loop**: `a * b + c - d` makes no array between its operators, and one
read by a total or a lane method (below) makes none at all - `(a * b).Sum()` is a dot product
with no storage. The operands are evaluated once, left to right, before any lane (a call among them once, its result
held); arrays are borrowed, never copied. A result is **fixed** (laid out in place, T7c) where every array operand's
length is known while compiling, else a new array built where the expression lands, as a comprehension is (E27).

The operands' lengths must be **equal** (a grouped `Sum`'s, below, excepted). Where both are known while compiling a difference is a compile-time error;
otherwise they are compared once per operation - never per lane - and a difference aborts as a slice out of range does
(E16b): `FILE:LINE: lane lengths differ` (S18a). There is no checked form: the lengths are the program's to keep
equal, as a slice's bounds are.

Arrays have these **lane methods**, the compiler's as `Len()` is, on any array type a lane operator takes:
- `a.Sum()` - `a.Sum<A Number = T.Accumulator>()` (G4a) with `T` the lanes' type: the elements added in order (`+`, E31) to
  `A`'s zero value; an empty array's is that zero. `A` is the type the call is wanted as where one is (G4b: `t U32 =
  b.Sum()`), else `T.Accumulator` (G32) - so an `Array<U8>`'s sum is a `U64` and an `Array<I32>`'s an `I64`, while an
  `Array<F64>`'s, an `Array<Meters>`'s or an `Array<C64>`'s is worked in its own type. Where `A` is `T` the elements are
  added as they are; else it is `Sum<A>` below. `Sum` adds in order, so a float sum is the sequential one and vectorizes
  only where the order does not matter (integers). Wrapping in the elements' own type is written: `b.Sum<U8>()`.
- `a.Sum<A>()` - `Sum` with every lane computed in `A`: each operand's elements are widened to `A` (T6b) before the
  lane's operation, and the lanes are added in `A`, from its zero - `(x * w).Sum<I32>()` with `x` an `Array<U8>` and
  `w` an `Array<I8>` multiplies in `I32` and cannot wrap where `x * w`'s own lanes would; `c.Sum<I32>()` totals `I8`s
  past `I8`'s range; `(a * b).Sum<F32>()` over `BF16` or `F16` lanes multiplies and adds in `F32`. `A` is a number every
  operand's element type widens to with nothing lost (a mask's `Bool`s take no part); any other `A` is an error. A
  float `A` adds in order, as `Sum` does; an integer total is exact in any order, so the compiler adds it in any - a
  product of two byte arrays into a wider integer uses the target's byte dot instructions where it has them
  (vpdpbusd). A dot instruction that would reorder a float sum (vdpbf16ps) is not used here: `Sum<F32>` over `BF16` is
  the sequential sum of the widened products (the grouped `x += ` below is the pair dot's own form).
- `a.Sum<A>(n)`, `a.Sum(n)` - the **grouped total**: an `Array<A>` of a lane per group of `n` lanes in turn, its lane `j`
  the `Sum<A>` of lanes `j * n` to `j * n + n - 1` (`A` as in `Sum` - the one named, else `T.Accumulator` - each
  lane computed in it). `n` is a whole number above zero known while compiling (a literal, a constant); anything else
  is an error. An array operand of exactly `n` lanes is **one group's, shared by every group**, as a value that is not
  an array is shared by every lane: lane `j * n + t` reads its element `t`. Every other array operand is of one length, a
  whole number of groups (none: one group); lengths known while compiling that do not fit are a compile-time error, else they
  are checked once and abort as `lane lengths differ`. `x += (a * w).Sum<I32>(4)` with `a` an `Array<U8>` of four bytes
  and `w` an `Array<I8>` of `4 * x.Len()` adds into each lane of `x` its four products - the VNNI layout's step, which
  the compiler makes vpdpbusd with `a` broadcast where the target has it (avx512vnni, avxvnni), `x`'s lanes loaded,
  added into and stored, and else the plain sum; an integer total wraps in `A` as `+` does, whatever the instruction.
  `x += (a * w).Sum<F32>(2)` with `a` and `w` arrays of `BF16` (either one a single pair, shared) and `x`'s elements
  `F32` is the **BF16 pair dot**, the BF16 dot layout's step, on every target: each lane of `x` gets its second
  product added, then its first, each exactly (the product of two `BF16`s is exact) and rounded once to `F32`, to
  nearest even - and a subnormal (an operand, `x`'s lane or a result) counts as the zero of its sign. That is
  vdpbf16ps's arithmetic, which the compiler uses where the target has it (avx512bf16, and avx512vl at 256 bits), and
  computes lane by lane elsewhere; it differs from the plain sum `x + (p0 + p1)` in the last bit and below `F32`'s
  least normal.
  Taken as an array anywhere else it is a new array, made where it stands; `x += ` of any other shape is the
  in-place loop below.
- `a.Min()`, `a.Max()` - the least and greatest by `<` (E31's `Less` for a type of its own), ties the first; a float
  NaN, once met, is the answer (IEEE's minimum and maximum propagate it). An empty array fails with
  `ArrayError.Empty`, so both are written with `try` (or `!`).
- `a.LanesEqual(b)`, `a.LanesLess(b)` - `Array<Bool>` of `==` and `<` lane by lane (`==` on two arrays compares the
  whole arrays, E10, so these are methods). An ordering comparison of arrays (`a < b`, `>`, `<=`, `>=`) is an error
  naming the method to write: `a.LanesLess(b)`, `b.LanesLess(a)`, `not b.LanesLess(a)`, `not a.LanesLess(b)`.
- `mask.Select(a, b)` - lane `i` is `a`'s if `mask`'s is true, else `b`'s; `a` or `b` may be one value shared by every
  lane. `mask` holds `Bool`s.
- `mask.Some()`, `mask.Every()` - whether any, and whether every, lane of an array of `Bool` is true (an empty array:
  false, true); they stop at the first lane that decides. With a predicate they are the iterator methods (T35b).

Each takes lane operators as its receiver and arguments with the same fusion: `a.LanesLess(b).Select(a, b)` and
`(x - y).LanesLess(eps).Every()` are one loop each.

`x op= v` with `x` an array and `op` a lane operator writes `x`'s elements in place, lane by lane - `y += a * k` is an
axpy with no storage made; the lengths are checked as above. `y = a + b` builds the result and then assigns it (T11b).
`x`'s place is evaluated once and must be writable (S6, T25b, T25c: through a read-only reference the store is an
error), and an element type that is or holds a reference is an error here as everywhere above. Each lane is computed
and stored before the next is read, as the loop written by hand would: an operand overlapping `x` reads, in a later
lane, what an earlier lane stored (`s := a[1:5]; s += a[0:4]` is a running sum; a lane reading only its own element,
`x += x`, is unaffected). Building the whole result first - which reads every old value - is `x = x + v`. Through
`x[i]` on a type with `At` (E31b) the store is a read-modify-write: an inline array of the element (`v[i].arr += k`)
is read into the copy, stored into lane by lane and written back with `SetAt`, the operand's lanes evaluated before
the element is read; one whose lanes call an operator method is an error, the method running between the read and the
write-back; an array a reference read out of `x[i]` names (`v[i].xs += k`, `w[i] += k`) is written where the
reference points, nothing written back, as `v[i].xs[j] += k` is.

```
d := (a * b).Sum()                      # a dot product: one loop, no array
q := (x * w).Sum<I32>()                 # bytes widened to I32, multiplied and summed there (vpdpbusd)
acc += (a4 * w).Sum<I32>(4)             # each lane of acc += four adjacent products, a4's four bytes shared (vpdpbusd)
y += (a2 * wb).Sum<F32>(2)              # BF16 pairs into F32 lanes, the pair dot's rounding (vdpbf16ps)
y += a * k                              # in place
m := try (a - b).Max()                  # fails with ArrayError.Empty on empty arrays
c := a.LanesLess(b).Select(a, b)        # the lesser of each pair
ok := (x - y).LanesLess(eps).Every()
```

**E39a (the tile product).** The standard library's `std/tile` gives `tile.AddDot(c, cld, rows, cols, a, ald, depth,
b)`: `C[rows x cols] += A[rows x depth] . B`, with `c` a `mut Array<F32>&` (row `m` of `C` from `c[m * cld]`), `a` an
`Array<BF16>&` (row `m` of `A` from `a[m * ald]`) and `b` an `Array<BF16>&` holding `B` in the pair dot's layout (E39):
for each pair of rows `p` and column `n`, `b[(p * cols + n) * 2 + t]` is `B[2p + t][n]`. `rows` and `cols` are
multiples of 16 and `depth` of 32, each stride at least its row, and each array long enough for what the shape reaches;
any other shape fails with `tile.Error.Shape`, checked once a call and never per element. A shape with no rows, no
columns or no depth adds nothing. The meaning is AMX's tdpbf16ps's arithmetic, **on every target** (B12c): for each
32-deep step `s` in order, each element of `C` gets

```
e = +0; o = +0
for k in 0..15:
    e = ftz(fma(A[m][32s + 2k], B[32s + 2k][n], e))
    o = ftz(fma(A[m][32s + 2k + 1], B[32s + 2k + 1][n], o))
C[m][n] = ftz(ftz(C[m][n]) + ftz(e + o))
```

That is, the even and the odd lanes of the step in two chains, each `fma` the exact product and sum rounded once to `F32`, to
nearest even, a subnormal `BF16` operand read as the zero of its sign and `ftz` giving a subnormal `F32` the zero of
its sign; `C` is added last. It is not E39's pair dot chained over the depth (that adds each pair into `C` itself).
The runtime computes it with tdpbf16ps where the target has amx-bf16 and the system lets the process use the tile
registers (X6, `__olang_tile_bf16`), and `std/tile` computes the same steps elsewhere and while compiling (K1). Where an
operand is a NaN or an infinity the result is the NaN or infinity IEEE 754 gives, a NaN's sign and payload not part of
the rule.

### 5.23 `!`

**E35 (`!`).** A postfix `!` - `f(x)!`, `a.F().G()!`, `(f(x) + g(y))!`, `x[i]!` on a type whose `At` can fail - handles
what can fail in the postfix expression before it **as written**, exactly what a `try` there would cover (R8: every
fallible call and operator in it, arguments and every link of a chain included), by **ending the program**: an error
reaching it ends it as a failed `assert` does (S18) - while a test runs it fails that test, and otherwise the program
writes `FILE:LINE: ` and the error - its type, named as the program writes it, an imported module's by the base name
of its path (`io.Error.Failed`), and its word - to standard error and ends. Its trace follows (S18d). It ends with
**status `1`**, as an error escaping `main` does (B5), not a failed assert's `2`: an error ending the program is often
meant - bad input to a script - where a failed assert is a bug (B6). The prelude's `Print` and `Println` end the
same way, status `1`, on a write the system refuses (M19d). Its value is the expression's on
success. It never turns a check on (built-in arithmetic, indexing and conversions under it stay unchecked; a check is a call
that can fail, E15a), and nothing leaves the function through it, so the enclosing function needs no `?` for it:
`fn main() { io.PutLn("Hello World!")! }` is a program. On a value of a nullable reference type (T2c) - an array's
included - `x!` is that reference as a `T&`, and on a function value that may be null (`fn?&(...)`, T21) that value as
a `fn&(...)` (`f!(x)` calls it), ending the program as a failed `assert` does (`FILE:LINE: null reached`) when it is
null - after handling a failure first, where the expression can also fail. `!` on an expression that neither can fail
as written nor may be null is a compile-time error, as `try` there is (R8), with the same exception in a generic's body. It binds as a postfix
operator, tighter than any prefix one: `-f(x)!` is `-(f(x)!)`; the chain may go on after it (`f()!.g()`, `g` then not
covered). A `!` directly followed by `=` is the `!=` token (L16), which a postfix `!` never needs to stand before.
While compiling, an error reaching `!` is in K1's abort class: where a value is required it is a compile-time error,
and elsewhere evaluation stops there.

On a spawned call (P4) `spawn f(x)!` and `spawn n = f(x)!` end the program from the task's thread when the
call fails, as a `!` there does (P6, status `1`); no error reaches the join.

### 5.24 The source place

**E40.** `Place.Here` is the place in the source where it is written, as a value of the prelude's struct
`Place(File String&, Line I64, Column I64)`: `File` is the path of the module's file as the compiler's diagnostics write
it (B11 - the root and relative imports as the compiler was given them, the standard library's under its directory),
`Line` and `Column` count from 1, the column that of `Place` in `Place.Here`. It is a constant (K1): built while
compiling, read-only text, nothing computed at run time - in an instance of a generic it is the place written in the
generic's body, the same for every instance. **Written in a parameter's default** (D8a - one written in a function's,
a method's or a constructor's parameter list, through an `any`'s table too), it is instead the place of the **call**
that leaves the argument off: the call's first token, or, for a method, its name after the `.`; an argument given by
name or by position is the caller's value as written. A default calling a function that leaves its own such argument
off gives that function the place of the outermost call: the place is the call the program wrote. `$p` writes
`FILE:LINE:COLUMN`, as a diagnostic names a place; `==` and `Hash` compare the three fields. `Here` is no field: it
is read through the type's name only (as E36's limits are), and any other member read so is an error naming
`Place.Here`.

```
fn expectEq(got I64, want I64, at Place = Place.Here) {
    if got != want: io.PutErrLn($at ": got " $got ", want " $want)!
}
expectEq(f(2), 4)                       # reports this line, not expectEq's
```

**E41 (a typed hole).** `_` written where a value is expected - an operand, an argument, a value given to a target -
is never a value: it is a compile-time error naming the type wanted there and the locals, parameters and globals in
scope whose values fit it (E12), the locals and parameters first: `area(_, h)` with `fn area(w F64, h F64) F64` beside
`x F64` says a hole of `F64` that `x` and `h` fill.
Where nothing says the type wanted (`x := _`), the error says so. A program holding one never builds; the hole is a
question put to the compiler while writing, and the language server reports it as any diagnostic. `_` keeps its other
places: it discards (D3b, S4c), takes every value in a case (S13f) and any part in a case test (E32).

## 6. Statements

### 6.1 Blocks

**S1.** `block ::= "{" { statement } "}"`. A block introduces a nested scope (D3): a local declared
inside it is not visible outside it, and ceases to exist (for scoping and, where applicable, for its scope, §8)
at the block's closing `}`.

**S1a (a block as a statement).** `block-stmnt ::= block`. A block written where a statement may stand is a scope of
its own: what it declares, what it allocates (§8 O2) and the destructors of what was allocated there end at its `}`, so
a long function may give memory back before it returns. No expression begins with `{`, so a statement that does is a
block. It runs once, and it leaves (D10a) when its statements do.

**S1b (a one-line body).** `body ::= block | ":" line-stmnt`, where `line-stmnt` is one assignment (S4, a parallel one
included: `if a > b: a, b = b, a`), expression statement (S3, an increment included), `return`, `break`, `continue`,
`error`, `unreachable`, `assert` or `spawn` statement, beginning on the line of its `:`. **Every body that is a block
of statements may be one** (the user's rule, 2026-11-16: "any place where we can have {} should take : starting on the
same line with one statement"): an `if`'s and an `else`'s, a `for` loop's in each form, the forever form's included
(`for: step()`), a `do` loop's, a function's and a method's (`fn twice(x I64) I64: return 2 * x`), a lambda's (D16), a
test's (`test "adds": assert add(1, 2) == 3`), a `join`'s (`join: spawn work()`), a `defer`'s and an `errdefer`'s
(`defer: f.Close()`), a constructor's (C2) and a destructor's (C7), a constructor over a primitive's (T29d), a match
statement's clause, `case 0: n++` (S12), and a catch clause's, `catch ParseError e: bad++` (R11); a match used as a
value takes the same `:` for its clauses' values (S12b). A `do` loop's one-line body ends at its `for`, which stands
on the same line (`do: n++ for n < 3`): on the next line it would begin a loop of its own. A constructor's one
statement may be the declaration of a field, the type's as at a braced body's top level (`type Meters struct(v F64):
V F64 = v`); after a one-line constructor body, `destruct` begins the next line. `defer stmt` without the `:` stays
(S19): a deferred statement is a statement, not a body. It is
exactly the block holding that one statement - a scope of its own (S1), so a declaration in one would name nothing
after it and is a compile-time error, as are an `if`, a loop, a `match`, a `join`, a `defer` and a block (write the
block, with braces and no `:`). Its statement ends at the end of its line, or at an `else` or a `catch` on that line;
an `else` (`else:`, `else if`) may also begin the next line, as a `catch` clause may (R9b). A lambda's one-line body
ends where D16 says. A `:` inside square brackets is a slice's (E16a), never a body's. A top-level `if`'s branch (B9) may take
the `:` too, holding one top-level declaration on the line of its `:` (`if Debug: import "std/os"`, `else: Limit I64 =
2`): a top-level branch is no scope, so its declaration is the module's as in braces; a declaration that does not end
on that line, or a second one, is a compile-time error (write the braces). What is not a block of statements takes no
one-line body: an enum's cases, a trait's methods, an `extern` block's declarations and a `match`'s clauses are lists,
and a `:` before one is a compile-time error saying it takes a block, `{ }`.

**S2.** `statement ::= var-decl | assign-stmnt | if-stmnt | for-stmnt | do-stmnt | match-stmnt | block-stmnt
| destruct-stmnt | return-stmnt | break-stmnt | continue-stmnt | unreachable-stmnt | assert-stmnt | error-stmnt | try-catch-stmnt | spawn-stmnt | join-stmnt
| defer-stmnt | errdefer-stmnt | yield-stmnt | become-stmnt | try-store-stmnt | expr-stmnt`. `var-decl` is specified in §3.5; `error-stmnt`,
`try-catch-stmnt` and `try-store-stmnt` in §7; `spawn-stmnt` and `join-stmnt` in §6.8; `defer-stmnt` and `errdefer-stmnt` in §6.9;
`yield-stmnt` in §6.10; `become-stmnt` in §6.11.

**S3.** `expr-stmnt ::= expr STMNT_END`, where `expr` must be one that can actually *do* something:
either a **call** (§5.4 E13 — an ordinary call, a constructor call, or one wrapped in `try`, §7.4),
one of the four increment/decrement forms (`++x`, `--x`, `x++`, `x--`, E1), which are expressions by
grammar but reach statement position only here. Its value, if any, is discarded.

A call standing as a statement that gives a value and **does nothing else** is a compile-time error naming the call:
`x.Len()`, `a.Abs()`, `n.Pow(2)` alone compute a value and throw it away. A call does something where what it reaches -
its arguments, and the bodies of the functions it calls, all the way down - stores into a global or through a
reference, calls an `extern fn` (but the C math library's functions, X8), a function value or an `any`'s method, makes
storage (a text, an array, a temporary given a place - memory the program uses) or a value whose type has a
destructor, spawns or joins, asserts, or ends the program or would on a failed check (`!`, `unreachable`, a slice's
bounds, an array's length). What is left - reading, computing, writing its own locals - is no effect. A call
that may fail is never such an error: a `try` or `!` statement may be written for the failure alone. Nor is one in a
generic's body, where what a call does differs between instances. A call giving nothing (`fn f() { }`) is no such
error either; it is called for what it does.

**S3a.** The increment and decrement forms are **only** statements: `x++`, `x--`, `++x` and `--x` are valid as a
statement's whole expression (here, and as a `for` loop's post clause, S9) and nowhere else - never as an operand,
an argument, an index or an initializer. Their value is therefore never read, so the prefix and postfix forms mean
the same.

Any other expression standing alone as a statement is a compile-time error. `n`, `x == y` and `a + 1`
each compute a value and then throw it away, which is dead code by construction, and far more often a
typo for the assignment (S4) or declaration (D12) that was meant. In particular, a bare name declares
nothing anywhere in the language: a declaration always states a type (`name Type = expr`) or infers one
(`name := expr`), in a function body and a `ctor-body` (§9.1 C2) alike.

### 6.2 Assignment

**S4a.** `=` given a **reference-shaped** (T24) target writes the whole of what the reference **names**, in every
position - a local, a field, an element, a parameter: the store a value place gets (S4d), the old value ended as any
store ends one (O15), and every holder of the same storage sees the new value. A reference that may be null is written
through only where a test says it is not (S8e) - elsewhere it is a compile-time error naming the test, `!` and `~`; a
read-only reference is never written through (T25b). What a reference names is changed by **linking** it, `~` (S4f).
Where the target's type is what a type argument stands for (a generic's `T` given a reference - the slots of
`Vec<Node&>`), the reference is the value the generic's body stores: `=` stores it, `:=` declares it (S4f) and `==`
compares it by identity (E10) - one body means one thing for every `T`.

**S4e (a write to a parameter nothing reads).** A **store** to a parameter or a receiver - assigning it (`p = ...`,
`p += 1`, `p++`), linking a reference one (`p ~ ...`, S4f), or storage a value one holds by value (`p.f = ...`, `p[j] =
...`, a payload, reached following no reference) - that nothing in the body **reads after it** is a compile-time
error: it changes the callee's own copy (D9) that no one sees again, or links a reference no one follows, and the
caller's value is unchanged. Read after it is S9g's, over the function's body: a mention of the name, other than as a
store's own target, later in the order written, or anywhere inside a loop around the store; a mention in deferred code,
a task, a `join`'s clauses or a lambda's capture counts as after every store. A write **through** a reference
parameter (`p = v`, `p.f = 7` where `p` is a `mut T&`) is no store to the name and is kept; a link to what another
reference names (`p ~ q`) keeps every write through `p` after it, and a link to storage the callee gives a value is refused
outright (below). S9g's loop name keeps the read-after rule: once it is linked to storage the body gives a value
(`n ~ T()`, E12c) on every path to a write through it, that write is a store too, lost unless something reads it after. To change what the caller passed, write its fields through a `mut` reference,
or return the new value.

A reference parameter or receiver linked to **storage the callee gives a value** - a link `p ~ x` where `x`
is a value, not a reference, so the storage is built where it is given (E12c): a constructor call, a literal, a call
returning a value, a copy - is a compile-time error **whatever reads it after**: the caller still sees what it passed,
and the callee goes on with a value no one else sees (`if not ok: p ~ S("fallback")` before a read of `p`, or `p ~
S(); p.xs.Push(1)`). A link to storage that **exists** - another reference (`p ~ q`), a field reached through one
(`p ~ p.next!`), a call returning a reference - is a cursor and stays allowed. Write the fields through the reference
(`p.f = ...`), return the new value, or give the scratch value a local of its own (`t := S(...)`). S9g's loop names
keep the rule above (a loop name is the body's own local).

**S4f (linking a reference: `~` and `:~`).** `r ~ x` makes the reference place `r` (a local, a parameter, a field or an
element of reference type) **link** to `x`: where `x` is a reference, to what it names (never to `x` itself - there are
no references to references); where `x` is a place holding a value (a variable, a field, an element), to that place. A
`?&` place is unlinked with `r ~ null`. `r :~ x` declares the local `r` linked to `x` the same way: its type is `x`'s
where `x` is a reference, else a reference to `x`'s type, writable where `x` may be written (a local, a `mut` global,
what a writable reference names, a field of one of these), read-only otherwise. Dereferencing stays implicit: reading
`r`, a field `r.f` or a method call reads what `r` names, and there is no unary `&` or `*`.

```
link-stmnt ::= lvalue "~" expr STMNT_END
link-decl  ::= IDENT ":~" expr STMNT_END
```

A **new value** - a literal other than `null`, a constructor's call, a call giving a value, any value with no storage
of its own (E12c) - after `~` is built where the reference is held, as a declaration's value is (E12c, O6): `n.next ~
Node(2)` links `n.next` to a new node in the scope `n`'s instance lives in. After `:~` it is held as `r := x` would hold
it - in the declaring block, built, freed early and its destructor run as that local's value - and `r` is a writable
reference to it: `r :~ Node(2)` is `n := Node(2)` then `r :~ n`, with `n` unnamed. `~` whose left side holds a value (not a reference) is a compile-time error: `=` stores
into it. The place is evaluated before `x`, as for `=` (S4), and S4e holds for a reference parameter linked.

`:=` (S1) **declares a value**: given a reference to storage that exists - another reference, a field reached through
one, a call giving a reference - it declares a copy of what the reference names, as `:=` of a value place does (a unique
value existing elsewhere a reference to it, T13b, and a generational one, T13d, as for a value place); a reference that
may be null is refused there, as a read through it is (T2c). Several names declared at once (`a, b := ...`, S4b, D8c)
each take its part's type as it is.

**S4.** `assign-stmnt ::= lvalue assign-op expr STMNT_END`, where `lvalue` is a postfix expression
(§5.1 E1) whose outermost form is a variable read, an index (`E16`), or a member access (`E17`) —
anything else on the left of an assignment operator is a compile-time error.

An assignment is evaluated **left to right**: first the target's **place** - the subexpressions of `lvalue` as
written, its base before its index, outermost base first - then `expr`, then the store. So in `a[next()] = next() * 10`
the index is the first call and the value the second, and a value whose evaluation changes what the target's base
refers to stores into the place computed before it. The compile-time evaluator follows the same order (K1). Where the
place is an element reached through `At`/`SetAt` (E31, E31b) the element itself is read and written only after the
value is computed: an index held while it was in range is the program's index when the access runs, so a value that
shrinks the collection makes it an out-of-range index (E16e), unchecked.

**S4d.** A **value** place - one an assignment writes over where it is (T11b), and what a reference names, which `=`
writes through it (S4a) - is written only once the value is built, and a **borrow** (E12c) written in that value of the place itself, or
of storage within it (a field, or an element - any element of an array standing for any other, their indexes not
compared - reached with no reference followed), takes the place's **old value**: what the place held is copied, built
where a temporary in that position would be (O18a), and the borrow names the copy. It applies where the value's
**type** can hold the borrow: where, following fields, elements, payloads, references and type arguments, the assigned
value's type can hold a reference to storage of the borrowed type or of a type it holds in place (a field, a payload, an
element), or of a type sharing its representation (T29a) - a reference to an array standing for any array of its
elements, whatever its length - or a function value (D16c), which can hold anything. It is decided from the types alone - never from what a callee's body
does with its argument - so `x = E.Neg(x)` is the negation of the old `x`, `n = Node(n)` puts the old node behind the
new one, `x = f(x)` copies the old `x` wherever `f`'s result type can hold a reference to `x`'s type whether or not
`f` keeps it, and no assignment makes a value hold the storage it **names**. The copy is what the borrow names
throughout: a callee writing through a writable borrow of it writes the copy, and the place then takes the value. A compound assignment and an increment are the assignments S5 and E31 define them as, so the same
holds for them: `x += E.Lit(2)` through a `Plus` keeping its receiver adds to the old `x`, and so does `x++` through `Inc`
or `Plus`. The same holds for the targets of a parallel assignment (S4c) and of a spawn (P1g). The place is told by the
names written, never by where references lead: storage reached through a reference - `r` a reference to `x` in
`x = E.Neg(r)`, or `q.a` where `q` and `p` name one instance in `p.a = E.Neg(q.a)` - is the program's own, and makes the
cycle it says.

**S5.** `assign-op ::= "=" | "+=" | "-=" | "*=" | "**=" | "/=" | "%=" | "<<=" | ">>="
| "&=" | "|=" | "^="`. Every compound form `X=` is defined as `lvalue = lvalue X expr`, using the
corresponding binary operator (§5.2) - or the operator method the target's type declares for it (E31) - and its own
operand-type requirements, except that the place is evaluated **once**: `a[next()] += 5` calls `next` once, reads that
element, and stores to it. The result of `lvalue X expr` must fit `lvalue` as any assigned value does (E12): with `b`
a `U8` and `x` an `I32`, `b += x` is an error, since `b + x` is an `I32` (T6b) - `b = U8(b + x)` says what is meant.

**S6.** The target `lvalue` must be assignable: a local (D11) or a parameter (D9) - never a lambda's copy of a
captured value (D16c) - a `mut` global, or a field or element reached through one of these or through a writable
reference (T25b, C3). Assigning to anything else is a compile-time error.

**S7.** The assigned value (for `=`, `expr` directly; for a compound form, the binary operation's
result) must fit (§5.3 E12) the target's declared type.

### 6.3 Conditional and looping statements

**S4b.** `destruct-stmnt ::= target "," target { "," target } ( ":=" | "=" | "~" ) expr STMNT_END`, where `expr` is
a call returning several values (D8c) and there is exactly one `target` per result. With `:=` each target
is a plain name, declared as by D15 from its result; with `=` each is an lvalue, assigned as by S4 (a reference target
written through, S4a); with `~` each reference target is linked to its result (S4f) and each value target assigned as
by `=` - one statement for a call giving a reference and a value. A
target written `_` discards its result. The call is evaluated once, before any target is written.

**S4c.** The value side may instead be a list of one value per target, `target "," target ... ( ":=" | "=" | "~" ) expr
"," expr { "," expr }`. With `=` or `~` (S4b's), **every value is evaluated, left to right, before any target is written**, so
`a, b = b, a` swaps and `x, y = y, x + y` steps a pair; each target is then assigned as by S4, in order - its place
evaluated, then the value it was given stored there. So every value comes before every target's place, and within that
the order is left to right, as S4's is; a destructuring (S4b) composes the same way, its one call first. A target
`x[i]` on a type declaring `SetAt` (E31) is stored through it as S4 alone does - its index evaluated where the target's
place is, then `x.SetAt(i, value)` - so `ps[i], ps[j] = ps[j], ps[i]` swaps two elements of a `Vec`. A value with
no storage of its own (§5.3 E12c) going into a reference target is built, when it is evaluated, where that target's
referent lives - where S4 alone would build it: the program's scope for a global, or a field reached from one (O1b),
so `G.next, k = Node(i), i` is `G.next = Node(i)` beside `k = i`. Each value is the target's own as S4 alone makes it -
a copy where the target owns its parts (QCE), by the declared Copy (E31d), made when the values are, before any store;
a unique one only fresh or handed on (T13b). With `:=` each name is declared from its value as by D15, in order, as
`x := v` alone declares it: `m, n := g, g` gives each its own copy (a unique value existing elsewhere a reference). Any other count of values is a compile-time error. The list is not a
value of its own - there is no tuple type - and exists only in this statement.

**S8.** `if-stmnt ::= "if" expr body [ "else" ( if-stmnt | body ) ]` (`body`, S1b: a block, or `:` and one simple
statement). `expr` must be `Bool`
(E7/E9/E10 all produce `Bool`; any other type is a compile-time error). An `else` clause is
optional; chaining `else if` is exactly the recursive `"else" if-stmnt` alternative. Both branches are
checked, except where the build decides the condition (S8b; for the top-level form, see B9), or, in an
instance (§12.7 G29), a by-value array parameter's length does (G30).

**S8a.** A condition that is **fixed on every build** decides nothing, so one of its branches is dead code: a
condition that can be evaluated at compile time (K1) — however it is computed, calls included, and reading only locals
whose values are **fixed** (S8c) and lengths known while compiling (T7c) — and reads **no** build constant (B10) - a
default for one (B10c) included - and no length an instance gives a by-value array parameter (§12.7 G30), directly or
through anything it evaluates, is a compile-time error. A local's length is read once its function's storage is settled
(T7d): a condition a local's first, optimistic length would fix, and its settled run-time length does not, is no
error. (To check a fixed value, `assert` it; an
`assert` is not an `if`.) A **comparison of two literals** - `==`, `!=`, `<`, `<=`, `>`, `>=` between two `Bool`,
number (a negated one included), character or text literals (`null is null` is E10c's) - gives one answer on every
build, so it is a compile-time error wherever it is written: an `if`'s or a loop's condition, an `assert`, a
top-level condition (B9), any expression; the message names the answer, `true` or `false`, to write instead. A lone
`true` or `false` as a top-level condition switches a branch on or off and is no error; one reading a named or build
constant is never this rule's, however it folds (`Debug == false`). (the user's call, 2026-11-16: "true is never
false".) In scripting mode (B3g), the prompt and the notebook an S8a error is a warning, and the program runs.

**S8c.** A local is **fixed** when it is a plain scalar (a numeric type, `Bool`, `U8`, or an enum without
payloads) declared with an initializer, and nothing anywhere in its function writes it afterwards — no
assignment, `++`/`--`, atomic operation or spawn target names it. Such a local holds its initializer's value
wherever it can be read, so a condition reading it reads that value. A parameter is never fixed.

**S8d (narrowing).** A condition says things of the **paths** it tests - a local or a parameter, and a **field path** of
one: the local followed by one or more field reads, `x.f`, `x.f.g` (each step a field; a call, an index or a slice
anywhere in it makes it no path, and a weak field, T2d, is none): `e == Shape.Circle` (a case
written, E32, `e` on either side) that `e` holds that case; `p is not null` that `p` is not null (S8e); an error
value compared with a word, a type or a set what of its set it holds (R11b, T20). `e != Shape.Circle` and `p is null`
say the same where the condition is false; `not` turns a condition round; `a and b` says what both say where it holds, `a or b` what both
say where it fails; parentheses change nothing; anything else says nothing. One walk reads every condition for all
three, so they hold in the same places. What a condition says holds:
- in the block of an `if` whose condition it is, and where it fails in the `else` (an `else if` included);
- after `if c { ... }` with no `else` whose block never reaches what follows it - it leaves (D10a: `if n == null:
  return 0`), or a `break` or `continue` takes it out of a loop around it - where `c` fails, to the end of the block
  the `if` stands in;
- after `assert c`, where it holds;
- in the right operand of `a and b` where `a` holds, and of `a or b` where `a` fails - so in a condition built of
  them, and in the block of an `if` or the body of a loop whose condition that is;
- in the first value of `x if c else y` where `c` holds, the second where it fails;
- in a loop's body when it is its condition (`for e == Tree.Node { }`, the three-clause form's condition), and in its
  post clause where the body assigns the local nowhere;
- after a loop whose condition it is and which holds no `break`, where it fails (`for p is null { p = next() }`): it is
  left only by that condition failing;
- and, for null alone, after a statement assigning the path a value never null (`p = Node(1)`, `s.head = Node(1)`, S8e).
It holds from there until a statement assigns the path or a path it starts with (an assignment, a compound one, an
increment, a target - `p ~ p.next` reading `p.next` before the store; `x = y` and `x.f = y` both end what `x.f.g` was
known to be, `x.f.g.v = 3` does not), and so inside a loop only up to where the loop assigns it; never inside a lambda
written there. Deferred code (S19, S19e) runs as its block closes, after the block's later statements: it is checked
under a narrowing only where no statement after it in its block assigns the path, and never under a field path's.

A field path's narrowing ends besides at **any call** after its test - of a function, a method, an operator's method
(E31), a constructor, a function value, a spawned call (P1) - and at a `yield` (S20), since what is called may write
the field through another reference; reading through a writable or a read-only reference changes nothing. A call's
arguments are evaluated before it is made, so they are read under the narrowing (`if r.Ty is not null { use(r.Ty) }`); a
call in a condition after the test (`x.f is not null and ready(x)`) leaves nothing said of `x.f` past it; a call in an
`if`'s block is none in its `else`. Inside a loop, a field path narrowed before the loop is known only where nothing
in the loop - its condition, body and post clause - calls: else a read of it there is a compile-time error, the loop's
calls coming before its next turn's reads (test it inside the loop, or read it into a local before). A `!` after a
narrowed field path (`s.head!.v`, E35) reads it at its declared type and unwraps it, unneeded but no error.

Where `e` is known to hold a case, `e.r` reads the payload field `r`. Where the case's payload is one type written whole
(T17a, `Round Circle`), `e` is that payload there: `e.r`, `e.Area()`, and `e` passed on is the `Circle`. The payload's
fields are read once, where the narrowing begins: what `e` is known to hold does not change after, and they are read
there, never written - a store into `e.r` (or through it, `e.c.r`, or into a payload written whole), and lending one
of them writably (`e.Grow()` with a `mut` receiver, `e.c` or `e` given to a `mut T&` parameter), is a compile-time
error naming the whole-value assignment and a match's binding, a copy of its own. A field of a case the local is not known to hold is no member of an enum,
and a compile-time error.

**S8e (null narrowing).** A local, a parameter or a field path of one (S8d) holding a `T?&` known not to be null
(S8d) reads as a `T&` (T2c) - an
`Array<T>?&` as an `Array<T>&`, a `fn?&(...)` as a `fn&(...)` (T21);
besides the tests S8d reads, a statement assigning it a value never null (`p = Node(1)`) makes it known not to be null
from there. A written target is of its declared type: `s.head = null` stores a null, as `p = null` does.

**S8b.** A condition the **build decides** — one S8a describes, except that it does read a build constant —
makes the `if` conditional compilation, exactly as at the top level (B9): only the branch it chooses is
parsed and checked, and the others are skipped by matching braces, so they may use names, types and syntax
that exist only where they would be chosen. The branch chosen behaves as a block in its place (a scope, as
the `if`'s own block was); when none is chosen the `if` is nothing. A condition reading a local that is not
fixed (S8c) or a parameter, or one that cannot be evaluated at compile time (K1), is an ordinary runtime
condition, and both branches are checked. In an
`else if` chain each link is judged on its own: a decided link that follows a runtime one becomes that
one's `else` block, or no `else`. A condition the implementation cannot evaluate from its tokens alone is
decided as B9c describes, by checking the program without it and evaluating it; that is not observable,
except that a function one of whose branches is still being decided is not evaluated until it is.

**S9.** A `for` statement has four forms, all using the one keyword:

```
for-stmnt ::= "for" body                                    (forever)
            | "for" expr body                               (while expr holds)
            | "for" for-init "," expr "," simple-stmnt body (three clauses)
            | "for" IDEN [ "," IDEN ] "in" expr body         (S9a)
            | "for" IDEN [ "," IDEN ] "in" "try" expr body { catch-clause }   (S9e)
            | "for" IDEN [ "," IDEN ] "in" range-expr body   (S9b)
            | "comptime" "for" IDEN [ "," IDEN ] "in" ( expr | range-expr ) body   (unrolled while compiling, K3a)
```

A `body` is a block or a one-line body (S1b): `for x in xs: total += x`.

The first runs its body until something leaves it (`break`, `return`, an error, S11). The second evaluates
`expr` (which must be `Bool`) before each iteration and stops when it is false. In the three-clause form,
`for-init` has the same shape as a variable declaration (§3 D11) but without a trailing `STMNT_END` — it is
followed by `,` instead. The declared variable is scoped to the loop (its own init, condition,
post-expression, and body all see it, nothing outside the loop does) and is always mutable. The condition
must be `Bool`. The post clause is `simple-stmnt ::= lvalue assign-op expr | expr`, written without a
`STMNT_END`: an assignment (S4, so `c = c.next` advances a loop), or an expression that may stand as a
statement under S3 — so `i + 1`, which computes a value and discards it, is a compile-time error here as
anywhere else. The loop runs: evaluate init once; while condition is true, run body, then run the post
clause, then re-check condition.

The condition of the second and third forms is evaluated **in the turn it decides**: as the first thing in the body's
block (O2), so what it builds - a temporary, an element `At` hands back - is that turn's and is reclaimed when the turn's
block closes, a destructor-bearing one destructed then (O16), the last evaluation's when the loop leaves. It sees no
name the body declares. A `do` loop's condition likewise (S10). The post clause runs in a block of its own, each time,
so what it builds is reclaimed as it ends - an assigned value lives where its target does (O18a). (Evaluated in the
block around the loop, every evaluation's storage stayed while the loop ran.)

**S9a (`for ... in`).** `for x in e` runs its body once for each value `e` yields, with `x` a new local
holding it; `for i, x in e` also declares `i`, an `I64` counting iterations from `0`. The names are
scoped to the body. `e` is evaluated once, before the first iteration, and must be one of:

- an **array**, of any shape (T11, including a slice and a declared array type): `x` is each element in order, its
  **value** - exactly what the array holds there. A number, an enum, a function value, a struct or a row (an array
  element, in place or not, T7c) held by value is **copied**: `x` is a **snapshot** of the element as it was when the
  turn began, so assigning `x`, or `x.f`/`x[j]`, changes only the copy, and the slot is written through the index form,
  `a[i] = ...`, `a[i].f = ...`. A **reference** element gives the reference: a write through it (`x.f = 7` for an
  `Array<P&>`) reaches what it names. A reference held inside a by-value element keeps its meaning too - `x.ref.f = 7`
  writes the referent, which may be this very slot or another of the array; the array then changes, and `x`, a
  snapshot, still holds what the slot held when the turn began (reading the element in place instead of copying it is
  the compiler's optimization where nothing in the body can write the slot, never a change of meaning). This holds
  however the array is reached - an array value, `ViewMut()`, a `mut` parameter, a slice. An element of a unique type
  (T13b), never copied, is named where the array holds it by a **read-only** reference - its value, borrowed; a call
  changing it is written `a[i].M()`.
  The array is borrowed for the loop (E12c), never copied, so its length is read once per iteration from
  the same storage.
- an **`Iterator<T>`** (T35b): a value whose type satisfies the built-in trait - or whose type declares the private
  `next` (M6b) of its shape, in that type's own module.
  Each iteration calls `Next()`; `Exhausted` ends the loop - the loop takes it itself, so it needs no `try` - and
  `x` is the value otherwise. The loop holds its own
  copy of `e` (so a by-value iterator written as a variable is not advanced by the loop; a reference one
  is). The element type of a generic iterator is its instantiated `Next()`'s.
- a value **stored in runs** (S9f): one whose type has `RunFrom(at I64) Array<T>& ? Exhausted` and no `Next()` of its
  own. The loop asks for the run at position `0`, walks it as an array (a counted loop over the slice, `x` each
  element as an array's walk gives it, its value), then asks for the run where that one ended, and so on until `RunFrom` fails with `Exhausted`,
  which the loop takes itself; `i` counts across runs. The collection is borrowed (E12c), never copied, and each run
  is asked for when the last is done - so an element added at the end while the loop runs is walked too. `break`
  leaves the whole loop. A type with `RunFrom` and `Iter()` must give the same elements in the same order by both; the
  loop uses `RunFrom` (a `List` has both, S9f) - except under `try` (S9e), where it uses `Iter()`.
- an **indexable** value (S9d): one whose type has a one-index `At(i I64) T` and `Len() I64` (E31) and neither a `Next()`, an
  `Iter()` nor a `RunFrom` of its own - each of which says how the type wants to be walked (a `List` has them all,
  and is walked run by run). The `Iter()` that `Indexable<T>` supplies as a default (T35b) is not the type's own. It is walked as an array is: a
  counted loop over positions `0` to `Len() - 1`, `x` each `At(i)`, `Len()` read every iteration, the collection
  borrowed (E12c), never copied. The loop calls `At`, `for x in try c` included (S9e) - but where the element is unique
  (T13b) and the type declares a one-index `Ref(i)` giving a reference to it and failing with nothing (a Vec's), `x` is a
  read-only reference to each element, through `Ref(i)`, At giving copies.
- an **iterable** (S9c): a value with no `Next()` of its own and a method `Iter()`, taking no arguments, whose
  result is an iterator. The loop walks `e.Iter()`. An iterable keeps no position — every loop, nested or
  repeated, gets a fresh iterator — which is why a collection is an iterable rather than an iterator itself.
  Where the values `Iter()` gives (by value, not references) **hold writable references** (T25c), a walk of a
  collection reached read-only may not hand out copies of them, so the loop walks as an array's walk does: where `e`
  is reached writably (a `mut` reference not read out of a read-only copy, or a value whose place may be written) and
  its type has `IterMut()`, the loop walks `e.IterMut()` - `x` each value, writable; otherwise, where its type has
  `IterRef()`, whose `Next()` gives a read-only reference to each value, the loop walks `e.IterRef()` and `x` is the
  value that reference names - a **read-only copy** (T25c; a unique one named where it is, read-only, as S9a's array
  element). A type with neither walks `Iter()`. A `Map` has both (T35b).

Each method the loop calls - `Next`, `Iter`, `RunFrom`, `At`, `Len` - may be the type's private spelling, which only
a loop in its own module calls (M6b). Anything else after `in` is a compile-time error. `break` and `continue` (S11)
apply as in every loop; `continue` moves to the next value.

**S9g (a write to a loop's name nothing reads).** A `for ... in` loop's names (`x`, and `i` in `for i, x`) have
exactly the type the walk gives (S9a, S9b): the element's value - a reference where the element is one. A **store** to
one of them - assigning it (`x = ...`, `x += 1`, `x++`), or storage it holds by value (`x.f = ...`, `x[j] = ...`,
a payload, reached following no reference) - that nothing in the turn **reads after it** is a compile-time
error: it changes a copy no one sees again, or links a reference no one follows. Read after it means a mention of
the name, other than as a store's own target, that comes later in the body in the order written - a copy, a borrow, a
call's argument or receiver, a comparison - or anywhere inside a loop of the body around the store; a mention in
deferred code (D14), a task (P1), a `join`'s clauses or a lambda's capture (D16c) counts as after every store. It is
decided from the text alone: a mention later in another branch counts, and so one later on no path the store is on
keeps it legal. A write **through** a reference (`x.f = 7` where `x` is a `P&`, `x.ref.f = 7` where `x` holds one)
is no store to the name and is always kept. A comprehension (E27) writes no statements, so has none. The fix is the
index form, `for i, x in a: a[i] = ...` or `a[i].f = ...`, or a local declared outside the loop for a value to keep.

**S9e (`for ... in try`).** `for x in try e block { catch-clause }`. A loop calls methods by itself - `e` when it is
a call, `Iter()`, `Next()`, `At()` - and any of them may declare errors. `try` here, as anywhere (R8), turns no check
on: the loop calls a type's `At` as written. Such a loop is written with `try` after
`in`, which covers exactly those calls (a call written in the body takes its own `try`); one whose own calls cannot
fail may not be written with it, and one whose own calls can fail must be. `Exhausted` from `Next()` is not such a
failure: it ends the loop, as in S9a, and is never a clause's to name. `Next()` may declare other errors beside it -
the iterator then does not satisfy `Iterator<T>`, whose `Next` fails only with `Exhausted`, and needs only its shape
and a writable receiver. An error from one of these calls **ends the loop**: the first clause naming it runs its block, and control
continues after the loop; an error no clause names propagates, as from any `try`. A clause runs once the loop has
ended, so a `break` or `continue` directly in one is a compile-time error.

A **comprehension** (E27) makes the same calls and has no clauses of its own: one whose own calls can fail is
written under `try` - `try Array<I32>[f(x) for x in lines] catch default Array<I32>[]` - which covers those calls and every
fallible call in it (R8), `Exhausted` aside, which ends the walk. An error from them abandons the array being built.

**S9b (`range`).** After a `for`'s `in` (and nowhere else), `range-expr ::= "range" expr [ "," expr [ "," expr ] ]`
(no parentheses) names a sequence of integers. One argument is its **end**, with start `0`; two are its
**start** and **end**; three are **start**, **end** and **step** (default `1`). All are integers; the first
argument that is not a literal gives the type of the range, of the loop's value and of its counter `i`, and
literals adapt to it (T6); literals alone give the widest of their own types (T6a), so `for i in range 10` counts in
`I64`, and `range I32(10)` in `I32`. Each is evaluated once, in the order written, before the first iteration.

The values run **upward** from start, **included**, to end, **excluded**, `step` apart. A range only counts
upward: when start is not below end, or the step is not positive, the loop runs no times.

```
range 5             0 1 2 3 4
range 7, 10         7 8 9
range 0, 10, 3      0 3 6 9
range 4, 0          (nothing)
```

A step that is a literal zero or negative is a compile-time error. The number of values is fixed before
the first iteration, so the loop costs what the three-clause form does.
`range` is a keyword (L9).

**S10.** `do-stmnt ::= "do" body "for" expr STMNT_END` (a one-line body, S1b, has its `for` on its line). Runs body once unconditionally, then
repeats: evaluate `expr` (must be `Bool`); if true, run body again and repeat; if false, stop. The
loop always executes its body at least once. `expr` is evaluated in the turn it decides, as a `for` loop's condition
is (S9): what it builds is reclaimed with that turn.

**S11.** `break-stmnt ::= "break" STMNT_END` and `continue-stmnt ::= "continue" STMNT_END`. Both are bare
statements taking no operand, and both are valid **only inside a loop body** (S9, S9a, S10) — writing either
anywhere else is a compile-time error. Each applies to the **innermost** enclosing loop; there are no loop
labels and no way to target an outer one.

`break` leaves the loop immediately, without re-evaluating the condition or, in a `for`, the
post-expression. `continue` ends the current iteration: in a `for` it jumps to the post-expression and then
the condition, so the loop still advances; in a `do` it jumps to the condition.

**S11a.** Both close every block scope (§8 O2) they leave, innermost first — the loop body's own included,
and any block nested inside it that the statement sits within. A value allocated in the abandoned part of
the iteration is therefore reclaimed, and any destructor registered there runs, exactly as it would have
at the closing brace. This is the same unwinding `return` performs (O2a); the difference is only where
control lands afterwards. If one of the scopes being left is a `join` block, its tasks are waited for
before it is reclaimed (§6.8 P1b) — a `join` is not a loop and is never what a `break` targets, but it can
lie between the statement and the loop it does target. Each block left runs its deferred code (§6.9 S19)
before its scope closes.

Note that `continue` closes the loop body's scope and the next iteration opens it again. That is what makes
a loop that allocates and sometimes `continue`s cost no more than one that never does.

### 6.4 `match`

**S12.** `match-stmnt ::= "match" expr "{" { case-clause } "}"`, where:

```
case-clause    ::= "case" case-alt { sep case-alt } [ "if" expr ] case-body
case-alt       ::= pattern | struct-pattern | array-pattern | type-case | "_" | binary
type-case      ::= alias-chain IDEN [ type-args ] ( IDEN | "_" )       (T34)
case-body      ::= block | ":" line-stmnt
pattern        ::= alias-chain IDEN "." IDEN [ "(" list(item) ")" ]
item           ::= sub-pattern | IDEN "=" sub-pattern                    (S13b, S13i)
sub-pattern    ::= IDEN | pattern | struct-pattern | array-pattern | literal | "-" ( INT_LIT | FLOAT_LIT )
struct-pattern ::= alias-chain IDEN "(" [ list(item) ] ")"               (S13i)
array-pattern  ::= [ made-type ] "[" [ list(array-item) ] "]"           (S13h)
array-item     ::= sub-pattern | "..." [ IDEN ]
```

A `case-alt` is a `pattern` when everything before its last name names a known type and the whole of it parses as
one, followed by `,`, `if`, `{`, `:` or its line's end - a path naming a struct type followed by its parentheses being a
`struct-pattern` (S13i), never a constructor's call; a path followed on its line by a name is a `type-case`, taken
on an `any` of a closed trait (T34); `_` alone takes every value (S13f), so an unguarded `case _` is the match's
catch-all; anything else is a value, a `binary` expression (E1) - so the `if` of a guard is never read as a conditional
(E28). Alternatives follow the listing rule (L18a): `,` between two on one line, the line break between lines - a
clause's header runs on to its guard, `{` or `:`, so a line ending in an alternative is followed by the next. In a match
statement a `case-body` is a block or, after a `:`, one simple statement as a one-line body is (S1b) - the block
holding it; the statement begins on the `:`'s line and ends where L18 ends a statement or at the next clause.

**S12b (a match used as a value).** `match-expr ::= "match" expr "{" { value-clause } "}"` in expression position (E1),
where

```
value-clause   ::= "case" case-alt { sep case-alt } [ "if" expr ] ":" ( expr | leave-stmnt )
leave-stmnt    ::= return-stmnt | error-stmnt | "break" | "continue"
```

evaluates to the value of the clause that is selected. Each clause either gives its value, `case P: v` - the
expression begins on the `:`'s line and runs on as a statement does (a line ending in an operator continues it), to
its end or to the next clause - or leaves, one statement after the `:`: `return`, `error`, `break` or `continue`.
`case P: unreachable` and `case P: os.Exit(2)` give a value (S16e, D8e), one that never arrives. A clause written with a
block gives no value and is a compile-time error naming `case P: v`. The match must give a value whatever the matched
value is: over an enum or a `Bool` it is exhaustive by S13a or has an unguarded `case _`; over any other type it has an
unguarded `case _` (S13f). Every value has one type: the first value that is not a literal,
written text or `null`, to which those adapt as in `a if c else b` (E28) - a conditional or match of numeric literals
counting as a literal (E4a), so `case Activation.Relu: 1.0 if x > 0.0 else 0.0` beside an `F32` value is an `F32` -
values that are all numeric literals (or such) take the widest, values that are all written text are a `String` (T29c),
and values that are all array literals of one element type are an array of it whatever their lengths (`case 1:
Array<I64>[1, 2, 3]` beside `case _: Array<I64>[4, 5]` is an `Array<I64>`), as in `a if c else b`; a match whose only value is its
`case _`'s has that value's type (`match x { case _: I8(x) }` is an `I8`). Each value then fits the match's target on
its own (E12), a value built in it - text, a constructor call - built where the match's value lands. A match used as a
value declares its type for `:=` (D15), as a conditional does. Over a type variable
(G13) the selected arm's value is the match's.

```
area F64 = match s {
    case Shape.Circle(r): 3.14 * r * r
    case Shape.Rect(w, h): w * h
}
```

**S13.** `match`'s own `expr` is evaluated **once**, before any clause. The clauses are tried in source order: a
clause is selected when one of its alternatives matches (S13c) and its guard, if any, is true (S13e); its body runs,
and no other clause does. If none is selected a match statement does nothing - a match over an enum must be exhaustive (S13a), and over any other type no
exhaustiveness is asked. A null **reference to an enum** (T17d) holds no case, so no pattern matches it - a `null`
value alternative or an unguarded `case _` does; where neither is written, a match whose clauses cover every value (S13a) -
used as a value, or as a statement - aborts as `unreachable` does (S16d), having no clause to run: what such a match
lets through cannot happen otherwise, and a statement match every clause of which leaves leaves (D10a), so it may not
fall through instead. A **value** alternative matches when `matched == value` (E10), so a type's declared `Eq`
decides it (E10a); it must have the matched value's type (T27), a literal or a literal-only expression (E4a) adapting to it (T6) as it would beside it in
`==`, written text adapting to text (T29c) and `null` to a reference (T2a).

**S13a.** A `match` whose matched value is an **enum type** must cover every one of that type's cases, or
carry an unguarded `case _`. This is the only type for which exhaustiveness is checked, and the reason is that
it is the only one whose set of alternatives is both closed and written down: an enum type's cases come
from one declaration the compiler reads. An integer's "cases" are not usefully enumerable, so it does not admit the
question. Making `match` exhaustive here is most
of the point of declaring an enum — adding a case tells you every place that now has to handle it — and
`case _` is the opt-out. The clauses without a guard **cover** an enum case together: one pattern `Type.Case` with no
payload list, or one whose every position is a name or `_`, covers it alone; patterns with literals or nested cases
in the payload cover it when, position by position, they leave no value out - `Service(true)` and `Service(false)`
for a `Bool` field, `Paint(Color.Red, n)` and `Paint(Color.Green, _)` for an enum field with those two cases. A
guard may let a value through to the next clause, so a guarded clause covers nothing; a literal of any type other
than `Bool` never completes a position (its values cannot be listed). A `case _` with no guard covers every case
(S13f). A `match` over a `Bool` is exhaustive in the same
sense when `true` and `false` are both covered - not required of a statement, but it is what lets one used as a value
(S12b) do without a `case _`. A `match` on an **error value** (T20) is checked the same way: its cases' items are words, error types,
named sets and `null`, and they must cover every error it can be and `null` where it can be null; `case null` where it
cannot be is a compile-time error.

**S13b (patterns).** A pattern names a case of the enum at its position: `Type.Case` matches that case whatever its
payload holds, and `Type.Case(p, ...)` matches it when each position of its payload matches, in declaration order,
naming every field. A payload's fields may also be matched **by name**, `name = p`, as a call's arguments may be given
(E14b): `case Shape.Rect(h = 0)`, `case Shape.Rect(w, h = 0)`. Items by position come first, in declaration order, then
items by name in any order; with an item by name the fields no item names are ignored (each a `_`), while a pattern of
positions only names every field. A field given by position and again by name, a field named twice, an item by
position after one by name, and a name the case's payload has no field of (the nearest named) are compile-time
errors. A case carrying one whole type (T17a, `Round Circle`) has one position and no field names: its value is
matched by a pattern of that type in the position - `case Shape.Round(Circle(r))` (S13i). A position, or what an item
by name matches, is one of:
- a **name**: a fresh local bound to a copy of that field, visible to the clause's guard and body only, and
  assignable as any local is (D11) - an identifier there is always a binding, never a value read, so the form never
  means "compare against a variable". Its storage is the clause's, as a local of the clause body is - unless a borrow of it
  is kept past the clause: then the copy is made where it is kept, a new one each time it binds (O28). A field of a unique type (T13b), never copied, is bound as a reference to it where the payload
  holds it - writable where the matched place may be written;
- `_`: the field, ignored;
- a nested **pattern**, naming a case of the enum that field holds (S13d);
- a **literal** (or a negated number), compared with that field by `==` as a value alternative is (S13d).

A case that matched has the case it names, so its payload is read only where its tag has been tested - which is what
makes reading it sound. A binding of a reference lives where the payload does (T17c) - exactly in the matched
reference's scope for an enum held by reference, so a tree is walked, passed on and built beside recursively. The
payload of an enum value a by-value parameter holds lives where that parameter's scope variable says (O4b), and a
binding read out of it is built into there. A position holding any other expression is a value compared with its
field by `==`: `case Shape.Circle(r + 1)`. A path may name a generic enum's instance with its arguments
(`case Opt<I64>.Some(x)`), which must be the matched value's (G6b). A call of a path naming neither a case nor a struct
(S13i) is a value alternative, compared with the value the call builds.

**S13c (several alternatives).** `case A, B, ...` is selected when any one alternative matches, tried in order;
`case 1, 2, 3`, `case Shape.Circle, Shape.Square`. Alternatives that bind names all bind **the same names, each
with the same type**, so the guard and the body read one set of locals whichever alternative matched -
`case Shape.Circle(n), Shape.Square(n) { use(n) }`; a name one alternative binds and another does not is a
compile-time error. A reference bound by several alternatives **meets** them: it is writable only when every
alternative's is (T25b), and lives where they all do - where they differ, where it lives is not known (§8 O12), so it
may be read but not stored anywhere that asks for an exact scope or outlives one of them. Each alternative counts for
S13a on its own.

**S13d (nested patterns and literals).** A position of a payload holding an enum may hold a pattern of that enum,
to any depth: `case Wrap.Two(Shape.Rect(w, h), Shape.Dot)`. A position may hold a literal, compared with the field by
`==`: `case Msg.Text("quit")` compares text through `String`'s `Eq`; `case Slot.Held(null)` matches a null reference,
which `==` holds equal only to `null`. A position holding a **reference to an enum** (T17d) may hold a pattern too,
read through the reference - `case Expr.Add(Expr.Lit(a), Expr.Lit(b))` - and a null reference matches no pattern there
(`null` matches it). Any other reference field is matched by a name, `_`, `null` or a literal its type's `==` compares.
Nested patterns and literals are refutable, so a clause holding one covers nothing for S13a.

**S13e (guards).** `case P if cond` - once an alternative has matched and its names are bound, `cond` (a `Bool`
expression, which may read them) is evaluated; when it is false the match goes on to the next clause, as though the
pattern had not matched. A guard is evaluated only for a clause whose pattern matched, at most once per match. A
guarded clause covers nothing for S13a. What a guard says holds in its clause's body or value, as an `if`'s condition
does in its block (S8d, S8e): `case Wrap.One(s) if s == Shape.Circle: s.r` reads the payload of the bound `s`, and
`case _ if p is not null: p.v` reads through `p` - the same narrowing walk, so `and`, `or` and `not` combine as they do
there. A type match (G13) takes no guard: its arm is chosen while compiling.

**S13g (cases with no values).** A case whose payload holds a value of an enum declaring no case (T18) - by value, or
by a reference never null - is never the value matched: S13a asks no clause for it, a nested position counts it as
covered, and a match over a type all of whose cases are such needs no clause at all. std/chan's `Ready` of a Select
given two cases has four, the last two carrying such a value, so a match of two clauses is exhaustive.

**S13h (array patterns).** `case ["test", file, ...words]` matches an array element by element. With no type before
its `[` it takes the matched value's (as a literal takes the type expected, E19); a type written before the `[` is
written as a literal making the matched value writes it (E19) - `Array<I64>[...]`,
`Array<String&>[...]`, `Vec<I64>[...]` for a `Vec` - or, for a declared array type such as `String`, as the array it is
declared over (`Array<Char>[...]`); its element type is the matched value's (a compile-time error otherwise). Each item is a `sub-pattern` matched against one
element, as a payload's position is (S13b): a literal compares the element by `==`, a name binds a copy of it - always a
fresh name, never a local's value read, so comparing with a local is a guard (`case Array<I64>[x] if x == want`), and a name
already in scope is D3a's error - `_` ignores it, and a nested pattern matches it. One item may be `...name`: the
elements the other items do not name, bound as a **view** of the matched array's storage - a slice of it (E16a), with
its permission - or a bare `...`, binding nothing. Items before it match from the start, items after it from the end:
`case Array<I64>[first, ..., last]`. With no `...` the array has exactly as many elements as items; with one, at least as many
as the other items. The **length is tested first**, so no element is read outside the array, then the items in order.
What is matched is an array - text too, its elements `Char`s (`case Array<Char>['-', '-', ...name]` on a `String`, the rest a
`String`) - or a value of a type declaring `At` and `Len` (E31, a `Vec`), whose elements are its `At`'s copies and whose
named rest is its `Slice` (a bare `...` where it declares none; a named one is then a compile-time error naming the
array to match instead). An array pattern stands at a case's top or in a payload position: `case
Cmd.Run(Array<String&>["ls", ...args])`. Its lengths are what S13a covers: for exhaustiveness the length is the array's
constructor, so `case Array<I64>[]` and `case Array<I64>[first, ...rest]` cover every array of `I64`, and `case Array<String&>[]`, `case
Array<String&>[only]` and `case Array<String&>[first, ...rest, last]` every array of text; a match used as a value (S12b) that leaves a
length to no case is a compile-time error naming it ("an array of 1 element", "3 elements or more"). A `...` anywhere but
among an array pattern's items is a compile-time error. An alternative written as an array literal after a path that
names no type (`case table[k]`) is a value compared by `==` (S13).

**S13i (struct patterns).** `case Point(x = 0, y)` matches a struct value by its **fields**: in a pattern a struct
type's parentheses list fields, never its constructor's parameters, and no constructor runs - the pattern reads the
value as it is. A struct is built by a constructor whose parameters need not be its fields (C2), so the order of its
fields was never part of what it promises; a struct pattern therefore names every field it matches, and has no item by
position. Each item is
- `name = p`: the field `name` matched by `p`, as a payload's position is (S13b) - a literal compares it by `==`, a
  name binds a copy of it (always a fresh name: a local's value is compared by a guard, and a name already in scope is
  D3a's error), `_` ignores it, a nested pattern matches it (a case of the enum it holds, a struct pattern, an array
  pattern: `case Line(start = Point(x = 0, y = 0))`), and any other expression is a value compared by `==`;
- a bare `name`: `name = name`, the field bound to a fresh local of its own name.

Fields no item names are ignored. A field may be named only where it may be read (M6a): a public field anywhere, a
private one in its struct's module. An item naming no field the struct has (the nearest readable one named - so
`case Point(a, b)` says that a struct pattern names fields), a field private to another module, a field named twice,
and an item by position (a literal, `_` or a pattern with no name before it) are compile-time errors. The type named is
the matched value's (a compile-time error otherwise); a generic struct is named bare and is the matched value's
instance (`case Box(v = 3)` against a `Box<I64>`), as a generic enum's case is (G6b), or written with its arguments,
which must then be the matched value's. A struct the matched value holds through a reference is read through it, and a
null reference (`T?&`) matches no struct pattern - the reference is tested first, as a null holds no case (S13). A
binding takes the permission of the place it is read from (S13b, T25c), and a field of a unique type (T13b) is bound as
a reference to it. A struct pattern stands at a case's top, in a payload position, as an array pattern's item and as an
item of another struct pattern; it is a pattern only - no declaration takes a value apart (`Point(x, y) := p` is no
statement). For S13a a struct is one constructor whose positions are its fields: a field no item names is a `_`, so a
struct pattern of names and `_` covers every value of its type, and `case Flag(on = true)` with `case Flag(on = false)`
cover every `Flag` - a match used as a value (S12b) over a struct needs no `case _` when its patterns cover it.

**S13f (`case _`).** The alternative `_` matches every value, so it is its case's only alternative. With a guard,
`case _ if cond` is selected when `cond` holds, whatever the value - the multiway test a range or a NaN asks for, the
matched value already being named where it was written:

```
label := match x {
    case 0.0: "zero"
    case _ if x >= 32767.0: "saturated"
    case _ if x != x: "NaN"
    case _: "other"
}
```

With no guard, `case _` is selected by any value that reaches it - the match's catch-all: it covers every value (S13a,
S12b), and a clause after it is never reached, which is a compile-time error. A name at the top of a clause is
always a value compared by `==` (S13) - never a binding, since the matched value is in hand already - so a lone name
that is not declared is an error naming `case _ if ...`, and so is the matched local itself, which would compare a
value with itself (true but for a NaN). A `match` on a by-value array parameter's length in an instance (G30) takes
`case _` too - the arm chosen when no earlier case's value is that instance's length.

**S14.** A `match` may be used on a value of any type that supports `==` (E10) — numeric, `Bool`,
enum, or any struct/array type (compared structurally or by reference identity per E10's own
rule).

### 6.5 `return`

**S15.** `return-stmnt ::= "return" [ expr { "," expr } ] STMNT_END`. If the enclosing function
(§3 D7–D10) declares a `ret-type`, `expr` is required and
must fit (E12) it; if it declares several results (D8c), there is one `expr` per result, each fitting its
own result type, or a single call returning exactly those results. If the enclosing function declares no `ret-type`, `expr` must be absent — a bare
`return` (or falling off the end of the function's block) is the only valid way to end it. A
`return` in a constructor's body is a compile-time error whatever its shape (§9.1 C2b). In a `test` body (outside a
function written inside it) a bare `return` ends the test as **passed** (S16), running the deferred code pending and
closing the scopes on the way out as any `return` does; a test has no result, so a `return` there takes none.

### 6.6 How a test ends, and `unreachable`

**S16.** A test (§10.4) **passes** when its body reaches its end or a `return` (S15). It **fails** when an `assert`
fails (S18), a check the language guarantees fails (S18a), `unreachable` is reached (S16d), a `!` handles a failure
(E35), or an error leaves its body: a `try` in a test body need not catch everything it covers (R8), and an error it
lets through ends the test as failed, its `FAIL` line naming the error - `FAIL - NAME: TypeName.WORD`, the type named
as a `!` names it (E35) - and the error's trace following (S18d). Such an error leaves the test's blocks as an error
leaves a function's: their deferred code, errdefers and destructors run first (S19, S19e, O15), then the `FAIL` line. Each of these is decided at run time, not by where it is
written, so a failed assert inside a helper called from a test fails *that test*. Outside a test a program ends by
returning from `main` (or letting an error escape it, §10 B5), by calling a `noreturn` function such as `os.Exit`
(D8e, B5b), or by an abort.

**S16d.** `unreachable-stmnt ::= "unreachable" [ expr ] STMNT_END` states that control was never expected to
arrive. Reaching it is a failure and behaves in every respect as a failed `assert` does (S18), with a message saying
so: it fails the running test, and otherwise ends the process as S18 says - no cleanup, status `2` (B6). The optional `expr` says why, as an assert's message does (S17): text, evaluated **only where
the `unreachable` is reached**, under S17's rules for what may stand in it, and printed after `: ` - `unreachable "the
parser takes every token"` prints `FILE:LINE: unreachable reached: the parser takes every token` (S18a). It is **checked, never assumed**: the compiler draws no conclusion from it and generates no
code that relies on the claim, so a wrong `unreachable` is a diagnosed abort rather than undefined behaviour.

`unreachable` exists because D10a requires a result on every path and the analysis behind it is
deliberately structural — it cannot see that a loop never exits, or that a `match` a caller guarantees is
exhaustive really is. `unreachable` is how a program says so.

**S16e (`unreachable` as a value).** `unreachable-expr ::= "unreachable" [ message ]` stands wherever a value of any
type is expected, as a call of a `noreturn` function does (D8e): `d := table[k] if k in table else unreachable "checked
above"`, `return x if x >= 0 else unreachable`, an argument, a `match` value, a `catch default`. Reached, it is S16d's
statement: the message, if any, evaluated there and printed, the test failed or the process aborted. Never reached,
it gives no value and has no type of its own: beside other values (E28, S12b) it gives way to theirs, and `:=` from it
is a compile-time error (D15, D8e) naming it. Its `message` is an expression beginning on the `unreachable`'s line with
a literal, a `$` rendering, a name or a `(` - text, under S17's rules for a message, as S16d's; anything else after the
word (a `,`, a closing bracket, `if`, `else`, an operator, the line's end) ends it without one. A statement beginning
with `unreachable` is S16d's statement. The compile-time evaluator reaches it as the run time does: a baked global's
initializer or a decided assert reaching it is K1's abort class, an error where the value is required.

### 6.7 `assert`

**S17.** `assert-stmnt ::= "assert" expr [ "," expr ] STMNT_END`. The first `expr` must be `Bool`. `assert` is a
statement, not a function call — `assert cond` and `assert(cond)` are both valid and identical, the latter
simply parenthesizing `cond` as an ordinary sub-expression. `assert` is valid in any function, test,
constructor, or destructor body (§9), not
only inside `test { }` blocks. The optional second `expr` is the assert's **message**: text - a literal, a join
or `$x` (E11a/E11b), or any other `String` - evaluated **only when the assert fails**, so its cost and its effects
are paid only then: `assert n < cap, "n is " + $n + ", cap " + $cap`. The message may not leave: it gives text, and is evaluated only
where the assert fails. A `return` or an `error` statement in it, a `try` an error can leave it through (in a catch block
in it too), and a `break` or `continue` other than one inside a loop written in it are compile-time errors, as in
deferred code (S19b); a `spawn` in it needs a `join` written in it (P1a). `unreachable` and a
`noreturn` call end the test or the process and may appear.

**S17a (an assert at the top level).** `top-assert ::= "assert" expr [ "," expr ] STMNT_END`, a declaration of a
module - at its top level, or in a branch of a top-level `if` the build takes (B9) - states what must hold of the
program as it is compiled, and is **decided while compiling** (K1), never at run time: it emits nothing. Its condition
and its message read what a global's initializer may (they are checked as one is, in the module's context: globals,
build constants (B10), functions, lambdas); a top-level assert names no locals. A true one is nothing more. A false one
is a compile-time error at it - `this top-level assert is false, decided while compiling`, with its message after `: `
when that computes too (S18c's wording) - and so is one whose evaluation reaches what aborts the program (K1) or
reads a view of a Vec that grew (M19g). One the evaluator **cannot decide** - it reads a mutable global, calls an
`extern fn` but C's math (X8), fails with an error nothing handles, or passes the evaluator's budgets - is a
compile-time error too, naming what stops it: a top-level assert holds of every program the build makes, or it is
not one; an assert to be checked at run time is written in a function or a test. Every module's top-level asserts
are decided in every build of a program reaching it - `build`, `test`, scripting mode, a module compiled alone - and a
branch a build leaves out is not read (B9). What is wrong with its condition (it does not check, or is no `Bool`) is
said where it is, and it then asks nothing of the evaluator.

```
assert Table.Len() == Kinds.Len(), "a row for every kind"
if TargetOs == "linux" {
    assert TargetVectorBits >= 128
}
```

**S18.** If `expr` evaluates to `false`:
- **while a test is running** (§10.4): that one test is recorded as failed, and execution resumes with
  the next test — a recoverable failure specific to the test harness. This is decided at run time, so it
  applies inside a function called from a test just as much as inside the `test { }` block itself;
- otherwise: the process ends immediately (an unrecoverable failure) with **status `2`** (B6), after its message
  and the message `os.OnCrash` set (std/os), if any - skipping the normal exit path (no deferred code, destructors or
  flushing beyond what a print already did), which is what distinguishes a broken guarantee from an orderly
  `os.Exit` (B5b). It does **not** abort: no `SIGABRT`, no core dump (the user's call) - a program in development
  ends this way often, and a core of its reserved address space can take long to write. With `OLANG_CORE=1` in the
  environment when the program starts, it aborts instead (`SIGABRT`, a core where the system writes one), for a
  debugger; the end is the runtime's `__olang_failure_end`, where a debugger can stop. Throughout this document,
  a check that **aborts** the program ends it this way.

**S18a.** A failed assert, and each check the language guarantees - an out-of-range slice bound (§5.5 E16b), an
array length out of range (§3.5 D14b), lanes of different lengths (E39), an `as` that does not hold (E32) - prints a message naming what failed, and **where** it is written, as `FILE:LINE: ` before it - to standard
error, or while a test is running to standard output, before the test's `FAIL` line: `FILE:LINE: assertion failed`,
`FILE:LINE: unreachable reached` (S16d, and a value `match` no clause selects,
S12b), `FILE:LINE: slice bounds out of range`, `FILE:LINE: array length out of range`, `FILE:LINE: lane lengths differ`, `FILE:LINE: 'as' named what the
value is not`, `FILE:LINE: a generator asked for its next value inside its own walk` (S20). An assert's or an `unreachable`'s message (S17, S16d) follows, after
`: `. A program run as a file (B3g) prints the same.

**S18c.** An `assert` whose condition can be evaluated at compile time (K1), reading only locals whose
values are fixed (S8c) and lengths known while compiling (T7c) - in an instance (G29), its by-value array parameters'
lengths among them - is **checked while compiling**. A true one needs, and gets, no run-time check, wherever it is written. A false one,
and one whose evaluation reaches what aborts the program (K1), is a compile-time error at the assert where every run of
its body reaches it - every run but those a failed check, `unreachable` or `!` ends: the assert stands among its body's
statements, or in a block, a loop's body or a join's block among them, and no statement before it at any level may
leave the block it is in (a `return`; a `break` or `continue` of a loop it is not in; an error raised, re-raised or
passed on by a `try` whose clauses do not take everything its operand fails with; a call of a `noreturn` function, D8e - `os.Exit`
ends a run normally; a clause or arm doing one of these; a `yield`). One that some run passes by - in a branch the build does not decide (a branch it decides, B9c, S8b, G35, is
the only one there), an arm, a clause, deferred code, a post clause, after a statement that may leave - stays a check at
run time, failing there only where it is reached. The error carries the assert's message (S17), rendered as the run time
renders it where that can be computed while compiling - by the evaluator, or from what reflection knows of the instance
(`"field " + $f.Name`, G33, G35) - and otherwise the message as written, saying that it reads what only the running
program knows. Where the instance decides it (its condition or message reads the instance's lengths, type variables or
reflected members), and wherever the assert is the standard library's, the error is reported at the call that asked for
it - the program's own call, the outermost of G16b's chain, through function instances and the constructors of type
instances - with a note at the assert, since what the call gave is what made it false. One error is said for one
cause: an assert whose evaluation aborts at an assert reported false, or in a global's initializer that aborts (said
at the global, K2), adds none of its own. An assert in a `test` block is judged only in a test build (B3a), the only
build that runs it.

**S18d (the error return trace).** A test build (`test`) and a debug build (`-debug`, §10) keep, for each thread, a trace of
where the error being returned went - its last 32 places: an `error` statement (R3) or an `as` that does not hold (E32)
**raises** an error and starts the trace again; a `try` that passes an error on to its caller, or a `join` passing
on a task's error (P4b), adds its place; a clause that takes an error clears it. Nothing is recorded where nothing fails,
and a build of any other kind records nothing at all. The trace is printed, oldest first, one `FILE:LINE: what` line per
place - `raised here`, `try passed it on`, `a task failed, and its join passed it on`, `left the test` - preceded by
`(N earlier places not kept)` when more than 32 were recorded:
- when an error leaves a test body (S16), after the test's `FAIL - NAME: TypeName.WORD` line;
- when an error escapes `main` (B5), after `unhandled error: TypeName.WORD`;
- when a `!` takes an error (E35), after its `FILE:LINE: TypeName.WORD` line.

In a build that keeps no trace the last two print `(build with -debug to see where it came from)` instead (a false
check's requirement is said there all the same where its error carries it, D17). A program run
run as a file (B3g) under `-checked` prints the trace as a debug build does.

**S18b.** Leaving a test early — by a failed assert, a failed runtime check, `unreachable`, a `!` or an
error leaving the test (S16) — runs the
destructors of every value still live and reclaims every scope still open, innermost first, through
function frames as well as the test body's own blocks. A test that does not run to completion tears down
exactly what one that does would, except that deferred code still pending is not run (§6.9 S19c).

The unwinding happens **before** the `longjmp`, while those frames are still alive. Emitting it at the
recovery point instead does not work and is not a matter of effort: an optimizer does not model the
jump's control flow, so on the only path it can see into that point the scopes are still empty, and it
deletes the closes as provable no-ops. What makes the unwind possible is a runtime chain of the scopes
actually open (§6.8 P1d), which also lets a `join` among them wait for its tasks first.

### 6.8 Concurrency

**P1.** `spawn-stmnt ::= "spawn" [ target { "," target } "=" ] [ "try" ] ( call | lambda ) { catch-clause } STMNT_END` and
`join-stmnt ::= [ "try" ] "join" body { catch-clause }` (the `try` and the clauses: P4-P4d). A `spawn` statement
starts one **task**: the call runs on its own thread, and the statement itself completes immediately. A
`join` block is an ordinary block in every other respect, and its end is where every task spawned in it is
waited for.

The operand of `spawn` is a **call** (§5.4) — ordinary, method, dispatched or through a function value, its result
judged as the same call's declared first (`x := mkp(i)`) — or a
**lambda** taking no parameters (D16e), whose body is then the task: what it needs, it captures (D16c), each
value copied when the `spawn` runs. Neither states everything a task can *reach*: a task reaches globals, and
anything reachable through a reference it was handed or captured (P3).

**P1a.** Binding is **lexical, and one level deep**. A `join` waits for exactly the `spawn` statements
written inside its own block, however deeply nested in ordinary blocks (an `if`, a loop) within it. It does
not wait for spawns in functions that block calls: a callee's spawns bind to a `join` of the callee's own,
which has already finished by the time it returns. A `join` inside a called function is therefore entirely
that function's, and nests against the caller's not at all.

Two errors follow from that, and both are diagnosed where they are written:

- a `join` block containing no `spawn` statement of its own waits for nothing, and is an error;
- a `spawn` with no enclosing `join` block **in the same function** is an error.

Propagating a callee's spawns up to its caller's join would need the fact "this function spawns" to be part
of its signature, since a caller checks a callee by its signature alone. It is deliberately not taken, and
the reason is that it adds no expressibility: a helper that fans out on its caller's behalf joins its own
fan-out and is itself spawned, at which point the caller's join waits for everything transitively, the
caller's own work still overlaps, and the join point is unchanged. What the effect would save is one parked
thread per helper call. Against that it is viral — every transitive caller carries the marker — and it
makes P2's argument-lifetime check non-local, since a helper's spawn arguments would have to outlive a
`join` block in a caller the helper cannot see, which is an obligation on the signature rather than a fact
about one body. It stays purely additive if it is ever wanted.

**P1b.** The join is on **every path out of the block**, not only its last statement: a `return`, a
`break`, a `continue` and a propagated error all wait for the block's tasks before leaving it. The block's
arena (§8, O2) is reclaimed on the way out, and a task may still be holding storage from it. The block's
deferred code (§6.9 S19a) runs before the wait, as the block's last statements.

`unreachable` and a `noreturn` call (§6.6) are the exceptions, and are not joins: outside a test each ends the
process, so there is no frame left for a task to outlive. A `test` left early by a failing
`assert` does unwind, and does join — see P1d.

**P1c.** `spawn` guarantees the call runs. A thread the operating system declines to create is therefore
a broken guarantee, not a condition to report: it aborts with `could not start task`, exactly as a failed
`assert` or an out-of-range slice bound does (§6.7 S18a), and is recoverable under `test` on the same terms.
Running the call inline instead would look like graceful degradation and is not — two tasks that
communicate through a channel deadlock the moment one runs to completion before the other has started.
The cost is one comparison per `spawn`, against the cost of creating the thread.

**P1d.** Leaving a `test` early — by a failing `assert`, a failed runtime check, `unreachable` or a `!`
(§6.6 S16, §6.7 S18) — unwinds **before** it jumps: every scope open between that point and the test's own start is
closed, innermost first, and each `join` block among them waits for its tasks first, exactly as P1b
requires of every other exit. This reaches through function frames, not only the test body's own blocks.

Without it a task outlives the test that started it and runs on into the next one, which is the only way
the guarantee in P1/P1b can be broken. It is why S18b is no longer a gap.

The chain of open scopes this needs is maintained only in builds that can use it: outside `test` a failed
check aborts the process (S18a), so nothing is ever unwound and nothing is tracked. A module compiled for
a test build is therefore a distinct artifact from its ordinary object (§10 B4), named accordingly.

**P1e.** A task runs on a **cached worker thread**. A finished worker parks on a free list and the next
`spawn` takes it, so a thread is created once per *peak concurrency* rather than once per `spawn`.

Every task still has a thread to itself. This is a cache, not a fixed-size pool, and the difference is
what keeps it correct rather than merely fast: a task that blocks — on a nested `join`, or on a mutex
reached through `extern fn` — occupies its thread for as long as it blocks, so a bounded pool could be
fully occupied by tasks waiting on work that has nowhere left to run. With a worker per live task that
cannot happen.

A worker is returned the moment its task's call **returns**, not when a `join` observes it: a `join` block
that starts several tasks before joining any of them would otherwise reuse nothing at all. The completion
flag therefore belongs to the task, not to the worker, and a `join` waits on that — by the time it looks,
the worker has very likely been handed to someone else.

Workers are created **lazily**: none exist before the first `spawn`, and one is created only when a `spawn`
finds none parked. So the number of threads a program holds tracks how many tasks are live *at once*, and
is unrelated to how many it spawned.

**P1f.** At most **64** idle workers are kept. A worker that finishes its task when that many are already
parked exits instead: it returns its chunk pool (P2a) and releases its stack. A program that is briefly
very concurrent therefore settles back to the cap rather than holding its high-water mark for the rest of
its life.

The cap is on the **cache, never on concurrency**: a `spawn` that finds no worker parked still creates one,
so a live task is never refused a thread and P1e's one-thread-per-task property is untouched. That is what
separates this from a fixed-size pool, which bounds how many tasks may *run* and can therefore deadlock on
a nested `join` or a blocking channel — a bound on idle threads is something nothing can wait on. The value
is deliberately generous, since destroying a worker only to recreate it costs what the cache exists to
save; an ordinary parallel workload never reaches it.

**P1g.** `spawn TARGET = CALL` binds what the call returns; for a call returning several values (D8c),
`spawn T1, T2 = CALL` binds one target per result, `_` discarding one, each on the terms below. `TARGET` is an lvalue, written with plain `=`
and no compound form — a compound assignment reads the target on the task's own thread, which is a data
race written by accident. The plain `spawn CALL` form discards the result. The target's place
is evaluated at the `spawn`, in the spawner, before the call's arguments - left to right, as an assignment's is (S4).

The store happens **on the task's thread, the instant its call returns** — somewhere between the `spawn`
and the `join`. Two things follow. The target's type must be **exactly** the call's return type, since
there is no caller frame left in which a conversion or a promotion could run. And the target must outlive
the `join` block, on precisely the terms P2 states for an argument: one declared in a block nested inside
the join closes first and is rejected. Otherwise the result is stored as an assignment's value is (§6.2), on the task's
thread: a result built where it lands (§8 O18a) is built where the target is; several targets sharing one result scope
are given one scope - a target local's is lengthened to the longest of them, the results built there (O28) - and only
targets that cannot be placed so (a field's, an element's) in different scopes are a compile-time error - and one that already lives somewhere must suit the target as an
assignment's value would (§8 O25, O1b). A result whose one target is a place whose scope is not known while compiling
(one of several, O12; a derived one, O23a) is built where that place's storage is found to live (§8 O29), as the plain
assignment's would be - looked up in the spawner at the `spawn` and handed to the task as any scope it is given (P2). A target holding a run-time-length array by value takes it as that assignment
does (T11b): its elements written into the storage the target holds where the length is unchanged, else the result's
storage - or, where the assignment copies, a copy made where the target's storage is. With several targets each is judged as the assignment of its own result, as a
destructuring's are (S4b), and each is a store into what its target is in (§8 O17).

The target's address is taken **at the `spawn`**, not when the task runs, which is what makes
`spawn out[i] = f(i)` inside a loop mean slot `i`. Reading the target before the `join` is a data race
(P8b) exactly as reading through an out-parameter would be; the `join` is what makes the result readable.

**P2.** A task's arguments are ordinary borrows of the spawner's storage (§5.3 E12c): the spawner cannot
leave the `join` block until every task started in it has finished, so it provably outlives them all, and
§8's containment check applies unchanged. What that leaves to check is one thing the block form got for
free — an argument must live at least as long as the `join` block itself, which an argument declared in a
block *inside* the join does not. Such an argument's storage is **built at the level of the join block** instead (§8
O28): a value local, or the storage a reference local names, is built there, a new one each time its declaration runs,
so each task is handed its own turn's and every one lasts until the join; so is a copy the call makes of a value it
lends a task (a call's value result, `x[i]` of a handle, E31b). Only storage that cannot be placed so is rejected: a
for-in's copy of an element is the loop's own slot, made again by the next turn - lend the element in place
(`f(xs[i])`). The same holds for a function value a task is a call through: a lambda made inside the join block, and
what it captured, are built at the join block's level likewise. A spawned lambda (D16e), called where it is written or
not, is built to last until the join, and the references it captured must outlive the join block on the same terms as
an argument - what it captured built at the join block's level where it was declared inside it. A function value computed for the
call (`spawn id(f)()`, E13b) holds what it was made from, which must last until the join likewise, and one read out of
storage (`spawn h.f()`, `spawn fs[i]()`) is held there - its closure lives no shorter than that storage (D16d) - so the
storage must last until the join, as an argument's would. The same holds for everything an argument
**holds**: a value's fields, an enum's payload, a lambda's captures, and what a temporary built in the join block was
built from (a constructor's or an enum case's arguments) - a task is handed the value, but what it refers to must still
last until the join. Each task gets its own scope, as any function call does.

A scope a task is handed as a scope variable (§8 O3) is **not** shared with the task that was handed it: the task
allocates into a private arena of its own standing in for that scope, and the spawner folds each one back
into the scope it stands for after the join - the scope the call bound that variable to, exactly as for an ordinary
call (§8 O17, O18a), never the join block merely because the spawn is written in it. What a task makes or is handed may
outlive it - a closure capturing a reference it was handed, a function value it returns through a spawn target or
stores - so a stand-in lives as long as the scope it stands in for and, once folded, **forwards** to it: whatever builds
through it afterwards builds in that scope, and a later task's stand-in whose parent is such a stand-in is folded into
the scope it forwards to.

What a task builds for its results is **handed to the spawner at the wait**: the regions it made in a stand-in (§8
O8d - storage early freeing gives a value made for a sole place: a Vec's buffer the task grew, each text it built) go
with the stand-in as it is folded, regions of the scope it stood in for from then on - released where the spawner's
code lets their places go (O8f), else closed with that scope. A result made for a target the spawner lets go of at the
spawn (O8d, condition 3) is built in storage of its own the spawner makes at the spawn and hands the task whole, no
stand-in: the task alone builds there until the wait, its storage the task's thread's (O8b), the spawner's from the
wait on. A region released on a thread other than the one that
made it gives its storage back to that thread (O8b); no thread releases into another's pool, and the hand-off costs
nothing in the task and one step per join. A part (below) is folded the same way, its regions with it.

Every other scope a thread builds into belongs to one thread, its **owner** - the thread that opened it, or for a
stand-in the task it was made for - and no thread but its owner ever allocates there. A scope reaches another thread in
two ways only, and each is answered where it is reached:
- **The program's scope** (§8 O1b): every thread has a **part** of it of its own - the main thread the scope itself, each
  worker a part made when the worker starts and kept for every task it runs - and whatever a task builds there - a
  result borrowed from a global, a value assigned to one - goes into that part. The program's scope never closes, so its
  parts are never folded.
- **A function value's captures** (D16c): a closure - or a value whose type declares `Call`, given as a function value
  (E31) - may be called on any thread: a task calls one it is handed, or one held in what it is handed (a field, an
  element, a payload, through references too), and a closure a task made may be called after the join. A closure whose
  body may build into a scope it captured - allocate there, register a destructor there, or hand the scope to a callee
  that may - builds, on a thread that is not that scope's owner, into that thread's own part of it: made the first time
  that thread builds there and closed with the scope. A closure that only reads through what it captured builds nowhere
  and asks for nothing. `os.RunOnStack` runs its function on a thread that builds as its caller would, its caller
  waiting for it.

So a value a task allocates lives exactly as long as the scope it was built for, and is reachable from the spawner once
the block ends, while no arena is ever bumped by more than one thread - and nothing is checked per allocation, only once
per call of a closure that may build into what it captured. Destructors registered from another thread run when the
scope they were registered with closes: a stand-in's ahead of those registered before the spawn, and a part's ahead of
every destructor the scope's owner registered there.

A task handed no scope variable allocates into its caller's own block, which inside a `join` block is the **join
block's** arena (O2) — so such a value, and any destructor it registers, lives until the block closes and
no longer. So does a temporary built for a spawned call with nowhere else to go, even where the `spawn` is written in a
block nested inside the join. A task whose result must outlive the block says so the ordinary way, through a parameter or a spawn target living outside it.

**P2a.** A task's chunk pool is **kept** on the worker that ran it, up to the small part a waiting worker keeps
(§8 O8b), and the next task to run on that worker reuses it; the rest goes where every thread reuses it. Scope memory
is pooled per thread (§8.7), so when a task's thread used to exit its chunks went with it — a leak proportional to the
number of tasks that allocate. A worker does not exit (P1e), so that leak is gone by construction rather than by
cleanup, and what waiting workers retain is bounded by their number times that small part rather than by the number
of tasks or the size of what they did.

**P6.** A failing `assert` (§6.7 S18) on a task's thread always ends the process (status `2`, an error a `!` took
there status `1`); it is never the
recoverable, per-test failure S18 describes, even under `test`. A test's recovery point belongs to the
spawner's stack, which the spawner is still parked on at the join, so there is nothing on a task's thread
to recover to. An error a task lets through is different: it is a value the task hands to its join (P4b), not a jump.

**P3.** *(withdrawn.)* Within one spawn block — the form P1 used to describe, where every statement in a
block was a task — a variable passed to a task through a `mut`-marked
reference parameter could not be passed to any other task in that block. It was stated as the language's
data-race rule and was never one: it compared the **roots** written in the block, and equal roots is a
sufficient condition for two tasks reaching the same storage, never a necessary one.

Two things defeated it, both by construction. **A global needs no argument**, so a task's use of one was
never visible in the block at all. And **two arguments can be one instance** — `b T& = a` gives two
names for one allocation (S4a), and a field reached through two containers can be one object again.
Closing either requires deciding whether two references alias, which is what an ownership-and-borrow
discipline exists to make decidable; this language deliberately has none, so neither was closable.

What made it worth removing rather than documenting is that it rejected **one spelling** of a race while
admitting every other. `f(a)` twice was an error; `b = a` then `f(a)`, `f(b)` was not; two tasks writing
one global was not. Those are the same program three times. A rule that stops the naive spelling of a
mistake, cannot stop the others, and forbids a correct bounded channel on the way, is a style rule with
the force of an error.

**So `spawn` checks nothing about what tasks reach.** A program that spawns is responsible for its own
data races, on the same footing as `extern fn` (§11 X1a) and out-of-range indexing (§5.5 E16e). What
remains guaranteed is structural rather than checked, and is stated in P1, P1b and P2: every task is
joined before its `join` block is left, by whichever path leaves it, and a task's arguments cannot
outlive that block.

**P5.** *(withdrawn.)* A type could once be declared `shared`, waiving P3 for every use of it on the
grounds that it synchronised its own state. The compiler verified nothing about that claim, so the marker
promised a guarantee it did not provide — and since P3a is now explicit that P3 was never a guarantee to
begin with, an exemption from it had nothing left to mean. A type that really does synchronise itself still
works exactly as before; what is gone is the marker that told the compiler to stop asking.

**P7.** Data races are detected at **run time**, not compile time. Building with `-race` (valid alongside
any mode) instruments every emitted function and links LLVM's ThreadSanitizer; a detected race is reported
against the olang function it occurred in, and the process exits nonzero. This is a build mode, not a
language feature: it changes no rule in this section, and an uninstrumented build behaves exactly as
before.

It is a **detector, not a proof**. It reports races that actually happen on the paths a run takes, so it
finds nothing about code that did not execute and nothing about an interleaving that did not occur. What
it does not do is give false positives on correctly synchronised code — a program that guards its shared
state with a mutex is not flagged.

**P7a (races in tests).** `test` (B3a) builds the tests that can start a task a second time, with `-race`, and runs
only them in that build; the others run in the ordinary test build. A test **can start a task** where its body, or
anything it may call, holds a `spawn` (the function fact `Spawns`, G42; a call through a function value or an `any`
that is not followed counts for nothing here). The two builds hold the same program: `RaceBuild` (B10a) is true in
the second only, and a file whose tests start none is built once, as before. The file's tests run the ordinary build's
first, then the race build's, each test's `ok - NAME` or `FAIL - NAME` line as it ends, and one line `N passed, M failed`
for both. A data race ThreadSanitizer reports while a test runs fails that test, `FAIL - NAME: data race`, the report
on the standard error before it. `test -race` (P7) builds and runs every test of the file in the race build, as before.
`test` makes no second build where the build is for another machine, is `-sanitize`, `-fuzz` or `-bench`, or clang's
ThreadSanitizer runtime (`libclang_rt.tsan`) is not installed - said once, the tests then all running in the ordinary
build; `OLANG_AUTORACE=0` turns it off.

It sees a program's synchronisation because it **intercepts the C library**: the same `pthread_create`
and `pthread_join` §6.8 is implemented with, and whatever a program itself reaches through `extern fn`
(§11) — a mutex taken that way is as visible as one the language provided. The one other source of
ordering is P9's atomic methods, which lower to LLVM atomic instructions that ThreadSanitizer instruments
and treats as edges directly. Since those are the only ways an olang program can establish ordering at
all, the picture is complete. **Any synchronisation primitive added later must preserve that**: an LLVM
atomic operation is understood, and anything establishing ordering by other means — a chunk pool (§8.7) shared
between threads without a lock, say — must annotate itself, or correct code will be reported. The pool threads do
share (§8 O8b) is guarded by a `pthread` mutex, which is intercepted like any other, so storage one thread reclaimed
and another reuses is ordered for the detector exactly as it is for the program.

`-race` is a whole-build mode rather than a per-file one: every object of a program and the runtime's (§8.7, B3)
are instrumented together, since an uninstrumented one would hide what it does from the detector, and a module's
object inlines parts of the runtime. An instrumented object is therefore a distinct artifact from a clean one
(§10 B4) and is named accordingly.

Two limits are the detector's own. The handler `os.OnCrash` installs is never instrumented, since it may run while
ThreadSanitizer's own state is inconsistent - a fault inside its bookkeeping - so a crash still ends the process with
its signal. And ThreadSanitizer records each thread's calls on a stack of fixed size that it does not check, so a call
chain deeper than roughly 200,000 frames (possible on `os.RunOnStack`'s stacks) corrupts its state: such a run may
crash, abort, or hang inside the detector, and only a build without `-race` runs it as written.

**P4.** A spawned call **may fail**. A task whose call can fail - a function that can fail (§7 R1, R1a), or a spawned
lambda (D16e) whose body lets one out - is written `spawn try CALL`, optionally with catch clauses (§7.5) after it:

```
join {
    spawn try check(a)
    spawn n = try count(b) catch ParseError default 0
}
```

`try` there is required, as before a fallible call anywhere (R8): a fallible spawned call without it is a compile-time
error, and so is `try` before one that cannot fail. `spawn f(x)!` handles the call as `!` does (E35): a failure ends
the program from the task's thread, as a failed `assert` there does (P6), and reaches no join. Without targets a spawn is never an expression; its call's result,
if any, is discarded (P1).

**P4a.** A task's **clauses run on the task's thread**. Each clause written after a spawned `try` is part of the task:
when the call fails with an error the clause takes (R11a), its block and its default run on the task's own thread,
before the task is finished, as the body of a spawned lambda would (D16e) - what they read of the spawner's variables
is captured (D16c), copied when the `spawn` runs, and must last until the join on the terms P2 states for a lambda's
captures. A clause lives until the join: it is built in the join block - or, where its default gives back storage it
captured, where the targets keep the call's result - wherever what it captured outlives that (D16d's latitude, as
D16e's for a spawned lambda). A task is a function of its own, and its clauses are its code, so they may not leave it: a `return`, a
`break` or `continue` not inside a loop written in the clause, an `error` statement, and a `try` an error can leave the
clause through are compile-time errors. `unreachable` and a `noreturn` call end the process from a task's thread
(P6, S16) and may be written.

- Without targets the clauses are a statement's (R10): each has a block and no default.
- With targets (P1g) they are in value position (R9a): each gives the targets' values with `default v` - one default
  per target, as a destructuring's `try` takes one per result: `spawn q, r = try divmod(a, b) catch default 0, 0` - or
  its block provably ends the process. A default is stored into the targets as the call's result would be, so it fits
  the call's result type, and one holding references is judged as the call's result is (P1g, §8 O18a): what it builds
  is built where the call's result lands, and existing storage it names - captured by the clause as above - must
  outlive each target as an assigned value must (O25): `spawn r = try mk(n) catch default fallback` with `fallback`
  living at least as long as `r`.

**P4b.** What no clause of a task takes **reaches its join**. The error ends the task, leaving its targets as they
were, and is carried to the task's `join` block - as its code (R6), written before the task is reported finished, so
the join's edge (P8) orders it. The join still waits for every task (P1b), and then, if any task failed, the join
**fails** with the error of the task spawned **earliest** among those that failed - in the order the `spawn`
statements ran, so in the order of a loop's iterations - and every other task's error is dropped. A payload the
failing task's error carries (T19b) goes with it to the joining thread; the others' are dropped. A failing task stops
no other: stopping siblings is cooperative, through a cancellation token (`std/cancel`) the tasks watch.

The join fails on **every** way out of its block - falling off its end, a `return`, a `break`, a `continue` - and its
failure takes the place of that way out: a return's value is discarded and a loop is not jumped, exactly as an error
raised there would do. The one exception is an error already leaving the block - raised by the block's own code, or
propagated through it - which leaves as it would, the tasks' errors dropped. `unreachable` and a
`noreturn` call end the process or the test (P1b, P1d) and fail no join.

**P4c.** A join that can fail is written **`try join`**. `try join { ... }`, with catch clauses (§7.5) after the block
or none, is the statement form of `try` (R10) with the join as what it tries. What the join can fail with is what its
tasks let through: for each of its `spawn try` statements, every error type the spawned call declares that the task's
own clauses do not take whole - coverage judged at the level of declared types, as R14 judges a call's. The clauses are
tried in order (R11a); one that takes the error runs its block and, when that does not leave, continues after the
statement (R10); what no clause takes propagates from the enclosing function, which must declare it (R9, R13) or
infers it (R1a). A join none of whose tasks can fail is written without `try`, and `try join` on
it is a compile-time error, as `try` on a call that cannot fail is; a join that can fail written without `try` is a
compile-time error too. The join's errors are its tasks' only: an error raised by the block's own statements is the
block's, and leaves it as from any other block.

**P4d.** A target whose task fails into the join is **left unwritten**. So when a join holds one - a `spawn` with
targets whose task lets some error through - every clause of its `try join` must provably leave (D10a, counting
`break` and `continue`, as R9a does in value position), and the code after the join runs only when every such task
succeeded or was given its default by its own clause. A join whose failing tasks bind no targets may continue after a
clause, as a sequential `try f(buf) catch E { }` leaves `buf` as far as `f` wrote it. Partial results come from a
default per task (P4a).

Nothing about memory changes: every task is still joined before the block is left, and its stand-ins and parts (P2)
are folded on every way out, a failed join's included.

**P9.** Every integer type of 8, 16, 32 or 64 bits has five **atomic methods** - another width (T4a) has none, an
atomic operation being one instruction on a word the machine has - called on a place `t` of that type:

```
t.AtomicLoad()                       -> T      reads t
t.AtomicStore(v)                               writes v to t
t.AtomicAdd(v)                       -> T      adds v to t, yielding the value t held BEFORE
t.AtomicSwap(v)                      -> T      writes v to t, yielding the value it held before
t.AtomicCompareSwap(expected, v)     -> T      writes v to t only if t holds `expected`, yielding what it found
```

`t` must be a **place** — a variable, a field or an array element, never a computed value — of an integer type
(`I8` to `I64`, `U8` to `U64`), and a **writable** one for every method but `AtomicLoad`, which only reads: a task
reading a flag another task sets holds it through a read-only reference (T25b), and needs no permission to write it
in order to read it. Atomicity is a property of the single machine word a place occupies, so there is nothing it
could mean for an aggregate, a reference or a float, and nothing for a value that occupies no place. Each value
argument fits `T` as any argument fits its parameter (§5.3 E12) - a literal adapting (T6), a narrower integer
widening (T6b) - before the operation, which is one machine instruction.

They are supplied by the compiler rather than declared, as `Len()` is (E23), since nothing else in the language
reaches the memory word a place occupies; in every other respect they are methods (§4.4 M19), and a call names its
cost where it is written. A declared type extending an integer type (T29f) has them as it has its base's other
methods - `T` is then the declared type - and may not declare a method of any of their names (T29e); a declared type
that does not extend its base has none of them.

`AtomicCompareSwap` returns **what it found**, not whether it succeeded: for a strong compare-exchange those are
the same fact, since it writes if and only if it found `expected`. That is what lets it report both
outcomes through the one return value this language has.

Every one of them is **sequentially consistent**, and no ordering can be selected. A weaker ordering is
among the easiest things in systems programming to get subtly wrong, and admitting one later is purely
additive.

Each is a valid statement (§6.1 S3) except `AtomicLoad`, which only reads and so really is a computed
value discarded.

**P9a.** An atomic operation is a synchronisation edge for P8: two atomic accesses to the same location are
ordered with respect to each other, so a program built from them alone contains no data race under P8b. A
plain access and an atomic access to the same location are **not** ordered, and are a race exactly as two
plain accesses would be — this language has no type that marks a location as atomically-accessed, so
keeping every access to such a location atomic is the program's own responsibility, and `-race` (P7) is
what checks it.

### 6.8.1 Memory model

**P8.** What one task is guaranteed to see of another's writes is defined by a **happens-before** relation.
If A happens-before B, then B sees every write A made. The relation is transitive, and within a single
task it is program order.

Exactly three things establish it across tasks:

- **Every global initializer (§10)** happens-before `main`, and therefore before every task.
- **`spawn`** — everything the spawning task did *before* the `spawn` statement happens-before everything
  the spawned call does. Its arguments are covered by this, which is what makes them readable at all.
- **`join`** — everything a task does happens-before the end of the `join` block it was spawned in, and so
  before everything the spawner does after that block. This is what makes a task's results readable, and
  it holds for **every** exit from the block, not only falling off its end (P1b).

**P8a.** Nothing else is ordered. In particular, **two tasks live at the same time are unordered with
respect to each other**, and so are a task and its spawner between the `spawn` and the `join`. An
implementation may create incidental ordering — two tasks that happen to run on the same cached worker
(P1e) are in fact ordered by that worker's own handoff — and a program may not rely on it, since which
worker runs which task is unspecified.

**P8b.** Two accesses to the same memory that are unordered by P8, where at least one is a write, are a
**data race**, and a program containing one has **undefined behaviour**. This is the same position §11 X1a
takes on a wrong `extern` prototype and §5.5 E16e takes on an out-of-range index: the language does not
define what such a program does, and no guarantee stated anywhere else applies to it.

There is no exception for any type or size. Only P9's atomic methods are atomic, so **no** other access is —
not to a `U8`, not to an `I32`, not to a pointer — and a concurrent read of something being written may observe
a value that was never stored. `-race` (P7) detects races that actually occur on a given run, which is a
detector and not a proof.

A program can make a race impossible by construction rather than by care: tasks that each write only their own
piece of an array - `join { for part in a.Chunks(k) { spawn work(part) } }`, the pieces of `Chunks` (M19d) sharing no
element - make no two accesses to one element, so P8b's condition never arises, and the join orders every piece's writes
before what follows (P8).

**P8c.** A program adds ordering of its own by calling a synchronisation primitive through `extern fn`
(§11) — a pthread mutex or condition variable is what `chan.olang` uses. Such a call carries exactly the
ordering the foreign primitive defines. This composes with P8 rather than sitting beside it, because those
are the same primitives the implementation uses for `spawn` and `join`, and it is what P7's detector
follows to tell a synchronised program from a racy one.

### 6.9 `defer`

**S19.** `defer-stmnt ::= "defer" body` (`body`, S1b: a block or `defer: f.Close()`). A `defer` does nothing where it stands: it registers its
block - a one-line body being a block holding just that one statement, so `defer: x = y` is `defer { x = y }` - as
**deferred code** of the block it is written in. Deferred code runs when that block is left, by **every** way out of
it: falling off its end; a `return`, once the value returned has been computed; a `break` or `continue` (S11a); and an
error leaving the function - an `error` statement, or a `try` whose error no clause takes (§7). Only deferred code
whose `defer` was reached runs, once each time it was reached: a `defer` in a loop body registers anew in every
iteration, and its code runs at that iteration's end. A statement written straight after the word, `defer f.Close()`,
is an error naming S19 that says to write `defer: f.Close()` - one way to write each thing (2026-11-16).

```
saved := ctx.inLoop
ctx.inLoop = true
defer ctx.inLoop = saved      # put back however this block is left
```

**S19a.** Deferred code is checked where it is written, as a block nested in its own: it sees the names declared
before the `defer`, and every rule of §8 treats it as code of that block, which it is. It reads variables as they are
when it **runs**, not as they were when the `defer` was reached, so `defer x = saved` stores whatever `saved` holds
then. Several pieces registered in one block run in the **reverse** of the order they were registered, and a way out
of several nested blocks runs each block's own, innermost first. Leaving one block happens in this order: its
deferred code runs, as the block's last statements and while its scope is still open, so it may read the block's
locals and what was allocated in its scope; then, for a `join` block, its end waits for its tasks (P1b) - so deferred
code there runs alongside them, as every statement of a join block does, and is what lets them finish (a deferred
`Cancel()` of a token they watch); then the scope closes and the destructors registered there run (O15). A value being returned is computed before any deferred code
runs, so deferred code changing what a local holds does not change the result - an array's elements included. A
constructor's instance is likewise assembled (C6) before the deferred code at the top of its body runs.

**S19b.** Deferred code may not leave: it runs while its block is being left, and runs to its own end. A `return` or
an `error` statement in it, a `try` an error can leave it through (every error a `try` in it can produce is caught
there, as in a destructor), and a `break` or `continue` other than one inside a loop written in the deferred code are
compile-time errors. A `spawn` in it needs a `join` written in it (P1a): it runs on every way out of its block, so no
`join` outside it is certain to be the one that waits. A `defer` inside deferred code is the deferred code of the block it is written in, as anywhere.

**S19c.** `unreachable`, a `noreturn` call, a failing `!` and a failed `assert` or run-time check end the test or the process
(§6.6, §6.7) rather than leave a block, and run no deferred code - neither what is pending where they are reached nor,
when one is reached inside deferred code, the rest of it. A test ended early this way still waits for its tasks and
closes its scopes, destructors included (S18b, P1d); its pending deferred code is not run. They may be written in
deferred code.

**S19d.** A `defer` is not a statement that leaves (D10a), whatever its deferred code holds.

**S19e.** `errdefer-stmnt ::= "errdefer" body`. An `errdefer` registers deferred code as `defer` does
(S19), checked as S19a and S19b check it, but its code runs only when its block is left by an **error moving
outward**: an error leaving the function (an `error` statement, a `try` whose error no clause inside the block takes),
an error going to a clause of a `try` outside the block - a `for x in try c` ended by its own error (S9e) included -
and a `join` block's tasks failing (P4b), whose clauses or callers then take the error. An error a clause inside the
block takes does not leave the block, and the block's ordinary ways out - its end, `return`, `break`, `continue` -
run no errdefer code. Neither do the ways S19c lists, which end the test or the process rather than leave a block. One
list holds both kinds: on an error's way out every piece registered runs, last registered first, so
`x := alloc(); errdefer free(x); y := build(x); defer log(y)` logs `y` before freeing `x`; on any other way out only
the `defer`s run. A `join` block is the one exception to that order: its tasks' failure is known only once it has
waited, so its errdefer code runs after its wait, after its `defer`s (S19a) - a failure of one of its own statements
runs both before the wait, in order. The error is no value inside (T20), as in a clause that does not bind it. An
`errdefer` in a test body runs when an error ends the test. A generator's walk let go part way (S20) and its end
(D18a) are no error leaving: its `defer`s run there, its errdefers do not; an error its body raises runs them.

```
f := try os.File.Create(path)
errdefer os.Remove(path)!
try write(f, data)            # if this fails, the half-written file is removed
```

### 6.10 `yield`

**S20.** `yield-stmnt ::= "yield" expr STMNT_END`, only in a generator's body (D18). `expr` must fit the generator's
element type `T`, as a returned value fits a result (E12, O13, O14, D18c); it is the value the `Next()` that resumed the
body gives, and the body stops there, every local and every scope it has open kept as they are, until the next
`Next()` goes on after it. A `yield` is no statement that leaves (D10a). A `yield` outside a generator - in a function
whose result is not written `Iterator<T ? E>`, a lambda, a test - is a compile-time error, and so is one:
- in deferred code (S19b: it runs while its block is left, and runs to its end);
- in a `join` block (P1b: its tasks are waited for before it is left, which a stop part way would not do).

A walk **let go part way** - its generator's storage let go (its scope closing, O1) while its body is stopped at a
`yield` - goes on from that `yield` as a `return` would leave: every block open there is left, innermost first, its
deferred code run (S19, not an errdefer's: no error leaves, S19e) and its variables holding values with destructors
ended (O15, in its order), each block's scope closed - then its storage is reclaimed. So deferred code pending around a
`yield`, and a variable holding a value with a destructor by value across one, run once whichever way the walk ends,
as Python's `close()` runs a `finally`. A generator's by-value parameter with a destructor to run is its walk's (C11):
ended where the body ends or the walk is let go part way, and, its walk never started, as the generator is let go. When
a walk is let go is where its storage lives (O1, O28), as for any value registered with a scope (O16).

A `Next()` asked while the generator's own walk runs - its body, or what it calls, asking the very generator it is
walked as - fails a check the language guarantees (S18a): `FILE:LINE: a generator asked for its next value inside its
own walk`, the line the generator's, in a test that test failing and the rest running. It costs one compare a `Next()`,
as a slice's bounds check costs one a slice.

### 6.11 `become`

**S21.** `become-stmnt ::= "become" call STMNT_END`, with `become` a reserved word (L9), is a **guaranteed tail call**:
the function ends - every scope it has open closed, as a `return` closes them - and the call is made **in its place**,
its result the function's result and its failure the function's failure, with no frame of the function left while
it runs. So a chain of becomes runs in constant stack however long it is (`become sum(n - 1, acc + n)` over ten million
steps, two functions becoming each other, a state machine of functions), in a built program (the call is LLVM's
`musttail`) and in the compile-time evaluator and the evaluator (B3e) alike (a frame replaced, never one added). `become` is
a statement that leaves (D10a), and may stand in a one-line body (S1b): `else: become step(s, i + 1)`.

Its operand is a **call of a function or a method declared with `fn`** - a generic's instance included - written
whole: not a function value's call, a constructor's, an `extern fn`'s, an `export fn`'s, nor a call through an `any`;
and no `try`, since what the call fails with is the function's own. A `become`
stands only in a function or a method declared with `fn`, never `main`, an `export fn`, a lambda, a generator's body, a
test, a constructor or a destructor. Each of these is a compile-time error naming what to write instead (`return` and
the call); and so is each of the following, since a jump cannot keep a promise the function's end makes:
- the callee's **signature is not the function's own**: the same parameters in order - their types, their permissions
  and where their references live (T22) - and the same result. Their error sets, once every inferred set is final
  (R1a), are one set in one order: the codes a failure carries are then the same (R6);
- a parameter or the result is passed **through memory** (over 128 bytes, an aggregate's or a bare type variable's):
  the function's frame would hold it;
- it is written in **deferred code**, an assert's or an `unreachable`'s message, a task's clause or a `join` block, or
  with **deferred code pending** in a block around it - which would run before the call (S19, S19e);
- a **by-value parameter holding a value with a destructor** is not handed on by the call (a move at its last mention,
  T13b): its destructor would run as the function ends, before the call (O15).

What a `become` hands on, and what would be ended as the scopes it closes close, is **kept for the chain** instead, in
the function's **tail scope**: a scope the function is given as it is given its result scope (§8) - its result scope,
where it has one - bound by the first call of the chain that is not a `become` to where that call's result lands, and
passed unchanged down the chain, each `become` handing on its own. Built there, rather than in the function's scopes:
- an argument that is storage made in the function - a local's (`become walk(b, i + 1)` with `b` a local array), a
  temporary, a call's result, text rendered, a by-value run-time array parameter's own copy (D9b), a part or a slice of
  one of these - or whose references name such storage (§8);
- an instance with a destructor built in a block the `become` closes - held by a variable, by value or by reference, or
  by no one (`Res(n).n`, a call's result whose type may reach one) - registered with the tail scope as its block is
  left (O15, O16) and ended as that scope closes, last registered first: the order `return` and the call would end
  them in.

So a chain keeps what each of its steps built until its first caller lets go of the result - the memory the `return`
form keeps, its frames' scopes all open until the innermost returns - while the stack stays constant; `-memory` (B18)
says each site that builds there. A chain wanting constant memory hands on values. Through a function value the tail
scope is one made for the call and closed as it returns (its result holds no reference, or it would be the result
scope).

```
fn isEven(n I64) Bool {
    if n == 0: return true
    become isOdd(n - 1)
}
fn isOdd(n I64) Bool {
    if n == 0: return false
    become isEven(n - 1)
}
```

## 7. Error Handling

olang has no exceptions. Errors are values (of a declared error type, §2.6) that a function's
signature declares it may produce; propagation and handling are both explicit.

### 7.1 Error sets

**R1.** A function or constructor's own signature (§3.4,
§9) may declare zero or more
error types via its `error-list` (D8): `? ErrA, ErrB, ...`. This is the function's own **error
union** — the complete set of errors it may produce, to `try` callers (§7.4) and to a coverage-checking `catch`
(§7.5): every word of a type the list names, or the words it names of one (R1c), and what a named set it names
stands for (T19a). A written list is a
**promise** the body is held to: an error the body can produce that the list does not name is a compile-time error
naming it (R9).

**R1c (words in an error set).** An `error-list-item` may name one **word** of an error type - `? ListError.Empty`,
`? ListError.Empty, io.Error`, `? TextError.NotFound, TextError.BadBase` - and the set then holds that word of the
type and no other, so a function promises exactly the words it raises: `fn (l mut List<T>&) Pop() T ?
ListError.Empty` fails only with `Empty`, and `catch ListError.Empty` on it is complete (R14). Several words of one
type are one entry of the set, holding each; a type named whole holds every word, whatever words of it are named
beside it. An `error` statement (R3) raising a word a written set does not hold is a compile-time error, and so is a
`try` letting one through (R9), word by word. An inferred set (R1a) holds words too: the words of its `error`
statements, and what its tried calls let through - each callee's words, less those its clauses take (R11) - so a
function written `?` calling only `Pop` fails with `ListError.Empty`. A function type (R1b) may name words, and a
function value fits a type whose set holds every word it can fail with (T22); a set's words are part of a function
type's identity (T27). Codes (R6) do not change: a word's ordinal is its position in its type's declaration, and a
type's the position of its one entry in the set. Words beyond a type's 64th cannot be named one at a time.

**R1a (inferred error sets).** A signature writing **`?` alone**, with no error types after it, fails with **what its
body can produce**: the error types of its own `error` statements (R3) and of what its tried calls let through
(R9, R13) - computed over the whole program as a least fixed point, so functions calling each other, a function
calling itself included, infer one another's sets. Such a set may turn out empty: the function then cannot fail, and
a call to it is written without `try` (R8) - a `?` written on a generic is what lets some instantiations fail and
others not, each having its own set. The order of an inferred set's error types - which its codes count by (R6) - is
canonical: by the module each type is declared in (its identity, M22), then by name, so every compilation inferring a
set (each module's own, §10) gives it the same codes. A module's importers infer a function's set from its source, as
they derive its scope obligations (§8 O10b); nothing is written down for them.

**R1b.** A **function type** always writes its error set (`fn&(x I64) I64 ? io.Error`), and so does a trait's method
signature (T30): no body says what it is, and a value or a constrained call is held to what is written. `?` alone in
one is a compile-time error. A named function used as a value fits a function type whose set holds every error the
function can fail with, in any order (T22) - its codes are re-encoded for the type's list where the two differ - and a
method meets a trait's method (T31) on the same terms.

**R1d (a function that can fail says so).** A function, a method or a constructor that can fail - its body raising
an error (R3), its checks among them (D17), or letting through what a `try` covers (R9, R13) - writes `?` after its result:
bare to infer its set (R1a), or the set as a promise (R1). One that writes no `?` cannot fail, and anything in it that
would let an error out is a compile-time error naming `?` - `main` included (B4). A lambda (D16b) and a generator
(D18, whose errors its result writes) are not declarations of their own set and write none.

**R2.** Declaring the same error type twice in one `error-list` is redundant but not itself
specified as an error here; each of R1's members is nonetheless still exactly one declared error
type.

### 7.2 The `error` statement

**R3.** `error-stmnt ::= "error" ( alias-chain IDEN "." IDEN | alias-chain IDEN ) [ "(" args ")" ] STMNT_END`
(`alias-chain`, §4.4 M8, possibly empty, giving a bare `Type.Word`); the arguments are a payload's fields (T19b), given
where the word carries one and only there. `alias-chain IDEN "." IDEN` names a declared error type (§4.4) and one of
that type's own declared words (T19); a lone `IDEN` is a held error (R3a) where it names a local, a parameter or a
global, else an error raised by name (R3b), and `alias-chain IDEN` another module's error raised by name. Every error
is of a type: a declared one names its word; one raised by name is its own type. A declared error type written whole
(`error IoError`) is a compile-time error naming one of its words.
Valid inside an ordinary function's own body, and inside a **constructor's** own body (§9.1 C2), whose signature's
error union (R1) includes the named error type, and the word if the set names words (R1c) - or is inferred (R1a), and
so takes it on. Not valid in a `test { }` block or a `destruct { }` body
(§9.3 C7) — neither has an error union of its own — nor at module scope.

**R3b (errors raised by name).** `error NotFound`, where `NotFound` names no local, parameter, global, function, type,
import, build constant or prelude name there - and no local of that name is in scope where it is raised - **declares**
an error of its module named `NotFound`: an error type of one value, which is the error itself. Every `error NotFound`
in the module raises that one error, wherever it stands (in any function, a lambda, a constructor). It is a type of the
module as a declared one is (D2): `catch NotFound` takes it, `? NotFound` names it in a set, `e == NotFound` tests a
held error for it, a named set may list it (`type LookupError error NotFound, Ambiguous`), an error value may be of it
(T20), and it prints by its name alone - `NotFound` in its own program, `lex.NotFound` from another module (B5, E11a).
It is public by its first letter (M6): `NotFound` is reached from other modules as `lex.NotFound`, a private `notFound`
by none. It is never written qualified by itself (`NotFound.NotFound` names nothing), and a declared error type of one
word named as the type (`type NotFound error { NotFound }`) is a compile-time error naming `error NotFound` - raising it
is how it is declared. The prelude raises no error by name: its errors are declared in sets, since its names are
reserved everywhere (D3a). A name raised that is **one edit** from another error of its module (case-insensitive edit
distance at most one, and within a third of the word, B11) is taken for a misspelling: a compile-time error naming the
other, with did-you-mean - the other a declared error type or set, or a name raised more often (as often and raised
first) - unless a function raising it names it after its `?` (`fn f() ? NotFond`), which says it is meant.
An error raised by name may **carry a payload** (T19b), its fields named by the raise: `error NotFound(path)`, `error
OutOfRange(index = i, limit = n)` - an argument that is a bare name is a pun, the field named as the name is, any other
is written `name = value`, and an argument with neither is a compile-time error naming the form. The module's **first
raise** of the name (source order) settles the payload: its fields' names and order, and their types - each value's own
(a literal's, T6a), a reference's referent (the field holds its own copy). Every other raise gives the same names in the
same order, each value fitted to its field (E12) - other names, or another count, are compile-time errors naming the
first raise's fields. The rest is T19b's: the payload holds values only, is read where the error is named (`catch
NotFound e { e.path }`), and `$e` renders it (`NotFound("conf.toml")`); written as a value the error is called with its
fields by position (`e == NotFound("a")`).

**R3a (raising a held error).** `error e`, with `e` an error value (T20) - a local, a parameter or a global holding
one, the name a catch clause gave the error it took (R11b) among them - raises the error it holds, its type and word, with the payload it holds (T19b).
It is held to the enclosing function's set as `error T.WORD` is (R3): every error `e` can be there - its set, less what
a test of `e` has excluded (T20) - must be in a written set, or is taken on by an inferred one (R1a). Raising a value
that holds `null`, no error, stops the program as a failed check does, `FILE:LINE: raised a null error` (S18a); in a
test it fails the test.

**R4.** Executing an `error` statement immediately ends the enclosing function, producing that
specific (type, word) pair as its result, in place of a normal `return`ed value — see §7.3. In a
constructor this ends the construction: no instance is produced at all, and no field declared after
the statement is ever evaluated (§9.3 C6).

### 7.3 Return convention

**R5.** A function that can fail (R1, R1a) returns, conceptually, either its success
value (if it has a `ret-type`, §3 D8) or one specific word of
one specific declared error type — never both, and a function with no `ret-type` and a nonempty
error union returns either nothing (success) or an error.

**R6.** Concretely, such a function's result is a `(code, payload)` pair: `code = 0` means success,
and `payload` (present only if the function declares a `ret-type`) holds the success value. A
nonzero `code` identifies an error as `(typeOrdinal << 16) | wordOrdinal`, where `typeOrdinal` is
the 1-based position of the produced error's type within *this function's own* `error-list` (R1:
a written list left to right, an inferred set in R1a's canonical order; several words of one type are one entry, R1c),
and `wordOrdinal` is the 0-based position of the specific word within *that error
type's own* declaration (T19, left to right). These ordinals are local to one function's own
signature and one error type's own declaration; the same error type/word pair may have a different
`code` at a different call site with a different declared `error-list`.

**R7.** A function with no declared errors at all - none written, or an inferred set (R1a) that turned out
empty - has no `code`; its result is simply its success value, or nothing.

### 7.4 `try`

**R8.** `try` handles what **fails as written**: a call whose function or constructor can fail (R1, R1a), and an
operator whose method can (E31). A fallible call or operator not under a `try` is a compile-time error. One `try`
covers **every** such call and operator in its operand (E24) - the arguments, a chain (`try f().g()` covers both
calls), an operator's operands (`try a.Get(k) + b.Get(k)`) - but not inside a lambda written there, which is a
function of its own, and not what a `try` or a `!` inside it covers: **every `try` covers something no `try` within it
covers**, so `try (try f()) + 1` is an error at the outer one. A `try` covering nothing that can fail is a compile-time
error - except in a generic's body
(G16), or a walk unrolled over a list known while compiling (G33, checked once per element), where what a call can
fail with may differ between instantiations (R1a) or copies: there a `try`, and a clause naming
an error, may cover nothing in one instantiation and something in another, and covers nothing where it covers
nothing. `try` never turns a check on:
an index, a slice, arithmetic and a conversion under `try` behave exactly as written without it; a check is a call that
can fail (E15a). A spawned call (§6.8 P4) and a `join` block (P4c) are tried on the same
terms: whatever can fail is written with `try`, and nothing else is. Where nothing names what a `try` lets
through - a function with no `?`, a lambda whose expected type (D16a) writes no errors - its clauses must take all of it, except in a `test`
body, where what is let through fails the test (S16).

**R9.** As an **expression** (`try-expr`, §5.9 E24, only where a value is expected): evaluates the
operand; if it produced its success value, the `try` expression's value is that; if it produced an
error, the *enclosing function's* execution ends immediately, re-producing that same error as the
enclosing function's own result (re-encoded under the enclosing function's own `error-list`
ordinals, R6, since the two functions' declared error-lists need not agree on ordering). This form
requires the enclosing function's own error union (R1) to include, for every error type the operand
may produce, either that whole error type or (see R11) every one of its individual words - an inferred set
(R1a) takes it on.

**R9a.** A catch clause in **value position** — one of a `try-expr`'s own clauses (E24) — ends one of two
ways, and the expression's value on the error the clause handles follows from which:

- its block **provably leaves** — by the structural rule of D10a, where additionally `break` and
  `continue` count as leaving (they leave the expression as surely as `return` does). Then no value is
  ever needed on that path: whatever the `try` was to initialize or be assigned to is never reached.
- it ends with **`default d`**, and the expression's value is `d`, evaluated after the clause's block (if
  it has one) runs, and only then — never on success, and never for an error another clause handles.

A clause in value position whose block does not provably leave must have a default, and a clause whose
block provably leaves may not (the default could never be the value). A `default` belongs to the clause it
is written in; one written directly after the tried operand, outside any clause, is a compile-time error —
`try f() catch default d` is how a value for every error is written. What a default covers is therefore
always what the clause to its left names.

A `try-expr` carrying clauses is a **value** - the element, say, or what a clause gives - and so is a field or an
inline element of one reached through no reference, `(try a.Get(i) catch default v).f`: never a place. Assigned into,
incremented, or given for a writable reference parameter or receiver (E31b), it is a compile-time error - what was
written would be kept by neither.

- Each default is an `expr` taking the **whole expression after it**, as the `try` does (E24) - up to its end, the next
  clause's `catch`, or a `,` where several are written: `try f() catch default n + 1` gives `n + 1` on an error, and
  `catch default "none: " + $k` the joined text. To use what the `try` gives in a larger expression, the `try` is
  parenthesized: `(try f() catch default 0) == 3`.
- There is **one default per result**. A call returning several results (D8c) takes as many defaults,
  separated by commas — which is written only where the `try` is the **entire** value of a destructuring
  (S4b) or of a `return`: `n, m := try f() catch default 3, 2`. Anywhere else a comma ends the expression,
  so `g(try f() catch default 3, 4)` passes `3`-or-the-result and `4`. A count that does not match the
  results is a compile-time error, as is a default for a call with no success value.
- Each default must fit its result's type (E12), with that type seen from the enclosing function: each of
  the callee's scope variables replaced by the scope the call bound it to (O17/O18). A result that is a
  reference follows the ordinary rules for putting a reference in a variable, and since a reference never
  narrows (O25) that means its default must live in **exactly** the scope the result does - the scope it **lands** in
  (O18a), so the check is made once the statement has placed the result: `keep = try f() catch default d` asks `d` to
  live where `keep` does, and `return try f() catch default d` asks it to live in the result scope — so both
  outcomes have one scope, and whatever receives the value treats it exactly as it would the call alone.
  `null` has no scope and always fits; a temporary has none of its own and is built in the result's scope
  (E12c). A by-value result that holds
  references (a struct or payload carrying scope variables) takes any default of its type: one built there is built
  where the call's result is, and one naming existing storage - `try validate(t) catch default empty` - is a copy whose
  references are judged where the result lands, as an assigned value's are (O25h): what it refers to outlives that.
- A checked index `a.Get(i)` and a slice `a.SliceOf(lo, hi)` can fail only with `ArrayError.OutOfRange`
  (§7.6), which a clause names or takes with an item-less `catch`: `try a.Get(i) catch default -1`. The
  expression is then a value, never an lvalue.

**R10.** As a **statement** (`try-catch-stmnt ::= "try" expr catch-clause { catch-clause }`):
evaluates the operand; if it produced its success value, that value is discarded (the statement form never
binds one — see §7.5) and control continues after the statement; if it produced an error, the first
clause that handles it runs (§7.5) and, if its block does not leave, control continues after the
statement. The error is not a value of the block; a clause may only name it, for use in the clause alone (R11b). A clause
of a statement has no value to give, so it always has a block and never a `default`. `try join { ... }` (§6.8 P4c) is
this statement with a join in place of the call, and a spawned `try` without targets (P4a) takes clauses on these
terms too, run on the task's thread.

### 7.5 `catch`

**R11.** `catch-clause ::= "catch" [ catch-list ] [ IDEN ] ( ":" line-stmnt | [ block ] [ "default" expr { "," expr }
] )`, with at least one of the block and the default written, or a one-line body (S1b: `catch NotBuilt e: why = $e`,
exactly the block holding its statement, with no default after it), where `catch-list ::= catch-item { "," catch-item }` (on one line) and
`catch-item ::= IDEN { "." IDEN }` — a type name, optionally preceded by one or more alias hops and/or
followed by `.WORD` to match only that one word; without a trailing word, the item matches every word of
that error type; an item naming a named set (T19a) matches everything the set stands for (`catch LoadError`), and one
naming an error-set parameter (G1a) everything the set it is bound to holds - nothing, for the empty set, a clause
covering nothing in one instance of a generic and something in another (R8). Several
`catch-item`s make one set, as an `error-list` does in a signature (R1) - separated by `,`, on the clause's line (`catch
A, B.X`). A clause may begin on a line after the one before it. An `IDEN` after the items, with no `,` before it,
names the error the clause took (R11b); `catch e { }` with no items is one bare name that names no error type, read as
that name.

**R11b (the error a clause took).** `catch os.Error e { ... }`, `catch os.Error, ParseError e { ... }`, `catch e
default ...` name the error the clause took, for the clause - its block and its defaults - as a for-in names its
element. The name is an error value (T20) whose set is what the clause took: the words of what the tried operand can
fail with that the clause's items name (everything left, for a clause with none), less what earlier clauses took. It is
never null, and holds the payload its error carries (T19b), its own copy made where the name lives - so `catch
ParseError.Bad e { e.line }` reads it at once. It is used as any error value is - compared, narrowed, matched, rendered,
passed, stored, captured, raised again - and is copied where it goes, so a value taken from it outlives the clause
(`last = e`, `l.Push(e)`). The name
itself is never assigned: assigning to it is a compile-time error naming a local of its own (`x := e`). It is declared
as any local is (D3, D3a: it may not reuse another's name), a clause that never uses its name is a compile-time error
naming the clause without it, and `try e` is an error naming `error e`. The name holds the error's code under the
clause's own set (R6), recoded where the clause is entered.

**R11a.** A `try` may carry **several clauses**, and an error runs the **first** that handles it, in the
order written. A clause with no `catch-list` handles every error no earlier clause did, and so may only be
the last. A clause every one of whose items is already handled by earlier clauses could never run, and is
a compile-time error.

**R12.** Unlike every other alias-qualified position (§4.4 M8's clean `alias-chain IDEN` split), a
`catch-item`'s own dotted identifiers are genuinely ambiguous by shape alone: `IDEN "." IDEN` could
be a same-module `Type.WORD`, or a cross-module `alias.Type` (whole type, no word). This is resolved
identifier by identifier, left to right: at each point where a next identifier names a real import
of the module reached so far, it is consumed as a further alias hop (exactly as an ordinary
`alias-chain` would be, including that hop's own visibility requirement, M9); this only ever stops
- when the next identifier does not name such an import, or
- when only one identifier remains (nothing left to treat as an alias hop),

at which point whatever remains — one identifier (a whole type) or two (`Type.WORD`) — is resolved
as such in whatever module the walk arrived at. This is the same principle §4.4 already relies on
(an import alias and a type name never share a namespace within one module, M8, so wherever an
identifier could be read as a further alias hop, it is).

**R13.** An error no clause handles propagates exactly as the bare `try`-expression form does (R9) — in
a statement and in value position alike, whether or not any clause has a default: it requires the enclosing function's own error union to cover it.
An error type every one of whose words is individually caught (or that is caught as a whole type) is
fully handled and does not need to appear in the enclosing signature at all — this makes
`try`/`catch` usable even where there is no enclosing error union to propagate into (a `test { }`
block, a `destruct { }` body, or a function or constructor that declares no errors), as long as
nothing actually escapes uncaught.

**R14.** Coverage (R9, R13) is judged at the level of the called function's own
`error-list` (R1) - the words it names, or, where it names a type whole, every one of that type's words, even if the
callee happens to only ever produce a subset of them internally. A callee written `? ListError.Empty` is covered by
`catch ListError.Empty` (R1c); catching a word the callee's set does not hold is a compile-time error, as catching a
type it does not name is (R13). A named set (T19a) as an item is an error only where nothing it stands for can come
from the operand.

### 7.6 The prelude's errors

**R21 (tried statements).** `try-store-stmnt ::= "try" ( lvalue assign-op expr | increment ) { catch-clause }
STMNT_END`, where `increment` is one of `x++`, `x--`, `++x`, `--x`. The statement handles what fails in it as written
(R8): a fallible call in the target or the value, and a declared type's `SetAt`, `At`, `Plus`, `Inc` ... when its
method declares errors (E31) - there must be one. Its clauses are a statement's (R10): one that takes an error runs its
block and control continues after the statement; an error no clause names propagates.

**R20.** The language checks nothing at run time that a program does not ask for by a call that can fail (E15a), so it
raises no error of its own but these, each declared in the prelude as an ordinary error type: `CaseError.WrongCase`
from an `as` that does not hold (E32), `CaseError.NoCase` from an enum's `From` (T17e), `Exhausted.End` from an
iterator that has run out (S9a), and `ArgumentError.Invalid` from a call whose requirement is false (D17). The methods
it supplies fail with the prelude's errors too: `Get` and `SliceOf` with `ArrayError.OutOfRange` (E16d, E16c), an array's `Min` and `Max` with
`ArrayError.Empty` (E39), and `Narrow` is the prelude's own (E26b). A function letting one through names it in its `?` (or infers it, R1a), and a
`catch` names it, or one of its words.

**R22.** Every failure a program can handle is an error of a declared type with a word (R3), or one raised by name
(R3b) - there is no error
without a type. What the language guarantees instead of an error - a failed `assert`, `unreachable`, a
slice or a length out of range, running out of memory, a task that cannot start - ends the test or
the process (§6.6) and is never an error. The standard library holds itself to this: a function that can fail on its
arguments (an index out of range, an empty collection, a closed channel, a bad base) fails with an error declared
beside it, and none ends the process on a caller's mistake.

### 7.7 No flags beside values

**R23.** A `Bool` among several results (D8c) - `fn find(k K) V, Bool` - is a compile-time error naming `? E`: what
can be missing or fail says so with an error and its caller's `try` (R8), never with a flag beside the value. So is one
in a function type's results. A struct holding a `Bool` among its fields is a value of its own, not a flag beside one.

**R23a.** A function or method giving a `Bool` that also writes through a reference parameter - a parameter written
`mut T&`, its receiver aside (a method's `Bool` says something of what it acts on: `s.Add(x)` whether it changed) - is
a compile-time error naming `? E`: an out-parameter and a success flag are a value and an error. So is a function type
of that shape. An `extern fn` and an `export fn` keep C's conventions (X1, X13) and are neither's.

## 8. Scopes

This section specifies scopes, the scope a reference-shaped value lives in (distinct from the marker's purely
type-level effect, §2.9), the allocation model for reference-shaped values, and the static compile-time check
that constrains how a scope tag may flow from one place to another.

A scope is **never named and never written**: no marker or call says where a reference lives. The compiler
places every value in the shortest-lived scope every use of it allows (O28) - the rules below are what that placement
must satisfy, and a program they cannot be satisfied for is refused with an error naming what to write instead.
Every scope a function can relate to is reached through one of its own parameters or through its result.

A scope tag is a **claim about lifetime**, not a record of where a value was allocated: it says the value is
valid at least until that scope closes, and O25 makes the claim exact for every reference.

The marker's `&` denotes scope-tagged heap indirection. It is not an address-of operator and not a borrow:
this language exposes no pointer type and no way to take the address of a value (there is no unary `&`, E5),
and the check specified in §8.4 is a scope-containment check, not a general borrow check — it constrains
which scope a value may flow into, never how many live readers or writers a value has.

### 8.1 Scopes

**O1.** A **scope** is a nested, strictly last-opened-first-closed (FILO) region that every
reference-shaped value (T24) belongs to. Every reference-shaped value belonging to a scope becomes invalid
when that scope closes.

**O1b.** The program has one more scope, opened before any global initializer runs and never closed.
Whatever a global's initializer builds is built there, so a global may hold a reference (or an array) that
lives as long as the program; and what a call builds into a scope variable a global's referent determined (a
result borrowed from it, O13) is built there too. So is a temporary a function assigns to a global, or into a field
or element reached from one - a global's referent and everything it holds live in the program's scope - and anything
already living somewhere that is stored there must live there too: a global's, or something built there - and a
value copied into a global value holds what lives there when its references do: a parallel assignment's value, built
there and held before it is stored (`GV, k = VH(Node(i)), k`, S4c), as `GV = VH(Node(i))` is. Storing
anything shorter-lived is a compile-time error - a function value is never shorter-lived when it names a function
or is a lambda capturing nothing, being made once for the whole program (T21). What lives where a scope variable says
(a parameter's referent, what a by-value parameter's payload refers to) stored there is the callers' obligation that it
live in the program's scope (O10b), so what they build for it is built there: a global keeps it, and a global never
lets go. A global passed as an argument
determines the callee's scope variable to be the program's scope (O25e): an element pushed into a global list is built
there. Each thread reaches the program's scope through a part of it of its own (§6.8 P2). The destructors registered in
it run as the program ends normally - `main` returning, or an error escaping it once it is printed (B5) - the last
registered first; not at `os.Exit`, an abort or a signal (B5b). Its storage goes with the process.

**O2.** Every **block** (§6.1 S1) implicitly opens a scope on entry and closes it when the block ends — a
function or test body included, that being its outermost block. The outermost block's scope is the
function's **own** scope. No scope is an expression, and none has a written name (T23).

**O2a.** Block scopes nest, so they are **ordered by nesting**: an enclosing block's scope outlives every
block scope within it, and every scope a function receives from its caller (O3) outlives all of them. A value
tagged to an inner block's scope therefore cannot flow into anything declared outside that block, by O10's
ordinary containment rule and with no rule of its own.

A block's scope closes at the block's end and at every other exit from it: a `return` (`error` and a
propagating `try` included, both being returns), `break` and `continue` - in each case after the block's
deferred code has run (§6.9 S19a), so deferred code may read what the scope holds. `unreachable` and a
`noreturn` call (§6.6) end the test or the process; scopes left that way are closed by the unwinding §6.6 describes, or not
at all.

**O2b.** The cost of a block scope is paid only where it is used. A scope is a chunk-list head that stays
empty until something allocates into it (§8.7), so a block that allocates nothing costs an empty header
and a close that finds nothing to reclaim. What it buys is that an allocation inside a loop body is
reclaimed each iteration rather than accumulating for the whole call.

**O3.** A function receives scopes from its caller as **scope variables**, which are implicit and never
written:

- one per **reference parameter** (O4b) — "wherever this argument lives";
- the **result scope** (O13) — "wherever the result is put", for a function whose result is built there.

A constructor has the same two kinds (§9 C2c): one per reference parameter, and the scope the instance lands
in. An enum case's payload parameters are reference parameters in this sense (T17c).

Each scope variable is bound afresh at every call (§8.6). Neither lengthens the function's own lifetime: the
function still opens and closes its own scope exactly as O2 says, and a scope variable is a separate region
the body reaches only through the variable or result it belongs to.

### 8.2 Scope tags

**O4.** A reference-shaped type (T24) carries a **scope tag**, inferred (O28) and never written. Where it is not
inferred further, a position gives it:

| position | its scope |
|---|---|
| a parameter | that parameter's own scope variable (O4b) |
| the result type | the result scope (O13) |
| a local | its block's (O25a) — `x := e` instead takes `e`'s scope, and the inference may place it longer |
| a constructor field, or an element/field of something reference-shaped | its container's scope (O5, C2d) |
| a bare-pun field | the instance's scope, as any bare field (C2d) |
| a generic type argument | its container's scope (G11) |

**O4a.** Where a value lives - the scope its tag names - is:

- for a reference: the scope its referent lives in — its own tag's scope;
- for a value: the scope references stored into it go into — the block it is declared in, or the function's
  own scope for a value parameter;
- for a global: the program's scope (O1b).

**O4b.** Every reference parameter is passed together with the scope its referent lives in, as an anonymous **scope
variable** of the signature. An argument determines it (O17); a temporary argument is built where the call's other
rules put it (O18a); the function may allocate into it and store references through the parameter; and any relation the
body needs between it and another scope is an obligation its callers discharge (O10b, O10c). A method's receiver is
such a parameter. The hidden scopes are passed in the parameters' order, the receiver's first.

A parameter passed **by value** whose type holds references (T17c, C2d: a struct, enum or array value holding them,
or a type variable bound to one) has a scope variable too: where the references it holds live,
bound by the argument - an existing value's references' scope (O25h), or, for a temporary, wherever the call places
it. A reference read out of the parameter - a field, an element, a payload bound by `match` or taken by `as` - lives
there, never in the program's scope nor in the function's own: a temporary stored through one (`fn grow(b Box) {
b.n.next = N(9) }`) is built in that scope. So a callee may build into a by-value parameter's scope variable as into a
reference parameter's - wherever something can be stored through what the parameter holds (O25g), decided by its type as
a reference parameter's is by its permission, whether its body writes the parameter itself or not - and an argument
whose references live where the caller cannot say (O12, a field with a binding of its own, O23a) is not passed for one
(O25e). A by-value result handing such references back is O14c's obligation.

**O5.** A scope tag has no effect on type identity (T27) and does not change which operations (field access,
indexing, calls) are valid; it only constrains where the value may be allocated (§8.3) and where a reference
to it may subsequently flow (§8.4). A tag reached through a container — a field, an element, a payload,
a type argument — is the container's scope, unless the inference gives a field a binding of its own (O28).

### 8.3 Allocation

**O6.** A value with no storage of its own — a temporary (§5.3 E12c) — is allocated at the point it is stored
into a reference-shaped slot: a variable declaration, an assignment, a function argument, a return value, or
a field or element of a larger value being itself allocated this way. The scope it is allocated into is the
slot's scope as O4 gives it and O28 places it, bound at the relevant call (§8.6); a nested slot's scope is never
independent of its immediate container's.

**O7.** An array's storage (T11) is always allocated this way, whether or not the array carries a marker:
`Array<T>(n)` (§3 D14) is built in the scope of whatever it lands in, and only fixed storage (T7d)
is laid out in place - in the value holding it, or, for a local, in storage of the local's own, which an
implementation may set aside in the local's block's scope (unobservably, since it lives exactly as long).

**O8.** Closing a scope (O1) reclaims every allocation made into it. Beyond O8b, this specification does not
guarantee when or by what underlying storage is reused: it is valid until the owning scope closes, and invalid
after.

**O8c (nothing earlier).** Nothing a scope holds is reclaimed before the scope closes, except what O8d reclaims:
storage a place let go of while it was that storage's only holder. So what a loop puts into a scope that outlives the
loop stays until that scope closes, unless the loop puts it into a place that lets go of it again: a field of a struct
declared outside it replaced each turn (the old value's storage stays where the struct lives), text sent through a
channel that outlives it (built where the channel lives, std/chan), an element a List removed (`Pop`, `RemoveAt`). A
loop meant to run indefinitely builds what one turn needs in its own body, reclaimed each turn (O2b), and reuses what it
keeps: `List.Clear` and `StringBuilder.Clear` empty a container and keep its storage.

**O8d (letting go).** A **place** is
storage that holds a value and can be given another: a local, a field, an element of an array or a collection, a
global. A place **lets go** of what it holds when it is assigned (S4), when the entry holding it is removed (M19d's
`RemoveAt`, `SwapRemove`, `Remove`, `Clear`, `Truncate`), for a local given something moved out of a collection
(`Pop`, `TakeAt`, `SwapTake`, `Take`), when its block is left, and, for a value with a destructor held by value (O15),
where that value is ended - its holder's block left, a store over it, its collection ending it - right after its
destructor has run. What it held is reclaimed then - not when its scope closes - when the place was its **only
holder**:
1. it was **made for the place**: built there (a constructor call, an enum case, an array, a literal, text rendered or
   joined, a call's built result, O13), `null`, constant data (T25d), or nothing at all (a local declared with no
   value, D13d, before its first assignment); or moved there from a place that was its only
   holder (a collection's `Pop`, `TakeAt` or `Take`, and the last use of a local given one); or handed on into it - by
   a by-value parameter of a unique type, moved (T13b), through any number of calls and constructors - from an
   argument made for it at the call that began the chain;
2. no reference into it - to it, or to anything built where it lives - was **stored anywhere else**: in another place,
   another value of the same place included (each value is its own: a node one holder holds linked from another
   holder's node is stored elsewhere), a global, a closure kept past the call that made it, a task, or a call that may
   keep it (O10b, O26a);
3. nothing it holds is reached by more than one thread (§6.8): the place is given no value and lets go of nothing in
   a task's code (a spawned call and all it may call, every destructor, `Str`, `Eq` and `Hash` among it) on storage
   the task did not build - code given only plain values, or references it cannot write through to values holding no
   reference beside their own arrays, reaching no global, writing through nothing it is given, calling through no
   function value and starting no task, builds every value it lets go of itself, on the thread running it, and lets
   go of what it likes; no let-go of it runs in a `join` block's code - all it calls included - whose tasks may reach
   the spawner's storage: one handed a reference, or a by-value argument holding one beside the arrays it owns (a
   by-value argument a task's callee keeps nothing of is the task's own copy), one storing its result into anything
   but a local, or - any task of the program - reading or storing into a global that may reach the place: the global's
   own place; a field's or an element's place of a type a value of the global holds, by value or through a reference;
   a place whose value holds by value a type a reference in the global names; and every place where the global's type
   holds a function value, an `any` or a type variable. A global that is not `mut`, whose initializer reads and stores
   into no global and calls through no function value refers only to static data or what its initializer built, held
   by no other place: it reaches no place where its type holds no writable reference, else only the field and element
   places of the types it holds. The store into a spawn's target (P1g), made on the
   task's thread, is a let-go of the target's own place there; what the task built for the target, in a stand-in the
   join's wait hands to the spawner (P2), is the spawner's from the wait on, so the places that value holds keep only
   where the join's own code lets one go while its tasks run - unless it is built where no wait hands it over: in a
   scope found while the program runs, in the program's scope, or by a clause's default (P4a) that builds and may build
   beside its value (its clause writes through what it captures, reaches a global, calls through a function value or
   spawns) - a default is built where the task's result would be and handed over with it: for one target, a local, in
   its storage; for several, where the call's results land. But a
   target that is a local declared outside a loop the spawn is in, given values by its declaration and by spawns alone,
   whose every task writes it - none fails into its join (P4d leaves it unwritten, its old value still to be read) and
   no clause gives it a default that is existing storage - is let go of by the **spawner, at the spawn**, before the
   task starts: judged as an assignment's let-go at that point, against its own join's tasks reaching the spawner's
   storage (not against what they build), its new value made for it - built where its place is, in storage the task is
   handed whole and builds into alone until the wait. After the wait a join's tasks reach nothing. Only code an entry of the program reaches - `main`, a method, an export, a
   function value, a test, an initializer - starts a task. A program with a task whose code is not known (a lambda or a function value spawned, a task calling
   through a function value or an `any`) frees nothing early, nor does one giving a C function a function value that
   is no export fn. In a program C may call back (X12) - one giving an export fn to a C function (X13), built as a
   library (X14), or linking C of its own that may name one (a `.c` import, a `link`, X9, X21) - each export fn C may
   call is a task's code: C may call it from a thread of its own, beside any of the program's code, with no join
   waiting for it, so where one calls code not known nothing is freed early; where one reaches a global, every place
   that global may reach keeps (judged as a join's tasks reaching a global are); and what its code lets go of on
   storage it did not build keeps. A call of C there that may call an export fn back (all C but the C library's
   input and output, text, memory and time functions) is a call of each export fn C may call: it lets go of what they
   let go of, and of anything only where one may. `os.RunOnStack`'s function, run on a thread of its own while the
   call waits and nothing beside it, is the call `f()` would be;
4. nothing it holds, nor anything built where it lives - an instance a constructor builds and no reference takes
   (O16) among it - is an instance whose destructor is still to run (O15) - but a value held by value, ended where its holder lets go of it, is reclaimed right after its destructor runs, where
   no value of its type (or of a type holding it) is ever registered with a scope (O16) and no test build may run its
   destructor where a failed check unwinds (S16) - its destructor then runs only where a holder lets go, each a call
   whose let-goes are judged there;
5. the place can let go again before its scope closes: it is let go of in a loop, or in a function that can run again
   while the place lives;
6. no reference read from what the place holds is in use across a call that may make the place let go.

A **value owning storage held in place** - a `Vec`, a `Map`, a `StringBuilder` held by value in a field, a `Map`'s
value, a local of the function given another value somewhere in its body (`v = mk(k)` each turn), or a mutable
global given another value in a function (`cache = v`; its initializer's value is one of its values) - is a place's
value as a referent is: what it owns (its arrays, and what is built where they are) is reclaimed when
the place lets go of it, under the same conditions, made for the place meaning all of its storage built for it, and
nothing else is built into it while the place holds it - so a value of it changed in place (a store into it, a writable
reference to it handed to a call) makes the place keep, and so does a value holding it made with no store into the place
(a copy of a struct, a `Map` or an array holding it; a value a call hands back as a view, copied where it is kept, D9h -
but not a constructor's instance viewing only storage made for the call - text rendered, a fill, another constructor's
instance viewing nothing, each built where the instance lands - or unique values moved into it, which it owns), and a local's value handed back. A constructor's instance viewing what it is given that a struct local is
declared with, copied where it is kept (D9h), is that local's value made for its candidate parts, as at a store into a
struct held in place: the copy is built for them (`d := Doc(""); d.text = d.text + $i` each turn holds one text). A local whose copy at its last mention is such a place's whole new value, by
a statement of the very block declaring it (`v := Vec<I64>()`, pushes, `h.d = v`), is built for the place from its
declaration - its value, and what the calls given it build where it lives, built where the place's next value is - and
moved into it (D9i): that is the place's value made for it, and the local's reads are reads of the place's value, so a
view of it kept or in use across a let-go makes the place keep, and so does a call changing it that cannot build where
it is built. A value made for an owner held in a part of a struct - a `Map` entry's `Vec` value beside its text key -
is that part alone: what the struct's other parts own is built where the struct would have been, never reclaimed
with the part's old value. A text part of an entry of the prelude's - a `Map` entry's key, its value - is a value made
for its own place and built alone, whatever else the entry owns: a key beside a `Vec` value is reclaimed where the entry
is removed, a text value where a `Put` replaces it or the entry is removed. So is an array's text element (a `String` of
an `Array<String>`, a `Vec<String>`'s buffer): each value built alone, reclaimed where the element is given another -
`a[i] = v`, `SetAt` - or removed.
A collection's **own storage** - a `Vec`'s buffer, a `Map`'s slot arrays, any array of a run-time length a struct holds
by value - is a place too: what the collection's growth replaces is reclaimed as it grows, where the conditions hold -
no view of the old storage in use across the growth (`View()`, `Ref()`, an element's reference, condition 6), every
array it is given built for it with no element reaching into its own storage - whatever holds the collection: a local,
a field, an element, a value a place reclaims whole (what that value grew while it was built is reclaimed with it). An
array of it not built for it - a copy's, built where the copy lands; the first array of a value built whole for a place
that reclaims it whole - is reclaimed with what it was built in (condition 1), so neither a copy nor such a holder makes
the place keep. Such an array held by value, through no reference, in a value stored or read whole is that value's own,
no reference into it kept elsewhere. An element owning storage only so - as arrays of plain values a collection holds
(an `Array<Vec<I64>>`'s) - lets go of them where it is given another value (`a[i] = v`, `SetAt`).

A reference read from what a place holds that is still in use after the place lets go - in the function holding the
reference, or across a call that may make it let go (condition 6) - makes the place keep what it lets go of. Condition
6 is of the value let go of: a view of another value of the same place - another `Vec<I64>`'s buffer - is none, and the
compiler tells the two apart where the function's text shows it: a view of a local's own storage (a local by value,
holding no reference, reached by nothing but its names there - never stored, captured or kept by a call as a
reference, never moved out) is in use across a let-go only where that let-go's call or place names the local or a
local holding a view of it (`for x in base: other.Push(x)` keeps nothing of `other`'s growth). Where a view is in use
across its own value's let-go the place keeps for every value - a place is decided as one. Each
condition is the compiler's to prove, over the whole program: where a fact it needs cannot be shown - a body not known
(a function value, an `extern` - which, in a program C may call back (condition 3), may call any export fn C may call,
X12, but the C library's input and output, text, memory and time functions, which call nothing back - so a place one
may let go of is let go of across it), a cycle of calls not settled - the place keeps, as O8c says;
nothing is reclaimed on a guess, and no fact is taken from a fixed point not run to its end. A call through a function
value is judged by what is known of it (T21c, T22): where every function it may be is followed (T22a) - a value made in
the function, a lambda or a function written as an argument - as direct calls of those; through a parameter the body
never assigns, as each call of the body gives it (`apply(xs, fn(x): return x * 2)` lets go of what the lambda does,
through any number of such calls); through what a lambda captured - a parameter of its maker's, or a capture of the
maker's own, never assigned - as the maker's call through it, where the lambda is written as an argument
(`a.Sort(fn(x, y): return less(y, x))` lets go of what the `less` each call of the maker gives does); else it may keep any argument and let go of anything - but where its type promises
`pure` and it is given nothing that may write (a writable reference, a value holding a reference), it lets go of
nothing. A generator (D18) lets go
as a function does, its `yield` giving a value as a `return` does - and a `yield` is a call that may make any place let
go, for what its frame holds across it: its consumer runs what it likes before the next `Next()`. What the
generator was given is held by it for as long as it can be resumed (D18b); what its frame holds when a walk stops part
way is reclaimed with the scopes the frame holds.
An error leaving a block reclaims what was made in it as its other ways out do, after its `errdefer` code (S19e). Which places keep, and why, `-memory` reports (B18). Reclaiming
early changes no value a program can read, runs no destructor (O15), and is not otherwise observable: a program's
memory use is the only way to see it. Which places are sole is the whole program's decision, and it holds in the code
of every module alike: a module's object (B3i) carries each of its sites both ways - the value built in a region of
its own and released at the let-go, or built and kept as any value is - and reads the decision as a constant the
program defines when it is linked, so the object is the same in every program that uses it.

**O8f (the freeing guarantee).** Where O8d's conditions hold, what a place lets go of **is** reclaimed at the let-go;
an implementation may not keep it until its scope closes. The let-goes are a place given another value (S4) - a local,
a field, a global, an element of an array or of a collection (`v[i] = x` through `SetAt`, a `Map`'s `Put` replacing a
value); an entry removed from a collection (M19d's removals), and the value a removal hands back (`Pop`, `TakeAt`) where
a statement drops it or the block of the local holding it ends; a collection's growth replacing its own storage, wherever
the collection is held; a block or a loop's turn left (O2b); and
a value with a destructor ended where its holder lets go of it (O15). A place keeps what it lets go of only for a
condition of O8d's - storage not made for it (1), a reference into it kept elsewhere (2), a thread or C that may call
back (3), a destructor still to run (4), a view in use across the let-go (6) - or where a fact the conditions need
cannot be known: a call through a function value none of whose bodies is followed and whose type promises no `pure`
(T22a). A module compiled on its own is no exception (it frees as the program decides, O8d), nor a function value
followed. A let-go the implementation does not follow - kept for none of these - is a **gap**: `-memory` names each,
and `-memory -check` fails the build on one (B18a), so a program building under it frees at every let-go this rule
names. An element's let-go reclaims what the old value owns at every depth a Vec or a Map holds it - each live element
of a Vec of text, of a Vec of Vecs, in turn, each live entry of a Map (its key and value), then the buffer. Reclaiming is
unobservable but in memory, as O8d says.

**O8a (allocation alignment).** Storage a scope hands out for an array's elements is aligned by its own size: 8 bytes
below 32, 32 bytes from 32 up to 64, and 64 bytes at 64 and above - and at least as its element type is, where that is
more than 8 (an integer of 65 to 128 bits, T4a, and what holds one, are aligned 16: an `Array<I128>` of one element is
16-aligned). This is enough for the vector types a machine's
SIMD unit loads, and for a cache line, so an array large enough to be worth vectorising is always aligned
for it without anything being written at the declaration. Storage for any other value - a struct or an enum an
instance of which is made in a scope, a lambda's captures, a value too large for a frame - is aligned as its type is
(§3.2), and to 8 bytes at least, so instances of one type made one after another lie their size apart.

Alignment beyond 64 bytes is not expressible (see also §11 X3a, which states the same ceiling for a
foreign type reached through an array).

**O8b (reuse and return).** Storage a closing scope reclaims is kept for later allocations on the same thread, and an
allocation reuses kept storage of a suitable size whatever order it was reclaimed in - so a computation repeated, a
loop's body or a function called again, settles at the memory one repetition needs rather than growing with the number
of repetitions. What a thread keeps is bounded by an eighth of the machine's physical memory; storage reclaimed beyond
the bound is returned to the operating system, what has gone longest unused first. Storage of a region (O8d) released on a thread other than the one that made it - a joined task's result
the spawner lets go of past the join (P2) - goes back to the thread that made it, which reuses it before any storage
every thread shares: a loop of joins keeping its tasks' results settles as one thread's loop would, rather than the
spawner keeping what it released while the workers ask for more.

A worker thread whose task has finished (§6.8 P1e) keeps no more than a small part of that while it waits for another
task - 1MB, or a sixty-fourth of the bound where that is less - and the rest is kept where every thread can reuse it,
under a bound of its own of the same size and returned to the operating system the same way; an allocation its own
thread's storage cannot serve reuses that before asking the operating system for more. So what a finished task used is
there for the thread that joined it, and what idle workers hold stays small however many there are. This happens before
the task is reported finished (P1e), so it is in place by the time its `join` lets the spawner go on. A worker that
retires (P1f) returns what it holds to the operating system instead.

### 8.4 The static scope check

**O8e (instances of a generational type).** An instance of a generational type (T13d) is held by its **owning
places** - every place holding a reference to it but a weak place (T2d): a field of an instance, an element of a
collection or of an array, a global, a part of a local's or a parameter's value - and reached by the references in use
to it (locals and parameters that are references, values being computed), which are no owning places. A weak place
reads its referent while some owning place holds it and `null` from the moment none does: a store into an owning
place holds what the new value names and lets go of what the old one named, a removal (a `Pop`, a `Remove`, a vacate)
lets go of what it moves out, and a new instance's own owning places hold what it is built with. Where a let-go cannot
be followed the referent stays held until the place's scope closes, which only puts the `null` later, never earlier:
what an instance no owning place holds still holds itself, an element overwritten in place, a value local's parts
once the local is gone, and one instance held by three owning places at once, which stays held. An instance is
**reclaimed** where no owning place holds it and no reference in use may reach it, as the compiler shows: its storage
given back for reuse by a later instance of its size made in its scope, what its own owning places hold let go of in
turn (reclaimed in the same way where nothing else holds it), and every weak place given it reading `null` from then
on, whatever instance the storage then holds. The arrays of a run-time length it holds in place (a `String` field, a
`Vec`'s buffer, one in a struct it holds by value) that were made for it when it was made are given back with it - each
while it is still the one the instance holds (one stored there since, a `Vec`'s buffer grown since, stays until its
scope closes) - unless a view of one may still be in use: a local or a value being computed in use in the function,
which the program compares with while it runs, or one a caller holds across the call (judged over the whole program,
as references are); and none is given back anywhere where a view of one may be kept elsewhere (stored into a place,
captured, held by a generator across a `yield`). The compiler shows it after a store or a removal lets go of the last
owning place holding it, and after the last use of a reference to it (a local, a call's result), where no reference
still in use in the function may reach one of its type other than references compared with it while the program runs,
and no caller of the function holds one across the call - judged over the whole program. It is not reclaimed early
where the program has tasks (O8d's condition 3), where its type, or a type it holds through its owning places,
declares a destructor (condition 4), where a lambda captures, a generator holds across a `yield`, an `any` is made of
or C is given a reference that may reach one, nor where a cycle of owning places holds it; at the latest it is
reclaimed as its scope closes (O8), as any storage is. Where it is reclaimed is unobservable but in memory and through
weak places, which read `null` once no owning place holds the instance in any case. Nothing else a program reads
changes. The
**one-holder rule**: a type the program declares, held by reference in owning places, whose every store into one hands
it a new instance (built there, `null`, constant data, or moved out of that same place) has one holder - no instance of
it is ever held by two owning places at once - a fact of the whole program, which `-memory` reports (B18).

**O9.** Wherever a value already known to be reference-shaped (not a temporary being allocated, O6) flows
into a reference-shaped target of the same type (T27) — an assignment, a variable declaration's initializer, a
function argument, or a return value — the source's scope tag must be **compatible** with the target's, checked
at compile time.

**O10.** A source scope tag `src` is compatible with a target scope tag `dst` — both read from the perspective
of the function currently being checked — exactly when **`src` outlives `dst`**, subject to O25, which
requires the two to be the **same** scope wherever a reference would otherwise be *narrowed*.

Supplying a shorter-lived scope than a target asks for is the dangling-reference case this check exists to
reject. Supplying a longer-lived one is safe for a value that is only read, and is what O25 restricts.

**O10a.** `X outlives Y` holds exactly when one of:

- `X` and `Y` are the same scope (a scope trivially outlives itself);
- `Y` is one of the function's own block scopes and `X` is a scope variable or the program's scope — every
  scope variable is bound to a scope already open when the function was entered, and scopes are strictly FILO
  (O1);
- both are block scopes and `Y`'s block is nested in `X`'s (O2a);
- `X` is the program's scope (O1b), which closes after every other.

No other pair is ordered **by these facts alone**. Two distinct scope variables of the same function have no
relationship known where that function is checked: each is bound independently by the caller. Rather than
reject such a pair, the checker records it as an obligation — see O10b.

At run time all live scopes *are* totally ordered, by O1's nesting; O10a is simply the part of that order
provable from one function's own signature.

**O10b.** *Scope obligations.* When a flow (O9) requires `X outlives Y` and O10a does not establish it, and
both `X` and `Y` are scope variables of the function being checked, the relation is recorded as an
**obligation** of that function rather than reported as an error. A function's obligation set is the
transitive closure of everything so recorded across its whole body, and is part of its signature exactly as
its parameter types are: it is what the function requires of every caller, derived from what the body
actually does. Nothing is written in a signature about scopes (QCB): every relation is an obligation.

A function whose body makes no such demand has an empty obligation set, which is the common case.

**O10c.** *Discharging obligations.* At every call, each of the callee's obligations is translated through that
call's own scope-variable bindings (§8.6) into a relation between the **calling** function's scopes — a binding
to one of the caller's own blocks keeps which block (O2a), so an argument from an inner block does not outlive
one from an outer — and must then hold under O10a extended with the caller's own obligation set (O10b).
Obligations run in either direction between a signature's scope variables, and a relation both ways is an
equality: linking one reference parameter to another's referent (S4f) obliges callers to pass both from one
scope. One that does not hold is a compile-time error at that call, which names the statement in the callee's
body that required it. Because the function's own scope is
ordered against every scope variable (O10a) and every chain of calls ends at a body whose bindings are
concrete, this terminates.

Obligations are computed per function and consulted per call; nothing outside a function's own signature and
body is ever needed to check it, and nothing but its own callers' bindings is needed to check them. A directly
or mutually recursive function's obligation set is the least fixed point of O10b over its own body, which
exists and is reached in finitely many steps: obligations are pairs drawn from that one signature's own
finite set of scope variables.

Every call is held to its callee's **whole** obligation set, wherever the callee's body is written - later in the same
module, in a module checked later, or as a generic's instantiation (G16) - and, within a cycle of calls, to the set
the fixed point above reaches: the obligations are part of the signature, so the order the program is checked in
decides nothing.

**O10d.** *Unsatisfiable relations.* A required `X outlives Y` where `Y` is a scope variable and `X` is one of
the function's own block scopes is not an obligation and is never deferred to a caller: no binding a caller
could choose changes it. It is a compile-time error in the body itself, reported there, and is worth telling
apart from O10b's deferrable case and from O11's untraceable one — all three reject, for three different
reasons.

**O11.** O10 applies only when both sides are traceable, at compile time, to a scope of the function
currently being checked (following, where applicable: a call's own scope-variable bindings — including
resolving a *callee's* tag through that same call's binding before comparing, since a callee's tag always
names one of *its own* scopes; one hop through a variable's own declaration; a chain of member accesses
through constructor-declared fields; straight-line reassignment; and branches of `if`/`match`/loops, merged —
agreeing branches keep the agreed tag, disagreeing branches are treated as O12). A scope tag this
specification's own tracing cannot resolve back to one of the current function's own scopes (an element read out of an
array is traced to its container, O20 and O25c) is treated as
**unverifiable** and is a compile-time error, the same as an actually-proven-unsafe flow under O10 — this is
distinct from O10b's obligations, which arise only when *both* sides are successfully traced to scope
variables and merely lack a known order: this checker's guarantee is only as complete as what it can trace,
but it is sound within that limit, rejecting anything it cannot prove safe rather than optimistically
accepting it. Extending what this tracing can follow can only ever accept more programs that are genuinely
safe; it can never turn an already-rejected program newly unsafe. What is **built** through such a reference is not
judged here but placed: it is built where the reference's referent is found to live while the program runs (O29).

**O12.** A variable whose scope tag becomes genuinely ambiguous — reassigned to different scopes on different
branches that are merged back together, or (for a constructor field) forwarded from two different same-typed
sibling arguments in a way that cannot be told apart — is treated as **definitely incompatible** with
anything, rejected the same way an unverifiable tag is (O11) but for a distinct reason worth telling apart:
this one was actually traced, and found to disagree, rather than simply never resolved at all. Where such a
reference is read rather than assigned - through alternatives of a `match` binding one name from different scopes
(S13c), a conditional or a `match` value whose values already live in different scopes (E28), a reference local read
where versions living in different scopes reach it (O25i), or through anything else whose scope was not traced -
**where it lives is not known**: it may be read,
walked and compared, but it never equals an exact scope (O25), never determines a scope variable of a parameter
through which something can be stored (O25g) or which a call's result is equated with (the callee could build there).
What is built **through** such a reference, or into a place holding one, is
built where the storage it is built through or into is found to live while the program runs (O29) - a value local
copied from a conditional whose values' references live in different scopes, given a new node, has it built where the
node it held lives; a call given such a reference for a parameter it may build through is passed the scope found from
the argument. Where the reference cannot be read again without an effect (a call's result read through), it is a
compile-time error as before. A conditional or a `match` gives such a reference when
the values it can give live - or, for values held by value, hold their references - in different scopes, or in one not
traced: `w((i if k else o).m.inner)` with `i` and `o` from different blocks lends a value whose scope is not known
(a value built for the conditional lands with it, and decides nothing).

**O20.** A bare reference slot reached **through** a reference-shaped container — a field or element of a
value that is itself `&`-marked — lives in the **container's** scope (O5), not in the scope of the function
doing the writing. Storing a value whose storage belongs to the writing function is a compile-time error: the
container outlives the call, and reading it afterwards would follow a reference into a closed scope. The same
applies to a value that merely *carries* such references — an enum payload or a constructor-bearing struct's
field whose scope variables were bound to the writing function's own scope where the value was built (O13a's
rule, arriving by assignment rather than by return).

More generally, a value stored into such a slot must outlive the **container**, not merely the storing
function. Where the value's own scope variables and the container's are all scope variables of the storing
signature, their order is not knowable there, so the requirement is recorded as an **obligation** (O10b) and
discharged by every caller (O10c) rather than rejected — which is what keeps the shape writable at all.

A **temporary** is exempt, and must be: having no storage to borrow, it is allocated into the target's own
scope (§5.3 E12c), so assigning a fresh value through a container is safe and is not this case at all.

**O25 (no narrowing).** A reference's scope tag is **exact**: the scope its referent was allocated in, never
merely one it outlives. Anything written through a reference is allocated into the reference's scope (E12c)
and stored where its referent lives, so a reference carrying a shorter tag than its referent's would place a
value where it dangles. Accordingly:

- **O25a.** A local lives where the inference places it (O28) - its block (O2) unless what it holds must outlive
  that - and an initializer never changes it: one that already lives somewhere must live in exactly that scope; a
  temporary is built there. `x := e` takes `e`'s exact scope — the way a local adopts where its value lives. A
  reference local or parameter, and a local holding a function value, take at each assignment the scope of what it
  gives them - a new **version** (O25i); every other local (a value holding references, O25h) keeps one claim. A type written as a **bare type variable**
  (`acc U = init`) writes no scope either: where the variable is bound to a reference, or to a value holding
  references, the local takes its initializer's scope as `:=` does - the spelling generic code has for "a local of this
  variable's type, where its initializer lives" beside `:=` itself. A local declared from a field
  read through a parameter takes the derived scope it reads at (O23a), exact for what it is.
- **O25b.** Assigning to a reference local or parameter, or to a local holding a function value, gives it a new
  version holding the value's exact scope; nothing is required of the assignment itself (a temporary assigned is built
  where the version's reads need it, O28), and between two of the function's scope variables it makes no relation.
  Each read is judged against the versions that may reach it (O25i). Storing into a field, an element or a payload is
  unchanged: O25c.
- **O25c.** Storing an existing reference into a reference-holding **slot** — a field, element or payload —
  requires the value's exact scope to be the slot's whenever something can be stored through it (O25g).
  Otherwise the value must outlive the slot (O10), since nothing written through it can be misplaced - and a referent
  in the program's scope (a global's, constant data - an element of a static literal, T25d) outlives every slot. An array's
  elements are its slots and live where the array does, so an array literal or `Array<T>(n, v)` built here holding
  existing references is checked where the array **lands** (O18a) - returned, assigned or passed on - not where it
  is written.
- **O25d.** A returned reference follows O14.
- **O25e.** A scope variable determined by arguments (O17) is bound to their **exact** scope, and two
  arguments determining it must agree exactly — depth included. An argument living in the program's scope
  (a global's referent) binds the variable to the program's scope (O1b): what the callee builds into it - an element
  pushed into a global list, a result handed back from it - is built there, and an obligation that something outlive or
  equal it is met only by the program's scope. An argument whose scope is not known (O12) cannot determine a variable
  the callee may build into.
- **O25f.** A derived obligation (O22) recorded for a value through which something can be stored (O25g) is one
  of equality, discharged only by the same scope.
- **O25g (what a narrowed scope can misplace).** Something **can be stored through** a reference when a write
  through it can store a reference: assigning a field (C3) or an element through a writable reference (T25b), or
  either through a writable reference reached from it at any depth - the value assigned holding a reference. An enum's
  payload is never assigned (T17), and nothing is written through a read-only reference, so through a read-only
  reference, or a reference to an enum whose payloads hold only read-only references, or to a struct none of whose
  fields holds a reference, nothing can be stored. Exactness protects exactly those stores - what
  one builds is built in the reference's scope and kept where the referent really is - so where none can happen, a
  reference held somewhere it merely outlives misplaces nothing, and O25c, O25e, O25f, O14 and C2d ask only that it
  outlive - and C2d asks only that for a shared field with a binding of its own, whose exactness is its binding's
  (O28). A reference to plain data is the simplest such case. A field whose binding is one of several scopes (a
  field set, O23) is exact in none: existing storage stored through it is exactly each member, and what is built
  through it is built where its referent is found (O29).
- **O25h (a value holding references).** A value holding references keeps them where it was built: a value local's
  references are where its initializer put them - its own block for a result or an instance built there (O18a), where
  its initializer's are when it is a copy of one that already lives somewhere, whether the declaration writes its type
  or not (`t := a[i]`, a loop's copy of an element, a hidden local of a parallel assignment), where the referent is for a
  copy out of a reference (`d Box = r`, O20) - whatever expression gives the reference: a call's result handed back from
  an argument, a method's, a `try`, a conditional or a match of references, an assignment's value, a loop's initializer, a reference
  handed to a by-value parameter (O4b's scope variable binds to the referent's scope), a constructor's argument or an enum
  case's payload (C2d, T17c), a match binding or an `as` of a payload held by value - the program's scope for a copy of a
  global's, and, for a conditional or a match whose values' references live in different scopes, one not known here
  (O12) - a member, an element or a payload read out of a conditional or a match included (`(w1 if c else w2).b`,
  `(e1 if c else e2) as E.A`), whose references are where that value's are - while the local's own
  storage is its block, and such a value is not held by reference (O17a). That is a claim, as a reference local's scope is:
  assigning such a value from one that already lives somewhere requires the source's references to outlive the
  target's - a copy's being where its claim says - and to be exactly in its scope where something can be stored through
  one of them (O25g), which between two of the function's scope variables is an equality its callers show (O10c:
  `List.Push` of a value holding such a reference asks the list and the value's references be one scope); a temporary
  assigned to it, or into a field or element of it, is built where its references are. A field viewing its
  constructor argument's referent (C2d, O23a), of a value local a constructor call of this function made, given a
  reference living longer than that binding where something can be stored through it, moves the binding there: the
  argument is placed where the new referent lives (O28 - a value local built there, a new value each time its
  declaration runs) and the instance bound there, while the local's own storage stays its block and its destructors run
  as that block closes (O15) - `lg := Logger(inner); lg.log = out` builds `inner` where `out` is. Where the argument
  cannot be placed so (a parameter's referent), it stays this error.
  So a value built in a loop body is reclaimed with the iteration, keeping it past the body means building it where it
  is kept, and `t := a[i]; a[i] = a[j]; a[j] = t` swaps two elements of a parameter's array. Returning such a value (O14c)
  whose references live in one of the function's own blocks is a compile-time error - a copy, an array or anything read
  out of one included - except a struct or enum built here, which is judged by what its constructor bound (O13a); a
  store of references into such a value afterwards puts them where the value's own references are, which its bindings
  then say. A copy of a handle (O17b) is a second name for the one collection - its reference is where the source's is -
  and is lent to a call as that reference.
- **O25i (versions).** A **version** is what the declaration (for a parameter, its argument) or one whole assignment
  gives a reference local or parameter, or a local holding a function value. It reaches every read a path from that
  assignment arrives at with no other assignment of the local between them - through branches, through a loop into its
  next turn and out of it, into a `catch` clause from anywhere in what its `try` covers, and into deferred code, which
  any version of the local in its block reaches (it runs at a way out of the block). A lambda reads the local where it
  is made (D16c), a task where it is spawned. At a read:
  1. every version reaching it but the declaration's must still be valid there: the scope its referent lives in must
     be open where the read stands. A loop body's block is a new one every turn, so a version reaching a read from an
     earlier turn is valid only where it lives outside the loop body. Where it is a block the read is not inside, what
     the version names is built where the read needs it, if it can be (O28) - a new one each time the assignment is
     reached - else the read is a compile-time error naming the assignment and a copy (`$x`, `x.Copy()`);
  2. the value read lives where its versions do: one version, exactly there; several living in different scopes, where
     it lives is not known here (O12) - it may be read, compared, walked and passed where outliving suffices; what is
     built through it is built where its referent is found to live while the program runs (O29); nothing existing is
     stored through it, and it determines no scope variable through which something can be stored (O25e, O25g): an
     error there names the assignments whose scopes differ.

  A version is judged by what it holds, never by the local's other versions: `at ~ at.parent` walks a chain of parents
  whatever their scopes. `null` given holds no scope. Storage reached only through a version lives where the reads it
  reaches need it - no longer: a list built through a cursor in a loop and read nowhere after it lives in the loop's
  block, and closes with it.

A local that takes the program's scope (O25a) may be read and walked, and nothing may be allocated into or
stored through it: the program's scope is reached through a global or a call's binding, never through a local's own tag.

**O23.** Where a field's scope tag cannot be resolved through its container's bindings and the container is not a
parameter of the function (O23a), the field reads at the **container's** scope. This is an underestimate and never a
claim: every value that can reach the field was required to outlive the container (C2d, O20, O22), which in turn
outlives wherever the container now sits. **Storing** into a field written `&p` therefore requires its binding: through
a variable the instance was built into, or a parameter whose argument's binding is known (O23a). Through any other path
- an element of an array, a field of another instance - the instance is not named, and the field's binding there is
its **field set** in the function: the bindings the function's own constructor calls gave that field's argument - one
scope, or several (O12) - known where every instance of the struct the function can reach is one it built: none came
through a parameter, a capture, a global, a call's result, or what a call may write through an argument. A read
through such a path lives where each member does (the shortest); existing storage stored through it must outlive each
member (the longest), and be exactly each where something can be stored through it (O25g) - which building the stored
value where the members are (O28) satisfies where it can, a new one each time its declaration runs; what is built
through it is built where its referent is found to live while the program runs (O29). A call whose callee makes such a
store through a parameter given an instance reached that way resolves the callee's derived scope (O23a) to the same set.
Where the set is not known, the store could put the field somewhere every other reader of the instance believes it is
not; it is unverifiable (O11) and a compile-time error, and so is such a call. A field set never decides what a
precompiled module's code assumes (B3i): existing storage stored through such a path into a field a precompiled module
declares, binding it to its constructor's argument, is an error at that store, naming the field.

**O23a (derived scopes).** A **per-instance** binding - the scope a constructor-bearing value's field written `&p`, or
a bare one, was bound to where the value was built (C2d) - is carried with the value: through a local initialized
from it (O25a), through a call's result (O13c), and through the hidden locals of a `for ... in` (S9a). Where the
container is a **parameter** `p` of the function, the binding was made by whoever built the argument, so a field of
it tagged with the scope variable `V` of `p`'s type reads at a **derived scope** of the function: "where the argument
for `p` bound `V`". A derived scope behaves as one of the function's own scope variables (O3) - it outlives every block
of the body (O10a), and a relation between it and another scope variable is an obligation (O10b). A function or method
called directly, or a destructor, that builds into a derived scope - a temporary put where its referent lives, a result
that would land there, or a callee given a reference living in one (read through the field, or a copy of that
reference in a local, a `for ... in` element or a lambda's capture) for a parameter something can be stored through
and the callee may write, or whose result is equated with it, or whose body builds there, or given a copy out of such a
field by value that it can build through - takes it as a **hidden scope parameter**, as a reference parameter's scope
is passed (O4b), per call and never stored with the instance. A call that knows where the argument's field refers
passes that scope: the binding the argument's value carries for `V` (O13c, a local's, a call's result, a `for ... in`
element's), or, for an argument that is itself a parameter of the caller, the caller's own derived scope passed on; so
does a holder letting go of its value (O15), for its destructor, from the bindings of the value it holds. A call that
knows none - through a function value or an `any`, a task's, the runtime ending a value registered with a scope (O16)
- passes none, and the body builds where the field's referent is found to live while the program runs (O29): from the
reference it builds through, else the field itself read through the parameter - read as the body is entered where the
body assigns that parameter, so it is the argument's field. A reference parameter the body assigns reads at the derived
scopes of the parameter whose argument it holds where it is read: its own where only its entry reaches the read, another
parameter's where every version reaching it is a read of that one (O25i); elsewhere its field is that of an instance
the function did not build (O23). A generator's `Next`, a lambda, an
`export fn` and the bodies of a `become` chain take none: they always find it. For judging, a derived scope is
resolved at each call from the argument as above - for an argument reached through an element, the caller's field set
of that field (O23); where neither is known, the argument's own scope (O23).
Writing such a field is held to the derived scope too, so no write can falsify the binding a caller resolves it
from.

**O23b (where a field's own binding is not kept).** A shared field given a binding of its own (O28, C2d) is judged at
that binding wherever its instance is named: a local, a call's result, a `for ... in` element, a parameter (O23a). Where
its instance is reached through a path that names none - an element of an array, a field of another instance, a payload,
a global, an `any`'s instance, a capture of a function value not followed into its callee (T22c) - and a store through
the field there, a temporary built through it there, a local taking what it reads there, or a call whose callee's
obligation names the binding through such an instance needs the binding to be judged, it is not known there, and the
field could point somewhere every other reader of the instance believes it does not. Rather than refuse it:

- **Per instance, where the instance is held in an element.** Where the instance is held by value in an element of an
  array (a vector's, a map's), or in a field held by value of one held so, the declaration is *pinned*: every store of
  one of its instances anywhere but into a whole local - an element, a field, a payload, a global, what a reference
  leads to, an array literal's or fill's element - asks that each shared field's binding be **exactly** the scope where
  the place's references live (placed by lifting the container where it can, O28; refused as C2d's equality is where
  it cannot), and so does a store of a value holding such an instance by value inside it (one read out of an element, or
  a constructor's instance given it as it is). Inside a body the binding of a parameter held by value is its derived
  scope and the place's a scope variable, a derived obligation of exactness each caller discharges (O22). A read through
  such an element then knows the binding - the element's own - and so do a copy of it, a call handing one back (O13c)
  and a `for ... in` element: nothing is given back, and every instance held elsewhere - a local, a parameter, a result
  - keeps the binding of its own. Judged entirely while compiling: no word in the instance, no cost at run time.
- **Otherwise, for the whole program.** Where the path is another (a reference held in a field, a payload, an `any`, a
  capture), where a pinned declaration's binding still cannot be shown, or where a store of a pinned declaration's
  instance does not know its binding, the field's declaration keeps no binding of its own, for the whole program: its
  shared fields live in the instance scope, exactly where their referents do (C2d's equality), as though the inference
  had never given them one.

Either way a program accepted without the inference is accepted with it (a pinned store asks of the instance stored
what C2d's equality asked of every instance), and a `Vec<Pass>` of handlers stored through by element is judged as it
always was. Reads through such a path, and builds found where the referent lives (O29), keep the binding.

**O22.** An assignment whose target's scope tag resolves to a scope variable of the **type** of a parameter —
the container arrived as a parameter, so the binding was made wherever it was constructed — records a
**derived obligation**: "the stored value outlives scope variable `V` of parameter `p`'s type". The body can
neither decide such a relation nor state it in its own signature, but each caller can resolve it against the
argument it passes, which carries that binding. A caller that only holds a parameter itself records its own
derived obligation instead, moving the question one frame up; this terminates at whoever constructed the
container, exactly as O10c does.

This is what makes a field of a container parameter writable without weakening what a *read* of that field
promises. It is also what keeps a construction binding from going stale: every write into the field is
checked against the same scope variable, so no write that would falsify the binding is admitted.

**O13b.** Where a value's scope-variable bindings differ between the arms of an `if`, `match` or loop, the
merged binding is the **shortest-lived** of what the arms claim — never one arm's value silently chosen. Where
one arm bound the key to a block scope of the function, the innermost such block is the answer outright: O10a
orders every scope variable above them.

Where the arms bound two *different* scope variables, the meet has no single scope here — their relative order
is exactly what O10b defers to the caller — but it is still a definite scope, and every question asked of it
**distributes**: `min(p, q)` outlives a target precisely when `p` does and `q` does. The candidates are
therefore kept and each consumer (O13a, O20) checks all of them. A merged binding is unverifiable only when
nothing was traced at all.

### 8.5 Results

**O13.** A function whose result is a reference, or a by-value type holding references (`fn mk() Holder`, where
`Holder` has a reference field), has a **result scope**: a scope variable bound at each call to wherever the result is
put (O18a), or where its obligations land it (O18c). What a return hands back is either built there - a temporary, or
a local living there (O26) - or **existing** storage it was given: a parameter's data, or what lives in the program's
scope. Nothing written says which (QCB): existing storage handed back is the obligation that it outlive the result
scope - exactly be it where something can be stored through it (O25g) - recorded as any other (O10b) and checked at
every call (O10c), and a call's result is then the argument's storage, where that lives. Several results (D8c) share
one result scope. A function whose results hold no reference has none. The result is as writable as it is written
(T25b).

**O14.** What a `return` may hand back: a temporary, built in the result scope; a value whose exact scope is the
result scope (O26); storage of a parameter's scope, or one a parameter's references reach - the obligation of O13; and
storage of the program's scope (a global's, constant data, T25d), which outlives every result scope. Not storage of the
function's own scope or of one of its blocks, which closes at the return - a compile-time error naming a copy to return
instead (`$x`, `x.Copy()`); a view of storage the function builds has that storage built in the result scope, as a
returned local is (O26a, O27). A by-value parameter's own storage is
the call's copy: a reference into it, or to a part of it reached without a reference, handed back has that copy made in
the result scope at entry (O28) - a by-value parameter whose type holds no reference has no scope of its own (O4b) - and
is an error only for a generator's parameter or one holding a value with a destructor, which stay in the frame.

**O14a.** A **function value** (T21) returned - a parameter's, or one reached through a parameter's data - needs only
that what it captured outlive the result scope (nothing is written through a function value, D16d); it is an
obligation of the function (O10b), checked at every call once the result has landed (O18a). `fn id(f fn&() I32) fn&()
I32 { return f }` is legal, and `keep = id(y)` is a compile-time error where `y`'s closure lives in a block `keep`
outlives.

**O14b.** A result written as a **type variable** (G1) - a reference, or a value holding references, by instantiation
- may hand back existing storage of one of the function's scopes on the same terms, per instantiation: `fn id<T>(x T)
T { return x }` is legal for every `T`, and with `T` a reference, `y = id(n)` is a compile-time error where `n` dies
before `y`.

**O14c.** A **by-value** result holding references (T17c), returned from a by-value parameter holding them (O4b) or
from storage reached through one, holds what its parameter's references reach: a reference copied out into such a
result (E12: `return p`, `return a[0:1]`) holds what its referent holds, which lives where the referent does - or, for
a slice of a value, where that value's references are: in one of the function's own blocks it is an error, in a
parameter's scope O13's obligation. `fn id(h Holder) Holder { return h }` is legal, and `keep = id(Holder(inner))` a
compile-time error where `inner` dies before `keep`.

**O26 (the result scope, never named).** A body builds something in the result scope other than by returning it
directly - a value it fills in first, one it returns a part of - by declaring the local holding it and returning it:
the local lives in the result scope (O26a), and what is built through it is built there.

```
fn build() mut Node& {
    n mut Node& = Node(1, null)
    n.next = Node(2, null)        # built where n lives - the result scope
    return n
}
fn inner() Point& {
    b := Box(Point(7, 8))
    return b.inner
}
```

A generator's `Next()` has a result scope of its own per call (D18b); its elements, where the inference finds they are
views of storage its walk keeps, live where the generator lives (D18c).

**O26a (a returned local lives where the result goes).** A value local the function returns lives in the **result
scope** - everything built into it, and its own storage where anything may name that past the body (a reference to it
kept, stored, captured, handed to a task, or handed back): one every `return` gives whole, by value, whose storage nothing
names past the body, keeps its own slot in the function's frame, its value copied out as the result (unobservable but in
memory) - with nothing written. A local is
returned when, in the rest of the block declaring it, a `return` gives it (or a field read through it, `return b.items`)
as its value, as one of its results (D8c), or as a value a conditional (E28) or a `match` (S12b) there gives - but not
where that conditional or `match` is copied into the result scope: one giving a value that owns its storage and shares no
reference, with a place read among its values, in a function handing back no view (D9h) - the locals it gives whole stay
in their blocks, and only the copy goes (unobservable but in memory). It applies
to a local whose value its declaration makes - a call's result, a constructor's instance, an array or literal built
here, its zero value (D13c), a result destructured into it (S4b), a copy of another place's value (`cur := head`, its
own storage) - when it holds references (T17c, O4b), or when the
function's result is a built reference it is returned through (`fn f() Point& { p := Point(1, 2); return p }`). A
local holding references is also returned when a returned value reads it where what is built from it can be what is
handed back - as an argument or a receiver (`return Node.Many(l.ToArray())`, `return wrap(l)`), but not through a
method whose result holds no reference (`l.Len()`), a field holding none, or a rendering (`$l`), whose text is new,
nor as an argument of a call - of a function, of a method of a local, a parameter or a global, or of an imported
module's function - that can keep it nowhere: not in its result, nor in its receiver or another argument, which its
body's obligations (O10b) say, once they are all known (a callee in a cycle of calls, whose obligations grow until every
body is checked, O10c, keeps it) (`i := g.infos[k]; return View(g.mem, g.count(i))` leaves the copy `i` in the frame):
what is built from it holds what it holds, which must live where the result does. A local that can hold nothing and
whose storage nothing can name - a number, a `Bool` - is never moved, whatever the result is.

A **reference** local the function returns follows it too, where what it names is **built here**: one declared by `:=`
or with a bare `&`, whose initializer is a temporary - a call's result built where it is put, a constructor's instance,
a case of an enum (T17d) - or `null`, names what lives in the result scope; so does what a later assignment to it builds
there. Its own slot - the reference itself, which nothing can name (T11: no reference to a reference) - stays in its
block. A returned reference local moves whole: every version of it (O25i) the function builds is built in the result
scope.
One initialized from existing storage (a parameter, a field read out of one, a call handing back what it was given)
keeps that storage's scope (O25a).

For either kind, a local is returned also when, in the rest of its block, a value mentioning it **flows** into what is
returned: it is assigned to a local (or a field or an element of one) that is returned or already in the result scope,
or is a local declared from it that is, or is handed to a method called on such a local (`l.Push(x)` with `l`
returned), or is a reference or a function value a returned lambda captures (what it names must outlive the lambda - a lambda
local so captured flows as returning it would), or is the local a part
of a call's value returned borrows (`return v.View()[2:4]`). A plain copy of a value local into a value (`f := e`, `b = a`) is no flow of it: the copy keeps its
references where its source's are (O25h), and the source stays where it is; a reference declared from it borrows it,
which is. The flow is read off the program's text, as written - it is an over-approximation, whose cost is only that
such a local lives in the caller's scope rather than in its block; a value passed to a plain function together with a
returned local is not followed. Only a reference, or a value holding references, carries what the local refers to: a
value that can hold none - a number or a `Bool` computed from it, as an argument of a call whose result cannot hold it, a
field or an element holding no reference, or anything declared or stored with a type holding none - is no flow of it,
so a loop measuring each line it reads into a returned summary (`line := next(); v := measure(line); if v > s.best {
s.best = v }`) leaves each line in the loop's block. A local holding no reference whose own storage can
be borrowed - text, an array, a struct - flows the same way through what borrows it: a view of it, or a reference field
given it, flowing into what is returned (`s := a[1:4]; return V(s)`, `h.name = a; return h`) puts it in the result scope
too; stored anywhere else it stays in its block. A `for ... in` over it is followed: the loop's element is an element of
what it walks, read out, so where the body puts the element is where the collection's elements go - `for p in all {
out.Push(p) }` with `out` returned is `out.Push(all[i])` - unless the element can hold no reference (a character of
text), which carries nothing of it. A local declared from a call whose result holds what an
argument living in a block of this function refers to (the callee holds that argument's scope to outlive its result
scope, O10b - `l := groups.Get(k)`, `groups` a local) is not moved by such a flow: its result cannot live where the function's does,
and the move would only make an error of what is correct in the block. Returned **directly** - `return l`, or as a
value the return reads it into - it is moved all the same, and so is what its initializer reads, which flows into it as
into any returned local, a `try` written before the call changing nothing: `l := try groups.Get(k); return l`,
`groups` a local, moves `groups` to the result scope too, so the state `l` hands back lives there. Where what it reads
is a parameter's (`groups` a parameter), the callee's obligation is the function's own, met at each of its calls
(O10c). So the recursive-descent and Pratt idioms are
correct as written:

```
fn (p mut Parser&) expr(minPrec I64) Expr& {
    lhs := p.primary()                     # built in the result scope - returned below
    for {
        op := p.peek()
        if prec(op.kind) < minPrec { break }
        p.at++
        rhs := p.expr(prec(op.kind) + 1)   # rhs flows into lhs, so it is built there too
        lhs = Expr.Bin(op.kind, lhs, rhs)
    }
    return lhs
}
```

So

```
fn mk(n I64) List<I64> {
    l := List<I64>()
    for i in range n { l.Push(i) }      # l is lent where it lives (O17): the chunks are built in the result scope
    return l
}
fn Scan(src String&) Scanner {
    s := Scanner(src)
    s.run()                              # what run builds into s is built where the result goes
    return s
}
```

are correct as written. What follows from it is the rules for any place in the result scope: a temporary assigned to
it, into a field or an element of it, or given to a call that keeps it there is built there (O18a, O18b, O25h);
existing storage stored there must be there exactly where something can be stored through it, and outlive it
otherwise (O25c, C2d); a value lent to a callee binds its scope variable to the result scope (O17). A copy of storage
that already lives somewhere (`t := a[i]`) keeps its references where they are (O25h) and is not moved: returning it is
O14c's. An array value so returned (T7b) is handed back as it is only where nothing else can name its storage, else as a
new array - copied into the result scope at the return, where its storage already is - so nothing that refers to the
local refers to the caller's array.

Its limit, refused and never unsound: a borrow of a moved local read back out of a value holding it - a `match`
binding of an enum case holding it, an `as` payload, a `for ... in` element of an array literal or a local `List` of
it - and pushed into a parameter's list is O10c's error ("nothing here shows it"); `l.Push(s)` with the local itself is
correct as written. It is Go's escape analysis, made static and read off the program: the declaration and the `return` say where
the local lives. The cost is memory, never safety - the result scope is the scope the caller puts the result in (O18a),
so what is built into the local lives as long as the result does: deferred code, a join's tasks and a destructor
registered in it (O15, run when the caller's scope closes) see it; a local declared in a loop body and returned from it
is built in the result scope on every turn; and a call that fails leaves what it built in the caller's scope until that
scope closes.

**O27 (storage kept for a view).** A **view** of storage - a slice, a borrow of a part, what a callee hands back of an
argument's storage (O13), a conversion naming a local's storage (T29a), a closure of what it captured (D16d) - kept
where that storage does not already live has the storage built where the view is kept, as a whole value kept longer
is (O28): `for k in range n { t := $k + "-x"; keep.Push(t[0:1]) }` builds each turn's `t` where `keep` lives, a new one
each turn, kept until that scope closes; a slice of a temporary (E16a) has the temporary built there; a generator's
element viewing what its argument refers to (D18c) has that argument built there, and one viewing what its walk keeps
has the walk made there. Nothing is copied for it. `-memory` lists each such placement with the view that keeps it
(B18), and the copy that would let the storage go with its turn (`keep.Push($t[0:1])`). A **part** of an instance a
local's constructor built - a value read out of its field or element - kept longer gives the field a binding of its own
where the constructor can bind it (O28), else has the instance built where the part is kept. Storage that cannot be
built elsewhere stays where it is, and keeping a view of it longer is a compile-time error naming a copy of what the
view shows (`$x`, `x.Copy()`): a by-value parameter's own storage (the call's copy, O14, C2d), a match binding's or a
capture's own copy (S13b, D16c), a generator `Next()`'s result scope (D18b), and storage reached through a derived
scope or a scope not known here (O23a, O12). Storage holding a value with a destructor to run is built where the view
is kept like any other storage, and the value goes with it: its destructors run as that scope closes (O15), not where
its variable's block ends - `for i in range 3 { f := Res($i + "-file"); keep.Push(f.name[0:1]) }` keeps each turn's `f`
until the scope `keep` lives in closes; `-memory` says so for each (B18). What a body that said such an error of its own requires is not said again at its calls: one cause,
one error.

**O28 (scopes inferred).** No scope is written (QCB): the compiler places each local, each call's result, each
temporary and each constructor field in the shortest-lived scope every use of it allows, over the whole program, as it
infers obligations (O10b) and error sets (R1a). What a use asks is a lower bound - what flows into a slot of scope `t`
must outlive `t` - or, where something can be stored through it (O25g), an equality; the placement is the least one all
of them allow, and every judgment of this section is then made of it. So:

- a local lives in its block unless what it holds is kept longer - stored into a longer-lived place, returned (O26a),
  handed to a task (P2), given to a call whose obligations need it to outlive an argument - and then where it is kept,
  built there from the start, not copied there. The same holds for the local itself: one kept by reference past its
  block or loop turn (lent to a callee keeping a reference to it, O17; borrowed by a reference kept longer), or copied
  whole at its last mention into storage that outlives its block (moved there, D9i) - but a global's whole new value,
  which the global lets go of again (O8d), is a copy and the local stays in its block, unless the local is built for
  the global from its declaration (O8d) - is built where it is kept - a new
  value each time its declaration runs, so a loop's turns never share one; its memory is the kept scope's on every
  turn, kept or not (the placement is the program's, not a turn's);
- what is kept by any other way is placed the same: a value kept through a call's obligation (O10c) - one a statement
  holds for itself too, as `m[$k + "-key"] += v` holds its index for `At` and `SetAt` and `names[i][0] = t` its borrow
  of `t` (E31b), and the copy of a call's value a callee keeps a view of; a field or an element read off a call's result
  (O18c), the call then landing where the part is kept and a local declared from the part built there with its own
  storage; an argument an instance holds when a store keeps the instance (C2d); a closure a function-valued local is
  given, built where the local is kept with what it captured (D16c); the array a copy into an `any` reads (T32a), with
  what its elements refer to; what a task is handed, calls through or captured, and a clause's captures (P2, P4a), at
  the join block's level;
- a **by-value parameter** kept past the call - returned or handed back as borrowed (`fn bor(p Pt) Pt& { return p }`),
  given as a function value through its `Call` (E31), held by the instance a constructor builds (`keep P& = p`) or by
  what a reference parameter reaches (`out.Push(holder(v))`) - has the callee's copy (D9) made at entry where it is
  kept: the result scope, the instance's, a reference parameter's, the program's - deep through what it owns (T7a), a
  new one each call - rather than in its frame. Each is a scope the callee is passed or holds already, so a call is
  made as before, through a function value too. A parameter of a generator, or one holding a value with a destructor
  (O15), keeps its frame;
- a **match binding** (S13b) kept past its clause has its copy made where it is kept, as a local is, a new one each
  time it binds;
- a call's result is built where it is put (O18a), where its callee's obligations need it (O18c) or, handed back from
  what the callee was given, lives where that does (O13);
- a constructor field is its instance's, unless the field holds what a reference parameter was given and either an
  instance must outlive itself to keep it - read out of the field, or held by an instance a function returns or a
  constructor builds into its own field - or something can be stored through it (O25g) and C2d's equality would lift an
  instance above the scope its other uses need (a **shared field**: a helper's writable reference to a context, a
  table, a sink) - when it lives where that parameter's argument does: a **binding of its own** (O23a), decided over
  the whole program and kept where every function reaching it can resolve it - an instance held in an element bound
  exactly where the element's references are (O23b);
- a generator's elements live where its yields say (D18c).

The placement extends storage only for what is kept: a whole value where it is kept, the storage a view shows where
the view is kept (O27). Nothing is copied that the program did not write: where no placement satisfies every use, the
program is refused with the error of the rule that fails, saying what to write instead - a copy (`$x`, `x.Copy()`), the
value built where it is kept, or a call made directly rather than through a function value (T22a). Whole values are
placed first; storage for views only once they are, and an instance for a part of it only once the fields' bindings
are decided - so a program whose views all fit where their storage already lives is placed as though views lifted
nothing. A block stays a scope (O2): what it built that nothing
outside keeps is reclaimed at its close. `olang explain` shows a function's obligations (B11b).

**O29 (a scope found at run time).** Where something is built into a scope the compiler cannot name while compiling -
one of several (O12, E28), one a reference local's versions differ on (O25i), a derived one no call passed (O23a), one not traced
(O11), where a `Str`'s receiver lives (E11c) - it is built in the scope the storage it is built through or into lives
in, **found while the program runs from that storage's address**: the reference built through, the container of the
place stored into, or the place's own reference. Nothing is stored per value for it: a value's size, `T.Size`, a
struct's layout and C's view of it (X11) are what they are without it. Storage on a stack, in a global, in constant data
or in memory C made is found as the program's scope; a region (O8d) is found as the scope it lives in. What is built
there lives as long as what it is reached through. Only where the compiler cannot place a build is it found; every
judgment of this section about existing storage - that a reference outlives what it is stored in, exactly where
something can be stored through it (O25g) - is made while compiling as before, so storing **existing** storage into a
place whose scope is not known stays a compile-time error.

**O13a.** A returned value whose **type** declares scope variables (T17c, or a constructor-bearing struct's
tagged field) carries whatever those were bound to where the value was built. If one of them was bound to one
of the returning function's own block scopes, the return is a compile-time error: the value hands back a
reference to storage that dies at the return, arriving through a binding the signature never mentions. Only a
binding actually recorded on the returned value is judged; a value returned with no binding of its own — a
parameter handed straight back out — is not, since its scopes were bound by whoever built it. A loop's body runs again
after itself, so a return in it is judged by every binding an assignment anywhere in the same loop gives the local - one
written after the return included - where the local is declared outside the loop. A local whose construction is no
longer the whole story is not judged by its bindings but by where its own references are (O25h): one lent to a callee
that can keep what it builds in the value's own slots (O17 - `l.Push(x)` on a `List`, `b.fill()` on a struct holding
one), and one a reference is assigned into (`h.name = a`). Its construction recorded nothing about what was put there
afterwards. A returned local is in the result scope (O26a), where whatever it holds is.

**O13c (what a result carries).** A function's body decides, for the value it returns, three things a call adds to its
result where every `return` agrees:

- the **per-instance bindings** of the returned value's type (O23a) that are scopes of the function: a call's result
  carries each, resolved through the call, so `it := l.Iter()` knows its iterator's `&of` field reads where `l`
  lives, as `it := ListIter(l)` would. That is all a result carries: what an argument was bound to is a constructor's
  instance's (C2d, through its bare-pun fields), never an ordinary function's result's, so `return copyOf(id.Data)`
  returns what `copyOf` built, whatever `id` is;
- for a result handed back from a parameter's field with a binding of its own, the derived scope (O23a) every `return`
  gave a value in: the call's result then lives where that resolves to - the referent of the argument's own field -
  rather than where the argument does, which it outlives;
- for a result that is a function value, the functions every `return` may give and where what each captured lives
  (T22a), resolved through the call: `f := mk(gone)` knows `f` keeps what it is given where `gone` lives - and, in a
  twin (T22c), the functions given for a followed parameter it returns: `f := keep(link)` holds `link`.

A function whose body is not wholly checked (in a cycle of calls, O10c) adds nothing, and a call falls back to its
signature - its returns of a function value are T22a's boundaries.

### 8.6 Binding scope variables at a call

**O17.** *Determination by arguments.* An argument that is **already reference-shaped** carries a scope tag
of its own, and binds the scope variable of the parameter it is passed for to that scope. Every argument
binding the same variable must agree on one scope, or the call is a compile-time error. A call whose arguments' functions
are followed into its callee (T22c) is judged by the callee's twin - what it keeps of each argument, and where, is the
twin's.

A **value** lvalue passed for a reference parameter is borrowed (E12c): the callee receives that very storage,
so it binds the variable to where that storage is - a value local's block, wherever its references were built, or
the result scope for a local the function returns (O26a). Where
those live elsewhere (a **split value**: a copy of an element, O25h) and the callee can keep something it builds in the
value's own slots - a field it may assign a reference to, or one referring to something that can be stored through
(O25g) - the call binds the variable **where the value's references live**, as a handle is lent (O17b), so what the
callee builds through them is built where they hang. Where the callee may also keep the value's **own storage** past
the call - store its reference or a reference to a part of it, capture it in a lambda, return it, or hand it to a callee
or a constructor that may (read off its body, as below) - that storage is placed there too: a local's, or the local a
borrowed part belongs to, is built where its references live, a new value each time its declaration runs (O28); a
temporary is built there. Where they live is one of several (O12), the scope is found at run time from the one reference
the value holds (O29). Only where nothing can be placed - a by-value parameter's own storage, references in one of
several scopes with no one reference to find them from - is it a compile-time error naming the fix, to declare it a
reference (`b Box& = Box(n)`). A field with a binding of its own is no such slot (its referent is where the instance's
binding says, which a callee is held to, O23a); lent read-only, or for its fields' referents, the value is fine; a handle
is lent as its reference (O17b). A for-in's copy of an element is lent as the storage it is, its loop's block; where a
callee's obligation (O10c) needs it to live as long as its references, its storage is built where they live.
What the callee can do is read off its **body**, never its signature's types: it keeps something it builds in the lent
value's slots when its body stores into the value's region a reference or a value holding references (a field, an
element, through any depth - by an assignment, or as a spawned task's result, P1g), when it returns a reference into
that region that can be stored through (the caller could then build through it), or when it passes the region on to a
call that does either. A local declared from a constructor's instance holding the parameter (`w := W(v)`) keeps nothing
by itself - the instance dies with the call (**O17c**): what the body does with the local it does with the region, so a
copy of the local, or of anything holding references read out of it, made, returned or handed on keeps the region, and
a store through it stores into it - a fixed point over the program's calls, every call taking part whether the callee's body was
checked before it or after, settled once every body is checked; an `extern` keeps nothing, and a callee whose body is
not known keeps everything. A lambda is known where it is made, its body checked there: making one whose body stores
into what a writable capture reaches is such a store, into the region it captured from, wherever it is later called -
and one that only reads through its captures, or writes numbers, is none (D16c). What a body does is the **function's own**: each instantiation of a generic (G16) is
answered from its own body, so `List<String&>.At` handing nothing out is not made to hand its region out by
`List<List<String&>>.At` doing so, whatever order the program uses them in. Only what is read out of the region by following a reference from the parameter brings in
nothing new (`l.chunks[k]`, `b.head.next`, storage reached through one, `b.head.data`): the parameter itself and the
storage it is - its inline fields and elements, a view of them (`b`, `b.data`) - are the lent value, which may live
elsewhere than its references, so storing one of them into the region is a store like any other. A **local holding only
what it read out of the region** brings in nothing new either: one whose initializer and every value written into it, or
into a part of it, anywhere in the body, is such a read - `t := a[i]  a[i] = a[j]  a[j] = t` - and which is never lent
writably nor given a task's result. A call through a **function value** whose functions are not followed (T22a) keeps nothing of
its arguments beyond the call but in its result and what its type's `keeps` promises keep (T21c), so it stores nothing
where an argument leads whose parameter's type lets nothing be stored through it (O25g) - one whose functions are
followed keeps and stores what each of them does - `less(a[i], a[j])` with `less fn&(x T, y T) Bool` and `T` a read-only reference or a value holding none; a
parameter through which something can be stored keeps counting as a store. So a callee that only permutes the elements
- `Reverse`, `Sort`, a swap through a local - may be lent the value. A callee that only reads the value, or writes
numbers into it, may be lent it: `toks := split(line);
count(toks)`, `w.age.values[i] += 1` through a parameter, a `for` over a local iterator.
A **value with no storage of its own** - a call's value result, a conditional or a `match` of places, `try x[i] catch
default v` - passed for a reference parameter is the same kind of value where its references already live elsewhere than
the block it is a temporary of (a call's result landed where its obligations say, O18c; a copy out of existing storage,
O25h; the element a `try` reads): the call binds the variable where those references live, so what the callee builds
through them is built there, while its own copy is a temporary of the block the call is written in. Where something can
be stored through the parameter and the callee keeps something in the value (its body, as above), the variable is bound
where the references live and the copy itself is built there where the callee may keep its own storage, as for a local -
`addRef(idBox(seed), v)` building through `b.head` builds the node where `seed`'s nodes are; only where they live in one
of several scopes is it the error. A callee keeps the lent value's **own storage** only where it stores, returns or
captures a reference to it or to a part of it, or hands one to a callee that may keep it: a reference local or a slice
of a part of it used only so (`Vec`'s growth viewing the buffer it replaces), an element moved out of it or ended in
place (O15) keeps nothing. And where all the callee asks is that what it stores into the value live exactly where the
value's references do - the slot's half of a store where something can be stored through (O25g), as `Push` of a value
holding a writable reference asks - the variable is bound where the references live and nothing of the value's own
storage is kept: a local lent so stays in its block, and its destructors run as that block closes (O15).
A callee **capturing the parameter itself** in a lambda that can outlive the call - returned,
stored, handed to a callee that may keep it - keeps the lent value's own storage in the closure, which counts as keeping
something in it (through a call cycle too); a lambda only called in the callee's frame (held in a local every use of
which is a call), or made for a callee keeping nothing of it (D16c), keeps nothing. A read-only parameter is no exception: a shallow `mut` field is stored through as surely.
A value **owning storage** (an array of a run-time length by value, a struct or enum holding one, T7a) lent to a callee
that keeps a reference to it - an instance holding it (`holder(v)` with `holder struct(v Vec<I64>&)`), a result
borrowing it - binds the variable where that value's own storage is, never where its parts are. A local's own storage
is placed where what keeps it is (O28): a loop turn's local kept past its turn is built where it is kept, a new value
each time its declaration runs, so each kept reference names its own turn's value. Where the value's storage cannot be
placed there - a by-value parameter's, which its caller made - keeping it is the error C2d names (make it where the
instance goes, hold it by value in a field, or give a copy); lent to a callee keeping nothing of it, it binds where its
parts are.
Any other argument that is not already reference-shaped binds nothing: it is a temporary (O6), and the tag on
its parameter is where it is about to be *allocated*, not a fact about where it already lives. Where it is
allocated is decided as for any temporary (O18a).

**O17a.** *A split value is not held by reference.* A value whose references live where its own storage does not - a
copy of existing storage (O25h, a copy out of a reference included: its references are where the referent is, O20), a
by-value parameter (O4b), a copy in an inner block of an outer one's
value - is borrowed into a reference only as a call's argument, which O17 judges by the callee's body. Anywhere else - a
reference local's initializer (`br mut Box& = b`), an assignment to a reference (`r = b`, `a[0] = b`), a constructor's
reference parameter (whose instance keeps it, which counts as handing the region out, O17) - where something can be
stored through what the value holds (O25g, by its type), read-only or not, the local the value is (a part of) has its
own storage placed where its references live (O28, a new value each time its declaration runs): a reference to a value
takes everything reached through it to live where the value does (O20), so building through `br.head.next` builds where
the source's node is. Where that storage cannot be placed - a by-value parameter's, references in one of several
scopes - it is a compile-time error. The value itself is written through instead
(`b.head.next = Node()` builds where `b`'s references live, O25h). Nor is such a value **sliced** (E16a) where
something can be stored through it, unless its storage is placed so likewise: a slice is a reference to its storage, and is held,
returned and passed as any reference is, so it would carry the storage's scope away from where the references live -
its elements are indexed in place instead (`b[i]`), or the whole value lent to a call. `for x in b.items` over such a value walks it through a
reference of its own making, which it uses only to read the elements out and for its own calls (`At`, `Len`, `RunFrom`,
judged as O17 judges a call lent the value): each element it hands the body - a reference, or a value holding them -
lives where the value's references do.

**O17b.** *A handle is lent as its reference.* A **handle** is a value whose only state is one reference: a struct with
exactly one field, which is a reference whose referent lives with the instance (a bare field, C2d) or another handle held
by value - `std/list`'s `List` is one (T8), and so is any such struct a program declares; a `Vec`, a `Map`, a
`StringBuilder` and std's `Set`, `Deque` and `Heap` hold their storage by value and are none. A copy of one
(O25h), a by-value parameter of one (O4b), or one read out of a collection holds its reference where its own storage is
not, and is lent to a call **as that reference**: where the callee uses its parameter only **through** it - reads the
reference out of the parameter (`l.s`, the field never assigned), or hands the parameter on, as a receiver or an argument,
to another parameter that does (a fixed point over the program's calls,
decided from their checked bodies; a call checked while a body its answer rests on is still being checked - a cycle -
takes it on trust, and is an error once every body is checked if the answer is no) - the call binds
the parameter's scope variable where the reference leads, as passing the reference itself would, and the handle's own
storage is no part of the call but to be alive through it. A handle with no storage of its own - a call's result
(`ll[0]` for `ll[0][0]`), `try a.Get(i) catch default v` on a built-in array (`v` then built where the element's references
are, as the same through a `List`'s `Get` builds it where its result lands) - is lent the same way, its copy a
temporary of the block. So the grouping idiom builds where the map's lists live:

```
for w in words {
    l := try m.Get(key(w))       # a copy of the map's list - the same list (T8)
    l.Push(w)                    # lent as its reference: the chunks are built where the map's lists are
}
```

and a copy in an inner block, or a `List` or `Map` taken by value, is pushed onto, put into and read as the one
collection. A callee that uses the parameter any other way - keeps it in a local, stores, returns or compares it, makes it an
operand of an operator, captures
it in a lambda, walks it with `for`, assigns its field, or hands it where the body is not known (a function value, an
`extern`, a trait's default) - is judged as O17 judges any lent value, by where the handle's storage is. A handle is still
not held by reference (O17a), and a task's argument still lives until its join (P2).

**O18.** *Supplying the result scope.* No call names one (E25): the result scope **follows the result** (O18a).

**O18a.** *Landing.* A call's result scope is bound to the scope the call's result **lands** in, as a temporary is
built where it lands (E12c):

| the result goes into | the result scope binds to |
|---|---|
| a declaration of a reference | where the local lives (its block, unless the inference places it longer, O28) |
| a declaration of a value holding references | the local's own block, as the local is (O25h) - the result scope, for one the function returns (O26a) |
| an assignment's target | the scope the target's referent lives in (O25) |
| `return f()` | the returning function's result scope |
| an argument for a parameter of another call | that parameter's binding — and, where that is itself still landing, wherever the outer call's result lands |
| a constructor's field or bare-pun parameter | the instance's scope (C2d) |
| several targets of a destructuring (S4b) | their one scope, where they all agree (the program's, for globals); new locals, or targets that disagree: the caller's own block, where the call stands |
| a field, an element, a slice or an `as` payload read out of the result | wherever the read is put, as the result itself would be |
| anywhere else (an operand, an expression statement) | the caller's own block, where the call stands |

A temporary argument for a reference parameter is placed by the same table, as the result of a call would be - except
where O18b places it. What is built from the result lands with it: an array literal or fill holding temporaries
(T7), a constructor call or enum case passed as an argument, a value a conditional or match gives, and a checked
index (`c.Get(i)`) of the result - and each is checked where it lands for the existing storage it holds (C2d, T17c,
O25c). The callee's obligations that involve the result scope (O10b) are discharged once the statement
holding the call has been checked, against the scope the result landed in. Where several destructured targets disagree,
the fallback to the caller's block makes any target outliving that block fail the ordinary check, so the
disagreement is reported rather than resolved by guessing.

**O18b (a temporary goes where it must live).** A scope variable no argument determines - what is passed for it is a
temporary (O17) - which the callee's obligations (O10b) require to outlive a scope this call does determine, is bound to
that scope, and the temporary is built there: `l.Push(Node(i))` in a loop builds the node where `l` lives, since `Push`
requires its element to outlive the list, and the loop body's own scope would close under it. A variable the result
names follows the result (O18a) instead, and nothing is built this way into a derived scope (O23a); where the
determined scope is the program's (a global argument, O25e), the temporary is built in the program's scope:
`GL.Push(Leaf(i))` in a function, with `GL` a global list. A variable no obligation of the callee's names at all -
one it builds nothing into, whose result is a view of no argument of it (D9h) - is the block the call stands in: its
temporary is needed only while the call runs (`read(o.View())`, where `View.Make(o.mem, Dims(4))` builds the `Dims`
in its own block, not where the result lands, O8f); any other follows the result as before.

**O18c (`:=` from a call).** `x := f(...)` takes its initializer's scope (O25a), so a result scope still free to follow
the result lands at the **shortest** of the scopes the callee's obligations require the result scope to be outlived by,
where those are ordered here and none is the program's or a derived one but a parameter's (what a field of what it refers
to refers to, O23a: a writable element read out of `l.S.E.Pops` lands where `l.S`'s binding is) - otherwise in the
local's block (or, for a
value holding references, as O18a says). `w := it.Next()` thus lives where the collection `it` reads lives (O23a, O14b),
not in the loop body. It lands there only where that costs nothing or is needed: the callee builds nothing (what it
gives is an element or a borrowed part), one of its obligations requires the result scope to **outlive**, or to be, one an
argument gives (an element that can be stored through, O25g), or the local is **kept beyond its block** - put into a local
of an outer block, a parameter, a global or what a reference points to, handed to a call that can keep it there, or
returned - read off the rest of its block as O26a reads a flow. Otherwise the result scope is the local's block: in
`for ... { t := lx.next().text; total += t.Len() }`, `next` building new text, each turn's text is the loop body's and
is reclaimed with it, where landed where the lexer lives every turn's would stay until that scope closes; with
`toks.Push(tk)` after `tk := lx.next()`, `toks` outside the loop, `tk` is kept and lands where its obligations say. A
callee whose body is not checked, or whose obligations are not all known yet (O10c), is taken to build. A `for ... in`'s
element is a local of the loop body and is judged the same way, from the body's statements (`for k in m.Keys() {
l.Push(k) }` keeps `k`, which lands where the map's keys are; an element its `Next` builds and the body does not keep is
the body's); a comprehension's element is kept, in what the comprehension builds. A value local
so declared keeps its references where its result scope landed: a reference read
out of it (`e.Key`, `e.inner.next`) has that scope, while the local's own storage - what borrowing it hands over -
stays its block. A call's result passed on as an argument for a parameter with a scope variable, or walked by a
`for ... in`, lands the same way before anything else is bound - `adj[a].Push(v)` and `for x in adj[a]` are
`inner := adj[a]` followed by the call or the loop - and so does a call whose result a field, an element or a slice is
read out of: `for x in l[0].tags` lands `l[0]` as `t := l[0]` would. Such a result that is a **handle** (O17b), given
for a reference parameter its callee uses only through the handle's reference, is lent as that reference, as a handle
local is: the scope variable is bound where its result landed, and the handle's own copy is a temporary of the block -
so in `h := ll[0][0].S`, `e := ll[0][0]` and `h := lll[0][0]` the outer `At`'s receiver `ll[0]` is where `ll`'s elements
are, and so is what is read through it. A **value** result so landed holds what its
callee's obligations say it holds of its arguments, so it then determines the parameter's scope where its result scope
landed, as existing storage does: `bs.Push(box(t))`, `box` giving a struct holding `t`, is `b := box(t); bs.Push(b)`, and
with `t` in a loop's block and `bs` outside it the call is an error, as is `rows.Push(list.List.FromIter(rec.Iter()))` for a loop's list `rec`
- never a value taken for a temporary and built where the list lives while what it holds stays in the loop. A field, an
element or a slice read out of such a result and passed on by value is a copy out of it whose references are where the
result landed: `bs.Push(pair(t).a)`, `bs.Push(boxes(t)[0])` and `bs.Push(wrap(pair(t).a))` are
`p := pair(t); bs.Push(p.a)`, an error on the same terms; a reference read out of one and passed on (`sum(g.params().Data)`)
has the scope its result landed in, as `p := g.params(); sum(p.Data)` gives it. A `:=` declared from a field, an element, a
slice or a payload of a call's result (`t := p.next().text`, `l := args[0] as V.Items`, `x := st.get(i).inner`) lands the
call the same way, on the same terms, and the local has its scope - or, for a value, its references there - as through a local named for
the result. A call whose result nothing puts anywhere - read by an operator, a rendering or a condition (`$mods[i].name`)
- is in the block it is written in, unless its callee requires its result scope to **outlive** one an argument gives
(exactly where the copy of an element holding writable references is, O25g): it then lands by its obligations as above,
the one place satisfying them. A **store** whose target is read through such a call's result - a field or an element of
what it gives, `cells[i].s = x`, `(try m.Get(k)).s = x`, `rows[i][0] = x`, a target of a parallel assignment or a
destructuring among them - is judged where that result lands: the call lands there first, before the store or its value
is judged, and never anywhere else - so `x` must live as long as the element does, which lives where the collection is
(O20), and a value built for the store is built there (O18a). A statement
nested in another - in a catch clause's block, a
lambda's body - discharges its own obligations at its end and leaves the enclosing statement's to its end, so
`n := try m.Get(k) catch { error }` lands as `n := try m.Get(k)` does.

**O19.** Binding is per call. In `fn pick(v Vec<I32>&) Point&`, `v`'s scope is determined by the argument
and the result scope lands: `pick(v)` builds the result where it lands. A scope variable's binding is not a value the program can observe; whether a callee needs the region at
run time (because it allocates into it, O6) is an implementation matter with no user-visible parameter.

### 8.7 Destructors and scope closing

**O15.** A **value with a destructor to run** - an instance of a struct type declaring one (§9), or a value holding one
by value as a part (a field, a payload, an element of an array held by value), deep through values and never through a
reference - has its destructors run exactly once, **where its holder lets go of it**:
- a variable or a parameter holding it by value (`f File = File(3)`, `fn use(f File)`, a copy where its type declares
  Copy, E31d) lets go as the block declaring it is left - its function's body for a parameter - on every way out but the
  process-ending ones (S19c), as deferred code registered at its declaration does (S19) - and a test ended by a failed
  check (P1d), which runs no deferred code, ends what such a variable still holds as it closes the variable's block,
  among the values registered there (O16); unless it no longer holds the
  value there: a by-value parameter handed on at its last mention (T13b) - as an argument, once the call is made, after
  every argument is evaluated, so a later argument that leaves (an error passed on, a clause's `return`) leaves the
  value with it, ended as the block is left -, a whole variable returned (O26a) or made a constructor's field (a pun,
  C4). A constructor's fields go into its instance at its
  end, and one failing part way lets go of those it built. A variable declared with no value and no zero value (D13d)
  holds one once it is assigned. A lambda capturing such a variable names it where it is held (D16c). A variable whose
  storage flows out of its block - returned as a reference or an `any`, held by a returned value's reference field,
  stored by reference into what a parameter refers to, captured by a returned closure - lives where it flows (O26a),
  and one whose storage is built where a view of it, or of a part of it, is kept (O27) lives there; either lets go
  there: as its block is left it is registered with the scope its storage lives in, as a value no place takes is (O16),
  and its destructors run as that scope closes;
- a value holding parts lets go of them with itself: its own destructor first, then each part's, the last part first;
- a collection of the library's holding such values (C11) lets go of its **live elements** with itself, the last first -
  a `Vec`'s from its last position down, a `Map`'s entries by slot from the last one used, a `Deque`'s from the back to
  the front (and a `Set` or a `Heap`, which hold a `Map` or a `Vec`, as that does) - never the room past them: what
  positions hold elements its own code says (M19d's `vacate` and `occupy`). A removal that gives nothing (`Truncate`,
  `Clear`, `RemoveAt`, `SwapRemove`, `Remove`, a `Map`'s `Remove` and `Clear`, a `Deque`'s `Clear`) ends what it
  removes, in the same order; one that gives (`Pop`, `TakeAt`, `SwapTake`, a `Map`'s `Take`, a `Deque`'s `PopFront` and
  `PopBack`) hands the value out, ending nothing (a `Map`'s `Take` ends the key); a store over an element (`v[i] = x`,
  a `Map`'s `Put` of a key it has) is a store over a place, below; growth moves the elements and ends none;
- a store over a place holding such a value (S4) lets go of the old one after the new value is made and before it is
  stored (a variable's only while it holds one); a place reached through what a call gives is not stored over so;
- a value a call gives that no place written for its value takes (`r := Res(1)`, an argument for a reference parameter,
  a call standing as a statement, a part read through `open(1).fd`) is held where the call lands (O16): registered with
  that scope, and its destructors run when the scope closes (O1), in the reverse order of the registrations.
A block's variables let go before its scope closes - in the reverse order they were declared, among its deferred code,
except that **a variable holding a reference to another is ended before it**: the held one's end waits until every
variable of the block holding it has been ended, and runs then, so no destructor reads a value already ended - and the
scope's registered values after; a join block's variables let go after its wait (P1b), where its tasks have ended, after
its deferred code. A variable *holds* another of its block (both holding values with destructors to run) where a
reference into the other's storage - to it, or to a part it holds by value - may be stored into the first's storage or
into storage the first's references reach: by an assignment, by a call given both - storage it reaches writably (through
a `mut` reference, a function value or an `any` among what it is given) and a reference reaching the other, whatever the
callee does with them, so the order is read off the function itself - or by a lambda capturing both; and through any
number of such steps (`h` holding a reference to a collection that holds one to `r`), each one possible by the types: a
value of the type stored can hold - through its parts and the references it reaches - a reference into a value of the
other's type or a part of it (a function value, an `any` or a type variable can hold any). Two variables of a block each holding the other
- a cycle of such references - is a compile-time error naming both: whichever were ended first, the other's destructor
could read it; ending one before the other refers to it (a block of its own) or holding one by reference
removes it. A `:=` naming a call's value with
destructors to run (`gs := Vec<Grip>()`) declares a variable holding it by value, ordered with its block's others as
above; so does, hidden, a temporary given to a `mut T&` parameter of a call standing as a statement, made where the
argument is when every argument before it is a literal or a local's. A value **registered with a scope** (O16) - a
reference local written for such a value (`g Grip& = Grip(9)`), another temporary given to a reference parameter - is
ended as that scope closes, after the variables of its block, and values registered with one scope end the last
registered first; so one that may hold (as above, through any number of steps) a
variable holding a value with destructors to run, or a value registered after it, is a compile-time error naming the
declaration that holds it by value (`gs Vec<Grip> = Vec<Grip>()`), which its block then ends in the order above - one
holding a value registered before it, in its block or an enclosing one, is ended first and needs nothing. A test ended
by a failed check (P1d) ends its holders in the same order. Where in the scope an instance's storage lies, and whether it was reserved
before its constructor's arguments were built, is not observable. A global holds such a value by value or by
reference, ended as the program ends (O1b), and an array of a run-time length ends its elements, the last first, as its
holder lets go (C11). A generator's variables and by-value parameters
holding one across a `yield` are ended where its walk is let go part way (S20).

**O16.** A value with a destructor that no place written for its value takes (O15) is registered with the scope its
call lands in at the point the call - its **constructor call** (C6), or a call giving it by value - completes, not at
any later assignment, copy, or binding of the resulting reference. Registration is
therefore one-per-construction: a value that reaches a variable, field, or array element by being
copied from an already-constructed instance is the same instance, registers nothing further, and is
destructed exactly once (C10). No storage location is registered on its own account, and no
never-constructed storage is registered at all — in particular, a zero-filled aggregate (D13)
contains no instances and causes no destructor to run. A constructor call no reference takes - one standing as a
statement, read through (`Wrap(x).a.v`), rendered (`$Wrap(x)`) - is an instance all the same: it is registered with
the scope it was built in (where its constructor's instance landed, C2d) and destructed once when that closes. So a
call whose value is registered where it lands - or holds a destructor value through a reference, registered where it
was built - is never landed longer for what its callee's obligations ask of its result scope (O18c, O28): its
destructor would run later than where the call stands. A value a place written for it takes as it is (O15), holding
destructor values only by value, may be: its destructors are its holder's, run where the holder lets go
(`h HeldTwo = HeldTwo(r, 4)`, `r` a by-value parameter holding a `mut` reference, lands where `r`'s references live,
`h`'s destructor still run as its block is left).

Reclaiming storage early (O8d) never runs a destructor: storage holding an instance whose destructor is still to run is
kept until the instance's scope closes, and the destructor runs there, in the order above.

## 9. Constructors and Destructors

Every struct type declares a constructor, and may declare a destructor. These are the only two special,
compiler-recognized blocks a struct type can declare; its methods are ordinary functions with a receiver
(M19).

### 9.1 Declaration

**C1.** A constructor-bearing struct is declared:

```
type IDEN [ type-params ] "struct" [ fn-type-params ] "(" param-list ")" [ "?" error-list ] ( "{" ctor-body "}" | ":" ctor-line ) [ destruct-block ]
```

`ctor-line` is a one-line body (S1b): one statement, or one field's declaration, on the line of its `:` (`type Meters
struct(v F64): V F64 = v`).

`param-list` and `error-list` are as in a function declaration
(§3 D8), the error set carrying the same leading `?` it does there —
a constructor has no `ret-type` slot for the marker to disambiguate against, but it is written all the
same, so that one spelling of an error set holds everywhere in the language.

**C2.** `ctor-body ::= { ctor-field STMNT_END | stmnt }` — a constructor's body is an ordinary
statement block (§6) in which a field declaration is one more kind of statement, so fields and
statements interleave freely in textual order. Fields follow the listing rule (L18a): on different lines they are
separated by the line's end, as any statement is, and on one line by `,` (`{ x, y }`, `{ a := 1, b I64 = 2 }` - several
puns sharing one line are also D12b's several names). A `ctor-field` is exactly one of:

```
IDEN [ "mut" ] ":=" expr           # inferred: type read from expr, as D15 reads it
IDEN type-expr [ "=" expr ]        # explicit type, optional initializer
IDEN                               # bare pun (§9.2) — valid only when no type/initializer follows
```

A field's declared type (explicit, or inferred by `:=`) may carry a reference marker (T24): bare, or
naming a parameter or an earlier field of this same constructor (C2d). An inferred field's type is part of the type's
declaration like a written one: code anywhere the field is reachable reads it as its initializer's type - a function or
method written above the type, another module's code, a global's initializer.

The `STMNT_END` terminating a `ctor-field` follows §1's own rules for any other statement, L20
included, so a whole constructor may be written on one line (`type Point struct(x I32) { x }`).

**C2a.** The fields **are** the constructor's own top-level locals. A `ctor-field` declares, in
addition to a field of the struct type, a local of the same name, initialized to the same value and
visible to everything textually after it — a later field's initializer, or an ordinary statement.
**Every rule governing a local var-decl's initialization therefore governs a field unchanged**: D13's
zero value when no initializer is written, and D14's building of an array. A field differs from a local in exactly one respect — it outlives the call, being
assembled into the constructed value — and in nothing else.
A **bare pun** (C4) declares no local of its own: the same-named parameter it binds already carries
that name and that value. A field name may therefore not collide with a parameter name (except as a
bare pun, where matching one is the whole point) or with an earlier field's name.

**C2c.** A constructor's scope variables (§8 O3) are implicit: one per reference parameter (O4b), and the
**instance scope** — where the instance lands, which a constructor has as a function has its result scope
(O13): bound to wherever the call's result is put (O18a).

**C2d.** In a constructor:

- a field written with a bare `&` lives in the **instance scope**: whatever its initializer builds with no
  storage of its own — a referent, a nested constructor call's instance, text — is built there, and lives as
  long as the instance does;
- a **bare-pun** field of a bare reference parameter lives in the instance scope too, and the argument stored
  in it must outlive the instance (below) - unless the inference gives it a binding of its own (the next bullet);
- a field the inference gives a **binding of its own** (O28: one whose initializer reads a reference parameter, holding
  a view of what the parameter refers to and kept longer than the instance would let it, or a shared field something
  can be stored through, whose equality below would make the instance live as long as its referent) lives where that
  parameter's argument lives - `x := text.Trim()` lives where `text`'s argument does - and one initialized with a new
  value or anything else lives with the instance, as a bare field does. The constructed value carries these bindings, so a
  short-lived instance may refer into longer-lived storage — a cursor or a view into a structure. A function
  receiving such a value as a parameter reads the field at a derived scope standing for that binding (O23a), which
  each call resolves, so it may read, walk, relate and link through the field, and what it builds into that scope -
  directly, or through a callee given the field or a copy of what it refers to (in a local, a `for ... in` element or a
  capture) for a parameter it may build into - goes where the field's referent lives: the scope a call that knows the
  binding passes for it, else the one found from the referent's address while the program runs (O23a);
- a reference parameter written with a bare `&` has its own scope variable, determined by an argument that is
  existing storage (O17); a temporary argument is built in the instance scope (O18a). So does a parameter written
  `T` in a generic type where the instantiation binds `T` to a reference, or to a value holding references (O4b);
- a value field whose initializer builds a value from such a parameter - a nested constructor call or an enum case,
  `e Entry = Entry(k, v)` - lands in the instance: what it holds is held as the instance holds the parameter's
  argument, which is checked where the instance lands (below).

An argument the instance stores in an instance-scoped field must outlive it: wherever the result lands — a
declaration, an assignment's target, a returned value's scope — must be outlived by that argument's scope, and
be exactly it when something can be stored through the argument (O25g, O25c) - which, where the two are scope variables
of the function the result lands in, is an equality its callers show (O10c), whether the instance holds one such
argument or several from different scopes. Arguments asked different things need not share a scope: the instance lands
exactly where those asked to be exact live, and each that need only outlive it must outlive that - so a context
holding a writable reference to its caller's sink and a read-only one to a local `List` (`Ctx(nums, d)`, the list
holding numbers) is built where the sink is and read in the list's block. An argument for a parameter a field names
(`&p`) must outlive the instance too, but never exactly: that field keeps the argument's own scope, so the instance may
be shorter-lived than what it refers to (a cursor, a view), never longer - or the field would point into a scope that
had closed while the instance could still be read.
A shared field given a binding of its own (O28) is such a field: its argument must outlive the instance, never be
exactly it. The exactness O25g needs moves from the instance to the field - existing storage stored through it is held
exactly to its binding (O25c, O23a), what is built through it is built there (E12c), a reference read out of it is
where its binding is (O25a) - so nothing about the field asks the instance to live longer, and the instance is placed by
its other uses (O28): `p := Pass(c)` in a loop's turn lives in the turn while what `p.note(i)` builds through `p.C`
lives where `c`'s argument does. O23b says where such a binding is not kept.
A violation is a compile-time error at that point, reported at the argument.

An argument binds the instance this way only when the instance **may hold** what it refers to, as read off the
constructor's checked body: the parameter is stored in a field (a bare pun included), built into one, passed to a call
together with a field (which could keep one in the other), or shares what it refers to - through a local, a slice, a
call's result handed back from it - with something that is. **Building in the parameter's scope** shares it too: a
field or local placed where `p`'s argument lives (O28), or anything holding such a value - new storage where the argument lives, which the argument's scope must outlive as the argument itself. A value that cannot carry a reference (a count, a flag, a new array of
numbers, T17c) carries nothing, so a constructor that only reads an argument binds nothing for it:
`type Counts struct(text String&) { letters I64 = count(text) }` built from a local may be returned. A constructor
whose body is being checked when its call is (a call inside its own body) binds every such argument.

**C2g (a constructor's own scope is the instance's).** A constructor's top-level locals are the instance's fields
(C2a), so what its body allocates at its top level is allocated where the instance lands (C2c), never in a scope that
closes at its return: a field's referent, what a call through a field builds while the constructor runs (`items.Push(6)`
growing a `List` the instance holds - a use-after-free once, the list's chunk left in the closing scope), and a field's
own storage where a reference to it or a slice of it (E16a) is taken. Its nested blocks keep scopes of their own (O2) for what is made in them,
but a call through a field written in one - `for i in range n { left.Push(i) }` - builds where the field is, in the
instance's scope, as at the top level. A constructor's **by-value parameters** are slots of its frame, which closes at
its return - unless a reference field is given a borrow of one (`keep P& = p`, or a call's result handed back from
`p`): then the constructor's copy is made in the instance's scope at entry (O28). A field punning one, or copying one
(`q := p`), is a copy into the instance, which a reference field may be given. Storage a stack frame would hold but for its size (§2
T7d, over 64KB) is the frame's, not the instance's: it comes from the constructor's own scope, the instance copied out
before it closes - and so does a temporary made at its top level, so a field keeping a slice of one
(`r Array<I64>& = Big(n).a[0:2]`) is a compile-time error (E16a).
What a reference field written with a bare `&` is given, initialized or assigned, must live as long as the instance.

```
type Box struct(v I32) { inner Point& = Point(v, v) }   # inner lives wherever the Box does
type Link struct(v I32, next Link&) {
    v
    next                                                   # lives wherever the Link does
}
l Link& = Link(1, Link(2, null))                           # the inner Link is a temporary: built in l's scope
type Cursor struct(of List&) { list List& = of }          # a Cursor may be shorter-lived than its List
```

**C2e (inline array fields).** An array stored in the instance itself is a value array field whose declaration gives
it a known length the same for every instance (T7d): `m := Array<F32>(16)`, `m Array<F32> = Array<F32>(16)`,
`lock := Array<I64>(MutexWords)` - its length anything T7c knows that reads no constructor parameter (a constant, a
call the evaluator can run, a literal), and in a generic type one each instantiation computes. A value array field
given no such length - none at all, one reading a parameter (`Array<F32>(n)`), a pun of a by-value array parameter,
whose length is each call's - holds an array of a run-time length, the instance's own, copied in where it is given
existing storage (T7a); `m Array<F32>& = Array<F32>(n)` shares one instead. What is stored into one later must have that length (T7d); a value whose length is known only at run time is
copied in through a slice of it, `m = v[0:16]`, checked once (E16b).

**C2b.** A `return` statement is a compile-time error anywhere in a `ctor-body`. A constructor
produces no value of its own to return: the instance is assembled by the language from the field
bindings (C6), and the way to end a construction early is `error` (§7.2 R3), which produces no
instance at all.

**C3.** A field may be assigned exactly where its instance is reached writably - through a local, a parameter, a
`mut` global or a writable reference (S6) - whatever its type: there is no per-field immutability. A field holding a
reference says with `mut` only what its referent permits, `next mut Node&` a writable reference and `name String&` a
read-only one, both assignable through a writable instance; `mut` before a field's value type is a compile-time
error. A `:=` field's `mut` says the same of the reference it infers, and is the same error where it infers a value.
A field nothing outside the type's module should write is kept private (M6a). The local a `ctor-field` declares (C2a)
is writable inside the `ctor-body`, exactly as any other local is, and the instance is assembled from whatever value
that local holds at the end (C6).

### 9.2 Bare-pun fields

**C4.** A `ctor-field` written as a bare name (with no type, no `:=`, no `=`) must match, by name,
one of the constructor's own declared parameters exactly; the field's type is that parameter's own
type, a reference's permission included, and the field's value, for any given constructed instance, is exactly the
value passed for that parameter at the call that constructed it. A bare name that does not match any parameter of
the same constructor is a compile-time error.

**C5.** A `ctor-field` with an explicit type and no `=` initializer takes its type's zero value (D13) —
the same as the local it also declares (C2a). It is never implicitly a pun (unlike C4), even if its name happens to match a parameter.

### 9.3 Constructing and destructing

**C6.** `Type(args)` (E13) constructs an instance: `args` are checked exactly as an ordinary call
against the constructor's own `param-list`, in order, and the `ctor-body` then runs in textual order
(C2) — each `ctor-field` evaluating its own initializer once, at its own position, and binding the
result under the field's name (C2a). If the body completes normally, the result is a value of the
struct type assembled from those bindings' final values. If it instead reaches an `error` statement
(§7.2 R4), or an uncaught error propagates out of a `try` within it (§7.4 R9), the construction
produces that error instead and no instance at all — so a field declared after the failing point is
never evaluated.

**C7.** `destruct-block ::= "destruct" body`. A destructor's body has no error union of its own —
every fallible call within it must be fully caught by a `catch` that leaves nothing uncaught
(§7.5),
since a destructor is never invoked by ordinary calling code and so has no caller to propagate an
error to. Declaring this block is declaring the type `unique` (T13b), but for a collection of the library's, whose
destructor ends what it holds - see C11 and O15 for where its values are held and destructed.

**C8.** Inside a `destruct` block, a bare identifier that names one of the type's own fields (and is
not itself shadowed by a local of the same name) reads that field of the instance being destructed
— there is no `self`/`this` qualifier.

**C7a.** A `destruct` block with no statements is a compile-time error: a destructor exists to release
something when its instance's scope closes, and an empty one releases nothing.

**C9.** A destructor runs, for a given instance, exactly once: where its holder lets go of it (O15) - the scope it was
registered in closing (O16), the block of the variable or parameter holding it by value left, a store over the place
holding it, a collection's removal of it - regardless of which function made it or which function happens to
be executing at that point. The scope being closed (C9a) is, for a by-value holder's, the block it is left from; for a
collection's removal or end of an element, the scope the element lives in - the collection's storage's - never the block
of the collection's code that ends it.

**C9a.** A destructor runs as part of closing its instance's scope, and that scope is its own: what its body
allocates at its top level is allocated in the scope being closed, where the instance lives, which stays alive until
every destructor of it has run and is then reclaimed whole. So a destructor may build through its instance's fields
what they hold (`n.next = Node(k)`, `n` a field living with the instance): the next destructor of that scope reads it.
A value with a destructor that a destructor builds there is destructed as that destructor returns, before the scope's
next one, as one in a function's own scope would be - and so is one a task it spawns builds there (P2): the scope is
the task's to build into as any scope a closure captured is, and what the task built is reclaimed with the rest. Its
nested blocks keep scopes of their own (O2). Each destructor is taken off its scope's list before it runs, so a check
failing inside one while a test runs (S18) ends that destructor alone: the test's unwind closes the scope, and the
scope's destructors not yet run still run, each once (C10).

**C10.** A destructor never runs for a struct type that declares no `destruct` block, never runs more
than once for the same instance, and never runs for storage no constructor call ever produced an
instance in (O16).

**C11.** A struct type that declares a `destruct` block is declared `unique` (T13b), or is generational (T13d), whose
values are never copied - one that is neither is a compile-time error naming `unique`: a destructor releases what one
value holds. The one exception is a **collection of the
library's** - a generic struct of the prelude or std, not declared unique, declaring a destructor (`Vec`, `Map`, std's
`Deque`): its destructor ends the elements it holds, and exists only in its instances holding, by value through their
parts (the elements of an array of a run-time length included), a value with a destructor to run - which are unique by
T13b, as their elements are; every other instance (`Vec<I64>`) has no destructor, is no unique type and copies. Such a
collection's buffer (a field that is an array of a run-time length) is no holder of its elements - they are room past
its count, its destructor's to end - so a store over the buffer ends nothing. A value
with a destructor to run (O15) is held by value in a place written for it whose holder lets go of it - a variable,
a parameter (a constructor's included), a result, a struct field, an enum payload, an element of an array held by
value (of a length known while compiling or not: an array of a run-time length ends its elements, the last first, its
length being in it), an element of such a collection, a global - and its destructors run there (O15). So `Array<Res>(n)`
(its zero values, each ended where a store replaces it), a comprehension, a copy of an array (each element by its own
Copy, E31d), a type of the program holding a run-time-length array of a type argument (`type Buf<T> struct() { a
Array<T> }` as `Buf<Res>`) and a by-value parameter `Array<Res>` each end what they hold. Not where such an array is
reached only through a **reference**: std/list's `List<Res>`, whose chunks a reference names (its copies are second
holders of them), has no holder that lets go of them - a compile-time error at the argument, naming the reference form
and a `Vec`: `Res has a destructor to run, and List<Res> keeps values of it where no holder ends them - write Res&, or
keep them in a Vec<Res>`. And a collection holds such values by value only where they are unique: a copy of one copies
its whole buffer, the positions it vacated too, so one whose elements copy (a holder declaring Copy, E31d) is an error
naming the reference form. A **global** holding one by value has its destructors registered with the program's scope as
its initializer stores it, run as the program ends (O1b); a store over a mutable one ends the old value (O15). A **generator's parameter** holds it by value as
its walk's: ended where the walk ends, is let go part way, or, never started, as the generator is let go (S20). The type named where an expression is - a constructor called (`Res(1)`, `Box<Res>(r)`
naming its own arguments), a case of it - holds no value there; a call's value no place written for it takes is held
where the call lands (O16, D15).

A destructor releases something at the moment its holder lets go, so every name that can still reach the released
thing afterwards must be one that §8 can see. The value has one place (T13b: any other copy of it is a reference to that
place), whose holder is the one that lets go; every reference to it is checked by §8 not to outlive that place - the
by-value holder's block, or the scope it was registered in - and a variable's own mention after its value went on is
an error (T13b). So nothing reaches a released resource, and exactly-once holds: one place, one letting go.

## 10. Compilation Model

### 10.1 Compilation modes

**B1.** Each module — one `.olang` file (§4 M1) — is a **separate compilation unit**, compiled to its own
object file and linked with the others. The command line names one **mode**, the word after `olang`, and there is no
other entry point; or it names a file, which is built and run (B3g):

```
command   ::= "olang" [ mode-word ] { option } { argument }
mode-word ::= "build" | "compile" | "test" | "run" | "format" | "explain" | "help" | "doc" | "fix"
            | "bindgen" | "profile" | "api" | "serve" server
server    ::= "lsp" | "mcp" | "jupyter"
option    ::= "-output" PATH | "-debug" | "-quick" | "-checked" | "-race" | "-sanitize" | "-target" NAME
            | "-define" NAME "=" VALUE | "-update" | "-check" | "-html" DIR | "-library" | "-memory"
            | "-fuzz" NAME | "-fuzztime" SECONDS | "-caps" | "-asm" | "-ir" | "-bench" | "-runs" COUNT | "-install" | "-continue"
            | "-free" ( "early" | "late" )
```

A word ending in `.olang` in the mode's place is a file to run, and one ending in `.ipynb` a notebook to run (B24); any
other word there is a mode, and one that names none is an error listing the modes. A server's mode is two words, `serve`
and the protocol it serves; `serve` alone, or with a word naming no protocol, is an error. Nothing at all after `olang` opens the prompt (B22). After a mode, a word that is no option is one of its files, as written. The modes are `build` (B3), `compile` (B2), `test` (B3a), `run` (B3e), `format` (B13),
`explain` (B11a, B11b), `help` (`help` lists the modes, `help MODE` a mode's options - `help serve lsp` a server's,
`help serve` the servers -, `help file` scripting mode's), `doc` (B14), `fix` (B17), `bindgen` (§11 X16), `profile` (B20),
`api` (B21), `serve lsp` (B15), `serve mcp` (B16) and `serve jupyter` (B23). An
**option** is a word beginning with `-`, written after the mode (or, in scripting mode, before the file), and applies to
the modes this table names; an option given to another mode is an error naming the modes it applies to, and a word
beginning with `-` that is no option is an error:

| option | applies to | rule |
|---|---|---|
| `-output PATH` | build, compile, run, bindgen, profile | B3h, §11 X16, B20, B24 |
| `-debug`, `-race`, `-sanitize` | scripting mode, build, compile, test, run | B2c, B2b, B2f |
| `-quick` | scripting mode, build, compile, test, profile, explain, run, serve jupyter | B2g, B20, B11d |
| `-checked` | scripting mode, build, compile, test, run, serve jupyter | E16g |
| `-target NAME` | scripting mode, build, compile, test, run, explain, doc, serve lsp, serve mcp | B12 |
| `-define Name=value`, `-update` | scripting mode, build, compile, test, run, explain, doc, serve lsp, serve mcp, profile, serve jupyter | B10, §4 M23c |
| `-check` | format, fix, scripting mode, build, test, run | B13, B17, B18a |
| `-html DIR` | doc | B14 |
| `-library` | build | §11 X14 |
| `-memory` | scripting mode, build, test, run | B18 |
| `-free early`, `-free late` | scripting mode, build, test, run | B18b |
| `-fuzz NAME`, `-fuzztime SECONDS` | test | B19 |
| `-bench` | scripting mode, test, run | B19b |
| `-runs COUNT` | scripting mode, run | B19b |
| `-caps` | explain | B11c |
| `-asm`, `-ir` | explain | B11d |
| `-install` | serve jupyter | B23 |
| `-continue` | scripting mode, run | B24 |

`build`, `compile`, `run`, `bindgen` and `profile` take exactly one file, `api` two versions (commits or directories) and a
file or directory, `test`, `format` and `fix` one or more (`fix` also a directory), `doc` one and a name or (with
`-html`) any number, `serve lsp` and `serve mcp` none; for scripting mode, for `run` and for `profile`
every argument after the file belongs to the program (B3f, B4a), one beginning with `-` included - except one of olang's
own options by name (`-define`, `-debug`, `-quick`, ...), which is an error: options go before the file. `--` right
after the file gives the program everything after it unchecked (`olang s.olang -- -debug`). There are no other
spellings: a flag of one character is an unknown option.

**B1a (where the standard library is).** The compiler reads the standard library at `OLANG_STD` where that is set;
else at the directory recorded when the compiler itself was built (the build constant `BuiltStd`, B10c, given as
`-define BuiltStd=DIR` by the repository's build), while that directory holds the standard library; else at `../std`
beside the compiler's own file. So a compiler copied anywhere reads the standard library it was built from, and one
built with none recorded (the seed, a release) the one it is shipped beside. `fix`'s tools (B17) are found beside that
standard library (`tools/` in its parent), else at `../tools` beside the compiler.

**B2.** `compile <file>`: compiles the single module `<file>` to one object file, and stops — nothing is
linked and no other module's code is generated. Every module `<file>` imports, transitively, is still
read and analyzed, because that is where their declarations come from (B2a); only code generation is
confined to `<file>` itself. `main` is neither required nor emitted.

**B2b.** `-race` is an **option** of the modes that build (B1), and it applies
to the whole build: every emitted function is instrumented and ThreadSanitizer is linked in (§6.8 P7).
Because the instrumented form of a module is a different artifact from its clean one, it is named
separately (B4) — so a `-race` build never silently reuses a clean object, and the two can be current at
the same time.

**O2c.** Storage for a local or a temporary is reserved once per **call**, never once per execution of the
statement declaring it. A declaration inside a loop therefore costs nothing per iteration, and a loop of
any length runs in constant stack.

**B2c.** Generated code is **fully optimized by default**, in every mode, for the machine it is built for - this
machine's own CPU unless `-target` names another (B12). `-debug` is the single exception:
it is a checked build (E16g), and it disables optimization so that the emitted code corresponds to the program as written — nothing is
inlined, nothing is reordered, and values live in memory rather than in registers, so a backtrace names the
functions actually called and the state is inspectable. It is an option of the modes that build (B1), and composes
with `-race`. A function a call gives functions to follow (T22c) may be compiled once more for them, where what it
builds differs - unobservable but in speed and size.

**B2g.** `-quick` is a **development build**: optimized at LLVM's level 2 with no link-time optimization (B2d), each
module compiled to native code of its own, so a build - and above all a rebuild after an edit to code many modules
inline - takes a fraction of the default's time, and the program runs somewhat slower (about a fifth, measured on the
compiler itself). It is an option of the modes that build (B1); it says how much to optimize, as `-debug` and `-race`
do, so it is a compile-time error beside either of them. Running a file (B3g), `run` (B3e), the prompt (B22) and the kernel (B23) build at this level where `-quick` is given. A quick object is a distinct artifact (B4), named with
`.quick`. Nothing else changes: the program means what it means in the default build.

**B2e.** Under `-debug` the build also carries **source-level debug information** (DWARF): every function
of the program has a source location and its own name (a test `test TARGET: DESCRIPTION`), every statement a line -
code built for a default argument (D8a) the line of the call leaving it off - and every parameter and local its name,
its type by the name the program writes it (`I64`, `String`, `Point&`, a declared type's own name) and its value:
a number, a `Bool`, a reference (a pointer to what it names), a struct, a tuple or a record (its fields by name), a
fixed array (its elements), a run-time-length array or text (its length and a pointer to its elements), an enum (its
case, and where one carries a payload each case's fields by name), an error value (its word, or `null`), an `any`
(its instance and table) and a function value (its code and environment). A local held in an arena (homed in a scope
variable, O26a) is described where its storage is. Each block, loop body and `join` written in the source is a
lexical block, so a local is shown only where it is in scope. A debugger can therefore break on a function or a
`file:line`, step by statement, show arguments and locals, and print a backtrace in source terms; the formatters of
`editors/debug` (lldb, gdb) show run-time arrays, text, payload cases, `Vec` and `Map` as `$` writes them. A local over
64KB (T7c) is not described. Outside `-debug` no debug information is emitted.

A debug object is a distinct artifact from an optimized one and is named accordingly (B4) — without that,
a `-debug` build would silently reuse optimized objects and be exactly what was not asked for.

**B2f.** `-sanitize` is an option of the modes that build (B1); it builds the **scope sanitizer** into
the whole program: a check, at run time, that storage a closing scope reclaimed (O8) is not used afterwards - a use the
static check (§8.4) should have refused. Storage a scope reclaims is overwritten with a pattern (every 8 bytes
`0x7FF57FF57FF57FF5`: a NaN as any float, an integer near its type's maximum, and an address no reference can hold) and
held back from reuse - the most recently reclaimed, up to 256MB or 16,384 chunks in the whole process - unreadable for as
long as it is held back where the system allows it. Reading or writing held-back storage, following a reference read out
of it, or allocating a length read out of it is reported as `use after scope closed: ...` and ends the program as a
failed check does (S18): a test fails and the others run, and outside a test the process aborts. A fault that is not one
of these ends the program as it would without `-sanitize` (an `os.OnCrash` message included). A program that obeys §8 behaves
under `-sanitize` as without it, but for time and memory. It is a **detector, not a proof**: it sees the uses a run made, and
a use of storage no longer held back reads whatever the allocator has put there since. Under the evaluator it changes nothing,
since the evaluator never reclaims storage. A sanitized object is a distinct artifact (B4), named with `.san`.

A **Vec's replaced buffer** (M19d), or a Map's, is treated the same way before its scope closes - however the buffer
was made, a copy of the collection's (QCE) included: a buffer a growth replaced is
overwritten with the pattern and, where the system allows it, made unreadable, so a view of the `Vec` taken before the
growth and used after it - which without `-sanitize` reads the retired buffer, its moved-out elements emptied (M19d) - is
reported as `stale view: ...`
and ends the program as a failed check does. The buffer stays held until its scope closes, and is then held back as
the scope's other storage is.

A **reclaimed generational instance** (O8e) is never reused under `-sanitize`: its storage after the header word is
overwritten with the byte `0xDB` and kept until its scope closes, so a reference wrongly let through reads the pattern,
never a later instance.

**O2d.** Where a call binds one of a callee's scope variables to the caller's own scope, the **block** that
means is decided by what bound it. A binding an argument determines (O17) refers to the block the
argument's referent lives in, which may be any number of blocks out from where the call is written. A
result scope the call is not given lands where its result goes (O18a), and where the result goes nowhere it
refers to the block containing the call.

Without the first half, a call written inside a nested block allocates the callee's result into that
block's scope, and a value the caller holds outside it is reclaimed at the block's closing brace.

**B2d.** A build is **link-time optimized**. Each module is compiled to an intermediate form and the whole
program is optimized once, at the link, so a call into another module is subject to inlining — and to
everything inlining enables — exactly as a call within one module is. This holds wherever optimization
holds: `-debug` (B2c) disables it along with the rest, and `-race` (§6.8 P7) does not use it, because
attributing a report to the right function depends on code not moving between them, and `-quick` (B2g) leaves it out
to build faster. Those builds produce
distinct artifacts already (B4), so an optimized object and one that is not are never mixed.

One consequence is visible: the object file `compile` writes holds that intermediate form rather than native
code, which is what `compile` produces in any compiler that was asked for link-time optimization. It links
normally here; it is not a native object for another toolchain to consume.

**B2a.** A module's imports are resolved from their **source**, exactly as they are within one program:
there is no separate interface, header, or metadata file, and none is generated. A prebuilt library is
therefore its sources together with its object files, and a signature is never stated in two places
that could disagree. This matters beyond convenience: a function's scope obligations (§8 O10b) are
derived from its body, so a separate interface would carry a fact its own source is the only authority
for.

**B3.** `build <file>`: builds one program, with `<file>` as its root module. Every module reachable from
`<file>` by imports is compiled as in B2, and the results are linked into one native executable.
`<file>` must declare a `main` function (§10.2). A module's object is rebuilt when it is older than
that module's own source **or than any source it transitively imports** — an object depends on the
signatures it was compiled against, so a change to an import invalidates it even though its own source
did not change. Every module counts as importing the prelude (§4 M19d), so an edit to a prelude file
invalidates every object. An object's name carries, beside its module's identity made readable, a hash of the
identity and the real source path of every module it is compiled against - its own, its transitive imports' and the
prelude's - so an object is only ever taken for the build of the files it was built from: two modules whose readable
names coincide (`geom/rect`, `geom_rect`), two roots of one file name outside the working directory, and one module
compiled against two commits of a remote repository (M23a's checkouts are different directories) or two standard
libraries each have objects of their own, whatever the files' times are. The runtime (§8.7) is one object of its own,
compiled from the standard library's `std/runtime` for the build's target and modes and linked into every program
once; it is named by a hash of what it is compiled from, so a build reuses it exactly when that is unchanged, and every
module's object name carries that hash too, since an object holds the runtime's declarations and the parts it inlines.

**B3a.** `test <file> [<file> ...]`: for each listed file, independently, compiles that file as its own
root module (transitively pulling in its own imports, exactly as `build` would) and runs every
`test { }` block declared *directly in that file* (§10.4) — not those declared in any module it
merely imports. `main` is not required in this mode, and is not run even if present. Each listed
file's compilation and test run is independent: a compile-time error in one listed file - or a listed file that does
not exist or is a directory, or the compiler itself failing on one, with a fatal or an internal error - does not
prevent the others from being checked and run, and the exit status is nonzero when any listed file failed to build or
failed a test. The files are built and run one at a time, in the order listed, and what one file's build holds is
released before the next begins: a list needs the memory of its largest file, not of the whole list. Each test's
result is written out as the test ends, and a file whose tests' process is ended by a signal - a crash - is reported as
such, so what ran before it is never lost. Tests that can start a task run in a build of the race detector (P7a). After the files, words that name no file and end in no `.olang` pick the
tests to run in each: a test runs when it names a target (B7a) a word is, or whose type a word is (`Map` runs `Map`'s
tests and `Map.Get`'s), or when its description holds a word as text; with no words every test runs. Words that name
none of a file's tests fail that file's run, its line naming the words and, where one is near (an edit distance of
about a third of the word), the nearest target or description: `f.olang: no test is named by 'Bax' - did you mean
'Box'?`, and that file's run ends with the status 3. Over several files such a file is no failure where another listed
file has a test the words name; where none has, the run fails, its last line `no listed file has a test named by 'Bax'`.

**B3e.** `run <file> [<argument> ...]`: builds the program whose root module is `<file>` as `build` does (B3: into `build/`
beside the working directory, objects reused while current, `main` required, `-output` (B3h) naming the executable), with
the options it is given (`-quick`, B2g; `-checked`, E16g; `-debug`, `-race`, `-sanitize`, `-memory`; `-target`, `-define`,
`-update`), saying nothing when the build succeeds, and then runs it in the compiler's place, as B3g says: its command
line is B3f's, its standard input, output and error are the compiler's, and the status it ends with - 128 and the signal's
number where a signal ends it, as a shell says - is the mode's. A compile-time error is reported as `build` reports it, with
status 1, and nothing is run. Another architecture's program (B12a) runs in an emulator, given the program's path.
`run FILE.ipynb` runs a notebook instead (B24).

The **evaluator** - the compile-time evaluator (K1) run over a whole program - is not a mode of the command line. A program of
the compiler's own testing sets the environment variable `OLANG_EVALUATE` (to any value), and then scripting mode (B3g)
**interprets** the program whose root module is `<file>` instead of building it, and `test` runs each file's tests the same
way (below); no option is read for how to build, and `-target` sets the build constants it decides (B10a) and names this
machine only. What follows says what the evaluator does.

Under it, the program whose root module is `<file>` is interpreted instead of built. The
program is analyzed exactly as under `build` - `main` is required (B4), and every compile-time error is reported the
same way, section 8's included (where values live is the same scope pass's, so a program the build refuses is not
run, a construct this compiler does not check yet among what it refuses), but for an unread local (D3b) and an unused
import (M5a), which are only untidy: each is a **warning**, a row `path:line:column: warning[RULE]: message` with its
source, written to the standard error before the program runs, which runs as it would without it (the evaluator's `test`
keeps them errors, as `test` does) - and then `main` is run by compile-time evaluation (§13 K1) with the effects K1 refuses performed:
nothing is generated, nothing is linked and no file is written. It behaves as the built program would run (B5):
globals are initialized imports first (B5a) and may be read and written, an `extern` function (§11) is called in
the interpreting process, `os.Exit` ends it with its status, an error escaping `main` is reported as B5
says, an atomic operation is performed, and a check the language guarantees - a failed `assert`,
`unreachable`, a slice out of range (E16b), an array length out of range (D14b), lanes of different lengths (E39),
an `as` that does not hold (E32) - aborts with the message the built program prints; the evaluator (B3e) is a checked build
(E16g), so an index out of range, a division by zero or of the least value by `-1` and a shift out of range the program
wrote abort the same way, with the message a checked build prints. Where the built program's behaviour is otherwise **undefined** - an index
the language makes out of range, a conversion out of range - or where it traps reading through a null
reference (T2b), the interpreter stops, naming the operation and where it is, with status 1. A `join` block's tasks
(§6.8) run as K1 runs them: one after another, at the join - after its body and its deferred code - each to
completion, in the order they were spawned. That is one of the orders the built program may run them in, so a program
whose tasks only compute, or hand values on through a channel with room for them, runs as built; one whose tasks need
each other at once cannot: a wait for another thread - a condition variable waited on, as a channel's `Send` to a full
channel or `Recv` from an empty one does - made by a task, or while tasks wait to run, or without a time limit at all,
stops the interpreter, saying so and naming the task, since nothing else runs to end it. (A wait with a time limit
and no task in sight waits that time out, as the built program would with nothing to wake it.) Each scope is
reclaimed as it closes (§8) and each destructor runs where its holder lets go of its value (O15, O16), as in the built
program. An `extern` function is called with numbers, `Bool`s, arrays, structs of numbers by reference (X10, X11), an
extern type's reference and pointers C gave; one with any other parameter or result - a struct by value, a struct
holding a reference, a function value C would call (X13), a C function pointer made or called through (X13a) - stops the interpreter the same way. The libraries the
program links (X9) are loaded into the interpreting process before
`main` runs, a library's name as its shared library (`libNAME.so`, or the library a linker script of that name names
first), so its functions are found as the built program
finds them; one that cannot be loaded - a static library, an object, a library not there - is an error naming it and
why. Whenever the interpreter
stops a program on something it does not run, the blocks it is in are still left as the built program, which would
go on, leaves them: their deferred code (§6.9) runs, innermost first, before the stop is reported. Where the built
program itself ends - `os.Exit`, a check failing - deferred code runs only where the built program's
does (S19c), and an error leaving `main` runs it on the way out, as in the built program. `-race`, `-debug` and `-sanitize` choose how code is generated, and the evaluator builds nothing, so they are not its
options; `-update` and `-define` apply as to any build, and `-target` sets the build constants it decides (B10a) - naming this machine's architecture
and system (B12a). The runtime's own functions (§11 X6) are provided by the interpreter itself, over the
interpreted program's command line (B3f). Interpreting is much slower than running the built program, and each frame
costs the interpreter more memory than the built program's stack does, so it suits short runs. Recursing deeper
than the interpreter's stack holds stops it, naming the call, with status 1 - never a crash; so does a comparison of
data that holds itself (E10).

Under the evaluator, `test <file> [<file> ...] [<word> ...]` runs each file's tests by the same evaluation instead of building
them: the file analyzed as `test` analyzes it (`TestBuild` true, its tests checked), then its tests the words name (B7a,
every test where none is given) run as its test binary runs them (B3a) - each global set first, each test `ok - NAME`
or what stopped it and `FAIL - NAME` (`FAIL - NAME: T.W` and the trace where an error left it, S16, S18d), then the
counts, the status 1 where one failed and 3 where the words name none of its tests. The test binary's command line
(B4a) is its path as `test` builds it, then the words; the running test's name and file are given to std as the
harness gives them (B19), and no fuzzer runs (`std/fuzz`'s input is the empty one). A test a check fails (S16, S18a) is
left as the harness leaves it (P1d): every scope still open, in every frame, closed innermost first and its
destructors run - no deferred code; a `!` that failed it is followed by its error's trace (E35, S18d); words that name
none of a file's tests are said as `test` says them, the nearest target or description suggested (B7a). A forked child that takes its
test's recovery point away ends on a failed check as the built child does. `-define` and `-update` apply; the options
saying how to build are not read, and a `-target` naming another machine is an error (B12a).

**B3f.** `<file> [<argument> ...]` and `run <file> [<argument> ...]`: every argument after `<file>` belongs to the program and is
passed on to it as written — one beginning with `-` included, which is never read as a flag of the compiler's. The
program's command line (B4a) is `<file>`, as written, followed by those arguments.

**B3g (scripting mode).** Running a file, `olang [<option> ...] <file> [<argument> ...]` - a file ending in `.olang` where the mode
would stand (one ending in `.ipynb` is a notebook, run as B24 says) - builds the program whose root module is `<file>` as `build` does by default (unchecked, `-O3`, link-time
optimization, B2d; `-quick`, B2g, and `-checked`, E16g, are its options, and `-debug`, `-race`, `-sanitize` and `-memory` apply as
to `build`) but **into olang's own cache** - the directory `olang/run` of `$XDG_CACHE_HOME`, else of `~/.cache` - rather
than into `build/`: every module's object is reused there while current (B3i), the binary is named by the file and where
it is run from, and nothing is written beside the program or in the working directory. The cache is kept within 1 GiB,
the files used longest ago going first, never the program just built (B3i's caps). The program is analyzed as under `build`, `main`
required (B4), but for an unread local (D3b), an unused import (M5a), which are only untidy, and a condition the same on
every build (S8a), which a script switches code with: each is a **warning**, a
row `path:line:column: warning[RULE]: message` with its source, written to the standard error before the program runs,
which runs as it would without it. The build says nothing when it succeeds, and the program is then run in the compiler's
place: its standard input, output and error are the compiler's, its command line (B4a) is `<file>` as written followed by
every argument after it - one beginning with `-` included - and its exit status is the compiler's (a signal that ends it
ends the process, which a shell reports as 128 plus its number). An error escaping `main` is reported as B5 says, with the
error return trace (S18d) where the build is checked. A compile-time error is reported as `build` reports it, with status 1,
and nothing is run. Since a line starting with `#` is a comment (L4), a file whose first line is `#!/usr/bin/env olang`
runs as a script. A program for another architecture is no file to run - `run` (B3e) builds and runs it in an emulator, B12a.

**B3h (the output).** `-output PATH` names what `build` or `compile` writes: `build`'s executable is linked at `PATH`
instead of `build/<name>`; `compile`'s object is built in `build/` as before (so it is reused while current, B3) and
copied to `PATH`. The directory `PATH` names must exist - the compiler makes none, and one that does not is an error
naming it - and `PATH` must not be a directory. `-output` is no option of any other mode (B1).

**B3b.** A symbol a module defines is named from that module's **identity** (§4 M22a) — its path — never from
anything about the compilation it happens to be part of: an object compiled on its own has to agree with one
compiled as part of a whole program. The naming is injective - distinct identities, and distinct names within
them, never give one symbol (`geom/rect` and `geom_rect` are two modules of one program; module `a` declaring `b_c`
and module `a/b` declaring `c` define different symbols). Two modules whose identities coincide - possible only for
modules identified by a file name alone (M22a) - therefore collide, and that is a compile-time error. A std module
named directly on the command line takes the identity its importers give it.

**B3c.** The language's own runtime support is emitted by **every** module's object, under one shared
name, and the duplicates are discarded at link time.

**B3d.** The instantiations of generics (§12 G16) are the **whole program's**, and are defined by the object
of the compilation's **root** module only — `build`'s and `test`'s root, or `compile`'s one module — each under one
shared name per B3b; every other object refers to them. An ordinary module's object therefore depends on
nothing but its own module and its imports, and is correctly reused by any program that imports it. The
root transitively imports every module of the program, the prelude included, so its own staleness (B3) already
covers every change to the instantiation set. Copies a `compile` object of another module carries are discarded at link time. In
`build` and `test` the root's instantiations may be held in several objects, each holding those that one module, the
first to name them in the program's order of modules (the root's own last), names; what is built is the same either way.

**B3i.** Since a module's object depends on nothing but its module, its transitive imports (the prelude's included), the
files their embeds read (E38), the
compiler and the build's modes, target and build constants (B3d), and what the program decided that its code or an
import's reads - the value of each function fact read (G42), which may depend on the whole program (whether C may call
it back), the calls through `x[i]` not made in place (E31b), and the program's globals through which a call may write
what a value result handed back as a view reads (D9h) - `build` and `test` keep what each module's object is
made from - its IR - under a hash of exactly those inputs (`build/rec/`), with the instantiations it names. A later
build whose module has the same inputs takes that IR as the module's and does not make it again: the module is still
checked, as every module is, but nothing of it is lowered or emitted, and the instantiations its object names are made
in the root's as before (B3d). What is built is the same program either way. A kept record that is not whole, or whose
contents do not match the hash it carries, or that names a fact this build does not decide alike, is never taken; the
module is made again. A build with `-memory` (B18) makes every module again, so what it reports covers all of them.

The same holds for what checking a module finds that is judged over its code alone. Beside the IR, `build` and `test`
keep, for a program that checked cleanly, a **front record** of each module under the same inputs and the facts its
checking read (`build/rec/NAME.KEY.f...`): its bodies' summaries for M19g (what each may grow, view, keep and hand
back of its parameters and the globals), its functions' signatures with their inferred error sets (R1a), and its
globals' baked values (K2). A later build whose module has the same inputs and reads the same facts takes the summaries
and does not judge that module's own bodies for M19g again; a body of a generic's instance, and the root's, are judged in
every build. Every body is still checked otherwise (the scope rules of section 8 and early freeing read every body),
and what is built and reported is the same either way. A front record that is not whole, does not match its hash or
names a fact this build decides otherwise is never taken.

The scope rules of section 8 are judged the same way (**scope records**, `build/rec/NAME.KEY.s...`). Section 8 judges a
program's bodies over its call graph's strongly connected components, callees first, a component until its obligations
stop growing (O10b, O10c), and the field inference (O23a) judges the whole program again in rounds. Each judging of a
component made in a program the rules found nothing wrong in is kept, under the inputs of every module its bodies come
from (for a generic's instance, the modules declaring its type arguments too), with what it read: the summaries of the
bodies it reads but its own (their obligations, what they may build into, keep and store), the marks of the constructor
fields it reads (the field inference's), the round it was judged in, the few sets the rules read of the whole program
(which fields any body assigns after construction, which bodies a `become` chain holds, the precompiled modules), and
the judgings of the same bodies before it in the build. A later build finding, at the same point of its rounds, a
component with the same inputs that reads all the same takes that judging - where each value is built, and what the
bodies require of their callers - and does not judge the component again; anything else is judged. What is built and
reported is the same either way: a judging is kept only where nothing in it was wrong, so one taken says nothing, and a
record that is not whole is never read. `olang serve lsp` and `olang serve mcp` check a program as `olang test` does in the
directory they run in, keeping and taking the same front and scope records, so a check after an edit judges again only
what the edit reaches.

The records are a cache, kept within a **cap**: of each module, the records under the four inputs it was last built or
checked with (a record taken counts as used), and of the whole directory 1 GiB, what was used longest ago going first -
never a record under this build's inputs, nor one used in the last ten minutes, so builds side by side do not take
each other's away. A record's inputs include the compiler, so without the cap a directory a compiler is developed in
kept a full set of records for every compiler that ever built there. A file a build that ended part way left
half-written goes once it is ten minutes old. Every cache olang keeps for itself (`$XDG_CACHE_HOME/olang`, else
`~/.cache/olang`) is kept the same way, each within a cap of its own, what was used longest ago going first and never
what the build using it uses or anything used in the last ten minutes: running a file's builds (`run`, 1 GiB, B3g), the
prompt's (`cells`, 512 MiB, B22), the analyzing tools' projects (`analysis`, 1 GiB, B15a), `olang fix`'s tools (`fix`,
128 MiB, B17), the translations of C imports (`cimport`, 256 MiB, X17), and a ThinLTO link's cache beside a build's
objects (`thinlto`, 512 MiB, B2d). A remote repository's checkout (M23a) is kept, never evicted: a build needs it whole
and cannot make it again without the network. What goes from a cache is only made again where it is wanted next.

A module whose object is made apart from the program that uses it - by `compile`, or kept as a library of objects - is
a **precompiled module**, and at its boundary **the defining module decides**. Every decision its object carries is made
from that module and the inputs above alone: where the storage its code builds is placed, and which scopes a field it
declares may be given. What its code frees early is not among them: each place's decision is read where the program is
linked (O8d), so a precompiled module frees what the program using it decides. What a program using it reads of it is what an importer reads of any
module (its declarations and the facts of its own code). Nothing a program using it does changes what its object does:
where code of the program would need one of its decisions to be otherwise - a store giving a field the module declares
storage of a scope the module's own code does not give that field - the error is in the program's code, at that store,
naming the field, never in the precompiled module (O23's field sets). A module `compile` makes with an object store
(B3j) is recorded there as compiled apart, by its identity and text: a program built with that store, whose copy of the
module has that text, uses it as a precompiled module.

**B3j.** An object is named by a hash of what it is made from (B3), so builds in different directories that make the
same object make it under the same name. With the environment variable `OLANG_OBJECTS` naming a directory, `build`,
`compile` and `test` take an object they need from that directory when it holds one of that name, instead of compiling
it, and leave every object they compile there too, whole or not at all. The directory is a cache shared by builds, which
may run side by side: what is built is the same either way.

**B3k.** Builds may run side by side in one directory. An object one of them is compiling, another that needs it waits
for rather than compiling again (the first claims it with `NAME.lock`, a directory holding its process number, removed
once the compile ends; a claim whose process has ended, or older than half an hour, is taken over). The IR a compile
reads is a file of its own build's, renamed to its readable name once compiled, so no build writes the IR another's
compile is reading.

**B3l.** The text a failed check prints - its `FILE:LINE:` and what failed (S18a), an error's trace entry (S18d), a `!`'s
report (E35) - is not part of the code naming it. In `build` and `test`, each such text is a constant named by the
function holding the check and how many such texts that function named before it, and defined in an object of its own
for the module (or the root's code, or the instances) that holds only those texts and is compiled without link-time
optimization (`NAME.HASH.loc.o`). A line added or removed above a function therefore changes no object holding code,
only the text objects. What is printed is the same either way. `compile`, which makes one object, keeps the texts in it.

**B3m (how many compiles at once).** A build's objects are compiled side by side, and a ThinLTO link's back ends run as
many at once as they are. How many: the environment variable `OLANG_JOBS`, where it holds a positive number; else one
per processor online, but no more than the memory available when the compiles start (`MemAvailable`) holds at 512 MB
each, and at least one. With `OLANG_TIMES` set, a build says on the standard error each phase as it ends - the front
end's passes, the compiles (each as it ends, `n/m`), the link - with how long it took and the compiler's resident
memory, now and at most. Neither changes what is built.

**B25 (the busy indicator).** Where a compiler process waits - on the front end, clang's compiles, the link, a fetch of a
remote package, a prompt cell's build and run - and its standard error is a terminal (and `TERM` is not `dumb`), it draws on
that line, once the wait has lasted 300 ms, six dots in three columns by two rows (each column the braille character
`U+2806`, the middle two rows of a cell) with the gap going clockwise around them, a frame every 90 ms, beside what is waited on (`compiling`,
`linking`, `fetching OWNER/REPO`, `running`). It is redrawn in place and erased as the wait ends, and before anything
else is written to the terminal - a diagnostic, a program's output, a test's - so the output is what it would be
without it. It is never drawn where the standard error is a file or a pipe, and `OLANG_SPINNER=0` turns it off.

### 10.2 Program entry

**B4.** In `build`, `profile` and `run` modes, and scripting mode (B3g), the root module must declare a function named `main` with exactly this shape:
no parameters and no success type - with no error set (`fn main() { ... }`, which then cannot fail, R1d), or one
written (`fn main() ? SomeError, ... { ... }`) or inferred (`fn main() ? { ... }`, §7 R1a, which may come out empty). Any other shape (parameters,
a `ret-type`) is a compile-time error. There is no
other valid `main` signature; in particular, there is no "return an int/bool status" convention.

**B4a (the command line and the environment).** A program's command line and environment are not passed to `main`.
The runtime keeps them from the moment the process starts — before any global is initialized (B5a), so a global's
initializer may read them — and a program reaches them through the runtime's functions (§11 X6). The command line is
the program's own name first, as the operating system gave it (scripting mode or `run`, B3f, the file as written), then
each argument in order. A test binary's command line is its own name alone. Scripting mode, `run` and `profile` give the
program every word after the file (B1); a word there spelled as one of olang's options is an error saying to put options
before the file, never the program's argument (the user's call) - the program gets it only after a `--` written right
after the file, which is not passed on.

### 10.3 Process exit

**B5.** Running the compiled program (`build` mode), or running it as a file (B3g, `run` B3e), invokes `main`. If it returns normally (falls off
the end, or a bare `return`), the process exits with status `0`. If an error (§7) escapes `main`
uncaught, it leaves `main`'s blocks as it leaves any function's - their deferred code, errdefers and destructors run
(S19, S19e, O15), whether or not its word carries a payload (T19b) - and then the process prints `unhandled error:
TypeName.WORD\n` to `stderr` (naming the specific declared error type and word that escaped) and exits with status `1`.
`main` is the root module's plain function of that name: a method or a builder named `main` is an ordinary function. The type is named as source writes it outside its
module: with its module's alias before it (`io.Error.Failed`, `chan.Error.Closed`), except a type of the prelude, or of the
root program itself, which is written bare (`ListError.Empty`). The same name stands in a failed test's line, in `!`'s
message and in the error trace, whether the program is built or interpreted. What follows that line is the error's trace in a
test or debug build, and how to get one in any other (§6.7 S18d).

**B5b.** A program ends with any other status only by calling `os.Exit(code)` (the `std/os` module), which ends the
process with `code` as its status — of which the platform passes on the low 8 bits — running the process's normal exit
path. It ends the **process** whatever is running, a test included: a test that calls it ends the whole test run. It is
`noreturn` (D8e), so a call to it leaves for D10a and fits where any value is expected.

**B5a.** Every module's global variables (§3 D12) are initialized before `main` runs. Within a module, a global's
initializer runs **after the initializers of the globals it reads** - directly, or through a function it calls,
at any depth; declaration order decides among globals with no such dependency between them. A call through a
function value counts as a call of any function named as a value in what runs (or in the initializer of a global
it reads that holds one), since that is what it may reach. Globals whose initializers read each other - a cycle,
including one reading itself - are a compile-time error naming them, since none of them can be set first.
Across modules the order is **imports first**: a module is initialized after every
module it imports has been. Where imports form a cycle (§4.6 allows one), the relative order of the
modules in that cycle is unspecified, so a global initializer that reads a global from another module in
the same cycle has no defined value to read and must not be written. Compile-time evaluation (K2) reads a
global's value as this order sets it, so whether a global is computed while compiling never changes what another
reads.

**B6.** A failed runtime check (S18) - a failed `assert`, `unreachable` reached (S16d), a null reached by `x!` (E35),
a guaranteed check (S18a) - outside a test ends the process with **status `2`**: a broken guarantee, apart from an
error ending it, which is status `1` - one escaping `main` (B5), one a `!` took (E35), or a refused write of the
prelude's `Print`/`Println` (M19d) - and from what `os.Exit`
reports (B5b), a decision. A task ending the program ends it with the status of what ended the task (P6). Neither
raises `SIGABRT` or leaves a core dump unless `OLANG_CORE=1` was in the environment as the program started (S18); a
real crash - a segmentation fault and the like - ends by its signal as before (`os.OnCrash`, std/os).

### 10.4 Test blocks

**B7.** `test-decl ::= "test" [ IDEN [ "." IDEN ] ] STR_LIT body`, valid as a top-level declaration in any module.
`STR_LIT` is the test's description. A `test` block has no error union of its own and raises nothing with
`error` (R3); a `try` in it need not catch everything it covers, and an error that leaves its body fails the test
(S16).

**B7a (a test's target).** A test may name what it is an example of, before its description: `test Twice "doubles"
{ }` - a function, a type, `Type.Method` or `Type.Builder` (D19), of its own file (private ones included; for a
method or a builder, its declaration is in the file, its type anywhere). A method's type is the receiver its declaration writes: `Array` for an
array's method (`test Array.Windows "..."`, `fn (a Array<T>&) Windows`), and for a default over a constrained type
variable the trait that constrains it (`test Iterator.TakeWhile "..."`, `fn (it mut I&) TakeWhile<I Iterator<T>, T>`).
A target naming nothing of the file, or something another file
declares, is a compile-time error, and so are two tests of one target with one description. Its run reports it by its
target, `ok - Twice: doubles`, `FAIL - Twice: doubles`; `doc` lists it under the target as an example, its body as the
file writes it (B14), and a hover on the target shows the first of them (B15). A target changes nothing about how the
test runs.

**B8.** A `test` block is only ever executed under `test` (§10.1 B3a), and only for the file it is
directly declared in. Each test in a run prints its own description together with pass/fail, and
one test failing (§6.7 S18, inside the block itself) does not stop the remaining tests in the same
file, or any other listed file, from running.

### 10.5 Conditional compilation and build constants

**B9.** An `if` statement written at the **top level** of a module — `top-if ::= "if" expr top-branch
[ "else" ( top-if | top-branch ) ]`, `top-branch ::= "{" { top-decl | top-if | top-set } "}" | ":" top-decl` (a
one-line branch, S1b: one declaration on the line of its `:`) — is **conditional compilation**:
exactly one of its branches (the first whose condition is true, or the `else`, or none) is part of the
module, and the declarations in the others do not exist. Nothing runs at the top level, so a top-level
`if` has no other meaning. A branch may hold any top-level declaration — types, functions, globals,
`extern` declarations, imports and `test` blocks — further top-level `if`s, and the assignments giving a global
declared above its value (D13e). A branch that is not
taken is not parsed or checked in any way beyond matching its braces: it may use names, types and syntax
that exist only where it would be taken. An `if` inside a function or test body is an ordinary `if` (S8):
S8a and S8b say when its condition is dead code and when the build decides it.

**B9a.** A top-level condition decides which declarations exist, so it is decided before the module's
types are resolved where it can be: when it uses only **literals**, **build constants** (B10), and
**immutable globals** the module declares at its top level outside every conditional — in any of its files
— whose own initializers are built the same way, or whose value `-define` gives (a build constant's default, B10c); combined with parentheses, `not`, unary `-`, `* / % + -`,
the six comparisons, `and` and `or`. It must evaluate to a `Bool`. Text (a string literal, a text build constant,
or a global holding one) compares with `==` and `!=` **by content**. A mutable global has no value a build
could decide on and is rejected, as are globals defined in terms of each other.

A condition decided this way is decided **exactly as the program would decide it**, or it is left to B9c. Every
number keeps its type: a literal's adapts (T6), a build constant's is its literal's (T6a), a global's is the one it is
declared with or, for `:=`, its initializer's. Two numbers combine only where they meet (T6b, E6d) - an integer of a
type of its own never meets a float, and is a compile-time error beside one; an integer literal adapts to a float - and
an operation's result must fit the type it is computed in. One that would not - it **wraps** in the program (E6c), or
has no value (a zero divisor, the most negative value divided by `-1`, E6a) - is decided by B9c instead, as is a global
whose type the value depends on: a float narrower than `F64`, or a number of a declared type. Floats are computed as
`F64`s. A `U64` value - a decimal literal above `I64`'s maximum, or a build constant holding one - is beyond what this
evaluation computes in, so a condition reading one is decided by B9c too. `and` and `or` evaluate their right side
only when their left does not decide them (E7): a right side that is
never evaluated is read for whether its values combine and for nothing else - nothing it names is a value the condition
depends on.

**B9c.** Any other condition — one that calls a function or a method, reads a global computed by one, names
another module's declaration, or computes a value B9a cannot (one depending on a type's width) — is decided by
**compile-time evaluation** (§13): the program is checked
without the branches of such conditions, each condition is then checked as an ordinary `Bool` expression
in its module and evaluated, and the program is checked again with the branches chosen, repeating while a
chosen branch holds further such conditions (to an implementation-defined depth). Diagnostics from every
attempt but the last are not reported. A condition that cannot be evaluated (K1) is a compile-time error
naming the operation that prevents it and where it is written; so is one using a declaration that exists
only inside a branch still being decided, since its value would depend on the choice it is making - an error
naming that declaration and where it is; a condition that does not check for any other reason is an error saying its
own errors. Text
compares here as it does everywhere else: a `String` by content, through its `Eq` (E10a).

**B10.** `-define Name=value`, given any number of times to a mode that loads a program (B1), defines a
**build constant**: an immutable global named `Name`, visible by its bare name in **every** module of the
build, whose type and value are those of a literal written as `value`. `true` or `false` is a `Bool`; text
that is - after an optional `-` - one whole integer literal (L10) is an integer, and one whole float literal (L12) an
`F64` (each typed by T6a: `-define N=5` is an `I64`); anything else — or anything in double quotes — is text, a `String` (T29c), so it
compares, renders and passes as any other text does: `-define Version=1.2.3` is text. A value beginning `0x` or `0b` is
always a number and must be a valid one (`-define X=0x` is an error), and a number must be one a literal can be (L10): a
decimal integer at most `U64`'s largest - above `I64`'s maximum it is a `U64`, as its literal would be, so
`-define X=18446744073709551615` is a `U64` - or, negated, at least `I64`'s most negative value; a `0x`/`0b` one a bit pattern of
at most 64 bits; and a float that is not an infinity. A malformed or out-of-range value is an error naming the `-define`
flag that gave it. `-define Name` with no `=` defines `Name` as `true`, a `Bool`. The flag is one word: `-define` followed by
a word that is `=` or begins with `=` (`-define IO = true`) is an error saying to write `-define IO=true`, with no spaces
(the user's call).
A build constant is an ordinary immutable global in every other respect: it may be read, borrowed and
passed, and never assigned. A module declaring a top-level name equal to a build constant's is a
compile-time error, unless the declaration gives it a default (B10c), as is defining one name twice.

**B10c (a build constant's default).** An immutable global declared at the top level of a module outside the standard
library, whose type is one a `-define` value can have - `Bool`, `I32`, `I64`, `U64`, `F64` or `String` - is a **build
constant with a default**: `-define` of its name replaces its initializer, the value read as B10 reads it and fitted to the
declared type as a literal written there would be (`-define Port=443` for `Port I64 = 8080` is an `I64`); a value that does
not fit is an error naming the flag, and a bare `-define Port` (B10's `true`) for a default of any type but `Bool` is an
error saying it needs a value (`-define Port=443`). Without `-define`, the declaration's own value stands. The declaration stays its
module's global - its bare name in the module, `m.Name` from an importer - while `-define Name=value` still defines the
build constant `Name` every module sees (B10), the two holding one value; every such declaration of the name takes it.
Whether `-define` names it or not, it is configuration as a build constant is: a condition reading it depends on the build
(S8a, S8b). Any other top-level declaration of a name `-define` defines - a function, a type, a mutable global, a global of
another type, one in the standard library - is B10's error; and a condition naming a name that exists nowhere (B9c,
S8b) says it may be a build constant `-define` did not define.

**B10a.** Every build defines nine build constants of its own, and `-define` may not redefine them. Six describe its
target (B12): `TargetOs`, `TargetArch` and `TargetCpu`, text naming its operating system (lowercase: `"linux"`, `"android"` (B12e) or `"windows"` (B12f)), its
architecture (`"x86_64"`, `"aarch64"`) and its CPU as clang names it (`"cascadelake"`, `"x86-64-v3"`, `"generic"`);
`TargetVectorBits`, an `I64`, the width in bits of the vectors the generated code computes with - `512` where the
target has AVX-512, `256` where it has AVX, `128` with only SSE2 or on `aarch64` (Advanced SIMD); and `TargetHasFma`, a
`Bool`, whether the target has fused multiply-add instructions - whether a float's `Fma` (X8, M19d) is one instruction or a call.
`TargetHasTileDot`, a `Bool`, whether the target has AMX BF16 tile products (amx-bf16 and amx-tile) - whether
`tile.AddDot` (E39a) runs on tile registers or as its exact fallback.
Three describe the build: `DebugBuild`, `RaceBuild` and `TestBuild`, `Bool`s saying whether it is `-debug`, `-race` and
`test` respectively.

**B10b.** The build constants' values are part of what a module compiles to — a top-level condition may
take a different branch under different ones, and compile-time evaluation (K2) may make one part of a
global's data — so a module's object is a distinct artifact for each set of values of the `-define` names its
import closure mentions (B4). Changing a value rebuilds exactly the modules that mention it, directly or
through an import, and never reuses an object compiled under the old value; a module that mentions no
changed name is not rebuilt, and changing a value back finds the earlier objects current.

### 10.6 Targets

**B12.** Every build is for a **target**: an architecture, an operating system, and a CPU of that architecture, whose
instructions the generated code may use and whose costs it is tuned for. `-target TARGET`, an option (B1), names it; without it the target is `native` - **the machine the compiler runs on**, its
own CPU with every instruction set extension it has, as clang's `-march=native` finds them. `TARGET` is one of:

- `native`;
- a CPU of this machine's architecture, by the name clang gives it: an x86-64 level - `x86-64`, `x86-64-v2`,
  `x86-64-v3`, `x86-64-v4` - or a processor, `skylake`, `znver4`; what is built runs on every machine with that CPU's
  instructions;
- a triple, `ARCH-linux-gnu` (with any vendor between, `x86_64-pc-linux-gnu`), and after it `:CPU` for a CPU of that
  architecture - without one, the architecture's own baseline (`x86-64`, or `generic` for `aarch64`);
- an Android triple, `aarch64-linux-android` or `aarch64-linux-androidLEVEL` with an API level from 29 up
  (`aarch64-linux-android35`), `:CPU` after it as for the others (B12e);
- a Windows triple, `x86_64-windows` (also written `x86_64-windows-gnu`, `x86_64-w64-windows-gnu` or
  `x86_64-w64-mingw32`), `:CPU` after it as for the others (B12f).

The architectures are `x86_64` and `aarch64`, the operating system Linux with the GNU C library, Android on
`aarch64` (B12e), and Windows on `x86_64` (B12f). A CPU and its
extensions are what clang resolves `-march=CPU` (`-mcpu=CPU` for `aarch64`) to. Any other target, a CPU its
architecture does not have, or `native` after another architecture's triple is a command-line error. Without clang -
which the evaluator (B3e) otherwise does not need - scripting mode takes `native`, on x86-64, to be the x86-64 level this processor has.

The target decides the build constants `TargetOs`, `TargetArch`, `TargetCpu`, `TargetVectorBits`, `TargetHasFma` and
`TargetHasTileDot`
(B10a), so a program chooses code for its target with an ordinary `if` on them (B9, S8b) - and the compile-time
evaluator, reading the same constants, takes the same branch (K1). Generated code computes with vectors of
`TargetVectorBits`, whatever width a CPU's own tuning would prefer, so the width a program reads is the one its loops
use.

**B12a (another machine).** A target whose architecture or operating system is not this machine's is **another
machine**. `compile` gives each module's object for it; `build` links them with the target's C library, which clang
finds where the system keeps a cross C library (`/usr/aarch64-linux-gnu`, say) or under the directory
`OLANG_SYSROOT` names; `test` and `run` (B3e) build the same way and run what they built through an
**emulator** - `OLANG_EMULATOR`, a command whose words are split at spaces, else `qemu-ARCH` or `qemu-ARCH-static` found
on `PATH`, told where the target's C library is (`OLANG_SYSROOT`, else `/usr/ARCH-linux-gnu` where that exists) - and
where there is none, that is an error naming what to install. Running a file (B3g), which runs the program on this machine, and
the tools that analyze for an editor are for this machine only: another machine's target is a command-line error for
them. An object holds the target's intermediate form (B2d), compiled to the machine's code at the link, so another
machine is built for only where the clang found can compile all the code the runtime holds for it: LLVM 18's AArch64
back end cannot compile `BF16` code, so with it `aarch64` is refused, and with clang 19 or newer it is built for. While
compiling for another machine, a call of a function of the C math library that is not exact (X8) is not evaluated
(K1): the target's own library may give another result. An exact one gives the same result everywhere, and is
evaluated. The runtime's own functions (X6) read the C library's structures as the target's lays them out.

**B12e (Android).** `-target aarch64-linux-android[LEVEL]` builds for Android, on its C library bionic, for the API
level LEVEL - 29 (Android 10, the first with the thread-local storage the runtime uses) where none is written, and a
level below 29 is a command-line error. `TargetOs` is `"android"` and `TargetArch` `"aarch64"`. It is another machine
(B12a), built with the **Android NDK**: its clang, linker and C library, whatever clang B12d would choose - the NDK in
the directory `ANDROID_NDK_HOME` names, else `ANDROID_NDK_ROOT` (the directory holding `toolchains/llvm`); without
either it is a command-line error saying to set one. C imports (X18) are translated from the NDK's headers for that
level. `build` gives a position-independent executable linked against the system's `libc.so`, `libm.so` and
`libdl.so`; `build -library` (X14) a shared library an Android app loads - a NativeActivity's, its export fns its
entries (`ANativeActivity_onCreate` among them where the program defines it). `test` and `run` link the program
**statically** (bionic's loader is not on this machine) and run it in the emulator (`qemu-aarch64`), as for B12a.

**B12f (Windows).** `-target x86_64-windows` builds a Windows program for x86-64 (the triple `x86_64-w64-windows-gnu`):
`TargetOs` is `"windows"` and `TargetArch` `"x86_64"`. It is another machine (B12a), built by the build's own clang (B12d)
with mingw-w64's C runtime headers and import libraries - which clang finds where the distribution installs them
(`/usr/x86_64-w64-mingw32`), or under `OLANG_SYSROOT` - and linked by LLVM's linker, lld, into `NAME.exe`, the C runtime
(msvcrt) and the system's libraries (`kernel32`, `ws2_32`, and those `extern link` names, X9) linked as their DLLs,
everything else statically. C imports (X18) are translated from mingw-w64's headers, on which C's `long` is 32 bits wide (X1
"long" is `I32` there), except `pthread.h`, which is the runtime's own (its locks, conditions and threads are a word each,
zero when ready, over Windows' SRW locks, condition variables and threads). An extern function and an export fn cross
with the Win64 calling convention (X11): a struct of 1, 2, 4 or 8 bytes as an integer of its bytes, any other by a
pointer to a copy, and as a result through a pointer the caller gives. `test` and `run` run the program under **Wine**
(`wine64` found on `PATH`, else `/usr/lib/wine/wine64`, else `wine`; `OLANG_EMULATOR` names another), as for B12a.
`build -library` is not built for Windows. Not on Windows (a program naming them does not build): POSIX headers
mingw-w64 does not have (`sys/wait.h`, `poll.h`, `sys/mman.h`, `sys/socket.h` ...), and therefore std's `prop` and
`ffi`; std's `net` is Winsock's there and `tls` Schannel's (secur32, crypt32), with the same API; `os.ReadLink` fails with `Failed`; `os.ExecInPlace` runs the program and ends this one with its
status, since Windows replaces no process's program.

**B12d (clang).** A build compiles and links with clang, of LLVM 18, 19 or 20 - the intermediate form written is one
all three read. The clang used is the first of: the one `OLANG_CLANG` names (a path, or a name looked up on `PATH`);
the one a release of olang carries beside the compiler, `../llvm/bin/clang` from the compiler's own directory; and the
newest of `clang-20`, `clang-19`, `clang-18` and `clang` found on `PATH`. Which one is used changes no program's results
(B12c), only which targets it can build for (B12a); clang's version is part of every object's name (B3), so changing
clang rebuilds.

**B12b.** What a module compiles to depends on its target - the instructions used, and the build constants' values
(B10b) - so the target as resolved, its triple, CPU and extensions, is part of every object's name (B3). A build for one
target never reuses an object built for another, and changing the target back finds the earlier objects current.
`native` is resolved before the name is made, so a build directory taken to a machine with another CPU is rebuilt.
What clang resolves a target to, and clang's version, are kept under `OLANG_CACHE` (`probe/`, beside M23a's checkouts),
keyed by clang's own file (where it is, its size and its time), the question asked and this processor's model and
extensions, so a build asks clang once rather than every time; the evaluator (B3e) keeps nothing.

**B12c (one result on every target).** The target changes how fast a program runs, never what it computes - except
where the program itself asks, through the build constants. The generated code never fuses a multiplication and an
addition into one rounding: `a * b + c` rounds twice on every target, and `a.Fma(b, c)` (X8, M19d) once on every target -
the target's instruction where it has one, the C library's function where it has not. It never reorders a
floating-point computation, and never uses an instruction whose result is not IEEE 754's: on x86-64 the `BF16`
conversions of AVX512-BF16 and AVX-NE-CONVERT treat subnormals as zero, so a target's extensions are taken without
those two. `F16` and `BF16` arithmetic gives T5's result on every target: carried out in `F32` and rounded once to the
type, a sum, difference, product, quotient or square root of `F16`s or `BF16`s is the correctly rounded one (`F32`
holds at least twice their precision and two bits more), which is what a target's own instructions for them give.

### 10.7 Diagnostics

**B11.** Every compile-time error is reported as one line, `path:line:column: error[RULE]: message`, followed by the
source line it is about and a caret line marking the token it is about (`^`, then `~` under the rest of the token).
`line` and `column` count from 1, the column in bytes (as editors' error lists read it); the caret line counts
characters, so it stands under the token on a line holding UTF-8 text (L1).
`RULE` is the rule of this specification the error applies, and is left out, with its brackets, for an error no rule
states (`expected '}', found 'x'`); several are separated by `, `. An error about a whole file is `path: error[RULE]:
message`, and one about no file - the command line - is `olang: error[RULE]: message`. A **note**, adding to the error
before it (where something was declared, which instantiation of a generic was being checked), is a line of its own in
the same form with `note` in place of `error[RULE]`, followed by its source. The error's own line is its **headline**,
what is wrong in about 80 characters; a message with more to say splits it Rust-style into rows of the same form that
follow it with no source of their own, at the error's place: a `note:` row saying why it is wrong, and a `help:` row,
after every other note, saying what to write instead. A message that says it all in its headline has neither. A **warning** - what scripting mode says in place of an error that
is only untidy (B3e) - is a line in the same form with `warning[RULE]` in its place, followed by its source. The message names what it is about - the
name, the types, the counts involved - and says what to write instead where that is plain, in a few words; the
explanation of the rule is the rule itself (B11a). Errors are reported in source order - by file, then line - whatever
order they are found in, and the last line of a failed compilation is `compilation failed with N errors` (`1 error`).
A name that names nothing - a local, global, function, type or module alias, a field or method, an enum case, an
error type or word, a scope name, an import, a named argument, a test target, a command-line option - ends its message
with the **nearest name** that would have been allowed there, ` - did you mean 'x'?`: the candidate fewest
single-character edits away (insertions, deletions, substitutions; letters compared without case), counted only within
about a third of the word (at most `(length + 2) / 3` edits, and fewer than the word's length); of two equally near,
the one met first - a local or parameter in scope, then an import's alias, then the module's own names and the prelude's
types and constants. No candidate that near, no suggestion.
An error identical to one already reported - the same message about the same token, found again by another check that
reads the same thing - is reported once, and counted once.
A statement reports at most **one error about where something lives** - a rule of §8, C2d's or T17c's - since a scope
found wrong is wrong for every check that reads it after, and the first says what to change; a statement nested in it
(a clause's block, a lambda's body) is one of its own. Where such an error is about an argument or a value made in a
block of this function that closes too soon, and the place it has to live is where another variable lives, a note at
the local it was made as - following what it was read or borrowed from - says to make it there:
`'text' is made here, in a block that closes first - keep a copy where it is kept ('$x', 'x.Copy()')`.
An error met in the **standard library's** code (the prelude or `std`) while it is checked for one of the program's uses
of it - a generic instantiated with the program's types - is the program's, since the library cannot be changed where
it is used: it is reported at that use, the innermost one in the program's own files, with a note at the library's line
(`in the standard library's code, here`) and the notes of the uses around it. Where the use names the type argument
the error is about (a zero value the library needs, D13c), it is reported at that argument, with a note naming the
reference to hold instead (`'Chan<Ticket&>' holds it by reference, whose zero value is null`).
Every diagnostic is written to standard output. Colour is used only when standard output is a terminal, and not when
`NO_COLOR` is set or `TERM` is `dumb`, so a file, a pipe or a program reading the output gets plain text.

**B11a.** `explain RULE` prints the text of rule `RULE` of this specification - from its definition to the next rule or
heading, under the heading of the section holding it - and compiles nothing. The rule is the one an error's brackets
name; a first letter written in lowercase is read as uppercase (`explain t6b` is T6b). The specification is found as the
standard library is (M23): `../SPEC.md` beside the compiler. Without it, or for a rule it does not state, `explain` is an
error.

**B11b.** `explain FILE NAME` prints one top-level item of `FILE` as the compiler sees it, once the program `FILE` is the
root of has checked: nothing is built, and a program with errors reports them instead. `NAME` is a function, a type, an
error type, a global, `Type.Method` or `Type.Builder` (D19). A function is printed with its whole signature - its receiver, parameters with
their types, results, and its error set, an inferred one (`?` alone, R1a) written out - then its requirements (D17),
each a line `# requires: cond`, and its scope
obligations (O10b), each a line `# scopes: a outlives b`, `return` standing for its result scope; a generic one is printed as
declared, then each instance the program made with its own errors and obligations. A struct is printed with its
constructor's signature, its fields, its builders (D19, B14), its methods and the traits with no type parameters it meets; an enum with its
cases, an error type with its words, a trait with its methods; a constructor's requirements follow its signature. A global is printed with its type and, where it is baked
(K2), its value as `$` renders it, else `set at startup`. A name `FILE` does not declare is an error. The first word
tells the two forms apart: `explain` with a word ending in `.olang` and a name is this, a rule is B11a.

Under a function's signature (and each instance's, and each method's under its type) a line `# effects: ...` says what a
call may do beyond computing its result, read off its body and every body it may call: `none`, or each of - the
parameters it writes through (`writes through 'out'`), those it calls through (`calls through 'f'`, each such call
counted by what the parameter's type promises, G42), `writes a global`, `allocates`, `allocates only where it fails` (G42's failing ways) or `allocates nothing`, `may grow a
Vec`, `starts tasks`, the classes of B11c it reaches (`files`, `network`, `processes`, `environment`, `threads`, `C`),
else `calls C`, `may end the program`, `may block` or `never blocks`, `recursive`, `always ends` (G42's `Terminates`),
and `may be computed while compiling` (K1a: no C but C's math, no mutable global read or written) - a destructor the body
registers or runs counted as G42's facts count it. A call through a
function value whose type writes no effect word, or through an `any`, is `anything`, and so is a call of C (G42's) in a program C may call back (O8d condition 3)
- `anything - it calls C, which may call the program's export fns`; a body that did not check is `not known`. Under a generic function, a line
`# T needs: Less, a walk ...` for each type variable says what its body asks of it beyond its written constraint
(G18a). Under a function that cannot become a value (T21), a line `# not a value: ...` says why: a method is called as
one (M19), an extern by its name (X1), a generic is a value only named with its type arguments (G12), one compiled per
length of an array it takes by value (G29) has none. Under every other function a line `# fits: fn&(a mut N&, b N&)
keeps b in a noalloc ...` gives the tightest function type it is a value of (T21c): its signature with its inferred
error set, then the effect words its body breaks none of (G42's facts, in the canonical order) and the relations its
scope obligations say (`keeps b in a`, `borrows a`), so a place holding it can copy the type; a function held in locals
and results only (T22a) says so after it. A function judged in twins (T22c) lists them, one line each - `# followed for:
f = 'link', at FILE:LINE:COLUMN`, the function values followed and the call that first asked for the twin. `doc` (B14),
the language server's hover (B15) and `serve mcp`'s `explain` and `doc` (B16) show the same lines; completion (B15) offers the
promise words, and after `keeps`, `borrows` or `in` the parameters of the signature being written.

**B11c (what imports reach).** `explain -caps FILE` prints, for the program `FILE` is the root of once it has checked,
each module it loads - the root first, then its imports in the order loaded - with what code of the module may reach,
through everything it calls: `files` (opening, creating, removing or renaming one, a directory, a path read through
the file system), `network` (a socket, a connection, a name looked up), `processes` (starting, waiting for or signalling
one), `environment` (reading or setting its variables), `threads` (a task started, `spawn` or a thread C makes) and `C`
(an extern or a C import the module calls itself, outside the standard library); each class with the module where it is
first reached - `files (std/os)` - or `none`. A class is counted where it is gained, by the C function gaining it:
reading, writing or closing a descriptor already open (the standard streams among them) gains nothing. A module's line
covers all of its own code - its functions, lambdas and the instances of its generics the program makes - so what a
call through a function value or an `any` runs is some module's code, said on that module's line. The prelude and C
imports have no line. The mode reads what the checker already holds; no other build computes it.

**B11d (a function's code).** `explain -asm FILE NAME` prints the machine code of the function `NAME` names, and
`explain -ir FILE NAME` its optimized LLVM IR, as `build` compiles the program `FILE` is the root of (B3): at `-O3` with
link-time optimization - the code the link generates, which is where it is final - or at `-O2` per module under
`-quick` (B2g); for the machine `-target` names (B12, another architecture's code included); with `-define`'s
constants (B10) and `-update` (§4 M23c). `NAME` is a function or `Type.Method`, as B11b takes it; a name of no
function is an error. The build differs from `build`'s in one thing, which makes its objects distinct artifacts (B4,
named with `.listing`) and changes no instruction: its debug information holds each function's lines and names (B20a's),
as a profile build's does (B20), and nothing else - no frame pointers, no sampler - while LLVM's optimization remarks are
kept beside each object and gathered from the link. Nothing is run, and no program is written.

The function's code is printed as LLVM's back end writes it, each line of source it comes from interleaved as a comment
before the instructions made from it - `FILE:LINE` and the line's text, the line of a function inlined into it being
that function's own (in its own file); code the compiler writes itself, which no line of the program holds, is marked as
such once. Beneath a line's comment come the remarks LLVM made there about the function - what the inliner, the loop and
SLP vectorizers, the unrollers, LICM, GVN, the loop idiom and deletion passes, tail-call elimination, the register
allocator and the assembly printer did (`passed`), declined and why (`missed`), and found (`analysis`) - each said once,
with how many times it was made; a remark on a line left with no code of its own is listed after the code with its
place. A header comment gives the function as B11b prints its signature, where it is declared, how its code was
built, how many instructions the code holds, and the functions inlined into it. A generic function's code is printed for each instance the program
makes, in turn. A function the link left no code of its own says so: inlined at every call - naming where, and, where
that is one function, printing that function's code in its place - or never called. Comments are written as the code's
own language writes them: `#` in x86-64 assembly, `//` in AArch64's, `;` in IR. `-asm`, `-ir` and `-caps` exclude one
another; `-quick` and another machine's `-target` apply to `explain` only with `-asm` or `-ir`.

### 10.8 Formatting

**B13.** `format <file> ...` rewrites each file in place in olang's one layout; with `-check` it rewrites nothing and
writes the name of each file not in the layout, one a line, and its status is 1 when any is not. Only what stands between
two tokens changes - the spaces on a line and the indentation before it - so a file formatted holds the same tokens, the
same line breaks and the same comments, and means what it meant; formatting a formatted file changes nothing. The
layout, which has no options:

- Indentation is four spaces a level. A block's lines are one level in from the line the statement it belongs to began
  on; a bracket's lines one level in from the line it opens on; a line beginning with a closing bracket is at the level
  its bracket's line set. A line continuing a statement - one with no statement end before it (L18), whose line before
  does not end in an opening bracket, a `}`, a type's `>`, a marker `&` or, inside a bracket, a `,` - is one level further.
- Between two tokens of a line there is one space, but none: after an opening bracket `(` `[` or a type-argument `<`;
  before a closing one, a type-argument `>`, `,` or a postfix `++`/`--`; around `.` and a slice's `:`; after a prefix
  operator (`-x`, `~x`, `$x`, `++x`); before a call's `(` and an index's `[`, a lambda's or function type's `fn(` and a
  constructor's `struct(` included - but `fn (receiver)`, and `) (results)` after a parameter list, take one. A type
  variable is a type like any other (`a T`), and a type parameter list sits against the name it follows (`fn
  max<T>(`, `struct<T>(`). A reference marker `&` touches its type (`T&`, `T?&`).
- A `{` has one space before it; a block on one line has one space inside each brace (`{ }` when empty).
- A comment stays where it is, as written; a line comment's trailing spaces go. Consecutive lines each ending in a line
  comment have their comments start in one column, one space past the longest of their code.
- Blank lines are kept, at most one in a row, and none at the start or the end of the file, after a line ending in an
  opening bracket, or before a line beginning with a closing one. No line ends in a space, and the file ends in one
  newline.
- A type-argument `>` written together with an `=` after it (`List<I64>= x`) is written `List<I64> = x`.

A file that does not parse is left as it is and its diagnostics are reported, status 1. A branch the build decides that
does not parse (B9) - one that may be right for another build - is left as written, on every line it is on. The
formatter is part of the compiler: `format` lays files out as the compiler that runs it does.

### 10.9 Documentation and editors

**B14.** `doc FILE [NAME]` prints the documentation of the module `FILE` (L4b): the module's own, then each of its
exported top-level items - a function, a type, an error type, a global - in the order the file declares them, each with
its signature as `explain FILE NAME` gives it (B11b) and its doc comment beneath, indented, a deprecated item (L4b) with `# deprecated` ending its first line (in HTML its listing struck through and the note in bold); a type's fields, cases,
words and methods each with their own, and each item's examples - the tests of its file naming it (B7a), by
description, their bodies beneath - after its doc comment. A type has one constructor; the other ways to make a value are its builders (D19), which a listing gives under the type - after its fields, before its methods, under a `builders` line - the exported ones, as declared. A type is listed with its builders only when the type is itself listed. `explain FILE Type` lists them too, one line each, and the language server's hover on a type shows them. With `NAME` (a top-level item, `Type.Method` or `Type.Builder`, exported or not) it prints that
item alone. The program `FILE` is the root of is checked first; one with errors reports them instead. `doc -html DIR
[FILE...]` writes the documentation of each `FILE` - of every module of the standard library when none is named - as
static HTML into the directory `DIR`, one page per module and an index, each example a section that opens to its body; a module that does not check is left out, its
errors reported, and the status is then 1.

**B15.** `serve lsp` serves the Language Server Protocol on the standard input and output (JSON-RPC 2.0 with
`Content-Length` framing), for the files an editor has open, their text as the editor holds it: diagnostics as the
compiler reports them (B11), a hover giving the item's signature and doc comment (B11b, L4b) and the first test naming it (B7a) with how many
more there are, the definition of a name,
a document's symbols, completion of a module's members and of fields and methods after `.`, and formatting (B13).
Completion after `x.` is answered while the line is unfinished and the body does not check: `x` is typed from what
the file declares, through a chain of fields (`a.b.`); it offers the public fields (a private one in its own module),
the methods declared for `x`'s type or a type it extends, its traits' defaults, and the methods the compiler supplies
(E23, E26b, E31d, E33, E37, P9). Each
open file is checked as the root of its program, again after every edit and in every open file importing it. A file
that does not parse has its diagnostics and answers nothing else; no request ends the server but `shutdown` and
`exit`. For a deprecated item (L4b) the hover shows the note with the rest of the doc comment, its completion item
carries the tag `Deprecated` (`"tags":[1]`), and each use of it in an open file is published as a diagnostic of severity
Hint (4) tagged `Deprecated` (`"tags":[2]`) carrying the note - the only diagnostic published that is not an error; the
compiler never prints it. Inside the quotes of an `import` line, completion offers the next segment of the path: after
`"std/` the modules of the std in use (its `.olang` files without the extension and its folders, `prelude` left out),
after `"./` or `"../` the `.olang` files and folders relative to the edited file's folder, at the opening quote the
roots `std/`, `./` and `../`, and nothing for a remote path; `/` and `"` trigger completion as `.` does. For the
diagnostic M10 a `textDocument/codeAction` request is answered with a quick fix inserting the import M10 names after
the file's last `import` line, or at its start where there is none (`codeActionProvider`).

**B15a (where the analyzing tools write).** The modes that only analyze - `serve lsp`, `serve mcp` (B16), `explain` (B11b), `doc`
(B14) and `api` - write nothing beside the program or in the working directory: the records and objects their checking
keeps go to olang's cache of what it builds for itself (`analysis/` in `$XDG_CACHE_HOME/olang`, else `~/.cache/olang`),
one directory per project - the directory of the file named, else the working directory, named by its hash - so two
projects never share them; the projects' directories are kept within 1 GiB, the one used longest ago going first (B3i's
caps). What they write that was asked for (`doc -html DIR`) goes where it was asked.

**B16.** `serve mcp` serves the Model Context Protocol on the standard input and output (JSON-RPC 2.0, one message a line)
with the tools `check` (a file's diagnostics, each its file, line, column, rule and message), `explain` (B11b),
`doc` (B14, deprecated items marked as there), `format` (B13, the formatted text, the file unchanged) and `test` (B3a, each test's outcome).

**B17.** `fix <file or directory> ...` rewrites code written in an older language to the language of today, by running
the migration tools the language's changes came with (`tools/`, beside the compiler's `std/`; `OLANG_TOOLS` names another
place) over the files - a directory standing for every `.olang` file under it - in the order the changes were made: the
tools that read the text alone first, in that order, then those driven by the compiler's own diagnostics, which need a
file it can read. Each tool changes only the forms it was written for, so there is no version in a file, and running `fix`
on code of today changes nothing. It writes the name of each file it changed, one a line; with `-check` it changes nothing
(the files are put back as they were) and its status is 1 when any would change. What a tool leaves for a person - a
place whose meaning the text alone cannot settle, such as a `try` read in the language of today further than when it was
written (E24) - is written to the standard error, and then a line saying to look at them, and the status is 1, with or
without `-check`. The status is 2 when a file cannot be read or a tool cannot be built or run. The tools
are built when first needed, side by side, into olang's cache of what it builds for itself (`fix/` in
`$XDG_CACHE_HOME/olang`, else `~/.cache/olang`), each program named by the hash of what it is built from - the compiler
(its path, size and time), the standard library's files and the tool's own source with every module it imports beside
it - so a program is built once and found again by every later run with that compiler over those sources; the
programs are kept within 128 MiB, the one used longest ago going first (B3i's caps). A tool runs
only where it may have something to do: each names texts its forms cannot be without (`Init(` for removing
`chan.Init`), and a tool none of whose texts stands in the files is neither built nor run; the tools driven by the
compiler's diagnostics are given only the files the compiler reports an error in (each compiled alone, `compile
-quick`), and none runs where there is none. A tool that is not idempotent - one that reads code of today as old code (`io_print`, `io_try`, `io_fix`,
`precedence_migrate`) - is not run.

**B18.** `-memory` prints, after a build's diagnostics, what early freeing (O8d) decided for the program: a row for
each place that lets go of storage made for it in code that runs again (a loop, or a function other than `main`) and
keeps it until its scope closes - `path:line:column: memory: 'PLACE' keeps what it lets go of until SCOPE closes`, at
the statement letting go, or `removed elements of 'COLLECTION' are kept until SCOPE closes` for what a collection's
removals let go of, or `what a TYPE grows out of in calls here is kept until its scope closes` at the program's first
call, in code that runs again, that may grow a library collection's own storage (O8d: one place for every `TYPE` of
the program, its let-go in the library's code) - then a `note:` row at the reason: the store of a reference into it elsewhere (condition 2), the
value that was not made for it (condition 1), the view in use across the let-go (condition 6) - where the let-go is a
call through a function value nothing is known of, or a call given one, saying so (`which may let go of anything: it is
given a function value not followed whose type does not promise 'pure', and calls through it`) -, the task or the
destructor (conditions 3 and 4); and last a line counting the places and how many free what they let go of at once. Only
the program's places are reported - fields of its types, what its collections hold, and its collections' own storage
grown by its calls - not other places inside the library's collections, whose storage goes with what holds them. SCOPE is the scope of what the place's expression
starts from: a parameter's referent's, named by its type (`the Server's scope`), or a local's function's (`main's
scope`). Places that free at once are counted, not listed; rows for one cause are written once. A collection whose
values have destructors keeps what it lets go of (condition 4). Then a row for each weak place the program declares (T2d), in the order it declares them - `path:line:column: memory:
'prev' is weak: a Node is held by its owning places - 'next', 'head' - and 'prev' reads null once none holds it`, at its
`weak`, the owning places named those fields, payloads and globals declared holding the type; before them, for each
generational type, `memory: a Node is reclaimed where the last owning place holding it lets go of it, once no reference
to one is in use` - or `memory: a Node is kept until its scope closes, never reclaimed early` and a `note:` row with why
(O8e) - and for each call of the program's own across which a reference to one is in use while the callee may let go of
one, `path:line:column: memory: 'l.drop()' keeps the Nodes it lets go of until their scope closes` at the call and a
`note:` row naming the reference (`'h', a reference to a Node, is in use across this call`); then, for each such type
holding arrays in place, `memory: the arrays a Node holds in place are put back with it, unless a view of one is in
use` - or `... are kept until their scope closes` and a `note:` row with why - and for each call of the program's own
across which a view that may be into one is in use while its callee may reclaim one, `path:line:column: memory:
'l.pop()' keeps the arrays of what it reclaims until their scope closes` and a `note:` row naming the view (`'k', which
may view one, is in use across this call`). Before the count of places, a row for each type the program declares that its owning places hold by reference
(O8e's one-holder rule), at the first store into one of them: `path:line:column: memory: Node has one holder: every
instance stored into an owning place is a new one`, or `... Node may be held by two owning places at once, so it has no
one holder` and a `note:` row at the first store handing an owning place an existing instance. Then a line for D9h: how many returns hand a view back, and how many calls read one where it
stands or copy it. After early freeing's rows, a row for each placement made for a view, a part or a capture (O27), in
source order - `path:line:column: memory:
'X' is built in SCOPE, a new one each time it is made, for a view of it kept here` at the view (`for a part of it kept
here`, `for a closure of it kept here`), SCOPE as above or `the result scope`, `the program's scope`, `an outer block`,
ending `- its destructor runs as that scope closes, not at the end of its turn` where X holds a value with a destructor
to run (O15, O27); a
`note:` row at X's declaration naming the copy that would let it go with its turn (`keep a copy of what the view shows,
'$x'`) - and a line counting them. Then, likewise, a row for each site whose storage a `become` keeps in its chain's tail
scope (S21) - `'X' is built in the tail scope of its become chain, a new one each time it is made, for the become here,
kept until its chain's first caller lets go of the result` at the `become` (`a temporary` for a value made at it, `'X'
(its own copy)` for a by-value parameter's), or at an instance with a destructor made in a block a `become` closes, `for
a become closing its block, ...`, ending `- its destructor runs as that scope closes, not at the end of its block` -
SCOPE `the result scope` where the function has one; a `note:` row naming what would let it go with its step (a value
handed on instead, or `return` and the call); and a line counting them.

**B18a.** `-check` beside `-memory` (or alone, in a build of a file) prints B18's report and fails the build - status
1, with `error[B18]: N let-goes early freeing does not follow (O8f)` - where the report holds a **gap** (O8f): a row
`path:line:column: memory: 'PLACE' ... - kept until its scope closes: a let-go early freeing does not follow (O8f)` at
an assignment, in code that runs again, of a place holding storage (an array of a run-time length, or a value holding
one) that no early freeing place follows - an element of an array, a collection's element given a value through
`SetAt` (but text, or a value owning storage only as a collection's arrays of plain values, O8d), a local, a global or
a field of a kind it does not follow - or a B18 row of a place kept for no condition of
O8f's (its value changed in place, a value holding it copied), its row ending `: a let-go early freeing does not follow
(O8f)`, or a row at a call of the program's own code - a removal, a `Put`, a `SetAt` - whose collection's place keeps
what it lets go of for a reason in the library's code. A line counts the gaps before B18's count of places.

**B18b (early freeing off).** `-free late` builds the program with early freeing (O8d, O8e, O8f) off: storage is
reclaimed only as its scope closes (O2b) - no let-go frees what it lets go of, no collection's growth or removal puts
storage back, no generational instance is reclaimed early. Destructors run where they run in any build (O15): only
when storage is reclaimed changes, so a program prints under `-free late` what it prints built as usual, and needs at
most the memory a scope's whole life holds. It is the oracle reviews compare a build against: early freeing runs no
code of its own under it, so a read of storage a let-go released wrongly - which the build, `-sanitize` and the
evaluator, all running the same releases, agree on - shows as an output that differs. `-free early` is the default.
`-memory` beside `-free late` lists no place: nothing is decided. A word after `-free` that is neither is
an error.

**B18c (memory that does not grow).** `f.Keeps`, a fact of function `f` (G42), says whether `f`, with all it may
call, keeps storage it lets go of in code that runs again - a B18 row of a place kept, a gap, or storage a loop's turn
builds that no place lets go of - until a scope closes. It reads `false`, a claim every build proves once early
freeing is decided: where a row of a place kept lies in code `f` may run (for `main`, the whole program), the build
prints those rows, with their notes, and fails at the read with `error[B18c]: F keeps what it lets go of in code that
runs again (N places, each named above), so its memory may grow with every turn - the assert promises it does not`.
So `assert not main.Keeps` in a program that runs for long - a server, a service - makes "its memory does not grow
with its turns" a guarantee each build checks, at compile time only: the program is refused where it is not.

**B19 (fuzzing).** `test -fuzz NAME FILE` fuzzes one test of one file: the test NAME names - as a word of B3a's
names a test, by its target, its target's type or text of its description; naming none, or several, is an error at
the build - built with libFuzzer (clang's `-fsanitize=fuzzer`, every object of the build compiled for its coverage) and
run once per input libFuzzer makes, until a check fails (an `assert`, `unreachable`, a `!`, an error leaving the test,
and with `-sanitize` a reference read after its scope closed, B2f), until it is stopped, or for `-fuzztime SECONDS`
(given without `-fuzz` an error). A run's input is handed to the test through std/fuzz: `fuzz.Check(f)` calls `f(data
Array<U8>&)` on it, and `fuzz.Input()` gives it, failing with `fuzz.Error.None` where no fuzzer runs. The program's
globals are set once, before the first input; each input runs the test as a test run does, its scopes closed when it
returns. The input of a failed run is written to `testdata/fuzz/SLUG/` in the directory of the file - SLUG the test's
name as its run reports it (`Twice: doubles`), each run of characters that are no letter or digit made one `_` and none
at either end (`Twice_doubles`) - and the inputs it found worth keeping to `fuzz/SLUG/` under the build's directory,
where the next fuzzing run starts from them and from what `testdata` holds. The mode's status is 1 where an input
failed, else 0.

**B19a (replaying, property tests).** Every `test` run of a file hands `fuzz.Check(f)` no input: it calls `f` on the
empty input, then on each file under `testdata/fuzz/SLUG/` for the running test, in name order, writing `fuzz:
replaying PATH` to the standard error before each - so an input a fuzzer found fails the test it found it in from then
on. std/prop's `prop.Check(f, cases = 100)` checks a property over generated values: `f` is called on values made for
its parameters' types through compile-time reflection (G32-G38) - numbers, `Bool`, `Char`, `String`, arrays, `Vec`s,
structs built through their constructors (a value the constructor refuses, its checks included, drops the case) and
enums, a case and its fields - each drawn from a run of bytes, fewer and smaller bytes giving smaller values and a byte
of 0 the least. Each case runs in a child process, a copy of the test's, so a failed check ends the case and not the
test; the bytes come from a generator seeded by the test's name, so a run is the same every time. A failing case's
bytes are shrunk - runs cut, bytes lowered - while it still fails; the smallest is written to the standard error, one
`argument N: VALUE` line per parameter as `$` writes it, saved under `testdata/fuzz/SLUG/` (replayed first by every
later run, as B19a's inputs are), and then run in the test itself, so the test fails as `f` does. Under `-fuzz` the
fuzzer's input is the bytes of one case, run in the test's own process.

**B19b (benchmarks).** A benchmark is a test whose body hands std/bench the work to measure: `bench.Run(f)` takes `f`,
a function of no parameters that may fail. `test -bench FILE [WORD...]` builds the file's tests as `test` does (B3a,
the words choosing which run) into a **benchmark build** - distinct objects (B4, named with `.bench`) whose allocator
counts, per thread, the allocations the program's scopes make and their bytes - and in it each `bench.Run(f)` calls `f`
in runs on the test's thread: `Run` takes `runs` (seven unless given another) and a `budget` (a second), and each run is made as `Measurement.Of` makes one over a `runs`th of the budget: one call, then each round as many calls as the last round's pace says would take the
budget (one second unless `Run` is given another) and a fifth more, at most a hundred times the last round's and at
least one more, until a round's calls take the budget together or make 10^9; the later runs make as many calls as the first settled on. The runs are written to the
standard output before the test's own line, `bench NAME  N ops  T ± S ns/op (R runs)  A allocs/op  B B/op`, NAME the test's name as
its run reports it and `/LABEL` after it where `Run` is given a label, T the nanoseconds of one call on the monotonic
clock (the median of the runs) and S their spread, A and B the allocations and bytes of one call rounded down, and `  I instr/op` after them where the machine and
the kernel give a counter of the instructions the thread retires. What the test does outside `f` is not measured. In
every other build, and under the evaluator (where `-bench` is an error, B3e), `Run` calls `f` once and writes nothing,
so a benchmark is a test as well; no other build counts allocations or holds the counting code. `bench.Keep(v)` hands
a value to code the optimizer cannot see through, so work whose result is otherwise unused is done: a number, `Char`
or `Bool` by its bits, any other value through its `Hash` (whose cost the measurement includes).
`bench.Measurement.Of(f)` measures in any build, giving the rounds' last as numbers - its allocations and bytes -1
outside a benchmark build, its instructions -1 where no counter is given. A call of `f` that fails ends the
measurement with its error at once. `-bench` beside `-fuzz` is an error. The evaluator (K1) evaluates no benchmark
build: there `Run` calls `f` once.

A measurement of several runs is a `Series` (`Series.Of(f, budget, runs)`, in any build): its runs' times per call have a
**median**, a **minimum** and a **spread**, the median absolute deviation from the median (unscaled; a run that met a load
spike does not move it), and the counts of allocations, bytes and instructions written are the run nearest the median's.
`bench.Time(f)` measures so in any build, writes `487 µs ± 3 µs per call (median of 7 runs × 2048 calls)` (the unit is ns,
µs, ms or s, the one the median reads best in) to the standard output and gives the median in nanoseconds;
`bench.Compare(a, b, labels)` makes the runs of `a` and `b` alternately (a, b, a, b, ...), writes both lines and `b/a 1.67 ±
0.02 (median of 7 paired runs)` - the median and spread of each pair's ratio - and gives the ratio; `Comparison.Of` gives the
runs. A `Series` renders as a table in a notebook (`Display`, B23).

**What runs, measured (`-bench` of a run).** Given to scripting mode (B3g) or `run` (B3e), `-bench` builds the program as
without it, then runs it once, as it would run, its output its own and its status the command's; the build and the run are
timed apart, and one line is written to the standard error after it, `bench: built in 0.42 s, ran in 1.24 s (1.20 s user,
0.03 s sys, 182 MB peak)`: the monotonic clock's wall time of each, and the child's user and system time and peak resident
memory as the kernel reports them (`wait4`). `-runs N` (with `-bench`, else an error) runs it N times - the first as usual,
the later ones with their standard output discarded - and gives the run time as the median with its spread, `ran in 1.24 s ±
0.02 s (median of 9 runs; ...)`, the user and system times their medians and the memory the largest; a run that does not end
with status 0 ends the series, and its status is the command's. The program's `argv[0]` is the built binary's path. Under
`test`, `-bench` gives each file's run (its build and run time, as above, once the benchmarks in it have written theirs) and,
when several files ran, one line `bench: N files in 12.3 s (U s user, S s sys, M MB peak)` of the whole command.

### 10.10 Profiling

**B20 (a profile build).** `profile FILE [ARGUMENT...]` builds the program FILE is the root of as `build` does (B3) - at
`-O3` with link-time optimization, or as `-quick` says (B2g) - with three differences, which make its objects distinct
artifacts (B4, named with `.prof`) and change nothing a program computes: every function keeps a frame pointer, set up
on every path through it; the debug information holds each function's lines and its name (B20a), and nothing else; and
the runtime's sampler is linked in. No other build holds any of the three - the sampler's code, its symbols, the frame
pointers or the line tables - so a program costs nothing for being profilable. The program is then run with the
arguments after FILE as its own (B3f), its standard streams and the status it ends with the mode's own - 128 and the
signal for one that ends by a signal, as a shell says - and the mode writes its report (B20b). Scripting mode is not
profiled: it runs from olang's cache (B3g), and under the evaluator its time is the evaluator's, not the program's.

The sampler takes the CPU time of each thread the runtime runs - the program's, each task's worker (§6 P1e), each
`os.RunOnStack` thread - in periods of one millisecond, by a timer of the thread's own CPU clock signalling that thread
alone; at each period it records the thread's stack, walked by frame pointers from the instruction it interrupted up to
the frame the thread started in, into a buffer reserved before the program starts, allocating and locking nothing. A
signal the kernel delivers late stands for every period it folded in (a kernel ticking more slowly than the period
gives fewer, heavier samples - their sum is the CPU time). A thread C code starts is not sampled, and a function C
compiled without frame pointers (the C library) is seen but not its caller. The samples are written when the program
ends - by returning from `main`, by `os.Exit` (B5b), by an error leaving `main`, by a failed check, or by `SIGINT`,
`SIGTERM` or `SIGHUP` where nothing else handles it, which then ends the program as it would have - and not when it
crashes; a process the program forks writes none.

**B20a (names).** A function is named in a profile as source writes it outside its module: a module's function by the
module's alias and its name (`io.PutLn`), a method by its receiver's type and its name (`check.Checker.Expr`,
`Vec<I64>.Push` - the type written as `$` spells types), a constructor by its type, a destructor `T.destruct`, a lambda
by the function it is written in (`main.lambda`), a global's initializer `NAME.init`; the root module's own and the
prelude's are bare (`burn`, `Vec<I64>.Push`), as error names print (B5). A function inlined into another is still named
for itself, at its own lines. What the compiler writes itself is named for what it is: the program's entry `startup`, a
spawned call's trampoline `task`. A function of another language is named by its own symbol (`memcpy`); an address no
symbol covers by the address and its file.

**B20b (the report).** The report is written to the standard output after the program's own output, and holds: the
samples, the CPU time they stand for and the threads sampled; the functions by **self** time - the samples landing in
the function itself - with each one's **total** - the samples it is on the stack for, once each - as shares of all, the
functions of at least half a percent of self time, at most 25; the **lines** by self time with their functions, at most
15; and for the five hottest functions the functions they were called from, by share of their total. Then it writes a
**flame graph** to `build/profile/NAME.html` (NAME the program's), or to `-output`'s PATH: one HTML file holding the
stacks - the frame a thread started in at the bottom, each function over its caller, each frame as wide as its share of
the samples, a frame's name and time its tooltip - and a script that zooms to a frame clicked, loading nothing from
anywhere else. The samples themselves are kept in `build/profile/NAME.samples`. Names and lines are read from the
build's debug information by `llvm-symbolizer` - beside the clang the build uses (a release's own, B12d), else on
`PATH`; with none, functions are named by their addresses. Profiling what a program allocates, per site, is not part
of the mode.

### 10.11 Interface differences

**B21.** `api OLD NEW PATH` lists what the exported interface of each module at `PATH` - a file, or every `.olang`
file below a directory, its `testdata` and hidden directories aside - gained, lost and changed between two versions:
`OLD` and `NEW` are each a directory or a commit of the repository the command runs in (whose tree is read relative to
where the command runs in it). Each side's module is checked as `doc` checks a program (B14) - with this compiler and
its standard library - and its exported items and members (functions, types, their constructors, fields, cases, words,
methods and builders, globals, the traits a type meets) are compared by name and by the signature B11b gives them. A
row is written per change, `breaking`, `ok` or - for an item deprecated (L4b) in `NEW` and not in `OLD` - `deprecated`, which breaks nothing and leaves the status alone, and the count of breaking changes last; the status is 0 where nothing
breaks, 1 where something does, 2 where a side is neither a directory nor a commit, or a module on it does not check.
What breaks an importer: a name removed; a signature changed - its parameters, results or receiver, a field's type, a
constructor's parameters, a global's type; an error set grown (a complete `catch` or match of the old set no longer
is); an enum's case, an error type's word or a trait's method added (S13a, R14, T31); a trait no longer met. A function's own `# fits:` words (B11b) are compared by what an importer may hold it as: an effect word it loses (it now
allocates, blocks, can call itself) or a relation it gains (it now keeps an argument, borrows from one more parameter)
breaks, and one it gains or loses the other way does not. A function type written in a function's signature: a parameter's
type gaining an effect word or `borrows`, or losing a `keeps`, breaks (an importer's functions must do less); a result's,
the other way round; a declared function type's or a field's words changing either way breaks. A function's or
constructor's requirements (D17, its `# requires:` lines) are compared as a set: one it did not have before breaks (a
call meeting the old ones may now fail), and only dropping some does not. What does
not: a name added - a function, a type, a method, a field, a global; an error set narrowed; a global's value changed; a
trait newly met.

**B22 (the prompt).** `olang` with nothing after it reads **entries** from its standard input - each a **cell** - and
runs them in one **session**, each built as a file run is built (B3g: as `build` does, `-quick` and `-checked` as the prompt's options - `olang -quick`, `olang -checked` - and the kernel's, B23) and run
in a process the session keeps; with `OLANG_CELLS=interpret` set, or where no cell can be built (no clang, a target that
is not this machine), they are interpreted as the evaluator (B3e) runs a program (B3e), said once. Where the input is a terminal
it asks with `>>> `, and
`... ` while an entry is open: an entry goes on over the next line while a bracket of it, a raw text (L14a) or a block
comment (L4a) is not closed. On a terminal, a cell that wrote anything to the standard output or error is followed by one newline before the next prompt, whatever its output ended with, so that the prompt never draws over the line a cell left unfinished. The session ends at the end of the input or at `:quit`, with status 0.

A cell is top-level declarations and statements in any order, split where a line ends with no bracket open (an `else` or
`catch` beginning the next line goes on with the statement before it, S1b, R9b). Its declarations - `fn`, `type`,
`import`, a global, `extern`, a `test` - join the session's; one declaring a name the session has (a function, a type, a
method `T.M`, an import's alias, a global, a kept value) replaces it, and later cells see the new one. Its statements run
in order as the body of a function of the session's, so `try` passes an error out of the cell. A local the cell declares
at its top level (`x := e`, `x T = e`, `a, b := f()`) is **kept**: once the cell has run to its end, later cells read
and assign it by name as a mutable global of the session, of the type the cell gave it - a value of a `unique` type
(T13b) kept by reference to it - and a parameter or local of a later declaration may be named like it, standing in
front of it (an exception to D3a). A cell whose last statement is an expression giving a value - not an assignment, a
step or a call giving nothing - shows the value as `$` renders it (E11a).

Every cell is checked with the session as one program - its diagnostics as scripting mode gives them (B11), its lines named
`cellN:LINE:COLUMN` (N counting the entries), a loaded file's by its path; unused locals and unread imports of the cell
itself are warnings, an import nothing reaches yet none. A cell with errors changes nothing. A cell that checks is run:
what stops it in order - an error leaving it, a failed assert, `unreachable`, a `!` - is said and the session goes on,
its declarations kept, the locals it declared not; what it assigned to kept values stays. What ends its run otherwise -
a crash, `os.Exit` (its status said), an **interrupt** (Ctrl-C at the prompt, which reaches the running cell alone) - is
said, and the session goes on with its declarations and with its values as they were before the cell.

A value the session keeps stays where its cell made it - never copied or moved between cells, so a reference into it
stays good and a function value or an `any` it holds is kept; one whose type a later declaration lays out otherwise is
**let go**: the cell that lets one go says so (`p is let go: ...`), and the name is then unknown. What a value let go or
replaced holds, and what the session keeps, is reclaimed and its destructors run when the session ends; everything else
a cell made is reclaimed as its scopes close (early freeing, O8d, does not reach across cells). Interpreted (B3e), what
the session keeps is instead copied whole between cells, everything it reaches with it and what two values share still
shared, and a value holding a function value or an `any`, a generational instance (T13d) or a reference to a global's
storage is let go too; an error leaving a cell is said with its trace (S18d), and `os.Exit` ends the session.

Commands begin an entry with `:` - `:type EXPR` (the type of the expression's value, as B11b writes types), `:load
FILE` (the file's text run as a cell), `:set vi` and `:set emacs` (the keys, below), `:help` and `:quit`.

Where the standard input and output are both a terminal, an entry is **edited** before it is run, the terminal in raw
mode only while it is read: the entry is drawn again as it changes, coloured by its tokens, its characters UTF-8's.
Enter runs it where it is complete and otherwise goes on over a new line, indented as the line it leaves (four more
after an open bracket); Ctrl-C gives the entry up, Ctrl-D on an empty entry ends the session. A paste (the terminal's bracketed paste,
asked for while an entry is read) goes into the entry as typed text, its line ends the entry's own, drawn once; where
the entry is complete when the paste ends it is run. The **history** is the
entries run, a blank one or one the same as the entry before left out, the most recent 1000, kept in
`$XDG_STATE_HOME/olang/history` (else `~/.local/state/olang/history`), one entry a line with `\` and line ends
escaped. The keys are emacs's (bash's): Left, Right, Home, End and Delete, Ctrl-B, Ctrl-F, Ctrl-A, Ctrl-E, Alt-B and
Alt-F (and Ctrl with an arrow) by words; Backspace, Ctrl-D, Ctrl-K and Ctrl-U (to the line's end and start), Ctrl-W
and Alt-Backspace (a word back), Alt-D; Ctrl-Y puts back what the last of these took, Ctrl-_ undoes; Up and Down (Ctrl-P,
Ctrl-N) move between an entry's lines and, from its first or last, to the entry before or after in the history, which
is recalled whole; Ctrl-R searches the history for an entry holding what is typed, again for an older one, Ctrl-G
giving the search up; Ctrl-L clears the screen. Or vi's (`set -o vi`): insert mode as emacs's keys, Esc to normal
mode (the prompt `::: `), where `h l w b e 0 ^ $` move, `j k` move as Down and Up, `x X D C dd cc d`/`c` with a
motion (`cw` to the word's end), `r ~ u p P` change, `i a I A o O` go back to insert mode, `/ ?` search the history
toward older and newer entries, `n N` again, and a count before a command repeats it. `:set vi` and `:set emacs`
choose, remembered as a line `edit vi` or `edit emacs` in `$XDG_CONFIG_HOME/olang/prompt` (else
`~/.config/olang/prompt`); `OLANG_EDIT=vi` or `emacs` overrides it. Output to a terminal is coloured too - the kinds of
diagnostics' rows and a shown value by its tokens - with the 16 standard ANSI colours, and nothing is coloured where
`NO_COLOR` is set and not empty. Input that is not a terminal is read as lines, as before; where it is read as lines from a terminal, no prompt is
written for a line already read or waiting to be (one pasted).

**B23 (the notebook kernel).** `olang serve jupyter CONNECTION_FILE` is a kernel of Jupyter's messaging protocol (version
5.3): it reads the connection file (JSON: `ip`, `key`, and `shell_port`, `control_port`, `stdin_port`, `iopub_port`,
`hb_port`), listens on those five ports, speaks ZeroMQ's wire protocol (ZMTP 3.0, the NULL mechanism) on them, signs
every message it sends with HMAC-SHA256 under the key and drops every message it reads whose signature does not match.
Its cells run in one session as the prompt runs them (B22), named `In[N]` in diagnostics (N the cell's
`execution_count`): what a cell writes to its standard output and standard error is published as `stream` messages, the
value it shows as an `execute_result` whose data holds `text/plain` (`$` rendering, E11a) and, where the value's type
declares `Display` (below), that rendering under its MIME type (a PNG's bytes in base64); a cell that does not check, or
that stops, publishes an `error` (`CompileError` or `RuntimeError`, one traceback row per line of what was said) and
replies `error`. An `interrupt_request` on the control channel interrupts the running cell (B22),
`is_complete_request` answers `incomplete` while an entry would go on at the prompt, `complete_request` offers the
session's names and the keywords starting with the word before the cursor, and `shutdown_request` ends the kernel with
status 0. Input is not read (`stdin` is connected, never asked). `olang serve jupyter -install` takes no file: it writes the
kernel's spec, `kernels/olang/kernel.json` under `$JUPYTER_DATA_DIR` (else `~/.local/share/jupyter`), naming this
`olang` and `serve jupyter {connection_file}` as its command line, so Jupyter offers olang as a kernel.

**Rich display.** The prelude declares `type Display enum { Html(t String)  Markdown(t String)  Latex(t String)
Svg(t String)  Png(bytes Array<U8>) }`, its `d.Mime()` (`text/html`, `text/markdown`, `text/latex`, `image/svg+xml`,
`image/png`) and `d.Body()`, and the trait `type Displayable trait { Display() Display }`. A type renders itself richly
by declaring `fn (x T&) Display() Display`, and so meets `Displayable`; only the kernel calls it, for the value a cell
shows. The language gives the method no other meaning: `$x` and the prompt still write the text form.

**B24 (running a notebook).** `olang run FILE.ipynb`, and in scripting mode `olang FILE.ipynb`, runs a Jupyter notebook (nbformat 4, JSON) without Jupyter:
its code cells, in order, in one session as the kernel runs them (B23) - each named `In[N]` in diagnostics, N its
`execution_count` - and writes the notebook back to FILE (or, under `run`, to `-output PATH`). Each code cell's `outputs` are replaced
by what Jupyter stores for it: a `stream` for what it wrote to its standard output (`stdout`) and to its standard error
and diagnostics' warnings (`stderr`), text as the lines it ends; an `execute_result` for the value it shows, its `data`
as B23's kernel gives it (`text/plain` and the value's `Display` under its MIME type, a PNG in base64) and the cell's
`execution_count`; an `error` (`ename` `CompileError` or `RuntimeError`, `evalue`, one `traceback` row per line) for a
cell that does not check or that stops. A code cell with no source is not run and has no output or count; a markdown or
raw cell, every other member of the notebook and its metadata are written back as read, the metadata's `kernelspec`
naming olang where it had none. A cell that fails ends the run with status 1, the code cells after it left with no
output; with `-continue` they run too, the status still 1. A notebook that cannot be read, is no notebook or cannot be
written is status 2. A notebook runs alone: a word after it other than an option is an error, and `-continue` given
with a `.olang` file is an error.

## 11. External Functions

**X1.** `extern-decl ::= "extern" ( extern-entry | [ "link" STR_LIT ] "{" { extern-entry STMNT_END } "}" ) STMNT_END`,
where `extern-entry ::= extern-func | extern-type` and `extern-func ::= "fn" IDEN "(" extern-param-list [ "," "..." ]
")" [ extern-ret-type | "noreturn" ]`, is a top-level declaration (D1). An `extern-func` names a function defined
outside this compilation and resolved by the platform's linker at build time; an `extern-type` names a C type (X10).
An **extern block** declares several, one a line, and may name the library they are defined in (`extern link
"golib" { fn Add(a I64, b I64) I64  type Handle }`, X9); `extern fn ...` and `extern type ...` alone are the form for
one, and `extern { }` with no `link` declares what is linked anyway - the runtime's functions (X6), or a library another
declaration names. Unlike an ordinary `func-decl` (D7), an `extern-func` declares no `error-list` and has no `block`
body of any kind — the line ends the declaration directly where an ordinary function's body would otherwise begin. A
`...` after its parameters makes it **variadic**, taking C's variable arguments (X21). One written `noreturn` (`extern fn exit(status I32) noreturn`) is a
`noreturn` function (D8e), taken at its word as the rest of the prototype is (X1a): a foreign function that returns
after declaring `noreturn` is undefined behaviour.

**X1a (memory safety).** `extern fn` is, with an out-of-range array index (§5.5 E16e) and a data race
(§6.8 P8b), one of the places in the language where memory safety rests on something the compiler does not
check. A declaration states a prototype, and the compiler takes it at its
word: it verifies nothing about the function that actually links, its real signature, its calling
convention, or what it does with the pointer an array parameter marshals to (X3). A wrong prototype is
undefined behaviour, and a wrong *size* for a foreign type reached through a reserved array — a
`pthread_mutex_t` held as `Array<U8>(40)`, say — is silent memory corruption rather than a diagnosed error.

This is unavoidable rather than an omission: the foreign side is compiled by another toolchain and olang
has no view into it. Every other guarantee in this specification is stated as holding for programs that do
not declare an incorrect prototype. Keeping the vocabulary deliberately narrow (X2) reduces how much can
be got wrong, but does not close it. So is C writing through a pointer its prototype says is `const`, or handing one
back writable to an export fn that writes it (X22): the compiler trusts `const`, and breaking it is undefined behaviour
as a wrong prototype is.

**X2.** `extern-param-list ::= [ extern-param { "," extern-param } [ "," ] ]`, where `extern-param ::= IDEN
extern-type`, and `extern-ret-type ::= extern-value-type`. What crosses the C boundary (its **vocabulary**) is:

- an `extern-value-type`, as a parameter or the result: a numeric primitive type of the twelve C has types for - the
  floats and the integers of 8, 16, 32 and 64 bits, never another width (T4a) - or a type declared over one (T29, a
  `Char` among them), a `Bool`, a reference to an extern type (X10: `Db&`, `Db?&`), a C function pointer (X13a:
  `extern fn?&(x I32) I32`), or a plain-data struct held by value (X11);
- as a parameter only: a reference to a plain-data struct (`p Point&`, `p mut Point&`, `p Point?&`, X11), or an array
  (T7, held by value or by reference, of any length) whose element is an `extern-value-type`.

`extern-ret-type` is one `extern-value-type` - never an array (see X3 for why), several results (D8c) or nothing else.
No other type - a struct holding anything else, an enum type, an error type, a function type, an array of any other
element - is valid in an `extern-param` or `extern-ret-type` position, with one exception: a parameter of one of the
runtime's own functions (X6, a name beginning `__olang_`) may be the function type `fn&()` - no parameters, no result,
no errors - where that function's prototype in X6 has one. The runtime calls such a value only on a thread it made and
set up itself, and only before it returns; no C function is ever handed one.

Each crosses as the platform's C compiler passes the C type it corresponds to - the integer of its width (an integer
narrower than 32 bits extended as the platform's C convention asks), `_Bool`, `_Float16`, `__bf16`, `float`, `double`,
a pointer for a reference or an array (X3), and a plain-data struct by the platform's rules for a C struct of the same
fields in the same order (X11): the System V AMD64 psABI on x86-64 and AAPCS64 on AArch64, the two architectures B12
knows - in registers, on the stack or through a pointer to a copy, a result through a pointer the caller gives, as
those documents classify it. Every type of the vocabulary has a C counterpart on both, so none is refused for its
target.

**X3.** An array-typed `extern-param` (X2) is passed as a pointer to the array's own first element
only — never its length (a runtime-length array's own `{ len, ptr }` representation, T11, is reduced to
just the pointer half; fixed storage's own address, T7d, is used directly). This pointer is
never itself a nameable value or type anywhere in this language — it exists only at this one
marshalling boundary. If the external function also requires the array's length, the declaration
states it as a separate `extern-param` (X2) of an integer type, supplied explicitly by the caller
(`arr.Len()`, E23) — an `extern-param-list` never infers one parameter's value from another's. An
`extern-ret-type` can never be an array (X2) for exactly the reason this same marshalling can't run
in reverse: a raw pointer an external function returns carries no length anywhere alongside it, so
there is no sound way to reconstruct a real `{ len, ptr }` value from it — accepting one would mean
either fabricating a length (silently unsound) or inventing a real pointer-typed value somewhere in
the language (exactly what X3's own marshalling exists to avoid).

A `fn&()` parameter (X2) is passed as two pointers: the function value's code, then its environment - what a lambda
captured, or nothing for a named function - which the code takes as its one argument, as C's own callbacks take a
context pointer.

**X3a (foreign opaque storage).** Where a header declares the type, importing it (X17) gives it its exact size and
alignment (X18's opaque words, `pthread.pthread_mutex_t`), and nothing below is needed. A foreign type no header in
reach declares is held as an
array of `N` elements laid out in place - an inline field `lock := Array<I64>(MutexWords)` (C2e), or a local
`Array<I64>(N)`, fixed storage either way (T7d) - and handed over by X3's marshalling. Three things make that sound,
and only the first is about `N`:

- **`N` is an upper bound, never an exact size.** Nothing embeds the blob by value; the foreign side only
  ever receives a pointer to it, so reserving more than it uses is harmless and reserving less corrupts.
  A generous constant is therefore correct on every target at once, which matters because the true size is
  a property of the *architecture* rather than of C — one C library's own headers define three different
  sizes for `pthread_mutex_t` depending on the machine.
- **The element type supplies the alignment.** An array is aligned as its element type is, and an aggregate
  containing one is laid out by the same natural-alignment rule the platform's C compiler uses (§3.2) — so an
  `Array<I64>(8)` is 8-aligned wherever it sits, inline in a struct (T7d) or in the arena, while an `Array<U8>(64)`
  has alignment **1** and may land at any offset in its container. A foreign type holding a pointer, or performing
  an atomic operation on itself, cannot tolerate that. Choose the element type for the alignment the foreign type
  needs and divide the reservation by its size; `U8` is the wrong choice for almost every foreign type, and is right
  only for one that really is a byte buffer. The largest alignment this expresses is a primitive's largest,
  currently 8. A foreign type needing more (a long double, a vector type) has no sound spelling here.
- **It is private (M6a).** Its bytes belong to the foreign side, so no code outside the module declaring it
  should write them, and a lowercase field name is what keeps it there: no other module can name it. Inside its
  module it is written only by the foreign calls it is handed to. This does not restrict the foreign function at
  all: X2 gives an `extern-param` no mutability of its own, and X3 hands over a bare pointer, so the callee writes
  through it exactly as it must. Reading such a blob from olang stays legal and is merely meaningless.

**X3b (a foreign call is opaque).** A call to an external function may read and write any storage
reachable from the pointers X3 marshals for it, together with any storage an earlier call has made
reachable to foreign code. A value loaded before such a call is therefore not reusable after it, and a
store may not be deferred past it, unless the storage is provably unreachable from the call — a local
whose address never leaves this program may stay in a register across one.

This is what makes writes by the foreign side observable with nothing written at the declaration: a buffer
a foreign function fills, or the bytes of an X3a blob, are read back as written. **There is no `volatile`
qualifier in this language and none is needed** — the call is the barrier. It is also what §6.8 P8c's
ordering rests on, since a synchronisation primitive reached this way can only order anything if the
accesses around it stay on their own side of the call.

**X4.** An external function declares no errors and is never fallible (§7 R1): calling it always
produces its declared `extern-ret-type` directly, or nothing if none is declared — never the
`(code, payload)` pair a fallible ordinary function's own call produces (§7 R6). It is called exactly
like a non-fallible ordinary function (E13, E14); it can never be the operand of `try` (E24) or a
`try`-`catch` statement (§7.4 R10), the same restriction R8 already places on any non-fallible call.

**X5.** An external function's own declared name is subject to the same visibility rule as any other
module-level name (§4.3 M6): capitalized is exported, lowercase is private to its own declaring
module. The declared name is also the symbol the linker resolves against; this specification does
not define what happens when no such symbol exists at link time (implementation-defined).

**X6 (the runtime's functions).** The language's runtime support (B3c) provides functions a module calls through
an extern declaration naming no library (`extern { fn __olang_err() I32 }`, X1, X9) like any other external function, for what a program needs from its process that the C library would
only hand over as something X2 cannot receive — a pointer, a structure, or the thread's `errno`. Each is named with the
prefix `__olang_`, takes any text it is given NUL-terminated, and gives text back by copying it into an array its
caller supplies (X3) and returning a length, so that nothing crosses the boundary by address. A declaration of one
must state exactly the prototype below (X1a).

| Declaration | What it does |
|---|---|
| `__olang_arg_count() I64` | the number of entries in the command line (B4a), the program's own name included |
| `__olang_arg(i I64, buf Array<U8>, cap I64) I64` | copies up to `cap` bytes of entry `i` into `buf` and returns its whole length — `-1` when there is no entry `i` |
| `__olang_env(name Array<U8>, buf Array<U8>, cap I64) I64` | the same for the value of the environment variable `name` — `-1` when it is not set |
| `__olang_err() I32` | the class of the error the last failing call on this thread left in `errno`: `1` nothing is there, `2` something already is, `3` permission denied, `4` not a directory, `5` a directory, `6` a directory not empty, `7` connection refused, `8` address in use, `9` timed out (a socket's timeout, `EAGAIN`, included), `10` connection reset or broken (`ECONNRESET`, `ECONNABORTED`, `EPIPE`, `ENOTCONN`), `11` network or host unreachable, `12` address not available or its family not supported, `13` interrupted by a signal, `0` any other. Meaningful only immediately after a call that reported failure, before anything else that may set `errno` |
| `__olang_stat(path Array<U8>, out Array<I64>) I32` | what is at `path`, a symbolic link followed: `out[0]` its kind (`1` a regular file, `2` a directory, `0` anything else), `out[1]` its size in bytes, `out[2]` its modification time in nanoseconds since the Unix epoch, to the resolution the file system keeps; returns `0`, or `-1` when it fails (`__olang_err` says why) |
| `__olang_dir(path Array<U8>, buf Array<U8>, cap I64) I64` | the names of the entries of the directory `path`, `.` and `..` left out, each followed by a zero byte, in the order the directory gives them: copies as many whole names as fit in `cap` bytes into `buf` and returns the bytes all of them take — `-1` when the directory cannot be read |
| `__olang_realpath(path Array<U8>, buf Array<U8>, cap I64) I64` | `path` made absolute with every symbolic link, `.` and `..` resolved, as `__olang_arg` gives an entry — `-1` when that fails |
| `__olang_spawn(args Array<U8>, count I64, stdin I32, stdout I32, stderr I32, dir Array<U8>) I32` | starts the program the first of the `count` zero-terminated entries of `args` names - looked up through `PATH` unless it holds a `/` - with all of them as its command line and no shell between, and the descriptors `stdin`, `stdout` and `stderr` (each `-1` for this process's own) as its standard input, output and error, in the zero-terminated directory `dir` (empty: this process's own; a relative program path is found from it); returns its process id, or `-1` when it cannot be started (`__olang_err` says why). The caller waits for it (`waitpid`, an ordinary C function). Where the C library cannot change a spawned program's directory itself, the program is run through `/bin/sh` with the directory and the arguments as the shell's arguments, never its script |
| `__olang_mkdtemp(template Array<U8>) I32` | makes a new directory, readable, writable and enterable by this user alone, named by the zero-terminated `template` with its last six characters - six `X`s - replaced by ones that make the name unused, written over the template's; returns `0`, or `-1` when it fails (`__olang_err` says why) |
| `__olang_tile_bf16(c Array<F32>, cld I64, rows I64, cols I64, a Array<BF16>, ald I64, depth I64, b Array<BF16>) I32` | E39a's tile product, `std/tile`'s `AddDot`, on a shape its caller has checked: computed with tdpbf16ps, returning `0`, where the target has amx-bf16 and the system lets this process use the tile registers (asked once a process; the tile configuration loaded for the call and released after it, so no thread keeps tile state); otherwise nothing is computed and `1` returned, and the caller computes it. Evaluated while compiling (K1) and under the evaluator (B3e) as returning `1` |
| `__olang_run_on_stack(bytes I64, f fn&())` | calls `f` on a thread of its own with a stack of `bytes` bytes - raised to the least the system allows a thread, and stopping the program as a failed check does when the system will not make it - and returns once `f` has, nothing running beside it. While a test is running, a check failing, `unreachable` or a failing `!` inside `f` ends the test as it would have had `f` been called directly (S16, S18), the scopes open on both threads unwound first (P1d). Evaluated while compiling (K1) and under the evaluator (B3e) as the call `f()`, the evaluator's own limits on depth standing for the stack |
| `__olang_on_crash(message Array<U8>, len I64)` | keeps a copy of `len` bytes of `message` and makes it what the program writes to its standard error, with nothing added, when it receives a fatal signal - a segmentation fault, a bus error, an arithmetic or illegal-instruction fault, an abort - before it ends as that signal ends it, and when a failed check or a `!` ends the program (S18, E35). The writing runs on a stack of its own, on the thread calling this and on every thread the runtime starts after it, so a stack overflow is reported too. Called again, the newer message replaces it. Under the evaluator (B3e) the message is written first when the interpreter's process crashes |
| `__olang_dyncall_check(name Array<U8>, kinds Array<U8>, ret U8) I32` | whether the function the zero-terminated `name` names - in what the process has loaded, or in the C math library - can be called as `kinds` and `ret` describe: `0` it can, `1` there is no such function, `2` a kind is one that cannot be passed. `kinds` holds a byte per argument and a `0` after the last: a number type's code - `I8` 1, `I16` 2, `I32` 3, `I64` 4, `U8` 5, `U16` 6, `U32` 7, `U64` 8, `F16` 9, `BF16` 10, `F32` 11, `F64` 12 - with `0x80` added for an array of that type; `ret` is the result's code, `0` for none. A 16-bit float is passed only in an array, and an array is never a result |
| `__olang_dyncall(name Array<U8>, kinds Array<U8>, words Array<U64>, ret U8) U64` | calls that function with the arguments `words` holds, in order: a number is one word, its bits from the lowest; an array is one word holding its length, then its elements' bytes packed into as many words as they fill, the function handed a pointer to those bytes, so what it writes there is in `words` after the call. Returns the result's bits, an integer extended to 64 bits as its type extends. A call `__olang_dyncall_check` would refuse stops the program as a failed check does. The runtime's part over the C library's `dlsym` and `libffi` that these two are is in a program, and linked, only when a module of it declares one of them |

A length a function returns may exceed `cap`, and then only part was copied: a caller allocates the length returned and
calls again.

**X7.** An `extern fn` naming a function the runtime itself provides or calls (X6, or a C library function the runtime
uses, such as `exit` or `strlen`) refers to that very function: it is not a second definition, and declaring it is not
an error.

**X8 (the C math library).** An `extern fn` declaring one of the C math library's functions below, under its C name
and with its prototype - every parameter and the result `F64`, or every one `F32` for the name with `f` after it
(`sqrtf`) - is that function, and the language knows what it does:

| | Functions (parameters) |
|---|---|
| exact | `sqrt`, `floor`, `ceil`, `trunc`, `round`, `roundeven`, `fabs` (one); `copysign` (two); `fma` (three) |
| other | `cbrt`, `exp`, `exp2`, `expm1`, `log`, `log2`, `log10`, `log1p`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sinh`, `cosh`, `tanh`, `erf`, `erfc` (one); `pow`, `atan2`, `hypot` (two) |

- A call of one has **no effect a program can observe**: it reads and writes no storage of the program's (the C library
  may set `errno`, which `__olang_err` reports only after a call that reported failure, X6, and these report none). So
  it is not opaque in X3b's sense, and it can be evaluated at compile time (K1) - by calling that function of the
  platform's C math library, the one the program calls, so a value computed while compiling is the value the program
  computes.
- An **exact** one's result is the correctly rounded value IEEE 754 requires of it, so every implementation agrees -
  where the target has an instruction for it, the call is that instruction (`fma` is one where it has fused
  multiply-add, B12c), and otherwise the library's function.
- **Any other** is always a call of the library's function, never replaced by another function or by an expression
  that may round differently (`pow(x, 2.0)` by `x * x`), so its result is the library's wherever it is computed: while
  compiling, by the built program, or under the evaluator. Which value that is, beyond what IEEE 754 requires, is the library's
  (implementation-defined).

A declaration naming one of these with any other prototype is an ordinary external function.

**X9 (linking a library).** `link STR_LIT` names what the program's link reads besides its objects - the library or
object file defining what a set of C declarations names. It is written in exactly two places: on an extern block
(X1, `extern link "z" { ... }`), for the functions and types the block declares, and on the import of a C header
(X17, `import z "zlib.h" link "z"`), for the header's. `link` is a word only there; anywhere else it is an ordinary
name. No library is named for the C library itself (the runtime links it into every program), so `import c
"unistd.h"` names none. The text is one of:

- a **library's name** - letters, digits, `_`, `-`, `+` and `.`, the first a letter or a digit - linked as the C
  compiler's `-lNAME` links it (`link "sqlite3"` reads `libsqlite3.so`, or `libsqlite3.a`, from the platform's library
  path);
- a **file's path** - text holding a `/`, or ending in `.a`, `.o` or `.so` (or `.so.` and a version) - resolved, when
  it is relative, from the directory of the module declaring it (`link "vendor/libz.a"`).

Anything else is a compile-time error. A module's `link`s count when it is part of a build (`build`, `test`, running a
file, `-library`), in a chosen branch of a top-level `if` (B9) like any declaration, each once whatever number of
modules name it, in the order the program's modules are loaded and after every object, so a static library finds the
objects calling it. `compile` (B2), which links nothing, reads none. Changing one changes the link and so relinks the
program (B3).

**X10 (extern types).** An `extern-type` (`"type" IDEN`, X1) declares a type defined in C whose
contents olang never sees - a `sqlite3`, a `FILE`, a `z_stream` held through the pointer the C library gives. Such a
type is held **only by reference**: `Db&`, or `Db?&` where it may be null (T2c), in any position a reference may stand
- a local, a parameter, a result, a field, an array's element, a type argument - and also crossing the C boundary
(X2): passed back to C, returned by C (`extern fn sqlite3_open(...) Db?&`), and written by C into an array of one
element given as an out-parameter (`out Array<Db?&>&`, read back as `out[0]`). Written as a value anywhere (`d Db`,
`List<Db>`) it is a compile-time error naming `Db&`, and so is constructing one (`Db()`): only C makes one. Such a
reference is never read through and nothing is written through it: it has no fields, no methods unless the program
declares them (M19), and its permission says nothing - `Db&` and `mut Db&` fit each other. `==` and `!=` compare two
by identity (E10), and `is null`/`is not null` test one for null; `$` renders one as its type's name, or `null`.
What it points to belongs to C, never to a scope of the program: such a reference lives in no scope of olang's
(section 8 takes it, and a value holding only such references, for a value holding none), so it may be stored
anywhere and outlives everything as far as the scope check is concerned. Whether C has freed what it names - after a
`sqlite3_close`, say - is C's to say and the compiler's to take on trust, like every other fact about a foreign
function (X1a).

**X11 (plain-data structs).** A **plain-data struct** is a struct type (T13) declaring no destructor (C7) whose every
field is a numeric primitive or a type declared over one, a `Bool`, a reference to an extern type (X10), a C function
pointer (X13a, one word: a callbacks table is such a struct), an array laid out in place with a length known while compiling (T7c, T7d: `c := Array<U8>(16)` as a field) of these, or a
plain-data struct held by value. Its layout is C's for a struct of the same fields in the same order (§3.2: each field
at its natural alignment, the whole rounded to its largest), so a C declaration of those fields describes it exactly,
and the program's declaration is taken at its word as any prototype is (X1a). It crosses the C boundary (X2) by value
- as a C function taking or returning `struct S` by value takes it (X2's platform rules) - and by reference, a
`Point&` crossing as a `struct Point *` naming the program's own instance, which the foreign function may write; an
array of them crosses as a pointer to the first (X3).

**X11a (packed structs and C).** A packed struct (T13c) is laid out as GCC and clang on little-endian x86-64 and
AArch64 lay out a `__attribute__((packed))` struct whose members are all bitfields, one per field in the same order and
of the same width: bitfields of a packed struct follow one another bit by bit from bit 0, whatever their declared types,
and the size is rounded up to bytes with alignment 1. (A member that is no bitfield - `uint16_t len;` - starts at the
next byte, so it agrees exactly where the bits before it are a whole number of bytes, as `uint16_t len : 16` always
does.) It crosses the C boundary by reference (`struct H *`) always, the foreign function reading and writing the
program's own bits; by value only where every field is an integer, `Bool`, `Char` or payload-free enum, or a packed
struct or array of these, deep - passed as C passes a struct of its size in bytes (on x86-64 one or two integer
registers up to 16 bytes, memory beyond; on AArch64 the same up to 16 bytes, a reference to a copy beyond) - and a float
in one held by value at the boundary is a compile-time error naming the reference form. A library's header (X14) writes
it as `struct __attribute__((packed)) NAME { ... }` of one bitfield per field - an unsigned (signed for a signed
integer) `<stdint.h>` type of at least its width (`unsigned __int128` past 64 bits), `bool` for a `Bool`; a float a
bitfield of its bits' unsigned type, an array one bitfield per element (`lanes_0`, `lanes_1` ...) - so its layout is
exact in C whatever the field.

**X12 (export fns).** `export-func-decl ::= "export" func-decl`, `export` a word only there (followed by `fn`, at a
module's top level), declares an ordinary function (D7) that C may call too: besides being called from olang as any
function is, it has a **C entry**, a symbol of exactly its name following the platform's C convention (X2). Such a
function has no receiver (a method has no C name), is not generic, and is not named `main` or with the runtime's
prefix `__olang_` - each a compile-time error. Its parameters are of the extern vocabulary (X2) - but an array, which
crosses as C's pointer to its first element and an `int64_t` count of its elements, two C parameters, only by
reference (`a Array<I32>&`, `t String&`) - and its result is an `extern-value-type`, nothing, or an array value
(`Array<T>` or `String` by value, its element of the vocabulary), which C receives through a buffer it gives: two
more C parameters after the rest, a pointer to `cap` elements and `cap`, into which the entry copies as many of the
result's elements as fit, returning the result's whole length (`int64_t`) - so a caller learns how large a buffer to
give again. A function declaring errors (R1) has an entry returning an `int32_t`: 0 when it returns, else the code of
the error it fails with (X14 numbers them) - the payload a word carries (T19b) is not passed to C, the entry dropping it
before it returns; its result, where it has one, is then written through a pointer C gives
as a last parameter (`T *`), or for an array result its length through a pointer after the buffer's two. A failure of
any other kind - a failed check, `fail`, `unreachable` - ends the process as it does anywhere.

The entry runs the function in a scope opened for the call and closed as it returns (§8), the result copied out of it
first: nothing an entry is given outlives the call as far as olang is concerned, and a body requiring anything of its
parameters' scopes - an obligation (O10b), which no C caller can be held to - is a compile-time error. On a thread
olang did not start (one C made), the entry first sets up what olang keeps for a thread - its number, its own part of
the program's scope (P2) - which it asks for with one load and a compare on every entry. That part, and the chunks
the thread's allocations took, stay with the process after such a thread ends.

**X13 (callbacks).** An extern's parameter may be of a function type (T21) whose parameters are of an export fn's
vocabulary but arrays (X12), whose result is an `extern-value-type` or nothing, and which declares no errors: a C
function pointer. What a call passes for it is an export fn, named (`qsort(xs, n, 4, byValue)`), and nothing else -
not a lambda, not a function held in a variable, not an ordinary function - since C calls its C entry (X12), which
holds nothing a closure would need. C may call it from any thread, before or after the call returns. What the
callback works on reaches it through C's usual context argument, passed beside it as a reference to a plain-data
struct (X11) - `each(n, add, ctx)` with `ctx mut Ctx&` - which lives, as every argument does, for the call's
duration. A C function keeping the callback, or the context, beyond that call and calling it later is relying on the
context still being there: a context in the program's scope (a global's, or one built there) is, and anything else is
the program's word, unchecked, as an extern's prototype is (X1a).

**X13a (C function pointers).** `c-func-type ::= "extern" "fn" reference-marker func-sig` (T2) - `extern fn&(x I32)
I32`, or `extern fn?&(x I32) I32` where it may be null - is a **C function pointer**: one word, C's pointer to a function
of that prototype, called by the platform's C convention (X2). It is no olang function value (T21's pair of code and
environment): neither is ever the other, by any conversion. Its signature is a callback's (X13) - its parameters of an
export fn's vocabulary but arrays, its result an `extern-value-type` or nothing - with no errors, promises, defaults or
`...`; any other is a compile-time error at the type. It is always written with its marker, never bare, and is never a
type declaration's base (T21b).

A value of one is made only of an **export fn, named**, where the type is wanted - `ops.twice = doubled` - its C entry
(X12), whose type the export fn's must be (T22); a lambda, a function held in a variable or an ordinary function is a
compile-time error, as for X13's callbacks. `null` is an `extern fn?&`'s zero value (D13), so a struct's field of one
starts null where nothing else is written; an `extern fn&` has none, and is given a value as a `fn&` is. Every other
value of one comes from C: an extern's result, a field of a struct C filled, an export fn's parameter.

It is plain data that lives in no scope of olang's, as an extern type's reference does (X10): it may stand wherever a
value may - a local, a global, a field, an element, a parameter, a result, a type argument - and §8 takes it for a value
holding no reference. It is part of the vocabulary (X2): an `extern-value-type`, so an extern's parameter or result and an
export fn's, and a field of a plain-data struct (X11), so a struct of function pointers - a callbacks table - crosses
to C and back with each of them in place. `==` and `!=` compare two by the function they point to, `is null` tests one;
`$` renders one as its type, or `null`.

It is **called** as a function value is (E13b): `p(x)` through an `extern fn&`, and through an `extern fn?&` once a test
says it is not null (S8e) or as `p!(x)` (E35), which ends the program on a null before anything is called. The call is a
call of C, as an extern's is (X1-X4): its arguments and result cross as X2 says, it is never fallible, it is opaque
(X3b), and C may call any export fn back before it returns. That the pointer names a function of exactly its prototype
is the program's word, unchecked, as an extern's prototype is (X1a): a wrong prototype, a pointer to no function, or a
null held in an `extern fn&` (a C result declared never null) is undefined behaviour. A task is never a call through
one (P1) - a compile-time error naming a function the task calls instead.

A table C hands over behind a pointer - JNI's `JNIEnv *`, a pointer to a pointer to a struct of functions each taking
that pointer back - is read as any struct C laid out is, by copying it into a plain-data struct of the program's with
`memcpy` (X22), its pointer fields `CVoid?&` and its functions `extern fn?&`, then called through: `t.scaled!(env, 4,
2)`. A function taking variable arguments has no such form; its field is C's pointer of no type (`CVoid?&`, X18), and
JNI's `A` forms, taking their arguments in an array, are the ones to call. The compile-time evaluator calls no C (K1),
and the interpreter (B3e) neither makes nor calls through one: each stops there, saying so.

**X14 (libraries).** `olang build -library FILE` builds the program FILE is the root of as a **shared library** for C
(and anything calling C: Python's `ctypes`, say) rather than an executable: `libNAME.so`, `NAME` the file's base name
(each character that is no letter, digit or `_` made `_`), in the build directory - or at `-output`'s path - with its C
header `NAME.h` beside it. FILE needs no `main` (one it has is an ordinary function). The library shows the C entries
of the program's export fns (X12) and no other symbol, and its globals are initialized as it is loaded - in the order
B5a gives, on the thread loading it - before any entry can be called. Its code is position-independent and reaches its
thread-local storage as a library does, so it loads wherever it is put, by the program's link or by `dlopen`.

The header declares, for C: the extern types (X10) the entries name, as opaque structs (`typedef struct Db Db;`);
the plain-data structs (X11) they name, defined with the same fields in the same order (an inline array as `T name[N]`);
the error codes the entries return (X12) as constants, `NAME_TYPE_WORD` for each word of each error type their error
lists name and `NAME_ERROR` for the default error (R1a), all in capitals - an error type's code is its position from 1
among the error types the library's entries name, in the order their declarations first name them, shifted left 16,
with the word's position from 0 in its declaration added, so a library gives one code for an error whichever entry
returns it; and each entry, with the olang signature it is in a comment above it. Each type crosses as X2 says: a
number as its `<stdint.h>` type (`int8_t` ... `uint64_t`), `float`, `double`, `_Float16`, `__bf16`, a `Bool` as `bool`,
a `Char` as `char`, an extern type's reference and a plain struct's as pointers (`const` where olang's is read-only), an
array as a pointer and its `int64_t` length (`const char *t, int64_t t_len` for a `String&`), a C function pointer (X13a)
as a typedef of its own declared before its first use (`typedef int32_t (*olang_fn_1)(int32_t);`).

**X15 (text and C).** C's string - a `char *` naming bytes ended by a NUL - has two forms here. Text goes to C as
`t.ToC()`, a method every `String` has (§4 M19d, the prelude): a new `Array<U8>` holding the text's bytes and a NUL
after them, which an extern's `Array<U8>` parameter hands over as the `char *` (X3); a NUL inside the text ends the
string C sees there. C's string comes back as a reference to the prelude's extern type `CStr` (X10) - a function
declared `extern fn getenv(name Array<U8>) CStr?&` - and is read as text with the prelude's builder
`String.FromC(p, max)` (D19): a new `String`
holding its bytes up to the first NUL, or its first `max` where there is none sooner (none for a `max` of 0 or less).
That `p` names a C string at all, and that what it names is still there, is the foreign function's word, taken as
its prototype is (X1a). Nothing else reads what a `CStr&` names.

**X16 (bindgen).** `olang bindgen HEADER.h` writes a C header's declarations as this section declares them, on the
standard output or into the file `-output` names (B1): the translation X18 makes of the header for an import, but of
the declarations the header itself makes alone, and for a module to hold and write its own functions over - so its
functions and types are one extern block, `extern {` naming no library (X1), for the module to write the library
after `extern` (`extern link "z" {`, X9). Clang reads the header, as a C compiler of the target would, and nothing of
olang's is built. A function static or inline in the header has no symbol to link outside C and is listed, not
declared (an import reaches one, X20). Importing the header (X17) is the alternative to writing its declarations down.

**X17 (C imports).** An import whose path ends in `.h` (a header) or `.c` (a source file) imports a **C module**: the
declarations clang reads in that file, translated while compiling (X18), as an olang module reached through its alias
like any other (`import z "zlib.h" link "z"`, then `z.compress(...)`, `z.Z_OK`). The path is a file beside the
importing module - relative to its directory as M23's relative paths are, or absolute - when there is one; a header
path naming none is a header of the system's, found where the C compiler looks (`import c "unistd.h"`, `import st
"sys/stat.h"`); a source file must be beside the importer. A path naming no such file is a compile-time error. Every
name a C module declares is visible to its importers, whatever its first letter (M6 does not apply: the names are C's).
The library a header's code is in is named after it (X9), and none is for the C library. A C module's identity (M22a)
is its path for a file beside the importer and `<PATH>` for a system header; a C module imports nothing.

A header's module holds everything its translation unit declares - the header and every header it includes - since C
has one namespace and its headers declare one another's types. As C names one type by a tag in a whole program, a
type two C modules translate alike - the same name and the same declaration (X18), as two imports including one
header give it - is **one type**, the first such module's (in the order the imports are loaded), reached through
either alias (`ssl.X509` and `x509.X509` are one type, and a function of either module takes it); the later module's
translation leaves it out. A tag two C modules translate differently - two definitions, or one opaque and one
complete - is two distinct types of one name (T16), and a value of one is not a value of the other. A source file's module holds
what its code declares and every header it includes, and the file's own functions are compiled into the program
(X20). The translation of a file is the same in every module importing it and is made once per compilation; an
implementation keeps it between compilations (this one under `OLANG_CACHE/cimport`, keyed by the file, clang, the
compiler and the flags; within 256 MiB, the one used longest ago going first, B3i's caps) and makes it again when a
file it read has changed. Translating a C module needs clang.

**X18 (the translation).** A C module translates the declarations of its translation unit, compiled as the target's
C compiler compiles them, with `_GNU_SOURCE` defined (glibc's whole interface, as most Linux C programs declare it),
into these:
- each function, as an extern function (X1) of the C name, linked by that name or, where the C library gives it
  another (an assembler label), by that; one taking variable arguments is variadic (X21); one declared
  `__attribute__((noreturn))` is `noreturn`; one static or inline in a header is reached through a function the
  build compiles from the header (X20);
- each struct and union a declaration reaches, or the file defines, as a plain-data struct (X11) of its fields where it
  is one; else, where it is complete and no function gives it back by pointer - a union, bitfields, a field of no form,
  an unnamed member - as a packed struct (T13c) where the record is `__attribute__((packed))`, every member is a bitfield
of an integer or `_Bool` type (none of width 0), an integer, `_Bool` or floating member, or an array of integers, and
each member that is no bitfield starts at a whole byte of the running bits (so X11a's layout and C's agree), bitfields
as integers of their width (signed where their type is signed: `int x : 3` an `I3`), `_Bool x : 1` a `Bool`; a struct
with **anonymous members** (C11's struct or union of no name, `union { __u64 flags; __u32 debounce; };`) as a plain
struct of the members C reaches in it by name - an anonymous struct's own members in its place, nested to any depth -
each at the offset clang gives it, the bytes between them and at the end (an anonymous union's, padding) opaque words
named `c_gapOFFSET` (T36: a union's members overlap, so none of them is a field; they are C's to read and write), where
each member has a field's form and the struct comes out of C's size and alignment; else as a
struct of **opaque words** of its size and alignment (`bytes := Array<I64>(5)`, never read,
  C's to read and write - but for X18a's accessors), which may be held in place and passed by reference but crosses by value nowhere; else as an
  extern type (X10);
- each enumerator, and each macro defined as an object whose value clang computes as an integer constant, as an
  immutable global of that value (`I32` where it fits, else `I64`); a macro whose value is a floating-point literal
  expression as an `F64` (an `F32` for one `f`-suffixed literal), and one whose value is a text literal as a `String`;
- each macro taking arguments whose body is an expression, as a function (X19).

**X18a (a union's members).** A member of a C union a translation holds in place - a union's own member, held as
opaque words, or a named member of a struct's anonymous union, reached through anonymous structs to any depth, the
struct held flat or as opaque words - whose type is a number or `_Bool` is reached through two methods the translation
declares on the record: `m()`, giving a copy of the member's bytes as its type, and `set_m(v)` (`mut`), writing `v`'s
bytes over them and leaving the record's other bytes as they were - `at.set_debounce_period_us(5000)`,
`at.debounce_period_us()` on linux/gpio.h's `gpio_v2_line_attribute`. Copy semantics only (T36): a member is no field
and no place, so no reference to it is taken, and `at.flags` is a compile-time error naming the accessors. The names are
C's, `m` the member's and `set_` before it (C names are not M6's); the accessors are declared only where the name is
usable (X18), and `set_m` only where it names no other member. A member that is a pointer, a record or an array has none:
its bytes stay C's. The bytes are read and written as the target lays them out (little-endian on every target this
implementation has), so a member of a union C wrote is the value C wrote, and the compile-time evaluator reads and
writes them as the run time does.

A typedef of a number is that number (olang declares no aliases); a typedef naming a struct names it; a parameter of a
GNU C transparent union (glibc's `struct sockaddr *` arguments) is its first member's type. A name olang cannot declare -
a keyword (L9), one C reserves for itself (beginning `__`, or `_` and a capital) - and a declaration of no form above
(an extern variable, a macro of no value, a function whose types have none) are left out, and using one through the
alias is a compile-time error saying why (`the C import has no olang form of 'stdin': a variable`). A parameter keeps
the header's name, its leading `_`s dropped (`__format` is `format`), else `a0`, `a1`...

The types are those of C on the target (on x86-64 and AArch64 Linux, `long` is 64 bits): `char` an `I8` held, a `U8`
pointed to; `_Bool` a `Bool`; an enum an `I32`. A pointer parameter to numbers is an array of them (`const T *` an
`Array<T>`, `T *` a `mut Array<T>&`, so `const char *` takes `t.ToC()`, X15); to a struct, its reference (`S?&`, a
plain struct's `mut S?&` where it is not `const`); to a pointer to a struct, to `char` or to `void`, an array of the
references (`mut Array<S?&>&`, C's out parameter); a function pointer, a function type (X13). A function pointer given
back, or held in a field, is a C function pointer (`extern fn?&(a0 I32) I32`, X13a, its parameters named by position)
where its prototype has that form, else - one taking variable arguments, say - a `CVoid?&`. A pointer to `char`,
`signed char` or `unsigned char` given back, or held in a field, is a `CStr?&`; a pointer to anything else not
already named - `void *` above all - is a `CVoid?&` (`mut CVoid?&` where it is not `const`, X22).

**X19 (macros taking arguments).** A macro taking arguments whose body, expanded as the preprocessor would (other
macros, the arguments put in), is an expression of numbers - literals, the arguments, enumerators, casts to number
types, the arithmetic, bitwise, comparison, logical and conditional operators, calls of the module's functions of
numbers - is a generic function of one type variable per argument, its result the type of the expression's leading
operand (an argument's type, a cast's, `Bool` for a comparison, `I64` or `F64` for a literal): `#define SQ(x) ((x) *
(x))` is `fn SQ<T0>(a0 T0) T0`. Its operators are olang's, so each use is checked for the types it is given, and a use
of no meaning (`SQ("a")`) is a compile-time error at it. `&&`, `||` and `!` read their operands as C does, a number
as true where it is not 0, and a comparison or a logical operator gives `1` or `0` where a number is wanted. A macro
whose body is no such expression - one using `#` or `##`, taking variable arguments, naming what has no value - is
left out, with why (X18).

**X20 (C source).** A C module's own C - a source file's functions, and for a header, one function for each function
static or inline in it, calling it - is compiled by the build beside the program's modules, by the same clang, to the
same form, under the same optimizer: so a C function and an olang one may each be inlined into the other where the
optimizer judges it worth doing. Its functions are given the target attributes the program's own carry (B12), whatever
the C compiler would have chosen. A source file's static functions are its own (C's file scope) and are not
declared. the evaluator (B3e) compiles that C into a shared library and loads it as it loads a library a link names;
`compile` (B2) writes the module's own object only.

**X21 (variadic calls).** A variadic extern function (X1) takes, after the arguments for its parameters, any number of
**variable arguments**, each passed as C's default argument promotions pass it: an integer literal as an `I32` where
it fits one (an `I64`, else a `U64`), a floating-point literal as an `F64`; a value of an integer type narrower than
32 bits as an `I32` (`U5`, `I12` among them, T4a: its value, sign- or zero-extended), of one between 32 and 64 bits as
an `I64` or, unsigned, a `U64` (`U33`), of a float type narrower than 64 as an `F64`, of a declared number type (T29)
as its base; any other number as itself, but an integer wider than 64 bits, which no C type of olang's holds (X2) - a
compile-time error naming a conversion; a reference or an array as a pointer, as X3 passes one. A `Bool` (write `I32(b)`), a struct by
value (pass a reference), a function and anything else are compile-time errors. Nothing checks what the arguments are
against what the function reads - a format string's directives, a count - and a mismatch is undefined behaviour, as a
wrong prototype is (X1a). An olang function is never variadic.

**X22 (pointer arguments).** A parameter of an extern function that C takes as a pointer takes, besides its own type:
- for `CVoid?&` (C's `void *`, the prelude's extern type standing for any pointer of no type of olang's): an array of
  any elements, or a reference to one - its storage; a plain-data struct (X11) held in a place, or a reference to one;
  an extern type's reference; or `null`. `mut CVoid?&` (C's `void *` not `const`) takes only what may be written
  (T25b), a place lent writably as for a `mut &` parameter (E12c);
- for an array of `U8` or `I8` (C's `char *`): a `CStr&` (X15), the C string as it is;
- for a plain-data struct's reference (`S?&`), or an extern type's (X10): a `CVoid?&` - a pointer C gave, which C
  takes back as it gave it (a linked list C built, walked by copying each node out with `memcpy`, then freed);
- for a plain-data struct's reference (`S?&`): an array of `S` - C's pointer to its first element - or an array of
  numbers, C's cast of a buffer to the struct (a socket address of any family given as a `struct sockaddr *`, a
  `struct timespec *` given as two `I64`s); that the buffer holds what C reads there is the program's word (X1a).

What C does with the pointer is X3's: it is the storage's own address, for the call.

## 12. Generics

A function, a struct type or an enum type may be **generic**: parameterized over one or more types, with a separate copy compiled
for each distinct set of arguments it is used with. A type's parameters are types only: a length, a flag or any other
value a declaration is compiled for is never written as a parameter - a function taking an array by value is compiled
per length instead (§12.7), and a value known while compiling decides what it can there (T7c, K1). An error type can
never be generic - it references no other type (T19), so there is nothing to parameterize - and neither can a declared
number or array type (T29); a type-parameter list on any of them is a compile-time error at its declaration. An enum
may be (G6b), and so may a trait (T35a).

### 12.1 Type variables

**G1.** A **type variable** is a type not known at the declaration, supplied per instantiation. It is introduced by a
type parameter list - a struct type's or a trait's `type-params` (G6), a function's `fn-type-params` (G3), a
constructor's (G10d) - or by a method's receiver (G3b), and written as its bare `IDEN`, a `type-ref` (T24), everywhere in
its declaration (G8b):

```
fn-type-params ::= "<" ( list(type-param) [ errset-param ] | errset-param ) ">"
type-param     ::= IDEN [ type-expr ] [ "=" type-expr ]
errset-param   ::= "?" IDEN
```

An `IDEN` alone, or followed by a trait, introduces a type variable (the trait its constraint, G19); followed by any
other type it is a compile-time error saying a type parameter's constraint is a trait - there are no constant
parameters (a length is the one thing a function is compiled for besides its types, and it comes from an array taken
by value, §12.7). The names of one list are distinct. `IDEN` must not
name a type the referencing module can name - one it declares or imports by bare name (D2), a prelude type, `Array` or
a primitive; listing such a name (or declaring it as a generic type's parameter) is a compile-time error, reported once
where it is written, since `<Point>` would otherwise read as parameterizing over something already concrete.

**G1a (error-set parameters).** A type parameter list - a struct type's, a trait's or a function's or method's, not a
constructor's - may end in one **error-set parameter**, `? E` after the last type parameter, or alone: `type Iterator<T
? E> trait`, `fn apply<T, U ? E>(x T, f fn&(x T) U ? E) U ? E`, `fn (a Array<T>&) Some<? E>(keep fn&(x T) Bool ? E) Bool ?
E`. A method's receiver introduces one written as its type's error-set argument (G8), as it introduces a type variable
(G3b): `fn (t mut TakeIter<I, T ? E>&) Next() T ? E, Exhausted`. `E` stands for a set of errors, bound per instantiation,
and is written only where an error set is - an item of a signature's, a function type's or a trait method's `? ...`
(R1, R1b), beside other items (`? E, Exhausted`); a type's error-set argument (G8); a catch clause's item (R11), which
takes every error the set holds; and a constraint's (`<I Iterator<T ? E>, T ? E>`). Written as a type, or a type
variable written where an error set is, it is a compile-time error. Where it is written, `E` holds what it is bound to,
the other items beside it: with `E` bound to `io.Error`, `? E, Exhausted` is `? io.Error, Exhausted`, and with `E` the
empty set, `? Exhausted`; a set every item of which is `E` bound to the empty set is no set at all, so the function
cannot fail (R7) and is called with no `try` (R8). An error-set parameter is no stored error: no value holds an error
(T20), and an instance at one set is compiled as if its sets were written out (G16).

A call binds `E` (G9) to the **union** of what every function value and iterator matched against it fails with -
beyond the other items of the set it stands in, so `fn&(x T) U ? E` matched with a function failing with `ParseError`
binds `ParseError`, and `Next() T ? E, Exhausted` matched with one failing with `io.Error, Exhausted` binds `io.Error`.
Two arguments never conflict over it: each adds what it fails with. A lambda given for a parameter whose function type
names `E` infers its set from its body (D16b) and then fails, as a value, with the set the parameter is given. An `E`
nothing fallible binds is the **empty set**. A type's error-set argument left out is the empty set too:
`Iterator<I64>` is `Iterator<I64 ? >`, an iterator that fails with nothing but `Exhausted`.

**G2.** A type variable may carry a reference marker exactly as any type does (T24), and is written as an array's
element as any type is — `T&`, `Array<T>&`, `Array<T&>&` — and the marker rules of §2.9 apply to it unchanged once the
variable is bound to a concrete type by instantiation.

### 12.2 Generic functions

**G3.** A function is generic exactly when it introduces a variable: by its `fn-type-params` after its name (D7), or by
its receiver (G3b). Its variables are in scope, written bare, in its whole signature - receiver, parameters, results,
error set, in any order - and in its body, and every `T` there is one and the same type. Type arguments are never written at a call (G9).

```
fn max<T>(a T, b T) T { ... }
fn pairUp<A, B>(a A, b B) A { ... }
```

**G3b (a method's receiver).** A method whose receiver's type is an application of a generic type introduces, bare,
every name written as one of that type's arguments, at any depth, that names no type and that its own list does not
introduce - as Go's methods do: `fn (l List<T>&) Push(x T)`, `fn (m Map<K, V>&) Len() I64`. Such a method is a method of every application of the
type (G8a). Its own list introduces only what the receiver does not - a variable of its own (`fn (l List<T>&) Map<U>(f
fn&(x T) U) List<U>&`), or a receiver variable's constraint (`fn (c Cell<T>&) Show<T Shape>()`). A receiver that is a
type variable itself - a trait's default (M19e) - is introduced by the method's list, with its constraint and the
constraint's own variables: `fn (it mut I&) Count<I Iterator<T>, T>(keep fn&(x T) Bool) I64`.

**G3a.** G3 applies to a function **declaration** only. A function **type** (T2's `func-type`, written as a
parameter's or variable's type) is never generic in its own right: a variable written in one is the *enclosing*
declaration's, and the function type has an empty type-parameter list. There is no higher-rank polymorphism — a
parameter cannot demand "any generic function", only a function at the enclosing declaration's own (possibly generic)
types.

```
fn sortBy<T>(v mut Array<T>&, less fn&(a T, b T) Bool) { ... }
```

`T` here is `sortBy`'s, inferred from the call as usual (G9, which unifies through a function type's own
parameters), and `less` is called inside the body as an ordinary function value.

**G4a (default type arguments).** A type parameter of a function's, a method's, a builder's or a generic type's list
may declare a **default** after `=`: `fn (a Array<T>&) Cumsum<A = T.Accumulator>() Array<A>`, `type Grid<T Number = F32>
struct(n I64) { ... }`. The default is a type written as anywhere else; it may name the list's earlier parameters, the
receiver's and the owner's variables (G3b, D19), and the types G38 reflects of them (`T.Accumulator`, `T.Element`), and it is
read per instance with those bound. Defaults are **trailing**, as D8b's are for values: a parameter without one after a
parameter with one is a compile-time error at it, naming the rule; an error-set parameter (G1a) closing the list takes
none and is no exception to it. A constructor's own list (G10d) takes none - its variables are inferred from its
arguments - and a default written there is an error. A function's variable is bound, in this order, by: the type
arguments written (G12), the arguments (G9, G9a-G9e), the type the call is wanted as (G4b), and last its default. Type
arguments written may stop before the variables that have defaults (`total<U8>(b)` with `fn total<T Number, A Number =
T.Accumulator>(xs Array<T>&) A`), the rest bound by the steps after; a generic type written with fewer arguments than its
parameters takes the defaults of those left off where it is written (`Grid` is `Grid<F32>`, `Box<U8>` is
`Box<U8, U64>` with `type Box<T Number, A = T.Accumulator>`). A default its variable's constraint (G19) does not take, at a
call that left the variable to it, is a compile-time error at the call naming the variable and its default and saying
to write the type arguments or where the value goes.

**G4b (the expected type picks a result's variable).** A variable that a call's arguments leave unbound and that is
the call's whole result (`A`, or `A` with an error set: `Sum<...A Number...>() A ? E`) takes the type the call's value
is wanted as, as a literal takes its type from where it goes (T6, O25i): an initializer's written type (`t U64 =
x.Sum()` is `Sum<U64>`), a parameter's (`f(x.Sum())` takes `f`'s parameter type), a returned result's, an assignment's
target. A wanted type the variable's constraint does not take is passed over; where nothing wants a type, the default
(G4a) binds it. What the call then does with that type is the instance's: a total wanted in a type its values do not
widen to is that call's own error (E39's narrowing, a body's).

**G4.** A type variable of a generic function that appears in no *parameter's* type - only in the result, say
(`fn (x T) Narrow<T Number, U Number>() U`) - is given by the type arguments written at each call (G12):
`x.Narrow<I32>()`. A call that writes none, so that nothing determines the variable, is a compile-time error at the
call naming the variable and the form to write (`Narrow<...>(...)`); the declaration itself is no error.

**G5.** A generic function's error set (D8) may not mention a type variable - an error-set parameter (G1a) is what
lets it differ between instantiations, as an inferred set (R1a) does too.

### 12.3 Generic struct and enum types

**G6.** `type-decl` (D4) is extended to
`"type" IDEN [ type-params ] type-expr [ STMNT_END ]`, where
`type-params ::= "<" list(type-param) ">"` and `type-param ::= IDEN [ type-expr ] [ "=" type-expr ]` (G1, G4a). Each `IDEN`
declares a parameter, unique within the list, in scope throughout the whole declaration - the list's own constraints,
the constructor's `param-list` and error list (C1), every field, and the `destruct` block (C7) - written there as its
bare `IDEN` (G8b). Every parameter is a **type parameter**: an `IDEN` alone, or followed by a trait, its constraint
(G19). An `IDEN` followed by any other type is a compile-time error saying a type parameter's constraint is a trait.

```
type Buf<T> struct(cap I64) {
    items mut Array<T>& = Array<T>(cap)
    len I64 = 0
}
```

**G6b.** An enum type (T17) may declare `type-params` as a struct type does - its parameters in scope in every case's
payload, written bare there - and is instantiated as one is (G8, G10): `type Tree<T> enum { Leaf(v T)  Node(l
Tree<T>&, r Tree<T>&) }` makes `Tree<I64>` and `Tree<String&>` two enum types, each with the payload types its
arguments give, laid out, compared (`==`, E10), hashed (E10b), rendered (`$`, E11a) and walked by section 8 (T17c)
as the enum written with those types would be. A case's value names its instance as written, `Tree<I64>.Leaf(3)`, or
names the enum bare, `Tree.Leaf(3)` - then the instance is the type the value lands in (an initializer's written type,
a parameter, a returned result, another case's payload) where that is one of this enum's instances, and else is
inferred from the case's arguments as a generic constructor's are (G10c, G9a): a reference binds read-only, an array
value as a reference to it, `Tree.Node(a, b)` from `a`'s and `b`'s types, `Opt.Some("s")` an `Opt<String&>`. A
variable neither gives - `x := Opt.None` - is a compile-time error saying to write the arguments. A pattern, a case
test (E32) and an `as` name a case the same two ways: `case Tree.Leaf(v)` against a `Tree<I64>` is that instance's
case; a case of another instance written with its arguments (`Opt<F64>.Some` against an `Opt<I64>`) is none of the
subject's. Exhaustiveness (S13a) is judged per instance, over its cases. `$` writes a case as its enum's name and the
case, the arguments left out (`Tree.Leaf(3)`), as a case is written.

```
type Opt<T> enum {
    None
    Some(v T)
}
fn (o Opt<T>) Or(d T) T {
    return match o {
        case Opt.Some(v): v
        case Opt.None: d
    }
}
x Opt<I64> = Opt.None          # the instance the value lands in
y := Opt.Some(2.5)             # an Opt<F64>, from its argument
```

**G7.** Within such a declaration a type parameter is written bare — `T` — the list having introduced it
(G8b), as a generic function writes its variables. The `type-params` list fixes the parameters' **order**, which is
what a type argument list (G8) supplies positionally; a function's list fixes no order anything relies on, since its
arguments are inferred (G9) and never written.

**G8.** `type-ref` (T24) is extended to accept a **type argument list**:
`type-args ::= "<" ( list(type-expr) [ errset-arg ] | errset-arg ) ">"`, `errset-arg ::= "?" error-list-item { ","
error-list-item }` (R1), written immediately after the name and before any reference marker. The
count of types must equal the named type's own type parameters' exactly - `Array`'s being one (T7), so `Array<I32, 3>` is
that error. A type whose list ends in an error-set parameter (G1a) takes its set after `?`, the last argument -
`Iterator<String ? io.Error>`, `Retry<I64 ? A, B>`, a named set (T19a) as any item - or, left out, the empty set;
`?` among the arguments of a type with no error-set parameter is a compile-time error. A generic
type is never valid without one — a bare reference to a generic type name is a compile-time error.
Within a `type-args` list a type variable is written as anywhere else (G8b) - bare, so a
generic declaration may instantiate another generic with its own parameter (`Vec<T>` inside a declaration that
declares `T`) or itself, through a reference marker (`next Node<T>&` inside `type Node<T>`); a method's receiver
introduces its type's variables so (`fn (l List<T>&) Len()`, G3b). In a function's body, the variables its
declaration introduced are in scope, written bare.

### 12.4 Inference and instantiation

**G9.** At a call to a generic function, type arguments are never written: each is determined by
matching the actual argument types structurally against the declared parameter types. G4 guarantees
every variable is reachable this way. If two positions bound to one variable are matched against
different types, the call is a compile-time error.

**G9a.** A numeric literal argument (T6), or a literal-only one (E4a), whose parameter is a bare type variable does not take part in
that matching while any other argument binds the same variable: the variable is determined by the other
arguments, and the literal then adapts to it by T6 or is rejected as unrepresentable. A variable reached
only by such literals is bound to the widest of their types, ranked as for a binary operator's two
literal operands (§5.2). So `Pick(v, 7)` with `v I32` instantiates `Pick` at `I32`, `Pick(1, 2)` at `I64` (T6a), and
`Pick(1, 2.5)` at `F64`. Where that widest type does not meet the variable's constraint (G19), the variable is
bound instead to the first type of `F64`, `I64`, `U64`, `F32`, `I32`, `U32`, `F16`, `BF16`, `I16`, `U16`, `I8`, `U8` -
widest first, a float before an integer of its width - that meets the constraint and that every one of those literals
adapts to (T6), so `root(4)` and `root(2 + 2)` (`fn root<T Float>(x T) T`) are `root` at `F64`; with none,
the binding stays and the constraint's error is said at the call (`whole(2.5)` with `fn whole<T Integer>(x T) T`). Only
literals choose so: an argument with a type of its own binds it, so `root(n)` with `n I64` is G19's error - no
integer becomes a float but by being written `F64(n)`. `null` and a `noreturn` call (D8e) take no part in that matching at all - each fits whatever
the other arguments bind (`pick(3, os.Exit(1))` is `pick` at `I64`). Likewise a variable a numeric value bound through a bare type-variable parameter is rebound to a later
such argument's type when the first flows into it (T6b), so `Pick(i32, i64)` and `Pick(i64, i32)` both instantiate
at `I64` and the narrower argument widens; a variable fixed any other way - by a receiver (G9b), say - is not.

Written text (a string literal, a `$` rendering or a join, E11a/E11b) is treated the same way: it binds nothing
while another argument binds the variable, and is then built as a temporary of the bound type - so
`m.Put("apple", 1)` on a `Map<String&, I32>` passes the text where a `String&` is wanted. Reached only by text,
the variable is the text's own type (`String`).

A lambda argument whose parameters or result are **written** counts as an argument that binds: its written types are
matched against its parameter's function type before any literal is, so `a.Fold(0, fn(acc I32, x I32) I32 { ... })`
binds the accumulator's variable to `I32` and the `0` adapts to it, where the literal alone would have bound `I64`.
Parts of a lambda left unwritten are taken from the function type once its variables are bound (D16a).

`null` (T2a) takes no part in the matching at all, whatever its parameter's type: it is checked against that type
once the other arguments have bound its variables, as at any call - so `GemmAct(c, a, false, b, false, null, act)`,
whose fifth parameter is a `Matrix<T>&`, is `GemmAct` at the element type `c` binds. A variable only `null` reaches
cannot be inferred.

An array argument binds a variable with what is known of its length: an array value of known length (T7c) binds it
to an array of that length, one instantiation per length (D9b, G16a), and two arguments binding one variable to arrays
of different lengths, or one of a length known only at run time, bind it to the array whose length is known only at
run time, as two numbers meet at the wider (T6b).

**G9b.** Matching runs left to right, the receiver of a method first. An argument whose parameter is a bare type
variable already bound by an earlier argument takes no part in it: the argument is then checked against the
bound type as in any call, with E12's conversions - so `m.Get(key)` with `K` bound to `String&` borrows a `String`
value `key` as any `String&` parameter would.

**G9c.** A type bound to a variable constrained by an application of a generic trait (`<I Iterator<T>, T>`) binds
that application's variables through the methods that make it satisfy the trait (T31): each trait method's
parameter types and result are matched against those of the method the type supplies under the same name. So a
`ListIter<I32>` bound to `I` binds `T` to `I32`. Whether the type then satisfies the trait the bindings give is the
constraint's check (G19).

**G9e (a default binds what nothing else does).** A parameter the call leaves off (D8a) whose type is one of the
call's variables, or a reference to one, that no argument, receiver, constraint or lambda bound, binds that variable to
its default's type - the default checked as the declaration writes it, before any instance is known: `fn
f<A Named, B Named>(a A, b B = Idle()) String` called as `f(x)` is `f` at `B = Idle`, the default then given as D8a
gives it. A variable G9c reaches through such a binding's constraint binds then too (std/chan's `Ready.Select(a, b)` binding
its third and fourth cases' types to the defaults' never-ready case). A default that does not say a type (`null`) binds
nothing, and G4 says what is missing.

**G9d.** A value with a destructor to run (O15) that a call gives and that reaches a bare type-variable parameter binds
the variable to a reference to its type, writable as any built value is (T25c) - never to the value type: a type
argument holds such a value by reference (C11), so the argument is a temporary held where the call lands: promoted into
the parameter (E12), built where the parameter's scope says (O18b), and its destructor registered there, once (O16). `fn id<T>(x T) T` called as
`id(Res(1))` is `id` at `mut Res&`. A generic constructor binds it read-only, as it binds every reference (G10c), so
`Box(Res(1))` is a `Box<Res&>`.

Two references of one type that differ only in permission, bound to one variable by two arguments, meet at the
read-only one whichever comes first (T25c) - as two numbers meet at the wider (T6b) - so `pick(Res(1), r)` and
`pick(r, Res(1))`, with `r` a read-only `Res&`, are both `pick` at `Res&`. A variable a method's receiver bound is the
receiver's type and is not met (G9b).

Since `T` is then a reference, the generic's code is a reference's, as C11 makes it for every type argument: `==` on two
`T`s is identity unless the type declares `Eq` (E10), and no `Hash` is supplied for it (E10b), so a `Hashable`
constraint on `T` holds only where the type declares one (G19).

**G10.** A generic struct type is instantiated only by writing its type arguments (G8). `Buf<I32>`
and `Buf<I64>` are different types (T27); two instantiations are the same type exactly when the
named type and every type argument are the same.

**G10a.** A generic struct type that declares a constructor (§9.1) is constructed by writing its type
arguments before the argument list: `Buf<I32>(4)` builds it where it lands (§8 O18a). The type
arguments select the instantiation exactly as G8
does in a type reference, and the call then targets **that instantiation's own** constructor: the
generic's own constructor is never a call target, its parameter types still being type variables.
Writing a list where the named type is not generic is a compile-time error, as is a count that does not
match the declared `type-params` (G6). Omitting it is G10c.

**G10c.** A generic struct type's constructor called with no type-argument list infers its type arguments from
the constructor's arguments, exactly as a generic function's are inferred (G9, G9a, G9b): `Pair(1, s)` is
`Pair<I32, String&>(1, s)`. A type parameter an array value reaches - written text, an array literal, an array
variable - is bound to a reference to it, since a struct holds an array by reference (T7a, T7b): `Pair(1, "x")` is a
`Pair<I32, String&>`, the text built where the pair lands and a variable's array borrowed. A reference argument binds
its **read-only** form, as that array does (T25b): `Pair(k, 3)` is a `Pair<String&, I32>` whatever `k`'s permission.
Where the call is the whole of an expression a type is already expected for - a declaration's written type, a
parameter's (with what a receiver binds, G9b), a plain assignment's target, a `return`'s result type - and that type is
an instantiation of the same generic, the call takes **that type's arguments**, as if they were written: `p Pair<mut
Node&, I32> = Pair(n, 1)`, `l.Push(Pair(k, 3))` into a `List<Pair<String&, I64>>` (the `3` an `I64`). Its arguments
are then checked against that instantiation's constructor, a mismatch reported at the argument. A type parameter no
constructor parameter mentions, or arguments that bind one inconsistently, cannot be inferred, and the call is then a
compile-time error naming the written form. A type named anywhere other than a constructor call always writes its
arguments (G6).

**G10b.** A generic struct type's constructor and destructor are monomorphized with it (G16): each
instantiation gets its own, built from the generic's own field list and `destruct` block against that
instantiation's substituted types. C11 and O15 apply unchanged — an instantiation of a type declaring
`destruct` is held by value only in a place written for it, and each instantiation's destructor is a distinct one,
running for the values of that instantiation only.

**G10d (a generic constructor).** The constructor of a struct type that declares **no** type parameters is generic
when it introduces a type variable, in a list after `struct` (G1, G8b): `type Dense struct<T>(g mut Graph<T>&, n I64) { ...
}`. It
is instantiated per call as a generic function is - its variables inferred from the arguments (G9), never written,
since the type takes none (G7), and a call binding none of them a compile-time error - and its body is checked once
per instantiation, with the variables bound (G16). The type itself is **not** generic: every instantiation
constructs the same type, so values built from different calls are one type and mix freely (a `List<Dense>` holds
layers built over graphs of any element type). So no field's type may name such a variable - a field written so,
or a pun of a parameter whose type names one, is a compile-time error naming the fix, to declare the variable as the
type's own parameter (G6) - and no field takes its type from `:=`, which would read it off each instantiation's body.
Such a type has no zero value (D13c): no zero binds the variables. A generic type's constructor introduces no
variable of its own - one its parameters name that is not in the type's list is a compile-time error.

**G11.** A type argument may be a **reference**, written with a bare marker (`List<String&>`): wherever
the instantiation holds a value of that type, the reference lives in its container's scope (O5), as an
array's element reference does, and a parameter of that type is passed with its scope (O4b). A type
argument names no scope (none is written, O28). A type variable written without a marker
(`x T`) and bound to a reference is that reference; written with one (`x T&`), `T` is the referent's type.
Reference-shapedness is part of an instantiation's identity (G16a), so `List<String>` and `List<String&>`
are two types.

**G12.** An uninstantiated generic name is not a value: a generic function may be called or
instantiated but never read as a `func-type` value (T2). A fully instantiated one is an ordinary
value and may be used wherever a function value is expected. A generic function's **instance** is named by type
arguments written after its name (`type-args`, G8), one for each variable its list introduces (G3), in that order -
`big<I64>`, `lib.big<I64>` - and is a function value (T21), or is called: `big<I64>(3, 7)`. Its error-set parameter
(G1a) is given after `?` (`apply<I64, I64 ? ParseError>`) or not at all: a call then infers it as always, and a
function value takes the empty set. Called so, its variables
are what the type arguments say and nothing the arguments are (G9 binds none of them): each argument fits the
instance's parameter as any argument does (E12), a literal adapting. Each type argument meets its variable's
constraint (G19), and the count is G7's. A function whose instance needs a variable no type argument can name - a
length an array taken by value gives (G29) - is a value in no instance; called, such variables are inferred from its
arguments as always. A **method** takes type arguments the same way, written directly after its name at a call (E3) - `x.Narrow<I32>()`,
`xs.Map<U>(f)` - one for each variable its list introduces that its receiver's type does not name, in the list's
order: `fn (l List<T>&) Map<U>(f fn&(x T) U) List<U>` takes `U`, the receiver's `T` being the receiver's; `fn (x T)
Narrow<T Number, U Number>() U ? NumberError` takes `U`. A variable the constraint of one the receiver names names is
the receiver's too (G9c gives it): `fn (it mut I&) Sum<I Iterator<T ? E>, T Number, A Number = T.Accumulator ? E>() A ? E`
takes `A` alone, `it.Sum<I32>()`. Those not written are inferred from the arguments, the
receiver included. A method so given its arguments is only called, never a value (M19). Only a function's own
variables are written: a non-generic function, and a method whose list introduces nothing its receiver does not name,
takes none (G7).

### 12.5 Dispatching on a type parameter

**G13.** `match` (S12) accepts a type variable as its own operand - written bare, `match T`, its function's list, its receiver or its
type's parameter list having introduced it (G3) - or a type a reflected member names (G38: `match P.Type`, `match
f.Type`), with each `case` naming one or more `type-expr`s (S13c: `case I32, U32 { }`), traits or generic patterns (G36)
instead of value expressions, and no guard (S13e). Any other operand where a type match is written is an error. This form is resolved
when the enclosing generic is instantiated, not at run time. Used as a value (S12b), it is the selected arm's value.

```
fn writeVal<T>(fd I32, v T) I64 ? io.Error {
    match T {
        case I32  { return write(fd, i32Bytes(v)) }
        case Array<U8> { return write(fd, v) }
    }
}
```

**G14.** Within the selected `case`'s block, the type variable **is** the matched type: a value
declared with that variable's type may be used exactly as a value of the concrete type. Blocks
belonging to other cases are not checked against this instantiation at all.

**G15.** Unlike a value `match` (S13), a type `match` is exhaustiveness-checked: if no `case` matches
and no `case _` is present, it is a compile-time error reported at the **instantiation**
that produced the unmatched type, naming both the type and the generic. A variable a closed trait constrains (T31a)
binds only the types it lists, so cases naming each of them make the match complete without a `case _`. A value `match` performs no
such check; the difference is deliberate, since a silently empty type `match` would compile a
generic that does nothing for some of its instantiations.

### 12.6 Compilation

**G16.** A generic is compiled by **monomorphization**: one separate function or type is generated
per distinct set of type arguments it is used with, with every type variable replaced by its
argument. Every rule of this specification then applies to each generated copy exactly as if it had
been written out by hand — including destructor registration (§9.3), scope containment (§8.4), and
structural comparison (E10).

**G17.** Instantiation may not be unbounded: a generic whose own instantiation requires an
ever-growing set of further instantiations is a compile-time error, reported once. The depth at which this is
reported is implementation-defined: an instantiation whose type arguments nest more than 48 types deep (an array its
element, an instance its arguments, a function its parameters and result) is taken to be one, and so is an
instantiation reached through a chain of more than 1,000 instantiations or instances (G29) each of which required the
next - which is how a length that keeps changing would show (`f` at 3 calling `f` at 4, G30).

**G16b (where an instantiation was asked for).** A compile-time error found while checking an instantiation - in its
body, its fields, a constraint (G19) or an assert (S18c) - is reported where it is written, followed by a note
for the type or call that asked for that instantiation, with its arguments, and one for each instantiation that led
there in turn: of a long chain the innermost few, and always the outermost - the program's own use that began it.
An error about where something lives (§8) found at one place of a generic's body is the same error for every
instantiation, and is reported once; what its notes suggest writing is spelled with the generic's own variables
(`n mut Node<K, V>&`), as the declaration writes them.

### 12.7 Instances per array length

A length is never a parameter of a declaration (§12). A function compiled for a length gets it from an array it takes
by value, and only there: one copy of the function is compiled for each length its calls give it, as a generic is
compiled for each set of type arguments.

**G29 (instances).** A function or method *(a constructor: not yet implemented)* one of whose parameters holds an
array **by value** at some level (D9a) - the parameter itself (`a Array<F32>`), or the elements of an array under a
reference (`m Array<Array<F64>>&`) - and whose body decides something on that level's length (D9a) is compiled once for
each distinct set of **lengths** its calls give those levels, an **instance**; a generic one once for each
instantiation and set of lengths. Each call gives the lengths its arguments have where they are known while compiling
(T7c), and a length known only at run time otherwise (one instance for those, in which that level is an array of a
run-time length, its `Len()` read as it runs and what it decides decided there). In any other instance every such level
is fixed storage of its length, so its `Len()` is a constant (T7c) and loops over it have a known count. An argument
giving no length at all is an error naming the parameter's length and `&`. Every rule of this specification applies to
each instance as to a generic's instantiation (G16): each is checked against its lengths, errors found in one carry
G16b's notes, a chain of instances each asking for the next is bounded by G17, and an instance is named by its function and its lengths, told apart as G16a tells instantiations apart and
defined only by the program's root object (§10 B3d), since a module's own object cannot know what lengths its callers
give it. A function holding a by-value array level has no copy but its instances, so it is made a function value
(T21) only where the function type gives the level a length (D9a) - that instance. A reference level makes no instance:
an array reached through `a Array<F32>&` has a length known only at run time inside the function.

```
fn dot(a Array<F32>, b Array<F32>) F32 {
    assert a.Len() == b.Len()               # decided in each instance (S18c): a mismatch is an error at the call
    s F32 = 0.0
    for i in range a.Len() { s = s + a[i] * b[i] }
    return s
}
d := dot(Array<F32>[1.0, 2.0, 3.0], Array<F32>[4.0, 5.0, 6.0])   # dot at 3 and 3
```

**G30 (decided per instance).** In an instance, an `if` whose condition reads the length of a by-value array parameter
(`a.Len()`, at any level G29 names) - or of a value of a type variable an instantiation binds to an array of known
length (D9b) - and can then be evaluated at compile time (K1, reading no other parameter and no local), is **decided
per instance**, and so is a conditional expression (E28) whose condition is such, and a `match` (S12) whose subject is
such a length: only the branch, value or clause chosen is checked and compiled for that instance, and the others are
not checked against it at all, as G14 says of a type match's other arms. Such a condition is configuration, as one
reading a build constant is (S8b), never S8a's dead code; one that cannot be evaluated is an ordinary condition, both
branches checked. Every branch is still parsed, the body being one for all instances; the chosen one behaves as a block
in its place, an `if` none of whose branches is chosen is nothing, and a `match` used as a value (S12b) choosing
nothing is a compile-time error at the instance. Where the branch or clause chosen always leaves (D10a), what follows
the statement in its block is never reached in that instance and is not checked against it either - an index or a
slice past the length the instance binds after `if a.Len() == 0 { return }` is no error there (E16, D9a); the same
holds for a statement decided by G14's `match T` and by G35. That is what lets one function do what only some of its
lengths can, and what ends a recursion on a length:

```
fn total(a Array<I64>) I64 {
    if a.Len() == 0 { return 0 } else { return a[0] + total(a[1:]) }   # a[1:] has a known length: one less (T7c)
}
```

`total` at 0 checks only `return 0`; at 3 it checks the `else`, which asks for `total` at 2.

**G31 (a function's asserts on lengths).** A rule about the lengths a function's by-value arrays may have is an
`assert` (§6.7) in its body: one reading those lengths and otherwise only what K1 can evaluate is decided in each
instance (S18c), a false one a compile-time error at the call that asked for the instance. A rule a function's callers
are held to, about any argument, is a requirement (D17): an assert or check its body begins with, decided at each
call whose arguments the evaluator computes (D17e) and checked by the body everywhere else.

### 12.8 Compile-time reflection

A type's structure is read through its name, while compiling: nothing about types exists at run time. In a generic the
name is a type variable, so the code that walks a type is compiled once per instantiation, as G16 says, and everything
these rules give is a constant of that instance. Reflection on a value is a generic call that binds its type
(`describe(x)` with `fn describe<T>(v T)`); a value has no reflected members.

**G32 (a type's members).** After any type - written by name, `Point`, `lib.Point`, `Tree<I64>`, `Array<F32>`, a type
variable, or a type G38 names - these members are read with a `.`, alongside a number type's limits (E36):

- `T.Name` - the type as source writes it, its module's alias left out (`Point`, `Tree<I64>`, `Array<String&>`), a
  `String`.
- `T.Kind` - a `TypeKind` (the prelude's enum: `Struct Enum Integer Float Bool Array Reference Function Error`); a
  declared type has its base's kind, `String` an `Array`, `Char` an `Integer`, an error value's type (T20: an error type
  or a named set as a value's type) `Error`. Coarse on purpose: the exact type is `match T`'s (G13). A trait and an
  extern type have none, an error.
- `T.Base` - the type a declared type is over (T29, `Meters.Base` is `F64`), else `T` itself.
- `T.Accumulator` - the type a total of `T`'s values is worked in (E39's `Sum`, the prelude's `Product` and `Cumsum`): a
  type member (D4a) the prelude declares, `type T.Accumulator<T Number> = T` for every number, with overrides for each
  built-in number narrower than 64 bits - `I8`, `I16` and `I32` total as `I64`, `U8`, `U16` and `U32` as `U64` (every
  `In` and `Un` below 64 alike), `F16` and `BF16` as `F32`. `I64`, `U64`, `F32`, `F64`, `F8E4M3` and `F8E5M2` total as
  themselves, and so does a declared number type (`Meters`, an `extends` type such as `Percent extends U8`) unless its
  module declares its own, `type Percent.Accumulator = U64`. A type that is no number has none unless it declares one.
- `T.Element` - an array's element type, a `Columns`' or `ColumnVec`'s rows' type (T7e) (an error for another type); `T.Target` - a reference's referent (`Node&`'s
  `Node`).
- `T.Length` - an array's length where it is known while compiling (T7c), an `I64`; for another type an error.
- `T.Nullable` - whether a value of the type may be null (T2c): `true` for a reference written `?&` (`Node?&`) and a
  function type that may be (`fn?&`, T21), `false` for every other type, a `Bool`.
- `T.Size`, `T.Align` - the size and alignment in bytes as the type is laid out (C's `sizeof` and `_Alignof` of the C
  layout, §10), `I64`s - a packed struct's (T13c) its bits rounded up to bytes, and 1; a type that is not laid out (a
  trait, an error type, an extern type) has none.
- `T.Fields`, `T.Cases`, `T.Params`, `T.Results` - lists (G33) of descriptors (G34): a struct's fields; an enum's cases
  (a struct's being its one case, named as the struct, so one walk covers both), an error value's words (each a case
  of no fields, in its set's order, R1a); a constructor's parameters, or a
  function type's; a function type's results. A struct, an enum and a function type have the lists that apply to
  them; asking another is an error naming what it has (`T.Fields` on an enum names `T.Cases`).
- `T.Errors` - a function type's error set, written only where an error set is (R1b): `fn call<F>(f F) I64 ? F.Errors`.
- `T.Methods` - a list (G33) of the type's methods (G41).
- `T.HasMember("Json")` - whether `T` has a type member (D4a) of that name, its own or a trait's default, which the
  module reading it may read (M6), a `Bool` known while compiling (G35). Its argument is a text literal, else an
  error. It is how a generic reads what a type declares for it - a key enum (G39): under `if T.HasMember("Json")`,
  `T.Json` is read only for the types that have it.

Any other name is an error listing these. Members of a generic type are read of an instance: `Tree<I64>.Cases`.

**G33 (lists known while compiling).** A list G32 gives is known while compiling and is no value: it is not assigned,
passed or returned. It is used four ways:

- `for x in T.Fields { }` (and `for i, x in ...`) is **unrolled**: the body is checked and compiled once per element,
  in order, `x` a descriptor (G34) and `i` an `I64` constant in each copy; `break` leaves the whole walk and `continue`
  goes on with the next copy. It makes no call that can fail, so `for x in try T.Fields` is an error.
- `T.Fields.Len()` is the count, an `I64` constant.
- `T.Fields[k]` with `k` a constant (K1) is that element; an index known only at run time, or one outside the list, is
  an error.
- A comprehension `Array<String&>[f.Name for f in T.Fields if f.Type.Kind != TypeKind.Reference]` makes a run-time array of one
  element per list element its filter keeps; the filter is decided while compiling (G35), one that is not an error.

**G34 (descriptors).** An element of a list is a **descriptor**: a value of no storage whose type says which member it
describes, so a generic taking one (`fn arg<P>(p P) P.Type`) is compiled once per member and everything it asks is a
constant there. Each has its members, and asking another is an error listing them:

- A field: `f.Name` (a `String`), `f.Type` (a type, G38), `f.Offset` (an `I64`: its offset in bytes where the type is
  laid out - a case's field counted from the start of the enum, past its tag; a packed struct's field (T13c) the byte
  holding its lowest bit), `f.BitOffset` and `f.Bits` (`I64`s: where the field starts and how many bits it takes - a
  packed struct's field its exact bits, any other field 8 times its offset and its size in bytes), and `f.Of(v)`. `f.Of(v)` is that field
  of `v`, a **place** (S4): read, assigned and incremented where `v` is writable (T25b), lent as the field would be. `v`
  is a value of the field's type's owner (or a reference to one), else an error; one value, else an error. A case's
  field is read only where `v` is known to hold that case - narrowed by a test (S8d), the walk's `if v == c` with `c` a
  case descriptor included - as `as` reads it.
- A case: `c.Name`, `c.Value` - its raw value (T17e), a text or an integer, and where its enum has none its name, a
  constant (`if c.Name == f.Name: return c.Value`) - `c.Fields` (a list, G33) - an error value's word named as `$` writes it (`io.Error.Failed`, B5), its
  fields none, `c()` its value. `v == c` tests the case (E32): with `v` of the case's own type, the case;
  with `v` the struct a struct's one case describes, `true`; with `v` of another type, an error. After such a test `v` is
  narrowed to that case (S8d) and `f.Of(v)` reads its fields. `c(args)` builds the case, as the case's name would
  (`Shape.Circle(2.0)`) - a struct's one case being its constructor - so generic code makes any case it walks to:
  `return c(decode(f, src) for f in c.Fields)` (G37).
- A parameter: `p.Name`, `p.Type`, `p.HasDefault` (a `Bool` constant) and `p.Default` - the default's value, built in its
  declaration's context as a call leaving the argument off builds it (D8a). `p.Default` on a parameter with no default is
  an error; under an `if p.HasDefault` it is decided per parameter (G35), so the other branch is not checked. A function
  type's parameter has no name of its own (T22, G16a: two function types differing only in their parameters' names are
  one type), so its `p.Name` is `""`.
- A result: `r.Type`.
- A function (G41): `f.Name`, `f.Type` (its function type, a method's receiver first), `f.Params` and `f.Results`
  (lists, G33 - a method's parameters past its receiver, named and defaulted as declared), `f.Errors` (an error set,
  written where one is, as `T.Errors` is), and `f(args)`, which calls it.

**Visibility.** A list holds only the members the module whose code reads it may see (M6a): a struct's private fields
(lowercase) are in `T.Fields` only in the module declaring the type, and in a generic only where the generic is
declared there. So another module's reflection cannot read or build what it could not name. The prelude's own code, which supplies `Columns<T>` over any record (T7e), sees every field. An enum case's fields are
read by every module that reads the case (E32, S13), so `c.Fields` holds them all.

**G35 (decided while compiling).** A condition built from reflected constants - `T.Kind == TypeKind.Struct`,
`p.HasDefault`, `f.Name == "id"`, `T.Fields.Len() > 2`, an integer type's limits (`T.Min < 0`, E36) where they are
within `I64`'s range, with `and`, `or`, `not`, comparisons and `+ - *` - is decided per instance: in an `if`, a conditional (E28) and an `assert` (S18c) only the branch or value chosen is checked and
compiled, as G30 says of a length, and an assert decided false is a compile-time error. Such a condition is
configuration, never S8a's dead code. A `match` on a reflected constant (`match T.Kind { case TypeKind.Struct: ... }`)
chooses its arm the same way.

**G36 (type cases).** A `match T` (G13) case may name, besides a type:

- a **trait** (`case Hashable`, `case Iterator<E>`): it holds where `T` satisfies the trait (G19), the trait's unbound
  arguments bound by satisfaction;
- a **generic type with names for its arguments** (`case List<E>`, `case Map<K, V>`): it holds where `T` is an instance
  of that type, each name bound to the argument in that place. A name in a case's arguments that is no type is such a
  name, introduced for that case's arm, where it is a type (G14); a type written there must match exactly.

A case naming a read-only reference (`case Node&`) also holds for a writable one (`mut Node&`), which converts to it
(T25b); `case mut Node&` before it tells the two apart. Cases are tried in order and **the first that holds is chosen**. A case that no type can reach - one a case before it
covers (`case _`, the same type, a trait every type of it satisfies, a generic case of distinct names for the same
type) - is an error. G15's exhaustiveness holds: with no case holding and no `case _` it is an error at
the instantiation.

```
fn what<T>() String {
    return match T {
        case List<E>: "a list of " $E.Name
        case Map<K, V>: "a map from " $K.Name " to " $V.Name
        case Hashable: "hashable " $T.Name
        case _: "something else"
    }
}
```

**G37 (building through the constructor).** A comprehension written as a call's arguments, with no brackets -
`T(decode(p, src) for p in T.Params)` - walks a list G33 knows while compiling and gives the call one argument per
element its filter keeps, in order: the value written, checked once per element with the names bound to that element.
It may stand beside other arguments. Building a value this way runs its constructor, and with it the constructor's
checks (§9): reflection never builds what the constructor would refuse. Over anything else it is an error naming the
bracketed form, `Array<T>[e for x in c]` (E27).

```
fn arg<P>(p P, k I64) P.Type {
    if p.HasDefault { return p.Default } else {
        match P.Type {
            case I64 { return k }
            case _ { unreachable }
        }
    }
}
fn build<T>(k I64) T { return T(arg(p, k) for p in T.Params) }
```

**G38 (reflected types are types).** A type G32 or G34 names - `T.Base`, `T.Element`, `T.Target`, `f.Type`, `p.Type`,
`r.Type`, a type member (D4a: `T.Accumulator`, `Account.Json`, `lib.Percent.Accumulator`), and chains of them,
`T.Element.Base`, `T.Element.Accumulator` - is usable wherever a type is written (a declaration, a parameter, a
result, a type argument, a `match`'s subject) and is a type of the instance it is read in (a result written `P.Type` is
each instance's own). It is no value: written where a value goes it is an error naming the declaration form - and so
is any type's own name written there (`I64 > 3`, `a := Point`; an enum's name is where its cases are read, E32). One that
does not exist (`I64.Element`, `String.Accumulator`) is an error where it is written, saying why and naming the type
members the type has.

**G39 (key enums).** What a type says of itself to a library - a member's key in a file format, a flag's help - is a
**key enum**: an enum declared as the type's member (D4a), which the library reads by reflection while compiling (G32,
G34, G35). The compiler gives it no meaning: it is an ordinary enum, and the convention is the library's.

```
type Account struct(UserID I64, Name String&, Cache I64 = 0) { UserID, Name, Cache }
type Account.Json enum {
    UserID = "id"
    Name                  # its key is its name
}
```

- A case names a member of its owner - a field, or of an enum a case - and its text raw value (T17e) is the member's
  key; a case with none has its name. The members it lists are the library's, in the order written; one it does not
  list the library passes over - read back, its constructor's parameter takes its default.
- A case naming no member, and a member left out whose parameter has no default where a value is read back, are
  compile-time errors the library says by a decided assert (S18c) at the call, not rules of the compiler.
- A type declaring no such member has all its members, each keyed by its name.

The standard library reads three: `Json` (std/json: a member's key; a policy, `naming = json.Snake`, applies to a case
without text and a type without the enum), `Csv` (std/csv: a column's name, the case order the columns') and `Flags`
(std/flags: a parameter's help, the flag's name its own) with `Short` (a flag's one-letter name, `Count = "n"`).
Comments carry no meaning.

**G41 (functions reflected).** Two lists (G33) hold functions, each element a function's descriptor (G34):

- `alias.Functions`, after an import's alias (or a chain of them, M8): the plain functions the module declares, in
  order - not its methods, externs or generic functions (one of those has no single type) - and of another module only
  the exported ones (M6). A module reads its own, private ones included, through an import of itself (`import me
  "main"`, `me.Functions`). A module declaring a name `Functions` has that name there instead.
- `T.Methods`: the methods declared with `T` as their receiver that apply to it (M21), in order - not a trait's
  defaults nor a method with a type list of its own - another module's private ones left out; of an instance
  (`Box<I64>.Methods`), with the instance's types.
- `T.Functions`: the builders declared with `T` as their owner (D19) that apply to it, in order - not a trait's default
  builders nor a builder with a type list of its own - another module's private ones left out; of an instance
  (`List<I64>.Functions`), with the instance's types. Calling one is the call `T.Name(args)` is.

Calling a descriptor, `f(args)`, is the call its name would be - defaults, named arguments, errors and all; a
method's receiver is its first argument, `m(v, args)` being `v.Name(args)`. A function's descriptor also says how it is
declared, each a `Bool` known while compiling (G35): `f.NoReturn` (D8e), `f.Exported` (`export fn`, X12), `f.Extern` (an
extern fn, X1), `f.Commutes` (E31c); and the facts G42 reads. A descriptor names its function by its
module, its receiver's type and its name, so an instance a descriptor is an argument of is the same one in every
compilation. A table collected while compiling:

```
fn routes() Map<String&, fn&(r Request&) Response> {
    m := Map<String&, fn&(r Request&) Response>()
    for f in handlers.Functions: m.Put(f.Name, fn(r Request&) Response { return f(r) })
    return m
}
```

**G42 (function facts).** What a function may do is read while compiling, through its name - `mix.Allocates`,
`dsp.mix.Allocates` through an import's alias, `pick<I64>.Allocates` for a generic's instance, `Color.FromHex.Allocates`
for a builder (D19) and `Box<I64>.Of.Allocates` for an instance of one over a generic owner, `Point.Move.Allocates` for a
method named through its type and `Box<I64>.Fill.Allocates` through a generic type's instance (a generic named without
its type arguments has no facts: an error naming that form) - and on a function's descriptor (G41, `f.Allocates` in a
walk of `m.Functions` or `T.Methods`, each copy its own function's). Each is a `Bool`, true where the function or any
body it may call - a destructor among them where a body registers one (a constructor of a type with one, a value of one
given storage of its own, O16) or runs it (a holder letting go, O15, where it may still hold its
value - on a way out of its block that a path reaches holding it, so a by-value parameter handed on on every path runs
none at its end, while one an error may leave with before the hand-on does):

| fact | holds where it may |
|---|---|
| `Allocates` | ask the runtime for storage in any scope, its frame's included, on a way that runs on: a text, an array, a comprehension, a temporary given storage, a lambda's environment (a value in place, a fixed array in place - `Array<F32>(8)` held by value, but for a fill's own copies of what owns storage - does not count, nor does a temporary held in a stack slot of the frame - a struct's or an enum's value with no destructor and no storage of its own lent to a read-only reference parameter of a call that keeps nothing of it and hands back nothing holding a reference (`Sh.Make(n).Count()`), or a value given storage for a reference local that is the slot's one name, a struct of numbers, Bools and references to arrays (`u = u.Inner()`) - nor a failing way's, below); a value local or parameter whose storage may be named past its block - handed back by a reference result, a reference to it stored, captured or yielded, or lent to a body that may keep it - is given storage where it is kept (O26a, O28, R3) and counts |
| `Blocks` | wait: a join, a lock, a channel, a sleep, a C function not known to return at once |
| `WritesGlobals` | store into a global's storage, or through a reference a global holds - itself, or by a callee lent it (`G.Push(x)`) |
| `CallsC` | call an extern or a C import's function, C's math functions (X8) and the runtime's own aside |
| `Spawns` | start a task |
| `Recursive` | call itself, directly or through others |
| `Terminates` | **always end**: every loop of it is a for-in over an array or a range (a count known before the loop starts), it is not recursive, and nothing of it waits or calls C not known to return |
| `Pure` | **write nothing but through its `mut` reference parameters**, as T21c's `pure` says |
| `Returns` | **always come back**: `Terminates`, and no ending it writes (a `noreturn` call, `unreachable`, `!`, an `assert`), as T21c's `returns` says |
| `Keeps` | keep storage it lets go of in code that runs again until a scope closes (B18c): read as `false`, a claim each build proves once early freeing is decided, failing where it does not hold |

**`Allocates` counts the ways that run on, never a failing one**: code that runs only where the function fails - a
block every way through which ends in an error raised (R3, R3a) or an ending (`unreachable`, a `noreturn` call), or
the message of an `unreachable` or an `assert` - and every call made there, allocates for the failure, not for the
work: an error's text payload (`error Bad.Mismatch("negative " + $x)`), an `unreachable "lost $n"`. Such a way leaves
the work, as the error or the ending does, so `assert not step.Allocates` pins what every call that comes back with
a result asks for; a caller that catches the error and goes on may still have had it allocate. Every other fact
counts a failing way as any other.

`Terminates`, `Pure` and `Returns` are the facts true where nothing is known against them. A call through a function
value does what the functions it may call do, where they are followed (T22a, T22b): a named function, a lambda or an
adapter written there, a local by every value given it, a call's result by what its callee's returns give where each
is a named function; through a parameter (or a lambda's capture), what the function given for it at each call does -
so `Twice(inc, x)` does what `inc` does, read off each call of `Twice` - and otherwise what the value's type promises
(T21c): an effect word makes its fact false (`returns` makes `Terminates` and `Returns` true and `Blocks` and
`Recursive` false), `pure` makes `Pure` true, and anything else it may do; a type writing no effect word, anything. A
function's facts read through its name take each call through one of its parameters by that parameter's written
type: `fn Apply(f fn&(x I64) I64 noalloc, x I64) I64` has `Allocates` false and `Blocks` true. A call through an `any` may do anything, and so may a body that did not check, and - in a program
C may call back (an export fn given to a C function, X13; built as a library, X14; or linking C of its own, a `.c`
import or a `link`, which may name one) - a call of C but C's math, the runtime's own, the C functions known to return
at once, and the C library's input and output, text, memory and time functions, none of which calls back: such a function has every fact but `Terminates`, `Pure` and `Returns`, so no
fact is claimed that a run could prove false. A fact is decided once the
program has checked, from every body: read in a body, it is the constant the bodies give - an attempt reads each as
its cautious value first and the program is checked again with the values found, until what is read is what is found
(as R1a's sets are); a fact whose value changes the code it is read from (a function reading its own fact to choose
what it calls) is an error naming it. So a top-level `assert` (S17a) pins one: `assert not mix.Allocates, "the audio
callback must not allocate"`; a fact is no condition the checker decides a branch by while checking (G35's), as a
branch is part of what it is read from.

## 13. Compile-time evaluation

**K1.** An expression can be **evaluated at compile time** when everything evaluating it does can be done
without a running program. No declaration marks a function as evaluable: any function is, on a given
call, when what that call actually does is evaluable. Evaluation follows this specification's own
meaning for every operation - integer widths wrap exactly as generated code does, a reference names the very
value it was taken from, a function value names the function, a slice shares its base's elements, text renders exactly as the generated code
writes it, an `as` and a supplied `Get` or `SliceOf` fail with the same word, and a `try`'s clauses handle an
error as they would at run time. It is **not** possible when evaluation would:

- read a mutable global, whose value is the running program's, or write any global or what one holds (its
  fields, the elements of its arrays, what its references name) - skipping the computation at run time would skip
  the write;
- read an immutable global whose value reaches storage a writable reference can change (T25b) - the referent of
  a field written `mut T&`, say - since the running program may have changed it by then;
- build a value whose type declares a destructor, which runs when its scope closes — except directly in a
  global's own initializer (K2c);
- leave a generator's walk part way, or never start it, where letting it go would run code - its deferred code
  pending or a variable or parameter with a destructor (S20) - since while compiling no generator is let go before
  the value is made; a walk that ends is evaluated;
- call an `extern` function other than the C math library's (X8) - or, building for another machine (B12a), one of
  the library's that is not exact - a call through a function value is evaluated when the function it reaches is,
  which is known only when the call is reached; the runtime's `__olang_run_on_stack(bytes, f)` (X6) is evaluated as
  the call `f()` is;
- let an error escape that no clause handles;
- read a weak place (T2d) whose referent no owning place holds (O8e) - the running program reads `null` there, and
  evaluation never guesses which of the two a run gives; a weak read of a referent an owning place holds is evaluated;
- do anything this specification leaves undefined - divide by zero, divide the most negative value by
  `-1`, shift by a count outside the type's width, convert a float the target cannot represent, or index
  outside an array - which evaluation refuses rather than giving a value the program never had (each is
  evaluated when written through `std/arith` or `Get`, E15a, where it is defined);
- read the bits (E33) of a NaN an operation made, or of a signalling NaN, which E33a leaves unspecified - a NaN made
  from bits that is quiet is read exactly;
- run longer, recurse deeper or take more memory than an implementation-defined budget - which is never a crash or
  a hang: evaluation that would run out of the stack it runs on stops there, refused (under the evaluator (B3e), with that message),
  every turn of a loop counts toward the first, each level `==` descends into a value (E10) toward the second, and an
  array too long for the memory budget is refused before it is made.

An atomic operation (P9) is evaluated as the plain operation on its place, since no task runs beside an evaluation:
it reads or writes that place under the rules above, so one on a local or on what a local's references reach is
evaluated, and one on a global is refused as any other write of it (or, for `AtomicLoad`, read of a mutable one) is.

A `join` block's **tasks** (P1) are evaluated **in sequence**: a `spawn` binds its call's arguments, and takes its
targets' places (P1g), where it is written, and when the block is left - by whichever way (P1b), after its deferred code
(S19) - each task runs to completion in the order it was spawned, its result then stored, or, when its call fails, its
own clause run (P4a) or its error kept; after the last, the join fails with the earliest kept error (P4b). That is one of the orders
the running program may take, with every edge P8 states holding in it, so a program free of data races (P8b) gets the
result it gets at run time - one whose result depends on the order its tasks run in, through atomic operations, gets
this order's. A task waiting for something only another task or the spawner after the join would do (spinning on an
atomic) runs out of the budget below and is refused; a lock or a channel is reached through `extern` and is refused
already.

Reaching what **aborts the program** - `unreachable` (S16d), an `assert` whose condition is false, or a
guaranteed check failing (a slice out of range, E16b; an array length out of range, D14b) - ends the evaluation there, as it ends the program. Only reaching one does: a
function holding one (a `catch { unreachable }` clause, say) is evaluated like any other until it does (K1a). Where a
value is **required** - a global's initializer, which always runs (K2), or an `assert` checked while compiling (S18c) -
reaching one is a compile-time error at the global or the assert, as a false assert is; where evaluation is only
attempted (a local `if`'s condition, S8b), the code is left to the run time.

A **stale view** - a read or write through a view of a `Vec`'s elements (`View()`, M19d) taken before a growth that
replaced its buffer, or through a slice of one - ends the evaluation there too, with both places named: the use, and
the growth (the program's call, where the growth is made inside the prelude). At run time such a view reads the retired
buffer - the old elements' plain data, the ones owning storage emptied (M19d) - which no program means, so where a value is required it is a compile-time error as reaching an abort is, and
under the evaluator (B3e) the program stops there.

A length known while compiling (T7c) is a constant whatever holds it, so reading it - `a.Len()` on a by-value
parameter in an instance (G29), say - reads nothing that varies and can always be evaluated. A function's requirements
are decided at a call whose arguments are computed (D17e), and checked by its body at every call the evaluator runs.

Under the evaluator (B3e) the same evaluation runs a whole program, and the effects above are performed rather than
refused - tasks run one after another at their join, as while compiling (B3e).

**K1a.** Whether a call of a function can ever be evaluated is a property of the **function**, not of the
arguments one call passes: a function whose body — or anything it calls, or the initializer of an
immutable global it reads — contains an operation K1 excludes can never be, whichever path a particular
call would take. A context that needs such a call evaluated reports that operation and where it is
written. What aborts the program (`unreachable`, `assert`, a guaranteed check) is not such an operation: it
stops an evaluation only where it is reached (K1).

A body that did not check - a function's, a global's initializer, a default - is never evaluated, and neither is
anything reading it: an assert (S18c), a condition (B9c, S8b) or a global (K2) that reads a global whose initializer
had an error, or a default that had one, decides nothing, so the error already said is the only one - never a second,
computed from what stands in for the value that does not exist.

**K2.** An **immutable global** whose initializer can be evaluated at compile time is: its value is
part of the program as data, and nothing runs at startup to set it. Where the initializer cannot be, the
global is set at startup (B5a) exactly as before - evaluation is attempted, never required, here - so
whether it succeeds changes nothing a program can observe (one whose evaluation reaches what aborts the program would
abort it at startup, and is a compile-time error instead, K1), except that such a global is also available
wherever a compile-time value is needed (only a value holding no reference is available that way; see K2b
for one that does).

**K2c.** A global's own initializer may build an instance whose destructor does something: what it builds
lands in the program's own scope, which never closes (O1b), so that destructor would never run in the
program either. Anything built inside a function it calls — including a constructor's own fields — is still
refused, since that function's scopes close.

**K2b.** K2 reaches a global holding an **array** or a **reference** too: what it points at is written out
as data beside it, so a table computed by a loop, a linked structure built by constructors, or a tree of enums
holding each other by reference (T17d), costs nothing at startup - a reference in an enum's payload is written as the
address of its referent's data. Two references to one instance remain one instance - within one global, and across
all of a module's globals (`B Node& = A` is `A`'s instance, a slice of a global's array is that very storage) - and a
structure referring to itself is written as such. Data a writable reference reaches is written out writable; only
what nothing can write is read-only. A global whose value reaches an instance another module's global holds, or one
held by a global of its own module that is set at startup, is set at startup too, reading that instance as it is
there. The data lives as long as the program (O1b).

**K3 (`comptime e`).** `comptime-expr ::= "comptime" expr` asks for `expr`'s value **while compiling**: it is computed
by the evaluation K1 states and is the program's constant data, written out as K2 writes a global's value - no code
computing it is part of the program, so `comptime table(64)` in a loop costs a read of constant data each turn. It is
written where it is used and asks nothing of the functions it calls (no colouring, K1a). `comptime` takes the whole
expression after it, as `try` does (E24): up to the expression's end, a list's `,` or a `catch`; `comptime f() + 1` is
`comptime (f() + 1)`. What it may read is what a global's initializer may - globals, functions, constants, types - and,
of the code it is written in, the type variables and constant lengths of the instance it is checked for (G16a, G29), a
fixed local (S8c) and the names of an enclosing `comptime for` (K3a): it is computed once per instance and per copy,
each its own constant. A local or parameter otherwise is a compile-time error naming it. Its type is `expr`'s; a value
of an array type is the constant data itself - a read-only reference to it, as an array literal of constants is
(T25d) - and text a `String`. Where the evaluation cannot give a value - an operation K1 refuses, the budget run out,
an abort or an error no clause handles (as K1's "required" case), or a value that cannot be written as data (one
reaching another module's storage or a startup-set global's, K2b, or holding a destructor-bearing instance) - it is a
compile-time error at the `comptime` saying why; never a value computed at run time instead. On a global's whole
initializer (`Table := comptime build()`), the global is baked as K2 bakes it or that is the error: it is never set at
startup.

**K3a (`comptime for`).** `comptime for x in e { }` (and `comptime for i, x in e`) is **unrolled while compiling**: `e`,
a `range` (S9b) or an array - text included, a `Vec`'s `View()` - read as a `comptime`'s value is (K3), gives its
elements by K1's evaluation, which must be integers of at most 64 bits, `Bool` or `Char`; the body is checked once per
element, in order, with `x` a **constant** of the element's type and `i` its position (an `I64`) - so in each copy `x`
decides an `if`, a conditional, a `match` or an `assert` as reflection's names do (G35), gives array lengths (T7c),
and a `comptime` in the body is computed per copy. `break` leaves the whole walk and `continue` the copy, as in
reflection's unrolled walks (G33). A walk computed while compiling has nothing to fail at run time: `comptime for x in
try e` is a compile-time error. One unrolling into more than 4096 copies is a compile-time error naming the plain
`for`; so are elements of another type (naming the walk over positions, `comptime for i in range xs.Len()`), a source
reading a local, and one the evaluator cannot compute (saying why). A walk's elements are computed after the program
around it has checked, and the program checked again with them (as B9c's decisions are), so a source reading an
enclosing walk's name is computed per copy of that walk.

**K2a.** A **parameter's default value** (D8a) that is not a literal must be evaluable at compile time;
one that is not is a compile-time error naming the operation that prevents it.

