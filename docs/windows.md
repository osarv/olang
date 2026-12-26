# Building for Windows

olang builds native Windows programs for 64-bit x86 from Linux, with clang, LLVM's linker and mingw-w64's C runtime -
desktop programs included, calling Win32 directly with no C of your own. SPEC B12f is the rule; this page says how to
use it.

## What you need

| What | Package (Debian, Ubuntu) | Used for |
|---|---|---|
| clang 18 or newer, with lld | `clang`, `lld` | every build (the same clang as for Linux, B12d) |
| mingw-w64 | `mingw-w64` | the C runtime's headers and import libraries (`/usr/x86_64-w64-mingw32`) |
| Wine (tests only) | `wine64` | `olang test` and `olang run` for Windows, here |
| a virtual X display (the example only) | `xvfb` | `make windows-example` runs the desktop program's check under it |

`OLANG_SYSROOT` names a mingw-w64 installed somewhere clang does not look; `OLANG_EMULATOR` another way of running a
Windows program than Wine.

## Programs

```
olang build -target x86_64-windows hello.olang          # build/hello.exe
olang build -target x86_64-windows -output app.exe app.olang
olang run -target x86_64-windows hello.olang            # built, then run under Wine
olang test -target x86_64-windows tests.olang
```

`x86_64-windows`, `x86_64-windows-gnu`, `x86_64-w64-windows-gnu` and `x86_64-w64-mingw32` all name the target, and
`:CPU` after it names a CPU as for any target (`x86_64-windows:x86-64-v3`). `TargetOs` is `"windows"`, so a program
says `if TargetOs == "windows"` where it must do something its own way there - in a function, or at the top level around
imports and declarations (B9).

A program is one `.exe`: its own code, the runtime and the C runtime's static parts linked into it, and the system's
DLLs - `msvcrt.dll`, `kernel32.dll`, `ws2_32.dll`, and the libraries its `extern link` blocks name (`user32`, `gdi32`,
`opengl32`, ...) - imported. Nothing else needs installing on the machine it runs on. Under Wine, run it with
`wine64 build/hello.exe` (or `olang run`), which the tests do with `WINEDEBUG=-all` so Wine's own notes stay out of
what the program writes.

## Calling Windows

Win32 is reached as any C library is (§11): functions declared in an `extern link "user32" { ... }` block (the import
library the link takes), handles as `U64`, structures as olang structs laid out as the headers lay them out (a struct
holding an export fn's C entry for a window procedure, X13a). Calls use the Win64 convention: a structure of 1, 2, 4 or 8
bytes goes as an integer, any other by a pointer to a copy. C imports (`import x "windows.h"` and the like) read
mingw-w64's headers, on which C's `long` is 32 bits (`I32`), as Windows has it.

examples/windows is a whole desktop program: a window and its message loop, OpenGL through a WGL context, and the
clipboard ([its README](../examples/windows/README.md)). `make windows-example` builds it and runs its check under Wine.

## The standard library on Windows

- The prelude, `io`, `os` (files, directories, the environment, `Run`, `Exec`, `Process`), `time`, `sync`, `chan`,
  `cancel` and the rest of std that is plain olang work as on Linux.
- `os` starts programs with CreateProcess, each argument quoted as Windows programs take their command line apart; a
  program named without a path is found as Windows finds it (PATH, `.exe` added). A program with no console of its own (a GUI
  program) starts a console program with CREATE_NO_WINDOW: the child keeps its streams and no window shows, since
  Windows Terminal would show one for a console made otherwise, and closing it would end the program. `os.Run` runs a command through
  `cmd.exe` (C's `system`) and gives the command's exit code. `os.ExecInPlace` runs the program and ends this one with
  its status: Windows never puts another program in a process's place. `os.ReadLink` fails with `Failed`. A temporary
  directory (`os.MkTemp`) is made in `TMPDIR`, else `TEMP` or `TMP`.
- `time.LocalOffset` reads Windows' own time zone (`TZ` as Windows reads it, not the POSIX zone names).
- `net` is Winsock's (ws2_32): the same API, its calls declared in net itself (mingw-w64's `winsock2.h` brings the
  whole of `windows.h`). A SOCKET is held in the I32 a descriptor is elsewhere (Windows keeps a handle's value within
  32 bits). Winsock is started (WSAStartup) for each socket and lookup - it counts its callers, and the process's end
  gives it back. `Readable` is WSAPoll; Winsock's error codes are read into the same `net.Error`s. A listener does not
  set SO_REUSEADDR, which on Windows lets a second socket take the port; Windows lets an address be listened at again
  without it. `zmtp` works over it unchanged.
- `tls` is Schannel, Windows' own TLS (secur32 and crypt32): nothing to install or ship beside the program. The
  server's chain is built by crypt32 from what it sent and checked by the SSL policy - a trusted root, the dates, the
  usage and the host's name; with `ca` named, the chain must end at one of that file's certificates and Windows' roots do
  not count, as OpenSSL's file does on Linux. A pin is compared with std/sha256's digest of the certificate. The session
  runs over a duplicate of the TCP socket (WSADuplicateSocket), and the destructor sends a close_notify. SSPI's
  structures are built as bytes, their pointers the addresses of arrays tls holds (memcpy hands back its first
  argument's address, X22).
- Not on Windows yet: `prop` (it runs each property in a forked process), `ffi` (no libffi for Windows here). A program
  importing them does not build for Windows.

## The runtime on Windows

The runtime (std/runtime/runtime.ll) is the x86-64 one with a Windows part (std/runtime/windows.ll) standing in for
what it asked of glibc:

- memory is reserved and committed with VirtualAlloc (Windows has no lazily committed mapping, so the slot range is
  reserved and each slot committed only as far as its chunk reaches, the rest of a free slot decommitted);
- threads are CreateThread's, and pthread's mutexes, condition variables and read-write locks are SRW locks and
  condition variables - each one word, a read-write lock one more for the thread that writes, zero when ready. A C import of `pthread.h` in a Windows build reads the runtime's
  own header (std/runtime/windows/pthread.h), which declares exactly these. Readers share a read-write lock, and a
  thread that asks for one it is writing to is answered EDEADLK, as on Linux, where an SRW lock would wait for ever;
- the clocks are the system time (precise) and the performance counter; `nanosleep` sleeps whole milliseconds;
- the standard streams are in binary mode from the start (no `\r` added, no end at a 0x1A byte), and files `os` opens
  are opened in binary mode;
- a crash runs `os.OnCrash`'s message from the filter for an exception nothing handles;
- every function has its unwind table (`.pdata`), so a crash dump, a debugger, or a program's own handler
  (`RtlVirtualUnwind`, tests/winunwind.olang) reads the whole stack of a crash;
- a test's recovery point is msvcrt's `_setjmp` with no frame, so a failed check jumps back restoring registers alone,
  as on Linux;
- LLVM's conversions to and from `F16` and `BF16` are the runtime's own (mingw-w64's libgcc passes the 16-bit value
  otherwise than clang does), and floats are printed and read by mingw-w64's C99 functions, so `$x` and `F64.Parse`
  give what they give on Linux;
- `errno`'s numbers are msvcrt's, read into the same classes `os.Error` names.

## Tests

`make windows-build` builds the same tests for Windows without running them (mingw-w64 alone, no Wine); the cross
check (`.github/workflows/cross.yml`) runs it, and `make macos-build`, on every pull request that changes the
compiler, std or the tests.
`make windows-compiler` compiles every module of the compiler that a program may embed (Eldprov's analyzer reads
programs with them) for Windows, one object each, not linked; cross.yml runs it too. `WINDOWS_COMPILER_SKIP` leaves out
the command line's own modules, which have no Windows form yet: the driver (`olang.olang`, `setrlimit`), the prompt and
its line editor (`termios`), notebook cells, notebook files and the Jupyter kernel (`fork`, `memfd`) and the profiler
(`fork`). In `compiler/session.olang` Windows has no fork: `ChildOutput` and `InChild` run their work in the process
itself, `Fork` gives -1, `Readable` peeks at pipes (`PeekNamedPipe`) and counts anything else as readable, and `Reap`
and `KillAndReap` use the runtime's process wait and kill; the language server makes no checking worker there.
`make windows-test` builds the corpus's, std's and the prelude's tests for Windows and runs them under Wine (it says it
skipped where Wine or mingw-w64 is missing). `WINDOWS_SKIP` leaves out what has no Windows form: std/os's own tests (they
run `sh`, `printf` and the like, and open `/dev/ptmx`), std/time's (POSIX zone names), `prop` and `ffi` (above), tests/canon (`linux/gpio.h`), tests/pty (`pty.h`) and tests/cimport (mingw-w64's `snprintf` is an inline
function of a variable number of arguments, which no C import reaches). `CHECKS_TARGET=x86_64-windows olang test
checks/checks.olang` builds the checks' cases for Windows and runs the run cases under Wine; `WindowsSkip` there
names the eight that reach glibc's own, `/proc` or C's printf family. std/tls's test runs the host's `openssl` (a
certificate made, `s_server` serving it) through Wine's `start /unix`, from a script that writes its status: Wine
neither waits for a program of the host's nor passes its status back.

`-sanitize`, `-race` and `-profile` are not built for Windows yet.

`build -library` is not built for Windows: a DLL's exports are not given yet.
