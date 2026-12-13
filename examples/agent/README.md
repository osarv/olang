# agent examples

Short, idiomatic olang programs for the things models usually get wrong: declarations and references, `for`, Map
(`Put`/`Get`/`Update`, no `m[k] = v`), enums and `match`, errors (`?`, `try`, `catch`, `!`), text, ownership, traits,
generics, tasks and std use. Each file is a self-contained module with `test` blocks that pass; copy a pattern and adapt it.

Run them all (not part of any automatic workflow):

```
olang test examples/agent/*.olang
```

Files are numbered by topic: 01-05 basics, 06-07 Map, 08-10 enums, errors and structs, 11-19 tasks, generics, traits,
closures, text, 20-26 std (json, files, csv, queues, regex, mutex, channels), 27-38 ownership, numbers and patterns,
39-49 more std, 50-52 small programs. The file header comment says what each shows.
