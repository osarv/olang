# Building for macOS

olang builds native macOS programs for Apple silicon (M1 and every later Apple chip: one architecture, arm64), with
clang, LLVM's Mach-O linker and Apple's C library, libSystem - from Linux as well as on a Mac. SPEC B12g is the rule;
this page says how to use it.

## What you need

| What | Where olang looks | Used for |
|---|---|---|
| clang 19 or newer, with lld | `OLANG_CLANG`, else the newest clang on `PATH` (B12d) | every build: clang 18 cannot generate AArch64's BF16 code (B12a) |
| a macOS SDK | `OLANG_SYSROOT`, else `xcrun --show-sdk-path` on a Mac | the C headers every C import reads and `libSystem.tbd`, what a program links against |

On Debian or Ubuntu: `apt install clang-20 lld-20`. clang-20 finds its own `ld64.lld`.

**The SDK off a Mac.** Any directory holding `usr/include` (Apple's C headers) and `usr/lib/libSystem.tbd` (the
stubs a link resolves libSystem's symbols against) will do, with an `SDKSettings.json` naming its version. Xcode's own
SDK is licensed for Apple hardware only; the one the CI uses is the copy of Apple's open-source headers and the stubs
that Zig's release ships (MIT, the headers under Apple's own open-source terms):

```
curl -sSfL https://ziglang.org/download/0.14.1/zig-x86_64-linux-0.14.1.tar.xz | tar -xJ
mkdir -p macsdk/usr/lib
mv zig-x86_64-linux-0.14.1/lib/libc/include/any-macos-any macsdk/usr/include
cp zig-x86_64-linux-0.14.1/lib/libc/darwin/libSystem.tbd macsdk/usr/lib/
echo '{"Version":"15.1","CanonicalName":"macosx15.1","DefaultDeploymentTarget":"15.1","MaximumDeploymentTarget":"15.1.99"}' > macsdk/SDKSettings.json
export OLANG_SYSROOT=$PWD/macsdk
```

## Programs

```
olang build -target aarch64-macos hello.olang            # build/hello, a Mach-O arm64 program
olang build -target aarch64-macos -output app app.olang
```

`aarch64-macos`, `arm64-apple-macos`, `aarch64-apple-darwin` and the like (with a version after them or not) all name
the target, the triple `arm64-apple-macosx11.0.0`: a program runs on macOS 11 and later, the first that runs on Apple
silicon. With no `:CPU` after it the CPU is clang's default for it, the M1's (`apple-m1`); `aarch64-macos:apple-m4`
names a later one. `TargetOs` is `"macos"` and `TargetArch` `"aarch64"`, so a program says `if TargetOs == "macos"`
where it must do something its own way there.

A program is one file: its own code and the runtime, linked against `/usr/lib/libSystem.B.dylib` (every macOS has it)
and the frameworks and libraries its `extern link` blocks name. The linker signs it ad hoc, which is what Apple silicon
needs to run anything; a program handed to other people is signed with a Developer ID and notarized as any Mac
program is, with Apple's tools on a Mac.

A Mac cannot be emulated here, so `olang test` and `olang run` for macOS need a way to run what they built:
`OLANG_EMULATOR` names a command run with the program's path and its arguments - on a Mac, nothing is needed once the
compiler itself runs there. `make macos-build` uses that to keep the binaries instead of running them (below).

## The runtime on macOS

The runtime is the aarch64 one with its macOS part (`std/runtime/macos.ll`, `compiler/runtime.olang`'s `Macos`):

- errno is libSystem's `__error()`, the standard streams `__stdinp`, `__stdoutp` and `__stderrp`;
- the numbers and layouts that are glibc's in the runtime - sysconf's names, mmap's flags, `struct sigaction`,
  `stack_t`, RLIMIT_AS, the error classes' errno values - are translated to libSystem's; memory given back
  (MADV_DONTNEED on Linux) is mapped afresh, so it reads as zero as there;
- locks: libSystem refuses a mutex, condition variable or read-write lock that is all zero bytes, which glibc takes
  as a new one and which std's locks (std/sync, std/chan, std/cancel) and the runtime's own are. Every call taking or
  waiting on one goes through the runtime (the build renames it in every object), which gives a lock still all zero the
  signature `PTHREAD_*_INITIALIZER` holds - one compare-and-swap - before libSystem's own call;
- storage is reclaimed as on every target: by the same scopes and early freeing, with no collector and no reference
  counting.

## What std has there, and what not yet

- std/os: processes, files, directories and memory files (an unlinked temporary file: macOS has no `memfd_create`);
  `Executable` is `_NSGetExecutablePath`'s path, resolved. A wait with a deadline or a cancel token asks after the
  program in naps doubling from 50 microseconds, as on Windows (no pidfd there).
- std/net: BSD's socket numbers and `sockaddr` layout (a length byte before the family); sockets are made close-on-exec
  and with SO_NOSIGPIPE, which Linux gets from flags macOS has not.
- Not yet: std/tls (it is OpenSSL's on Linux, and macOS ships none - Apple's TLS is Network.framework's), std/ffi (no
  libffi in the SDK: the dynamic call finds nothing, as on Windows), `-library`, `profile`, the race detector.

## Testing

`make macos-build` builds the tests `make cross` runs (but std/ffi and std/tls) for macOS into `build/macos/FILE/`, one directory a
file, without running them: each is a test binary ending with 0 (every test passed), 1 (one failed) or 3. CI
(`.github/workflows/macos.yml`) does that on Linux, builds the compiler itself for macOS too, and on GitHub's macOS
runner (Apple silicon) runs every binary and has the Mac compiler build and run a program. It runs when started by
hand or when `.github/macos/run` changes, and reports what failed in the run's summary.
