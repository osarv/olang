# olang prove: what Eldprov holds it to

`prove.eldprov` states what SPEC B30 asks of the mode. To check it, copy it and a program `import prove "compiler/prove"`
whose `main` calls `prove.Mode` to the repository root and run `olang prove` there.
29 Dec 2026: `never loads code` PROVED, `is memory safe` and `finishes` UNKNOWN (index tests in std's text functions, a
copy of list items), none DISPROVED. Nothing is said of files or the network: the program it starts may use both.
