; olang's runtime: the LLVM IR a program links once, as an object of its own (compiler/DESIGN.md section 1.10) - the
; arena allocator and its chunk pool (O2, O8b), regions (docs/memory.md 3.4), the worker cache behind spawn and join (P1e), the
; checks' failure paths and the test unwinding (S18, P1d), text rendering (E11a, E11c), and what std reaches through
; "extern fn": the process, the file system and processes (X6), a call on a stack of its own and crash messages (S1,
; S2). Three parts beside it: san.ll, the scope sanitizer (B2f), compiled into the same object under -s; prof.ll, the
; sampling profiler (B20), compiled into it in a build olang profile makes; and dyncall.ll, the dynamic call over libffi
; (S3), an object of its own linked only into a program declaring it.
;
; The compiler reads these files when it builds - found as std is, under OLANG_STD or <compiler>/../std - and fills
; in two things before clang compiles them (compiler/runtime.olang):
;   @@NAME@@         a fact about the target's C library, the size of a structure or where a field of it is (STAT_BYTES,
;                    JMP_BUF_BYTES, ...) - the row for the target's architecture, the host's checked against its headers;
;   ; @if COND       the lines up to "; @else" or "; @end" are kept only where COND holds, and those after "; @else"
;   ; @else          only where it does not. COND is "san" (a -s build) or an architecture ("x86_64", "aarch64"),
;   ; @end           or either after "!". Not nested.
;   ; @prof LINE     LINE, kept only in a build olang profile makes (B20) - a comment in every other build
;   ; @bench LINE    LINE, kept only in a benchmark build, "olang test -bench" (B19b) - a comment in every other build
; Each function is then given the build's attributes - the target's CPU and features, and sanitize_thread under -r -
; as each function the compiler generates is (B12, P7). The constants the kernel and the C library define alike on
; every architecture here - errno values, signal numbers, the S_IF* kinds, mmap's, sigaction's and sigaltstack's flags,
; sysconf's names - are written as numbers, named in a comment beside them and checked against the compiler's own
; headers (compiler/runtime.olang).
;
; Every definition here exists once in a program; a module's code reaches it through declarations the compiler derives
; from this text, so a name defined here is a declaration in every module, and an "extern fn" naming one refers to it
; (X7). Under LTO - every build but -d and -r - the allocator still inlines into the code calling it.
;
; What follows first: a check the language guarantees failing, and the error return trace. A failed check either longjmps back
; to a test harness's recovery point (when @__olang_jmp_target is set) or hard-aborts (outside a test, where it is
; always null).
; P9: the target is thread_local, so it is null on every task thread and a failing assert there aborts rather than
; longjmping. A recovery point belongs to the stack that set it up, and a longjmp from a task would restore the
; SPAWNER's stack pointer onto the task's thread while the spawner itself is still parked in pthread_join on that very
; stack - two threads on one stack, which happened to appear to work. There is nowhere on a task thread to recover to
; (P6) - unlike an error, which a task hands to its join as a value (P4b), a failed check is a jump, and a jump has to
; land on the stack it was set up on.

declare i32 @printf(ptr, ...)
declare i32 @fputs(ptr, ptr)
declare i32 @fprintf(ptr, ptr, ...)
declare i32 @fflush(ptr)
declare i32 @snprintf(ptr, i64, ptr, ...)
declare double @strtod(ptr, ptr)
declare i64 @strtol(ptr, ptr, i32)
declare void @abort() noreturn
declare void @exit(i32) noreturn
declare void @_exit(i32) noreturn
declare ptr @malloc(i64)
declare ptr @aligned_alloc(i64, i64)
declare void @free(ptr)
declare ptr @realloc(ptr, i64)
declare ptr @mmap(ptr, i64, i32, i32, i32, i64)
declare i32 @munmap(ptr, i64)
declare void @llvm.memset.p0.i64(ptr, i8, i64, i1)
declare i64 @read(i32, ptr, i64)
declare i64 @syscall(i64, ...)
declare i64 @llvm.ctlz.i64(i64, i1)
declare i128 @llvm.cttz.i128(i128, i1)
; O8b: the chunk pool's budget, 256MB or an eighth of the machine's memory where that is less
declare i64 @sysconf(i32)
declare double @llvm.arithmetic.fence.f64(double)
; X8: the exact functions of the C math library, as LLVM's intrinsics (cgExternFuncCall)
declare double @llvm.sqrt.f64(double)
declare float @llvm.sqrt.f32(float)
declare double @llvm.fma.f64(double, double, double)
declare float @llvm.fma.f32(float, float, float)
declare double @llvm.floor.f64(double)
declare float @llvm.floor.f32(float)
declare double @llvm.ceil.f64(double)
declare float @llvm.ceil.f32(float)
declare double @llvm.trunc.f64(double)
declare float @llvm.trunc.f32(float)
declare double @llvm.round.f64(double)
declare float @llvm.round.f32(float)
declare double @llvm.roundeven.f64(double)
declare float @llvm.roundeven.f32(float)
declare double @llvm.fabs.f64(double)
declare float @llvm.fabs.f32(float)
declare double @llvm.copysign.f64(double, double)
declare float @llvm.copysign.f32(float, float)
declare i32 @pthread_create(ptr, ptr, ptr, ptr)
declare i32 @pthread_detach(i64)
declare i32 @pthread_key_create(ptr, ptr)
declare i32 @pthread_setspecific(i64, ptr)
; no pthread_mutex_init/pthread_cond_init here on purpose: a program may declare either as an
; "extern fn" of its own (chan.olang does, with an i64 attr argument where this would want a
; ptr), and two declares of one symbol with different signatures is invalid IR. The worker's pair
; is zeroed instead, which IS the initialized state - glibc's PTHREAD_MUTEX_INITIALIZER and
; PTHREAD_COND_INITIALIZER are both all-zero. The same glibc dependency chan.olang already carries.
; The four below are declared identically by any extern that names them, so they never clash.
declare i32 @pthread_mutex_lock(ptr)
declare i32 @pthread_mutex_unlock(ptr)
declare i32 @pthread_rwlock_rdlock(ptr)
declare i32 @pthread_rwlock_wrlock(ptr)
declare i32 @pthread_rwlock_unlock(ptr)
declare i32 @pthread_cond_wait(ptr, ptr)
declare i32 @pthread_cond_broadcast(ptr)
declare i32 @setjmp(ptr) returns_twice
@stderr = external global ptr
@stdout = external global ptr
declare i64 @fwrite(ptr, i64, i64, ptr)
declare i32 @fputc(i32, ptr)
declare void @longjmp(ptr, i32) noreturn

; initialexec, not the default general-dynamic: LLVM's default lowers every access to a
; "call __tls_get_addr@PLT", which put a PLT call in the middle of the allocator's hot loop. The
; initial-exec model is a direct %fs-relative load instead, and costs nothing here because these
; are only ever linked into an executable, never dlopen'd.
@__olang_jmp_target = thread_local(initialexec) global ptr null
; S18b/P1d: the chain of scopes currently open on THIS thread, innermost first, spanning frames.
; thread_local for the same reason the jump target is - a scope belongs to one thread.
@__olang_unwind_top = thread_local(initialexec) global ptr null
; where that chain stood when the running test's setjmp was taken, so a longjmp knows how far to
; unwind. Only ever set on a test thread, since that is the only thread a longjmp happens on (P6).
@__olang_unwind_mark = thread_local(initialexec) global ptr null
; each check names what actually failed - they all used to print "assertion failed", including the
; two that are not assertions. NUL-terminated, which the old one was not: it was exactly 17 bytes
; for 16 characters plus a newline, so fputs/printf read past the end of the array looking for one.
@__olang_msg_oom = unnamed_addr constant [15 x i8] c"out of memory\0A\00"
@__olang_msg_high = unnamed_addr constant [57 x i8] c"memory mapped above 2^48, which a weak word cannot name\0A\00"
@__olang_msg_spawn = unnamed_addr constant [22 x i8] c"could not start task\0A\00"
@__olang_msg_stack = unnamed_addr constant [42 x i8] c"could not start a thread with that stack\0A\00"

; S18d: the error return trace, kept in test builds and -d builds only - each place the error being returned went, its
; raise first: an "error" statement or a check failing under "checked" raises it (the trace starts again), each "try"
; that passes it on adds its place, and a clause that takes it clears the trace. The last 32 places are kept, as
; pointers to constant "FILE:LINE: what\n" lines; nothing is recorded on the success path.
@__olang_ert = thread_local(initialexec) global [32 x ptr] zeroinitializer
@__olang_ert_n = thread_local(initialexec) global i64 0
; S16: the error that ended the running test, "Type.WORD", for the harness's FAIL line (null for any other failure)
@__olang_fail_error = thread_local(initialexec) global ptr null
@__olang_ert_dropped = unnamed_addr constant [32 x i8] c"(%lld earlier places not kept)\0A\00"

define void @__olang_ert_raise(ptr %site) {
entry:
  store i64 0, ptr @__olang_ert_n
  call void @__olang_ert_pass(ptr %site)
  ret void
}

define void @__olang_ert_pass(ptr %site) {
entry:
  %n = load i64, ptr @__olang_ert_n
  %i = and i64 %n, 31
  %p = getelementptr [32 x ptr], ptr @__olang_ert, i64 0, i64 %i
  store ptr %site, ptr %p
  %n1 = add i64 %n, 1
  store i64 %n1, ptr @__olang_ert_n
  ret void
}

define void @__olang_ert_clear() {
entry:
  store i64 0, ptr @__olang_ert_n
  ret void
}

; the trace, oldest first, to the stream given
define void @__olang_ert_print(ptr %stream) {
entry:
  %n = load i64, ptr @__olang_ert_n
  %over = icmp ugt i64 %n, 32
  br i1 %over, label %drop, label %start
drop:
  %d = sub i64 %n, 32
  call i32 (ptr, ptr, ...) @fprintf(ptr %stream, ptr @__olang_ert_dropped, i64 %d)
  br label %start
start:
  %from = phi i64 [ 0, %entry ], [ %d, %drop ]
  br label %loop
loop:
  %i = phi i64 [ %from, %start ], [ %i1, %body ]
  %more = icmp ult i64 %i, %n
  br i1 %more, label %body, label %done
body:
  %k = and i64 %i, 31
  %p = getelementptr [32 x ptr], ptr @__olang_ert, i64 0, i64 %k
  %line = load ptr, ptr %p
  call i32 @fputs(ptr %line, ptr %stream)
  %i1 = add i64 %i, 1
  br label %loop
done:
  store i64 0, ptr @__olang_ert_n
  ret void
}

; E35: a "!" took an error - its message ("FILE:LINE: Type.WORD\n"), then the trace that led there, then the end a failed
; check makes
define void @__olang_bang_failed(ptr %msg) cold noreturn {
entry:
  %stream = call ptr @__olang_check_stream()
  call i32 @fputs(ptr %msg, ptr %stream)
  call void @__olang_ert_print(ptr %stream)
  call void @__olang_check_end_with(i32 1)
  unreachable
}

; D17, E35, T19b: in a build that keeps no trace, the hint that a -debug build says where an error came from (a false
; requirement's condition is the payload of its ArgumentError.Invalid, said with the error)
@__olang_msg_debughint = unnamed_addr constant [47 x i8] c"(build with -debug to see where it came from)\0A\00"

define void @__olang_debug_hint(ptr %stream) {
entry:
  call i32 @fputs(ptr @__olang_msg_debughint, ptr %stream)
  ret void
}

; E35 in a build that keeps no trace: the "!"'s message, then the hint
define void @__olang_bang_failed_plain(ptr %msg) cold noreturn {
entry:
  %stream = call ptr @__olang_check_stream()
  call i32 @fputs(ptr %msg, ptr %stream)
  call void @__olang_debug_hint(ptr %stream)
  call void @__olang_check_end_with(i32 1)
  unreachable
}

; S16: an error left a test body - the test fails, its FAIL line naming the error ("Type.WORD") and the trace following
define void @__olang_test_error(ptr %name) cold noreturn {
entry:
  store ptr %name, ptr @__olang_fail_error
  call void @__olang_check_end_with(i32 1)
  unreachable
}

; T19b: "!"'s message where the error carries a payload, rendered at run time: where, the text, then as
; __olang_bang_failed (traced) or __olang_bang_failed_plain does
define void @__olang_bang_failed_text(ptr %where, { i64, ptr } %text, i1 %traced) cold noreturn {
entry:
  %stream = call ptr @__olang_check_stream()
  call i32 @fputs(ptr %where, ptr %stream)
  %len = extractvalue { i64, ptr } %text, 0
  %data = extractvalue { i64, ptr } %text, 1
  call i64 @fwrite(ptr %data, i64 1, i64 %len, ptr %stream)
  call i32 @fputc(i32 10, ptr %stream)
  br i1 %traced, label %trace, label %plain
trace:
  call void @__olang_ert_print(ptr %stream)
  br label %done
plain:
  call void @__olang_debug_hint(ptr %stream)
  br label %done
done:
  call void @__olang_check_end_with(i32 1)
  unreachable
}

; B5, T19b: an error carrying a payload escapes main: "unhandled error: TEXT", where it came from (or the hint), status 1
@__olang_msg_unhandled = unnamed_addr constant [18 x i8] c"unhandled error: \00"
define void @__olang_unhandled_text({ i64, ptr } %text, i1 %traced) cold noreturn {
entry:
  %stream = load ptr, ptr @stderr
  call i32 @fputs(ptr @__olang_msg_unhandled, ptr %stream)
  %len = extractvalue { i64, ptr } %text, 0
  %data = extractvalue { i64, ptr } %text, 1
  call i64 @fwrite(ptr %data, i64 1, i64 %len, ptr %stream)
  call i32 @fputc(i32 10, ptr %stream)
  br i1 %traced, label %trace, label %plain
trace:
  call void @__olang_ert_print(ptr %stream)
  br label %done
plain:
  call void @__olang_debug_hint(ptr %stream)
  br label %done
done:
  call void @exit(i32 1)
  unreachable
}

; T19b: S16's FAIL line naming an error that carries a payload, rendered at run time - kept as C text for the harness
define void @__olang_test_error_text({ i64, ptr } %text) cold noreturn {
entry:
  %len = extractvalue { i64, ptr } %text, 0
  %data = extractvalue { i64, ptr } %text, 1
  %n = add i64 %len, 1
  %c = call ptr @malloc(i64 %n)
  call void @llvm.memcpy.p0.p0.i64(ptr %c, ptr %data, i64 %len, i1 false)
  %end = getelementptr i8, ptr %c, i64 %len
  store i8 0, ptr %end
  call void @__olang_test_error(ptr %c)
  unreachable
}

; S16: the harness's FAIL line for a test an error ended: "FAIL - name: Type.WORD", then the trace; else "FAIL - name"
@__olang_fail_fmt = unnamed_addr constant [11 x i8] c"FAIL - %s\0A\00"
@__olang_fail_err_fmt = unnamed_addr constant [15 x i8] c"FAIL - %s: %s\0A\00"
define void @__olang_test_failed(ptr %desc) {
entry:
  %e = load ptr, ptr @__olang_fail_error
  %none = icmp eq ptr %e, null
  br i1 %none, label %plain, label %witherr
plain:
  call i32 (ptr, ...) @printf(ptr @__olang_fail_fmt, ptr %desc)
  call void @__olang_ert_clear()
  ret void
witherr:
  call i32 (ptr, ...) @printf(ptr @__olang_fail_err_fmt, ptr %desc, ptr %e)
  store ptr null, ptr @__olang_fail_error
  %out = load ptr, ptr @stdout
  call void @__olang_ert_print(ptr %out)
  ret void
}

; a runtime check the language guarantees has failed: a failed assert, an out-of-range slice bound,
; an array length out of range. Distinct from os.Exit, which is the program's own orderly decision -
; this one aborts, so it leaves a core dump and skips atexit, which is what you want for a broken
; invariant. Under a test it is recoverable, exactly as S18 says.
define void @__olang_check_failed(ptr %msg) cold noreturn {
entry:
  %stream = call ptr @__olang_check_stream()
  call i32 @fputs(ptr %msg, ptr %stream)
  call void @__olang_check_end()
  unreachable
}

; S18a: "assert cond, message" - its location's prefix, then the program's own text and a line end
define void @__olang_check_failed_text(ptr %where, { i64, ptr } %text) cold noreturn {
entry:
  %stream = call ptr @__olang_check_stream()
  call i32 @fputs(ptr %where, ptr %stream)
  %len = extractvalue { i64, ptr } %text, 0
  %data = extractvalue { i64, ptr } %text, 1
  call i64 @fwrite(ptr %data, i64 1, i64 %len, ptr %stream)
  call i32 @fputc(i32 10, ptr %stream)
  call void @__olang_check_end()
  unreachable
}

; where a failed check says what failed: stderr outside a test - not printf: stdout is block-buffered whenever
; it is not a terminal, so abort() discarded the message exactly when the output was being captured, and the
; unhandled-error path writes there too - and stdout inside one, beside the "FAIL - " line the harness prints
define ptr @__olang_check_stream() {
entry:
  %tgt = load ptr, ptr @__olang_jmp_target
  %isnull = icmp eq ptr %tgt, null
  %errs = load ptr, ptr @stderr
  %outs = load ptr, ptr @stdout
  %stream = select i1 %isnull, ptr %errs, ptr %outs
  ret ptr %stream
}

; a failed check, or an error a "!" took, ends here: status 2 for a bug (a failed assert, unreachable, a null reached
; - a broken promise), 1 for an error ending the program (E35), as one escaping main does (S18, the user's call)
define void @__olang_check_end() cold noreturn {
entry:
  call void @__olang_check_end_with(i32 2)
  unreachable
}

define void @__olang_check_end_with(i32 %status) cold noreturn {
entry:
  %tgt = load ptr, ptr @__olang_jmp_target
  %isnull = icmp eq ptr %tgt, null
  br i1 %isnull, label %hard, label %soft
hard:
; @prof call void @__olang_prof_stop()
  call void @__olang_failure_end(i32 %status)
  unreachable
soft:
  ; S18b/P1d: unwind BEFORE the jump, not after. A close emitted at the landing block is provably a
  ; no-op on the only CFG edge LLVM can see into it (the one from before the setjmp, where the
  ; scopes are still zeroed), so it gets deleted at -O3 - correct reasoning about a CFG that lies,
  ; since longjmp's edge is not modelled. Here the frames are all still live and the chain is real.
  %mk = load ptr, ptr @__olang_unwind_mark
  call void @__olang_unwind_to(ptr %mk)
  call void @longjmp(ptr %tgt, i32 1)
  unreachable
}

; S18, E35: the program ended by a failure, outside a test - after its message and trace were written - with status
; (2 a bug, 1 an error a "!" took), os.OnCrash's message said first as it is for a crash. Not abort(): no SIGABRT
; and no core dump (the user's call: "there is gonna be a lot of failing with ! whilst developing" - a core of a
; process that reserved a terabyte of address space, piped to a crash collector, hung the terminal). With OLANG_CORE=1
; in the environment (read once, at startup) it aborts as before, the core there for a debugger; and a debugger can
; break here. stdio is not flushed, as abort() did not flush it: _exit, not exit - no atexit, no destructors
@__olang_core = global i64 0
define void @__olang_failure_end(i32 %status) cold noreturn noinline {
entry:
  %core = load i64, ptr @__olang_core
  %dump = icmp ne i64 %core, 0
  br i1 %dump, label %abort, label %quiet
abort:
  call void @abort()
  unreachable
quiet:
  call void @__olang_crash_say()
  call void @_exit(i32 %status)
  unreachable
}

; OLANG_CORE=1 read once, as the program starts - by the first thread made known (__olang_thread_init), main's or a
; library's start: a failure then aborts, leaving a core (__olang_failure_end)
@__olang_core_name = unnamed_addr constant [11 x i8] c"OLANG_CORE\00"
define void @__olang_core_init() cold noinline {
entry:
  %v = call ptr @getenv(ptr @__olang_core_name)
  %none = icmp eq ptr %v, null
  br i1 %none, label %done, label %read
read:
  %c = load i8, ptr %v
  %one = icmp eq i8 %c, 49
  %w = zext i1 %one to i64
  store i64 %w, ptr @__olang_core
  br label %done
done:
  ret void
}

; P1c: "spawn" guarantees the call runs, so a thread the OS declines to create is a broken
; guarantee, not a condition to report - and pthread_create's result used to be discarded
; entirely. The thread-id slot is pre-zeroed, so a failure left 0 there, the work silently never
; happened, and __olang_join_tasks then handed 0 to pthread_join, which dereferences it. Running
; the call inline instead would look like graceful degradation and is not: two tasks that talk to
; each other through a channel deadlock the moment one of them runs to completion before the other
; starts. The cost is one compare per spawn, against ~51us to create the thread.
; T13d (genrefs 4.2): a weak word holds the generation it saw in a reference's top 16 bits, so every chunk lies
; below 2^48 - user space on x86-64 and AArch64 without a high hint, which the runtime never gives: checked here, once
; per chunk on its slow path, a machine where it fails not being one olang targets
define void @__olang_alloc_check(ptr %p) {
entry:
  %ok = icmp ne ptr %p, null
  br i1 %ok, label %low, label %bad
bad:
  call void @__olang_check_failed(ptr @__olang_msg_oom)
  br label %done
low:
  %pi = ptrtoint ptr %p to i64
  %top = lshr i64 %pi, 48
  %fits = icmp eq i64 %top, 0
  br i1 %fits, label %done, label %high
high:
  call void @__olang_check_failed(ptr @__olang_msg_high)
  br label %done
done:
  ret void
}

; ---- generational instances (T13d, T2d; docs/genrefs.md 4.1, 4.2) ----
;
; An instance of a generational type has one word before it: its generation in bits 0-15 (1 when made, 0 for
; constant data), and in bits 16-17 the count of the owning places holding it, saturating at 3 - pinned, which nothing
; changes after. A weak place holds a weak word: the reference, the generation it saw in bits 48-63. The count is
; updated with relaxed atomics, so that ThreadSanitizer sees no race on a word no program reads (4.6): on x86-64 and
; AArch64 they are plain loads and stores

; the count of the instance p (null: none) changed by by - more owning places (by >= 1) or one fewer (-1), kept within
; 0 to 3, a pinned one left as it is
define void @__olang_gen_count(ptr %p, i64 %by) alwaysinline {
entry:
  %none = icmp eq ptr %p, null
  br i1 %none, label %done, label %go
go:
  %h = getelementptr i8, ptr %p, i64 -8
  %w = load atomic i64, ptr %h monotonic, align 8
  %c0 = lshr i64 %w, 16
  %c = and i64 %c0, 3
  %pinned = icmp eq i64 %c, 3
  br i1 %pinned, label %done, label %update
update:
  %n0 = add i64 %c, %by
  %neg = icmp slt i64 %n0, 0
  %n1 = select i1 %neg, i64 0, i64 %n0
  %big = icmp ugt i64 %n1, 3
  %n2 = select i1 %big, i64 3, i64 %n1
  %clear = and i64 %w, -196609
  %n3 = shl i64 %n2, 16
  %w2 = or i64 %clear, %n3
  store atomic i64 %w2, ptr %h monotonic, align 8
  br label %done
done:
  ret void
}

; what a weak place's word w names: the instance where its generation is the one w saw and some owning place holds it,
; else null (genrefs 4.2: one load, two compares and a select)
define ptr @__olang_weak_read(ptr %w) alwaysinline {
entry:
  %wi = ptrtoint ptr %w to i64
  %pi = and i64 %wi, 281474976710655
  %none = icmp eq i64 %pi, 0
  br i1 %none, label %null, label %go
go:
  %p = inttoptr i64 %pi to ptr
  %h = getelementptr i8, ptr %p, i64 -8
  %hw = load atomic i64, ptr %h monotonic, align 8
  %g = and i64 %hw, 65535
  %wg = lshr i64 %wi, 48
  %same = icmp eq i64 %g, %wg
  %held = and i64 %hw, 196608
  %some = icmp ne i64 %held, 0
  %ok = and i1 %same, %some
  %r = select i1 %ok, ptr %p, ptr null
  ret ptr %r
null:
  ret ptr null
}

; the word a weak place is given for the instance p: p with its generation in the top 16 bits, null as null
define ptr @__olang_weak_word(ptr %p) alwaysinline {
entry:
  %none = icmp eq ptr %p, null
  br i1 %none, label %null, label %go
go:
  %h = getelementptr i8, ptr %p, i64 -8
  %hw = load atomic i64, ptr %h monotonic, align 8
  %g = and i64 %hw, 65535
  %gs = shl i64 %g, 48
  %pi = ptrtoint ptr %p to i64
  %wi = or i64 %pi, %gs
  %r = inttoptr i64 %wi to ptr
  ret ptr %r
null:
  ret ptr null
}

define void @__olang_task_started(i32 %rc) {
entry:
  %ok = icmp eq i32 %rc, 0
  br i1 %ok, label %done, label %bad
bad:
  call void @__olang_check_failed(ptr @__olang_msg_spawn)
  br label %done
done:
  ret void
}


; the real backing for every scope (O2): a growable, chunked bump allocator. A chunk is a 64-byte header followed by
; cap bytes of data; a scope is a chunk-list head, lazily null until first use. Allocating only ever bumps a cursor or
; links on one more chunk - nothing is ever freed individually. Closing a scope gives its chunks to this thread's
; pool (O8b), where the next scope needing one takes it without asking the system again.
;
; The pool is a set of size classes, so any chunk big enough is found, not only the one on top. It used to be one
; list taken from its head: a closing scope gives its chunks back newest first, so a scope that took a large chunk and
; then a smaller one left the large one under the small one - the next call found the small one at the head, mapped
; another large one, and the old one was never taken again (a matrix product lost a B panel per call that way). A
; class holds chunks of one size, four classes per power of two from 4KB up (4096, 5120, 6144, 7168, 8192, 10240, ...),
; and a new chunk is made at its class's size, so every chunk of a class holds whatever the class is asked for. A
; request takes the newest chunk of the smallest non-empty class that holds it, up to two powers of two above its own
; - one count of trailing zeros, over a bit per class saying which are non-empty - and asks the system only when
; there is none. Further up is left for a request its size: a small one would pin a large chunk in a scope that may
; live long.
;
; What the pool keeps is bounded, per thread, by 256MB (an eighth of the machine's memory where that is less): a chunk given back beyond that
; returns the pool's least recently given back chunks to the system first (munmap, or free for one from
; aligned_alloc), or goes back itself when it alone is larger. So a phase that needed much memory gives it back once
; later ones do not use it, and a computation repeated in a loop takes the same chunks every time.
;
; A worker whose task has finished (P1e) keeps at most 1MB of its pool while it waits for the next: the rest goes, least
; recently given back first, into one pool every thread shares - shaped and bounded as a thread's own, behind a lock -
; which a thread looks in when its own has nothing that fits, before asking the system, taking up to 1MB of the size
; it found at once. (1MB, or a 64th of a pool's bound where that is less.) A parked worker's pool used to
; stay its own, up to the per-thread bound, reachable by nothing but the next task to run on it: four tasks of 200MB
; left 783MB with their parked workers, and the main thread mapped new memory for the same work. The shared pool's lock
; is taken only on that slow path, and only when a relaxed atomic read says the shared pool holds something; nothing
; on the paths every allocation and every scope's close take is shared or atomic.
; next, used, cap, the length of the pages it spans when mapped or in a slot (0 for one from aligned_alloc), whether it
; is fresh from the system and zero above "used" (bit 0, __olang_scope_alloc_zeroed) and whether a region holds it
; (bit 1, set by __olang_region_alloc as it first bumps the chunk, before anything in it is handed out; every take
; writes the word anew), its class (-1 a region's first block, -2 a slab's header, below), then a word that is the pool's prev while the chunk is pooled (a class is a circular list
; through next and prev) and its OWNER while a scope holds it - the scope, part (P2) or region (O8d) whose list holds
; it, written where a scope takes it - and the stamp ordering pooled chunks by when they were given back. A chunk is in
; exactly one of a scope's list, the pool, the quarantine (-s) or a slab, so the two uses of the word never meet. 64
; bytes, so the data area after it is 64-aligned like the chunk itself (O8a)
%olang.chunk = type { ptr, i64, i64, i64, i64, i64, ptr, i64 }

; O29: the scope of storage found from its address alone, where no call knows it while compiling - nothing is stored
; per object. At the first chunk a program makes, one large range of address space is reserved (1TB, halved until the
; system grants it, down to 4GB: MAP_NORESERVE, or, where the system refuses that - strict overcommit - PROT_NONE with
; each slot made writable as it is first carved) and carved into SLOTS of 128KB (G), each G-aligned. Every chunk of a
; class below 128KB is placed at the start of a slot of its own - the pages it never touches cost address space only -
; so p & ~(G - 1) is the header of the chunk p is in, and that header's owner names its scope. Windows charges what is
; committed, so there a slot is committed only as far as its chunk reaches (windows.ll, the four __olang_slot_ functions
; below __olang_slot_take's). A slot given back to
; the system is madvise(MADV_DONTNEED)d and kept on a list for the next chunk, never unmapped. A larger chunk (a class
; from 128KB up) is mapped as before and entered in the LARGE TABLE, a sorted array of (start, end) behind a lock, as is
; a chunk taken from aligned_alloc where slots run out; a region's first blocks are carved from SLABS - a slot holding
; blocks of one size at a fixed stride, its header's class -2 and cap the stride - so a block's header is found by
; division. Storage in no chunk - a stack, a global, constant data, C's memory - is found as the program's scope.
@__olang_slot_base = global i64 0
@__olang_slot_end = global i64 0
@__olang_slot_next = global i64 0
; whether the range was reserved PROT_NONE, each slot to be made writable as it is first carved; and whether the
; reservation was tried (once, under the lock)
@__olang_slot_rw = global i64 0
; M19d: set by a growth that could not lengthen its buffer where it lies (__olang_grow_in_place), and taken by the next
; chunk made: a mapped one then has address space reserved behind it, for the growths that follow
@__olang_grow_hint = thread_local(initialexec) global i64 0
; whether address space may be reserved at all: 0 not yet asked, 1 yes, 2 no - the process's address space is limited
; (RLIMIT_AS), where a reservation would take from what its allocations may have
@__olang_reserve_ok = global i64 0
declare i32 @getrlimit(i32, ptr)
@__olang_slot_tried = global i64 0
; the slots given back, linked through their first word
@__olang_slot_free = global ptr null
@__olang_slot_lock = global [40 x i8] zeroinitializer
; the large table: n entries of { start, end } sorted by start, room for cap
@__olang_large = global ptr null
@__olang_large_n = global i64 0
@__olang_large_cap = global i64 0
; a reader-writer lock: finds (every scope found at run time for large storage) read beside each other, adds and
; removes write
@__olang_large_lock = global [64 x i8] zeroinitializer, align 8
declare i32 @mprotect(ptr, i64, i32)
declare i32 @madvise(ptr, i64, i32)
declare void @llvm.memmove.p0.p0.i64(ptr, ptr, i64, i1)
; a pool of chunks (O8b): a list per class, by its newest chunk; bit k of the mask set when class k holds one; what
; the pool holds, in bytes of whole chunks; the bound on that - __olang_pool_measure's, read when the
; pool first reaches it, 0 until then; and a clock, one more for every chunk given to the pool, so a smaller stamp
; was given back earlier
%olang.pool = type { [128 x ptr], i128, i64, i64, i64 }
; a destructor registration: next, the instance, its destructor, and pprev - the field pointing at this node (the
; scope's list head, or the node before's next), kept by every push, pop and splice so that a node is unlinked in O(1)
; (C9b); a node registered for an instance in a region (O8d) is 40 bytes, its fifth field the next of the region's own
; (its chain, through the region's header)
%olang.dtornode = type { ptr, ptr, ptr, ptr, ptr }
; P1: one node per task, bump-allocated from the join block's own scope - which is exactly the
; lifetime the bookkeeping needs, since the join happens before that scope is reclaimed. An alloca
; would not do: a join block inside a loop would grow the stack by a node per task.
%olang.unwind = type { ptr, ptr, ptr }
; prev frame's node, this block's scope, its join head
%olang.task = type { ptr, i64, ptr, i64, ptr }
; next, done flag, merge list, error code (P4b: 0 when none)
; P1e: a cached worker thread. It owns the mutex/condvar it parks on, so waiting for one task
; never blocks another. glibc's PTHREAD_MUTEX_INITIALIZER is all-zero, which is what lets the
; free-list lock below be a plain zeroinitializer; a worker's own pair is explicitly init'd.
; state: 0 fresh, 1 has work, 2 finished and waiting to be handed more.
%olang.worker = type { ptr, ptr, ptr, i64, ptr, [40 x i8], [48 x i8] }
%olang.merge = type { ptr, ptr }
; P2: next, a task's stand-in to fold back at the join (null: none)
; head chunk, head dtor-list node, TAIL chunk (all null if unused), owner, parts, parent. The tail is tracked so a
; task's stand-in can be spliced into what it stands in for in O(1) (P2) - chunks are PREPENDED, so the tail is
; whichever chunk this scope allocated first, set once when the list goes from empty to non-empty and never
; touched again. The owner, parts and parent are P2's, for a scope another thread reaches through a closure:
;  owner - the thread that builds into this scope itself (@__olang_self's value there); null until the scope is
;          first reached from another thread, so it is its opener's; @__olang_global_scope for a part of the
;          program's scope; @__olang_fwd_chunk once a stand-in has been folded and forwards
;  parts - on a scope with no parent, the PARTS other threads build into it through, one per thread, each a
;          scope of its own linked here and closed with it; on a part, the next part
;  parent - what a stand-in stands in for, or the scope a part is part of; null on any other scope
;  kids - the regions made in this scope (O8d, docs/memory.md 3.4): closed with it, after its destructors, unless
;         released first; a list through each region's own header (%olang.region)
%olang.scope = type { ptr, ptr, ptr, ptr, ptr, ptr, ptr }
; a region (O8d): its scope, its inner scope (what is built there), prev and next among its parent's kids, its parent,
; its destructors' chain, its owner (the parent where that is no region), its flag - bit 0 set for a PART region, one
; made for an array a value holds by value (a Vec's buffer, a Map's slots: O8f), which a growth releases and an owner's
; release reads as part of the region holding it (__olang_region_home), its count above it (M19d); 2 for one made in a
; slot scope, which a slot's let-go releases (__olang_slot_release) - and its MAKER, the home of the thread that made
; it (%olang.home), where its storage goes back when another thread releases it
%olang.region = type { %olang.scope, %olang.scope, ptr, ptr, ptr, ptr, ptr, i64, ptr }
; O8f, P2: a thread's HOME - the storage of its regions released on another thread comes back to it here, a list of
; chunks (a region's first block among them) linked through their next words, pushed onto by any thread (a lock-free
; push, __olang_home_give) and taken whole by the thread whose home it is as its own pool runs short (an exchange,
; __olang_home_drain). A joined task's results are handed to its spawner at the join's wait (__olang_kids_move): a
; region a task made is then released on the spawner's thread, and what it took from the worker's pool goes back there,
; so a loop of joins keeping its tasks' results settles rather than the spawner's lists growing while the workers ask
; for more. The second word links a retired worker's home into the homes a new worker takes (__olang_homes_free): a
; home is never freed, since another thread may still give back to it; a worker taking one takes what was given since
%olang.home = type { ptr, ptr }
@__olang_main_home = global %olang.home zeroinitializer
@__olang_home = thread_local(initialexec) global ptr @__olang_main_home
@__olang_homes_free = global ptr null
; P1: a thread's pool is thread_local, so two threads never take from or give to the same one. A scope belongs to
; exactly one thread, and so do the chunks it takes and gives back, which is what makes a per-thread pool
; correct rather than merely faster
@__olang_pool = thread_local(initialexec) global %olang.pool zeroinitializer
; one 4KB chunk kept beside the classes, outside their bookkeeping: what a block scope allocating a little on
; every pass of a loop takes and gives back, each time
@__olang_pool_spare = thread_local(initialexec) global ptr null
; O8b/P1e: the pool every thread shares - what a worker gives up as its task finishes, which any thread takes from
; before it asks the system for more. Guarded by its lock, and bounded as a thread's own is; holds is its byte
; count where a thread may read it without the lock (atomically, relaxed), so that one finding it empty takes no
; lock at all - a program that never spawns never takes it
@__olang_shared_pool = global %olang.pool zeroinitializer
@__olang_shared_lock = global [40 x i8] zeroinitializer
@__olang_shared_holds = global i64 0
; P2: a task's stand-in for a scope, once folded back at the join, FORWARDS to the scope it stood in for - a
; closure the task made, or was handed, may still hold it. Its head is this chunk, which has no room, so the
; allocation's fast path is the same as ever and fails on it, and the slow path finds the scope in its tail slot
@__olang_fwd_chunk = global %olang.chunk zeroinitializer
; P2b: what a stand-in made in its join's own scope (__olang_standin_in) holds in its parts word, which a stand-in never
; otherwise uses (a part list is a root's, and a stand-in has a parent): this marker while nothing holds it, then its
; keeper's address with the low bit set (__olang_scope_hold)
@__olang_standin_mark = global i64 0
; O1b: the program's own scope - what a global's initializer allocates into. Never closed, so what
; it holds lives as long as the program. Its owner word marks it, and every part of it, as the program's
@__olang_global_scope = global %olang.scope { ptr null, ptr null, ptr null, ptr @__olang_global_scope, ptr null, ptr null, ptr null }
; O1b/P2: the program's scope as this thread reaches it - the scope itself on the main thread, and on a worker a part
; of its own, made when the worker starts and kept for every task it runs (never closed, as the program's scope is
; not) - so no two threads ever bump one at once. A thread RunOnStack makes reaches it as its caller does
@__olang_prog_scope = thread_local(initialexec) global ptr @__olang_global_scope
; P2: who this thread is, to a scope's owner word - a number no other thread has had (an odd one, so never the
; address of anything), set as the thread starts; a thread RunOnStack makes is its caller, which waits for it.
; Not an address of the thread's own: a thread's storage is reused for the next one, which would then take a part
; made for the one before, or a stand-in it claimed, for its own
@__olang_self = thread_local(initialexec) global ptr null
@__olang_thread_next = global i64 1

; ---- reclaiming generational instances (T13d, O8e; docs/genrefs.md 2.3, 4.3-4.5) ----
;
; An instance no owning place holds and no reference in use reaches - as the compiler shows at the site calling
; __olang_gen_reclaim - is reclaimed: what its own owning places hold let go of (its type's drop function, which the
; compiler writes: each child's count taken down, a child no owning place holds any more reclaimed in turn, through a
; worklist - never recursion), its generation bumped so every weak word naming it reads null (a slot whose generation
; reaches 65,535 is retired: kept, never reused, until its scope closes - 4.3), and its slot put on its scope part's
; free list for its class (4.4): 16-byte classes up to 256 bytes, then 320, 384, 512, 768, 1,024, 1,536, 2,048, the
; header word included. The scope part is found from the slot's address (O29: its chunk's owner); its table of 23 lists
; is made in its own storage the first time it reclaims, named from the stamp word of its tail chunk - unused while a
; scope holds the chunk, and cleared where a chunk becomes a scope's tail (__olang_scope_alloc_slow). A slot's first word
; stays its generation; its first payload word links the list. Under -sanitize nothing is reused: the slot is
; quarantined - its payload written with a poison pattern - so a reference wrongly let through reads garbage, never a
; new instance (section 7)

; the worklist (pairs of an instance and its type's drop function), its count and room - this thread's; and whether
; this thread has put a slot on a free list, so that an allocation reads no table before (a program with tasks never
; reclaims, and its stand-ins' tails are spliced with no stamp cleared)
@__olang_gen_wl = thread_local(initialexec) global ptr null
@__olang_gen_wn = thread_local(initialexec) global i64 0
@__olang_gen_wc = thread_local(initialexec) global i64 0
@__olang_gen_reused = thread_local(initialexec) global i64 0

; storage for an instance of a generational type of class cls (csize bytes, the header word included) in scope, with its
; header written - generation kept from the slot's last instance, count 0 - and the instance's address (after the
; header) returned: a slot of the scope's free list for the class, else bumped
define ptr @__olang_gen_alloc(ptr %scope, i64 %cls, i64 %csize) alwaysinline {
entry:
; @if san
  br label %bump
; @else
  %any = load i64, ptr @__olang_gen_reused
  %some = icmp ne i64 %any, 0
  br i1 %some, label %look, label %bump
look:
  %head = load ptr, ptr %scope
  %nohead = icmp eq ptr %head, null
  %isreg = icmp eq ptr %head, @__olang_region_chunk
  %isfwd = icmp eq ptr %head, @__olang_fwd_chunk
  %odd0 = or i1 %nohead, %isreg
  %odd = or i1 %odd0, %isfwd
  br i1 %odd, label %bump, label %table
table:
  %tailp = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  %tail = load ptr, ptr %tailp
  %tabp = getelementptr %olang.chunk, ptr %tail, i32 0, i32 7
  %tabi = load i64, ptr %tabp
  %notab = icmp eq i64 %tabi, 0
  br i1 %notab, label %bump, label %list
list:
  %tab = inttoptr i64 %tabi to ptr
  %lp = getelementptr ptr, ptr %tab, i64 %cls
  %x = load ptr, ptr %lp
  %empty = icmp eq ptr %x, null
  br i1 %empty, label %bump, label %pop
pop:
  %next = load ptr, ptr %x
  store ptr %next, ptr %lp
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load i64, ptr %hp
  %g = and i64 %hw, 65535
  store i64 %g, ptr %hp
  ret ptr %x
; @end
bump:
  %raw = call ptr @__olang_scope_alloc_a(ptr %scope, i64 %csize, i64 8)
  store i64 1, ptr %raw
  %p = getelementptr i8, ptr %raw, i64 8
  ret ptr %p
}

; the instance x (its type's drop function drop) put on the worklist where no owning place holds it (a count of 0 - not
; 3, pinned) and it is none of the n references in use at keep the reclaiming site compares it with
define void @__olang_gen_push(ptr %x, ptr %drop, ptr %keep, i64 %n) {
entry:
  %none = icmp eq ptr %x, null
  br i1 %none, label %done, label %go
go:
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load atomic i64, ptr %hp monotonic, align 8
  %c = and i64 %hw, 196608
  %held = icmp ne i64 %c, 0
  br i1 %held, label %done, label %scan
scan:
  %i = phi i64 [ 0, %go ], [ %i1, %next ]
  %more = icmp slt i64 %i, %n
  br i1 %more, label %cmp, label %add
cmp:
  %kp = getelementptr ptr, ptr %keep, i64 %i
  %k = load ptr, ptr %kp
  %same = icmp eq ptr %k, %x
  br i1 %same, label %done, label %next
next:
  %i1 = add i64 %i, 1
  br label %scan
add:
  %wn = load i64, ptr @__olang_gen_wn
  %wc = load i64, ptr @__olang_gen_wc
  %full = icmp eq i64 %wn, %wc
  br i1 %full, label %grow, label %put
grow:
  %wc2 = mul i64 %wc, 2
  %wc3 = add i64 %wc2, 64
  %bytes = mul i64 %wc3, 16
  %old = load ptr, ptr @__olang_gen_wl
  %new = call ptr @realloc(ptr %old, i64 %bytes)
  call void @__olang_alloc_check(ptr %new)
  store ptr %new, ptr @__olang_gen_wl
  store i64 %wc3, ptr @__olang_gen_wc
  br label %put
put:
  %wl = load ptr, ptr @__olang_gen_wl
  %ep = getelementptr { ptr, ptr }, ptr %wl, i64 %wn
  store ptr %x, ptr %ep
  %dp = getelementptr { ptr, ptr }, ptr %wl, i64 %wn, i32 1
  store ptr %drop, ptr %dp
  %wn1 = add i64 %wn, 1
  store i64 %wn1, ptr @__olang_gen_wn
  br label %done
done:
  ret void
}

; a drop function's step: the instance x one of whose owning places - in an instance being reclaimed - lets go of it:
; its count taken down, and where that leaves none, x put on the worklist (a count already 0 is a let-go no store
; recorded, which over-states nothing: left alone)
define void @__olang_gen_let(ptr %x, ptr %drop, ptr %keep, i64 %n) {
entry:
  %none = icmp eq ptr %x, null
  br i1 %none, label %done, label %go
go:
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load atomic i64, ptr %hp monotonic, align 8
  %c0 = lshr i64 %hw, 16
  %c = and i64 %c0, 3
  %skip0 = icmp eq i64 %c, 0
  %skip1 = icmp eq i64 %c, 3
  %skip = or i1 %skip0, %skip1
  br i1 %skip, label %done, label %down
down:
  %w2 = sub i64 %hw, 65536
  store atomic i64 %w2, ptr %hp monotonic, align 8
  %last = icmp eq i64 %c, 1
  br i1 %last, label %push, label %done
push:
  call void @__olang_gen_push(ptr %x, ptr %drop, ptr %keep, i64 %n)
  br label %done
done:
  ret void
}

; O8e: the instance p (non-null, of the generational type whose drop function is drop) reclaimed where no owning place
; holds it and it is none of the n references in use at keep - and what that lets go of in turn, through the worklist.
; The arrays they hold in place go back to their lists unless vn is -1; the vn views at vk in use at the site keep
; those they point into (round 5)
define void @__olang_gen_reclaim(ptr %p, ptr %drop, ptr %keep, i64 %n, ptr %vk, i64 %vn) noinline {
entry:
  store ptr %vk, ptr @__olang_gen_vk
  store i64 %vn, ptr @__olang_gen_vn
  call void @__olang_gen_push(ptr %p, ptr %drop, ptr %keep, i64 %n)
  br label %loop
loop:
  %wn = load i64, ptr @__olang_gen_wn
  %empty = icmp eq i64 %wn, 0
  br i1 %empty, label %done, label %pop
pop:
  %wn1 = sub i64 %wn, 1
  store i64 %wn1, ptr @__olang_gen_wn
  %wl = load ptr, ptr @__olang_gen_wl
  %ep = getelementptr { ptr, ptr }, ptr %wl, i64 %wn1
  %x = load ptr, ptr %ep
  %dp = getelementptr { ptr, ptr }, ptr %wl, i64 %wn1, i32 1
  %d = load ptr, ptr %dp
  ; its class, plus one (0: a slot never reused - over 2,048 bytes, or aligned past 8)
  %cls1 = call i64 %d(ptr %x, ptr %keep, i64 %n)
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load atomic i64, ptr %hp monotonic, align 8
  %g = and i64 %hw, 65535
  %old = icmp uge i64 %g, 65534
  %g1 = add i64 %g, 1
  %g2 = select i1 %old, i64 65535, i64 %g1
  store atomic i64 %g2, ptr %hp monotonic, align 8
  %noslot = icmp eq i64 %cls1, 0
  %keepit = or i1 %noslot, %old
  br i1 %keepit, label %loop, label %free
free:
  %cls = sub i64 %cls1, 1
  call void @__olang_gen_free(ptr %x, i64 %cls)
  br label %loop
done:
  store i64 -1, ptr @__olang_gen_vn
  ret void
}

; the slot of the reclaimed instance x, of class cls, on its scope part's free list - quarantined under -sanitize
define void @__olang_gen_free(ptr %x, i64 %cls) noinline {
entry:
; @if san
  %sz = call i64 @__olang_gen_class_size(i64 %cls)
  %pay = sub i64 %sz, 8
  call void @llvm.memset.p0.i64(ptr %x, i8 -37, i64 %pay, i1 false)
  ret void
; @else
  %c = call ptr @__olang_chunk_of(ptr %x)
  %noc = icmp eq ptr %c, null
  br i1 %noc, label %done, label %owner
owner:
  %op = getelementptr %olang.chunk, ptr %c, i32 0, i32 6
  %o = load ptr, ptr %op
  %noo = icmp eq ptr %o, null
  br i1 %noo, label %done, label %scope
scope:
  %head = load ptr, ptr %o
  %isreg = icmp eq ptr %head, @__olang_region_chunk
  %isfwd = icmp eq ptr %head, @__olang_fwd_chunk
  %odd = or i1 %isreg, %isfwd
  br i1 %odd, label %done, label %tail
tail:
  %tailp = getelementptr %olang.scope, ptr %o, i32 0, i32 2
  %t = load ptr, ptr %tailp
  %not = icmp eq ptr %t, null
  br i1 %not, label %done, label %table
table:
  %tabp = getelementptr %olang.chunk, ptr %t, i32 0, i32 7
  %tabi = load i64, ptr %tabp
  %notab = icmp eq i64 %tabi, 0
  br i1 %notab, label %make, label %have
make:
  %fresh = call ptr @__olang_scope_alloc_a(ptr %o, i64 184, i64 8)
  call void @llvm.memset.p0.i64(ptr %fresh, i8 0, i64 184, i1 false)
  %fi = ptrtoint ptr %fresh to i64
  store i64 %fi, ptr %tabp
  br label %have
have:
  %ti = phi i64 [ %tabi, %table ], [ %fi, %make ]
  %tab = inttoptr i64 %ti to ptr
  %lp = getelementptr ptr, ptr %tab, i64 %cls
  %first = load ptr, ptr %lp
  store ptr %first, ptr %x
  store ptr %x, ptr %lp
  store i64 1, ptr @__olang_gen_reused
  br label %done
done:
  ret void
; @end
}

; the bytes of class cls's slots (4.4)
define i64 @__olang_gen_class_size(i64 %cls) {
entry:
  %small = icmp ult i64 %cls, 16
  br i1 %small, label %s, label %b
s:
  %c1 = add i64 %cls, 1
  %sz = mul i64 %c1, 16
  ret i64 %sz
b:
  %k = sub i64 %cls, 16
  %p = getelementptr [7 x i64], ptr @__olang_gen_big, i64 0, i64 %k
  %v = load i64, ptr %p
  ret i64 %v
}
@__olang_gen_big = unnamed_addr constant [7 x i64] [i64 320, i64 384, i64 512, i64 768, i64 1024, i64 1536, i64 2048]

; ---- an instance's own arrays in slots (T13d, O8e; docs/genrefs.md 4.4, round 5) ----
;
; The run-time arrays a new instance of a generational type holds by value - a String key, a Vec's buffer - are made
; through a SLOT SCOPE: a scope record on the stack whose head is @__olang_slot_chunk (no room, so every allocation
; takes the slow path, which comes here) and whose tail names the scope the instance is built in. Each allocation of at
; most 2,032 bytes is a slot of that scope part's class lists (4.4) - the same lists an instance's slots are on - with
; its payload 16-aligned: where the slot's own payload is not, it starts 8 bytes on, and the word before it says so (bit
; 23). The word before the payload carries the class plus one in bits 24-31 (the slot's generation word where the
; payload is the slot's own: its generation and count untouched, so a stale weak word naming the instance the slot
; held reads null as ever). The first eight such allocations are recorded in the slot scope, and the instance keeps,
; for each array it holds in place, the one recorded for it (__olang_gen_mine): its "own" word, after its fields. When
; the instance is reclaimed, its type's drop function hands each array whose pointer is still its own word to
; __olang_gen_leaf - an array replaced since (a store, a Vec's growth) is not its own and is left - and the slot goes
; back on its list unless the reclaiming site said no (vn -1: a caller may hold a view of one across the call, the
; whole program's constant) or one of the views in use there (vk, compared while the program runs) points into it
@__olang_slot_chunk = global %olang.chunk zeroinitializer
%olang.slotscope = type { %olang.scope, i64, [8 x ptr] }
; the views in use at the reclaiming site running on this thread (their data pointers) and their count, -1 while no
; array may be put back
@__olang_gen_vk = thread_local(initialexec) global ptr null
@__olang_gen_vn = thread_local(initialexec) global i64 -1

; the class of a slot of n bytes (4.4), -1 past 2,048
define i64 @__olang_gen_class_of(i64 %n) {
entry:
  %small = icmp ule i64 %n, 256
  br i1 %small, label %s, label %b
s:
  %n15 = add i64 %n, 15
  %q = lshr i64 %n15, 4
  %c = sub i64 %q, 1
  ret i64 %c
b:
  %i = phi i64 [ 0, %entry ], [ %i1, %next ]
  %done = icmp eq i64 %i, 7
  br i1 %done, label %none, label %look
look:
  %p = getelementptr [7 x i64], ptr @__olang_gen_big, i64 0, i64 %i
  %v = load i64, ptr %p
  %fits = icmp ule i64 %n, %v
  br i1 %fits, label %found, label %next
next:
  %i1 = add i64 %i, 1
  br label %b
found:
  %c2 = add i64 %i, 16
  ret i64 %c2
none:
  ret i64 -1
}

; an allocation through the slot scope ss of rawsize bytes aligned to aln: a slot of the class it takes (16-aligned,
; enough for every element type - an array's size class of 32 or 64 is a vector load's preference, not a need), recorded
; in ss; past 2,032 bytes, the scope's own storage, unrecorded
define noalias ptr @__olang_gen_buf(ptr %ss, i64 %rawsize, i64 %aln) noinline {
entry:
  %tp = getelementptr %olang.scope, ptr %ss, i32 0, i32 2
  %real = load ptr, ptr %tp
  %up = add i64 %rawsize, 7
  %s8 = and i64 %up, -8
  %z = icmp eq i64 %s8, 0
  %size = select i1 %z, i64 8, i64 %s8
  %need = add i64 %size, 16
  %cls = call i64 @__olang_gen_class_of(i64 %need)
  %big = icmp slt i64 %cls, 0
  br i1 %big, label %plain, label %slot
plain:
  ; (a zero word before it, as constant data has: no slot's, so __olang_slot_release puts nothing back)
  %small = icmp ult i64 %aln, 8
  %pa = select i1 %small, i64 8, i64 %aln
  %ptot = add i64 %rawsize, %pa
  %praw = call ptr @__olang_scope_alloc_a(ptr %real, i64 %ptot, i64 %pa)
  %pp = getelementptr i8, ptr %praw, i64 %pa
  %pzw = getelementptr i8, ptr %pp, i64 -8
  store i64 0, ptr %pzw
  ret ptr %pp
slot:
  %csize = call i64 @__olang_gen_class_size(i64 %cls)
  %x = call ptr @__olang_gen_alloc(ptr %real, i64 %cls, i64 %csize)
  %xi = ptrtoint ptr %x to i64
  %mis = and i64 %xi, 15
  %pad = icmp ne i64 %mis, 0
  %c1 = add i64 %cls, 1
  %cb = shl i64 %c1, 24
  br i1 %pad, label %padded, label %own
own:
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load i64, ptr %hp
  %hw1 = or i64 %hw, %cb
  store i64 %hw1, ptr %hp
  br label %rec
padded:
  %pw = or i64 %cb, 8388608
  store i64 %pw, ptr %x
  %x16 = getelementptr i8, ptr %x, i64 8
  br label %rec
rec:
  %p = phi ptr [ %x, %own ], [ %x16, %padded ]
  %np = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 1
  %n = load i64, ptr %np
  %room = icmp ult i64 %n, 8
  br i1 %room, label %put, label %done
put:
  %ep = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 2, i64 %n
  store ptr %p, ptr %ep
  %n1 = add i64 %n, 1
  store i64 %n1, ptr %np
  br label %done
done:
  ret ptr %p
}

; O8f round 8: a slot scope's allocation reached in one call (__olang_held_alloc_a), not through a failed bump,
; __olang_scope_alloc_slow and __olang_gen_buf: the class of a size up to 256 bytes (header and padding room included)
; is arithmetic, the slot a pop from its scope part's free list or a bump (__olang_gen_alloc, inlined here), its header
; and its record written here; anything larger is __olang_gen_buf's. The same allocation as gen_buf makes, to the byte.
; Not inlined into modules: measured (docs/freeing.md 2.3), inlining it saved nothing over this one call and grew every
; held scope's allocation site
define noalias ptr @__olang_slot_alloc(ptr %ss, i64 %rawsize) noinline {
entry:
  %up = add i64 %rawsize, 7
  %s8 = and i64 %up, -8
  %z = icmp eq i64 %s8, 0
  %size = select i1 %z, i64 8, i64 %s8
  %need = add i64 %size, 16
  %small = icmp ule i64 %need, 256
  br i1 %small, label %fast, label %call
call:
  %big = call ptr @__olang_gen_buf(ptr %ss, i64 %rawsize, i64 8)
  ret ptr %big
fast:
  %n15 = add i64 %need, 15
  %q = lshr i64 %n15, 4
  %cls = sub i64 %q, 1
  %csize = shl i64 %q, 4
  %tp = getelementptr %olang.scope, ptr %ss, i32 0, i32 2
  %real = load ptr, ptr %tp
  %x = call ptr @__olang_gen_alloc(ptr %real, i64 %cls, i64 %csize)
  %xi = ptrtoint ptr %x to i64
  %mis = and i64 %xi, 15
  %pad = icmp ne i64 %mis, 0
  %cb = shl i64 %q, 24
  br i1 %pad, label %padded, label %own
own:
  %hp = getelementptr i8, ptr %x, i64 -8
  %hw = load i64, ptr %hp
  %hw1 = or i64 %hw, %cb
  store i64 %hw1, ptr %hp
  br label %rec
padded:
  %pw = or i64 %cb, 8388608
  store i64 %pw, ptr %x
  %x16 = getelementptr i8, ptr %x, i64 8
  br label %rec
rec:
  %p = phi ptr [ %x, %own ], [ %x16, %padded ]
  %np = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 1
  %n = load i64, ptr %np
  %room = icmp ult i64 %n, 8
  br i1 %room, label %put, label %done
put:
  %ep = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 2, i64 %n
  store ptr %p, ptr %ep
  %n1 = add i64 %n, 1
  store i64 %n1, ptr %np
  br label %done
done:
  ret ptr %p
}

; __olang_scope_alloc_a for a scope a function holds in a local (mir.ScopeRef.Held: a region, a part, a slot scope, a
; scope handed over): a slot scope's allocation one call (__olang_slot_alloc), any other the bump. Only such scopes test
; their head here, so no other allocation grows
define noalias ptr @__olang_held_alloc_a(ptr %scope, i64 %rawsize, i64 %aln) alwaysinline {
entry:
  %head = load ptr, ptr %scope, !tbaa !59
  %isslot = icmp eq ptr %head, @__olang_slot_chunk
  br i1 %isslot, label %slot, label %plain
slot:
  %s = call ptr @__olang_slot_alloc(ptr %scope, i64 %rawsize)
  ret ptr %s
plain:
  %p = call ptr @__olang_scope_alloc_a(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %p
}

; __olang_scope_alloc and __olang_scope_alloc_min in a held scope (__olang_held_alloc_a)
define noalias ptr @__olang_held_alloc(ptr %scope, i64 %rawsize) alwaysinline {
entry:
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  %a32 = icmp uge i64 %size8, 32
  %a64 = icmp uge i64 %size8, 64
  %alnA = select i1 %a32, i64 32, i64 8
  %aln = select i1 %a64, i64 64, i64 %alnA
  %p = call ptr @__olang_held_alloc_a(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %p
}

define noalias ptr @__olang_held_alloc_min(ptr %scope, i64 %rawsize, i64 %minaln) alwaysinline {
entry:
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  %a32 = icmp uge i64 %size8, 32
  %a64 = icmp uge i64 %size8, 64
  %alnA = select i1 %a32, i64 32, i64 8
  %alnB = select i1 %a64, i64 64, i64 %alnA
  %wider = icmp ugt i64 %minaln, %alnB
  %aln = select i1 %wider, i64 %minaln, i64 %alnB
  %p = call ptr @__olang_held_alloc_a(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %p
}

; p where the slot scope ss recorded it - an array made there, in a slot - else null
define ptr @__olang_gen_mine(ptr %ss, ptr %p) {
entry:
  %np = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 1
  %n = load i64, ptr %np
  %none = icmp eq ptr %p, null
  br i1 %none, label %no, label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ %i1, %next ]
  %more = icmp ult i64 %i, %n
  br i1 %more, label %cmp, label %no
cmp:
  %ep = getelementptr %olang.slotscope, ptr %ss, i32 0, i32 2, i64 %i
  %e = load ptr, ptr %ep
  %same = icmp eq ptr %e, %p
  br i1 %same, label %yes, label %next
next:
  %i1 = add i64 %i, 1
  br label %loop
yes:
  ret ptr %p
no:
  ret ptr null
}

; a drop function's step for an array its instance holds in place: its data pointer buf, and the instance's own word for
; it - the slot put back where they are one (and not null)
define void @__olang_gen_leaf(ptr %buf, ptr %own) {
entry:
  %none = icmp eq ptr %buf, null
  %other = icmp ne ptr %buf, %own
  %skip = or i1 %none, %other
  br i1 %skip, label %done, label %go
go:
  call void @__olang_gen_buffree(ptr %buf)
  br label %done
done:
  ret void
}

; the slot whose payload is buf put back on its list - unless the reclaiming site said no (vn -1) or a view in use there
; points into it
define void @__olang_gen_buffree(ptr %buf) noinline {
entry:
  %vn = load i64, ptr @__olang_gen_vn
  %no = icmp slt i64 %vn, 0
  br i1 %no, label %done, label %head
head:
  %hp = getelementptr i8, ptr %buf, i64 -8
  %hw = load i64, ptr %hp
  %c0 = lshr i64 %hw, 24
  %c1 = and i64 %c0, 255
  %unk = icmp eq i64 %c1, 0
  br i1 %unk, label %done, label %find
find:
  %cls = sub i64 %c1, 1
  %padb = and i64 %hw, 8388608
  %pad = icmp ne i64 %padb, 0
  %xp = getelementptr i8, ptr %buf, i64 -8
  %x = select i1 %pad, ptr %xp, ptr %buf
  %sz = call i64 @__olang_gen_class_size(i64 %cls)
  %xi = ptrtoint ptr %x to i64
  %lo = sub i64 %xi, 8
  %vk = load ptr, ptr @__olang_gen_vk
  br label %scan
scan:
  %i = phi i64 [ 0, %find ], [ %i1, %nextv ]
  %more = icmp slt i64 %i, %vn
  br i1 %more, label %cmp, label %free
cmp:
  %vp = getelementptr ptr, ptr %vk, i64 %i
  %v = load ptr, ptr %vp
  %vi = ptrtoint ptr %v to i64
  %off = sub i64 %vi, %lo
  %in = icmp ult i64 %off, %sz
  br i1 %in, label %done, label %nextv
nextv:
  %i1 = add i64 %i, 1
  br label %scan
free:
  call void @__olang_gen_free(ptr %x, i64 %cls)
  br label %done
done:
  ret void
}

; O8d: the text a sole text place let go of (built through a slot scope, mir.Rvalue.Slots) put back on its slot's class
; list - nothing for null, constant data or one past 2,032 bytes (a zero word before it). The early-free analysis proved
; nothing still uses it, so no view is compared. Nothing either for text in a region (O8f: a Vec of text copied with its
; buffer into a part region, whose release reclaims it; a slot built in a region): the word before such text names its
; region, no slot's class - read only once the chunk it is in is found to be no region's. Gap 19: text in a region made
; in a slot scope (its flag 2, __olang_region_make: a callee's returned local given a value of its own region where the
; result goes) is that region's one value, so the region is released with it
define void @__olang_slot_release(ptr %buf) noinline {
entry:
  %none = icmp eq ptr %buf, null
  br i1 %none, label %done, label %find
find:
  %c = call ptr @__olang_chunk_of(ptr %buf)
  %noc = icmp eq ptr %c, null
  br i1 %noc, label %done, label %owner
owner:
  %op = getelementptr %olang.chunk, ptr %c, i32 0, i32 6
  %o = load ptr, ptr %op
  %noo = icmp eq ptr %o, null
  br i1 %noo, label %done, label %kind
kind:
  %oh = load ptr, ptr %o
  %isreg = icmp eq ptr %oh, @__olang_region_chunk
  br i1 %isreg, label %region, label %notreg
region:
  %fp = getelementptr %olang.region, ptr %o, i32 0, i32 7
  %f = load i64, ptr %fp
  %slotmade = icmp eq i64 %f, 2
  br i1 %slotmade, label %drop, label %done
drop:
  tail call void @__olang_region_drop(ptr %o)
  br label %done
notreg:
  %isfwd = icmp eq ptr %oh, @__olang_fwd_chunk
  br i1 %isfwd, label %done, label %head
head:
  %hp = getelementptr i8, ptr %buf, i64 -8
  %hw = load i64, ptr %hp
  %c0 = lshr i64 %hw, 24
  %c1 = and i64 %c0, 255
  %unk = icmp eq i64 %c1, 0
  br i1 %unk, label %done, label %free
free:
  %cls = sub i64 %c1, 1
  %padb = and i64 %hw, 8388608
  %pad = icmp ne i64 %padb, 0
  %xp = getelementptr i8, ptr %buf, i64 -8
  %x = select i1 %pad, ptr %xp, ptr %buf
  call void @__olang_gen_free(ptr %x, i64 %cls)
  br label %done
done:
  ret void
}

; an empty chunk whose data holds at least size bytes, when the spare will not do (__olang_scope_alloc takes that
; itself): the newest chunk of the smallest class in this thread's pool that holds size bytes, no more than eight
; classes (two powers of two) above the request's own, else the same from the shared pool, else a new one of its
; class's size - mapped from 128KB up, where glibc's malloc itself turns to mmap, and taken from aligned_alloc
; below. Never inlined, so __olang_scope_alloc stays small enough to inline wherever a scope allocates
define ptr @__olang_new_chunk(i64 %size) noinline {
entry:
  ; -s: a size no chunk can have, read out of storage a closed scope gave back - the length of an array whose
  ; descriptor holds the poison (__olang_san_poison) - is said to be that, where "out of memory" would mislead
; @if san
  call void @__olang_san_check_size(i64 %size)
; @end
  %hint = load i64, ptr @__olang_grow_hint
  store i64 0, ptr @__olang_grow_hint
  %small = icmp ule i64 %size, 4096
  br i1 %small, label %search, label %sized
  ; the class of a size s above 4KB: with e the top bit of s - 1 and q the two bits below it plus 4 (4 to 7),
  ; the class is 4(e - 11) + q - 7 and holds (q + 1) 2^(e - 2) bytes. 4096 itself is class 0; nothing smaller is
  ; made. The last class takes every size beyond it, which is why a chunk taken is still measured
sized:
  %x = sub i64 %size, 1
  %lz = call i64 @llvm.ctlz.i64(i64 %x, i1 true)
  %e = sub i64 63, %lz
  %sh = sub i64 %e, 2
  %q = lshr i64 %x, %sh
  %e4 = shl i64 %e, 2
  %c0 = add i64 %e4, %q
  %c1 = sub i64 %c0, 51
  %q1 = add i64 %q, 1
  %csz = shl i64 %q1, %sh
  %past = icmp ugt i64 %c1, 127
  %c = select i1 %past, i64 127, i64 %c1
  br label %search
search:
  %class = phi i64 [ 0, %entry ], [ %c, %sized ]
  %classsize = phi i64 [ 4096, %entry ], [ %csz, %sized ]
  %own = call ptr @__olang_pool_take(ptr @__olang_pool, i64 %class, i64 %size)
  %hasown = icmp ne ptr %own, null
  br i1 %hasown, label %take, label %returned
  ; O8f: what other threads gave back to this thread's home (its regions they released), taken into its pool first
returned:
  %gotback = call i1 @__olang_home_drain()
  br i1 %gotback, label %retake, label %shared
retake:
  %own.r = call ptr @__olang_pool_take(ptr @__olang_pool, i64 %class, i64 %size)
  %hasown.r = icmp ne ptr %own.r, null
  br i1 %hasown.r, label %take, label %shared
  ; the shared pool, locked only when it holds something: read without the lock, a stale answer costs at most a
  ; chunk made that could have been taken, or a lock taken for nothing
shared:
  %held = load atomic i64, ptr @__olang_shared_holds monotonic, align 8
  %anyheld = icmp ne i64 %held, 0
  br i1 %anyheld, label %lock, label %make
lock:
  call i32 @pthread_mutex_lock(ptr @__olang_shared_lock)
  %shared.c = call ptr @__olang_pool_take(ptr @__olang_shared_pool, i64 %class, i64 %size)
  %hasshared = icmp ne ptr %shared.c, null
  br i1 %hasshared, label %refill, label %unlock
refill:
  call void @__olang_shared_refill(ptr %shared.c)
  br label %unlock
unlock:
  call void @__olang_shared_publish()
  call i32 @pthread_mutex_unlock(ptr @__olang_shared_lock)
  br i1 %hasshared, label %take, label %make
take:
  %c.p = phi ptr [ %own, %search ], [ %own.r, %retake ], [ %shared.c, %unlock ]
  %usedptr.p = getelementptr %olang.chunk, ptr %c.p, i32 0, i32 1
  store i64 0, ptr %usedptr.p
  ; it has been used: what it holds is whatever its last scope left there
  %freshptr.p = getelementptr %olang.chunk, ptr %c.p, i32 0, i32 4
  store i64 0, ptr %freshptr.p
  ret ptr %c.p
make:
  %hdrsize = ptrtoint ptr getelementptr (%olang.chunk, ptr null, i32 1) to i64
  %total0 = add i64 %hdrsize, %classsize
  ; O29: a class below 128KB at the start of a slot of its own (zero: carved fresh, or given back with MADV_DONTNEED)
  %huge = icmp uge i64 %classsize, 131072
  br i1 %huge, label %other, label %inslot
inslot:
  %slot = call ptr @__olang_slot_take()
  %noslot = icmp eq ptr %slot, null
  br i1 %noslot, label %other, label %slotted
slotted:
  %st1 = add i64 %total0, 4095
  %stotal = and i64 %st1, -4096
  %committed = call i1 @__olang_slot_commit(ptr %slot, i64 %stotal)
  br i1 %committed, label %got, label %other
  ; D13c: a mapped chunk comes zeroed, which __olang_scope_alloc_zeroed relies on to skip clearing it again
  ; -s: every chunk is mapped, whatever its size, so that a closed scope's can be protected while it is quarantined
  ; (__olang_san_quarantine) - and one the system will not map is taken from aligned_alloc after all, poisoned only
other:
; @if !san
  br i1 %huge, label %map, label %heap
; @else
  br label %map
; @end
map:
  %mt1 = add i64 %total0, 4095
  %mtotal = and i64 %mt1, -4096
; @if !san
  ; M19d: for a buffer a growth makes, address space for 16 times the chunk reserved behind it (PROT_NONE, MAP_PRIVATE |
  ; MAP_ANONYMOUS | MAP_NORESERVE: no memory, no commit charge), its first mtotal bytes opened - so that the buffer, the
  ; last thing in the chunk, grows where it lies (__olang_grow_in_place) as a realloc moves no page; plainly mapped
  ; for anything else, where the address space is limited, and where the system will not reserve it
  %hinted = icmp ne i64 %hint, 0
  br i1 %hinted, label %mayreserve, label %plainmap
mayreserve:
  %rok = call i1 @__olang_reserve_allowed()
  br i1 %rok, label %reserve, label %plainmap
reserve:
  %rtotal = shl i64 %mtotal, 4
  %r = call ptr @mmap(ptr null, i64 %rtotal, i32 0, i32 16418, i32 -1, i64 0)
  %rfailed = icmp eq ptr %r, inttoptr (i64 -1 to ptr)
  br i1 %rfailed, label %plainmap, label %open
open:
  %po = call i32 @mprotect(ptr %r, i64 %mtotal, i32 3)
  %opened = icmp eq i32 %po, 0
  br i1 %opened, label %got, label %unreserve
unreserve:
  %ur = call i32 @munmap(ptr %r, i64 %rtotal)
  br label %plainmap
plainmap:
; @end
  ; PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS (Linux)
  %m = call ptr @mmap(ptr null, i64 %mtotal, i32 3, i32 34, i32 -1, i64 0)
  %mfailed = icmp eq ptr %m, inttoptr (i64 -1 to ptr)
  %mchunk = select i1 %mfailed, ptr null, ptr %m
; @if !san
  br label %got
; @else
  br i1 %mfailed, label %heap, label %got
; @end
heap:
  ; aligned_alloc requires a size that is a multiple of the alignment
  %total1 = add i64 %total0, 63
  %htotal = and i64 %total1, -64
  %h = call ptr @aligned_alloc(i64 64, i64 %htotal)
  br label %got
got:
; @if !san
  %new = phi ptr [ %mchunk, %plainmap ], [ %h, %heap ], [ %slot, %slotted ], [ %r, %open ]
  %total = phi i64 [ %mtotal, %plainmap ], [ %htotal, %heap ], [ %stotal, %slotted ], [ %mtotal, %open ]
  %maplen = phi i64 [ %mtotal, %plainmap ], [ 0, %heap ], [ %stotal, %slotted ], [ %rtotal, %open ]
  %zeroed = phi i64 [ 1, %plainmap ], [ 0, %heap ], [ 1, %slotted ], [ 1, %open ]
  %inslotted = phi i1 [ false, %plainmap ], [ false, %heap ], [ true, %slotted ], [ false, %open ]
; @else
  %new = phi ptr [ %mchunk, %map ], [ %h, %heap ], [ %slot, %slotted ]
  %total = phi i64 [ %mtotal, %map ], [ %htotal, %heap ], [ %stotal, %slotted ]
  %maplen = phi i64 [ %mtotal, %map ], [ 0, %heap ], [ %stotal, %slotted ]
  %zeroed = phi i64 [ 1, %map ], [ 0, %heap ], [ 1, %slotted ]
  %inslotted = phi i1 [ false, %map ], [ false, %heap ], [ true, %slotted ]
; @end
  ; the allocator declining is a broken guarantee, as a thread that will not start is (P1c): reported, never
  ; written through - a null chunk used to be filled in as though it were one
  call void @__olang_alloc_check(ptr %new)
  ; O29: a chunk in no slot is found through the large table - all of its mapping, the part reserved behind it too
  br i1 %inslotted, label %head, label %table
table:
  %mapped = icmp ne i64 %maplen, 0
  %entered = select i1 %mapped, i64 %maplen, i64 %total
  call void @__olang_large_add(ptr %new, i64 %entered)
  br label %head
head:
  %usedptr.n = getelementptr %olang.chunk, ptr %new, i32 0, i32 1
  store i64 0, ptr %usedptr.n
  %capptr.n = getelementptr %olang.chunk, ptr %new, i32 0, i32 2
  %realcap = sub i64 %total, %hdrsize
  store i64 %realcap, ptr %capptr.n
  %mapptr.n = getelementptr %olang.chunk, ptr %new, i32 0, i32 3
  store i64 %maplen, ptr %mapptr.n
  %freshptr.n = getelementptr %olang.chunk, ptr %new, i32 0, i32 4
  store i64 %zeroed, ptr %freshptr.n
  %classptr.n = getelementptr %olang.chunk, ptr %new, i32 0, i32 5
  store i64 %class, ptr %classptr.n
  ret ptr %new
}

; the newest chunk of the smallest class of pool P that holds size bytes, no more than eight classes above class,
; taken out of P - or null when P has none
define ptr @__olang_pool_take(ptr %P, i64 %class, i64 %size) {
entry:
  %maskptr = getelementptr %olang.pool, ptr %P, i32 0, i32 1
  %mask = load i128, ptr %maskptr
  %class128 = zext i64 %class to i128
  %above = lshr i128 %mask, %class128
  %window = and i128 %above, 511
  %none = icmp eq i128 %window, 0
  br i1 %none, label %no, label %found
found:
  %tz = call i128 @llvm.cttz.i128(i128 %window, i1 true)
  %tz64 = trunc i128 %tz to i64
  %k = add i64 %class, %tz64
  %slot = getelementptr %olang.pool, ptr %P, i32 0, i32 0, i64 %k
  %c = load ptr, ptr %slot
  %capptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 2
  %cap = load i64, ptr %capptr
  %fits = icmp uge i64 %cap, %size
  br i1 %fits, label %take, label %no
take:
  call void @__olang_pool_unlink(ptr %P, ptr %c)
  ret ptr %c
no:
  ret ptr null
}

; what a parked worker keeps of its pool, and what a thread takes from the shared pool at once: 1MB, or a 64th of a
; pool's bound where that is less (a machine of less than 512MB) - read from this thread's own pool, its bound
; measured here when it has not been yet
define i64 @__olang_pool_batch() {
entry:
  %limitptr = getelementptr %olang.pool, ptr @__olang_pool, i32 0, i32 3
  %limit0 = load i64, ptr %limitptr
  %known = icmp ne i64 %limit0, 0
  br i1 %known, label %got, label %measure
measure:
  %measured = call i64 @__olang_pool_measure()
  store i64 %measured, ptr %limitptr
  br label %got
got:
  %limit = phi i64 [ %limit0, %entry ], [ %measured, %measure ]
  %part = lshr i64 %limit, 6
  %less = icmp ult i64 %part, 1048576
  %batch = select i1 %less, i64 %part, i64 1048576
  ret i64 %batch
}

; with the shared pool's lock held, after chunk first was taken from it: more of first's class into this thread's
; pool, until a batch (__olang_pool_batch, 1MB) has moved with first or the class is empty - so a thread making many
; chunks of one size takes the lock once a megabyte of them rather than once a chunk
define void @__olang_shared_refill(ptr %first) noinline {
entry:
  %batch = call i64 @__olang_pool_batch()
  %classptr = getelementptr %olang.chunk, ptr %first, i32 0, i32 5
  %k = load i64, ptr %classptr
  %slot = getelementptr %olang.pool, ptr @__olang_shared_pool, i32 0, i32 0, i64 %k
  %capptr0 = getelementptr %olang.chunk, ptr %first, i32 0, i32 2
  %cap0 = load i64, ptr %capptr0
  %moved0 = add i64 %cap0, 64
  br label %next
next:
  %moved = phi i64 [ %moved0, %entry ], [ %moved2, %move ]
  %c = load ptr, ptr %slot
  %empty = icmp eq ptr %c, null
  %enough = icmp uge i64 %moved, %batch
  %stop = or i1 %empty, %enough
  br i1 %stop, label %done, label %move
move:
  call void @__olang_pool_unlink(ptr @__olang_shared_pool, ptr %c)
  call void @__olang_pool_keep(ptr @__olang_pool, ptr %c)
  %capptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 2
  %cap = load i64, ptr %capptr
  %more = add i64 %cap, 64
  %moved2 = add i64 %moved, %more
  br label %next
done:
  ret void
}

; the shared pool's byte count where a thread may read it without the lock; called with the lock held
define void @__olang_shared_publish() {
entry:
  %bytesptr = getelementptr %olang.pool, ptr @__olang_shared_pool, i32 0, i32 2
  %bytes = load i64, ptr %bytesptr
  store atomic i64 %bytes, ptr @__olang_shared_holds monotonic, align 8
  ret void
}

; takes chunk c out of its class's circular list in pool P: the class is emptied when c was all it held, and its
; newest chunk is the one after c when c was the newest
define void @__olang_pool_unlink(ptr %P, ptr %c) {
entry:
  %classptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 5
  %k = load i64, ptr %classptr
  %slot = getelementptr %olang.pool, ptr %P, i32 0, i32 0, i64 %k
  %nextptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 0
  %next = load ptr, ptr %nextptr
  %alone = icmp eq ptr %next, %c
  br i1 %alone, label %empty, label %link
empty:
  store ptr null, ptr %slot
  %maskptr = getelementptr %olang.pool, ptr %P, i32 0, i32 1
  %mask = load i128, ptr %maskptr
  %k128 = zext i64 %k to i128
  %bit = shl i128 1, %k128
  %keep = xor i128 %bit, -1
  %mask2 = and i128 %mask, %keep
  store i128 %mask2, ptr %maskptr
  br label %count
link:
  %prevptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 6
  %prev = load ptr, ptr %prevptr
  %pnextptr = getelementptr %olang.chunk, ptr %prev, i32 0, i32 0
  store ptr %next, ptr %pnextptr
  %nprevptr = getelementptr %olang.chunk, ptr %next, i32 0, i32 6
  store ptr %prev, ptr %nprevptr
  %head = load ptr, ptr %slot
  %washead = icmp eq ptr %head, %c
  %head2 = select i1 %washead, ptr %next, ptr %head
  store ptr %head2, ptr %slot
  br label %count
count:
  %capptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 2
  %cap = load i64, ptr %capptr
  %bytesptr = getelementptr %olang.pool, ptr %P, i32 0, i32 2
  %bytes = load i64, ptr %bytesptr
  %less = sub i64 %bytes, %cap
  %hdr = sub i64 %less, 64
  store i64 %hdr, ptr %bytesptr
  ret void
}

; chunk c back to the system it came from: munmap for a mapped one, free for one from aligned_alloc
define void @__olang_chunk_release(ptr %c) {
entry:
  ; O29: a slot's chunk gives its pages back and the slot is kept for the next; any other leaves the large table
  %ci = ptrtoint ptr %c to i64
  %inslot = call i1 @__olang_in_slots(i64 %ci)
  br i1 %inslot, label %slot, label %other
slot:
  call void @__olang_slot_give(ptr %c)
  ret void
other:
  call void @__olang_large_remove(ptr %c)
  %mapptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 3
  %maplen = load i64, ptr %mapptr
  %mapped = icmp ne i64 %maplen, 0
  br i1 %mapped, label %unmap, label %release
unmap:
  %r = call i32 @munmap(ptr %c, i64 %maplen)
  ret void
release:
  call void @free(ptr %c)
  ret void
}

; O8b: chunk c into pool P, as the newest of its class, stamped by P's clock - with no regard to P's bound
define void @__olang_pool_put(ptr %P, ptr %c) {
entry:
  %capptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 2
  %cap = load i64, ptr %capptr
  %need = add i64 %cap, 64
  %bytesptr = getelementptr %olang.pool, ptr %P, i32 0, i32 2
  %bytes = load i64, ptr %bytesptr
  %after = add i64 %bytes, %need
  store i64 %after, ptr %bytesptr
  %clockptr = getelementptr %olang.pool, ptr %P, i32 0, i32 4
  %clock = load i64, ptr %clockptr
  %tick = add i64 %clock, 1
  store i64 %tick, ptr %clockptr
  %cstampptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 7
  store i64 %tick, ptr %cstampptr
  %classptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 5
  %class = load i64, ptr %classptr
  %cslot = getelementptr %olang.pool, ptr %P, i32 0, i32 0, i64 %class
  %head = load ptr, ptr %cslot
  store ptr %c, ptr %cslot
  %cnextptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 0
  %cprevptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 6
  %first = icmp eq ptr %head, null
  br i1 %first, label %alone, label %link
alone:
  store ptr %c, ptr %cnextptr
  store ptr %c, ptr %cprevptr
  %maskptr = getelementptr %olang.pool, ptr %P, i32 0, i32 1
  %pmask = load i128, ptr %maskptr
  %class128 = zext i64 %class to i128
  %bit = shl i128 1, %class128
  %pmask2 = or i128 %pmask, %bit
  store i128 %pmask2, ptr %maskptr
  ret void
link:
  %hprevptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 6
  %tail.l = load ptr, ptr %hprevptr
  store ptr %head, ptr %cnextptr
  store ptr %tail.l, ptr %cprevptr
  %tnextptr = getelementptr %olang.chunk, ptr %tail.l, i32 0, i32 0
  store ptr %c, ptr %tnextptr
  store ptr %c, ptr %hprevptr
  ret void
}

; O8b: chunk c into pool P - once there is room for it under P's bound, which __olang_pool_make_room makes out of
; line, or c itself goes back to the system when it alone is larger
define void @__olang_pool_keep(ptr %P, ptr %c) {
entry:
  %capptr = getelementptr %olang.chunk, ptr %c, i32 0, i32 2
  %cap = load i64, ptr %capptr
  %need = add i64 %cap, 64
  %bytesptr = getelementptr %olang.pool, ptr %P, i32 0, i32 2
  %bytes = load i64, ptr %bytesptr
  %after = add i64 %bytes, %need
  %limitptr = getelementptr %olang.pool, ptr %P, i32 0, i32 3
  %limit = load i64, ptr %limitptr
  %over = icmp ugt i64 %after, %limit
  br i1 %over, label %bound, label %put
bound:
  %room = call i1 @__olang_pool_make_room(ptr %P, i64 %need)
  br i1 %room, label %put, label %drop
drop:
  call void @__olang_chunk_release(ptr %c)
  ret void
put:
  call void @__olang_pool_put(ptr %P, ptr %c)
  ret void
}

; a chunk a closing scope gives back, into this thread's pool: a 4KB one becomes the spare, the newest of its class,
; and the one it replaces goes into the class
define void @__olang_pool_give(ptr %given) {
entry:
  %classptr0 = getelementptr %olang.chunk, ptr %given, i32 0, i32 5
  %class0 = load i64, ptr %classptr0
  %small = icmp eq i64 %class0, 0
  br i1 %small, label %spare, label %notspare
  ; a region's first block (class -1, __olang_region_alloc): kept for the thread's next region, else back to the C
  ; allocator
notspare:
  %block = icmp eq i64 %class0, -1
  br i1 %block, label %toc, label %pool
toc:
  call void @__olang_region_blk_free(ptr %given)
  ret void
spare:
  %s = load ptr, ptr @__olang_pool_spare
  store ptr %given, ptr @__olang_pool_spare
  %free = icmp eq ptr %s, null
  br i1 %free, label %done, label %pool
done:
  ret void
pool:
  %c = phi ptr [ %given, %notspare ], [ %s, %spare ]
  call void @__olang_pool_keep(ptr @__olang_pool, ptr %c)
  ret void
}

; each chunk of a closed scope's list to the pool - a chunk's next is read before it is given, since giving relinks
; it
define void @__olang_pool_give_list(ptr %head) noinline {
entry:
  br label %each
each:
  %cur = phi ptr [ %head, %entry ], [ %next, %each ]
  %nextptr = getelementptr %olang.chunk, ptr %cur, i32 0, i32 0
  %next = load ptr, ptr %nextptr
  call void @__olang_pool_give(ptr %cur)
  %atend = icmp eq ptr %next, null
  br i1 %atend, label %done, label %each
done:
  ret void
}

; the least recently given chunk of pool P, null when P holds none: the oldest of a class is the one before its
; newest, and the oldest of all the oldest of some class, so a pass over the non-empty classes finds it
define ptr @__olang_pool_oldest(ptr %P) {
entry:
  %maskptr = getelementptr %olang.pool, ptr %P, i32 0, i32 1
  %mask = load i128, ptr %maskptr
  %anyleft = icmp ne i128 %mask, 0
  br i1 %anyleft, label %scan, label %none
scan:
  %m = phi i128 [ %mask, %entry ], [ %mrest, %scan ]
  %best = phi ptr [ null, %entry ], [ %best2, %scan ]
  %beststamp = phi i64 [ -1, %entry ], [ %beststamp2, %scan ]
  %tz = call i128 @llvm.cttz.i128(i128 %m, i1 true)
  %k = trunc i128 %tz to i64
  %slot = getelementptr %olang.pool, ptr %P, i32 0, i32 0, i64 %k
  %newest = load ptr, ptr %slot
  %tailptr = getelementptr %olang.chunk, ptr %newest, i32 0, i32 6
  %tail = load ptr, ptr %tailptr
  %stampptr = getelementptr %olang.chunk, ptr %tail, i32 0, i32 7
  %stamp = load i64, ptr %stampptr
  %older = icmp ult i64 %stamp, %beststamp
  %best2 = select i1 %older, ptr %tail, ptr %best
  %beststamp2 = select i1 %older, i64 %stamp, i64 %beststamp
  %m1 = sub i128 %m, 1
  %mrest = and i128 %m, %m1
  %more = icmp ne i128 %mrest, 0
  br i1 %more, label %scan, label %found
found:
  ret ptr %best2
none:
  ret ptr null
}

; makes room in pool P for need more bytes, false when need alone is beyond the bound: gives the least recently
; given back chunks to the system until the rest and need fit. The bound is measured here the first time it is
; reached (0 until then)
define i1 @__olang_pool_make_room(ptr %P, i64 %need) noinline {
entry:
  %bytesptr = getelementptr %olang.pool, ptr %P, i32 0, i32 2
  %limitptr = getelementptr %olang.pool, ptr %P, i32 0, i32 3
  br label %room
room:
  %bytes = load i64, ptr %bytesptr
  %after = add i64 %bytes, %need
  %limit = load i64, ptr %limitptr
  %over = icmp ugt i64 %after, %limit
  br i1 %over, label %bound, label %yes
bound:
  %known = icmp ne i64 %limit, 0
  br i1 %known, label %evict, label %measure
measure:
  %measured = call i64 @__olang_pool_measure()
  store i64 %measured, ptr %limitptr
  br label %room
evict:
  %toobig = icmp ugt i64 %need, %limit
  br i1 %toobig, label %no, label %oldest
oldest:
  %victim = call ptr @__olang_pool_oldest(ptr %P)
  %gone = icmp eq ptr %victim, null
  br i1 %gone, label %no, label %release
release:
  call void @__olang_pool_unlink(ptr %P, ptr %victim)
  call void @__olang_chunk_release(ptr %victim)
  br label %room
yes:
  ret i1 1
no:
  ret i1 0
}

; P1e/O8b: a worker whose task has finished moves its pool into the shared one, least recently given back first,
; until it keeps at most a batch (__olang_pool_batch, 1MB): what it gives up then serves any thread, where a parked
; worker's pool would serve only the task that runs on it next. Nothing is locked when it keeps no more than that
; already - the common case, a task that allocated little. The spare stays: it is outside the count
define void @__olang_pool_share() noinline {
entry:
  %keep = call i64 @__olang_pool_batch()
  %bytesptr = getelementptr %olang.pool, ptr @__olang_pool, i32 0, i32 2
  %bytes0 = load i64, ptr %bytesptr
  %over = icmp ugt i64 %bytes0, %keep
  br i1 %over, label %lock, label %done
lock:
  call i32 @pthread_mutex_lock(ptr @__olang_shared_lock)
  br label %move
  ; the pool holds more than keep, so it holds a chunk
move:
  %c = call ptr @__olang_pool_oldest(ptr @__olang_pool)
  call void @__olang_pool_unlink(ptr @__olang_pool, ptr %c)
  call void @__olang_pool_keep(ptr @__olang_shared_pool, ptr %c)
  %bytes = load i64, ptr %bytesptr
  %more = icmp ugt i64 %bytes, %keep
  br i1 %more, label %move, label %unlock
unlock:
  call void @__olang_shared_publish()
  call i32 @pthread_mutex_unlock(ptr @__olang_shared_lock)
  br label %done
done:
  ret void
}

; the pool's bound: 256MB, or an eighth of the machine's memory (from sysconf) where that is less. A program holds what
; its pools keep beside what it uses, so the bound is what a phase that is over may go on costing; past 256MB of chunks
; in flight, the pages faulted again are cheap beside the work that fills them. The names are the C library's own
; constants, read from the compiler's headers - sound while the target is the host, as the rest of the runtime's use of
; them (X6)
define i64 @__olang_pool_measure() {
entry:
  %pages = call i64 @sysconf(i32 85) ; _SC_PHYS_PAGES
  %psize = call i64 @sysconf(i32 30) ; _SC_PAGESIZE
  %pagesok = icmp sgt i64 %pages, 0
  %psizeok = icmp sgt i64 %psize, 0
  %ok = and i1 %pagesok, %psizeok
  %ram = mul i64 %pages, %psize
  %eighth = lshr i64 %ram, 3
  %known = select i1 %ok, i64 %eighth, i64 268435456
  %much = icmp ugt i64 %known, 268435456
  %limit = select i1 %much, i64 268435456, i64 %known
  ret i64 %limit
}

; ---- O29: slots, the large table, and a scope found from an address ----

; whether address a is in the slot range (none before the range is reserved: base and end are 0)
define i1 @__olang_in_slots(i64 %a) alwaysinline {
entry:
  %base = load atomic i64, ptr @__olang_slot_base monotonic, align 8
  %end = load atomic i64, ptr @__olang_slot_end monotonic, align 8
  %off = sub i64 %a, %base
  %span = sub i64 %end, %base
  %in = icmp ult i64 %off, %span
  ret i1 %in
}

; the range reserved, with the slot lock held: 1TB halved until the system grants it, down to 4GB - MAP_NORESERVE, else
; PROT_NONE (each slot made writable as it is carved); G more is asked so the range can start G-aligned. The range is
; left out of a core dump and each slot put back in as it is carved, so a dump holds the slots in use. None granted
; leaves base and end 0: every chunk is then mapped or taken from aligned_alloc, and found through the large table
define void @__olang_slot_reserve() noinline {
entry:
  store i64 1, ptr @__olang_slot_tried
  br label %try
try:
  %size = phi i64 [ 1099511627776, %entry ], [ %half, %smaller ], [ 1099511627776, %strict ]
  %prot = phi i32 [ 3, %entry ], [ %prot, %smaller ], [ 0, %strict ]
  %ask = add i64 %size, 131072
  ; MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE (Linux)
  %m = call ptr @mmap(ptr null, i64 %ask, i32 %prot, i32 16418, i32 -1, i64 0)
  %failed = icmp eq ptr %m, inttoptr (i64 -1 to ptr)
  br i1 %failed, label %smaller, label %granted
smaller:
  %half = lshr i64 %size, 1
  %enough = icmp uge i64 %half, 4294967296
  br i1 %enough, label %try, label %next
next:
  %wasrw = icmp eq i32 %prot, 3
  br i1 %wasrw, label %strict, label %none
strict:
  br label %try
none:
  ret void
granted:
  ; left out of a core dump (MADV_DONTDUMP): a dump writes each untouched page of an anonymous mapping as zeros, and
  ; one piped to a crash collector ignores RLIMIT_CORE - a terabyte of zeros, the terminal hung after the error.
  ; Each slot is put back in the dump as it is carved (__olang_slot_take)
  %dd = call i32 @madvise(ptr %m, i64 %ask, i32 16) ; MADV_DONTDUMP
  %mi = ptrtoint ptr %m to i64
  %up = add i64 %mi, 131071
  %base = and i64 %up, -131072
  %end = add i64 %base, %size
  %rw = icmp eq i32 %prot, 0
  %rw64 = zext i1 %rw to i64
  store i64 %rw64, ptr @__olang_slot_rw
  store i64 %base, ptr @__olang_slot_next
  store atomic i64 %base, ptr @__olang_slot_base monotonic, align 8
  store atomic i64 %end, ptr @__olang_slot_end monotonic, align 8
  ret void
}

; a slot for a chunk or a slab, zero but its first word: one given back, else one carved from the range (reserved
; first); null where the range is used up or was refused
define ptr @__olang_slot_take() noinline {
entry:
  call i32 @pthread_mutex_lock(ptr @__olang_slot_lock)
  %f = load ptr, ptr @__olang_slot_free
  %hasf = icmp ne ptr %f, null
  br i1 %hasf, label %reuse, label %carve
reuse:
  %fn = load ptr, ptr %f
  store ptr %fn, ptr @__olang_slot_free
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret ptr %f
carve:
  %tried = load i64, ptr @__olang_slot_tried
  %fresh = icmp eq i64 %tried, 0
  br i1 %fresh, label %reserve, label %bump
reserve:
  call void @__olang_slot_reserve()
  br label %bump
bump:
  %at = load i64, ptr @__olang_slot_next
  %end = load i64, ptr @__olang_slot_end
  %left = icmp ult i64 %at, %end
  br i1 %left, label %cut, label %out
cut:
  %at1 = add i64 %at, 131072
  store i64 %at1, ptr @__olang_slot_next
  %s = inttoptr i64 %at to ptr
  ; the slot's pages in a core dump again, as storage the program uses (the range was left out, __olang_slot_reserve);
  ; once per slot carved - a slot given back and reused keeps the mark
  %du = call i32 @madvise(ptr %s, i64 131072, i32 17) ; MADV_DODUMP
  %ok = call i1 @__olang_slot_open(ptr %s)
  br i1 %ok, label %give, label %out
give:
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret ptr %s
out:
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret ptr null
}

; a slot just carved made usable: where the range could only be reserved unreadable (strict mode) it is opened whole.
; windows.ll replaces it and the three below: Windows charges what is committed, so only what a chunk holds is
define i1 @__olang_slot_open(ptr %s) {
entry:
  %rw = load i64, ptr @__olang_slot_rw
  %protect = icmp ne i64 %rw, 0
  br i1 %protect, label %open, label %yes
open:
  %r = call i32 @mprotect(ptr %s, i64 131072, i32 3)
  %ok = icmp eq i32 %r, 0
  ret i1 %ok
yes:
  ret i1 true
}

; the first bytes of an opened slot about to be used: nothing to do where pages come as they are touched
define i1 @__olang_slot_commit(ptr %s, i64 %bytes) {
entry:
  ret i1 true
}

; a slot's chunk about to grow to bytes (header included): the capacity it then has, 0 where it cannot
define i64 @__olang_slot_widen(ptr %s, i64 %bytes) {
entry:
  ret i64 131008
}

; a slot's pages given back, zero when next used
define void @__olang_slot_drop(ptr %c) {
entry:
  %r = call i32 @madvise(ptr %c, i64 131072, i32 4) ; MADV_DONTNEED
  ret void
}

; a slot's chunk back to the system: its pages given back (zero when next touched), the slot kept for the next chunk
define void @__olang_slot_give(ptr %c) noinline {
entry:
  call void @__olang_slot_drop(ptr %c)
  call i32 @pthread_mutex_lock(ptr @__olang_slot_lock)
  %f = load ptr, ptr @__olang_slot_free
  store ptr %f, ptr %c
  store ptr %c, ptr @__olang_slot_free
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret void
}

; the first entry of the large table whose start is above a (n where none is), with its lock held
define i64 @__olang_large_after(ptr %tab, i64 %n, i64 %a) {
entry:
  br label %loop
loop:
  %lo = phi i64 [ 0, %entry ], [ %lo2, %step ]
  %hi = phi i64 [ %n, %entry ], [ %hi2, %step ]
  %done = icmp uge i64 %lo, %hi
  br i1 %done, label %out, label %step
step:
  %sum = add i64 %lo, %hi
  %mid = lshr i64 %sum, 1
  %ep = getelementptr { i64, i64 }, ptr %tab, i64 %mid, i32 0
  %start = load i64, ptr %ep
  %above = icmp ugt i64 %start, %a
  %mid1 = add i64 %mid, 1
  %lo2 = select i1 %above, i64 %lo, i64 %mid1
  %hi2 = select i1 %above, i64 %mid, i64 %hi
  br label %loop
out:
  ret i64 %lo
}

; chunk c, of len bytes, entered in the large table (in order of start), the table grown by doubling
define void @__olang_large_add(ptr %c, i64 %len) noinline {
entry:
  call i32 @pthread_rwlock_wrlock(ptr @__olang_large_lock)
  %n = load i64, ptr @__olang_large_n
  %cap = load i64, ptr @__olang_large_cap
  %tab0 = load ptr, ptr @__olang_large
  %full = icmp eq i64 %n, %cap
  br i1 %full, label %grow, label %put
grow:
  %dbl = shl i64 %cap, 1
  %small = icmp ult i64 %dbl, 64
  %ncap = select i1 %small, i64 64, i64 %dbl
  %nbytes = shl i64 %ncap, 4
  %ntab = call ptr @malloc(i64 %nbytes)
  call void @__olang_alloc_check(ptr %ntab)
  %obytes = shl i64 %n, 4
  call void @llvm.memcpy.p0.p0.i64(ptr %ntab, ptr %tab0, i64 %obytes, i1 false)
  call void @free(ptr %tab0)
  store ptr %ntab, ptr @__olang_large
  store i64 %ncap, ptr @__olang_large_cap
  br label %put
put:
  %tab = phi ptr [ %tab0, %entry ], [ %ntab, %grow ]
  %ci = ptrtoint ptr %c to i64
  %at = call i64 @__olang_large_after(ptr %tab, i64 %n, i64 %ci)
  %src = getelementptr { i64, i64 }, ptr %tab, i64 %at
  %dst = getelementptr { i64, i64 }, ptr %tab, i64 1
  %dsta = getelementptr { i64, i64 }, ptr %dst, i64 %at
  %moved = sub i64 %n, %at
  %mbytes = shl i64 %moved, 4
  call void @llvm.memmove.p0.p0.i64(ptr %dsta, ptr %src, i64 %mbytes, i1 false)
  store i64 %ci, ptr %src
  %endp = getelementptr { i64, i64 }, ptr %src, i32 0, i32 1
  %end = add i64 %ci, %len
  store i64 %end, ptr %endp
  %n1 = add i64 %n, 1
  store atomic i64 %n1, ptr @__olang_large_n monotonic, align 8
  call i32 @pthread_rwlock_unlock(ptr @__olang_large_lock)
  ret void
}

; chunk c taken out of the large table, where it is there
define void @__olang_large_remove(ptr %c) noinline {
entry:
  call i32 @pthread_rwlock_wrlock(ptr @__olang_large_lock)
  %n = load i64, ptr @__olang_large_n
  %tab = load ptr, ptr @__olang_large
  %ci = ptrtoint ptr %c to i64
  %after = call i64 @__olang_large_after(ptr %tab, i64 %n, i64 %ci)
  %none = icmp eq i64 %after, 0
  br i1 %none, label %done, label %look
look:
  %at = sub i64 %after, 1
  %ep = getelementptr { i64, i64 }, ptr %tab, i64 %at
  %start = load i64, ptr %ep
  %hit = icmp eq i64 %start, %ci
  br i1 %hit, label %drop, label %done
drop:
  %src = getelementptr { i64, i64 }, ptr %tab, i64 %after
  %moved = sub i64 %n, %after
  %mbytes = shl i64 %moved, 4
  call void @llvm.memmove.p0.p0.i64(ptr %ep, ptr %src, i64 %mbytes, i1 false)
  %n1 = sub i64 %n, 1
  store atomic i64 %n1, ptr @__olang_large_n monotonic, align 8
  br label %done
done:
  call i32 @pthread_rwlock_unlock(ptr @__olang_large_lock)
  ret void
}

; the header of the chunk in the large table holding address a, null for none
define ptr @__olang_large_find(i64 %a) noinline {
entry:
  %n0 = load atomic i64, ptr @__olang_large_n monotonic, align 8
  %empty = icmp eq i64 %n0, 0
  br i1 %empty, label %none, label %lock
lock:
  call i32 @pthread_rwlock_rdlock(ptr @__olang_large_lock)
  %n = load i64, ptr @__olang_large_n
  %tab = load ptr, ptr @__olang_large
  %after = call i64 @__olang_large_after(ptr %tab, i64 %n, i64 %a)
  %first = icmp eq i64 %after, 0
  br i1 %first, label %miss, label %look
look:
  %at = sub i64 %after, 1
  %endp = getelementptr { i64, i64 }, ptr %tab, i64 %at, i32 1
  %end = load i64, ptr %endp
  %in = icmp ult i64 %a, %end
  br i1 %in, label %hit, label %miss
hit:
  %sp = getelementptr { i64, i64 }, ptr %tab, i64 %at, i32 0
  %start = load i64, ptr %sp
  %h = inttoptr i64 %start to ptr
  call i32 @pthread_rwlock_unlock(ptr @__olang_large_lock)
  ret ptr %h
miss:
  call i32 @pthread_rwlock_unlock(ptr @__olang_large_lock)
  br label %none
none:
  ret ptr null
}

; the header of the chunk holding storage at p: a slot's header by a mask - or a slab's block, by its stride - else the
; large table's; null for storage in no chunk (null itself among it)
define ptr @__olang_chunk_of(ptr %p) {
entry:
  %a = ptrtoint ptr %p to i64
  %isnull = icmp eq i64 %a, 0
  br i1 %isnull, label %none, label %range
range:
  %inslot = call i1 @__olang_in_slots(i64 %a)
  br i1 %inslot, label %slot, label %large
slot:
  %hi = and i64 %a, -131072
  %h = inttoptr i64 %hi to ptr
  %clsp = getelementptr %olang.chunk, ptr %h, i32 0, i32 5
  %cls = load i64, ptr %clsp
  %isslab = icmp eq i64 %cls, -2
  br i1 %isslab, label %slab, label %found
slab:
  %stp = getelementptr %olang.chunk, ptr %h, i32 0, i32 2
  %stride = load i64, ptr %stp
  %off0 = sub i64 %a, %hi
  %off = sub i64 %off0, 64
  %inhdr = icmp ult i64 %off0, 64
  br i1 %inhdr, label %none, label %block
block:
  %k = udiv i64 %off, %stride
  %koff = mul i64 %k, %stride
  %boff = add i64 %koff, 64
  %b = getelementptr i8, ptr %h, i64 %boff
  ret ptr %b
found:
  ret ptr %h
large:
  %lh = call ptr @__olang_large_find(i64 %a)
  ret ptr %lh
none:
  ret ptr null
}

; O29: this thread's part (P2) of the scope storage at p lives in - else, where p is in no chunk, of the one storage at q
; lives in (a reference held in the value p's referent is, or in a value passed by value: lowering's second choice) -
; else the program's. A region found (O8d) is read as the scope it lives in - its owner, or its parent's, up to one that
; is no region - so nothing is built into storage early freeing has not planned for; a stand-in folded at its join
; forwards to what it stood in for, and a part of another thread's scope is this thread's part of its root
; (__olang_capture_scope)
define ptr @__olang_scope_of(ptr %p, ptr %q) noinline {
entry:
  %hp = call ptr @__olang_chunk_of(ptr %p)
  %nop = icmp eq ptr %hp, null
  br i1 %nop, label %second, label %have
second:
  %hq = call ptr @__olang_chunk_of(ptr %q)
  br label %have
have:
  %h = phi ptr [ %hp, %entry ], [ %hq, %second ]
  %noh = icmp eq ptr %h, null
  br i1 %noh, label %prog, label %owner
owner:
  %op = getelementptr %olang.chunk, ptr %h, i32 0, i32 6
  %o0 = load ptr, ptr %op
  %noo = icmp eq ptr %o0, null
  br i1 %noo, label %prog, label %up
up:
  %o = phi ptr [ %o0, %owner ], [ %parent, %inner ]
  %ohp = getelementptr %olang.scope, ptr %o, i32 0, i32 0
  %oh = load ptr, ptr %ohp
  %isreg = icmp eq ptr %oh, @__olang_region_chunk
  br i1 %isreg, label %region, label %plain
region:
  %rop = getelementptr %olang.region, ptr %o, i32 0, i32 6
  %ro = load ptr, ptr %rop
  %hasro = icmp ne ptr %ro, null
  br i1 %hasro, label %plainro, label %inner
inner:
  %pp = getelementptr %olang.region, ptr %o, i32 0, i32 4
  %parent = load ptr, ptr %pp
  br label %up
plainro:
  %s1 = call ptr @__olang_capture_scope(ptr %ro)
  ret ptr %s1
plain:
  %s2 = call ptr @__olang_capture_scope(ptr %o)
  ret ptr %s2
prog:
  %pg = load ptr, ptr @__olang_prog_scope
  ret ptr %pg
}

; O23a, C1: the derived scope s a caller passed - else, where it passed none (null), the scope the storage at p lives
; in, found as __olang_scope_of finds it (the program's for p null)
define ptr @__olang_scope_or(ptr %s, ptr %p) {
entry:
  %none = icmp eq ptr %s, null
  br i1 %none, label %find, label %have
have:
  ret ptr %s
find:
  %f = call ptr @__olang_scope_of(ptr %p, ptr null)
  ret ptr %f
}

; the storage an array made with no elements names where that is known while compiling (an Array<T>(0), a Vec's first
; buffer): nothing is ever read or written there, and arrays compare by what they hold (E10), so one address serves
; them all, made with no allocation (emit's newArray gives its offset 64). Its first words are the zero word a region's
; object has before it (O8d: constant data), so the region functions take such an array for constant data
@__olang_empty_array = constant [16 x i64] zeroinitializer, align 64

; O8a: an array's storage, or anything else that is not one aggregate - aligned by its own size, so a large array
; is ready for the widest vector loads: 8 bytes below 32, 32 below 64, and 64 from 64 up. Two selects, no
; branch; with the size known while compiling, as it mostly is, they fold away
define noalias ptr @__olang_scope_alloc(ptr %scope, i64 %rawsize) alwaysinline {
entry:
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  %a32 = icmp uge i64 %size8, 32
  %a64 = icmp uge i64 %size8, 64
  %alnA = select i1 %a32, i64 32, i64 8
  %aln = select i1 %a64, i64 64, i64 %alnA
  %p = call ptr @__olang_scope_alloc_a(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %p
}

; an array of elements aligned more than 8 bytes (I65 to I128 and what holds them, T4a, whose LLVM type is i128-aligned):
; the size class __olang_scope_alloc gives, and at least the element's alignment, minaln (a power of two) - a 16-byte
; array of I128s 16-aligned, not the 8 an array under 32 bytes takes
define noalias ptr @__olang_scope_alloc_min(ptr %scope, i64 %rawsize, i64 %minaln) alwaysinline {
entry:
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  %a32 = icmp uge i64 %size8, 32
  %a64 = icmp uge i64 %size8, 64
  %alnA = select i1 %a32, i64 32, i64 8
  %alnB = select i1 %a64, i64 64, i64 %alnA
  %wider = icmp ugt i64 %minaln, %alnB
  %aln = select i1 %wider, i64 %minaln, i64 %alnB
  %p = call ptr @__olang_scope_alloc_a(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %p
}

; bump-allocates size bytes from scope, aligned to aln (a power of two, at least 8), growing (linking on one more
; chunk) if the current one doesn't have room. O8a: a struct's or an enum's storage takes its own alignment
; (cgAllocAlign) - the size class an array's takes would leave a 40-byte struct 64 bytes apart from the next. Only the
; bump is here, so it is inlined wherever a scope allocates (a dozen instructions); everything else - a scope's first
; chunk, the spare, forwarding, a region, a new chunk - is __olang_scope_alloc_slow's, never inlined
define noalias ptr @__olang_scope_alloc_a(ptr %scope, i64 %rawsize, i64 %aln) alwaysinline {
entry:
  ; every allocation is rounded up to 8 bytes so the NEXT one starts 8-aligned. The bump offset is a
  ; raw byte sum, so without this a 12-byte "Array<I32>(3)" left the following allocation at offset 12 -
  ; fine for an i32 but misaligned for any i64 or pointer field, which is UB at the LLVM level even
  ; where the hardware tolerates it. Latent before; the dtor nodes below (24 bytes, three pointers,
  ; one per registered instance) made it near-certain to be hit. The chunk's own data area is
  ; already 64-aligned (O8a): the chunk is, and its header is 64 bytes.
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  ; E10: an allocation of nothing still gets storage of its own, so two of them are two instances (an empty array
  ; made twice, a struct with no fields built twice) - a zero size bumped nothing, and handed both the same address
  %size0 = icmp eq i64 %size8, 0
  %size = select i1 %size0, i64 8, i64 %size8
  %alnm1 = sub i64 %aln, 1
  %alnmask = sub i64 0, %aln
  ; every offset is a multiple of 8 already (every size is), so an 8-aligned allocation - every aggregate, and every
  ; array under 32 bytes, decided while compiling where the size is known - takes the offset as it is
  %round = icmp ugt i64 %aln, 8
  %headptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %head = load ptr, ptr %headptr, !tbaa !59
  %headnull = icmp eq ptr %head, null
  br i1 %headnull, label %needchunk, label %checkspace
checkspace:
  %csusedptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 1
  %csused = load i64, ptr %csusedptr, !tbaa !60
  %cscapptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 2
  %cscap = load i64, ptr %cscapptr, !tbaa !60
  %csup = add i64 %csused, %alnm1
  %csrounded = and i64 %csup, %alnmask
  %csaligned = select i1 %round, i64 %csrounded, i64 %csused
  %remaining = sub i64 %cscap, %csaligned
  %fits = icmp uge i64 %remaining, %size
  br i1 %fits, label %bump, label %needchunk
  ; the common case, complete in itself: the offset just computed, bumped
bump:
  %dataptr = getelementptr %olang.chunk, ptr %head, i32 1
  %result = getelementptr i8, ptr %dataptr, i64 %csaligned
  %newused = add i64 %csaligned, %size
  store i64 %newused, ptr %csusedptr, !tbaa !60
  ; B19b: a benchmark build counts what this thread allocates - here and at the slow path's own bump, so each
  ; allocation is counted once wherever it is made (a region's and a forwarded scope's come back through here)
; @bench %bna = load i64, ptr @__olang_bench_allocs
; @bench %bna1 = add i64 %bna, 1
; @bench store i64 %bna1, ptr @__olang_bench_allocs
; @bench %bnb = load i64, ptr @__olang_bench_bytes
; @bench %bnb1 = add i64 %bnb, %size
; @bench store i64 %bnb1, ptr @__olang_bench_bytes
  ret ptr %result
needchunk:
  %slow = tail call ptr @__olang_scope_alloc_slow(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %slow
}

; __olang_scope_alloc_a where the scope's head chunk is missing or has no room for size bytes: the pool's spare 4KB
; chunk when it is there and holds this (O8b) - what a block allocating a little on each pass of a loop takes every
; time, taken here; a forwarded stand-in's scope (P2), a region (O8d); anything else is __olang_new_chunk's
define noalias ptr @__olang_scope_alloc_slow(ptr %scope, i64 %rawsize, i64 %aln) noinline {
entry:
  %sizeup = add i64 %rawsize, 7
  %size8 = and i64 %sizeup, -8
  %size0 = icmp eq i64 %size8, 0
  %size = select i1 %size0, i64 8, i64 %size8
  %headptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %head = load ptr, ptr %headptr, !tbaa !59
  %isfwd = icmp eq ptr %head, @__olang_fwd_chunk
  br i1 %isfwd, label %forward, label %notfwd
forward:
  %fwdptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  %fwd = load ptr, ptr %fwdptr, !tbaa !59
  %viafwd = tail call ptr @__olang_scope_alloc_a(ptr %fwd, i64 %rawsize, i64 %aln)
  ret ptr %viafwd
  ; a region (O8d): its tail names it, and it allocates with the word before each object
notfwd:
  %isreg = icmp eq ptr %head, @__olang_region_chunk
  br i1 %isreg, label %region, label %notreg
  ; a slot scope (round 5): an array of a new generational instance, in a slot of the scope its tail names
notreg:
  %isslot = icmp eq ptr %head, @__olang_slot_chunk
  br i1 %isslot, label %slotted, label %fresh
slotted:
  %inslot = tail call ptr @__olang_gen_buf(ptr %scope, i64 %rawsize, i64 %aln)
  ret ptr %inslot
region:
  %regptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  %reg = load ptr, ptr %regptr, !tbaa !59
  %inreg = tail call ptr @__olang_region_alloc(ptr %reg, i64 %rawsize, i64 %aln)
  ret ptr %inreg
fresh:
  %small = icmp ule i64 %size, 4096
  %spare = load ptr, ptr @__olang_pool_spare
  %hasspare = icmp ne ptr %spare, null
  %quick = and i1 %small, %hasspare
  br i1 %quick, label %usespare, label %callnew
  ; it has been used: what it holds is whatever its last scope left there
usespare:
  store ptr null, ptr @__olang_pool_spare
  %sparefresh = getelementptr %olang.chunk, ptr %spare, i32 0, i32 4
  store i64 0, ptr %sparefresh
  br label %link
callnew:
  %made = call ptr @__olang_new_chunk(i64 %size)
  br label %link
link:
  %newchunk = phi ptr [ %spare, %usespare ], [ %made, %callnew ]
  %oldhead = load ptr, ptr %headptr, !tbaa !59
  %newnextptr = getelementptr %olang.chunk, ptr %newchunk, i32 0, i32 0
  store ptr %oldhead, ptr %newnextptr, !tbaa !60
  ; O29: the chunk names the scope holding it
  %ownerptr = getelementptr %olang.chunk, ptr %newchunk, i32 0, i32 6
  store ptr %scope, ptr %ownerptr, !tbaa !60
  store ptr %newchunk, ptr %headptr, !tbaa !59
  ; first chunk in this scope: it is the tail, and stays the tail for the scope's whole life, since
  ; every later chunk is prepended ahead of it
  %wasempty = icmp eq ptr %oldhead, null
  br i1 %wasempty, label %settail, label %first
settail:
  %tailptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  store ptr %newchunk, ptr %tailptr, !tbaa !59
  ; T13d (genrefs 4.4): a tail chunk's stamp names its scope's free lists of generational slots - none yet
  %tabptr = getelementptr %olang.chunk, ptr %newchunk, i32 0, i32 7
  store i64 0, ptr %tabptr, !tbaa !60
  br label %first
  ; a chunk from __olang_new_chunk is empty (its offset 0) and its data area 64-aligned, so this allocation is its
  ; first bytes, whatever alignment it wants
first:
  %ncusedptr = getelementptr %olang.chunk, ptr %newchunk, i32 0, i32 1
  store i64 %size, ptr %ncusedptr, !tbaa !60
; @bench %bna = load i64, ptr @__olang_bench_allocs
; @bench %bna1 = add i64 %bna, 1
; @bench store i64 %bna1, ptr @__olang_bench_allocs
; @bench %bnb = load i64, ptr @__olang_bench_bytes
; @bench %bnb1 = add i64 %bnb, %size
; @bench store i64 %bnb1, ptr @__olang_bench_bytes
  %ncdata = getelementptr %olang.chunk, ptr %newchunk, i32 1
  ret ptr %ncdata
}

; D13c: size bytes of ZEROS from scope - an "Array<T>(n)" with no fill. Bumped as any allocation is, then cleared -
; unless it came from a chunk the system has just handed over (__olang_new_chunk maps a large one, and mapped memory
; is zero) that no scope has used before: there, everything at or above the chunk's bump offset has never been
; handed out, so it is still zero and its pages are first touched by the program's own writes. A chunk that comes
; back through the pool is dirty and is cleared as any other.
define noalias ptr @__olang_scope_alloc_zeroed(ptr %scope, i64 %rawsize) {
entry:
  %p = call ptr @__olang_scope_alloc(ptr %scope, i64 %rawsize)
  %big = icmp uge i64 %rawsize, 4096
  br i1 %big, label %check, label %clear
check:
  ; the chunk p was bumped from is the scope's head: __olang_scope_alloc takes it from there or puts a new one there
  %headptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %head = load ptr, ptr %headptr
  %freshptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 4
  %fresh = load i64, ptr %freshptr
  %zbit = and i64 %fresh, 1
  %untouched = icmp ne i64 %zbit, 0
  br i1 %untouched, label %done, label %clear
clear:
  call void @llvm.memset.p0.i64(ptr %p, i8 0, i64 %rawsize, i1 false)
  br label %done
done:
  ret ptr %p
}

; __olang_scope_alloc_zeroed for an array of elements aligned more than 8 bytes (__olang_scope_alloc_min)
define noalias ptr @__olang_scope_alloc_zeroed_min(ptr %scope, i64 %rawsize, i64 %minaln) {
entry:
  %p = call ptr @__olang_scope_alloc_min(ptr %scope, i64 %rawsize, i64 %minaln)
  %big = icmp uge i64 %rawsize, 4096
  br i1 %big, label %check, label %clear
check:
  %headptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %head = load ptr, ptr %headptr
  %freshptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 4
  %fresh = load i64, ptr %freshptr
  %zbit = and i64 %fresh, 1
  %untouched = icmp ne i64 %zbit, 0
  br i1 %untouched, label %done, label %clear
clear:
  call void @llvm.memset.p0.i64(ptr %p, i8 0, i64 %rawsize, i1 false)
  br label %done
done:
  ret ptr %p
}

; E11a: an integer in decimal - the length it takes (a digit count: the bit length gives the count to within
; one, a power of ten settles it), and with a destination, the digits written there, two at a time from a
; table, last first. No snprintf: measuring is a few instructions, and writing is no more than it has to be.
; A null destination only measures, as every rendering's contract says (E11a); a real one has the room the
; measurement said, and nothing is written past it. A float's rendering is @__olang_fmt_float's, below.
@__olang_fmt_g = unnamed_addr constant [6 x i8] c"%.17g\00"
@__olang_pow10 = unnamed_addr constant [20 x i64] [i64 1, i64 10, i64 100, i64 1000, i64 10000, i64 100000, i64 1000000, i64 10000000, i64 100000000, i64 1000000000, i64 10000000000, i64 100000000000, i64 1000000000000, i64 10000000000000, i64 100000000000000, i64 1000000000000000, i64 10000000000000000, i64 100000000000000000, i64 1000000000000000000, i64 -8446744073709551616]
@__olang_digits2 = unnamed_addr constant [200 x i8] c"00010203040506070809101112131415161718192021222324252627282930313233343536373839404142434445464748495051525354555657585960616263646566676869707172737475767778798081828384858687888990919293949596979899"
define i64 @__olang_fmt_u64(ptr %buf, i64 %v) {
entry:
  %v1 = or i64 %v, 1
  %lz = call i64 @llvm.ctlz.i64(i64 %v1, i1 true)
  %bits = sub i64 64, %lz
  %t0 = mul i64 %bits, 1233
  %t = lshr i64 %t0, 12
  %pp = getelementptr [20 x i64], ptr @__olang_pow10, i64 0, i64 %t
  %pw = load i64, ptr %pp
  %below = icmp ult i64 %v1, %pw
  %belowi = zext i1 %below to i64
  %t1 = add i64 %t, 1
  %len = sub i64 %t1, %belowi
  %measure = icmp eq ptr %buf, null
  br i1 %measure, label %done, label %write
write:
  %end = getelementptr i8, ptr %buf, i64 %len
  br label %pairs
pairs:
  %m = phi i64 [ %v, %write ], [ %q, %pair ]
  %p = phi ptr [ %end, %write ], [ %p2, %pair ]
  %big = icmp uge i64 %m, 100
  br i1 %big, label %pair, label %last
pair:
  %q = udiv i64 %m, 100
  %q100 = mul i64 %q, 100
  %r = sub i64 %m, %q100
  %ri = shl i64 %r, 1
  %src = getelementptr i8, ptr @__olang_digits2, i64 %ri
  %d = load i16, ptr %src, align 1
  %p2 = getelementptr i8, ptr %p, i64 -2
  store i16 %d, ptr %p2, align 1
  br label %pairs
last:
  %two = icmp uge i64 %m, 10
  br i1 %two, label %lasttwo, label %lastone
lasttwo:
  %li = shl i64 %m, 1
  %lsrc = getelementptr i8, ptr @__olang_digits2, i64 %li
  %ld = load i16, ptr %lsrc, align 1
  %lp = getelementptr i8, ptr %p, i64 -2
  store i16 %ld, ptr %lp, align 1
  br label %done
lastone:
  %c = add i64 %m, 48
  %c8 = trunc i64 %c to i8
  %op = getelementptr i8, ptr %p, i64 -1
  store i8 %c8, ptr %op
  br label %done
done:
  ret i64 %len
}

; a signed one: a '-', then the magnitude - "0 - v" is the magnitude as an unsigned number for every v, the
; most negative included, since the subtraction wraps (E6c)
define i64 @__olang_fmt_i64(ptr %buf, i64 %v) {
entry:
  %neg = icmp slt i64 %v, 0
  br i1 %neg, label %minus, label %plain
plain:
  %n = call i64 @__olang_fmt_u64(ptr %buf, i64 %v)
  ret i64 %n
minus:
  %mag = sub i64 0, %v
  %measure = icmp eq ptr %buf, null
  br i1 %measure, label %count, label %sign
sign:
  store i8 45, ptr %buf
  br label %count
count:
  %after = getelementptr i8, ptr %buf, i64 1
  %rest = select i1 %measure, ptr null, ptr %after
  %k = call i64 @__olang_fmt_u64(ptr %rest, i64 %mag)
  %k1 = add i64 %k, 1
  ret i64 %k1
}

; T4a: an integer of more than 64 bits in decimal, as @__olang_fmt_u64 writes one: what fits in 64 bits is that
; one's, else the digits above the last 19 first (at most twice down: 2^128 is below 10^39) and then those 19, the
; leading zeros written - the null destination measuring alone, as there
define i64 @__olang_fmt_u128(ptr %buf, i128 %v) {
entry:
  %small = icmp ult i128 %v, 18446744073709551616
  br i1 %small, label %one, label %split
one:
  %v64 = trunc i128 %v to i64
  %n = call i64 @__olang_fmt_u64(ptr %buf, i64 %v64)
  ret i64 %n
split:
  %q = udiv i128 %v, 10000000000000000000
  %r = urem i128 %v, 10000000000000000000
  %r64 = trunc i128 %r to i64
  %k = call i64 @__olang_fmt_u128(ptr %buf, i128 %q)
  %len = add i64 %k, 19
  %measure = icmp eq ptr %buf, null
  br i1 %measure, label %done, label %low
low:
  %end = getelementptr i8, ptr %buf, i64 %len
  br label %digit
digit:
  %i = phi i64 [ 0, %low ], [ %i1, %digit ]
  %m = phi i64 [ %r64, %low ], [ %m1, %digit ]
  %m1 = udiv i64 %m, 10
  %d = urem i64 %m, 10
  %c = add i64 %d, 48
  %c8 = trunc i64 %c to i8
  %i1 = add i64 %i, 1
  %back = sub i64 0, %i1
  %at = getelementptr i8, ptr %end, i64 %back
  store i8 %c8, ptr %at
  %more = icmp ult i64 %i1, 19
  br i1 %more, label %digit, label %done
done:
  ret i64 %len
}

define i64 @__olang_fmt_i128(ptr %buf, i128 %v) {
entry:
  %neg = icmp slt i128 %v, 0
  br i1 %neg, label %minus, label %plain
plain:
  %n = call i64 @__olang_fmt_u128(ptr %buf, i128 %v)
  ret i64 %n
minus:
  %mag = sub i128 0, %v
  %measure = icmp eq ptr %buf, null
  br i1 %measure, label %count, label %sign
sign:
  store i8 45, ptr %buf
  br label %count
count:
  %after = getelementptr i8, ptr %buf, i64 1
  %rest = select i1 %measure, ptr null, ptr %after
  %k = call i64 @__olang_fmt_u128(ptr %rest, i128 %mag)
  %k1 = add i64 %k, 1
  ret i64 %k1
}

; T4: an integer - negative when %neg, of magnitude %m - as a BF16, rounded ONCE to its 8 significant bits, ties
; to even. LLVM's own "sitofp ... to bfloat" goes through a float at -O0, rounding twice, and so came out one
; step off where -O3 and the evaluator did not: the magnitude is cut to its top 8 bits here, in integers
define bfloat @__olang_int_bf16(i64 %m, i1 %neg) {
entry:
  %lz = call i64 @llvm.ctlz.i64(i64 %m, i1 false)
  %bits = sub i64 64, %lz
  %big = icmp ugt i64 %bits, 8
  %shr = sub i64 %bits, 8
  %sh = select i1 %big, i64 %shr, i64 0
  %q = lshr i64 %m, %sh
  %one = shl i64 1, %sh
  %mask = sub i64 %one, 1
  %rem = and i64 %m, %mask
  %half = lshr i64 %one, 1
  %gt = icmp ugt i64 %rem, %half
  %eq = icmp eq i64 %rem, %half
  %odd = trunc i64 %q to i1
  %tie = and i1 %eq, %odd
  %up0 = or i1 %gt, %tie
  %up = and i1 %up0, %big
  %upi = zext i1 %up to i64
  %q2 = add i64 %q, %upi
  %lsh = sub i64 8, %bits
  %lsh2 = select i1 %big, i64 0, i64 %lsh
  %q3 = shl i64 %q2, %lsh2
  %carry = icmp eq i64 %q3, 256
  %q4 = select i1 %carry, i64 128, i64 %q3
  %e0 = sub i64 %bits, 1
  %ce = zext i1 %carry to i64
  %e1 = add i64 %e0, %ce
  %be = add i64 %e1, 127
  %mant = and i64 %q4, 127
  %ebits = shl i64 %be, 7
  %mag16 = or i64 %ebits, %mant
  %nz = icmp ne i64 %m, 0
  %mag = select i1 %nz, i64 %mag16, i64 0
  %sign = select i1 %neg, i64 32768, i64 0
  %all = or i64 %mag, %sign
  %w = trunc i64 %all to i16
  %r = bitcast i16 %w to bfloat
  ret bfloat %r
}

; E11a: appends n bytes at dst+at, or nothing while a rendering is only being measured (dst null)
define void @__olang_rd_put(ptr %dst, i64 %at, ptr %src, i64 %n) {
entry:
  %measure = icmp eq ptr %dst, null
  br i1 %measure, label %done, label %write
write:
  %p = getelementptr i8, ptr %dst, i64 %at
  call void @llvm.memcpy.p0.p0.i64(ptr %p, ptr %src, i64 %n, i1 false)
  br label %done
done:
  ret void
}

; E11a: nested text between quotes q, escaped the way a literal writes it (\n \t \r \0 \\ and q
; itself); returns the bytes it takes, writing nothing while measuring (dst null)
define i64 @__olang_rd_quote(ptr %dst, i64 %at, ptr %src, i64 %n, i8 %q) {
entry:
  %measure = icmp eq ptr %dst, null
  %base = getelementptr i8, ptr %dst, i64 %at
  br i1 %measure, label %loop, label %wopen
wopen:
  store i8 %q, ptr %base
  br label %loop
loop:
  %i = phi i64 [ 0, %entry ], [ 0, %wopen ], [ %i1, %next ]
  %o = phi i64 [ 1, %entry ], [ 1, %wopen ], [ %o1, %next ]
  %more = icmp slt i64 %i, %n
  br i1 %more, label %body, label %close
body:
  %cp = getelementptr i8, ptr %src, i64 %i
  %c = load i8, ptr %cp
  switch i8 %c, label %plain [ i8 10, label %en i8 9, label %et i8 13, label %er i8 0, label %ez i8 92, label %eb ]
en:
  br label %esc
et:
  br label %esc
er:
  br label %esc
ez:
  br label %esc
eb:
  br label %esc
plain:
  %isq = icmp eq i8 %c, %q
  br i1 %isq, label %eq, label %raw
eq:
  br label %esc
esc:
  %e = phi i8 [ 110, %en ], [ 116, %et ], [ 114, %er ], [ 48, %ez ], [ 92, %eb ], [ %q, %eq ]
  br i1 %measure, label %escdone, label %wesc
wesc:
  %ep = getelementptr i8, ptr %base, i64 %o
  store i8 92, ptr %ep
  %ep2 = getelementptr i8, ptr %ep, i64 1
  store i8 %e, ptr %ep2
  br label %escdone
escdone:
  %oe = add i64 %o, 2
  br label %next
raw:
  br i1 %measure, label %rawdone, label %wraw
wraw:
  %rp = getelementptr i8, ptr %base, i64 %o
  store i8 %c, ptr %rp
  br label %rawdone
rawdone:
  %or = add i64 %o, 1
  br label %next
next:
  %o1 = phi i64 [ %oe, %escdone ], [ %or, %rawdone ]
  %i1 = add i64 %i, 1
  br label %loop
close:
  br i1 %measure, label %done, label %wclose
wclose:
  %cl = getelementptr i8, ptr %base, i64 %o
  store i8 %q, ptr %cl
  br label %done
done:
  %total = add i64 %o, 1
  ret i64 %total
}

; P2a: gives this thread's whole chunk pool back to the system - a worker retiring (P1f), whose pool would
; otherwise be lost with its thread. Every chunk in the pool came from a scope that has already closed, so
; nothing refers to it; a task's sub-scope's chunks are never here, having been spliced into the parent at the
; join rather than given back by their own thread
define void @__olang_pool_drain() {
entry:
  %s = load ptr, ptr @__olang_pool_spare
  store ptr null, ptr @__olang_pool_spare
  %nospare = icmp eq ptr %s, null
  br i1 %nospare, label %classes, label %spare
spare:
  call void @__olang_chunk_release(ptr %s)
  br label %classes
classes:
  %maskptr = getelementptr %olang.pool, ptr @__olang_pool, i32 0, i32 1
  %mask = load i128, ptr %maskptr
  store i128 0, ptr %maskptr
  %bytesptr = getelementptr %olang.pool, ptr @__olang_pool, i32 0, i32 2
  store i64 0, ptr %bytesptr
  %empty = icmp eq i128 %mask, 0
  br i1 %empty, label %done, label %class
class:
  %m = phi i128 [ %mask, %classes ], [ %mrest, %nextclass ]
  %tz = call i128 @llvm.cttz.i128(i128 %m, i1 true)
  %k = trunc i128 %tz to i64
  %slot = getelementptr %olang.pool, ptr @__olang_pool, i32 0, i32 0, i64 %k
  %newest = load ptr, ptr %slot
  store ptr null, ptr %slot
  br label %walk
  ; round the circle once, from the newest back to it
walk:
  %cur = phi ptr [ %newest, %class ], [ %next, %walk ]
  %nextptr = getelementptr %olang.chunk, ptr %cur, i32 0, i32 0
  %next = load ptr, ptr %nextptr
  call void @__olang_chunk_release(ptr %cur)
  %round = icmp eq ptr %next, %newest
  br i1 %round, label %nextclass, label %walk
nextclass:
  %m1 = sub i128 %m, 1
  %mrest = and i128 %m, %m1
  %more = icmp ne i128 %mrest, 0
  br i1 %more, label %class, label %done
done:
  ret void
}

; P2a: a thread the runtime did not start - C's or Java's, in here through an export fn (X13, X14) - ends without
; the runtime being told, and what it kept (its pool, its regions' lists) would be lost with it. So a thread is given
; a value of a key of its own (pthread_key_create) the first time it has to look beyond what it keeps - every thread
; alike, a worker's or the main one's finding nothing left - and the C library runs the key's destructor as the thread
; ends. One in here again after that, from another key's destructor, is given a value again, and so told again
@__olang_end_key = global i64 0
@__olang_end_made = global i64 0 ; 1 made, 2 refused; under @__olang_worker_lock
@__olang_end_told = thread_local(initialexec) global i8 0
define void @__olang_end_tell() noinline {
entry:
  store i8 1, ptr @__olang_end_told
  call i32 @pthread_mutex_lock(ptr @__olang_worker_lock)
  %made0 = load i64, ptr @__olang_end_made
  %new = icmp eq i64 %made0, 0
  br i1 %new, label %make, label %have
make:
  %r = call i32 @pthread_key_create(ptr @__olang_end_key, ptr @__olang_thread_ended)
  %ok = icmp eq i32 %r, 0
  %made1 = select i1 %ok, i64 1, i64 2
  store i64 %made1, ptr @__olang_end_made
  br label %have
have:
  %made = load i64, ptr @__olang_end_made
  %key = load i64, ptr @__olang_end_key
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  %can = icmp eq i64 %made, 1
  br i1 %can, label %set, label %done
set:
  %s = call i32 @pthread_setspecific(i64 %key, ptr @__olang_end_key)
  br label %done
done:
  ret void
}

; std/os ReleaseMemory: what the pools keep of phases that are over given back to the system now, not at the bound or
; a thread's end - the calling thread's own pool (what other threads gave back to it first) and the shared one, where
; finished tasks' chunks wait for whoever needs them. Every pooled chunk came from a closed scope, so nothing refers
; to it. Not drained: what a parked worker keeps (its 1MB batch, and what was given back to its home - results it made
; that its joiner has since let go of)
define void @__olang_pool_trim() {
entry:
  %back = call i1 @__olang_home_drain()
  call void @__olang_pool_drain()
  call void @__olang_region_lists_drain()
  call i32 @pthread_mutex_lock(ptr @__olang_shared_lock)
  br label %each
each:
  %c = call ptr @__olang_pool_oldest(ptr @__olang_shared_pool)
  %none = icmp eq ptr %c, null
  br i1 %none, label %done, label %release
release:
  call void @__olang_pool_unlink(ptr @__olang_shared_pool, ptr %c)
  call void @__olang_chunk_release(ptr %c)
  br label %each
done:
  call void @__olang_shared_publish()
  call i32 @pthread_mutex_unlock(ptr @__olang_shared_lock)
  ret void
}

define void @__olang_thread_ended(ptr %v) {
entry:
  store i8 0, ptr @__olang_end_told
  call void @__olang_pool_drain()
  call void @__olang_region_lists_drain()
  call void @__olang_alt_stack_free()
  ret void
}

; P1: waits for every task on this join block's list, innermost-first is irrelevant here since
; they are concurrent - then folds each task's sub-scopes into the scopes they stood in for (P2),
; which is safe only now that the thread is known to be finished with them.
; P1e: the worker cache. A spawn used to create a thread and the join used to destroy it - ~51us
; and ~8.4KB each, with the stack held until the join, so a join block's peak grew with the TOTAL
; number of spawns run through it rather than with how many were live at once. A finished worker
; parks on a free list instead and the next spawn takes it, so a thread is created once per peak
; concurrency. Every task still gets a thread of its own - this is a cache, not a fixed-size pool,
; which is what keeps a task that blocks (on a nested join, on a mutex) from starving anyone.
; A worker returns itself the moment its task FINISHES, not when the join gets round to noticing.
; Returning at the join frees nothing until the block ends, so a fan-out reuses nothing at all:
; measured at 225s for 100,000 spawns against 5.1s for a fresh thread each time, because 100,000
; workers then sit parked and alive where plain threads had already exited. So the completion flag
; lives in the TASK node, not in the worker, and these two guard it.
@__olang_worker_free = global ptr null
@__olang_worker_lock = global [40 x i8] zeroinitializer
@__olang_task_lock = global [40 x i8] zeroinitializer
@__olang_task_cv = global [48 x i8] zeroinitializer
; P1f: how many workers are parked, guarded by @__olang_worker_lock with the list itself. The cap
; is on the CACHE, never on concurrency: __olang_worker_get still creates a thread unconditionally
; when none is parked, so a live task is never refused one and 1:1 is untouched. That is the whole
; difference from the fixed-size pool this design rejected - a pool bounds how many tasks can RUN,
; which deadlocks on a nested join or a blocking channel; this bounds only how many idle threads
; are kept, which nothing can wait on. 64 is deliberately generous: an ordinary parallel workload
; never reaches it (a 100,000-task fan-out settles at 9 workers), so it clips burst residue only,
; and a tighter cap would thrash - destroying a worker only to recreate it costs the ~51us the
; cache exists to avoid. Accessed atomically (relaxed), always under the lock but for the one read a
; finishing worker makes without it, to guess whether it will park (__olang_pool_share)
@__olang_worker_idle = global i64 0

; the parked loop: take work, run it, report finished, park again. It never exits but by retiring (P1f),
; which is why the chunk pool is not drained per task - the next task on this worker reuses what it keeps.
define internal ptr @__olang_worker_loop(ptr %w) {
entry:
  call void @__olang_thread_init()
; @prof %proftop = call ptr @llvm.frameaddress.p0(i32 0)
; @prof call void @__olang_prof_thread(ptr %proftop)
  ; O1b/P2: this worker's part of the program's scope - every task it runs builds there, and it outlives the worker
  %prog = call ptr @malloc(i64 56)
  call void @__olang_alloc_check(ptr %prog)
  store %olang.scope { ptr null, ptr null, ptr null, ptr @__olang_global_scope, ptr null, ptr null, ptr null }, ptr %prog
  store ptr %prog, ptr @__olang_prog_scope
  call void @__olang_home_take()
  %m = getelementptr %olang.worker, ptr %w, i32 0, i32 5
  %c = getelementptr %olang.worker, ptr %w, i32 0, i32 6
  %st = getelementptr %olang.worker, ptr %w, i32 0, i32 3
  call i32 @pthread_mutex_lock(ptr %m)
  br label %check
check:
  %s = load i64, ptr %st
  %haswork = icmp eq i64 %s, 1
  br i1 %haswork, label %run, label %park
park:
  call i32 @pthread_cond_wait(ptr %c, ptr %m)
  br label %check
run:
  %fnp = getelementptr %olang.worker, ptr %w, i32 0, i32 1
  %fn = load ptr, ptr %fnp
  %envp = getelementptr %olang.worker, ptr %w, i32 0, i32 2
  %env = load ptr, ptr %envp
  %tkp = getelementptr %olang.worker, ptr %w, i32 0, i32 4
  %tk = load ptr, ptr %tkp
  call i32 @pthread_mutex_unlock(ptr %m)
  ; S2: a crash in the task is reported as on any thread, a stack overflow included - once OnCrash has run
  call void @__olang_alt_stack()
  ; P4b: what the task's trampoline returns is the error it lets through to its join (0: none), stored with the
  ; done flag below, under the lock that orders it for the joiner (P8)
  %rv = call ptr %fn(ptr %env)
  %rc = ptrtoint ptr %rv to i64
  ; T19b: the payload its error carries, if any, kept with it - stored below with the error, under the task lock
  %prec = call ptr @__olang_errpay_taken()
  ; O8b: a worker about to park keeps at most a batch of its pool (1MB), the rest going where every thread can take
  ; it - before the task is reported finished, so that what the task gave back is there for whoever its join lets
  ; go on. Not a worker about to retire (P1f), which gives its pool back to the system instead: the load that made
  ; it has passed. Which it will do is decided below, under the lock; this reads the count without it, and a wrong
  ; guess either way only moves a little memory to the other place
  %peek = load atomic i64, ptr @__olang_worker_idle monotonic, align 8
  %willpark = icmp slt i64 %peek, 64
  br i1 %willpark, label %share, label %done
share:
  call void @__olang_pool_share()
  br label %done
  ; the task is finished the moment its call returns - report that first, so a joiner can proceed
done:
  call i32 @pthread_mutex_lock(ptr @__olang_task_lock)
  %ep = getelementptr %olang.task, ptr %tk, i32 0, i32 3
  store i64 %rc, ptr %ep
  %precp = getelementptr %olang.task, ptr %tk, i32 0, i32 4
  store ptr %prec, ptr %precp
  %dp = getelementptr %olang.task, ptr %tk, i32 0, i32 1
  store i64 1, ptr %dp
  call i32 @pthread_cond_broadcast(ptr @__olang_task_cv)
  call i32 @pthread_mutex_unlock(ptr @__olang_task_lock)
  ; then hand this worker straight back, so the very next spawn can have it. Taking the free-list
  ; lock while still holding our own is what stops a spawner racing ahead of the park below: it
  ; needs this mutex to hand over work, and the predicate is re-tested under it either way. The
  ; state is cleared before the list lock is taken for the same reason - push first and a spawner
  ; could hand us work that this store would then wipe, parking us forever with a task lost.
  call i32 @pthread_mutex_lock(ptr %m)
  store i64 0, ptr %st
  call i32 @pthread_mutex_lock(ptr @__olang_worker_lock)
  %nidle = load atomic i64, ptr @__olang_worker_idle monotonic, align 8
  %full = icmp sge i64 %nidle, 64
  br i1 %full, label %retire, label %stay
  ; P1f: enough are parked already, so this one goes away rather than being held for a load that
  ; has passed. Nothing references it - the task node carries the completion flag, not a worker
  ; pointer - so once it is off the list it is ours to release. Its chunk pool goes back to the system
  ; here and nowhere else, which is the one place P2a's drain is still needed now that a worker
  ; normally keeps a little of its pool for the next task and shares the rest.
retire:
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  call i32 @pthread_mutex_unlock(ptr %m)
  call void @__olang_home_retire()
  call void @__olang_pool_drain()
  call void @__olang_region_lists_drain()
  call void @__olang_alt_stack_free()
  call void @free(ptr %w)
; @prof call void @__olang_prof_thread_end()
  ret ptr null
stay:
  %oldf = load ptr, ptr @__olang_worker_free
  %selfn = getelementptr %olang.worker, ptr %w, i32 0, i32 0
  store ptr %oldf, ptr %selfn
  store ptr %w, ptr @__olang_worker_free
  %nidle1 = add i64 %nidle, 1
  store atomic i64 %nidle1, ptr @__olang_worker_idle monotonic, align 8
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  br label %check
}

; takes a parked worker, or builds one. P1c lives here now: a thread the OS declines to create is
; still a broken guarantee, and this is the only place one is created.
define ptr @__olang_worker_get() {
entry:
  call i32 @pthread_mutex_lock(ptr @__olang_worker_lock)
  ; O2c: entry block, though this path returns straight after it - every alloca this compiler emits
  ; is in an entry block, which is worth being an invariant that can be checked mechanically rather
  ; than a rule with an argued-safe exception in it
  %tid = alloca i64
  %top = load ptr, ptr @__olang_worker_free
  %none = icmp eq ptr %top, null
  br i1 %none, label %fresh, label %reuse
reuse:
  %np = getelementptr %olang.worker, ptr %top, i32 0, i32 0
  %nx = load ptr, ptr %np
  store ptr %nx, ptr @__olang_worker_free
  %ni = load atomic i64, ptr @__olang_worker_idle monotonic, align 8
  %ni1 = sub i64 %ni, 1
  store atomic i64 %ni1, ptr @__olang_worker_idle monotonic, align 8
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  ret ptr %top
fresh:
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  %w = call ptr @malloc(i64 128)
  call void @__olang_alloc_check(ptr %w)
  call void @llvm.memset.p0.i64(ptr %w, i8 0, i64 128, i1 false)
  %rc = call i32 @pthread_create(ptr %tid, ptr null, ptr @__olang_worker_loop, ptr %w)
  call void @__olang_task_started(i32 %rc)
  ; nothing ever joins a worker - it parks forever - so detach it rather than leak the descriptor
  %tv = load i64, ptr %tid
  call i32 @pthread_detach(i64 %tv)
  ret ptr %w
}

; split here only to stay under C99's 4095-character string-literal limit
define void @__olang_worker_start(ptr %w, ptr %fn, ptr %env, ptr %tk) {
entry:
  %m = getelementptr %olang.worker, ptr %w, i32 0, i32 5
  %c = getelementptr %olang.worker, ptr %w, i32 0, i32 6
  call i32 @pthread_mutex_lock(ptr %m)
  %fp = getelementptr %olang.worker, ptr %w, i32 0, i32 1
  store ptr %fn, ptr %fp
  %ep = getelementptr %olang.worker, ptr %w, i32 0, i32 2
  store ptr %env, ptr %ep
  %tp = getelementptr %olang.worker, ptr %w, i32 0, i32 4
  store ptr %tk, ptr %tp
  %sp = getelementptr %olang.worker, ptr %w, i32 0, i32 3
  store i64 1, ptr %sp
  call i32 @pthread_cond_broadcast(ptr %c)
  call i32 @pthread_mutex_unlock(ptr %m)
  ret void
}

; waits for ONE task to finish. This is what replaced pthread_join: a cached worker never exits,
; so there is nothing to join and completion is signalled explicitly. It waits on the task rather
; than on the worker because the worker has very likely been handed to somebody else by now.
define void @__olang_task_wait(ptr %tk) {
entry:
  %dp = getelementptr %olang.task, ptr %tk, i32 0, i32 1
  call i32 @pthread_mutex_lock(ptr @__olang_task_lock)
  br label %check
check:
  %d = load i64, ptr %dp
  %fin = icmp eq i64 %d, 1
  br i1 %fin, label %got, label %wait
wait:
  call i32 @pthread_cond_wait(ptr @__olang_task_cv, ptr @__olang_task_lock)
  br label %check
got:
  call i32 @pthread_mutex_unlock(ptr @__olang_task_lock)
  ret void
}

; P4b: returns the error of the task spawned earliest among those that failed, 0 when none did. The list is
; newest first, so the last failure the walk meets is that one. T19b: its payload goes on top of the payload stack
; where the caller takes the failure (keep), else it is dropped - an error of the join block's own is leaving, whose
; record is the one on top, or a failed check unwinds. (__olang_join_tasks, keeping, is the form a compiler before the
; flag calls - the seed's)
define i64 @__olang_join_tasks(ptr %headslot) {
entry:
  %r = call i64 @__olang_join_tasks_keep(ptr %headslot, i1 true)
  ret i64 %r
}

define i64 @__olang_join_tasks_keep(ptr %headslot, i1 %keep) {
entry:
  %head = load ptr, ptr %headslot
  store ptr null, ptr %headslot
  %nonone = icmp eq ptr %head, null
  br i1 %nonone, label %done, label %task
task:
  %cur = phi ptr [ %head, %entry ], [ %tnext, %aftermerge ]
  %acc = phi i64 [ 0, %entry ], [ %acc1, %aftermerge ]
  %accrec = phi ptr [ null, %entry ], [ %accrec1, %aftermerge ]
  call void @__olang_task_wait(ptr %cur)
  %errp = getelementptr %olang.task, ptr %cur, i32 0, i32 3
  %err = load i64, ptr %errp
  %failed = icmp ne i64 %err, 0
  %acc1 = select i1 %failed, i64 %err, i64 %acc
  ; T19b: the payload of the failure kept so far, replaced by a later-walked (earlier-spawned) failure's, dropped
  %recp = getelementptr %olang.task, ptr %cur, i32 0, i32 4
  %rec = load ptr, ptr %recp
  %dropped = select i1 %failed, ptr %accrec, ptr %rec
  call void @__olang_errpay_attach(ptr %dropped, i1 false)
  %accrec1 = select i1 %failed, ptr %rec, ptr %accrec
  %mheadptr = getelementptr %olang.task, ptr %cur, i32 0, i32 2
  %mhead = load ptr, ptr %mheadptr
  %nomerge = icmp eq ptr %mhead, null
  br i1 %nomerge, label %aftermerge, label %merge
merge:
  %m = phi ptr [ %mhead, %task ], [ %mnext, %merge ]
  %srcptr = getelementptr %olang.merge, ptr %m, i32 0, i32 1
  %src = load ptr, ptr %srcptr
  call void @__olang_scope_merge(ptr %src)
  %mnextptr = getelementptr %olang.merge, ptr %m, i32 0, i32 0
  %mnext = load ptr, ptr %mnextptr
  %matend = icmp eq ptr %mnext, null
  br i1 %matend, label %aftermerge, label %merge
aftermerge:
  %tnextptr = getelementptr %olang.task, ptr %cur, i32 0, i32 0
  %tnext = load ptr, ptr %tnextptr
  %tatend = icmp eq ptr %tnext, null
  br i1 %tatend, label %done, label %task
done:
  %res = phi i64 [ 0, %entry ], [ %acc1, %aftermerge ]
  %resrec = phi ptr [ null, %entry ], [ %accrec1, %aftermerge ]
  call void @__olang_errpay_attach(ptr %resrec, i1 %keep)
  ; O8b, O8f: the joiner, too, keeps at most a batch of its pool: what its tasks built comes back to it as the scopes
  ; their stand-ins were folded into close, and the workers that built it ask the shared pool - so a loop of joins
  ; reuses that storage rather than the joiner's pool growing to its bound while the workers ask the system
  call void @__olang_pool_share()
  ret i64 %res
}

; P2: a scope belongs to the thread that builds into it (its owner word). Every scope another thread can reach reaches
; it through a function value - a closure's captured scopes, a Call adapter's instance - or is the program's: a
; task's own scopes are stand-ins, and a scope it is handed is a stand-in too. So a closure that may build into a
; scope it captured asks for it here as its call starts, and builds into what it is given: the scope itself on its
; owner's thread, and anywhere else this thread's own PART of it - a scope linked to the one it is part of and closed
; with it, made the first time this thread builds there (__olang_scope_part). Nothing is checked per allocation, and
; a closure that only reads what it captured asks nothing. The program's scope, or a part of it, is this thread's
; own part of it (@__olang_prog_scope); a stand-in folded already is followed to what it forwards to
; O1b, C11: the program ending normally (main returning, an error escaping it) - the destructors registered with the
; program's scope run, the last registered first (a global holding a value with destructors, what a global's referent
; holds); its storage goes with the process
define void @__olang_prog_end() {
entry:
  call void @__olang_scope_close(ptr @__olang_global_scope)
  ret void
}

define void @__olang_thread_init() {
entry:
  %n = atomicrmw add ptr @__olang_thread_next, i64 2 monotonic, align 8
  %id = inttoptr i64 %n to ptr
  store ptr %id, ptr @__olang_self
  %first = icmp eq i64 %n, 1
  br i1 %first, label %start, label %done
start:
  call void @__olang_core_init()
  br label %done
done:
  ret void
}

define ptr @__olang_scope_mine(ptr %s) alwaysinline {
entry:
  %op = getelementptr %olang.scope, ptr %s, i32 0, i32 3
  %o = load atomic ptr, ptr %op monotonic, align 8
  %me = load ptr, ptr @__olang_self
  %own = icmp eq ptr %o, %me
  br i1 %own, label %mine, label %slow
mine:
  ret ptr %s
slow:
  %r = call ptr @__olang_scope_mine_slow(ptr %s)
  ret ptr %r
}

; a closure's captured scope as its call starts (cgFunctionIn): null is the program's (cgClosure)
define ptr @__olang_capture_scope(ptr %s) alwaysinline {
entry:
  %isprog = icmp eq ptr %s, null
  br i1 %isprog, label %prog, label %mine
prog:
  %p = load ptr, ptr @__olang_prog_scope
  ret ptr %p
mine:
  %m = call ptr @__olang_scope_mine(ptr %s)
  ret ptr %m
}

define ptr @__olang_scope_mine_slow(ptr %s0) noinline {
entry:
  %me = load ptr, ptr @__olang_self
  br label %loop
loop:
  %s = phi ptr [ %s0, %entry ], [ %fwd, %forward ]
  %op = getelementptr %olang.scope, ptr %s, i32 0, i32 3
  %o = load atomic ptr, ptr %op acquire, align 8
  %own = icmp eq ptr %o, %me
  br i1 %own, label %mine, label %c1
mine:
  ret ptr %s
  ; reached from no other thread yet: its opener's, which is this one - a scope only ever reaches another thread
  ; once its owner is set (__olang_scope_escape, __olang_standin)
c1:
  %unclaimed = icmp eq ptr %o, null
  br i1 %unclaimed, label %claim, label %c2
claim:
  store atomic ptr %me, ptr %op monotonic, align 8
  ret ptr %s
c2:
  %isprog = icmp eq ptr %o, @__olang_global_scope
  br i1 %isprog, label %prog, label %c3
prog:
  %p = load ptr, ptr @__olang_prog_scope
  ret ptr %p
c3:
  %isfwd = icmp eq ptr %o, @__olang_fwd_chunk
  br i1 %isfwd, label %forward, label %up
forward:
  %tp = getelementptr %olang.scope, ptr %s, i32 0, i32 2
  %fwd = load ptr, ptr %tp
  br label %loop
  ; another thread's: the scope at the top of what it stands in for or is part of, which is closed last
up:
  %r = phi ptr [ %s, %c3 ], [ %rp, %up ]
  %pp = getelementptr %olang.scope, ptr %r, i32 0, i32 5
  %rp = load ptr, ptr %pp
  %top = icmp eq ptr %rp, null
  br i1 %top, label %atroot, label %up
atroot:
  %rop = getelementptr %olang.scope, ptr %r, i32 0, i32 3
  %ro = load atomic ptr, ptr %rop acquire, align 8
  %rown = icmp eq ptr %ro, %me
  br i1 %rown, label %rootmine, label %rootprog
rootmine:
  ret ptr %r
rootprog:
  ; (no stand-in is made for the program's scope - __olang_standin - so none is reached here)
  %risprog = icmp eq ptr %ro, @__olang_global_scope
  br i1 %risprog, label %prog, label %part
part:
  %f = call ptr @__olang_scope_part(ptr %r, ptr %me)
  ret ptr %f
}

; this thread's part of r, made and linked the first time: the parts are a list only ever pushed onto until r closes,
; so finding one takes no lock
define ptr @__olang_scope_part(ptr %r, ptr %me) noinline {
entry:
  %lp = getelementptr %olang.scope, ptr %r, i32 0, i32 4
  %first = load atomic ptr, ptr %lp acquire, align 8
  br label %look
look:
  %n = phi ptr [ %first, %entry ], [ %nn, %next ]
  %end = icmp eq ptr %n, null
  br i1 %end, label %make, label %check
check:
  %nop = getelementptr %olang.scope, ptr %n, i32 0, i32 3
  %no = load atomic ptr, ptr %nop monotonic, align 8
  %hit = icmp eq ptr %no, %me
  br i1 %hit, label %found, label %next
found:
  ret ptr %n
next:
  %nlp = getelementptr %olang.scope, ptr %n, i32 0, i32 4
  %nn = load ptr, ptr %nlp
  br label %look
make:
  %f = call ptr @malloc(i64 56)
  call void @__olang_alloc_check(ptr %f)
  store %olang.scope zeroinitializer, ptr %f
  %fo = getelementptr %olang.scope, ptr %f, i32 0, i32 3
  store atomic ptr %me, ptr %fo monotonic, align 8
  %fp = getelementptr %olang.scope, ptr %f, i32 0, i32 5
  store ptr %r, ptr %fp
  %fl = getelementptr %olang.scope, ptr %f, i32 0, i32 4
  br label %push
push:
  %old = load atomic ptr, ptr %lp monotonic, align 8
  store ptr %old, ptr %fl
  %pair = cmpxchg ptr %lp, ptr %old, ptr %f release monotonic
  %ok = extractvalue { ptr, i1 } %pair, 1
  br i1 %ok, label %done, label %push
done:
  ret ptr %f
}

; a closure is being made capturing s, or a Call adapter for an instance in it (cgClosure): s may now reach
; another thread, so it is claimed for this one - its opener, or the task a stand-in was made for
define void @__olang_scope_escape(ptr %s) alwaysinline {
entry:
  %op = getelementptr %olang.scope, ptr %s, i32 0, i32 3
  %o = load atomic ptr, ptr %op monotonic, align 8
  %un = icmp eq ptr %o, null
  br i1 %un, label %claim, label %done
claim:
  %me = load ptr, ptr @__olang_self
  store atomic ptr %me, ptr %op monotonic, align 8
  br label %done
done:
  ret void
}

; a task's private stand-in for parent, made in parent itself on the spawner's thread: a closure the task makes may
; hold it past the join, where it forwards to parent (__olang_scope_merge), so it lives as long as parent does.
; None for the program's scope: a task builds into its worker's own part of that (null, which the task's
; trampoline reads as the program's scope as the worker reaches it)
define ptr @__olang_standin(ptr %parent0) {
entry:
  %p = call ptr @__olang_scope_mine(ptr %parent0)
  %op = getelementptr %olang.scope, ptr %p, i32 0, i32 3
  %o = load atomic ptr, ptr %op monotonic, align 8
  %isprog = icmp eq ptr %o, @__olang_global_scope
  br i1 %isprog, label %prog, label %make
prog:
  ret ptr null
make:
  %sub = call ptr @__olang_scope_alloc_a(ptr %p, i64 56, i64 8)
  store %olang.scope zeroinitializer, ptr %sub
  %pp = getelementptr %olang.scope, ptr %sub, i32 0, i32 5
  store ptr %p, ptr %pp
  ret ptr %sub
}

; P2b: a task's stand-in for parent made in home, the join block's own scope, which closes once the join has folded it
; back (__olang_scope_merge) - so a join costs what it builds into parent and nothing else, however often it runs (one
; made in parent, as __olang_standin makes it, stayed there until parent closed: 56 bytes a join a loop of joins kept
; for good). What may hold a stand-in past its join holds its keeper instead (__olang_scope_hold), made in the stand-in's
; own storage, which the fold hands to parent. None for the program's scope, as __olang_standin
define ptr @__olang_standin_in(ptr %parent0, ptr %home) {
entry:
  %p = call ptr @__olang_scope_mine(ptr %parent0)
  %op = getelementptr %olang.scope, ptr %p, i32 0, i32 3
  %o = load atomic ptr, ptr %op monotonic, align 8
  %isprog = icmp eq ptr %o, @__olang_global_scope
  br i1 %isprog, label %prog, label %make
prog:
  ret ptr null
make:
  %sub = call ptr @__olang_scope_alloc_a(ptr %home, i64 56, i64 8)
  store %olang.scope zeroinitializer, ptr %sub
  %mp = getelementptr %olang.scope, ptr %sub, i32 0, i32 4
  store ptr @__olang_standin_mark, ptr %mp
  %pp = getelementptr %olang.scope, ptr %sub, i32 0, i32 5
  store ptr %p, ptr %pp
  ret ptr %sub
}

; O8d, P2: a task's scope that is the region its spawner made for the task's result (lower.spawnLets) - the region itself,
; which the task alone builds into until the join's wait (the spawner reads nothing of it before then); any other a
; stand-in, as __olang_standin_in makes one. The join's fold passes over a region (__olang_scope_merge). whole is false
; where the region's making was guarded and its place is not decided sole: parent is then the region's own parent,
; which may be a region the spawner builds in too (a caller's, given as the result's scope)
define ptr @__olang_standin_or(ptr %parent, ptr %home, i1 %whole) {
entry:
  br i1 %whole, label %look, label %sub
look:
  %h = load ptr, ptr %parent
  %isreg = icmp eq ptr %h, @__olang_region_chunk
  br i1 %isreg, label %reg, label %sub
reg:
  ret ptr %parent
sub:
  %s = call ptr @__olang_standin_in(ptr %parent, ptr %home)
  ret ptr %s
}

; O8d, P2: on the task's thread, a region handed to it whole (__olang_standin_or) named as made by this thread: what the
; task builds there comes from this thread's storage, which the region's release gives back here (__olang_close_kids)
define void @__olang_region_adopt(ptr %s) {
entry:
  %none = icmp eq ptr %s, null
  br i1 %none, label %done, label %look
look:
  %h = load ptr, ptr %s
  %isreg = icmp eq ptr %h, @__olang_region_chunk
  br i1 %isreg, label %own, label %done
own:
  %mkp = getelementptr %olang.region, ptr %s, i32 0, i32 8
  %home = load ptr, ptr @__olang_home
  store ptr %home, ptr %mkp
  br label %done
done:
  ret void
}

; P2b: scope s as something that may outlive a task holds it - a closure's captured scope, a generator's home, a scope
; handle kept in a place: s itself, but for a stand-in made in its join's scope, its KEEPER - a forwarder made once, in
; the stand-in's own storage, to the stand-in while the task runs and to what it stood in for once folded (as a stand-in
; made in its parent forwards itself). Its storage goes to the parent at the fold, so the keeper lives as long as what
; holds it can. Called on the thread that builds into s
define ptr @__olang_scope_hold(ptr %s) alwaysinline {
entry:
  %none = icmp eq ptr %s, null
  br i1 %none, label %plain, label %look
look:
  ; atomic: on a scope that is no stand-in this word is its parts list, which other threads push onto (__olang_scope_part)
  %mp = getelementptr %olang.scope, ptr %s, i32 0, i32 4
  %m = load atomic ptr, ptr %mp monotonic, align 8
  %fresh = icmp eq ptr %m, @__olang_standin_mark
  br i1 %fresh, label %make, label %kept
kept:
  %mi = ptrtoint ptr %m to i64
  %bit = and i64 %mi, 1
  %has = icmp ne i64 %bit, 0
  br i1 %has, label %keeper, label %plain
keeper:
  %ki = and i64 %mi, -2
  %k = inttoptr i64 %ki to ptr
  ret ptr %k
make:
  %f = call ptr @__olang_standin_keeper(ptr %s)
  ret ptr %f
plain:
  ret ptr %s
}

define ptr @__olang_standin_keeper(ptr %s) noinline {
entry:
  %f = call ptr @__olang_scope_alloc_a(ptr %s, i64 56, i64 8)
  store %olang.scope { ptr @__olang_fwd_chunk, ptr null, ptr null, ptr @__olang_fwd_chunk, ptr null, ptr null, ptr null }, ptr %f
  %tp = getelementptr %olang.scope, ptr %f, i32 0, i32 2
  store ptr %s, ptr %tp
  %fi = ptrtoint ptr %f to i64
  %tag = or i64 %fi, 1
  %t = inttoptr i64 %tag to ptr
  %mp = getelementptr %olang.scope, ptr %s, i32 0, i32 4
  store ptr %t, ptr %mp
  ret ptr %f
}

; P2b: the regions made in a stand-in (its kids) handed to dst as it is folded - closed with dst, after its destructors,
; as dst's own are; each names dst as its parent (and owner, as __olang_region_make names it) from now on - atomic, the
; owner last, as a task still running may be reading the two (__olang_grow_in_place)
define void @__olang_kids_move(ptr %src, ptr %dst) {
entry:
  %skp = getelementptr %olang.scope, ptr %src, i32 0, i32 6
  %first = load ptr, ptr %skp
  %none = icmp eq ptr %first, null
  br i1 %none, label %done, label %prep
prep:
  %dhp = getelementptr %olang.scope, ptr %dst, i32 0, i32 0
  %dh = load ptr, ptr %dhp
  %dreg = icmp eq ptr %dh, @__olang_region_chunk
  %owner = select i1 %dreg, ptr null, ptr %dst
  br label %walk
walk:
  %r = phi ptr [ %first, %prep ], [ %nx, %step ]
  %pp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  store atomic ptr %dst, ptr %pp monotonic, align 8
  %op = getelementptr %olang.region, ptr %r, i32 0, i32 6
  %o = load ptr, ptr %op
  %wassrc = icmp eq ptr %o, %src
  br i1 %wassrc, label %reown, label %owned
reown:
  store atomic ptr %owner, ptr %op release, align 8
  br label %owned
owned:
  %np = getelementptr %olang.region, ptr %r, i32 0, i32 3
  %nx = load ptr, ptr %np
  %last = icmp eq ptr %nx, null
  br i1 %last, label %splice, label %step
step:
  br label %walk
splice:
  %dkp = getelementptr %olang.scope, ptr %dst, i32 0, i32 6
  %dfirst = load ptr, ptr %dkp
  store ptr %dfirst, ptr %np
  %dhas = icmp ne ptr %dfirst, null
  br i1 %dhas, label %back, label %head
back:
  %bp = getelementptr %olang.region, ptr %dfirst, i32 0, i32 2
  store ptr %r, ptr %bp
  br label %head
head:
  store ptr %first, ptr %dkp
  store ptr null, ptr %skp
  br label %done
done:
  ret void
}

; O29: each chunk of a list, from head to its end, named as held by scope o
define void @__olang_chunks_own(ptr %head, ptr %o) {
entry:
  br label %loop
loop:
  %c = phi ptr [ %head, %entry ], [ %n, %step ]
  %end = icmp eq ptr %c, null
  br i1 %end, label %done, label %step
step:
  %op = getelementptr %olang.chunk, ptr %c, i32 0, i32 6
  store ptr %o, ptr %op
  %np = getelementptr %olang.chunk, ptr %c, i32 0, i32 0
  %n = load ptr, ptr %np
  br label %loop
done:
  ret void
}

; P2: every part other threads made of a scope closing - their destructors ahead of the scope's own, their chunks
; with its: spliced into what the scope holds (which it then reclaims as ever), each part's header freed. Takes and
; gives back the scope's lists as values, so that the scope's header never escapes into the call
define { ptr, ptr, ptr } @__olang_scope_fold_parts(ptr %first, ptr %dh0, ptr %h0, ptr %t0) noinline {
entry:
  br label %part
part:
  %n = phi ptr [ %first, %entry ], [ %nn, %chunked ]
  %dh = phi ptr [ %dh0, %entry ], [ %dh2, %chunked ]
  %h = phi ptr [ %h0, %entry ], [ %h2, %chunked ]
  %t = phi ptr [ %t0, %entry ], [ %t2, %chunked ]
  %nlp = getelementptr %olang.scope, ptr %n, i32 0, i32 4
  %nn = load ptr, ptr %nlp
  %ndp = getelementptr %olang.scope, ptr %n, i32 0, i32 1
  %nd = load ptr, ptr %ndp
  %nodt = icmp eq ptr %nd, null
  br i1 %nodt, label %dtored, label %dwalk
dwalk:
  %dc = phi ptr [ %nd, %part ], [ %dnx, %dwalk ]
  %dnp = getelementptr %olang.dtornode, ptr %dc, i32 0, i32 0
  %dnx = load ptr, ptr %dnp
  %dend = icmp eq ptr %dnx, null
  br i1 %dend, label %dsplice, label %dwalk
dsplice:
  store ptr %dh, ptr %dnp
  call void @__olang_dtor_head(ptr %dh, ptr %dnp)
  br label %dtored
dtored:
  %dh2 = phi ptr [ %dh, %part ], [ %nd, %dsplice ]
  %nhp = getelementptr %olang.scope, ptr %n, i32 0, i32 0
  %nh = load ptr, ptr %nhp
  %noch = icmp eq ptr %nh, null
  br i1 %noch, label %chunked, label %csplice
csplice:
  ; O29: the part's chunks name its root from now on - the part's header is freed below
  %rootp = getelementptr %olang.scope, ptr %n, i32 0, i32 5
  %root = load ptr, ptr %rootp
  call void @__olang_chunks_own(ptr %nh, ptr %root)
  %ntp = getelementptr %olang.scope, ptr %n, i32 0, i32 2
  %nt = load ptr, ptr %ntp
  %ntn = getelementptr %olang.chunk, ptr %nt, i32 0, i32 0
  store ptr %h, ptr %ntn
  %wasempty = icmp eq ptr %h, null
  %tn = select i1 %wasempty, ptr %nt, ptr %t
  br label %chunked
chunked:
  %h2 = phi ptr [ %h, %dtored ], [ %nh, %csplice ]
  %t2 = phi ptr [ %t, %dtored ], [ %tn, %csplice ]
  ; O8d: the regions made in the part go with its root, as a stand-in's go with what it stood in for (__olang_kids_move)
  ; - the part's header is freed below, and a region's parent word must name a header that is still there
  %krootp = getelementptr %olang.scope, ptr %n, i32 0, i32 5
  %kroot = load ptr, ptr %krootp
  call void @__olang_kids_move(ptr %n, ptr %kroot)
  call void @free(ptr %n)
  %more = icmp ne ptr %nn, null
  br i1 %more, label %part, label %out
out:
  %r0 = insertvalue { ptr, ptr, ptr } undef, ptr %dh2, 0
  %r1 = insertvalue { ptr, ptr, ptr } %r0, ptr %h2, 1
  %r2 = insertvalue { ptr, ptr, ptr } %r1, ptr %t2, 2
  ret { ptr, ptr, ptr } %r2
}

; walks the open-scope chain down to %mark, waiting for each join block's tasks before reclaiming
; the arena they may still be holding (P1b), then running that scope's destructors. Closing a
; scope that was never entered is a no-op, and so is joining a null task list, so nothing here
; needs to know which blocks were actually reached.
define void @__olang_unwind_to(ptr %mark) {
entry:
  br label %loop
loop:
  %cur = load ptr, ptr @__olang_unwind_top
  %atmark = icmp eq ptr %cur, %mark
  %atnull = icmp eq ptr %cur, null
  %stop = or i1 %atmark, %atnull
  br i1 %stop, label %done, label %step
step:
  %jslot = getelementptr %olang.unwind, ptr %cur, i32 0, i32 2
  %j = load ptr, ptr %jslot
  %nojoin = icmp eq ptr %j, null
  br i1 %nojoin, label %closeit, label %joinit
joinit:
  call i64 @__olang_join_tasks_keep(ptr %j, i1 false)
  br label %closeit
closeit:
  %sslot = getelementptr %olang.unwind, ptr %cur, i32 0, i32 1
  %s = load ptr, ptr %sslot
  call void @__olang_scope_close(ptr %s)
  %pslot = getelementptr %olang.unwind, ptr %cur, i32 0, i32 0
  %p = load ptr, ptr %pslot
  store ptr %p, ptr @__olang_unwind_top
  br label %loop
done:
  ret void
}

; prepends one { instance, dtorFn } node onto scope's own dtor list - walked in
; @__olang_scope_close below, in the same LIFO order registration happens in, right before that
; scope's chunks are reclaimed. The node is bump-allocated out of the scope's OWN arena rather than
; given its own @malloc: the arena strictly outlives every node it holds (the dtor walk runs before
; any chunk is reclaimed) and is returned to the pool wholesale, so this turns a malloc/free pair
; per registered instance into a pointer bump and nothing at all. LLVM cannot make this change
; itself - the node escapes into a list reachable from the scope, so it can prove nothing about it.
define void @__olang_scope_register_dtor(ptr %scope0, ptr %instance, ptr %dtorFn) {
entry:
  %scope = call ptr @__olang_scope_mine(ptr %scope0)
  %hp = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %h = load ptr, ptr %hp
  %inregion = icmp eq ptr %h, @__olang_region_chunk
  br i1 %inregion, label %region, label %plain
plain:
  %node = call ptr @__olang_scope_alloc_a(ptr %scope, i64 32, i64 8)
  call void @__olang_scope_push_dtor(ptr %scope, ptr %node, ptr %instance, ptr %dtorFn)
  ret void
region:
  call void @__olang_region_register_dtor(ptr %scope, ptr %instance, ptr %dtorFn)
  ret void
}

; C9b, O15: an instance in a region made in a scope that is no region (its owner) is registered in that scope's list -
; so the scope's close runs it in construction order with everything else - and on the region's own chain, which a
; release of the region runs first. The node lives in the region, freed with it once unlinked. Out of line, so the
; plain path above stays small enough to inline where an instance is made
define void @__olang_region_register_dtor(ptr %scope, ptr %instance, ptr %dtorFn) noinline {
entry:
  %ownp = getelementptr %olang.region, ptr %scope, i32 0, i32 6
  %own = load ptr, ptr %ownp
  %nested = icmp eq ptr %own, null
  br i1 %nested, label %plain, label %owner
  ; ...a region made in another region has no owner: its instances are registered in it, and destructed as it closes
plain:
  %node = call ptr @__olang_scope_alloc_a(ptr %scope, i64 32, i64 8)
  call void @__olang_scope_push_dtor(ptr %scope, ptr %node, ptr %instance, ptr %dtorFn)
  ret void
owner:
  %rnode = call ptr @__olang_scope_alloc_a(ptr %scope, i64 40, i64 8)
  call void @__olang_scope_push_dtor(ptr %own, ptr %rnode, ptr %instance, ptr %dtorFn)
  %dnp = getelementptr %olang.region, ptr %scope, i32 0, i32 5
  %dn = load ptr, ptr %dnp
  %rnp = getelementptr %olang.dtornode, ptr %rnode, i32 0, i32 4
  store ptr %dn, ptr %rnp
  store ptr %rnode, ptr %dnp
  ret void
}

; a list of registrations given a new place pointing at its first node (a splice, a fold): that node's pprev (C9b)
define void @__olang_dtor_head(ptr %node, ptr %at) alwaysinline {
entry:
  %has = icmp ne ptr %node, null
  br i1 %has, label %fix, label %done
fix:
  %ppp = getelementptr %olang.dtornode, ptr %node, i32 0, i32 3
  store ptr %at, ptr %ppp
  br label %done
done:
  ret void
}

; a registration taken off the list it is in (C9b): through its pprev, in O(1)
define void @__olang_dtor_unlink(ptr %node) {
entry:
  %ppp = getelementptr %olang.dtornode, ptr %node, i32 0, i32 3
  %pp = load ptr, ptr %ppp
  %np = getelementptr %olang.dtornode, ptr %node, i32 0, i32 0
  %n = load ptr, ptr %np
  store ptr %n, ptr %pp
  %has = icmp ne ptr %n, null
  br i1 %has, label %fix, label %done
fix:
  %nppp = getelementptr %olang.dtornode, ptr %n, i32 0, i32 3
  store ptr %pp, ptr %nppp
  br label %done
done:
  ret void
}

; ...the node given, allocated by its caller
define void @__olang_scope_push_dtor(ptr %scope0, ptr %node, ptr %instance, ptr %dtorFn) {
entry:
  %scope = call ptr @__olang_scope_mine(ptr %scope0)
  %dheadptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 1
  %oldhead = load ptr, ptr %dheadptr
  %nextptr = getelementptr %olang.dtornode, ptr %node, i32 0, i32 0
  store ptr %oldhead, ptr %nextptr
  %instptr = getelementptr %olang.dtornode, ptr %node, i32 0, i32 1
  store ptr %instance, ptr %instptr
  %fnptr = getelementptr %olang.dtornode, ptr %node, i32 0, i32 2
  store ptr %dtorFn, ptr %fnptr
  %ppptr = getelementptr %olang.dtornode, ptr %node, i32 0, i32 3
  store ptr %dheadptr, ptr %ppptr
  %hadhead = icmp ne ptr %oldhead, null
  br i1 %hadhead, label %fixold, label %link
fixold:
  %oldpp = getelementptr %olang.dtornode, ptr %oldhead, i32 0, i32 3
  store ptr %nextptr, ptr %oldpp
  br label %link
link:
  store ptr %node, ptr %dheadptr
  ret void
}

; REGIONS (O8d, docs/memory.md 3.4): storage a sole place's value is built in, freed at once when the place lets go of
; it - what the scope pass's early freeing (compiler/free.olang) has lowering make. A region is a scope of its own
; (%olang.region): a kid of the scope its value would otherwise have been built in, closed with that scope unless
; released first. Everything allocated in it has a word before it naming the region, so the region of any object built
; there is found from the object alone (__olang_region_or, __olang_region_release) - the values a sole place holds are
; always such objects, null, or constant data, whose word before is zero (emit writes every constant so). Allocating
; into a region takes the scope's slow path: its outer header's head is @__olang_region_chunk, which has no room, and
; its tail names the region, as a forwarding stand-in's names what it forwards to - so the fast path of every other
; scope is what it was, and a function's scope header never escapes into the call
;   outer - the scope every allocation names (the region's address), with its destructors and its own kids
;   inner - the arena its allocations come from
;   prev, next - its neighbours in its parent's kids; parent - the scope it is a kid of, until released
;   dn - the registrations made for its instances (C9b), newest first: each also in its owner's list, which runs it at
;        the owner's close unless a release of this region runs it first
;   owner - its parent where that is no region, else null (a region in a region registers its instances in itself)
; %olang.region: its fields are said with the region functions below
@__olang_region_chunk = global %olang.chunk zeroinitializer

; the headers and first blocks of regions closed on this thread, kept for its next regions rather than given to the C
; allocator and asked of it again - early freeing makes a region per value a sole place lets go of, and a malloc'd
; header and block each was about half of what such a loop cost: a list of headers (at most 256 kept) and a list of
; blocks per size (a first block is 256 to 2240 bytes, 64 apart: 32 sizes), each linked through its first word; a
; retiring worker gives the headers back and its blocks to every thread (__olang_region_lists_drain)
@__olang_rfree_hdr = thread_local(initialexec) global ptr null
@__olang_rfree_nhdr = thread_local(initialexec) global i64 0
@__olang_rfree_blk = thread_local(initialexec) global [32 x ptr] zeroinitializer

; a region's header: one this thread kept, else the C allocator's
define ptr @__olang_region_hdr_new() {
entry:
  %h = load ptr, ptr @__olang_rfree_hdr
  %none = icmp eq ptr %h, null
  br i1 %none, label %fresh, label %reuse
reuse:
  %next = load ptr, ptr %h
  store ptr %next, ptr @__olang_rfree_hdr
  %n = load i64, ptr @__olang_rfree_nhdr
  %n1 = sub i64 %n, 1
  store i64 %n1, ptr @__olang_rfree_nhdr
  ret ptr %h
fresh:
  %r = call ptr @malloc(i64 168)
  call void @__olang_alloc_check(ptr %r)
  ret ptr %r
}

; a closed region's header kept for the next, or given back where 256 are kept already
define void @__olang_region_hdr_free(ptr %r) {
entry:
  %n = load i64, ptr @__olang_rfree_nhdr
  %full = icmp uge i64 %n, 256
  br i1 %full, label %give, label %keep
keep:
  %h = load ptr, ptr @__olang_rfree_hdr
  store ptr %h, ptr %r
  store ptr %r, ptr @__olang_rfree_hdr
  %n1 = add i64 %n, 1
  store i64 %n1, ptr @__olang_rfree_nhdr
  ret void
give:
  call void @free(ptr %r)
  ret void
}

; a region's first block of bbytes (256 to 2240, a multiple of 64): one this thread kept, else one a retired thread
; left, else carved from this thread's slab of its size (O29: so that its header, which names its region, is found from
; any address in it) - a slot of blocks of one size, a new one taken when it is full; the C allocator's only where no
; slot is left
@__olang_slab_cur = thread_local(initialexec) global [32 x ptr] zeroinitializer
@__olang_rshared_blk = global [32 x ptr] zeroinitializer
define ptr @__olang_region_blk_new(i64 %bbytes) {
entry:
  %q = lshr i64 %bbytes, 6
  %k = sub i64 %q, 4
  %slot = getelementptr [32 x ptr], ptr @__olang_rfree_blk, i64 0, i64 %k
  %b = load ptr, ptr %slot
  %none = icmp eq ptr %b, null
  br i1 %none, label %returned, label %reuse
  ; O8f: blocks of this thread's regions other threads released, given back to its home (__olang_home_drain)
returned:
  %gotback = call i1 @__olang_home_drain()
  br i1 %gotback, label %again, label %shared
again:
  %b2 = load ptr, ptr %slot
  %none2 = icmp eq ptr %b2, null
  br i1 %none2, label %shared, label %reuse
reuse:
  %bb = phi ptr [ %b, %entry ], [ %b2, %again ]
  %next = load ptr, ptr %bb
  store ptr %next, ptr %slot
  ret ptr %bb
shared:
  %shp = getelementptr [32 x ptr], ptr @__olang_rshared_blk, i64 0, i64 %k
  %sh0 = load atomic ptr, ptr %shp monotonic, align 8
  %noshared = icmp eq ptr %sh0, null
  br i1 %noshared, label %carve, label %lock
lock:
  call i32 @pthread_mutex_lock(ptr @__olang_slot_lock)
  %sh = load ptr, ptr %shp
  %stillnone = icmp eq ptr %sh, null
  br i1 %stillnone, label %unlocked, label %take
take:
  %shn = load ptr, ptr %sh
  store atomic ptr %shn, ptr %shp monotonic, align 8
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret ptr %sh
unlocked:
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  br label %carve
carve:
  %curp = getelementptr [32 x ptr], ptr @__olang_slab_cur, i64 0, i64 %k
  %cur = load ptr, ptr %curp
  %nocur = icmp eq ptr %cur, null
  br i1 %nocur, label %newslab, label %room
room:
  %usedp = getelementptr %olang.chunk, ptr %cur, i32 0, i32 1
  %used = load i64, ptr %usedp
  %after = add i64 %used, %bbytes
  %fits = icmp ule i64 %after, 131072
  br i1 %fits, label %cut, label %newslab
cut:
  store i64 %after, ptr %usedp
  %blk = getelementptr i8, ptr %cur, i64 %used
  ret ptr %blk
newslab:
  %s = call ptr @__olang_slot_take()
  %noslot = icmp eq ptr %s, null
  br i1 %noslot, label %fresh, label %whole
whole:
  %committed = call i1 @__olang_slot_commit(ptr %s, i64 131072)
  br i1 %committed, label %init, label %fresh
init:
  %sused = getelementptr %olang.chunk, ptr %s, i32 0, i32 1
  %first = add i64 %bbytes, 64
  store i64 %first, ptr %sused
  %scap = getelementptr %olang.chunk, ptr %s, i32 0, i32 2
  store i64 %bbytes, ptr %scap
  %sclass = getelementptr %olang.chunk, ptr %s, i32 0, i32 5
  store i64 -2, ptr %sclass
  store ptr %s, ptr %curp
  %sblk = getelementptr i8, ptr %s, i64 64
  ret ptr %sblk
fresh:
  %m = call ptr @aligned_alloc(i64 64, i64 %bbytes)
  call void @__olang_alloc_check(ptr %m)
  ; (entered in the large table, as a chunk from aligned_alloc is, so that its region is found from an address in it
  ; - O29, and a part region's release, O8f; such a block is kept for the next region, never given back)
  call void @__olang_large_add(ptr %m, i64 %bbytes)
  ret ptr %m
}

; a closed region's first block (its capacity says its size) kept for the next - a slab's block is never given back
; to the system on its own, as a block of the C allocator's seldom was
define void @__olang_region_blk_free(ptr %b) {
entry:
  %capp = getelementptr %olang.chunk, ptr %b, i32 0, i32 2
  %cap = load i64, ptr %capp
  %bytes = add i64 %cap, 64
  %q = lshr i64 %bytes, 6
  %k = sub i64 %q, 4
  %slot = getelementptr [32 x ptr], ptr @__olang_rfree_blk, i64 0, i64 %k
  %h = load ptr, ptr %slot
  store ptr %h, ptr %b
  store ptr %b, ptr %slot
  ret void
}

; everything this thread kept for its regions given up - a worker retiring (P2a): the headers to the C allocator, the
; blocks to the lists every thread takes from
define void @__olang_region_lists_drain() {
entry:
  %h0 = load ptr, ptr @__olang_rfree_hdr
  store ptr null, ptr @__olang_rfree_hdr
  store i64 0, ptr @__olang_rfree_nhdr
  br label %hdrs
hdrs:
  %h = phi ptr [ %h0, %entry ], [ %hn, %hfree ]
  %hend = icmp eq ptr %h, null
  br i1 %hend, label %lock, label %hfree
hfree:
  %hn = load ptr, ptr %h
  call void @free(ptr %h)
  br label %hdrs
lock:
  call i32 @pthread_mutex_lock(ptr @__olang_slot_lock)
  br label %sizes
sizes:
  %k = phi i64 [ 0, %lock ], [ %k1, %blkdone ]
  %kend = icmp eq i64 %k, 32
  br i1 %kend, label %done, label %size
size:
  %slot = getelementptr [32 x ptr], ptr @__olang_rfree_blk, i64 0, i64 %k
  %b0 = load ptr, ptr %slot
  store ptr null, ptr %slot
  %shp = getelementptr [32 x ptr], ptr @__olang_rshared_blk, i64 0, i64 %k
  br label %blks
blks:
  %b = phi ptr [ %b0, %size ], [ %bn, %bmove ]
  %bend = icmp eq ptr %b, null
  br i1 %bend, label %blkdone, label %bmove
bmove:
  %bn = load ptr, ptr %b
  %sh = load ptr, ptr %shp
  store ptr %sh, ptr %b
  store atomic ptr %b, ptr %shp monotonic, align 8
  br label %blks
blkdone:
  %k1 = add i64 %k, 1
  br label %sizes
done:
  call i32 @pthread_mutex_unlock(ptr @__olang_slot_lock)
  ret void
}

; a new region, a kid of parent: empty, closed with parent unless released before
define ptr @__olang_region_make(ptr %parent0) noinline {
entry:
  %r = call ptr @__olang_region_hdr_new()
  call void @llvm.memset.p0.i64(ptr %r, i8 0, i64 168, i1 false)
  store ptr @__olang_region_chunk, ptr %r
  ; gap 19: one made in a slot scope (a callee building a text where its result goes, an element of text's slot) is a
  ; kid of the scope that slot scope builds into, marked (its flag 2) so that the slot's let-go releases it
  ; (__olang_slot_release); a part region made there has its flag rewritten (__olang_region_make_part)
  %p0h = load ptr, ptr %parent0
  %inslot = icmp eq ptr %p0h, @__olang_slot_chunk
  %p0t = getelementptr %olang.scope, ptr %parent0, i32 0, i32 2
  %under = load ptr, ptr %p0t
  %parent = select i1 %inslot, ptr %under, ptr %parent0
  %mark = zext i1 %inslot to i64
  %mark2 = shl i64 %mark, 1
  %flagp = getelementptr %olang.region, ptr %r, i32 0, i32 7
  store i64 %mark2, ptr %flagp
  %mkp = getelementptr %olang.region, ptr %r, i32 0, i32 8
  %home = load ptr, ptr @__olang_home
  store ptr %home, ptr %mkp
  %tailp = getelementptr %olang.scope, ptr %r, i32 0, i32 2
  store ptr %r, ptr %tailp
  %kp = getelementptr %olang.scope, ptr %parent, i32 0, i32 6
  %first = load ptr, ptr %kp
  %np = getelementptr %olang.region, ptr %r, i32 0, i32 3
  store ptr %first, ptr %np
  %has = icmp ne ptr %first, null
  br i1 %has, label %link, label %head
link:
  %fpp = getelementptr %olang.region, ptr %first, i32 0, i32 2
  store ptr %r, ptr %fpp
  br label %head
head:
  store ptr %r, ptr %kp
  %pp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  store ptr %parent, ptr %pp
  %parhp = getelementptr %olang.scope, ptr %parent, i32 0, i32 0
  %parh = load ptr, ptr %parhp
  %inregion = icmp eq ptr %parh, @__olang_region_chunk
  %owner = select i1 %inregion, ptr null, ptr %parent
  %ownp = getelementptr %olang.region, ptr %r, i32 0, i32 6
  store ptr %owner, ptr %ownp
  ret ptr %r
}

; rawsize bytes at alignment aln in region r, the word before them naming r: from its inner arena, as any scope's.
; A region's first allocation of at most 2KB is a block of its own, sized to it with a little room to spare (class -1:
; given back to the C allocator, never to the pool), so a small value - a key's text, a record - costs about its size,
; not a 4KB chunk; what does not fit there takes chunks as any scope does. Under -s every chunk is a mapping of its own
define ptr @__olang_region_alloc(ptr %r, i64 %rawsize, i64 %aln0) noinline {
entry:
  %small = icmp ult i64 %aln0, 8
  %aln = select i1 %small, i64 8, i64 %aln0
  %total = add i64 %rawsize, %aln
  %inner = getelementptr %olang.region, ptr %r, i32 0, i32 1
; @if !san
  %ihp = getelementptr %olang.scope, ptr %inner, i32 0, i32 0
  %ih = load ptr, ptr %ihp
  %inone = icmp eq ptr %ih, null
  %ifits = icmp ule i64 %total, 2048
  %ifirst = and i1 %inone, %ifits
  br i1 %ifirst, label %block, label %bump
block:
  %t63 = add i64 %total, 63
  %tr = and i64 %t63, -64
  %bcap = add i64 %tr, 128
  %bbytes = add i64 %bcap, 64
  %b = call ptr @__olang_region_blk_new(i64 %bbytes)
  store ptr null, ptr %b
  %bused = getelementptr %olang.chunk, ptr %b, i32 0, i32 1
  store i64 0, ptr %bused
  %bcapp = getelementptr %olang.chunk, ptr %b, i32 0, i32 2
  store i64 %bcap, ptr %bcapp
  %bmap = getelementptr %olang.chunk, ptr %b, i32 0, i32 3
  store i64 0, ptr %bmap
  %bfresh = getelementptr %olang.chunk, ptr %b, i32 0, i32 4
  store i64 0, ptr %bfresh
  %bclass = getelementptr %olang.chunk, ptr %b, i32 0, i32 5
  store i64 -1, ptr %bclass
  %bprev = getelementptr %olang.chunk, ptr %b, i32 0, i32 6
  store ptr null, ptr %bprev
  %bstamp = getelementptr %olang.chunk, ptr %b, i32 0, i32 7
  store i64 0, ptr %bstamp
  store ptr %b, ptr %ihp
  %itp = getelementptr %olang.scope, ptr %inner, i32 0, i32 2
  store ptr %b, ptr %itp
  br label %bump
bump:
; @else
  br label %bump
bump:
; @end
  %raw = call ptr @__olang_scope_alloc_a(ptr %inner, i64 %total, i64 %aln)
  ; O29: the chunk bumped names the region, which a scope found from an address reads as the scope it lives in -
  ; written as the region first bumps it (it names the inner scope until then), with the mark that a region holds it
  ; (M19d, __olang_grow_in_place): so neither word changes while what the chunk holds is in use, whoever reads it
  %rhp = getelementptr %olang.scope, ptr %inner, i32 0, i32 0
  %rhead = load ptr, ptr %rhp
  %rownp = getelementptr %olang.chunk, ptr %rhead, i32 0, i32 6
  %rown = load ptr, ptr %rownp
  %named = icmp eq ptr %rown, %r
  br i1 %named, label %placed, label %name
name:
  store ptr %r, ptr %rownp
  %rfp = getelementptr %olang.chunk, ptr %rhead, i32 0, i32 4
  %rf = load i64, ptr %rfp
  %rf2 = or i64 %rf, 2
  store i64 %rf2, ptr %rfp
  br label %placed
placed:
  %obj = getelementptr i8, ptr %raw, i64 %aln
  %word = getelementptr i8, ptr %obj, i64 -8
  store ptr %r, ptr %word
  ret ptr %obj
}

; the region the object at obj was built in, or fallback for null or constant data
define ptr @__olang_region_or(ptr %obj, ptr %fallback) {
entry:
  %none = icmp eq ptr %obj, null
  br i1 %none, label %other, label %look
look:
  %word = getelementptr i8, ptr %obj, i64 -8
  %r = load ptr, ptr %word
  %static = icmp eq ptr %r, null
  br i1 %static, label %other, label %found
found:
  ret ptr %r
other:
  ret ptr %fallback
}

; O8d (RegionKind 4): the region an owner's value is built in (a, its anchors' region), or a region made in parent
; where it holds nothing yet - what a call building into that value through a writable reference builds in
define ptr @__olang_region_or_make(ptr %a, ptr %parent) {
entry:
  %none = icmp eq ptr %a, null
  br i1 %none, label %make, label %found
found:
  ret ptr %a
make:
  %r = call ptr @__olang_region_make(ptr %parent)
  ret ptr %r
}

; the region the object at obj was built in released - taken out of its parent's kids and closed, with its own kids -
; nothing for null or constant data
define void @__olang_region_release(ptr %obj) noinline {
entry:
  %none = icmp eq ptr %obj, null
  br i1 %none, label %done, label %look
look:
  %word = getelementptr i8, ptr %obj, i64 -8
  %r = load ptr, ptr %word
  tail call void @__olang_region_drop(ptr %r)
  br label %done
done:
  ret void
}

; O8d: an owner held in place, its value's region released only where none of its anchors names it - a value built
; there holding nothing (every anchor empty), whose region nothing reaches
define void @__olang_region_settle(ptr %r, i1 %keep) {
entry:
  br i1 %keep, label %done, label %drop
drop:
  tail call void @__olang_region_drop(ptr %r)
  br label %done
done:
  ret void
}

; O8d: the region two of an owner's anchors name together (a and b each one's __olang_region_home, or null where it
; holds no storage): the other where one is null; the outer where one is inside the other (a field given a value of
; its own after it was built: `out.F = c.G` copies into a region made inside the value's, its other fields where the
; value was built); else the nearest region both are inside; else a, as one anchor alone names it. So a value whose
; anchors are in different regions is kept and released as a whole, never by its first anchor's region alone
define ptr @__olang_region_join(ptr %a, ptr %b) {
entry:
  %anull = icmp eq ptr %a, null
  br i1 %anull, label %retb, label %chkb
chkb:
  %bnull = icmp eq ptr %b, null
  %same = icmp eq ptr %a, %b
  %easy = or i1 %bnull, %same
  br i1 %easy, label %reta, label %outer
outer:
  %x = phi ptr [ %a, %chkb ], [ %xp, %nextx ]
  br label %inner
inner:
  %y = phi ptr [ %b, %outer ], [ %yp, %nexty ]
  %hit = icmp eq ptr %y, %x
  br i1 %hit, label %found, label %ylook
ylook:
  %yh = load ptr, ptr %y
  %yreg = icmp eq ptr %yh, @__olang_region_chunk
  br i1 %yreg, label %yup, label %xstep
yup:
  %ypp = getelementptr %olang.region, ptr %y, i32 0, i32 4
  %yp = load ptr, ptr %ypp
  %ynull = icmp eq ptr %yp, null
  br i1 %ynull, label %xstep, label %nexty
nexty:
  br label %inner
xstep:
  %xh = load ptr, ptr %x
  %xreg = icmp eq ptr %xh, @__olang_region_chunk
  br i1 %xreg, label %xup, label %reta
xup:
  %xpp = getelementptr %olang.region, ptr %x, i32 0, i32 4
  %xp = load ptr, ptr %xpp
  %xnull = icmp eq ptr %xp, null
  br i1 %xnull, label %reta, label %xisreg
xisreg:
  %xph = load ptr, ptr %xp
  %xpreg = icmp eq ptr %xph, @__olang_region_chunk
  br i1 %xpreg, label %nextx, label %reta
nextx:
  br label %outer
found:
  ret ptr %x
retb:
  ret ptr %b
reta:
  ret ptr %a
}

; O8d: an owner's value built in region r, a its anchors' region (__olang_region_home of the first one naming one): r
; kept where a is r, else released - but where a is a region made inside r (a callee building where its result goes made
; a region of its own there for a part, `Box(build(i), i)` returned: the value is in that one, r holds nothing of it),
; the kid of r on the way to a is moved out to r's parent first, so the value outlives r and is released by its anchors
; as a value in a region of its own is
define void @__olang_region_settle_in(ptr %r, ptr %a) {
entry:
  %same = icmp eq ptr %a, %r
  br i1 %same, label %done, label %walk
walk:
  %c = phi ptr [ %a, %entry ], [ %p, %up ]
  %none = icmp eq ptr %c, null
  br i1 %none, label %drop, label %look
look:
  %ch = load ptr, ptr %c
  %creg = icmp eq ptr %ch, @__olang_region_chunk
  br i1 %creg, label %par, label %drop
par:
  %pp = getelementptr %olang.region, ptr %c, i32 0, i32 4
  %p = load ptr, ptr %pp
  %inr = icmp eq ptr %p, %r
  br i1 %inr, label %move, label %up
up:
  br label %walk
move:
  call void @__olang_region_out(ptr %c, ptr %r)
  br label %drop
drop:
  tail call void @__olang_region_drop(ptr %r)
  br label %done
done:
  ret void
}

; O8d: region c, a kid of region r, made a kid of r's parent instead (__olang_region_settle_in) - linked as
; __olang_region_make links a new one, its owner the parent where that is no region
define void @__olang_region_out(ptr %c, ptr %r) {
entry:
  %pp = getelementptr %olang.region, ptr %c, i32 0, i32 2
  %prev = load ptr, ptr %pp
  %np = getelementptr %olang.region, ptr %c, i32 0, i32 3
  %next = load ptr, ptr %np
  %hasnext = icmp ne ptr %next, null
  br i1 %hasnext, label %fixnext, label %fixprev
fixnext:
  %npp = getelementptr %olang.region, ptr %next, i32 0, i32 2
  store ptr %prev, ptr %npp
  br label %fixprev
fixprev:
  %hasprev = icmp ne ptr %prev, null
  br i1 %hasprev, label %intoprev, label %intor
intoprev:
  %pnp = getelementptr %olang.region, ptr %prev, i32 0, i32 3
  store ptr %next, ptr %pnp
  br label %link
intor:
  %rkp = getelementptr %olang.scope, ptr %r, i32 0, i32 6
  store ptr %next, ptr %rkp
  br label %link
link:
  %parp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  %parent = load ptr, ptr %parp
  %kp = getelementptr %olang.scope, ptr %parent, i32 0, i32 6
  %first = load ptr, ptr %kp
  store ptr %first, ptr %np
  store ptr null, ptr %pp
  %has = icmp ne ptr %first, null
  br i1 %has, label %back, label %head
back:
  %fpp = getelementptr %olang.region, ptr %first, i32 0, i32 2
  store ptr %c, ptr %fpp
  br label %head
head:
  store ptr %c, ptr %kp
  %cpp = getelementptr %olang.region, ptr %c, i32 0, i32 4
  store ptr %parent, ptr %cpp
  %parhp = getelementptr %olang.scope, ptr %parent, i32 0, i32 0
  %parh = load ptr, ptr %parhp
  %inregion = icmp eq ptr %parh, @__olang_region_chunk
  %owner = select i1 %inregion, ptr null, ptr %parent
  %ownp = getelementptr %olang.region, ptr %c, i32 0, i32 6
  store ptr %owner, ptr %ownp
  ret void
}

; O8f: a part region, a kid of parent - one an array place's value is built in (a Vec's buffer, a Map's slots)
define ptr @__olang_region_make_part(ptr %parent) noinline {
entry:
  %r = call ptr @__olang_region_make(ptr %parent)
  %fp = getelementptr %olang.region, ptr %r, i32 0, i32 7
  store i64 1, ptr %fp
  ret ptr %r
}

; O8f: an array place's value let go of (a growth replacing a Vec's buffer, an element given another Vec): the part
; region it was built in released - found from its address (O29), not from a word before it, so that an array built
; anywhere else (in the region of the value holding it, in a scope: a copy's) is left where it is, reclaimed with that.
; Nothing for null, constant data or an empty array (n elements): what an empty array names may be storage given back
; since - none was ever built for it in a part region (a value built there holding nothing is settled at once)
define void @__olang_region_release_part(ptr %obj, i64 %n) noinline {
entry:
  %empty = icmp eq i64 %n, 0
  br i1 %empty, label %done, label %find
find:
  %h = call ptr @__olang_chunk_of(ptr %obj)
  %noh = icmp eq ptr %h, null
  br i1 %noh, label %done, label %mark
  ; a region's chunk only, by its mark: a scope's chunk's owner word and that scope's header may be rewritten by
  ; another thread as this runs (as in __olang_grow_in_place)
mark:
  %hfp = getelementptr %olang.chunk, ptr %h, i32 0, i32 4
  %hf = load i64, ptr %hfp
  %hreg = and i64 %hf, 2
  %inreg = icmp ne i64 %hreg, 0
  br i1 %inreg, label %owner, label %done
owner:
  %op = getelementptr %olang.chunk, ptr %h, i32 0, i32 6
  %o = load ptr, ptr %op
  %noo = icmp eq ptr %o, null
  br i1 %noo, label %done, label %kind
kind:
  %ohp = getelementptr %olang.scope, ptr %o, i32 0, i32 0
  %oh = load ptr, ptr %ohp
  %isreg = icmp eq ptr %oh, @__olang_region_chunk
  br i1 %isreg, label %flag, label %done
flag:
  %fp = getelementptr %olang.region, ptr %o, i32 0, i32 7
  %f = load i64, ptr %fp
  %f1 = and i64 %f, 1
  %part = icmp ne i64 %f1, 0
  br i1 %part, label %grown, label %done
  ; M19d: an array shorter than the one its storage was lengthened to in place (the flag's count, __olang_grow_in_place)
  ; is what that growth replaced - the storage is the new array's, kept
grown:
  %live = lshr i64 %f, 1
  %old = icmp ult i64 %n, %live
  br i1 %old, label %done, label %drop
drop:
  tail call void @__olang_region_drop(ptr %o)
  br label %done
done:
  ret void
}

; M19d: whether address space may be reserved behind a chunk - not where the process's is limited (RLIMIT_AS, 9: its
; soft limit not RLIM_INFINITY), asked once
define i1 @__olang_reserve_allowed() noinline {
entry:
  %lim = alloca [2 x i64]
  %k = load atomic i64, ptr @__olang_reserve_ok monotonic, align 8
  %known = icmp ne i64 %k, 0
  br i1 %known, label %done, label %ask
ask:
  %rc = call i32 @getrlimit(i32 9, ptr %lim)
  %cur = load i64, ptr %lim
  %ok = icmp eq i32 %rc, 0
  %inf = icmp eq i64 %cur, -1
  %yes = and i1 %ok, %inf
  %v = select i1 %yes, i64 1, i64 2
  store atomic i64 %v, ptr @__olang_reserve_ok monotonic, align 8
  br label %done
done:
  %r = phi i64 [ %k, %entry ], [ %v, %ask ]
  %allowed = icmp eq i64 %r, 1
  ret i1 %allowed
}

; M19d: a collection's buffer at p, of oldbytes, lengthened to newbytes (n elements) where it lies - p, or null where it
; cannot be: it is in no part region of this thread's (O8f), it is not the last thing the region's newest chunk holds,
; the chunk has no room for the rest (a slot's chunk takes the whole slot, a mapped one the address space reserved
; behind it, __olang_new_chunk), or p is not aligned as newbytes would be (O8a). No page moves and nothing is copied, so
; what still reads p reads the buffer. The region's flag keeps the new count (n), so the let-go of the array it
; replaced, at the same address, keeps the storage (__olang_region_release_part). Never under -s, where the replaced
; buffer is poisoned
define ptr @__olang_grow_in_place(ptr %p, i64 %oldbytes, i64 %newbytes, i64 %n) noinline {
entry:
; @if san
  br label %no
; @else
  store i64 1, ptr @__olang_grow_hint
  %none = icmp eq i64 %oldbytes, 0
  br i1 %none, label %no, label %find
find:
  %h = call ptr @__olang_chunk_of(ptr %p)
  %noh = icmp eq ptr %h, null
  br i1 %noh, label %no, label %mark
  ; a region's chunk only, told by its own mark - nothing else of a chunk another scope holds is read: its owner word
  ; and its scope's header may be rewritten as this runs, by the thread bumping it or by a join folding a finished
  ; task's stand-in (P2b) while the task holding p still runs
mark:
  %hfp = getelementptr %olang.chunk, ptr %h, i32 0, i32 4
  %hf = load i64, ptr %hfp
  %hreg = and i64 %hf, 2
  %inreg = icmp ne i64 %hreg, 0
  br i1 %inreg, label %owner, label %no
owner:
  %op = getelementptr %olang.chunk, ptr %h, i32 0, i32 6
  %o = load ptr, ptr %op
  %noo = icmp eq ptr %o, null
  br i1 %noo, label %no, label %kind
  ; storage built for a part place only (a part region's, O8f): a growth into a part region from storage built anywhere
  ; else would keep the new buffer where that place's let-go does not reclaim it
kind:
  %oh = load ptr, ptr %o
  %isreg = icmp eq ptr %oh, @__olang_region_chunk
  br i1 %isreg, label %ispart, label %no
ispart:
  %pfp = getelementptr %olang.region, ptr %o, i32 0, i32 7
  %pf = load i64, ptr %pfp
  %pf1 = and i64 %pf, 1
  %partof = icmp ne i64 %pf1, 0
  br i1 %partof, label %up, label %no
  ; this thread's storage only: the scope the owner is (a region's owner - the scope it was made in - or, for one made
  ; in another region, that region's, up the parents) opened here or claimed by this thread (P2) - another thread may
  ; be bumping another's chunk. Read through the regions' own words, never a scope's header, which its thread rewrites;
  ; a join folding a stand-in moves its regions (__olang_kids_move), so those two words are atomic, the parent stored
  ; before the owner that says to read it
up:
  %u = phi ptr [ %o, %ispart ], [ %upp, %upreg ]
  %uownp = getelementptr %olang.region, ptr %u, i32 0, i32 6
  %uown = load atomic ptr, ptr %uownp acquire, align 8
  %nested = icmp eq ptr %uown, null
  br i1 %nested, label %upward, label %whose
upward:
  %uparp = getelementptr %olang.region, ptr %u, i32 0, i32 4
  %upp = load atomic ptr, ptr %uparp monotonic, align 8
  %top = icmp eq ptr %upp, null
  br i1 %top, label %no, label %upreg
upreg:
  %upph = load ptr, ptr %upp
  %uppreg = icmp eq ptr %upph, @__olang_region_chunk
  br i1 %uppreg, label %up, label %no
whose:
  %uop = getelementptr %olang.scope, ptr %uown, i32 0, i32 3
  %uo = load atomic ptr, ptr %uop monotonic, align 8
  %me = load ptr, ptr @__olang_self
  %prog = load ptr, ptr @__olang_prog_scope
  %mine = icmp eq ptr %uo, %me
  %fresh = icmp eq ptr %uo, null
  %isprog = icmp eq ptr %uown, %prog
  %m1 = or i1 %mine, %fresh
  %m2 = or i1 %m1, %isprog
  br i1 %m2, label %scope, label %no
  ; the scope bumping the chunk: a region's inner one, else the owner itself - p must be its newest chunk's last thing
scope:
  %inner = getelementptr %olang.region, ptr %o, i32 0, i32 1
  %head = load ptr, ptr %inner
  %ishead = icmp eq ptr %head, %h
  br i1 %ishead, label %last, label %no
last:
  %data = getelementptr %olang.chunk, ptr %h, i32 1
  %di = ptrtoint ptr %data to i64
  %pi = ptrtoint ptr %p to i64
  %off = sub i64 %pi, %di
  %ob7 = add i64 %oldbytes, 7
  %ob8 = and i64 %ob7, -8
  %oend = add i64 %off, %ob8
  %usedp = getelementptr %olang.chunk, ptr %h, i32 0, i32 1
  %used = load i64, ptr %usedp
  %islast = icmp eq i64 %oend, %used
  %nb7 = add i64 %newbytes, 7
  %nb8 = and i64 %nb7, -8
  %nend = add i64 %off, %nb8
  %a32 = icmp uge i64 %nb8, 32
  %a64 = icmp uge i64 %nb8, 64
  %alnA = select i1 %a32, i64 31, i64 7
  %alnm = select i1 %a64, i64 63, i64 %alnA
  %mis = and i64 %pi, %alnm
  %aligned = icmp eq i64 %mis, 0
  %can = and i1 %islast, %aligned
  br i1 %can, label %room, label %no
room:
  %capp = getelementptr %olang.chunk, ptr %h, i32 0, i32 2
  %cap = load i64, ptr %capp
  %fits = icmp ule i64 %nend, %cap
  br i1 %fits, label %grow, label %wider
  ; past the chunk's capacity: a slot's chunk (a class of its own, not a slab's block) widened to the whole slot, a
  ; mapped one to as much of what is reserved behind it as it needs, opened by the page
wider:
  %clsp = getelementptr %olang.chunk, ptr %h, i32 0, i32 5
  %cls = load i64, ptr %clsp
  %own = icmp sge i64 %cls, 0
  br i1 %own, label %where, label %no
where:
  %hi = ptrtoint ptr %h to i64
  %inslot = call i1 @__olang_in_slots(i64 %hi)
  br i1 %inslot, label %slot, label %mapped
slot:
  %sfits = icmp ule i64 %nend, 131008
  br i1 %sfits, label %slotwide, label %no
slotwide:
  %send = add i64 %nend, 64
  %scap = call i64 @__olang_slot_widen(ptr %h, i64 %send)
  %wide = icmp ne i64 %scap, 0
  br i1 %wide, label %slotgrown, label %no
slotgrown:
  store i64 %scap, ptr %capp
  br label %grow
mapped:
  %mapp = getelementptr %olang.chunk, ptr %h, i32 0, i32 3
  %maplen = load i64, ptr %mapp
  %whole = add i64 %nend, 64
  %mfits = icmp ule i64 %whole, %maplen
  br i1 %mfits, label %open, label %no
open:
  %w1 = add i64 %whole, 4095
  %wpages = and i64 %w1, -4096
  %pr = call i32 @mprotect(ptr %h, i64 %wpages, i32 3)
  %opened = icmp eq i32 %pr, 0
  br i1 %opened, label %mapwide, label %no
mapwide:
  %ncap = sub i64 %wpages, 64
  store i64 %ncap, ptr %capp
  br label %grow
grow:
  store i64 0, ptr @__olang_grow_hint
  store i64 %nend, ptr %usedp
  %n2 = shl i64 %n, 1
  %nf = or i64 %n2, 1
  store i64 %nf, ptr %pfp
  ret ptr %p
; @end
no:
  ret ptr null
}

; O8f: the region a value whose anchor is in region r is built in - r, or, for a part region (an array of the value grown
; while it was built), the region it is a kid of, up to one that is no part region; a part region whose parent is no
; region is its own. Null for null
define ptr @__olang_region_home(ptr %r) {
entry:
  br label %up
up:
  %c = phi ptr [ %r, %entry ], [ %p, %region ]
  %none = icmp eq ptr %c, null
  br i1 %none, label %out, label %flag
flag:
  %fp = getelementptr %olang.region, ptr %c, i32 0, i32 7
  %f = load i64, ptr %fp
  %f1 = and i64 %f, 1
  %part = icmp ne i64 %f1, 0
  br i1 %part, label %parent, label %out
parent:
  %pp = getelementptr %olang.region, ptr %c, i32 0, i32 4
  %p = load ptr, ptr %pp
  %php = getelementptr %olang.scope, ptr %p, i32 0, i32 0
  %ph = load ptr, ptr %php
  %isreg = icmp eq ptr %ph, @__olang_region_chunk
  br i1 %isreg, label %region, label %out
region:
  br label %up
out:
  ret ptr %c
}

; region r released - taken out of its parent's kids and closed, with its own kids - nothing for null
define void @__olang_region_drop(ptr %r) noinline {
entry:
  %static = icmp eq ptr %r, null
  br i1 %static, label %done, label %unlink
unlink:
  %pp = getelementptr %olang.region, ptr %r, i32 0, i32 2
  %prev = load ptr, ptr %pp
  %np = getelementptr %olang.region, ptr %r, i32 0, i32 3
  %next = load ptr, ptr %np
  %hasnext = icmp ne ptr %next, null
  br i1 %hasnext, label %fixnext, label %fixprev
fixnext:
  %npp = getelementptr %olang.region, ptr %next, i32 0, i32 2
  store ptr %prev, ptr %npp
  br label %fixprev
fixprev:
  %hasprev = icmp ne ptr %prev, null
  br i1 %hasprev, label %intoprev, label %intoparent
intoprev:
  %pnp = getelementptr %olang.region, ptr %prev, i32 0, i32 3
  store ptr %next, ptr %pnp
  br label %close
intoparent:
  %parp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  %parent = load ptr, ptr %parp
  %kp = getelementptr %olang.scope, ptr %parent, i32 0, i32 6
  store ptr %next, ptr %kp
  br label %close
close:
  store ptr null, ptr %np
  br label %chain
  ; C9b: the destructors registered for its instances, newest first - each taken off the list it is in before it runs,
  ; as a scope's close takes one off its own (C9a) - then the region closed as any kid, with nothing left on its own list
chain:
  %dnp = getelementptr %olang.region, ptr %r, i32 0, i32 5
  %dn = load ptr, ptr %dnp
  %nodn = icmp eq ptr %dn, null
  br i1 %nodn, label %closed, label %run
run:
  %rnp = getelementptr %olang.dtornode, ptr %dn, i32 0, i32 4
  %rn = load ptr, ptr %rnp
  store ptr %rn, ptr %dnp
  call void @__olang_dtor_unlink(ptr %dn)
  %ip = getelementptr %olang.dtornode, ptr %dn, i32 0, i32 1
  %inst = load ptr, ptr %ip
  %fp = getelementptr %olang.dtornode, ptr %dn, i32 0, i32 2
  %fn = load ptr, ptr %fp
  call void %fn(ptr %inst, ptr %r)
  br label %chain
closed:
  call void @__olang_close_kids(ptr %r)
  br label %done
done:
  ret void
}

; T19b: the payload stack - what an error raised carries beside its code, last in first out per thread (errors in
; flight nest: deferred code and destructors raise nothing that leaves them). A record is { prev, region, payload }, made
; in a region of its own - a kid of this thread's parent scope below, never closed but by a pop - which the payload's own
; copy is built in; a pop drops the region, everything in it with it. Nothing here runs on a success path
@__olang_errpay_top = thread_local(initialexec) global ptr null
@__olang_errpay_parent = thread_local(initialexec) global %olang.scope zeroinitializer

; a new record on top: its region returned, the payload set by __olang_errpay_set once copied there
define ptr @__olang_errpay_push() cold {
entry:
  %r = call ptr @__olang_region_make(ptr @__olang_errpay_parent)
  %rec = call ptr @__olang_region_alloc(ptr %r, i64 24, i64 8)
  %prev = load ptr, ptr @__olang_errpay_top
  store ptr %prev, ptr %rec
  %rp = getelementptr ptr, ptr %rec, i64 1
  store ptr %r, ptr %rp
  %pp = getelementptr ptr, ptr %rec, i64 2
  store ptr null, ptr %pp
  store ptr %rec, ptr @__olang_errpay_top
  ret ptr %r
}

define void @__olang_errpay_set(ptr %payload) cold {
entry:
  %rec = load ptr, ptr @__olang_errpay_top
  %pp = getelementptr ptr, ptr %rec, i64 2
  store ptr %payload, ptr %pp
  ret void
}

; the payload of the error in flight
define ptr @__olang_errpay_top_get() {
entry:
  %rec = load ptr, ptr @__olang_errpay_top
  %pp = getelementptr ptr, ptr %rec, i64 2
  %p = load ptr, ptr %pp
  ret ptr %p
}

define void @__olang_errpay_pop() {
entry:
  %rec = load ptr, ptr @__olang_errpay_top
  %prev = load ptr, ptr %rec
  store ptr %prev, ptr @__olang_errpay_top
  %rp = getelementptr ptr, ptr %rec, i64 1
  %r = load ptr, ptr %rp
  tail call void @__olang_region_drop(ptr %r)
  ret void
}

; P4b, T19b: a task's error carrying a payload goes to its join: the trampoline detaches the top record - popped off the
; task thread's stack, its region taken out of the thread's kids - into @__olang_errpay_out, which the worker keeps in
; the task's node; the join attaches the earliest-spawned failure's onto the joiner's stack and drops the others
@__olang_errpay_out = thread_local(initialexec) global ptr null

define void @__olang_errpay_detach() cold {
entry:
  %rec = load ptr, ptr @__olang_errpay_top
  %prev = load ptr, ptr %rec
  store ptr %prev, ptr @__olang_errpay_top
  %rp = getelementptr ptr, ptr %rec, i64 1
  %r = load ptr, ptr %rp
  ; unlinked from its parent's kids, as __olang_region_drop does, then left with neither neighbour nor parent
  %pp = getelementptr %olang.region, ptr %r, i32 0, i32 2
  %prevr = load ptr, ptr %pp
  %np = getelementptr %olang.region, ptr %r, i32 0, i32 3
  %next = load ptr, ptr %np
  %hasnext = icmp ne ptr %next, null
  br i1 %hasnext, label %fixnext, label %fixprev
fixnext:
  %npp = getelementptr %olang.region, ptr %next, i32 0, i32 2
  store ptr %prevr, ptr %npp
  br label %fixprev
fixprev:
  %hasprev = icmp ne ptr %prevr, null
  br i1 %hasprev, label %intoprev, label %intoparent
intoprev:
  %pnp = getelementptr %olang.region, ptr %prevr, i32 0, i32 3
  store ptr %next, ptr %pnp
  br label %out
intoparent:
  %parp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  %parent = load ptr, ptr %parp
  %kp = getelementptr %olang.scope, ptr %parent, i32 0, i32 6
  store ptr %next, ptr %kp
  br label %out
out:
  store ptr null, ptr %pp
  store ptr null, ptr %np
  store ptr %rec, ptr @__olang_errpay_out
  ret void
}

; the record a task's trampoline detached, taken by the worker for the task's node; null for none
define ptr @__olang_errpay_taken() {
entry:
  %rec = load ptr, ptr @__olang_errpay_out
  store ptr null, ptr @__olang_errpay_out
  ret ptr %rec
}

; a detached record made this thread's: its region a kid of this thread's parent; then on top of its stack (keep), or
; dropped
define void @__olang_errpay_attach(ptr %rec, i1 %keep) {
entry:
  %none = icmp eq ptr %rec, null
  br i1 %none, label %done, label %link
link:
  %rp = getelementptr ptr, ptr %rec, i64 1
  %r = load ptr, ptr %rp
  %kp = getelementptr %olang.scope, ptr @__olang_errpay_parent, i32 0, i32 6
  %first = load ptr, ptr %kp
  %np = getelementptr %olang.region, ptr %r, i32 0, i32 3
  store ptr %first, ptr %np
  %has = icmp ne ptr %first, null
  br i1 %has, label %back, label %head
back:
  %fpp = getelementptr %olang.region, ptr %first, i32 0, i32 2
  store ptr %r, ptr %fpp
  br label %head
head:
  store ptr %r, ptr %kp
  %parp = getelementptr %olang.region, ptr %r, i32 0, i32 4
  store ptr @__olang_errpay_parent, ptr %parp
  br i1 %keep, label %push, label %drop
push:
  %top = load ptr, ptr @__olang_errpay_top
  store ptr %top, ptr %rec
  store ptr %rec, ptr @__olang_errpay_top
  br label %done
drop:
  call void @__olang_region_drop(ptr %r)
  br label %done
done:
  ret void
}

; the regions of a kids list closed, first and every one after it, each with its own kids: walked as one list - a
; region's kids spliced in after it before it is freed - so a chain of regions nested to any depth closes with
; constant stack. Each region's destructors run (it holds none an early free could meet, docs/memory.md 2.6), then its
; arena goes back to the pool and its header is freed
define void @__olang_close_kids(ptr %first) noinline {
entry:
  br label %loop
loop:
  %cur = phi ptr [ %first, %entry ], [ %after, %freed ]
  %end = icmp eq ptr %cur, null
  br i1 %end, label %done, label %step
step:
  %ckp = getelementptr %olang.scope, ptr %cur, i32 0, i32 6
  %kids = load ptr, ptr %ckp
  store ptr null, ptr %ckp
  %cnp = getelementptr %olang.region, ptr %cur, i32 0, i32 3
  %next = load ptr, ptr %cnp
  %haskids = icmp ne ptr %kids, null
  br i1 %haskids, label %findlast, label %own
findlast:
  %k = phi ptr [ %kids, %step ], [ %kn, %findlast ]
  %knp = getelementptr %olang.region, ptr %k, i32 0, i32 3
  %kn = load ptr, ptr %knp
  %last = icmp eq ptr %kn, null
  br i1 %last, label %splice, label %findlast
splice:
  store ptr %next, ptr %knp
  br label %own
own:
  %after = phi ptr [ %next, %step ], [ %kids, %splice ]
  ; the outer header's head is the region's mark, not a chunk: none for its close
  store ptr null, ptr %cur
  call void @__olang_scope_close(ptr %cur)
  %inner = getelementptr %olang.region, ptr %cur, i32 0, i32 1
  ; O8f, P2: a region another thread made (a joined task's, handed over at its wait) gives its storage back to that
  ; thread's home rather than to this thread's pool
; @if !san
  %mkp = getelementptr %olang.region, ptr %cur, i32 0, i32 8
  %mk = load ptr, ptr %mkp
  %me = load ptr, ptr @__olang_home
  %mine = icmp eq ptr %mk, %me
  %nomk = icmp eq ptr %mk, null
  %here = or i1 %mine, %nomk
  br i1 %here, label %closein, label %away
away:
  %gave = call i1 @__olang_region_give_back(ptr %inner, ptr %mk)
  br i1 %gave, label %hdr, label %closein
closein:
; @end
  call void @__olang_scope_close(ptr %inner)
  br label %hdr
hdr:
  call void @__olang_region_hdr_free(ptr %cur)
  br label %freed
freed:
  br label %loop
done:
  ret void
}

; O8f, P2: region storage, the arena inner of a region another thread made, given back to that thread's home: its whole
; chunk list pushed at once, the arena left empty - false, nothing done, where the arena holds what a plain close must
; run (destructors, parts other threads made of it, regions made in it), which never happens to a region's arena
define i1 @__olang_region_give_back(ptr %inner, ptr %home) noinline {
entry:
  %dp = getelementptr %olang.scope, ptr %inner, i32 0, i32 1
  %d = load ptr, ptr %dp
  %pp = getelementptr %olang.scope, ptr %inner, i32 0, i32 4
  %p = load ptr, ptr %pp
  %kp = getelementptr %olang.scope, ptr %inner, i32 0, i32 6
  %k = load ptr, ptr %kp
  %hasd = icmp ne ptr %d, null
  %hasp = icmp ne ptr %p, null
  %hask = icmp ne ptr %k, null
  %dp1 = or i1 %hasd, %hasp
  %busy = or i1 %dp1, %hask
  br i1 %busy, label %no, label %look
look:
  %hp = getelementptr %olang.scope, ptr %inner, i32 0, i32 0
  %first = load ptr, ptr %hp
  %empty = icmp eq ptr %first, null
  br i1 %empty, label %yes, label %give
give:
  %tp = getelementptr %olang.scope, ptr %inner, i32 0, i32 2
  %last = load ptr, ptr %tp
  store ptr null, ptr %hp
  call void @__olang_home_give(ptr %home, ptr %first, ptr %last)
  br label %yes
yes:
  ret i1 1
no:
  ret i1 0
}

; the chunks first to last (linked through their next words) pushed onto home's returned list, from any thread
define void @__olang_home_give(ptr %home, ptr %first, ptr %last) {
entry:
  %hp = getelementptr %olang.home, ptr %home, i32 0, i32 0
  %lnp = getelementptr %olang.chunk, ptr %last, i32 0, i32 0
  %old0 = load atomic ptr, ptr %hp monotonic, align 8
  br label %push
push:
  %old = phi ptr [ %old0, %entry ], [ %seen, %push ]
  store ptr %old, ptr %lnp
  %pair = cmpxchg ptr %hp, ptr %old, ptr %first release monotonic
  %seen = extractvalue { ptr, i1 } %pair, 0
  %ok = extractvalue { ptr, i1 } %pair, 1
  br i1 %ok, label %done, label %push
done:
  ret void
}

; what other threads gave back to this thread's home, taken into its pool and its region block lists
; (__olang_pool_give): true when there was any - asked where its own pool has nothing that fits, before the pool every
; thread shares or the system
define i1 @__olang_home_drain() noinline {
entry:
  %told = load i8, ptr @__olang_end_told
  %untold = icmp eq i8 %told, 0
  br i1 %untold, label %tell, label %look
tell:
  call void @__olang_end_tell()
  br label %look
look:
  %h = load ptr, ptr @__olang_home
  %hp = getelementptr %olang.home, ptr %h, i32 0, i32 0
  %peek = load atomic ptr, ptr %hp monotonic, align 8
  %none = icmp eq ptr %peek, null
  br i1 %none, label %no, label %take
take:
  %first = atomicrmw xchg ptr %hp, ptr null acquire, align 8
  %gone = icmp eq ptr %first, null
  br i1 %gone, label %no, label %each
each:
  %c = phi ptr [ %first, %take ], [ %next, %each ]
  %np = getelementptr %olang.chunk, ptr %c, i32 0, i32 0
  %next = load ptr, ptr %np
  call void @__olang_pool_give(ptr %c)
  %end = icmp eq ptr %next, null
  br i1 %end, label %yes, label %each
yes:
  ret i1 1
no:
  ret i1 0
}

; a worker starting: a home of its own - a retired worker's, with whatever was given back to it since, else a new one
define void @__olang_home_take() {
entry:
  call i32 @pthread_mutex_lock(ptr @__olang_worker_lock)
  %h0 = load ptr, ptr @__olang_homes_free
  %none = icmp eq ptr %h0, null
  br i1 %none, label %fresh, label %reuse
reuse:
  %lp = getelementptr %olang.home, ptr %h0, i32 0, i32 1
  %nx = load ptr, ptr %lp
  store ptr %nx, ptr @__olang_homes_free
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  store ptr %h0, ptr @__olang_home
  ret void
fresh:
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  %h = call ptr @malloc(i64 16)
  call void @__olang_alloc_check(ptr %h)
  store %olang.home zeroinitializer, ptr %h
  store ptr %h, ptr @__olang_home
  ret void
}

; a worker retiring: what was given back to its home into its pool, which it then gives back to the system
; (__olang_pool_drain), and the home onto the list a new worker takes from
define void @__olang_home_retire() {
entry:
  %d = call i1 @__olang_home_drain()
  %h = load ptr, ptr @__olang_home
  call i32 @pthread_mutex_lock(ptr @__olang_worker_lock)
  %old = load ptr, ptr @__olang_homes_free
  %lp = getelementptr %olang.home, ptr %h, i32 0, i32 1
  store ptr %old, ptr %lp
  store ptr %h, ptr @__olang_homes_free
  call i32 @pthread_mutex_unlock(ptr @__olang_worker_lock)
  ret void
}

; P2: folds a task's sub-scope back into the scope it stands for, on the spawner's thread, after
; the join - so the only thread that ever bumps a given arena is the one that owns it. Nothing is
; copied or moved: the two chunk lists are relinked, and the sub-scope's dtor nodes (which live in
; its own chunks) go in FRONT of the parent's, so instances a task built are destructed before the
; ones that were already there when it was spawned - the same LIFO order a sequential call gives.
; The chunk splice is O(1) off the recorded tail; the dtor splice walks the sub-scope's own nodes
; only, of which there is one per destructor-bearing instance the task constructed.
; What it folds into is what it stands in for as this thread reaches it now: one that was itself a stand-in folded
; already is followed to what it forwards to (a closure a task handed back may hold one, and a later task's
; stand-in then has it for its parent) - spliced into the forwarder, the chunks and destructors would sit in a
; header no one closes, and it would stop forwarding. Null: no stand-in (the program's scope, __olang_standin)
define void @__olang_scope_merge(ptr %src) {
entry:
  %none = icmp eq ptr %src, null
  br i1 %none, label %ret, label %look
ret:
  ret void
  ; a region handed to the task whole (__olang_standin_or) stands in for nothing: it is the spawner's from the wait on
look:
  %h0 = load ptr, ptr %src
  %isreg = icmp eq ptr %h0, @__olang_region_chunk
  br i1 %isreg, label %ret, label %go
go:
  %parentp = getelementptr %olang.scope, ptr %src, i32 0, i32 5
  %parent = load ptr, ptr %parentp
  %dst = call ptr @__olang_scope_mine(ptr %parent)
  ; P2b: a stand-in made in its join's scope (__olang_standin_in) - else one made in its parent, which forwards itself
  %markp = getelementptr %olang.scope, ptr %src, i32 0, i32 4
  %mark0 = load ptr, ptr %markp
  %inparent = icmp eq ptr %mark0, null
  call void @__olang_kids_move(ptr %src, ptr %dst)
  %sdheadptr = getelementptr %olang.scope, ptr %src, i32 0, i32 1
  %sdhead = load ptr, ptr %sdheadptr
  %nodtors = icmp eq ptr %sdhead, null
  br i1 %nodtors, label %chunks, label %dwalk
dwalk:
  %dcur = phi ptr [ %sdhead, %go ], [ %dnext, %dwalk ]
  %dnextptr = getelementptr %olang.dtornode, ptr %dcur, i32 0, i32 0
  %dnext = load ptr, ptr %dnextptr
  %dattail = icmp eq ptr %dnext, null
  br i1 %dattail, label %dsplice, label %dwalk
dsplice:
  %ddheadptr = getelementptr %olang.scope, ptr %dst, i32 0, i32 1
  %ddhead = load ptr, ptr %ddheadptr
  %dtailnextptr = getelementptr %olang.dtornode, ptr %dcur, i32 0, i32 0
  store ptr %ddhead, ptr %dtailnextptr
  call void @__olang_dtor_head(ptr %ddhead, ptr %dtailnextptr)
  store ptr %sdhead, ptr %ddheadptr
  call void @__olang_dtor_head(ptr %sdhead, ptr %ddheadptr)
  store ptr null, ptr %sdheadptr
  br label %chunks
chunks:
  %sheadptr = getelementptr %olang.scope, ptr %src, i32 0, i32 0
  %shead0 = load ptr, ptr %sheadptr
  %nochunks = icmp eq ptr %shead0, null
  br i1 %nochunks, label %done, label %which
which:
  br i1 %inparent, label %splice, label %own
  ; P2b: the chunks name the stand-in's keeper from now on (O29, as a part's name its root when folded), the stand-in
  ; itself going with its join's scope - made here, on the joiner's thread, where nothing held it: the task has finished
own:
  %keeper = call ptr @__olang_scope_hold(ptr %src)
  %ownhead = load ptr, ptr %sheadptr
  call void @__olang_chunks_own(ptr %ownhead, ptr %keeper)
  br label %splice
splice:
  %shead = load ptr, ptr %sheadptr
  %stailptr = getelementptr %olang.scope, ptr %src, i32 0, i32 2
  %stail = load ptr, ptr %stailptr
  %dheadptr = getelementptr %olang.scope, ptr %dst, i32 0, i32 0
  %dhead = load ptr, ptr %dheadptr
  %stailnextptr = getelementptr %olang.chunk, ptr %stail, i32 0, i32 0
  store ptr %dhead, ptr %stailnextptr
  store ptr %shead, ptr %dheadptr
  store ptr null, ptr %sheadptr
  store ptr null, ptr %stailptr
  ; the parent's tail is the oldest chunk it holds, so it only changes when the parent had none
  %dstwasempty = icmp eq ptr %dhead, null
  br i1 %dstwasempty, label %settail, label %done
settail:
  %dtailptr = getelementptr %olang.scope, ptr %dst, i32 0, i32 2
  store ptr %stail, ptr %dtailptr
  br label %done
  ; ...and from now on forwards to it: a closure made on the task, or the environment copy it was handed, may hold it
  ; past the join (its header lives as long as dst does - it was made there)
done:
  br i1 %inparent, label %forward, label %kept
  ; P2b: the keeper, if anything made one, forwards to dst - or, dst a stand-in itself (a nested join), to dst's keeper,
  ; which outlives dst's own join as this one outlives this join
kept:
  %mark1 = load ptr, ptr %markp
  %mi = ptrtoint ptr %mark1 to i64
  %bit = and i64 %mi, 1
  %haskeeper = icmp ne i64 %bit, 0
  br i1 %haskeeper, label %rekeep, label %ret
rekeep:
  %ki = and i64 %mi, -2
  %k = inttoptr i64 %ki to ptr
  %to = call ptr @__olang_scope_hold(ptr %dst)
  %ktp = getelementptr %olang.scope, ptr %k, i32 0, i32 2
  store ptr %to, ptr %ktp
  ret void
forward:
  %fheadptr = getelementptr %olang.scope, ptr %src, i32 0, i32 0
  store ptr @__olang_fwd_chunk, ptr %fheadptr
  %ftailptr = getelementptr %olang.scope, ptr %src, i32 0, i32 2
  store ptr %dst, ptr %ftailptr
  %fownp = getelementptr %olang.scope, ptr %src, i32 0, i32 3
  store atomic ptr @__olang_fwd_chunk, ptr %fownp release, align 8
  ret void
}

; what __olang_scope_close runs out of line: every part other threads made of the scope folded in (P2,
; __olang_scope_fold_parts), then its own dtor-node list walked and called, LIFO - most-recently-registered first, the
; order a stack unwind would give; its regions and chunks are the close's own, after this
define void @__olang_scope_close_owned(ptr %scope) noinline {
entry:
  %fptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 4
  %f = load ptr, ptr %fptr, !tbaa !59
  %hasf = icmp ne ptr %f, null
  br i1 %hasf, label %parts, label %start
parts:
  %pdp = getelementptr %olang.scope, ptr %scope, i32 0, i32 1
  %pd = load ptr, ptr %pdp, !tbaa !59
  %php = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %ph = load ptr, ptr %php, !tbaa !59
  %ptp = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  %pt = load ptr, ptr %ptp, !tbaa !59
  %folded = call { ptr, ptr, ptr } @__olang_scope_fold_parts(ptr %f, ptr %pd, ptr %ph, ptr %pt)
  %fd = extractvalue { ptr, ptr, ptr } %folded, 0
  store ptr %fd, ptr %pdp, !tbaa !59
  call void @__olang_dtor_head(ptr %fd, ptr %pdp)
  %fh = extractvalue { ptr, ptr, ptr } %folded, 1
  store ptr %fh, ptr %php, !tbaa !59
  %ft = extractvalue { ptr, ptr, ptr } %folded, 2
  store ptr %ft, ptr %ptp, !tbaa !59
  store ptr null, ptr %fptr, !tbaa !59
  br label %start
start:
  %dheadptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 1
  br label %dloop
  ; C9a: a destructor's own top level is this scope - its instance's, alive until every destructor has run - so
  ; what it builds through its instance's fields lives where they lead, and is reclaimed with the rest below. A
  ; destructor it registered there (a value it built) runs as it returns, as one in a function's own scope would,
  ; before the next of this scope's: registering puts it at the head of the list, ahead of what is left.
  ; Each node is taken off the list before its destructor runs, so the list always holds exactly what is left to
  ; run: a destructor that leaves by a failed check while a test runs (S18) leaves the rest here, and the unwind's
  ; close of this same scope (__olang_unwind_to) runs them - each destructor still exactly once (C10)
dloop:
  %dcur = load ptr, ptr %dheadptr, !tbaa !59
  %dempty = icmp eq ptr %dcur, null
  br i1 %dempty, label %out, label %dcall
dcall:
  %dnextptr = getelementptr %olang.dtornode, ptr %dcur, i32 0, i32 0
  %dnext = load ptr, ptr %dnextptr
  store ptr %dnext, ptr %dheadptr, !tbaa !59
  %dhasnext = icmp ne ptr %dnext, null
  br i1 %dhasnext, label %dfixpp, label %drun
dfixpp:
  %dnpp = getelementptr %olang.dtornode, ptr %dnext, i32 0, i32 3
  store ptr %dheadptr, ptr %dnpp
  br label %drun
drun:
  %instptr = getelementptr %olang.dtornode, ptr %dcur, i32 0, i32 1
  %inst = load ptr, ptr %instptr
  %fnptr = getelementptr %olang.dtornode, ptr %dcur, i32 0, i32 2
  %fn = load ptr, ptr %fnptr
  call void %fn(ptr %inst, ptr %scope)
  ; no free: the node lives in this scope's own arena and goes back to the pool with its chunk below.
  ; ...and what a task the destructor spawned built here, in a part of this scope it made while the destructor ran
  ; (P2), is folded in as the destructor returns - its join has waited for every such task - its destructors ahead
  ; of the ones the destructor registered itself, as the parts at entry are ahead of the scope's own
  %wp = load atomic ptr, ptr %fptr acquire, align 8
  %haswp = icmp ne ptr %wp, null
  br i1 %haswp, label %dparts, label %dloop
dparts:
  %wdh = load ptr, ptr %dheadptr, !tbaa !59
  %whp = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %wh = load ptr, ptr %whp, !tbaa !59
  %wtp = getelementptr %olang.scope, ptr %scope, i32 0, i32 2
  %wt = load ptr, ptr %wtp, !tbaa !59
  %wfolded = call { ptr, ptr, ptr } @__olang_scope_fold_parts(ptr %wp, ptr %wdh, ptr %wh, ptr %wt)
  %wfd = extractvalue { ptr, ptr, ptr } %wfolded, 0
  store ptr %wfd, ptr %dheadptr, !tbaa !59
  call void @__olang_dtor_head(ptr %wfd, ptr %dheadptr)
  %wfh = extractvalue { ptr, ptr, ptr } %wfolded, 1
  store ptr %wfh, ptr %whp, !tbaa !59
  %wft = extractvalue { ptr, ptr, ptr } %wfolded, 2
  store ptr %wft, ptr %wtp, !tbaa !59
  store ptr null, ptr %fptr, !tbaa !59
  br label %dloop
out:
  ret void
}

; what a scope still owns beyond memory - parts other threads made of it (P2) and destructors (C9a) - is run out of
; line (__olang_scope_close_owned), so the close inlined at every scope is two tests ahead of its regions and chunks:
; where the header never escapes, both heads are provably null and the call folds away as the loop did
define void @__olang_scope_close(ptr %scope) alwaysinline {
entry:
  %fptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 4
  %f = load ptr, ptr %fptr, !tbaa !59
  %dheadptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 1
  %dh = load ptr, ptr %dheadptr, !tbaa !59
  %hasf = icmp ne ptr %f, null
  %hasd = icmp ne ptr %dh, null
  %owns = or i1 %hasf, %hasd
  br i1 %owns, label %owned, label %chunks
owned:
  call void @__olang_scope_close_owned(ptr %scope)
  br label %chunks
  ; the regions made in this scope (O8d), after its destructors - which may read what this scope's objects hold there -
  ; and before its chunks: given the list, not the header, so the header does not escape into the call
chunks:
  %kidsptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 6
  %kids = load ptr, ptr %kidsptr, !tbaa !59
  %haskids = icmp ne ptr %kids, null
  br i1 %haskids, label %closekids, label %ownchunks
closekids:
  store ptr null, ptr %kidsptr, !tbaa !59
  call void @__olang_close_kids(ptr %kids)
  br label %ownchunks
ownchunks:
  %headptr = getelementptr %olang.scope, ptr %scope, i32 0, i32 0
  %head = load ptr, ptr %headptr, !tbaa !59
  %empty = icmp eq ptr %head, null
  br i1 %empty, label %done, label %give
  ; every chunk to the pool, out of line, so that what is left here is small; and this is always inlined, so a
  ; scope's header never escapes into a call and one allocating nothing on a path costs nothing there - its header
  ; kept in registers, the close folded away (LLVM's own estimate put it past the threshold for a cold call, and a
  ; loop's body scope then cost two stores and two tests every pass). The tail needs no reset: it is read only
  ; while the list is not empty, and set when the list next stops being empty
give:
  store ptr null, ptr %headptr, !tbaa !59
  ; -s: no chunk a scope gives back is reused at once - it is poisoned and held out of reach for a while
; @if !san
  ; one 4KB chunk, and no spare: it becomes the spare, here
  %hnextptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 0
  %hnext = load ptr, ptr %hnextptr
  %single = icmp eq ptr %hnext, null
  %hclassptr = getelementptr %olang.chunk, ptr %head, i32 0, i32 5
  %hclass = load i64, ptr %hclassptr
  %hsmall = icmp eq i64 %hclass, 0
  %spare = load ptr, ptr @__olang_pool_spare
  %nospare = icmp eq ptr %spare, null
  %one = and i1 %single, %hsmall
  %quick = and i1 %one, %nospare
  br i1 %quick, label %tospare, label %list
tospare:
  store ptr %head, ptr @__olang_pool_spare
  br label %done
list:
  call void @__olang_pool_give_list(ptr %head)
; @else
  call void @__olang_san_check_owner(ptr %head, ptr %scope)
  call void @__olang_san_quarantine_list(ptr %head)
; @end
  br label %done
done:
  ret void
}

; the command line, saved by "main" before anything else runs - a global initializer may read it (B5a)

; §11 X6 / B4a: what the runtime keeps of the process and offers std through "extern fn" - its command line, its
; environment, the error the last failing system call left, and the system calls whose C interface hands back a
; pointer or a struct, which X2 cannot receive. Each copies what it has into a buffer its caller supplies and returns
; a length (snprintf's contract: the whole length, whatever fitted), so nothing is ever handed back by address. A
; structure's offsets are the target's (cgLibcLayouts, B12a). -i has its own version of each (comptime.c), since these
; live in the built program and not in the compiler's process.
@__olang_argc = global i32 0
@__olang_argv = global ptr null
declare i64 @strlen(ptr)
declare ptr @getenv(ptr)
declare ptr @__errno_location()
declare i32 @stat(ptr, ptr)
declare i32 @lstat(ptr, ptr)
declare ptr @getpwuid(i32)
declare ptr @getgrgid(i32)
declare ptr @opendir(ptr)
declare ptr @readdir(ptr)
declare i32 @closedir(ptr)
declare ptr @realpath(ptr, ptr)
declare ptr @mkdtemp(ptr)

; up to cap bytes of the NUL-terminated s into buf, and s's whole length
define i64 @__olang_copy_cstr(ptr %s, ptr %buf, i64 %cap) {
entry:
  %len = call i64 @strlen(ptr %s)
  %pos = icmp sgt i64 %cap, 0
  %c = select i1 %pos, i64 %cap, i64 0
  %fits = icmp ult i64 %len, %c
  %n = select i1 %fits, i64 %len, i64 %c
  call void @llvm.memcpy.p0.p0.i64(ptr %buf, ptr %s, i64 %n, i1 false)
  ret i64 %len
}

define i64 @__olang_arg_count() {
entry:
  %n = load i32, ptr @__olang_argc
  %w = sext i32 %n to i64
  ret i64 %w
}

; argument i, or -1 past the last
define i64 @__olang_arg(i64 %i, ptr %buf, i64 %cap) {
entry:
  %n = load i32, ptr @__olang_argc
  %w = sext i32 %n to i64
  %ok = icmp ult i64 %i, %w
  br i1 %ok, label %have, label %none
have:
  %argv = load ptr, ptr @__olang_argv
  %slot = getelementptr ptr, ptr %argv, i64 %i
  %s = load ptr, ptr %slot
  %len = call i64 @__olang_copy_cstr(ptr %s, ptr %buf, i64 %cap)
  ret i64 %len
none:
  ret i64 -1
}

;; B19: fuzzing and what it found. The test harness names the test it runs (@__olang_test_name, its name as its run
; reports it) and the file whose tests these are (@__olang_test_file, as the command line gave it); under "olang test
; -fuzz" it hands each input libFuzzer makes to the one test fuzzed (@__olang_fuzz_data and its length - -1 where no
; fuzzer runs). std/fuzz reads them through the functions below, each copying into its caller's buffer as the ones
; above do. __olang_test_detach takes the running test's recovery point away, so a failed check on this thread aborts
; the process - what std/prop's child processes want, each a case of a property run on its own (B19a)
@__olang_test_name = global ptr null
@__olang_test_file = global ptr null
@__olang_fuzz_data = global ptr null
@__olang_fuzz_size = global i64 -1

define i64 @__olang_fuzz_input(ptr %buf, i64 %cap) {
entry:
  %n = load i64, ptr @__olang_fuzz_size
  %none = icmp slt i64 %n, 0
  br i1 %none, label %out, label %have
have:
  %pos = icmp sgt i64 %cap, 0
  %c = select i1 %pos, i64 %cap, i64 0
  %fits = icmp ult i64 %n, %c
  %k = select i1 %fits, i64 %n, i64 %c
  %d = load ptr, ptr @__olang_fuzz_data
  call void @llvm.memcpy.p0.p0.i64(ptr %buf, ptr %d, i64 %k, i1 false)
  br label %out
out:
  ret i64 %n
}

; a C string kept by the harness, or -1 where it has set none
define private i64 @__olang_kept_cstr(ptr %slot, ptr %buf, i64 %cap) {
entry:
  %s = load ptr, ptr %slot
  %none = icmp eq ptr %s, null
  br i1 %none, label %no, label %yes
yes:
  %len = call i64 @__olang_copy_cstr(ptr %s, ptr %buf, i64 %cap)
  ret i64 %len
no:
  ret i64 -1
}

define i64 @__olang_test_running(ptr %buf, i64 %cap) {
entry:
  %n = call i64 @__olang_kept_cstr(ptr @__olang_test_name, ptr %buf, i64 %cap)
  ret i64 %n
}

define i64 @__olang_test_source(ptr %buf, i64 %cap) {
entry:
  %n = call i64 @__olang_kept_cstr(ptr @__olang_test_file, ptr %buf, i64 %cap)
  ret i64 %n
}

define void @__olang_test_detach() {
entry:
  store ptr null, ptr @__olang_jmp_target
  ret void
}

;; B19b: benchmarks (std/bench). A benchmark build ("olang test -bench") is a test build whose allocator counts, per
; thread, the allocations it makes and their bytes (the "; @bench" lines of __olang_scope_alloc_a and
; __olang_scope_alloc_slow); every other build has the counters and never touches them, so it pays nothing.
; __olang_bench_on says which build this is; __olang_bench_instructions reads the instructions this thread has retired,
; from a hardware counter each thread opens on its first call (perf_event_open, user space only), or -1 where the
; machine or the kernel gives none (a container's seccomp filter often refuses the call); __olang_bench_keep hands a value to an empty piece of assembly, so the optimizer must compute it
@__olang_bench_allocs = thread_local(initialexec) global i64 0
@__olang_bench_bytes = thread_local(initialexec) global i64 0
@__olang_bench_perf = thread_local(initialexec) global i32 -2

define i64 @__olang_bench_on() {
entry:
  %on = alloca i64
  store i64 0, ptr %on
; @bench store i64 1, ptr %on
  %v = load i64, ptr %on
  ret i64 %v
}

define i64 @__olang_bench_allocs_made() {
entry:
  %n = load i64, ptr @__olang_bench_allocs
  ret i64 %n
}

define i64 @__olang_bench_bytes_made() {
entry:
  %n = load i64, ptr @__olang_bench_bytes
  ret i64 %n
}

define void @__olang_bench_keep(i64 %v) alwaysinline {
entry:
  call void asm sideeffect "", "r"(i64 %v)
  ret void
}

; perf_event_attr as its first version lays it out (64 bytes): type 0 (PERF_TYPE_HARDWARE) at 0, its size at 4, config
; 1 (PERF_COUNT_HW_INSTRUCTIONS) at 8, and the flags at 40 - exclude_kernel (bit 5) and exclude_hv (bit 6), counting
; from the moment it is opened. pid 0 and cpu -1: this thread, on whichever processor it runs
define i64 @__olang_bench_instructions() {
entry:
  %attr = alloca [64 x i8], align 8
  %buf = alloca i64
  %fd0 = load i32, ptr @__olang_bench_perf
  %untried = icmp eq i32 %fd0, -2
  br i1 %untried, label %open, label %have
open:
  call void @llvm.memset.p0.i64(ptr %attr, i8 0, i64 64, i1 false)
  store i32 0, ptr %attr
  %szp = getelementptr i8, ptr %attr, i64 4
  store i32 64, ptr %szp
  %cfgp = getelementptr i8, ptr %attr, i64 8
  store i64 1, ptr %cfgp
  %flp = getelementptr i8, ptr %attr, i64 40
  store i64 96, ptr %flp
; @if x86_64
  %fdw = call i64 (i64, ...) @syscall(i64 298, ptr %attr, i64 0, i64 -1, i64 -1, i64 0) ; SYS_perf_event_open
; @else
  %fdw = call i64 (i64, ...) @syscall(i64 241, ptr %attr, i64 0, i64 -1, i64 -1, i64 0) ; SYS_perf_event_open
; @end
  %fd1 = trunc i64 %fdw to i32
  %bad = icmp slt i64 %fdw, 0
  %fd2 = select i1 %bad, i32 -1, i32 %fd1
  store i32 %fd2, ptr @__olang_bench_perf
  br label %have
have:
  %fd = phi i32 [ %fd0, %entry ], [ %fd2, %open ]
  %none = icmp slt i32 %fd, 0
  br i1 %none, label %out, label %read
read:
  %n = call i64 @read(i32 %fd, ptr %buf, i64 8)
  %ok = icmp eq i64 %n, 8
  br i1 %ok, label %got, label %out
got:
  %v = load i64, ptr %buf
  ret i64 %v
out:
  ret i64 -1
}

; the variable "name" (NUL-terminated), or -1 when it is not set
define i64 @__olang_env(ptr %name, ptr %buf, i64 %cap) {
entry:
  %s = call ptr @getenv(ptr %name)
  %unset = icmp eq ptr %s, null
  br i1 %unset, label %none, label %have
have:
  %len = call i64 @__olang_copy_cstr(ptr %s, ptr %buf, i64 %cap)
  ret i64 %len
none:
  ret i64 -1
}

; the real path of "path" - absolute, with every symbolic link resolved - or -1 (errno says why)
define i64 @__olang_realpath(ptr %path, ptr %buf, i64 %cap) {
entry:
  %r = call ptr @realpath(ptr %path, ptr null)
  %bad = icmp eq ptr %r, null
  br i1 %bad, label %fail, label %have
have:
  %len = call i64 @__olang_copy_cstr(ptr %r, ptr %buf, i64 %cap)
  call void @free(ptr %r)
  ret i64 %len
fail:
  ret i64 -1
}

; S4: a new directory, named by the NUL-terminated template ending in six X's, which mkdtemp replaces with what
; makes the name unused - written over the template in place; 0, or -1 when it fails (errno says why)
define i32 @__olang_mkdtemp(ptr %template) {
entry:
  %r = call ptr @mkdtemp(ptr %template)
  %bad = icmp eq ptr %r, null
  %v = select i1 %bad, i32 -1, i32 0
  ret i32 %v
}

; the class of the error the last failing call on this thread left in errno, as std/os's os.Error numbers them -
; ENOENT 2: 1 (NOT_FOUND), EEXIST 17: 2, EACCES 13 and EPERM 1: 3, ENOTDIR 20: 4, EISDIR 21: 5, ENOTEMPTY 39: 6 - and
; for std/net's Error: ECONNREFUSED 111: 7, EADDRINUSE 98: 8, ETIMEDOUT 110 and EAGAIN 11 (a socket's timeout): 9,
; ECONNRESET 104, ECONNABORTED 103, EPIPE 32 and ENOTCONN 107: 10, ENETUNREACH 101 and EHOSTUNREACH 113: 11,
; EADDRNOTAVAIL 99 and EAFNOSUPPORT 97: 12, EINTR 4: 13 - and 0 for any other (Linux's numbers, the same on x86-64 and AArch64). Under
; interpret the compiler's own runtime answers, so a class its build lacks reads as 0
define i32 @__olang_err() {
entry:
  %p = call ptr @__errno_location()
  %e = load i32, ptr %p
  %r0 = add i32 0, 0
  %is0 = icmp eq i32 %e, 2
  %r1 = select i1 %is0, i32 1, i32 %r0
  %is1 = icmp eq i32 %e, 17
  %r2 = select i1 %is1, i32 2, i32 %r1
  %is2 = icmp eq i32 %e, 13
  %r3 = select i1 %is2, i32 3, i32 %r2
  %is3 = icmp eq i32 %e, 1
  %r4 = select i1 %is3, i32 3, i32 %r3
  %is4 = icmp eq i32 %e, 20
  %r5 = select i1 %is4, i32 4, i32 %r4
  %is5 = icmp eq i32 %e, 21
  %r6 = select i1 %is5, i32 5, i32 %r5
  %is6 = icmp eq i32 %e, 39
  %r7 = select i1 %is6, i32 6, i32 %r6
  %is7 = icmp eq i32 %e, 111
  %r8 = select i1 %is7, i32 7, i32 %r7
  %is8 = icmp eq i32 %e, 98
  %r9 = select i1 %is8, i32 8, i32 %r8
  %is9 = icmp eq i32 %e, 110
  %r10 = select i1 %is9, i32 9, i32 %r9
  %is10 = icmp eq i32 %e, 11
  %r11 = select i1 %is10, i32 9, i32 %r10
  %is11 = icmp eq i32 %e, 104
  %r12 = select i1 %is11, i32 10, i32 %r11
  %is12 = icmp eq i32 %e, 103
  %r13 = select i1 %is12, i32 10, i32 %r12
  %is13 = icmp eq i32 %e, 32
  %r14 = select i1 %is13, i32 10, i32 %r13
  %is14 = icmp eq i32 %e, 107
  %r15 = select i1 %is14, i32 10, i32 %r14
  %is15 = icmp eq i32 %e, 101
  %r16 = select i1 %is15, i32 11, i32 %r15
  %is16 = icmp eq i32 %e, 113
  %r17 = select i1 %is16, i32 11, i32 %r16
  %is17 = icmp eq i32 %e, 99
  %r18 = select i1 %is17, i32 12, i32 %r17
  %is18 = icmp eq i32 %e, 4
  %r19 = select i1 %is18, i32 13, i32 %r18
  %is19 = icmp eq i32 %e, 97
  %r20 = select i1 %is19, i32 12, i32 %r19
  ret i32 %r20
}

; stat(path) into out (eight words): out[0] the kind (1 a file, 2 a directory, 0 anything else), out[1] the size in bytes,
; out[2] the modification time in nanoseconds since the epoch, out[3] the permission bits (st_mode & 07777, setuid,
; setgid and sticky among them), out[4] the owner's user id, out[5] the group id, out[6] 1 when what is there is a
; symbolic link (only lstat sees one), out[7] 0; follow 1 is stat(2), 0 lstat(2); returns 0, or -1 when it fails
; (errno says why)
define i32 @__olang_statx(ptr %path, ptr %out, i32 %follow) {
entry:
  %st = alloca [@@STAT_BYTES@@ x i8], align 16
  %isf = icmp ne i32 %follow, 0
  br i1 %isf, label %dostat, label %dolstat
dostat:
  %rc1 = call i32 @stat(ptr %path, ptr %st)
  br label %joined
dolstat:
  %rc2 = call i32 @lstat(ptr %path, ptr %st)
  br label %joined
joined:
  %rc = phi i32 [ %rc1, %dostat ], [ %rc2, %dolstat ]
  %ok = icmp eq i32 %rc, 0
  br i1 %ok, label %have, label %fail
have:
  %mode.p = getelementptr i8, ptr %st, i64 @@STAT_MODE@@
  %mode.v = load i32, ptr %mode.p
  %mode = zext i32 %mode.v to i64
  %size.p = getelementptr i8, ptr %st, i64 @@STAT_SIZE@@
  %size.v = load i64, ptr %size.p
  %size = add i64 %size.v, 0
  %sec.p = getelementptr i8, ptr %st, i64 @@STAT_MTIM_SEC@@
  %sec.v = load i64, ptr %sec.p
  %sec = add i64 %sec.v, 0
  %nsec.p = getelementptr i8, ptr %st, i64 @@STAT_MTIM_NSEC@@
  %nsec.v = load i64, ptr %nsec.p
  %nsec = add i64 %nsec.v, 0
  %uid.p = getelementptr i8, ptr %st, i64 @@STAT_UID@@
  %uid.v = load i32, ptr %uid.p
  %uid = zext i32 %uid.v to i64
  %gid.p = getelementptr i8, ptr %st, i64 @@STAT_GID@@
  %gid.v = load i32, ptr %gid.p
  %gid = zext i32 %gid.v to i64
  %fmt = and i64 %mode, 61440 ; S_IFMT
  %isreg = icmp eq i64 %fmt, 32768 ; S_IFREG
  %isdir = icmp eq i64 %fmt, 16384 ; S_IFDIR
  %islnk = icmp eq i64 %fmt, 40960 ; S_IFLNK
  %k1 = select i1 %isdir, i64 2, i64 0
  %kind = select i1 %isreg, i64 1, i64 %k1
  store i64 %kind, ptr %out
  %o1 = getelementptr i64, ptr %out, i64 1
  store i64 %size, ptr %o1
  %ns = mul i64 %sec, 1000000000
  %t = add i64 %ns, %nsec
  %o2 = getelementptr i64, ptr %out, i64 2
  store i64 %t, ptr %o2
  %perm = and i64 %mode, 4095 ; 07777
  %o3 = getelementptr i64, ptr %out, i64 3
  store i64 %perm, ptr %o3
  %o4 = getelementptr i64, ptr %out, i64 4
  store i64 %uid, ptr %o4
  %o5 = getelementptr i64, ptr %out, i64 5
  store i64 %gid, ptr %o5
  %lnk = zext i1 %islnk to i64
  %o6 = getelementptr i64, ptr %out, i64 6
  store i64 %lnk, ptr %o6
  %o7 = getelementptr i64, ptr %out, i64 7
  store i64 0, ptr %o7
  ret i32 0
fail:
  ret i32 -1
}

; stat(path) into out, a symbolic link followed (see __olang_statx)
define i32 @__olang_stat(ptr %path, ptr %out) {
entry:
  %r = call i32 @__olang_statx(ptr %path, ptr %out, i32 1)
  ret i32 %r
}

; lstat(path) into out: a symbolic link itself, not what it names (see __olang_statx)
define i32 @__olang_lstat(ptr %path, ptr %out) {
entry:
  %r = call i32 @__olang_statx(ptr %path, ptr %out, i32 0)
  ret i32 %r
}

; the name of user (kind 0) or group (kind 1) id into buf, as __olang_arg gives an entry: its length, or -1 when the
; id has no name (the first field of struct passwd and struct group is the name, in glibc, musl and libSystem alike)
define i64 @__olang_idname(i64 %kind, i64 %id, ptr %buf, i64 %cap) {
entry:
  %isgrp = icmp eq i64 %kind, 1
  %id32 = trunc i64 %id to i32
  br i1 %isgrp, label %grp, label %usr
usr:
  %pw = call ptr @getpwuid(i32 %id32)
  br label %got
grp:
  %gr = call ptr @getgrgid(i32 %id32)
  br label %got
got:
  %rec = phi ptr [ %pw, %usr ], [ %gr, %grp ]
  %none = icmp eq ptr %rec, null
  br i1 %none, label %fail, label %have
have:
  %name = load ptr, ptr %rec
  %nn = icmp eq ptr %name, null
  br i1 %nn, label %fail, label %copy
copy:
  %len = call i64 @__olang_copy_cstr(ptr %name, ptr %buf, i64 %cap)
  ret i64 %len
fail:
  ret i64 -1
}

; the names in directory "path" - "." and ".." left out, each followed by a NUL, in the order the directory
; gives them - as many whole names as fit in cap bytes, and the bytes all of them take; -1 when it cannot be
; opened (errno says why)
define i64 @__olang_dir(ptr %path, ptr %buf, i64 %cap) {
entry:
  %d = call ptr @opendir(ptr %path)
  %bad = icmp eq ptr %d, null
  br i1 %bad, label %fail, label %loop
loop:
  %at = phi i64 [ 0, %entry ], [ %at, %skip ], [ %after, %next ]
  %e = call ptr @readdir(ptr %d)
  %end = icmp eq ptr %e, null
  br i1 %end, label %done, label %one
one:
  %name = getelementptr i8, ptr %e, i64 @@DIRENT_NAME@@
  %c0 = load i8, ptr %name
  %dot0 = icmp eq i8 %c0, 46
  br i1 %dot0, label %dot1, label %keep
dot1:
  %p1 = getelementptr i8, ptr %name, i64 1
  %c1 = load i8, ptr %p1
  %nul1 = icmp eq i8 %c1, 0
  br i1 %nul1, label %skip, label %dot2
dot2:
  %isdot1 = icmp eq i8 %c1, 46
  br i1 %isdot1, label %dot3, label %keep
dot3:
  %p2 = getelementptr i8, ptr %name, i64 2
  %c2 = load i8, ptr %p2
  %nul2 = icmp eq i8 %c2, 0
  br i1 %nul2, label %skip, label %keep
skip:
  br label %loop
keep:
  %len = call i64 @strlen(ptr %name)
  %len1 = add i64 %len, 1
  %after = add i64 %at, %len1
  %fits = icmp sle i64 %after, %cap
  br i1 %fits, label %copy, label %next
copy:
  %dst = getelementptr i8, ptr %buf, i64 %at
  call void @llvm.memcpy.p0.p0.i64(ptr %dst, ptr %name, i64 %len1, i1 false)
  br label %next
next:
  br label %loop
done:
  call i32 @closedir(ptr %d)
  ret i64 %at
fail:
  ret i64 -1
}

; the program named by the count NUL-terminated entries of args, started with them as its command line - the first
; looked up through PATH as posix_spawnp does - and with in, out and err (each -1 for this process's own) as its
; standard input, output and error, in the directory dir (NUL-terminated; empty for this process's own), without a
; shell; its process id, or -1 when it could not be started (errno says why - posix_spawnp gives its error as its
; result, which is put where __olang_err looks). The directory is changed to in the child, after the descriptors are
; set, by glibc's posix_spawn_file_actions_addchdir_np (2.29 and later; declared weak, so a C library without it
; still links) - and without it, by running the program through /bin/sh as 'cd -- "$0" && exec "$@"', the one place
; a shell stands between: the directory and the arguments are its arguments, never its script, so they reach the
; program as they are
declare i32 @posix_spawn_file_actions_init(ptr)
declare i32 @posix_spawn_file_actions_destroy(ptr)
declare i32 @posix_spawn_file_actions_adddup2(ptr, i32, i32)
declare extern_weak i32 @posix_spawn_file_actions_addchdir_np(ptr, ptr)
declare i32 @posix_spawnp(ptr, ptr, ptr, ptr, ptr, ptr)
declare i32 @posix_spawn(ptr, ptr, ptr, ptr, ptr, ptr)
declare i32 @posix_spawnattr_init(ptr)
declare i32 @posix_spawnattr_destroy(ptr)
declare i32 @posix_spawnattr_setflags(ptr, i16)
declare i32 @posix_spawnattr_setpgroup(ptr, i32)
@environ = external global ptr
@__olang_sh = constant [8 x i8] c"/bin/sh\00"
@__olang_sh_c = constant [3 x i8] c"-c\00"
@__olang_sh_cd = constant [24 x i8] c"cd -- \22$0\22 && exec \22$@\22\00"

;
; B3g: the program at %path run in this process's place, %count arguments packed as __olang_spawn's are its command
; line (the first the name it is run by, which need not be %path). What this process wrote is flushed first; returns -1,
; with errno set, only where it could not be started
declare i32 @execv(ptr, ptr)
define i32 @__olang_exec(ptr %path, ptr %args, i64 %count) {
entry:
  %none = icmp slt i64 %count, 1
  br i1 %none, label %inval, label %start
inval:
  %ep0 = call ptr @__errno_location()
  store i32 22, ptr %ep0 ; EINVAL
  ret i32 -1
start:
  %n1 = add i64 %count, 1
  %bytes = mul i64 %n1, 8
  %argv = call ptr @malloc(i64 %bytes)
  br label %loop
loop:
  %i = phi i64 [ 0, %start ], [ %i1, %step ]
  %p = phi ptr [ %args, %start ], [ %p1, %step ]
  %more = icmp slt i64 %i, %count
  br i1 %more, label %step, label %built
step:
  %slot = getelementptr ptr, ptr %argv, i64 %i
  store ptr %p, ptr %slot
  %len = call i64 @strlen(ptr %p)
  %len1 = add i64 %len, 1
  %p1 = getelementptr i8, ptr %p, i64 %len1
  %i1 = add i64 %i, 1
  br label %loop
built:
  %end = getelementptr ptr, ptr %argv, i64 %count
  store ptr null, ptr %end
  %fl = call i32 @fflush(ptr null)
  %rc = call i32 @execv(ptr %path, ptr %argv)
  call void @free(ptr %argv)
  ret i32 -1
}

define i32 @__olang_spawn(ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir) {
entry:
  %r = call i32 @__olang_spawn_as(ptr null, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir)
  ret i32 %r
}

; B19b: __olang_spawn with the program at %path, its command line's first argument the name it is run by (null: that
; first argument is the program, found on PATH as posix_spawnp finds it)
define i32 @__olang_spawn_as(ptr %path, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir) {
entry:
  %r = call i32 @__olang_spawn_flags(ptr %path, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, i32 0)
  ret i32 %r
}

; os.Process.Start with group: the program leads a process group of its own (posix_spawn's SETPGROUP, pgroup 0)
define i32 @__olang_spawn_group(ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir) {
entry:
  %r = call i32 @__olang_spawn_flags(ptr null, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, i32 1)
  ret i32 %r
}

define internal i32 @__olang_spawn_flags(ptr %path, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, i32 %group) {
entry:
  %grouped = icmp ne i32 %group, 0
  %flags = select i1 %grouped, i32 2, i32 0 ; POSIX_SPAWN_SETPGROUP
  %env = load ptr, ptr @environ
  %r = call i32 @__olang_spawn_all(ptr %path, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, ptr %env, i32 %flags)
  ret i32 %r
}

; os.Process.Start with an environment or a session of its own: the envCount NUL-terminated entries of env are the
; program's whole environment (envCount 0: this process's own), and flags posix_spawnattr_setflags' (SETSID, say)
define i32 @__olang_spawn_with(ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, ptr %env, i64 %envCount, i32 %flags) {
entry:
  %own = icmp slt i64 %envCount, 1
  br i1 %own, label %inherit, label %make
inherit:
  %environ = load ptr, ptr @environ
  %r0 = call i32 @__olang_spawn_all(ptr null, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, ptr %environ, i32 %flags)
  ret i32 %r0
make:
  %n1 = add i64 %envCount, 1
  %bytes = mul i64 %n1, 8
  %envp = call ptr @malloc(i64 %bytes)
  br label %loop
loop:
  %i = phi i64 [ 0, %make ], [ %i1, %step ]
  %p = phi ptr [ %env, %make ], [ %p1, %step ]
  %more = icmp slt i64 %i, %envCount
  br i1 %more, label %step, label %built
step:
  %slot = getelementptr ptr, ptr %envp, i64 %i
  store ptr %p, ptr %slot
  %len = call i64 @strlen(ptr %p)
  %len1 = add i64 %len, 1
  %p1 = getelementptr i8, ptr %p, i64 %len1
  %i1 = add i64 %i, 1
  br label %loop
built:
  %end = getelementptr ptr, ptr %envp, i64 %envCount
  store ptr null, ptr %end
  %r = call i32 @__olang_spawn_all(ptr null, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, ptr %envp, i32 %flags)
  %saved = call ptr @__errno_location()
  %code = load i32, ptr %saved
  call void @free(ptr %envp)
  store i32 %code, ptr %saved
  ret i32 %r
}

define internal i32 @__olang_spawn_all(ptr %path, ptr %args, i64 %count, i32 %in, i32 %out, i32 %err, ptr %dir, ptr %env, i32 %flags) {
entry:
  %attrs = alloca [512 x i8], align 16
  %fa = alloca [@@SPAWN_FILE_ACTIONS_BYTES@@ x i8], align 16
  %pid = alloca i32
  %none = icmp slt i64 %count, 1
  br i1 %none, label %inval, label %start
inval:
  %ep0 = call ptr @__errno_location()
  store i32 22, ptr %ep0 ; EINVAL
  ret i32 -1
start:
  %n1 = add i64 %count, 1
  %bytes = mul i64 %n1, 8
  %argv = call ptr @malloc(i64 %bytes)
  br label %loop
loop:
  %i = phi i64 [ 0, %start ], [ %i1, %step ]
  %p = phi ptr [ %args, %start ], [ %p1, %step ]
  %more = icmp slt i64 %i, %count
  br i1 %more, label %step, label %built
step:
  %slot = getelementptr ptr, ptr %argv, i64 %i
  store ptr %p, ptr %slot
  %len = call i64 @strlen(ptr %p)
  %len1 = add i64 %len, 1
  %p1 = getelementptr i8, ptr %p, i64 %len1
  %i1 = add i64 %i, 1
  br label %loop
built:
  %end = getelementptr ptr, ptr %argv, i64 %count
  store ptr null, ptr %end
  %ai = call i32 @posix_spawnattr_init(ptr %attrs)
  %flags16 = trunc i32 %flags to i16
  %flagged = icmp ne i32 %flags, 0
  br i1 %flagged, label %lead, label %led
lead:
  %af = call i32 @posix_spawnattr_setflags(ptr %attrs, i16 %flags16)
  %ag = call i32 @posix_spawnattr_setpgroup(ptr %attrs, i32 0) ; read with SETPGROUP alone
  br label %led
led:
  %fi = call i32 @posix_spawn_file_actions_init(ptr %fa)
  %hasIn = icmp sge i32 %in, 0
  br i1 %hasIn, label %dupIn, label %doneIn
dupIn:
  %d0 = call i32 @posix_spawn_file_actions_adddup2(ptr %fa, i32 %in, i32 0)
  br label %doneIn
doneIn:
  %hasOut = icmp sge i32 %out, 0
  br i1 %hasOut, label %dupOut, label %doneOut
dupOut:
  %d1 = call i32 @posix_spawn_file_actions_adddup2(ptr %fa, i32 %out, i32 1)
  br label %doneOut
doneOut:
  %hasErr = icmp sge i32 %err, 0
  br i1 %hasErr, label %dupErr, label %doneErr
dupErr:
  %d2 = call i32 @posix_spawn_file_actions_adddup2(ptr %fa, i32 %err, i32 2)
  br label %doneErr
doneErr:
  %first = load ptr, ptr %argv
  %named = icmp eq ptr %path, null
  %prog = select i1 %named, ptr %first, ptr %path
  %dir0 = load i8, ptr %dir
  %here = icmp eq i8 %dir0, 0
  br i1 %here, label %direct, label %moved
moved:
  %canChdir = icmp ne ptr @posix_spawn_file_actions_addchdir_np, null
  br i1 %canChdir, label %chdir, label %viaShell
chdir:
  %dc = call i32 @posix_spawn_file_actions_addchdir_np(ptr %fa, ptr %dir)
  br label %direct
direct:
  %rc1 = call i32 @posix_spawnp(ptr %pid, ptr %prog, ptr %fa, ptr %attrs, ptr %argv, ptr %env)
  br label %spawned
viaShell:
  %n5 = add i64 %count, 5
  %bytes5 = mul i64 %n5, 8
  %argv5 = call ptr @malloc(i64 %bytes5)
  store ptr @__olang_sh, ptr %argv5
  %s1 = getelementptr ptr, ptr %argv5, i64 1
  store ptr @__olang_sh_c, ptr %s1
  %s2 = getelementptr ptr, ptr %argv5, i64 2
  store ptr @__olang_sh_cd, ptr %s2
  %s3 = getelementptr ptr, ptr %argv5, i64 3
  store ptr %dir, ptr %s3
  %s4 = getelementptr ptr, ptr %argv5, i64 4
  call void @llvm.memcpy.p0.p0.i64(ptr %s4, ptr %argv, i64 %bytes, i1 false)
  store ptr %prog, ptr %s4
  %rc2 = call i32 @posix_spawn(ptr %pid, ptr @__olang_sh, ptr %fa, ptr %attrs, ptr %argv5, ptr %env)
  call void @free(ptr %argv5)
  br label %spawned
spawned:
  %rc = phi i32 [ %rc1, %direct ], [ %rc2, %viaShell ]
  %fd = call i32 @posix_spawn_file_actions_destroy(ptr %fa)
  %ad = call i32 @posix_spawnattr_destroy(ptr %attrs)
  call void @free(ptr %argv)
  %ok = icmp eq i32 %rc, 0
  br i1 %ok, label %started, label %failed
started:
  %v = load i32, ptr %pid
  ret i32 %v
failed:
  %ep = call ptr @__errno_location()
  store i32 %rc, ptr %ep
  ret i32 -1
}


; S1, S2 (§11 X6): a call on a stack of a given size, and a message for a crash. os.RunOnStack runs a function value
; - its code, taking its environment as its one argument (X3) - on a thread of its own made with that stack, and waits
; for it, so it is the call f() would be, on a bigger stack: nothing runs beside it. In a test the thread has a
; recovery point of its own, and a check failing, an "unreachable" or a "!" on it ends there and is passed on to the
; caller's, which unwinds and jumps as it would have had f run on its own thread; so f behaves as it would called
; directly. The thread's chunk pool goes where every thread reuses it (O8b) when it ends, and the rest back to the
; system.
; os.OnCrash keeps a copy of its message and handles the fatal signals: on an alternate stack - one per thread, made
; when a thread the runtime runs olang code on starts after OnCrash, or at OnCrash for the thread calling it - so even
; a stack overflow is reported; the handler writes the message with write() and nothing else, then raises the signal
; again with the default action restored, so the process ends as it would have, status and core dump included.
declare i32 @pthread_attr_init(ptr)
declare i32 @pthread_attr_destroy(ptr)
declare i32 @pthread_attr_setstacksize(ptr, i64)
declare i32 @pthread_join(i64, ptr)
declare i32 @sigaction(i32, ptr, ptr)
declare i32 @sigaltstack(ptr, ptr)
declare i32 @raise(i32)
declare i64 @write(i32, ptr, i64)
declare ptr @dlsym(ptr, ptr)
; code, environment, whether a test is running, the value a jump out of the thread carried (0: none), the
; program's scope as the caller reaches it (O1b: a worker's part of it), and who the caller is (P2)
%olang.stackrun = type { ptr, ptr, i32, i32, ptr, ptr }
; glibc's own answer to the least stack a thread may have - its guard, its static TLS and PTHREAD_STACK_MIN
; - found at run time, as Rust's std finds it: a private symbol, so never linked against
@__olang_minstack_name = unnamed_addr constant [23 x i8] c"__pthread_get_minstack\00"
; OnCrash's message, its length first, and this thread's alternate stack
@__olang_crash_msg = global ptr null
@__olang_crash_stack = thread_local(initialexec) global ptr null

define void @__olang_run_on_stack(i64 %bytes, ptr %code, ptr %env) {
entry:
  %attr = alloca [@@PTHREAD_ATTR_BYTES@@ x i8], align 16
  %tid = alloca i64
  %run = alloca %olang.stackrun, align 8
  %codep = getelementptr %olang.stackrun, ptr %run, i32 0, i32 0
  store ptr %code, ptr %codep
  %envp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 1
  store ptr %env, ptr %envp
  ; P2: the thread is the caller as far as any scope can tell - the caller waits for it, so the two never build at once
  %selfp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 5
  %me = load ptr, ptr @__olang_self
  store ptr %me, ptr %selfp
  %tgt = load ptr, ptr @__olang_jmp_target
  %intest = icmp ne ptr %tgt, null
  %t = zext i1 %intest to i32
  %testp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 2
  store i32 %t, ptr %testp
  %leftp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 3
  store i32 0, ptr %leftp
  %progp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 4
  %prog = load ptr, ptr @__olang_prog_scope
  store ptr %prog, ptr %progp
  ; a size below the least a thread may have is raised to it: what glibc says it needs, which counts the static
  ; TLS the stack also holds - else the system's PTHREAD_STACK_MIN, at least 16KB
  %ai = call i32 @pthread_attr_init(ptr %attr)
  %min = call i64 @sysconf(i32 75) ; _SC_THREAD_STACK_MIN
  %minok = icmp sgt i64 %min, 16384
  %floor = select i1 %minok, i64 %min, i64 16384
  %gm = call ptr @dlsym(ptr null, ptr @__olang_minstack_name)
  %hasgm = icmp ne ptr %gm, null
  br i1 %hasgm, label %askglibc, label %sized
askglibc:
  %gmv = call i64 %gm(ptr %attr)
  br label %sized
sized:
  %need = phi i64 [ %floor, %entry ], [ %gmv, %askglibc ]
  %needmore = icmp sgt i64 %need, %floor
  %least = select i1 %needmore, i64 %need, i64 %floor
  %small = icmp slt i64 %bytes, %least
  %size = select i1 %small, i64 %least, i64 %bytes
  %ss = call i32 @pthread_attr_setstacksize(ptr %attr, i64 %size)
  %ssok = icmp eq i32 %ss, 0
  br i1 %ssok, label %create, label %refused
create:
  %rc = call i32 @pthread_create(ptr %tid, ptr %attr, ptr @__olang_stack_main, ptr %run)
  %ad = call i32 @pthread_attr_destroy(ptr %attr)
  %rcok = icmp eq i32 %rc, 0
  br i1 %rcok, label %started, label %failed
refused:
  %ad2 = call i32 @pthread_attr_destroy(ptr %attr)
  br label %failed
  ; a thread the system will not make with that stack: a guarantee broken, as P1c's task
failed:
  call void @__olang_check_failed(ptr @__olang_msg_stack)
  ret void
started:
  %tv = load i64, ptr %tid
  %jr = call i32 @pthread_join(i64 %tv, ptr null)
  %left = load i32, ptr %leftp
  %stayed = icmp eq i32 %left, 0
  br i1 %stayed, label %done, label %onward
  ; f left its test on its own thread: the caller's test leaves the same way, its scopes unwound first (P1d)
onward:
  %mk = load ptr, ptr @__olang_unwind_mark
  call void @__olang_unwind_to(ptr %mk)
  call void @longjmp(ptr %tgt, i32 %left)
  unreachable
done:
  ret void
}

; the thread: f run, behind a recovery point of its own while a test is running, then its pool given back.
; Nothing is written between the setjmp and a jump to it but by the thread's own code (the volatile question X3b
; answers for the harness): %%run is read after the landing, and set before the setjmp
define ptr @__olang_stack_main(ptr %run) {
entry:
  %jb = alloca [@@JMP_BUF_BYTES@@ x i8], align 16
  call void @__olang_alt_stack()
; @prof %proftop = call ptr @llvm.frameaddress.p0(i32 0)
; @prof call void @__olang_prof_thread(ptr %proftop)
  ; the program's scope is reached as the caller reaches it - through a worker's part of it when a task called (O1b):
  ; this thread starts with the real one, which another task, or the thread the join lets go on, may be using - and
  ; every scope as the caller would (P2): the caller is parked until this thread is done
  %progp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 4
  %prog = load ptr, ptr %progp
  store ptr %prog, ptr @__olang_prog_scope
  %selfp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 5
  %caller = load ptr, ptr %selfp
  store ptr %caller, ptr @__olang_self
  %codep = getelementptr %olang.stackrun, ptr %run, i32 0, i32 0
  %code = load ptr, ptr %codep
  %envp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 1
  %env = load ptr, ptr %envp
  %testp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 2
  %test = load i32, ptr %testp
  %intest = icmp ne i32 %test, 0
  br i1 %intest, label %guard, label %plain
plain:
  call void %code(ptr %env)
  br label %out
guard:
  store ptr %jb, ptr @__olang_jmp_target
  %r = call i32 @setjmp(ptr %jb)
  %first = icmp eq i32 %r, 0
  br i1 %first, label %call, label %landed
call:
  call void %code(ptr %env)
  br label %cleared
landed:
  %leftp = getelementptr %olang.stackrun, ptr %run, i32 0, i32 3
  store i32 %r, ptr %leftp
  br label %cleared
cleared:
  store ptr null, ptr @__olang_jmp_target
  br label %out
out:
  call void @__olang_pool_share()
  call void @__olang_pool_drain()
  call void @__olang_region_lists_drain()
  call void @__olang_alt_stack_free()
; @prof call void @__olang_prof_thread_end()
  ret ptr null
}

; S2: this thread's alternate stack, made once OnCrash has said what to write - 64KB, room for the signal frame
; of the widest vector registers and the handler's few calls
define void @__olang_alt_stack() {
entry:
  %m = load atomic ptr, ptr @__olang_crash_msg acquire, align 8
  %none = icmp eq ptr %m, null
  br i1 %none, label %done, label %make
make:
  call void @__olang_alt_stack_make()
  br label %done
done:
  ret void
}

; this thread's alternate stack made, where it has none: OnCrash's handler runs on it, and so does the profiler's
; sampler (B20), which makes it at a thread's start - the one stack serves both, given back as the thread ends
define void @__olang_alt_stack_make() {
entry:
  %ss = alloca [24 x i8], align 8
  %have = load ptr, ptr @__olang_crash_stack
  %made = icmp ne ptr %have, null
  br i1 %made, label %done, label %make
make:
  %mem = call ptr @malloc(i64 65536)
  %got = icmp ne ptr %mem, null
  br i1 %got, label %set, label %done
set:
  store ptr %mem, ptr %ss
  %fp = getelementptr i8, ptr %ss, i64 8
  store i32 0, ptr %fp
  %zp = getelementptr i8, ptr %ss, i64 16
  store i64 65536, ptr %zp
  %rc = call i32 @sigaltstack(ptr %ss, ptr null)
  store ptr %mem, ptr @__olang_crash_stack
  br label %done
done:
  ret void
}

; a thread that ends gives its alternate stack back: switched off first, then freed
define void @__olang_alt_stack_free() {
entry:
  %ss = alloca [24 x i8], align 8
  %have = load ptr, ptr @__olang_crash_stack
  %none = icmp eq ptr %have, null
  br i1 %none, label %done, label %off
off:
  call void @llvm.memset.p0.i64(ptr %ss, i8 0, i64 24, i1 false)
  %fp = getelementptr i8, ptr %ss, i64 8
  store i32 2, ptr %fp ; SS_DISABLE
  %rc = call i32 @sigaltstack(ptr %ss, ptr null)
  call void @free(ptr %have)
  store ptr null, ptr @__olang_crash_stack
  br label %done
done:
  ret void
}

; the handler: the message written, as much of it as write() takes, then the signal again - its action reset
; to the default before this ran (SA_RESETHAND), so the process ends as the signal ends it
define void @__olang_crash_handler(i32 %sig) {
entry:
  call void @__olang_crash_say()
  %r = call i32 @raise(i32 %sig)
  ret void
}

; OnCrash's message written to standard error, with write() alone (a signal handler and a failure's end say it)
define void @__olang_crash_say() {
entry:
  %m = load atomic ptr, ptr @__olang_crash_msg acquire, align 8
  %none = icmp eq ptr %m, null
  br i1 %none, label %again, label %say
say:
  %n = load i64, ptr %m
  %data = getelementptr i8, ptr %m, i64 8
  br label %loop
loop:
  %p = phi ptr [ %data, %say ], [ %p1, %more ]
  %left = phi i64 [ %n, %say ], [ %left1, %more ]
  %all = icmp sle i64 %left, 0
  br i1 %all, label %again, label %put
put:
  %w = call i64 @write(i32 2, ptr %p, i64 %left)
  %wrote = icmp sgt i64 %w, 0
  br i1 %wrote, label %more, label %again
more:
  %p1 = getelementptr i8, ptr %p, i64 %w
  %left1 = sub i64 %left, %w
  br label %loop
again:
  ret void
}

; S2: the message kept (a copy: the text it came from belongs to a scope), the alternate stack of this thread
; made, and the handler installed for the fatal signals. Called again, the message is replaced
define void @__olang_on_crash(ptr %msg, i64 %len) {
entry:
  %sa = alloca [@@SIGACTION_BYTES@@ x i8], align 16
  %pos = icmp sgt i64 %len, 0
  %n = select i1 %pos, i64 %len, i64 0
  %bytes = add i64 %n, 8
  %copy = call ptr @malloc(i64 %bytes)
  call void @__olang_alloc_check(ptr %copy)
  store i64 %n, ptr %copy
  %data = getelementptr i8, ptr %copy, i64 8
  call void @llvm.memcpy.p0.p0.i64(ptr %data, ptr %msg, i64 %n, i1 false)
  store atomic ptr %copy, ptr @__olang_crash_msg release, align 8
  call void @__olang_alt_stack()
  call void @llvm.memset.p0.i64(ptr %sa, i8 0, i64 @@SIGACTION_BYTES@@, i1 false)
  store ptr @__olang_crash_handler, ptr %sa
  %flagsp = getelementptr i8, ptr %sa, i64 @@SIGACTION_FLAGS@@
  store i32 -939524096, ptr %flagsp ; SA_ONSTACK | SA_RESETHAND | SA_NODEFER
  ; the fatal signals: SIGSEGV 11, SIGBUS 7, SIGFPE 8, SIGILL 4, SIGABRT 6
  ; B2f: under -s the sanitizer's handler keeps SIGSEGV, and this action becomes what it falls back to for a fault
  ; that is not its own - so a use after a scope closed is still reported as one, and any other fault as before
; @if !san
  %s0 = call i32 @sigaction(i32 11, ptr %sa, ptr null)
; @else
  call void @llvm.memcpy.p0.p0.i64(ptr @__olang_san_old, ptr %sa, i64 @@SIGACTION_BYTES@@, i1 false)
; @end
  %s1 = call i32 @sigaction(i32 7, ptr %sa, ptr null)
  %s2 = call i32 @sigaction(i32 8, ptr %sa, ptr null)
  %s3 = call i32 @sigaction(i32 4, ptr %sa, ptr null)
  %s4 = call i32 @sigaction(i32 6, ptr %sa, ptr null)
  ret void
}



; E11c: a rendering built in one pass - text that grows as it is written, { ptr data, i64 len, i64 cap, ptr scope,
; ptr node }: data starts in a small room beside the builder and, once it outgrows that, grows in a scope of the builder's
; own - made on that first growth, so a frame that never outgrows its room keeps no header (@__olang_sb_scratch), and
; closed when the text is copied out (@__olang_sb_done). While a test runs the scope is the frame's, made with the
; builder and pushed on the unwind chain where the builder is made (node: its unwind node, null outside a test build), so
; a test left part way through a rendering reclaims its chunks, and the chain stays in the order frames are in
;
; room for need more bytes past what it holds - the place they go: inline where it fits, else grown
define ptr @__olang_sb_room(ptr %sb, i64 %need) alwaysinline {
entry:
  %lenp = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 1
  %capp = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 2
  %len = load i64, ptr %lenp
  %cap = load i64, ptr %capp
  %want = add i64 %len, %need
  %fits = icmp ule i64 %want, %cap
  br i1 %fits, label %ok, label %grow
ok:
  %data = load ptr, ptr %sb
  %p = getelementptr i8, ptr %data, i64 %len
  ret ptr %p
grow:
  %g = call ptr @__olang_sb_grow(ptr %sb, i64 %need)
  ret ptr %g
}

; ...grown: in the arena of the builder's scope, at least doubling, so building n bytes copies fewer than 2n and
; leaves fewer than 2n behind there
define ptr @__olang_sb_grow(ptr %sb, i64 %need) noinline {
entry:
  %lenp = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 1
  %capp = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 2
  %len = load i64, ptr %lenp
  %cap = load i64, ptr %capp
  %data = load ptr, ptr %sb
  %want = add i64 %len, %need
  %dbl = shl i64 %cap, 1
  %more = icmp ugt i64 %dbl, %want
  %nc = select i1 %more, i64 %dbl, i64 %want
  %scopep = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 3
  %scope0 = load ptr, ptr %scopep
  %none = icmp eq ptr %scope0, null
  br i1 %none, label %mk, label %have
mk:
  %made = call ptr @__olang_sb_scratch(ptr %scopep)
  br label %have
have:
  %scope = phi ptr [ %scope0, %entry ], [ %made, %mk ]
  %nd = call ptr @__olang_scope_alloc(ptr %scope, i64 %nc)
  call void @llvm.memcpy.p0.p0.i64(ptr %nd, ptr %data, i64 %len, i1 false)
  store ptr %nd, ptr %sb
  store i64 %nc, ptr %capp
  %p = getelementptr i8, ptr %nd, i64 %len
  ret ptr %p
}

; the builder's own scope, on its first growth outside a test build (in one the frame's is made with the builder)
define ptr @__olang_sb_scratch(ptr %scopep) noinline {
entry:
  %h = call ptr @malloc(i64 56)
  call void @__olang_alloc_check(ptr %h)
  store %olang.scope zeroinitializer, ptr %h
  store ptr %h, ptr %scopep
  ret ptr %h
}

; the text copied out: the builder's own scope, if it has one, closed - and freed, made by @__olang_sb_scratch
; (the frame's, in a test build, is popped off the unwind chain where the builder was made)
define void @__olang_sb_done(ptr %sb) {
entry:
  %scopep = getelementptr { ptr, i64, i64, ptr, ptr }, ptr %sb, i32 0, i32 3
  %h = load ptr, ptr %scopep
  %none = icmp eq ptr %h, null
  br i1 %none, label %done, label %close
close:
  call void @__olang_scope_close(ptr %h)
  %nodep = getelementptr { ptr, i64, i64, ptr, ptr }, ptr %sb, i32 0, i32 4
  %node = load ptr, ptr %nodep
  %inframe = icmp ne ptr %node, null
  br i1 %inframe, label %done, label %free
free:
  call void @free(ptr %h)
  br label %done
done:
  ret void
}

; k more bytes written where @__olang_sb_room said
define void @__olang_sb_add(ptr %sb, i64 %k) {
entry:
  %lenp = getelementptr { ptr, i64, i64, ptr }, ptr %sb, i32 0, i32 1
  %len = load i64, ptr %lenp
  %l2 = add i64 %len, %k
  store i64 %l2, ptr %lenp
  ret void
}

; n bytes from src appended
define void @__olang_sb_put(ptr %sb, ptr %src, i64 %n) {
entry:
  %p = call ptr @__olang_sb_room(ptr %sb, i64 %n)
  call void @llvm.memcpy.p0.p0.i64(ptr %p, ptr %src, i64 %n, i1 false)
  call void @__olang_sb_add(ptr %sb, i64 %n)
  ret void
}



; E11a: a float's text (@__olang_fmt_float and what it needs, the powers of ten among them). Under LTO a program that
; renders no float keeps none of it, the 11KB of powers included
;
; E11a: a float's text by trying - the fewest digits p for which "%.*e" (p - 1) reads back, rounded to the type,
; as v; then laid out as "%.17g" would. An infinity or a NaN is "%.17g"'s own. v - v is 0 exactly when v is
; finite. Up to seventeen tries, so @__olang_fmt_float (below) computes the digits directly and comes here only
; for the tiniest values, where the two agree - floatShortestByTries in util.c is this in C
@__olang_fmt_e = unnamed_addr constant [5 x i8] c"%.*e\00"
@__olang_fmt_s = unnamed_addr constant [3 x i8] c"%s\00"
@__olang_fmt_fpad = unnamed_addr constant [15 x i8] c"%.*s%c%.*s%.*s\00"
@__olang_fmt_fmid = unnamed_addr constant [16 x i8] c"%.*s%c%.*s.%.*s\00"
@__olang_fmt_fsmall = unnamed_addr constant [17 x i8] c"%.*s0.%.*s%c%.*s\00"
@__olang_fmt_minus = unnamed_addr constant [2 x i8] c"-\00"
@__olang_fmt_zeros = unnamed_addr constant [20 x i8] c"0000000000000000000\00"
define i64 @__olang_fmt_float_tries(ptr %buf, i64 %cap, double %v, i32 %kind) {
entry:
  %e = alloca [40 x i8]
  %vv = fsub double %v, %v
  %fin = fcmp oeq double %vv, 0.0
  br i1 %fin, label %try, label %special
  ; every NaN renders as "nan": snprintf would print the sign, which for a NaN an operation made is unspecified
  ; (E33a) - LLVM folds 0/0 to +NaN where x86 computes -NaN
special:
  %isnan = fcmp uno double %v, %v
  %w = select i1 %isnan, double 0x7FF8000000000000, double %v
  %ns = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %buf, i64 %cap, ptr @__olang_fmt_g, double %w)
  %ns64 = sext i32 %ns to i64
  ret i64 %ns64
try:
  %p = phi i32 [ 1, %entry ], [ %p1, %next ]
  %pm1 = sub i32 %p, 1
  %ne = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %e, i64 40, ptr @__olang_fmt_e, i32 %pm1, double %v)
  %back = call double @strtod(ptr %e, ptr null)
  switch i32 %kind, label %r64 [ i32 1, label %r32 i32 2, label %r16 i32 3, label %rb16 ]
r32:
  %t32 = fptrunc double %back to float
  %w32 = fpext float %t32 to double
  br label %cmp
r16:
  %t16 = fptrunc double %back to half
  %w16 = fpext half %t16 to double
  br label %cmp
rb16:
  %tb16 = fptrunc double %back to bfloat
  %wb16 = fpext bfloat %tb16 to double
  br label %cmp
r64:
  br label %cmp
cmp:
  %r = phi double [ %w32, %r32 ], [ %w16, %r16 ], [ %wb16, %rb16 ], [ %back, %r64 ]
  %same = fcmp oeq double %r, %v
  %last = icmp sge i32 %p, 17
  %stop = or i1 %same, %last
  br i1 %stop, label %found, label %next
next:
  %p1 = add i32 %p, 1
  br label %try
  ; e is "[-]d[.ddd]e+XX" with p digits: the sign, the first digit, the rest from s + 2, the exponent after the e
found:
  %c0 = load i8, ptr %e
  %neg = icmp eq i8 %c0, 45
  %negi = zext i1 %neg to i32
  %neg64 = zext i1 %neg to i64
  %s = getelementptr i8, ptr %e, i64 %neg64
  %d1 = load i8, ptr %s
  %d1i = zext i8 %d1 to i32
  %rest = getelementptr i8, ptr %s, i64 2
  %onedig = icmp eq i32 %p, 1
  %p64 = sext i32 %p to i64
  %pp1 = add i64 %p64, 1
  %eoff = select i1 %onedig, i64 1, i64 %pp1
  %eat = getelementptr i8, ptr %s, i64 %eoff
  %xat = getelementptr i8, ptr %eat, i64 1
  %x64 = call i64 @strtol(ptr %xat, ptr null, i32 10)
  %x = trunc i64 %x64 to i32
  %xlo = icmp slt i32 %x, -4
  %xhi = icmp sge i32 %x, 17
  %sci = or i1 %xlo, %xhi
  br i1 %sci, label %wsci, label %fixed
wsci:
  %n1 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %buf, i64 %cap, ptr @__olang_fmt_s, ptr %e)
  br label %out
fixed:
  %pad = icmp sge i32 %x, %pm1
  br i1 %pad, label %wpad, label %notpad
wpad:
  %z = sub i32 %x, %pm1
  %n2 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %buf, i64 %cap, ptr @__olang_fmt_fpad, i32 %negi, ptr @__olang_fmt_minus, i32 %d1i, i32 %pm1, ptr %rest, i32 %z, ptr @__olang_fmt_zeros)
  br label %out
notpad:
  %pos = icmp sge i32 %x, 0
  br i1 %pos, label %wmid, label %wsmall
wmid:
  %xs = sext i32 %x to i64
  %tail = getelementptr i8, ptr %rest, i64 %xs
  %tn = sub i32 %pm1, %x
  %n3 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %buf, i64 %cap, ptr @__olang_fmt_fmid, i32 %negi, ptr @__olang_fmt_minus, i32 %d1i, i32 %x, ptr %rest, i32 %tn, ptr %tail)
  br label %out
wsmall:
  %nz = sub i32 -1, %x
  %n4 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr %buf, i64 %cap, ptr @__olang_fmt_fsmall, i32 %negi, ptr @__olang_fmt_minus, i32 %nz, ptr @__olang_fmt_zeros, i32 %d1i, i32 %pm1, ptr %rest)
  br label %out
out:
  %n = phi i32 [ %n1, %wsci ], [ %n2, %wpad ], [ %n3, %wmid ], [ %n4, %wsmall ]
  %n64 = sext i32 %n to i64
  ret i64 %n64
}

@__olang_pow10m = unnamed_addr constant [1392 x i64] [i64 -391859759250406776, i64 1671618768450675795, i64 -7162441377172586091, i64 1044761730281672372, i64 -4341365703038344710, i64 5917638181279478369, i64 -815021110370542984, i64 -1826324310255427847, i64 -7426917221622671221, i64 -8058981721550724260, i64 -4671960508600951122, i64 8373016921771146291, i64 -1228264617323800998, i64 1242899115359157055, i64 -7685194413468457480, i64 5388497965526861063, i64 -4994806998408183946, i64 6735622456908576329, i64 -1631822729582842029, i64 -803843965719055396, i64 -7937418233630358124, i64 8720969558280366185, i64 -5310086773610559751, i64 -7545532125859093884, i64 -2025922448585811785, i64 -208543120469091547, i64 -8183730558007214222, i64 -130339450293182217, i64 -5617977179081629873, i64 -4774610331293865675, i64 -2410785455424649437, i64 -5968262914117332094, i64 -8424269937281487754, i64 5493207715531443249, i64 -5918651403174471789, i64 -2356862392440471747, i64 -2786628235540701832, i64 -2946077990550589683, i64 -8659171674854020501, i64 -8758827771735200408, i64 -6212278575140137722, i64 7498209359040551106, i64 -3153662200497784248, i64 149389661945913074, i64 -8888567902952197011, i64 93368538716195671, i64 -6499023860262858360, i64 4728396691822632493, i64 -3512093806901185046, i64 5910495864778290617, i64 -9112587656954322510, i64 8305745933913819539, i64 -6779048552765515233, i64 1158810380537498616, i64 -3862124672529506138, i64 -3163173042755514634, i64 -215969822234494768, i64 -8565652321871781196, i64 -7052510166537641086, i64 6175682344898606512, i64 -4203951689744663454, i64 -1503769105731517667, i64 -643253593753441413, i64 -6491397400591784988, i64 -7319562523736982739, i64 5166248661484910190, i64 -4537767136243840520, i64 -7377247228426025974, i64 -1060522901877412746, i64 -4609873017105144563, i64 -7580355841314464822, i64 4036358391950366504, i64 -4863758783215693124, i64 -4177924046916817678, i64 -1468012460592228501, i64 -610719040218634194, i64 -7835036815511224669, i64 8841672636718129437, i64 -5182110000961642932, i64 6440404777470273892, i64 -1865951482774665761, i64 8050505971837842365, i64 -8083748704375247957, i64 -6497648813669818282, i64 -5492999862041672042, i64 -8122061017087272852, i64 -2254563809124702148, i64 3682481783923072647, i64 -8326631408344020699, i64 -6921820921902855404, i64 -5796603242002637969, i64 571095884476206553, i64 -2634068034075909558, i64 -3897816162832129712, i64 -8563821548938525330, i64 -4741978110983775022, i64 -6093090917745768758, i64 7907585416552444934, i64 -3004677628754823043, i64 661109733835780360, i64 -8795452545612846258, i64 2719036592861056677, i64 -6382629663588669919, i64 -5824576295778454962, i64 -3366601061058449494, i64 1942651667131707105, i64 -9021654690802612790, i64 5825843310384704845, i64 -6665382345075878084, i64 -1941067898873894752, i64 -3720041912917459700, i64 2185351144835019464, i64 -38366372719436721, i64 2731688931043774330, i64 -6941508010590729807, i64 8624834609543440812, i64 -4065198994811024355, i64 -3054014793352862697, i64 -469812725086392539, i64 5405853545163697437, i64 -7211161980820077193, i64 5684501474941004850, i64 -4402266457597708587, i64 2493940825248868159, i64 -891147053569747830, i64 7729112049988473103, i64 -7474495936122174250, i64 -9004363024039368023, i64 -4731433901725329908, i64 2579604275232953683, i64 -1302606358729274481, i64 3224505344041192104, i64 -7731658001846878407, i64 8932844867666826921, i64 -5052886483881210105, i64 -2669001970698630061, i64 -1704422086424124727, i64 -3336252463373287576, i64 -7982792831656159810, i64 2526528228819083169, i64 -5366805021142811859, i64 -6065211750830921846, i64 -2096820258001126919, i64 1641857348316123500, i64 -8228041688891786181, i64 -5891368184943504669, i64 -5673366092687344822, i64 -7364210231179380836, i64 -2480021597431793123, i64 4629795266307937667, i64 -8467542526035952558, i64 5199465050656154994, i64 -5972742139117552794, i64 -2724040723534582065, i64 -2854241655469553088, i64 -8016736922845615486, i64 -8701430062309552536, i64 6518754469289960081, i64 -6265101559459552766, i64 8148443086612450102, i64 -3219690930897053053, i64 962181821410786819, i64 -8929835859451740015, i64 -1704479370831952190, i64 -6550608805887287114, i64 7092772823314835570, i64 -3576574988931720989, i64 -357406007711231345, i64 -9152888395723407474, i64 8999993282035256217, i64 -6829424476226871438, i64 2026619565689294464, i64 -3925094576856201394, i64 -6690097579743157728, i64 -294682202642863838, i64 5472436080603216552, i64 -7101705404292871755, i64 8031958568804398249, i64 -4265445736938701790, i64 -3795109844276665901, i64 -720121152745989333, i64 9091170749936331336, i64 -7367604748107325189, i64 3376138709496513133, i64 -4597819916706768583, i64 -391512631556746488, i64 -1135588877456072824, i64 8733981247408842698, i64 -7627272076051127371, i64 5458738279630526686, i64 -4922404076636521310, i64 -7011635205744005354, i64 -1541319077368263733, i64 5070514048102157020, i64 -7880853450996246689, i64 863228270850154185, i64 -5239380795317920458, i64 -3532650679864695173, i64 -1937539975720012668, i64 -9027499368258256870, i64 -8128491512466089774, i64 -3336344095947716592, i64 -5548928372155224313, i64 -8782116138362033643, i64 -2324474446766642487, i64 7469098900757009562, i64 -8370325556870233411, i64 -2249342214667950880, i64 -5851220927660403859, i64 6411694268519837208, i64 -2702340141148116920, i64 -5820440219632367202, i64 -8606491615858654931, i64 7891439908798240259, i64 -6146428501395930760, i64 -3970758169284363389, i64 -3071349608317525546, i64 -351761693178066332, i64 -8837122532839535322, i64 6697677969404790399, i64 -6434717147622031249, i64 -851274575098787810, i64 -3431710416100151157, i64 -1064093218873484762, i64 -9062348037703676329, i64 8558313775058847832, i64 -6716249028702207507, i64 6086206200396171886, i64 -3783625267450371480, i64 -6227300304786948855, i64 -117845565885576446, i64 -3172439362556298164, i64 -6991182506319567135, i64 -4288617610811380305, i64 -4127292114472071014, i64 3862600023340550427, i64 -547429124662700864, i64 -4395122007679087774, i64 -7259672230555269896, i64 8782263791269039901, i64 -4462904269766699466, i64 -7468914334623251740, i64 -966944318780986428, i64 4498915137003099037, i64 -7521869226879198374, i64 -6411550076227838910, i64 -4790650515171610063, i64 5820620459997365075, i64 -1376627125537124675, i64 -6559282480285457368, i64 -7777920981101784778, i64 -8711237568605798759, i64 -5110715207949843068, i64 2946011094524915263, i64 -1776707991509915931, i64 3682513868156144079, i64 -8027971522334779313, i64 4607414176811284001, i64 -5423278384491086237, i64 1147581702586717097, i64 -2167411962186469893, i64 -3177208890193991532, i64 -8272161504007625539, i64 7237616480483531100, i64 -5728515861582144020, i64 -4788037454677749837, i64 -2548958808550292121, i64 -1373360799919799392, i64 -8510628282985014432, i64 -858350499949874620, i64 -6026599335303880135, i64 3538747893490044629, i64 -2921563150702462265, i64 9035120885289943691, i64 -8743505996830120772, i64 -5882264492762254953, i64 -6317696477610263061, i64 -2741144597525430788, i64 -3285434578585440922, i64 -3426430746906788485, i64 -8970925639256982432, i64 4776009810824339053, i64 -6601971030643840136, i64 5970012263530423816, i64 -3640777769877412266, i64 7462515329413029771, i64 -9193015133814464522, i64 52386062455755702, i64 -6879582898840692749, i64 -9157889458785081180, i64 -3987792605123478032, i64 6999382250228200141, i64 -373054737976959636, i64 8749227812785250177, i64 -7150688238876681629, i64 -3755104653863994448, i64 -4326674280168464132, i64 -4693880817329993060, i64 -796656831783192261, i64 -1255665003235103420, i64 -7415439547505577019, i64 8438581409832836170, i64 -4657613415954583370, i64 -3286831292991118499, i64 -1210330751515841308, i64 -8720225134666286028, i64 -7673985747338482674, i64 -3144297699952734816, i64 -4980796165745715438, i64 -8542058143368306423, i64 -1614309188754756393, i64 3157485376071780683, i64 -7926472270612804602, i64 8890957387685944783, i64 -5296404319838617848, i64 1890324697752655170, i64 -2008819381370884406, i64 2362905872190818963, i64 -8173041140997884610, i64 6088502188546649756, i64 -5604615407819967859, i64 -1612744301171463613, i64 -2394083241347571919, i64 7207441660390446292, i64 -8413831053483314306, i64 -2412877989897052924, i64 -5905602798426754978, i64 -7627783505798704059, i64 -2770317479606055818, i64 4300328673033783639, i64 -8648977452394866743, i64 -1923980597781273130, i64 -6199535797066195524, i64 6818396289628184396, i64 -3137733727905356501, i64 8522995362035230495, i64 -8878612607581929669, i64 3021029092058325107, i64 -6486579741050024183, i64 -835399653354481520, i64 -3496538657885142324, i64 8179122470161673908, i64 -9102865688819295809, i64 -4111420493003729616, i64 -6766896092596731857, i64 -5139275616254662020, i64 -3846934097318526917, i64 -6424094520318327524, i64 -196981603220770742, i64 -8030118150397909405, i64 -7040642529654063570, i64 -7324666853212387330, i64 -4189117143640191558, i64 4679224488766679549, i64 -624710411122851544, i64 -3374341425896426372, i64 -7307973034592864071, i64 -9026492418826348338, i64 -4523280274813692185, i64 -2059743486678159615, i64 -1042414325089727327, i64 -2574679358347699519, i64 -7569037980822161435, i64 3002511419460075705, i64 -4849611457600313890, i64 8364825292752482535, i64 -1450328303573004458, i64 1232659579085827361, i64 -7823984217374209643, i64 -3841273781498745804, i64 -5168294253290374149, i64 4421779809981343554, i64 -1848681798185579782, i64 915538744049291538, i64 -8072955151507069220, i64 5183897733458195115, i64 -5479507920956448621, i64 6479872166822743894, i64 -2237698882768172872, i64 3488154190101041964, i64 -8316090829371189901, i64 2180096368813151227, i64 -5783427518286599473, i64 -1886565557410948870, i64 -2617598379430861437, i64 -2358206946763686087, i64 -8553528014785370254, i64 7749492695127472003, i64 -6080224000054324913, i64 463493832054564196, i64 -2988593981640518238, i64 -4032318728359182659, i64 -8785400266166405755, i64 -4826042214438183114, i64 -6370064314280619289, i64 3190819268807046916, i64 -3350894374423386208, i64 -623161932418579259, i64 -9011838011655698236, i64 -7307005235402693893, i64 -6653111496142234891, i64 -4522070525825979462, i64 -3704703351750405709, i64 3570783879572301480, i64 -19193171260619233, i64 -148206168962011054, i64 -6929524759678968877, i64 -92628855601256909, i64 -4050219931171323192, i64 -115786069501571136, i64 -451088895536766085, i64 4466953431550423984, i64 -7199459587351560659, i64 486002885505321038, i64 -4387638465762062920, i64 5219189625309039202, i64 -872862063775190746, i64 6523987031636299002, i64 -7463067817500576073, i64 -534194123654701028, i64 -4717148753448332187, i64 -667742654568376285, i64 -1284749923383027329, i64 8388693718644305452, i64 -7720497729755473937, i64 -6286281471915778852, i64 -5038936143766954517, i64 -7857851839894723565, i64 -1686984161281305242, i64 8624429273841147159, i64 -7971894128441897632, i64 778582277723329070, i64 -5353181642124984136, i64 973227847154161338, i64 -2079791034228842266, i64 1216534808942701673, i64 -8217398424034108273, i64 -3851351762838199359, i64 -5660062011615247437, i64 -4814189703547749198, i64 -2463391496091671392, i64 -6017737129434686498, i64 -8457148712698376476, i64 7768129340171790699, i64 -5959749872445582691, i64 -8736582398494813242, i64 -2838001322129590460, i64 -1697355961263740745, i64 -8691279853972075893, i64 1244995533423855986, i64 -6252413799037706963, i64 -3055441601647567921, i64 -3203831230369745799, i64 5404070034795315907, i64 -8919923546622172981, i64 -3539985255894009414, i64 -6538218414850328322, i64 -4424981569867511768, i64 -3561087000135522498, i64 8303831092947774002, i64 -9143208402725783417, i64 578208414664970847, i64 -6817324484979841368, i64 -3888925500096174345, i64 -3909969587797413806, i64 -249470856692830027, i64 -275775966319379353, i64 -4923524589293425438, i64 -7089889006590693952, i64 -3077202868308390899, i64 -4250675239810979535, i64 765182433041899281, i64 -701658031336336515, i64 5568164059729762005, i64 -7356065297226292178, i64 5785945546544795205, i64 -4583395603105477319, i64 -1990940103673781802, i64 -1117558485454458744, i64 6734696907262548556, i64 -7616003081050118571, i64 4209185567039092847, i64 -4908317832885260310, i64 -8573576096483297653, i64 -1523711272679187483, i64 3118087934678041646, i64 -7869848573065574033, i64 4254647968387469981, i64 -5225624697904579637, i64 706623942056949572, i64 -1920344853953336643, i64 -3728406090856200939, i64 -8117744561361917258, i64 -6941939825212513491, i64 -5535494683275008668, i64 5157633273766521849, i64 -2307682335666372931, i64 6447041592208152311, i64 -8359830487432564938, i64 6335244004343789146, i64 -5838102090863318269, i64 -1304317031425039375, i64 -2685941595151759932, i64 -1630396289281299219, i64 -8596242524610931813, i64 1286845328412881940, i64 -6133617137336276863, i64 -3003129357911285479, i64 -3055335403242958174, i64 5469460339465668959, i64 -8827113654667930715, i64 8030098730593431003, i64 -6422206049907525490, i64 -3797434642040374958, i64 -3416071543957018958, i64 9088264752731695015, i64 -9052573742614218705, i64 -8154892584824854328, i64 -6704031159840385477, i64 8253128342678483706, i64 -3768352931373093942, i64 5704724409920716729, i64 -98755145788979524, i64 -2092466524453879896, i64 -6979250993759194058, i64 998051431430019017, i64 -4112377723771604669, i64 -7975807747567252037, i64 -528786136287117932, i64 8476984389250486570, i64 -7248020362820530564, i64 -3925256793573221702, i64 -4448339435098275301, i64 -294884973539139224, i64 -948738275445456222, i64 -368606216923924029, i64 -7510490449794491995, i64 -2536221894791146470, i64 -4776427043815727089, i64 6053094668365842720, i64 -1358847786342270957, i64 2954682317029915496, i64 -7766808894105001205, i64 -459166561069996767, i64 -5096825099203863602, i64 -573958201337495959, i64 -1759345355577441598, i64 -5329133770099257852, i64 -8017119874876982855, i64 -5636551615525730110, i64 -5409713825168840664, i64 2177682517447613171, i64 -2150456263033662926, i64 2722103146809516464, i64 -8261564192037121185, i64 6313000485183335694, i64 -5715269221619013577, i64 3279564588051781713, i64 -2532400508596379068, i64 -512230283362660763, i64 -8500279345513818773, i64 1985699082112030975, i64 -6013663163464885563, i64 -2129562165787349185, i64 -2905392935903719049, i64 6561419329620589327, i64 -8733399612580906262, i64 -7428327965055601431, i64 -6305063497298744923, i64 4549648098962661924, i64 -3269643353196043250, i64 -8147997931578836307, i64 -8961056123388608887, i64 1825030320404309164, i64 -6589634135808373205, i64 6892973918932774359, i64 -3625356651333078602, i64 4004531380238580045, i64 -9183376934724255983, i64 -2108853905778275376, i64 -6867535149977932074, i64 6587304654631931588, i64 -3972732919045027189, i64 -989241218564861323, i64 -354230130378896082, i64 -1236551523206076654, i64 -7138922859127891907, i64 6144684325637283947, i64 -4311967555482476980, i64 -6154202648235558778, i64 -778273425925708321, i64 -3081067291867060568, i64 -7403949918844649557, i64 -1925667057416912855, i64 -4643251380128424042, i64 -2407083821771141069, i64 -1192378206733142148, i64 -7620540795641314240, i64 -7662765406849295699, i64 -2456994988062127448, i64 -4966770740134231719, i64 6152128301777116498, i64 -1596777406740401745, i64 -6144897678060768090, i64 -7915514906853832947, i64 -3840561048787980056, i64 -5282707615139903279, i64 4422670725869800738, i64 -1991698500497491195, i64 -8306719647944912790, i64 -8162340590452013853, i64 8643358275316593218, i64 -5591239719637629412, i64 6192511825718353619, i64 -2377363631119648861, i64 7740639782147942024, i64 -8403381297090862394, i64 2532056854628769813, i64 -5892540602936190089, i64 -6058300968568813542, i64 -2753989735242849707, i64 -7572876210711016927, i64 -8638772612167862923, i64 9102010423587778132, i64 -6186779746782440750, i64 -2457545025797441047, i64 -3121788665050663033, i64 -7683617300674189212, i64 -8868646943297746252, i64 -4802260812921368258, i64 -6474122660694794911, i64 -1391139997724322418, i64 -3480967307441105734, i64 7484447039699372786, i64 -9093133594791772940, i64 -9157278655470055721, i64 -6754730975062328271, i64 -6834912300910181747, i64 -3831727700400522434, i64 679731660717048624, i64 -177973607073265139, i64 -8373707460958465028, i64 -7028762532061872568, i64 8601490892183123069, i64 -4174267146649952806, i64 -7694880458480647779, i64 -606147914885053103, i64 4216457482181353988, i64 -7296371474444240046, i64 -4282243101277735614, i64 -4508778324627912153, i64 8482254178684994195, i64 -1024286887357502287, i64 5991131704928854840, i64 -7557708332239520786, i64 -3173071712060547581, i64 -4835449396872013078, i64 -8578025658503072380, i64 -1432625727662628443, i64 3112525982153323237, i64 -7812920107430224633, i64 4251171748059520975, i64 -5154464115860392887, i64 702278666647013314, i64 -1831394126398103205, i64 5489534351736154547, i64 -8062150356639896359, i64 1125115960621402640, i64 -5466001927372482545, i64 6018080969204141204, i64 -2220816390788215277, i64 2910915193077788601, i64 -8305539271883716405, i64 -486521013540076077, i64 -5770238071427257602, i64 -608151266925095096, i64 -2601111570856684098, i64 -5371875102083756773, i64 -8543223759426509417, i64 3560107088838733872, i64 -6067343680855748868, i64 -161552157378970563, i64 -2972493582642298180, i64 4409745821703674700, i64 -8775337516792518219, i64 -6467280898289979121, i64 -6357485877563259869, i64 1139270913992301907, i64 -3335171328526686933, i64 -3187597375937010520, i64 -9002011107970261189, i64 7231123676894144233, i64 -6640827866535438582, i64 4427218577690292387, i64 -3689348814741910324, i64 -3689348814741910324, i64 -9223372036854775808, i64 0, i64 -6917529027641081856, i64 0, i64 -4035225266123964416, i64 0, i64 -432345564227567616, i64 0, i64 -7187745005283311616, i64 0, i64 -4372995238176751616, i64 0, i64 -854558029293551616, i64 0, i64 -7451627795949551616, i64 0, i64 -4702848726509551616, i64 0, i64 -1266874889709551616, i64 0, i64 -7709325833709551616, i64 0, i64 -5024971273709551616, i64 0, i64 -1669528073709551616, i64 0, i64 -7960984073709551616, i64 0, i64 -5339544073709551616, i64 0, i64 -2062744073709551616, i64 0, i64 -8206744073709551616, i64 0, i64 -5646744073709551616, i64 0, i64 -2446744073709551616, i64 0, i64 -8446744073709551616, i64 0, i64 -5946744073709551616, i64 0, i64 -2821744073709551616, i64 0, i64 -8681119073709551616, i64 0, i64 -6239712823709551616, i64 0, i64 -3187955011209551616, i64 0, i64 -8910000909647051616, i64 0, i64 -6525815118631426616, i64 0, i64 -3545582879861895366, i64 0, i64 -9133518327554766460, i64 4611686018427387904, i64 -6805211891016070171, i64 5764607523034234880, i64 -3894828845342699810, i64 -6629298651489370112, i64 -256850038250986858, i64 5548434740920451072, i64 -7078060301547948643, i64 -1143914305352105984, i64 -4235889358507547899, i64 7793479155164643328, i64 -683175679707046970, i64 -4093209111326359552, i64 -7344513827457986212, i64 4359273333062107136, i64 -4568956265895094861, i64 5449091666327633920, i64 -1099509313941480672, i64 2199678564482154496, i64 -7604722348854507276, i64 1374799102801346560, i64 -4894216917640746191, i64 1718498878501683200, i64 -1506085128623544835, i64 6759809616554491904, i64 -7858832233030797378, i64 6530724019560251392, i64 -5211854272861108819, i64 -1059967012404461568, i64 -1903131822648998119, i64 7898413271349198848, i64 -8106986416796705681, i64 -1981020733047832576, i64 -5522047002568494197, i64 -2476275916309790720, i64 -2290872734783229842, i64 -3095344895387238400, i64 -8349324486880600507, i64 4982938468024057856, i64 -5824969590173362730, i64 -7606384970252091392, i64 -2669525969289315508, i64 4327076842467049472, i64 -8585982758446904049, i64 -6518949010312869888, i64 -6120792429631242157, i64 -8148686262891087360, i64 -3039304518611664792, i64 8260886245095692416, i64 -8817094351773372351, i64 5163053903184807760, i64 -6409681921289327535, i64 -7381240676301154012, i64 -3400416383184271515, i64 -3178808521666707, i64 -9042789267131251553, i64 -4613672773753429596, i64 -6691800565486676537, i64 -5767090967191786995, i64 -3753064688430957767, i64 -7208863708989733744, i64 -79644842111309304, i64 212292400617608628, i64 -6967307053960650171, i64 132682750386005392, i64 -4097447799023424810, i64 4777539456409894645, i64 -510123730351893109, i64 -3251447716342407502, i64 -7236356359111015049, i64 7191217214140771119, i64 -4433759430461380907, i64 4377335499248575995, i64 -930513269649338230, i64 -8363388681221443718, i64 -7499099821171918250, i64 -7532960934977096276, i64 -4762188758037509908, i64 4418856886560793367, i64 -1341049929119499481, i64 5523571108200991709, i64 -7755685233340769032, i64 -8076983103442849942, i64 -5082920523248573386, i64 -5484542860876174524, i64 -1741964635633328828, i64 6979379479186945558, i64 -8006256924911912374, i64 -4861259862362934835, i64 -5396135137712502563, i64 7758483227328495169, i64 -2133482903713240300, i64 -4136954021121544751, i64 -8250955842461857044, i64 -279753253987271518, i64 -5702008784649933400, i64 4261994450943298507, i64 -2515824962385028846, i64 5327493063679123134, i64 -8489919629131724885, i64 7941369183226839863, i64 -6000713517987268202, i64 5315025460606161924, i64 -2889205879056697349, i64 -2579590211097073402, i64 -8723282702051517699, i64 7611128154919104931, i64 -6292417359137009220, i64 -4321147861633282548, i64 -3253835680493873621, i64 -789748808614215280, i64 -8951176327949752869, i64 8729779031470891258, i64 -6577284391509803182, i64 6300537770911226168, i64 -3609919470959866074, i64 -1347699823215743098, i64 -9173728696990998152, i64 6075216638131242420, i64 -6855474852811359786, i64 7594020797664053025, i64 -3957657547586811828, i64 269153960225290473, i64 -335385916056126881, i64 336442450281613091, i64 -7127145225176161157, i64 7127805559067090038, i64 -4297245513042813542, i64 4298070930406474644, i64 -759870872876129024, i64 -3850783373846682503, i64 -7392448323188662496, i64 9122475437414293195, i64 -4628874385558440216, i64 -7043649776941685122, i64 -1174406963520662366, i64 -4192876202749718498, i64 -7651533379841495835, i64 -4926390635932268014, i64 -4952730706374481889, i64 3065383741939440791, i64 -1579227364540714458, i64 -779956341003086915, i64 -7904546130479028392, i64 6430056314514152534, i64 -5268996644671397586, i64 8037570393142690668, i64 -1974559787411859078, i64 823590954573587527, i64 -8151628894773493780, i64 5126430365035880108, i64 -5577850100039479321, i64 6408037956294850135, i64 -2360626606621961247, i64 3398361426941174765, i64 -8392920656779807636, i64 -4793553135802847628, i64 -5879464802547371641, i64 -1380255401326171631, i64 -2737644984756826647, i64 -1725319251657714539, i64 -8628557143114098510, i64 3533361486141316317, i64 -6174010410465235234, i64 -4806670179178130411, i64 -3105826994654156138, i64 7826720331309500698, i64 -8858670899299929442, i64 280014188641050032, i64 -6461652605697523899, i64 -8873354301053463268, i64 -3465379738694516970, i64 -1868320839462053277, i64 -9083391364325154962, i64 5749828502977298558, i64 -6742553186979055799, i64 -2036086408133152611, i64 -3816505465296431844, i64 6678264026688335045, i64 -158945813193151901, i64 8347830033360418806, i64 -7016870160886801794, i64 2911550761636567802, i64 -4159401682681114339, i64 -5583933584809066056, i64 -587566084924005019, i64 2243455055843443238, i64 -7284757830718584993, i64 3708002419115845976, i64 -4494261269970843337, i64 23317005467419566, i64 -1006140569036166268, i64 -4582539761593113446, i64 -7546366883288685774, i64 -558244341782001952, i64 -4821272585683469313, i64 -5309491445654890344, i64 -1414904713676948737, i64 -6636864307068612930, i64 -7801844473689174817, i64 -4148040191917883081, i64 -5140619573684080617, i64 -5185050239897353852, i64 -1814088448677712867, i64 -6481312799871692315, i64 -8051334308064652398, i64 -8662506518347195601, i64 -5452481866653427593, i64 3006924907348169211, i64 -2203916314889396588, i64 -853029884242176390, i64 -8294976724446954723, i64 1772699331562333708, i64 -5757034887131305500, i64 6827560182880305039, i64 -2584607590486743971, i64 8534450228600381299, i64 -8532908771695296838, i64 7639874402088932264, i64 -6054449946191733143, i64 326470965756389522, i64 -2956376414312278525, i64 5019774725622874806, i64 -8765264286586255934, i64 831516194300602802, i64 -6344894339805432014, i64 -8183976793979022306, i64 -3319431906329402113, i64 3605087062808385830, i64 -8992173969096958177, i64 9170708441896323000, i64 -6628531442943809817, i64 6851699533943015846, i64 -3673978285252374367, i64 3952938399001381903, i64 -9213765455923815836, i64 -4446942528265218167, i64 -6905520801477381891, i64 -946992141904134804, i64 -4020214983419339459, i64 8039631859474607303, i64 -413582710846786420, i64 -3785518230938904583, i64 -7176018221920323369, i64 -60105885123121413, i64 -4358336758973016307, i64 -75132356403901766, i64 -836234930288882479, i64 9129456591349898601, i64 -7440175859071633406, i64 -1211618658047395231, i64 -4688533805412153853, i64 -6126209340986631942, i64 -1248981238337804412, i64 -7657761676233289928, i64 -7698142301602209614, i64 -2480258038432112253, i64 -5010991858575374113, i64 -7712008566467528220, i64 -1652053804791829737, i64 8806733365625141341, i64 -7950062655635975442, i64 -6025006692552756422, i64 -5325892301117581398, i64 6303799689591218185, i64 -2045679357969588844, i64 -1343622424865753077, i64 -8196078626372074883, i64 1466078993672598279, i64 -5633412264537705700, i64 6444284760518135752, i64 -2430079312244744221, i64 8055355950647669691, i64 -8436328597794046994, i64 2728754459941099604, i64 -5933724728815170839, i64 -5812428961928401302, i64 -2805469892591575644, i64 1957835834444274180, i64 -8670947710510816634, i64 -7999724640327104446, i64 -6226998619711132888, i64 3835402254873283155, i64 -3172062256211528206, i64 4794252818591603944, i64 -8900067937773286985, i64 7608094030047140369, i64 -6513398903789220827, i64 4898431519131537557, i64 -3530062611309138130, i64 -7712018656367741765, i64 -9123818159709293187, i64 2097517367411243253, i64 -6793086681209228580, i64 7233582727691441970, i64 -3879672333084147821, i64 9041978409614302462, i64 -237904397927796872, i64 6690786993590490174, i64 -7066219276345954901, i64 4181741870994056359, i64 -4221088077005055722, i64 615491320315182544, i64 -664674077828931749, i64 -8454007886460797627, i64 -7332950326284164199, i64 3939617107816777291, i64 -4554501889427817345, i64 -8910536670511192099, i64 -1081441343357383777, i64 7308573235570561493, i64 -7593429867239446717, i64 -6961356773836868827, i64 -4880101315621920492, i64 -8701695967296086034, i64 -1488440626100012711, i64 -6265433940692719638, i64 -7847804418953589800, i64 695789805494438130, i64 -5198069505264599346, i64 869737256868047663, i64 -1885900863153361279, i64 -8136200465769716230, i64 -8096217067111932656, i64 -473439272678684740, i64 -5508585315462527915, i64 4019886927579031980, i64 -2274045625900771990, i64 -8810199395808373737, i64 -8338807543829064350, i64 -7812217631593927538, i64 -5811823411358942533, i64 4069786015789754290, i64 -2653093245771290262, i64 475546501309804958, i64 -8575712306248138270, i64 4908902581746016003, i64 -6107954364382784934, i64 -3087243809672255805, i64 -3023256937051093263, i64 -8470740780517707660, i64 -8807064613298015146, i64 -682526969396179383, i64 -6397144748195131028, i64 -5464844730172612133, i64 -3384744916816525881, i64 -2219369894288377262, i64 -9032994600651410532, i64 -1387106183930235789, i64 -6679557232386875260, i64 2877803288514593168, i64 -3737760522056206171, i64 3597254110643241460, i64 -60514634142869810, i64 9108253656731439729, i64 -6955350673980375487, i64 1080972517029761926, i64 -4082502324048081455, i64 5962901664714590312, i64 -491441886632713915, i64 -6381430974388925822, i64 -7224680206786528053, i64 -8600080377420466543, i64 -4419164240055772162, i64 7696643601933968437, i64 -912269281642327298, i64 397432465562684739, i64 -7487697328667536418, i64 -4363290727450709942, i64 -4747935642407032618, i64 8380944645968776284, i64 -1323233534581402868, i64 1252808770606194547, i64 -7744549986754458649, i64 -8440366555225904216, i64 -5069001465015685407, i64 7896285879677171346, i64 -1724565812842218855, i64 -3964700705685699529, i64 -7995382660667468640, i64 2133748077373825698, i64 -5382542307406947896, i64 2667185096717282123, i64 -2116491865831296966, i64 3333981370896602653, i64 -8240336443785642460, i64 6695424375237764562, i64 -5688734536304665171, i64 8369280469047205703, i64 -2499232151953443560, i64 -3373457468973156583, i64 -8479549122611984081, i64 -9025939945749304721, i64 -5987750384837592197, i64 7164319141522920715, i64 -2873001962619602342, i64 4343712908476262990, i64 -8713155254278333320, i64 7326506586225052273, i64 -6279758049420528746, i64 9158133232781315341, i64 -3238011543348273028, i64 2224294504121868368, i64 -8941286242233752499, i64 -7833187971778608078, i64 -6564921784364802720, i64 -568112927868484289, i64 -3594466212028615495, i64 3901544858591782542, i64 -9164070410158966541, i64 -4479063491021217767, i64 -6843401994271320272, i64 -5598829363776522209, i64 -3942566474411762436, i64 -2386850686293264857, i64 -316522074587315140, i64 1628122660560806833, i64 -7115355324258153819, i64 -8205795374004271538, i64 -4282508136895304370, i64 -1033872180650563614, i64 -741449152691742558, i64 -5904026244240592421, i64 -7380934748073420955, i64 -5995859411864064215, i64 -4614482416664388289, i64 1728547772024695539, i64 -1156417002403097458, i64 -2451001303396518480, i64 -7640289654143017767, i64 5385653213018257806, i64 -4938676049251384305, i64 -7102991539009341455, i64 -1561659043136842477, i64 -8878739423761676819, i64 -7893565929601608404, i64 3674159897003727796, i64 -5255271393574622601, i64 4592699871254659745, i64 -1957403223540890347, i64 1129188820640936778, i64 -8140906042354138323, i64 3011586022114279438, i64 -5564446534515285000, i64 8376168546070237202, i64 -2343872149716718346, i64 -7976533391121755114, i64 -8382449121214030822, i64 1932195658189984910, i64 -5866375383090150624, i64 -6808127464117294671, i64 -2721283210435300376, i64 -3898473311719230434, i64 -8618331034163144591, i64 9092669226243950738, i64 -6161227774276542835, i64 -2469221522477225289, i64 -3089848699418290639, i64 6136845133758244197, i64 -8848684464777513506, i64 -3082000819042179233, i64 -6449169562544503978, i64 -8464187042230111945, i64 -3449775934753242068, i64 3254824252494523781, i64 -9073638986861858149, i64 -7189106879045698445, i64 -6730362715149934782, i64 -8986383598807123057, i64 -3801267375510030573, i64 2602078556773259891, i64 -139898200960150313, i64 -1359087822460813040, i64 -7004965403241175802, i64 -849429889038008150, i64 -4144520735624081848, i64 -5673473379724898091, i64 -568964901102714406, i64 -2480155706228734710, i64 -7273132090830278360, i64 -3855940325606653146, i64 -4479729095110460046, i64 -208239388580928528, i64 -987975350460687153, i64 -4871985254153548564, i64 -7535013621679011327, i64 -3044990783845967853, i64 -4807081008671376254, i64 5417133557047315992, i64 -1397165242411832414, i64 -2451955090545630818, i64 -7790757304148477115, i64 -3838314940804713213, i64 -5126760611758208489, i64 4425478360848884291, i64 -1796764746270372707, i64 920161932633717460, i64 -8040506994060064798, i64 2880944217109767365, i64 -5438947724147693094, i64 -5622191765467566602, i64 -2186998636757228463, i64 6807318348447705459, i64 -8284403175614349646, i64 -2662955059861265944, i64 -5743817951090549153, i64 -7940379843253970334, i64 -2568086420435798537, i64 8521269269642088699, i64 -8522583040413455942, i64 -6203421752542164323, i64 -6041542782089432023, i64 6080780864604458308, i64 -2940242459184402125, i64 -6234081974526590827, i64 -8755180564631333184, i64 5327070802775656541, i64 -6332289687361778576, i64 6658838503469570676, i64 -3303676090774835316, i64 8323548129336963345, i64 -8982326584375353929, i64 -4021154456019173717, i64 -6616222212041804507, i64 -5026443070023967147, i64 -3658591746624867729, i64 2940318199324816875, i64 -9204148869281624187, i64 8755227902219092403, i64 -6893500068174642330, i64 -2891023177508298209, i64 -4005189066790915008, i64 -8225464990312760665, i64 -394800315061255856, i64 -5670145219463562927, i64 -7164279224554366766, i64 7985374283903742931, i64 -4343663012265570553, i64 758345818024902856, i64 -817892746904575288, i64 -3663753745896259334, i64 -7428711994456441411, i64 -9207375118826243940, i64 -4674203974643163860, i64 -2285846861678029117, i64 -1231068949876566920, i64 1754377441329851508, i64 -7686947121313936181, i64 1096485900831157192, i64 -4996997883215032323, i64 -3241078642388441414, i64 -1634561335591402499, i64 5172023733869224041, i64 -7939129862385708418, i64 5538357842881958977, i64 -5312226309554747619, i64 -2300424733252327086, i64 -2028596868516046619, i64 6347841120289366950, i64 -8185402070463610993, i64 6273243709394548296, i64 -5620066569652125837, i64 3229868618315797466, i64 -2413397193637769393, i64 -574350245532641071, i64 -8425902273664687727, i64 -358968903457900670, i64 -5920691823653471754, i64 8774660907532399971, i64 -2789178761139451788, i64 1744954097560724156, i64 -8660765753353239224, i64 -8132775725879323211, i64 -6214271173264161126, i64 -5554283638921766110, i64 -3156152948152813503, i64 6892203506629956075, i64 -8890124620236590296, i64 -2609901835997359309, i64 -6500969756868349965, i64 1349308723430688768, i64 -3514526177658049553, i64 -2925050114139026944, i64 -9114107888677362827, i64 -1828156321336891840, i64 -6780948842419315629, i64 6938176635183661008, i64 -3864500034596756632, i64 4061034775552188356, i64 -218939024818557886, i64 5076293469440235445, i64 -7054365918152680535, i64 7784369436827535057, i64 -4206271379263462765, i64 -4104596259247744891, i64 -646153205651940552, i64 -5130745324059681113, i64 -7321374781173544701, i64 8322499218531169064, i64 -4540032458039542972, i64 5791438004736573426, i64 -1063354554122040811, i64 7239297505920716783, i64 -7582125623967357363, i64 6830403950414141941, i64 -4865971011531808800, i64 -5297053117264486286, i64 -1470777745987373096, i64 -2009630378153219953, i64 -7836765118883190041, i64 -8173548013986844327, i64 -5184270380176599647, i64 8229809056225996208, i64 -1868651956793361655, i64 -3547796734999668452, i64 -8085436500636932890, i64 2394313059052595121, i64 -5495109607368778209, i64 -6230480713039031907, i64 -2257200990783584857, i64 -7788100891298789883, i64 -8328279646880822392, i64 -4867563057061743677, i64 -5798663540173640086, i64 -1472767802899791692, i64 -2636643406789662203, i64 -6452645772052127519, i64 -8565431156884620733, i64 -8644589625959967604, i64 -6095102927678388012, i64 7641007041259592112, i64 -3007192641170597111, i64 -8895485272135061476, i64 -8797024428372705051, i64 -947992276657025519, i64 -6384594517038493409, i64 8038381691033493909, i64 -3369057127870728857, i64 5436291095364479483]
; E11a: Schubfach (Giulietti) - FloatSchubfach (util.c) written in IR, with the same powers of ten, so the run
; time and the evaluator compute the same digits. The rounded-to-odd top bits of g * cp, g = g1 * 2^63 + g0:
define i64 @__olang_rop(i64 %g1, i64 %g0, i64 %cp) {
entry:
  %g0w = zext i64 %g0 to i128
  %cpw = zext i64 %cp to i128
  %x = mul i128 %g0w, %cpw
  %xs = lshr i128 %x, 64
  %x1 = trunc i128 %xs to i64
  %g1w = zext i64 %g1 to i128
  %y = mul i128 %g1w, %cpw
  %ys = lshr i128 %y, 64
  %y1 = trunc i128 %ys to i64
  %y0 = trunc i128 %y to i64
  %y0s = lshr i64 %y0, 1
  %z = add i64 %y0s, %x1
  %z63 = lshr i64 %z, 63
  %vbp = add i64 %y1, %z63
  %zm = and i64 %z, 9223372036854775807
  %zp = add i64 %zm, 9223372036854775807
  %st = lshr i64 %zp, 63
  %r = or i64 %vbp, %st
  ret i64 %r
}

; the shortest decimal f * 10^e in the rounding interval of c * 2^q (p significant bits, qmin the subnormals'
; exponent), the closest to it of those - { f, e, true } - else, for the tiniest c, { _, _, false }
define { i64, i32, i1 } @__olang_shortest(i64 %c, i32 %q, i32 %p, i32 %qmin) {
entry:
  %tiny = icmp ult i64 %c, 8
  br i1 %tiny, label %fail, label %go
go:
  %out = and i64 %c, 1
  %cb = shl i64 %c, 2
  %cbr = add i64 %cb, 2
  %pm1 = sub i32 %p, 1
  %pm1w = zext i32 %pm1 to i64
  %pow = shl i64 1, %pm1w
  %ispow = icmp eq i64 %c, %pow
  %notmin = icmp ne i32 %q, %qmin
  %lop = and i1 %ispow, %notmin
  %q64 = sext i32 %q to i64
  %qk = mul i64 %q64, 661971961083
  %qk2 = sub i64 %qk, 274743187321
  %kin = select i1 %lop, i64 %qk2, i64 %qk
  %k = ashr i64 %kin, 41
  %cbl1 = sub i64 %cb, 2
  %cbl2 = sub i64 %cb, 1
  %cbl = select i1 %lop, i64 %cbl2, i64 %cbl1
  %nk = sub i64 0, %k
  %hk = mul i64 %nk, 913124641741
  %hk2 = ashr i64 %hk, 38
  %h0 = add i64 %q64, %hk2
  %h = add i64 %h0, 2
  %rowa = sub i64 348, %k
  %row = shl i64 %rowa, 1
  %hp = getelementptr [1392 x i64], ptr @__olang_pow10m, i64 0, i64 %row
  %hi = load i64, ptr %hp
  %row1 = add i64 %row, 1
  %lp = getelementptr [1392 x i64], ptr @__olang_pow10m, i64 0, i64 %row1
  %lo = load i64, ptr %lp
  %gh0 = lshr i64 %hi, 2
  %lo2 = lshr i64 %lo, 2
  %hi62 = shl i64 %hi, 62
  %gl0 = or i64 %lo2, %hi62
  %gl = add i64 %gl0, 1
  %glz = icmp eq i64 %gl, 0
  %ghc = zext i1 %glz to i64
  %gh = add i64 %gh0, %ghc
  %gh1 = shl i64 %gh, 1
  %gl63 = lshr i64 %gl, 63
  %g1 = or i64 %gh1, %gl63
  %g0 = and i64 %gl, 9223372036854775807
  %cbh = shl i64 %cb, %h
  %cblh = shl i64 %cbl, %h
  %cbrh = shl i64 %cbr, %h
  %vb = call i64 @__olang_rop(i64 %g1, i64 %g0, i64 %cbh)
  %vbl = call i64 @__olang_rop(i64 %g1, i64 %g0, i64 %cblh)
  %vbr = call i64 @__olang_rop(i64 %g1, i64 %g0, i64 %cbrh)
  %vblo = add i64 %vbl, %out
  %s = lshr i64 %vb, 2
  %big = icmp uge i64 %s, 10
  br i1 %big, label %ten, label %one
  ; one digit fewer: the multiples of ten either side of v
ten:
  %s10 = udiv i64 %s, 10
  %sp10 = mul i64 %s10, 10
  %tp10 = add i64 %sp10, 10
  %sp4 = shl i64 %sp10, 2
  %upin = icmp ule i64 %vblo, %sp4
  %tp4 = shl i64 %tp10, 2
  %tp4o = add i64 %tp4, %out
  %wpin = icmp ule i64 %tp4o, %vbr
  %both = and i1 %upin, %wpin
  br i1 %both, label %fail, label %ten2
ten2:
  %either = or i1 %upin, %wpin
  br i1 %either, label %tenok, label %one
tenok:
  %ften = select i1 %upin, i64 %sp10, i64 %tp10
  br label %found
one:
  %t = add i64 %s, 1
  %s4 = shl i64 %s, 2
  %uin = icmp ule i64 %vblo, %s4
  %t4 = shl i64 %t, 2
  %t4o = add i64 %t4, %out
  %win = icmp ule i64 %t4o, %vbr
  %st = add i64 %s, %t
  %st2 = shl i64 %st, 1
  %cmp = sub i64 %vb, %st2
  %clt = icmp slt i64 %cmp, 0
  %ceq = icmp eq i64 %cmp, 0
  %so = and i64 %s, 1
  %se = icmp eq i64 %so, 0
  %ctie = and i1 %ceq, %se
  %low1 = or i1 %clt, %ctie
  %ok1 = or i1 %uin, %win
  %oneof = xor i1 %uin, %win
  %pick = select i1 %oneof, i1 %uin, i1 %low1
  %fone = select i1 %pick, i64 %s, i64 %t
  br i1 %ok1, label %found, label %fail
found:
  %f = phi i64 [ %ften, %tenok ], [ %fone, %one ]
  %k32 = trunc i64 %k to i32
  %r0 = insertvalue { i64, i32, i1 } undef, i64 %f, 0
  %r1 = insertvalue { i64, i32, i1 } %r0, i32 %k32, 1
  %r2 = insertvalue { i64, i32, i1 } %r1, i1 true, 2
  ret { i64, i32, i1 } %r2
fail:
  ret { i64, i32, i1 } { i64 0, i32 0, i1 false }
}

; E11a: a float as the shortest text reading back as it in its own type (kind: 0 F64, 1 F32, 2 F16, 3 BF16 -
; enum floatKind): its significand and exponent in that type, Schubfach's digits, then laid out as "%.17g" lays
; a number out - positional for a decimal exponent in [-4, 17), "d.ddde+XX" otherwise. For the tiniest values,
; and an infinity or a NaN, @__olang_fmt_float_tries. snprintf's contract:
; the length is returned, and with a buffer of cap bytes as much as fits is written, then a NUL
define i64 @__olang_fmt_float(ptr %buf, i64 %cap, double %v, i32 %kind) {
entry:
  %d = alloca [24 x i8]
  %o = alloca [48 x i8]
  %vv = fsub double %v, %v
  %fin = fcmp oeq double %vv, 0.0
  br i1 %fin, label %finite, label %tries
tries:
  %tn = call i64 @__olang_fmt_float_tries(ptr %buf, i64 %cap, double %v, i32 %kind)
  ret i64 %tn
finite:
  %bits = bitcast double %v to i64
  %neg = icmp slt i64 %bits, 0
  %negi = zext i1 %neg to i64
  store i8 45, ptr %o
  %isz = fcmp oeq double %v, 0.0
  br i1 %isz, label %zero, label %parts
zero:
  %oz0 = getelementptr i8, ptr %o, i64 %negi
  store i8 48, ptr %oz0
  %zlen = add i64 %negi, 1
  br label %copy
parts:
  switch i32 %kind, label %k64 [ i32 1, label %k32 i32 2, label %k16 i32 3, label %kb16 ]
k64:
  %e64s = lshr i64 %bits, 52
  %e64 = and i64 %e64s, 2047
  %m64 = and i64 %bits, 4503599627370495
  br label %kc
k32:
  %f32 = fptrunc double %v to float
  %b32 = bitcast float %f32 to i32
  %b32w = zext i32 %b32 to i64
  %e32s = lshr i64 %b32w, 23
  %e32 = and i64 %e32s, 255
  %m32 = and i64 %b32w, 8388607
  br label %kc
k16:
  %f16 = fptrunc double %v to half
  %b16 = bitcast half %f16 to i16
  %b16w = zext i16 %b16 to i64
  %e16s = lshr i64 %b16w, 10
  %e16 = and i64 %e16s, 31
  %m16 = and i64 %b16w, 1023
  br label %kc
kb16:
  %fb16 = fptrunc double %v to bfloat
  %bb16 = bitcast bfloat %fb16 to i16
  %bb16w = zext i16 %bb16 to i64
  %eb16s = lshr i64 %bb16w, 7
  %eb16 = and i64 %eb16s, 255
  %mb16 = and i64 %bb16w, 127
  br label %kc
  ; the type's exponent field, its fraction, its implicit bit, its bias plus its fraction's width, the
  ; subnormals' exponent and its precision
kc:
  %ex = phi i64 [ %e64, %k64 ], [ %e32, %k32 ], [ %e16, %k16 ], [ %eb16, %kb16 ]
  %mn = phi i64 [ %m64, %k64 ], [ %m32, %k32 ], [ %m16, %k16 ], [ %mb16, %kb16 ]
  %impl = phi i64 [ 4503599627370496, %k64 ], [ 8388608, %k32 ], [ 1024, %k16 ], [ 128, %kb16 ]
  %off = phi i64 [ 1075, %k64 ], [ 150, %k32 ], [ 25, %k16 ], [ 134, %kb16 ]
  %qmin = phi i32 [ -1074, %k64 ], [ -149, %k32 ], [ -24, %k16 ], [ -133, %kb16 ]
  %prec = phi i32 [ 53, %k64 ], [ 24, %k32 ], [ 11, %k16 ], [ 8, %kb16 ]
  %sub = icmp eq i64 %ex, 0
  %cn = or i64 %mn, %impl
  %c = select i1 %sub, i64 %mn, i64 %cn
  %ex1 = select i1 %sub, i64 1, i64 %ex
  %q64 = sub i64 %ex1, %off
  %q = trunc i64 %q64 to i32
  %r = call { i64, i32, i1 } @__olang_shortest(i64 %c, i32 %q, i32 %prec, i32 %qmin)
  %ok = extractvalue { i64, i32, i1 } %r, 2
  br i1 %ok, label %strip, label %tries
strip:
  %f0 = extractvalue { i64, i32, i1 } %r, 0
  %e0 = extractvalue { i64, i32, i1 } %r, 1
  br label %sloop
sloop:
  %f = phi i64 [ %f0, %strip ], [ %fq, %sdiv ]
  %e = phi i32 [ %e0, %strip ], [ %e1, %sdiv ]
  %fq = udiv i64 %f, 10
  %fr = mul i64 %fq, 10
  %zr = icmp eq i64 %fr, %f
  br i1 %zr, label %sdiv, label %digits
sdiv:
  %e1 = add i32 %e, 1
  br label %sloop
  ; d holds the n digits; x is the decimal exponent of the first
digits:
  %n64 = call i64 @__olang_fmt_u64(ptr %d, i64 %f)
  %n = trunc i64 %n64 to i32
  %nm1 = sub i32 %n, 1
  %x = add i32 %e, %nm1
  %xlo = icmp slt i32 %x, -4
  %xhi = icmp sge i32 %x, 17
  %sci = or i1 %xlo, %xhi
  br i1 %sci, label %wsci, label %fixed
wsci:
  %o1 = getelementptr i8, ptr %o, i64 %negi
  %d0 = load i8, ptr %d
  store i8 %d0, ptr %o1
  %w1 = add i64 %negi, 1
  %many = icmp sgt i32 %n, 1
  br i1 %many, label %sfrac, label %sexp
sfrac:
  %o2 = getelementptr i8, ptr %o, i64 %w1
  store i8 46, ptr %o2
  %w2 = add i64 %w1, 1
  %o3 = getelementptr i8, ptr %o, i64 %w2
  %d1 = getelementptr i8, ptr %d, i64 1
  %nm164 = zext i32 %nm1 to i64
  call void @llvm.memcpy.p0.p0.i64(ptr %o3, ptr %d1, i64 %nm164, i1 false)
  %w3 = add i64 %w2, %nm164
  br label %sexp
sexp:
  %ws = phi i64 [ %w1, %wsci ], [ %w3, %sfrac ]
  %oe = getelementptr i8, ptr %o, i64 %ws
  store i8 101, ptr %oe
  %xneg = icmp slt i32 %x, 0
  %sgn = select i1 %xneg, i8 45, i8 43
  %ws1 = add i64 %ws, 1
  %osg = getelementptr i8, ptr %o, i64 %ws1
  store i8 %sgn, ptr %osg
  %ws2 = add i64 %ws, 2
  %xn = sub i32 0, %x
  %ax = select i1 %xneg, i32 %xn, i32 %x
  %ax64 = zext i32 %ax to i64
  %small = icmp ult i32 %ax, 10
  br i1 %small, label %epad, label %enum
epad:
  %oz = getelementptr i8, ptr %o, i64 %ws2
  store i8 48, ptr %oz
  %ws3 = add i64 %ws2, 1
  br label %enum
enum:
  %wx = phi i64 [ %ws2, %sexp ], [ %ws3, %epad ]
  %ox = getelementptr i8, ptr %o, i64 %wx
  %nx = call i64 @__olang_fmt_u64(ptr %ox, i64 %ax64)
  %wend1 = add i64 %wx, %nx
  br label %copy
fixed:
  %pad = icmp sge i32 %x, %nm1
  br i1 %pad, label %wpad, label %notpad
  ; the digits, then x + 1 - n zeros
wpad:
  %op = getelementptr i8, ptr %o, i64 %negi
  call void @llvm.memcpy.p0.p0.i64(ptr %op, ptr %d, i64 %n64, i1 false)
  %wp = add i64 %negi, %n64
  %zc = sub i32 %x, %nm1
  %zc64 = zext i32 %zc to i64
  %oz2 = getelementptr i8, ptr %o, i64 %wp
  call void @llvm.memset.p0.i64(ptr %oz2, i8 48, i64 %zc64, i1 false)
  %wend2 = add i64 %wp, %zc64
  br label %copy
notpad:
  %pos = icmp sge i32 %x, 0
  br i1 %pos, label %wmid, label %wsmall
  ; the first x + 1 digits, a point, the rest
wmid:
  %x1 = add i32 %x, 1
  %x164 = zext i32 %x1 to i64
  %om = getelementptr i8, ptr %o, i64 %negi
  call void @llvm.memcpy.p0.p0.i64(ptr %om, ptr %d, i64 %x164, i1 false)
  %wm = add i64 %negi, %x164
  %odot = getelementptr i8, ptr %o, i64 %wm
  store i8 46, ptr %odot
  %wm1 = add i64 %wm, 1
  %rest = sub i64 %n64, %x164
  %drest = getelementptr i8, ptr %d, i64 %x164
  %om2 = getelementptr i8, ptr %o, i64 %wm1
  call void @llvm.memcpy.p0.p0.i64(ptr %om2, ptr %drest, i64 %rest, i1 false)
  %wend3 = add i64 %wm1, %rest
  br label %copy
  ; "0.", then -x - 1 zeros, then the digits
wsmall:
  %os = getelementptr i8, ptr %o, i64 %negi
  store i8 48, ptr %os
  %wsa = add i64 %negi, 1
  %osd = getelementptr i8, ptr %o, i64 %wsa
  store i8 46, ptr %osd
  %wsb = add i64 %negi, 2
  %zs = sub i32 -1, %x
  %zs64 = zext i32 %zs to i64
  %osz = getelementptr i8, ptr %o, i64 %wsb
  call void @llvm.memset.p0.i64(ptr %osz, i8 48, i64 %zs64, i1 false)
  %wsc = add i64 %wsb, %zs64
  %osdg = getelementptr i8, ptr %o, i64 %wsc
  call void @llvm.memcpy.p0.p0.i64(ptr %osdg, ptr %d, i64 %n64, i1 false)
  %wend4 = add i64 %wsc, %n64
  br label %copy
copy:
  %len = phi i64 [ %zlen, %zero ], [ %wend1, %enum ], [ %wend2, %wpad ], [ %wend3, %wmid ], [ %wend4, %wsmall ]
  %hasbuf = icmp ne ptr %buf, null
  %hascap = icmp ne i64 %cap, 0
  %wr = and i1 %hasbuf, %hascap
  br i1 %wr, label %write, label %done
write:
  %capm1 = sub i64 %cap, 1
  %fits = icmp ult i64 %len, %cap
  %cnt = select i1 %fits, i64 %len, i64 %capm1
  call void @llvm.memcpy.p0.p0.i64(ptr %buf, ptr %o, i64 %cnt, i1 false)
  %nul = getelementptr i8, ptr %buf, i64 %cnt
  store i8 0, ptr %nul
  br label %done
done:
  ret i64 %len
}

; T36: the scope and chunk headers' own families - the same nodes as every module's (emitTbaaTypeTree), so an element
; store, a number's or a reference's, never aliases a header access: a loop body's scope that allocates nothing then
; folds away whole, its header kept in registers, even where the body calls a method taking a hidden scope argument
!20 = !{!"olang"}
!49 = !{!"scopehdr", !20, i64 0}
!50 = !{!"chunkhdr", !20, i64 0}
!59 = !{!49, !49, i64 0}
!60 = !{!50, !50, i64 0}

; X12: an export fn entered on a thread olang did not start - one C made: what a worker sets up as it starts (a number
; of its own, a part of the program's scope) done before anything of olang runs there. The entry asks first, one load
; and a compare: @__olang_self is null on such a thread alone
define void @__olang_thread_enter() noinline {
entry:
  call void @__olang_thread_init()
  %prog = call ptr @malloc(i64 56)
  call void @__olang_alloc_check(ptr %prog)
  store %olang.scope { ptr null, ptr null, ptr null, ptr @__olang_global_scope, ptr null, ptr null, ptr null }, ptr %prog
  store ptr %prog, ptr @__olang_prog_scope
  ret void
}

; E15a: compiler-rt's signed 128-bit overflow multiply, which LLVM calls on aarch64 for an i65-i128 multiply it tests
; (an "r / b != a" check it recognizes, std/arith's Mul) and which libgcc does not provide - so no target needs
; compiler-rt. Weak, so a library that brings its own wins; x86-64 expands the multiply inline and has none. The test is
; on the magnitudes, unsigned (llvm.umul.with.overflow is inline everywhere): it overflows where the unsigned product
; wraps or exceeds 2^127-1, or 2^127 where the signs differ. *o is 1 on overflow, else 0
; @if aarch64
define weak i128 @__muloti4(i128 %a, i128 %b, ptr %o) {
entry:
  %na = icmp slt i128 %a, 0
  %nb = icmp slt i128 %b, 0
  %a0 = sub i128 0, %a
  %ma = select i1 %na, i128 %a0, i128 %a
  %b0 = sub i128 0, %b
  %mb = select i1 %nb, i128 %b0, i128 %b
  %v = call { i128, i1 } @llvm.umul.with.overflow.i128(i128 %ma, i128 %mb)
  %p = extractvalue { i128, i1 } %v, 0
  %wrapped = extractvalue { i128, i1 } %v, 1
  %neg = xor i1 %na, %nb
  %extra = zext i1 %neg to i128
  %limit = add i128 170141183460469231731687303715884105727, %extra
  %big = icmp ugt i128 %p, %limit
  %over = or i1 %wrapped, %big
  %flag = zext i1 %over to i32
  store i32 %flag, ptr %o
  %np = sub i128 0, %p
  %r = select i1 %neg, i128 %np, i128 %p
  ret i128 %r
}
declare { i128, i1 } @llvm.umul.with.overflow.i128(i128, i128)
; @end

; X6, tile.AddDot (std/tile.olang, SPEC E39a): C[rows x cols] (row stride cld) += A[rows x depth] (row stride
; ald) . B, B in BF16 pairs (b[(p*cols + n)*2 + j] = B[2p + j][n]), rows and cols multiples of 16 and depth of 32 - checked by
; the caller. Where the target has AMX's BF16 tile product it is computed here by tdpbf16ps and 0 returned; elsewhere, or
; where the kernel does not let this process use the tile registers, nothing is computed and 1 returned, and the caller
; computes the same bits itself (the instruction's arithmetic is the operation's meaning on every target, B12c).
; @if x86_64
@__olang_tile_on = internal constant i1 false ; true where the target has AMX's BF16 tile product (compiler/runtime.olang Ir)
@__olang_tile_perm = internal global i32 0

; the 2x2 kernel: C[32 x 32] at c (row stride cs bytes) += A[32 x 32n] at a (row stride as) . B at b (pair rows of
; stride bs, a 32-deep step bstep bytes on), the four C tiles held in tmm0-tmm3 across all n steps
define internal void @__olang_tile_k22(ptr %c, i64 %cs, ptr %a, i64 %as, ptr %b, i64 %bs, i64 %n, i64 %bstep) {
entry:
  %c16 = shl i64 %cs, 4
  %c2 = getelementptr i8, ptr %c, i64 %c16
  %a16 = shl i64 %as, 4
  %a2 = getelementptr i8, ptr %a, i64 %a16
  call { ptr, ptr, ptr, i64 } asm sideeffect "tileloadd ($4,$5,1), %tmm0\0Atileloadd 64($4,$5,1), %tmm1\0Atileloadd ($6,$5,1), %tmm2\0Atileloadd 64($6,$5,1), %tmm3\0A1:\0Atileloadd ($0,$7,1), %tmm4\0Atileloadd ($1,$7,1), %tmm5\0Atileloadd ($2,$8,1), %tmm6\0Atileloadd 64($2,$8,1), %tmm7\0Atdpbf16ps %tmm6, %tmm4, %tmm0\0Atdpbf16ps %tmm7, %tmm4, %tmm1\0Atdpbf16ps %tmm6, %tmm5, %tmm2\0Atdpbf16ps %tmm7, %tmm5, %tmm3\0Aaddq $$64, $0\0Aaddq $$64, $1\0Aaddq $9, $2\0Adecq $3\0Ajnz 1b\0Atilestored %tmm0, ($4,$5,1)\0Atilestored %tmm1, 64($4,$5,1)\0Atilestored %tmm2, ($6,$5,1)\0Atilestored %tmm3, 64($6,$5,1)", "=r,=r,=r,=r,r,r,r,r,r,r,0,1,2,3,~{memory},~{dirflag},~{fpsr},~{flags}"(ptr %c, i64 %cs, ptr %c2, i64 %as, i64 %bs, i64 %bstep, ptr %a, ptr %a2, ptr %b, i64 %n)
  ret void
}

; the 1x1 kernel: one 16 x 16 C tile in tmm0
define internal void @__olang_tile_k11(ptr %c, i64 %cs, ptr %a, i64 %as, ptr %b, i64 %bs, i64 %n, i64 %bstep) {
entry:
  call { ptr, ptr, i64 } asm sideeffect "tileloadd ($3,$4,1), %tmm0\0A1:\0Atileloadd ($0,$5,1), %tmm4\0Atileloadd ($1,$6,1), %tmm6\0Atdpbf16ps %tmm6, %tmm4, %tmm0\0Aaddq $$64, $0\0Aaddq $7, $1\0Adecq $2\0Ajnz 1b\0Atilestored %tmm0, ($3,$4,1)", "=r,=r,=r,r,r,r,r,r,0,1,2,~{memory},~{dirflag},~{fpsr},~{flags}"(ptr %c, i64 %cs, i64 %as, i64 %bs, i64 %bstep, ptr %a, ptr %b, i64 %n)
  ret void
}

; the blocks of C[rows x cols] at c (row stride cs bytes) += A[rows x 32n] at a (row stride as) . B, B's column j in
; pair rows bs bytes apart from b + (j >> 5) bblk + (j & 31) 4, a 32-deep step bstep bytes on: blocks of 32 x 32 hold four
; C tiles across all n steps; a last block of 16 rows or columns goes tile by tile
define internal void @__olang_tile_run(ptr %c, i64 %cs, i64 %rows, i64 %cols, ptr %a, i64 %as, ptr %b, i64 %bs, i64 %bblk, i64 %n, i64 %bstep) {
entry:
  %rows32 = and i64 %rows, -32
  %cols32 = and i64 %cols, -32
  br label %rowloop
rowloop:                                   ; i over row blocks of 32, then one of 16
  %i = phi i64 [ 0, %entry ], [ %inext, %rowdone ]
  %more = icmp slt i64 %i, %rows
  br i1 %more, label %rowbody, label %done
rowbody:
  %full = icmp slt i64 %i, %rows32
  %mr = select i1 %full, i64 32, i64 16
  %crow = mul i64 %i, %cs
  %cr = getelementptr i8, ptr %c, i64 %crow
  %arow = mul i64 %i, %as
  %ar = getelementptr i8, ptr %a, i64 %arow
  br label %colloop
colloop:
  %j = phi i64 [ 0, %rowbody ], [ %jnext, %coldone ]
  %cmore = icmp slt i64 %j, %cols
  br i1 %cmore, label %colbody, label %rowdone
colbody:
  %jb = shl i64 %j, 2
  %cb = getelementptr i8, ptr %cr, i64 %jb
  %jblk = lshr i64 %j, 5
  %jboff = mul i64 %jblk, %bblk
  %jin = and i64 %jb, 127
  %jbo = add i64 %jboff, %jin
  %bb = getelementptr i8, ptr %b, i64 %jbo
  %cfull = icmp slt i64 %j, %cols32
  %both = and i1 %full, %cfull
  br i1 %both, label %k22, label %edge
k22:
  call void @__olang_tile_k22(ptr %cb, i64 %cs, ptr %ar, i64 %as, ptr %bb, i64 %bs, i64 %n, i64 %bstep)
  br label %coldone
edge:                                      ; a block of 16 rows or 16 columns: its 16 x 16 tiles one by one
  call void @__olang_tile_k11(ptr %cb, i64 %cs, ptr %ar, i64 %as, ptr %bb, i64 %bs, i64 %n, i64 %bstep)
  br i1 %full, label %edgerow, label %edgecol
edgerow:                                   ; 32 rows, 16 columns: the lower tile
  %c16 = shl i64 %cs, 4
  %cb2 = getelementptr i8, ptr %cb, i64 %c16
  %a16 = shl i64 %as, 4
  %ar2 = getelementptr i8, ptr %ar, i64 %a16
  call void @__olang_tile_k11(ptr %cb2, i64 %cs, ptr %ar2, i64 %as, ptr %bb, i64 %bs, i64 %n, i64 %bstep)
  br label %coldone
edgecol:                                   ; 16 rows: the right tile too, where 32 columns remain
  br i1 %cfull, label %edgeright, label %coldone
edgeright:
  %cbr = getelementptr i8, ptr %cb, i64 64
  %bbr = getelementptr i8, ptr %bb, i64 64
  call void @__olang_tile_k11(ptr %cbr, i64 %cs, ptr %ar, i64 %as, ptr %bbr, i64 %bs, i64 %n, i64 %bstep)
  br label %coldone
coldone:
  %cstep = select i1 %cfull, i64 32, i64 16
  %jnext = add i64 %j, %cstep
  br label %colloop
rowdone:
  %inext = add i64 %i, %mr
  br label %rowloop
done:
  ret void
}

; ARCH_REQ_XCOMP_PERM (0x1023) for XFEATURE_XTILEDATA (18) is asked once per process; the tile configuration (every
; tile 16 rows of 64 bytes) is loaded on each call and released after it, so nothing about the tiles outlives a call on
; any thread. A product of at least 128 rows and 128 columns goes in depth slices of 256 (C's tiles stored and loaded
; again between them: the same sums, each element's steps still in order), each slice's B copied into blocks of 32
; columns (pair rows of 128 bytes, a step's two tiles in 2 KB) and A into chunks of 256 rows (rows of the slice's depth),
; so each block's operands are read from the cache near the core rather than at B's row stride, which puts each tile
; row on its own page (4 KB at 1024 columns) and has every row block of A read all of B again; smaller products, or
; where the scratch cannot be had, read A and B where they are
define i32 @__olang_tile_bf16(ptr %c, i64 %cld, i64 %rows, i64 %cols, ptr %a, i64 %ald, i64 %depth, ptr %b) {
entry:
  %cfg = alloca [64 x i8], align 64
  %on = load i1, ptr @__olang_tile_on
  br i1 %on, label %some, label %refused
some:
  %nothing = icmp eq i64 %depth, 0
  br i1 %nothing, label %empty, label %start
empty:                                     ; nothing to add: and no step, whose count the kernels' loops take as at least 1
  ret i32 0
start:
  %perm = load atomic i32, ptr @__olang_tile_perm monotonic, align 4
  %asked = icmp ne i32 %perm, 0
  br i1 %asked, label %known, label %ask
ask:
  %r = call i64 (i64, ...) @syscall(i64 158, i64 4131, i64 18) ; SYS_arch_prctl, ARCH_REQ_XCOMP_PERM, XFEATURE_XTILEDATA
  %ok0 = icmp eq i64 %r, 0
  %p0 = select i1 %ok0, i32 1, i32 2
  store atomic i32 %p0, ptr @__olang_tile_perm monotonic, align 4
  br label %known
known:
  %p = phi i32 [ %perm, %start ], [ %p0, %ask ]
  %granted = icmp eq i32 %p, 1
  br i1 %granted, label %setup, label %refused
refused:
  ret i32 1
setup:
  call void @llvm.memset.p0.i64(ptr %cfg, i8 0, i64 64, i1 false)
  store i8 1, ptr %cfg
  %colsb = getelementptr i8, ptr %cfg, i64 16
  store <8 x i16> <i16 64, i16 64, i16 64, i16 64, i16 64, i16 64, i16 64, i16 64>, ptr %colsb, align 16
  %rowsp = getelementptr i8, ptr %cfg, i64 48
  store <8 x i8> <i8 16, i8 16, i8 16, i8 16, i8 16, i8 16, i8 16, i8 16>, ptr %rowsp, align 16
  call void asm sideeffect "ldtilecfg ($0)", "r,~{memory},~{dirflag},~{fpsr},~{flags}"(ptr %cfg)
  %cs = shl i64 %cld, 2
  %as = shl i64 %ald, 1
  %bs = shl i64 %cols, 2
  %bstep = shl i64 %cols, 6
  %n = lshr i64 %depth, 5
  %tallr = icmp sge i64 %rows, 128
  %widec = icmp sge i64 %cols, 128
  %big = and i1 %tallr, %widec
  br i1 %big, label %scratch, label %direct
scratch:                                   ; B's slice (columns rounded up to 32, 256 deep), then A's chunk (256 x 256), and 64 bytes to align them
  %colsup = add i64 %cols, 31
  %cols32up = and i64 %colsup, -32
  %bbytes = shl i64 %cols32up, 9
  %all = add i64 %bbytes, 131136
  %mem = call ptr @malloc(i64 %all)
  %none = icmp eq ptr %mem, null
  br i1 %none, label %direct, label %slices
direct:
  call void @__olang_tile_run(ptr %c, i64 %cs, i64 %rows, i64 %cols, ptr %a, i64 %as, ptr %b, i64 %bs, i64 128, i64 %n, i64 %bstep)
  br label %done
slices:                                    ; the scratch from a 64-byte boundary, so that no tile row straddles two lines
  %memi = ptrtoint ptr %mem to i64
  %memup = add i64 %memi, 63
  %bufi = and i64 %memup, -64
  %bufoff = sub i64 %bufi, %memi
  %buf = getelementptr i8, ptr %mem, i64 %bufoff
  %pa = getelementptr i8, ptr %buf, i64 %bbytes
  br label %kloop
kloop:                                     ; k0 over depth slices of 256
  %k0 = phi i64 [ 0, %slices ], [ %k0next, %chunkdone ]
  %kmore = icmp slt i64 %k0, %depth
  br i1 %kmore, label %kbody, label %kdone
kbody:
  %left = sub i64 %depth, %k0
  %kshort = icmp slt i64 %left, 256
  %kc = select i1 %kshort, i64 %left, i64 256
  %pairs = lshr i64 %kc, 1
  %ksteps = lshr i64 %kc, 5
  %bblk = shl i64 %kc, 6
  %arow = shl i64 %kc, 1
  %p00 = lshr i64 %k0, 1
  %boff = mul i64 %p00, %bs
  %bslice = getelementptr i8, ptr %b, i64 %boff
  br label %bcol
bcol:                                      ; B's slice block by block of 32 columns (the last perhaps 16)
  %jc = phi i64 [ 0, %kbody ], [ %jcnext, %bcoldone ]
  %bmore = icmp slt i64 %jc, %cols
  br i1 %bmore, label %bcolbody, label %bpacked
bcolbody:
  %jcb = shl i64 %jc, 2
  %bsrc0 = getelementptr i8, ptr %bslice, i64 %jcb
  %jcblk = lshr i64 %jc, 5
  %bdoff = mul i64 %jcblk, %bblk
  %bdst0 = getelementptr i8, ptr %buf, i64 %bdoff
  %jcrest = sub i64 %cols, %jc
  %bwide = icmp sge i64 %jcrest, 32
  br label %brow
brow:
  %q = phi i64 [ 0, %bcolbody ], [ %qnext, %browcopied ]
  %qmore = icmp slt i64 %q, %pairs
  br i1 %qmore, label %browbody, label %bcoldone
browbody:
  %qsrc = mul i64 %q, %bs
  %bsrc = getelementptr i8, ptr %bsrc0, i64 %qsrc
  %qdst = shl i64 %q, 7
  %bdst = getelementptr i8, ptr %bdst0, i64 %qdst
  br i1 %bwide, label %brow128, label %brow64
brow128:
  call void @llvm.memcpy.p0.p0.i64(ptr %bdst, ptr %bsrc, i64 128, i1 false)
  br label %browcopied
brow64:
  call void @llvm.memcpy.p0.p0.i64(ptr %bdst, ptr %bsrc, i64 64, i1 false)
  br label %browcopied
browcopied:
  %qnext = add i64 %q, 1
  br label %brow
bcoldone:
  %jcnext = add i64 %jc, 32
  br label %bcol
bpacked:
  br label %chunk
chunk:                                     ; ic over chunks of 256 rows of A
  %ic = phi i64 [ 0, %bpacked ], [ %icnext, %chunkrun ]
  %cmore2 = icmp slt i64 %ic, %rows
  br i1 %cmore2, label %chunkbody, label %chunkdone
chunkbody:
  %rleft = sub i64 %rows, %ic
  %rshort = icmp slt i64 %rleft, 256
  %h = select i1 %rshort, i64 %rleft, i64 256
  br label %arow0
arow0:
  %r0 = phi i64 [ 0, %chunkbody ], [ %r0next, %arowbody ]
  %amore = icmp slt i64 %r0, %h
  br i1 %amore, label %arowbody, label %chunkrun
arowbody:
  %ai = add i64 %ic, %r0
  %aelem0 = mul i64 %ai, %ald
  %aelem = add i64 %aelem0, %k0
  %abyte = shl i64 %aelem, 1
  %asrc = getelementptr i8, ptr %a, i64 %abyte
  %adoff = mul i64 %r0, %arow
  %adst = getelementptr i8, ptr %pa, i64 %adoff
  call void @llvm.memcpy.p0.p0.i64(ptr %adst, ptr %asrc, i64 %arow, i1 false)
  %r0next = add i64 %r0, 1
  br label %arow0
chunkrun:
  %ccoff = mul i64 %ic, %cs
  %cc = getelementptr i8, ptr %c, i64 %ccoff
  call void @__olang_tile_run(ptr %cc, i64 %cs, i64 %h, i64 %cols, ptr %pa, i64 %arow, ptr %buf, i64 128, i64 %bblk, i64 %ksteps, i64 2048)
  %icnext = add i64 %ic, 256
  br label %chunk
chunkdone:
  %k0next = add i64 %k0, 256
  br label %kloop
kdone:
  call void @free(ptr %mem)
  br label %done
done:
  call void asm sideeffect "tilerelease", "~{memory},~{dirflag},~{fpsr},~{flags}"()
  ret i32 0
}
; @else
define i32 @__olang_tile_bf16(ptr %c, i64 %cld, i64 %rows, i64 %cols, ptr %a, i64 %ald, i64 %depth, ptr %b) {
entry:
  ret i32 1
}
; @end

; JNI (std/jni): the calls an Android program makes into Java. The JVM hands a program a JNIEnv (a pointer to a table of
; function pointers, JNINativeInterface) per thread; the runtime keeps the thread's here, so a program never holds the
; table or a function pointer out of it, and each entry std/jni offers is a function of its own below, named for the
; entry ("__olang_jni_FindClass" calls entry 6). The entry numbers are the JNI specification's table order (jni.h); the
; Votum repository's tools/jnitrace calls every one in a real JVM and checks it does what its name says. A thread the
; JVM did not start gets an env from the JavaVM (AttachCurrentThread) the first time it calls; std/jni's Detach lets it
; go. The JavaVM is the one the activity or the first env named.
@__olang_jni_env = thread_local(initialexec) global ptr null
@__olang_jni_vm = global ptr null
@__olang_jni_attached = thread_local(initialexec) global i1 false

; the env Java handed a native method (its first argument), for this thread; the JavaVM from it (GetJavaVM, entry 219)
define void @__olang_jni_enter(i64 %env) {
entry:
  %slot = alloca ptr
  %e = inttoptr i64 %env to ptr
  store ptr %e, ptr @__olang_jni_env
  %vm = load ptr, ptr @__olang_jni_vm
  %have = icmp ne ptr %vm, null
  %null = icmp eq ptr %e, null
  %skip = or i1 %have, %null
  br i1 %skip, label %done, label %find
find:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 219
  %f = load ptr, ptr %p
  store ptr null, ptr %slot
  %r = call i32 %f(ptr %e, ptr %slot)
  %got = load ptr, ptr %slot
  store ptr %got, ptr @__olang_jni_vm
  br label %done
done:
  ret void
}

; ANativeActivity_onCreate's activity: its JavaVM (at 8) and the main thread's env (at 16) kept; its Java object (at 24,
; a global reference) given back
define i64 @__olang_jni_activity(i64 %activity) {
entry:
  %a = inttoptr i64 %activity to ptr
  %vmp = getelementptr i8, ptr %a, i64 8
  %vm = load ptr, ptr %vmp
  store ptr %vm, ptr @__olang_jni_vm
  %envp = getelementptr i8, ptr %a, i64 16
  %env = load ptr, ptr %envp
  store ptr %env, ptr @__olang_jni_env
  %objp = getelementptr i8, ptr %a, i64 24
  %obj = load i64, ptr %objp
  ret i64 %obj
}

; this thread's env: the one it was handed, else one from the JavaVM (AttachCurrentThread, entry 4 of JNIInvokeInterface),
; else null (no JavaVM yet: every entry below then does nothing and gives 0)
define ptr @__olang_jni_thread_env() {
entry:
  %slot = alloca ptr
  %e = load ptr, ptr @__olang_jni_env
  %have = icmp ne ptr %e, null
  br i1 %have, label %done, label %attach
attach:
  %vm = load ptr, ptr @__olang_jni_vm
  %novm = icmp eq ptr %vm, null
  br i1 %novm, label %none, label %call
call:
  %t = load ptr, ptr %vm
  %p = getelementptr ptr, ptr %t, i64 4
  %f = load ptr, ptr %p
  store ptr null, ptr %slot
  %r = call i32 %f(ptr %vm, ptr %slot, ptr null)
  %got = load ptr, ptr %slot
  %ok = icmp eq i32 %r, 0
  %use = select i1 %ok, ptr %got, ptr null
  store ptr %use, ptr @__olang_jni_env
  store i1 %ok, ptr @__olang_jni_attached
  ret ptr %use
none:
  ret ptr null
done:
  ret ptr %e
}

; this thread let go of the JVM (DetachCurrentThread, entry 5), when the runtime attached it; a thread Java started keeps
; its env
define void @__olang_jni_detach() {
entry:
  %vm = load ptr, ptr @__olang_jni_vm
  %mine = load i1, ptr @__olang_jni_attached
  %novm = icmp eq ptr %vm, null
  %notmine = xor i1 %mine, true
  %skip = or i1 %novm, %notmine
  br i1 %skip, label %done, label %call
call:
  %t = load ptr, ptr %vm
  %p = getelementptr ptr, ptr %t, i64 5
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %vm)
  store ptr null, ptr @__olang_jni_env
  store i1 false, ptr @__olang_jni_attached
  br label %done
done:
  ret void
}

; JNINativeInterface entry 4
define i32 @__olang_jni_GetVersion() {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 4
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 6
define i64 @__olang_jni_FindClass(ptr %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 6
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, ptr %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 17
define void @__olang_jni_ExceptionClear() {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 17
  %f = load ptr, ptr %p
  call void %f(ptr %e)
  ret void
out:
  ret void
}

; JNINativeInterface entry 19
define i32 @__olang_jni_PushLocalFrame(i32 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 19
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i32 %a0)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 20
define i64 @__olang_jni_PopLocalFrame(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 20
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 21
define i64 @__olang_jni_NewGlobalRef(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 21
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 22
define void @__olang_jni_DeleteGlobalRef(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 22
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0)
  ret void
out:
  ret void
}

; JNINativeInterface entry 23
define void @__olang_jni_DeleteLocalRef(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 23
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0)
  ret void
out:
  ret void
}

; JNINativeInterface entry 30
define i64 @__olang_jni_NewObjectA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 30
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 31
define i64 @__olang_jni_GetObjectClass(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 31
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 33
define i64 @__olang_jni_GetMethodID(i64 %a0, ptr %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 33
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, ptr %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 36
define i64 @__olang_jni_CallObjectMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 36
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 39
define i8 @__olang_jni_CallBooleanMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 39
  %f = load ptr, ptr %p
  %r = call i8 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i8 %r
out:
  ret i8 0
}

; JNINativeInterface entry 51
define i32 @__olang_jni_CallIntMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 51
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 54
define i64 @__olang_jni_CallLongMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 54
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 57
define float @__olang_jni_CallFloatMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 57
  %f = load ptr, ptr %p
  %r = call float %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret float %r
out:
  ret float 0.0
}

; JNINativeInterface entry 63
define void @__olang_jni_CallVoidMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 63
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret void
out:
  ret void
}

; JNINativeInterface entry 94
define i64 @__olang_jni_GetFieldID(i64 %a0, ptr %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 94
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, ptr %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 95
define i64 @__olang_jni_GetObjectField(i64 %a0, i64 %a1) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 95
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 113
define i64 @__olang_jni_GetStaticMethodID(i64 %a0, ptr %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 113
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, ptr %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 116
define i64 @__olang_jni_CallStaticObjectMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 116
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 131
define i32 @__olang_jni_CallStaticIntMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 131
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 143
define void @__olang_jni_CallStaticVoidMethodA(i64 %a0, i64 %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 143
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0, i64 %a1, ptr %a2)
  ret void
out:
  ret void
}

; JNINativeInterface entry 144
define i64 @__olang_jni_GetStaticFieldID(i64 %a0, ptr %a1, ptr %a2) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 144
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, ptr %a1, ptr %a2)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 145
define i64 @__olang_jni_GetStaticObjectField(i64 %a0, i64 %a1) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 145
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i64 %a1)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 150
define i32 @__olang_jni_GetStaticIntField(i64 %a0, i64 %a1) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 150
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0, i64 %a1)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 164
define i32 @__olang_jni_GetStringLength(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 164
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 167
define i64 @__olang_jni_NewStringUTF(ptr %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 167
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, ptr %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 168
define i32 @__olang_jni_GetStringUTFLength(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 168
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 171
define i32 @__olang_jni_GetArrayLength(i64 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 171
  %f = load ptr, ptr %p
  %r = call i32 %f(ptr %e, i64 %a0)
  ret i32 %r
out:
  ret i32 0
}

; JNINativeInterface entry 173
define i64 @__olang_jni_GetObjectArrayElement(i64 %a0, i32 %a1) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 173
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i64 %a0, i32 %a1)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 176
define i64 @__olang_jni_NewByteArray(i32 %a0) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 176
  %f = load ptr, ptr %p
  %r = call i64 %f(ptr %e, i32 %a0)
  ret i64 %r
out:
  ret i64 0
}

; JNINativeInterface entry 200
define void @__olang_jni_GetByteArrayRegion(i64 %a0, i32 %a1, i32 %a2, ptr %a3) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 200
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0, i32 %a1, i32 %a2, ptr %a3)
  ret void
out:
  ret void
}

; JNINativeInterface entry 208
define void @__olang_jni_SetByteArrayRegion(i64 %a0, i32 %a1, i32 %a2, ptr %a3) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 208
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0, i32 %a1, i32 %a2, ptr %a3)
  ret void
out:
  ret void
}

; JNINativeInterface entry 221
define void @__olang_jni_GetStringUTFRegion(i64 %a0, i32 %a1, i32 %a2, ptr %a3) {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 221
  %f = load ptr, ptr %p
  call void %f(ptr %e, i64 %a0, i32 %a1, i32 %a2, ptr %a3)
  ret void
out:
  ret void
}

; JNINativeInterface entry 228
define i8 @__olang_jni_ExceptionCheck() {
entry:
  %e = call ptr @__olang_jni_thread_env()
  %none = icmp eq ptr %e, null
  br i1 %none, label %out, label %call
call:
  %t = load ptr, ptr %e
  %p = getelementptr ptr, ptr %t, i64 228
  %f = load ptr, ptr %p
  %r = call i8 %f(ptr %e)
  ret i8 %r
out:
  ret i8 0
}
