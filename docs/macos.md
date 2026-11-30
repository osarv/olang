# macOS (B12g)

olang builds programs for macOS on Apple Silicon: every Mac with an M1, M2, M3, M4 or later processor, macOS 11 and up.
Intel Macs are not a target.

    olang build -target aarch64-apple-darwin -output hello hello.olang

On a Mac the target is also `native`, so `olang build hello.olang`, `olang hello.olang` (scripting mode) and `olang
test` work as on Linux.

## What it needs

- **clang 19 or 20** (clang 18 cannot compile BF16 on aarch64) and **LLVM's Mach-O linker** `ld64.lld`. On a Mac:
  `brew install llvm@19 lld@19`, then `OLANG_CLANG=$(brew --prefix llvm@19)/bin/clang` and lld's `bin` on `PATH`.
  On Linux: `apt-get install clang-19 lld-19`, `OLANG_CLANG=clang-19`.
- **A macOS SDK**: the headers and libSystem's stub. On a Mac it is Xcode's or the Command Line Tools'
  (`xcode-select --install`), found through `xcrun --show-sdk-path`. `OLANG_SYSROOT` names another.

From Linux, without Apple's SDK, one can be assembled from zig's bundled macOS libc headers (MIT):

    curl -sSL https://ziglang.org/download/0.14.1/zig-x86_64-linux-0.14.1.tar.xz | tar xJ
    z=zig-x86_64-linux-0.14.1/lib/libc; sdk=$HOME/macsdk
    mkdir -p $sdk/usr/lib && cp -r $z/include/any-macos-any $sdk/usr/include
    cp $z/darwin/libSystem.tbd $sdk/usr/lib/
    cp .github/macos/libffi.tbd $sdk/usr/lib/ && cp .github/macos/SDKSettings.json $sdk/
    export OLANG_SYSROOT=$sdk

It holds the C library only: a program that imports an Apple framework's headers needs the real SDK.

## How it works

- Compiled by clang for `arm64-apple-macosx11.0.0` with `-isysroot` the SDK, linked by `ld64.lld` against libSystem,
  dynamically; `build -library` makes a `.dylib` exporting the `export fn`s.
- The runtime is the aarch64 one, transformed by `runtime.Darwin` (compiler/runtime.olang): glibc's spellings and
  numbers become Darwin's (`__stderrp`, `_setjmp`, errno, sysconf and signal numbers, sigaction's layout, mmap flags), and
  `std/runtime/darwin.ll` adds the shims. Locks, conditions and read-write locks are a word each, zero when ready, over
  the kernel's `__ulock_wait`/`__ulock_wake`; std's `pthread.h` on macOS is the runtime's own
  (`std/runtime/macos/pthread.h`), so no lock is set up or torn down and none holds memory.
- C imports are translated from the SDK's headers with blocks off; Darwin's leading `_` on symbols is dropped.
- std: `net` uses BSD's sockaddr and constants (`SO_NOSIGPIPE` per socket, `FD_CLOEXEC` set after accept);
  `os.Executable` is `_NSGetExecutablePath`; an anonymous memory file is an unlinked `mkstemp`.

## Not on macOS

`-profile`, `-sanitize`'s signal reports (both read the signal context's Linux layout) and `explain -asm`'s listing.

## The check

`.github/workflows/macos.yml` builds olang on Linux, cross-builds the compiler for macOS with the assembled SDK, and on
GitHub's macos-14 runner (Apple M1) runs the compiler: builds and runs a program, runs the tests and std's tests, and
builds the compiler again with itself.
