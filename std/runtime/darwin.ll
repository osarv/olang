; B12g: the runtime's macOS part (compiler/runtime.olang, Darwin): appended to runtime.ll filled in for AArch64, each
; function defined here replacing the definition and the declarations of the same name there, as windows.ll's do.
; Darwin's C library (libSystem) has what runtime.ll asks of glibc, under other numbers and layouts; runtime.Darwin
; renames the calls whose numbers or layouts differ to the functions here, which translate:
;
; - locks: pthread's mutex, condition variable and read-write lock are not ready when zero on Darwin (each holds a
;   signature its initializer writes, and a zeroed one is refused, unlocked), while the runtime's locks and std's (a
;   C import of pthread.h reads std/runtime/macos/pthread.h in a build for macOS) are zeroed words. So each is a 32-bit
;   word waited on through the kernel's address waits (__ulock_wait and __ulock_wake, what libc++'s atomic wait uses
;   on Darwin): a mutex 0 free, 1 held, 2 held with waiters; a condition variable a sequence a wait sleeps on until a
;   signal or broadcast moves it; a read-write lock the count of its readers, or WRITER while written. Nothing is
;   allocated for them, so nothing is left to free when what holds one is freed.
; - sigaction and sigaltstack: glibc's AArch64 layouts (the runtime's: a struct sigaction of 152 bytes, its flags at
;   136; a stack_t with its flags before its size) and Linux's signal numbers and flags, made Darwin's.
; - sysconf's names, errno's numbers (__olang_err), and errno itself (__error).
; - memory given back (MADV_DONTNEED reads back as zeros on Linux, not on Darwin): the pages mapped afresh in place.

declare ptr @__error()
declare i32 @__ulock_wait(i32, ptr, i64, i32)
declare i32 @__ulock_wake(i32, ptr, i64)
declare i32 @clock_gettime(i32, ptr)

; ---- errno ----

define ptr @__errno_location() {
entry:
  %p = call ptr @__error()
  ret ptr %p
}

; the class of the error errno holds, as runtime.ll's __olang_err gives it, from Darwin's numbers: ENOENT 2: 1, EEXIST
; 17: 2, EACCES 13 and EPERM 1: 3, ENOTDIR 20: 4, EISDIR 21: 5, ENOTEMPTY 66: 6, ECONNREFUSED 61: 7, EADDRINUSE 48: 8,
; ETIMEDOUT 60 and EAGAIN 35: 9, ECONNRESET 54, ECONNABORTED 53, EPIPE 32 and ENOTCONN 57: 10, ENETUNREACH 51 and
; EHOSTUNREACH 65: 11, EADDRNOTAVAIL 49 and EAFNOSUPPORT 47: 12, EINTR 4: 13, else 0
define i32 @__olang_err() {
entry:
  %p = call ptr @__error()
  %e = load i32, ptr %p
  switch i32 %e, label %other [
    i32 2, label %c1
    i32 17, label %c2
    i32 13, label %c3
    i32 1, label %c3
    i32 20, label %c4
    i32 21, label %c5
    i32 66, label %c6
    i32 61, label %c7
    i32 48, label %c8
    i32 60, label %c9
    i32 35, label %c9
    i32 54, label %c10
    i32 53, label %c10
    i32 32, label %c10
    i32 57, label %c10
    i32 51, label %c11
    i32 65, label %c11
    i32 49, label %c12
    i32 47, label %c12
    i32 4, label %c13
  ]
c1:
  ret i32 1
c2:
  ret i32 2
c3:
  ret i32 3
c4:
  ret i32 4
c5:
  ret i32 5
c6:
  ret i32 6
c7:
  ret i32 7
c8:
  ret i32 8
c9:
  ret i32 9
c10:
  ret i32 10
c11:
  ret i32 11
c12:
  ret i32 12
c13:
  ret i32 13
other:
  ret i32 0
}

; ---- sysconf, memory ----

; glibc's names for the three the runtime asks - _SC_PAGESIZE 30, _SC_THREAD_STACK_MIN 75, _SC_PHYS_PAGES 85 - as
; Darwin's: 29, 93, 200
define internal i64 @__olang_mac_sysconf(i32 %name) {
entry:
  %a = icmp eq i32 %name, 30
  %b = icmp eq i32 %name, 75
  %c = icmp eq i32 %name, 85
  %n1 = select i1 %a, i32 29, i32 %name
  %n2 = select i1 %b, i32 93, i32 %n1
  %n3 = select i1 %c, i32 200, i32 %n2
  %r = call i64 @sysconf(i32 %n3)
  ret i64 %r
}

; MADV_DONTNEED as Linux has it: the pages given back, and zero when next touched - mapped afresh over themselves
; (MAP_FIXED | MAP_PRIVATE | MAP_ANON, readable and writable)
define internal i32 @__olang_mac_dontneed(ptr %p, i64 %n) {
entry:
  %m = call ptr @mmap(ptr %p, i64 %n, i32 3, i32 4114, i32 -1, i64 0)
  %bad = icmp eq ptr %m, inttoptr (i64 -1 to ptr)
  %r = select i1 %bad, i32 -1, i32 0
  ret i32 %r
}

; ---- signals ----

; a Linux signal number as Darwin's: SIGBUS 7 is 10, SIGUSR1 10 is 30, SIGUSR2 12 is 31; the rest the runtime names
; (SIGILL 4, SIGABRT 6, SIGFPE 8, SIGSEGV 11, SIGPROF 27) are the same
define internal i32 @__olang_mac_signal(i32 %sig) {
entry:
  %bus = icmp eq i32 %sig, 7
  %u1 = icmp eq i32 %sig, 10
  %u2 = icmp eq i32 %sig, 12
  %s1 = select i1 %bus, i32 10, i32 %sig
  %s2 = select i1 %u1, i32 30, i32 %s1
  %s3 = select i1 %u2, i32 31, i32 %s2
  ret i32 %s3
}

; sigaction's flags, Linux's as Darwin's: SA_ONSTACK 0x08000000 -> 1, SA_RESTART 0x10000000 -> 2, SA_RESETHAND
; 0x80000000 -> 4, SA_NODEFER 0x40000000 -> 0x10, SA_SIGINFO 4 -> 0x40
define internal i32 @__olang_mac_saflags(i32 %f) {
entry:
  %a = and i32 %f, 134217728
  %a1 = icmp ne i32 %a, 0
  %v1 = select i1 %a1, i32 1, i32 0
  %b = and i32 %f, 268435456
  %b1 = icmp ne i32 %b, 0
  %w2 = or i32 %v1, 2
  %v2 = select i1 %b1, i32 %w2, i32 %v1
  %c = and i32 %f, -2147483648
  %c1 = icmp ne i32 %c, 0
  %w3 = or i32 %v2, 4
  %v3 = select i1 %c1, i32 %w3, i32 %v2
  %d = and i32 %f, 1073741824
  %d1 = icmp ne i32 %d, 0
  %w4 = or i32 %v3, 16
  %v4 = select i1 %d1, i32 %w4, i32 %v3
  %e = and i32 %f, 4
  %e1 = icmp ne i32 %e, 0
  %w5 = or i32 %v4, 64
  %v5 = select i1 %e1, i32 %w5, i32 %v4
  ret i32 %v5
}

; and back: Darwin's flags as Linux's
define internal i32 @__olang_mac_saflags_back(i32 %f) {
entry:
  %a = and i32 %f, 1
  %a1 = icmp ne i32 %a, 0
  %v1 = select i1 %a1, i32 134217728, i32 0
  %b = and i32 %f, 2
  %b1 = icmp ne i32 %b, 0
  %w2 = or i32 %v1, 268435456
  %v2 = select i1 %b1, i32 %w2, i32 %v1
  %c = and i32 %f, 4
  %c1 = icmp ne i32 %c, 0
  %w3 = or i32 %v2, -2147483648
  %v3 = select i1 %c1, i32 %w3, i32 %v2
  %d = and i32 %f, 16
  %d1 = icmp ne i32 %d, 0
  %w4 = or i32 %v3, 1073741824
  %v4 = select i1 %d1, i32 %w4, i32 %v3
  %e = and i32 %f, 64
  %e1 = icmp ne i32 %e, 0
  %w5 = or i32 %v4, 4
  %v5 = select i1 %e1, i32 %w5, i32 %v4
  ret i32 %v5
}

; sigaction taking and giving glibc's AArch64 layout (the handler at 0, the flags at 136; the mask, which the runtime
; leaves empty, between) and Linux's signal numbers: Darwin's struct sigaction is the handler, a 32-bit mask and the
; flags (16 bytes)
define internal i32 @__olang_mac_sigaction(i32 %lsig, ptr %act, ptr %old) {
entry:
  %b = alloca [16 x i8], align 16
  %bo = alloca [16 x i8], align 16
  call void @llvm.memset.p0.i64(ptr %b, i8 0, i64 16, i1 false)
  call void @llvm.memset.p0.i64(ptr %bo, i8 0, i64 16, i1 false)
  %sig = call i32 @__olang_mac_signal(i32 %lsig)
  %has = icmp ne ptr %act, null
  br i1 %has, label %fill, label %call
fill:
  %h = load ptr, ptr %act
  store ptr %h, ptr %b
  %fp = getelementptr i8, ptr %act, i64 136
  %lf = load i32, ptr %fp
  %f = call i32 @__olang_mac_saflags(i32 %lf)
  %dfp = getelementptr i8, ptr %b, i64 12
  store i32 %f, ptr %dfp
  br label %call
call:
  %in = select i1 %has, ptr %b, ptr null
  %wantold = icmp ne ptr %old, null
  %out = select i1 %wantold, ptr %bo, ptr null
  %r = call i32 @sigaction(i32 %sig, ptr %in, ptr %out)
  br i1 %wantold, label %back, label %done
back:
  call void @llvm.memset.p0.i64(ptr %old, i8 0, i64 152, i1 false)
  %oh = load ptr, ptr %bo
  store ptr %oh, ptr %old
  %ofp = getelementptr i8, ptr %bo, i64 12
  %of = load i32, ptr %ofp
  %lof = call i32 @__olang_mac_saflags_back(i32 %of)
  %olfp = getelementptr i8, ptr %old, i64 136
  store i32 %lof, ptr %olfp
  br label %done
done:
  ret i32 %r
}

; sigaltstack taking glibc's stack_t (the stack at 0, the flags at 8, the size at 16; SS_DISABLE 2) as Darwin's (the
; stack, the size at 8, the flags at 16; SS_DISABLE 4)
define internal i32 @__olang_mac_sigaltstack(ptr %ss, ptr %old) {
entry:
  %b = alloca [24 x i8], align 8
  call void @llvm.memset.p0.i64(ptr %b, i8 0, i64 24, i1 false)
  %has = icmp ne ptr %ss, null
  br i1 %has, label %fill, label %call
fill:
  %sp = load ptr, ptr %ss
  store ptr %sp, ptr %b
  %lfp = getelementptr i8, ptr %ss, i64 8
  %lf = load i32, ptr %lfp
  %lsp = getelementptr i8, ptr %ss, i64 16
  %size = load i64, ptr %lsp
  %dsp = getelementptr i8, ptr %b, i64 8
  store i64 %size, ptr %dsp
  %dis = icmp eq i32 %lf, 2
  %df = select i1 %dis, i32 4, i32 %lf
  %dfp = getelementptr i8, ptr %b, i64 16
  store i32 %df, ptr %dfp
  br label %call
call:
  %in = select i1 %has, ptr %b, ptr null
  %r = call i32 @sigaltstack(ptr %in, ptr null)
  ret i32 %r
}

; ---- locks, over the kernel's address waits ----

; __ulock_wait's operation: UL_COMPARE_AND_WAIT (1) with ULF_NO_ERRNO (0x01000000) - sleep while the 32-bit word at
; the address holds the value, for at most the microseconds given (0: no limit). __ulock_wake's: the same, and
; ULF_WAKE_ALL (0x100) for every waiter
define internal void @__olang_mac_wait(ptr %w, i32 %v, i32 %us) {
entry:
  %v64 = zext i32 %v to i64
  %r = call i32 @__ulock_wait(i32 16777217, ptr %w, i64 %v64, i32 %us)
  ret void
}
define internal void @__olang_mac_wake(ptr %w, i1 %all) {
entry:
  %op = select i1 %all, i32 16777473, i32 16777217
  %r = call i32 @__ulock_wake(i32 %op, ptr %w, i64 0)
  ret void
}

; a mutex: 0 free, 1 held, 2 held with a waiter (or possibly one)
define i32 @__olang_mac_mutex_lock(ptr %m) {
entry:
  %fast = cmpxchg ptr %m, i32 0, i32 1 acquire monotonic
  %got = extractvalue { i32, i1 } %fast, 1
  br i1 %got, label %done, label %slow
slow:
  %prev = atomicrmw xchg ptr %m, i32 2 acquire
  %free = icmp eq i32 %prev, 0
  br i1 %free, label %done, label %sleep
sleep:
  call void @__olang_mac_wait(ptr %m, i32 2, i32 0)
  br label %slow
done:
  ret i32 0
}
define i32 @__olang_mac_mutex_unlock(ptr %m) {
entry:
  %prev = atomicrmw xchg ptr %m, i32 0 release
  %waiters = icmp eq i32 %prev, 2
  br i1 %waiters, label %wake, label %done
wake:
  call void @__olang_mac_wake(ptr %m, i1 false)
  br label %done
done:
  ret i32 0
}

; a condition variable: a sequence, moved by every signal and broadcast. A wait reads it, lets the mutex go, sleeps
; while it has not moved, and takes the mutex again as held with waiters (another waiter may sleep on it)
define i32 @__olang_mac_cond_wait(ptr %c, ptr %m) {
entry:
  %seq = load atomic i32, ptr %c acquire, align 4
  call i32 @__olang_mac_mutex_unlock(ptr %m)
  call void @__olang_mac_wait(ptr %c, i32 %seq, i32 0)
  call void @__olang_mac_relock(ptr %m)
  ret i32 0
}
define internal void @__olang_mac_relock(ptr %m) {
entry:
  br label %again
again:
  %prev = atomicrmw xchg ptr %m, i32 2 acquire
  %free = icmp eq i32 %prev, 0
  br i1 %free, label %done, label %sleep
sleep:
  call void @__olang_mac_wait(ptr %m, i32 2, i32 0)
  br label %again
done:
  ret void
}

; a wait until the wall-clock time at ts (a struct timespec: seconds, nanoseconds), as pthread_cond_timedwait's:
; ETIMEDOUT (60) once it has passed, else 0
define i32 @__olang_mac_cond_timedwait(ptr %c, ptr %m, ptr %ts) {
entry:
  %now = alloca [16 x i8], align 8
  %seq = load atomic i32, ptr %c acquire, align 4
  %r = call i32 @clock_gettime(i32 0, ptr %now) ; CLOCK_REALTIME
  %ns = getelementptr i8, ptr %now, i64 8
  %ds = load i64, ptr %ts
  %dnp = getelementptr i8, ptr %ts, i64 8
  %dn = load i64, ptr %dnp
  %s = load i64, ptr %now
  %n = load i64, ptr %ns
  %dsec = sub i64 %ds, %s
  %dnsec = sub i64 %dn, %n
  %us1 = mul i64 %dsec, 1000000
  %us2 = sdiv i64 %dnsec, 1000
  %us = add i64 %us1, %us2
  %past = icmp sle i64 %us, 0
  br i1 %past, label %timedout, label %wait
wait:
  ; at most about 35 minutes a sleep: a spurious wake, which a caller of a timed wait looks again after
  %cap = icmp ugt i64 %us, 2147483647
  %use = select i1 %cap, i64 2147483647, i64 %us
  %u32 = trunc i64 %use to i32
  call i32 @__olang_mac_mutex_unlock(ptr %m)
  call void @__olang_mac_wait(ptr %c, i32 %seq, i32 %u32)
  call void @__olang_mac_relock(ptr %m)
  %r2 = call i32 @clock_gettime(i32 0, ptr %now)
  %s2 = load i64, ptr %now
  %n2 = load i64, ptr %ns
  %later = icmp sgt i64 %s2, %ds
  %same = icmp eq i64 %s2, %ds
  %nlater = icmp sge i64 %n2, %dn
  %samel = and i1 %same, %nlater
  %over = or i1 %later, %samel
  %res = select i1 %over, i32 60, i32 0
  ret i32 %res
timedout:
  ret i32 60
}
define i32 @__olang_mac_cond_signal(ptr %c) {
entry:
  %p = atomicrmw add ptr %c, i32 1 release
  call void @__olang_mac_wake(ptr %c, i1 false)
  ret i32 0
}
define i32 @__olang_mac_cond_broadcast(ptr %c) {
entry:
  %p = atomicrmw add ptr %c, i32 1 release
  call void @__olang_mac_wake(ptr %c, i1 true)
  ret i32 0
}

; a read-write lock: the count of its readers, or WRITER (0x40000000) while one writes; whoever lets it go free wakes
; every waiter, each looking again
define i32 @__olang_mac_rwlock_rdlock(ptr %l) {
entry:
  br label %again
again:
  %s = load atomic i32, ptr %l monotonic, align 4
  %w = and i32 %s, 1073741824
  %written = icmp ne i32 %w, 0
  br i1 %written, label %sleep, label %try
try:
  %s1 = add i32 %s, 1
  %x = cmpxchg ptr %l, i32 %s, i32 %s1 acquire monotonic
  %ok = extractvalue { i32, i1 } %x, 1
  br i1 %ok, label %done, label %again
sleep:
  call void @__olang_mac_wait(ptr %l, i32 %s, i32 0)
  br label %again
done:
  ret i32 0
}
define i32 @__olang_mac_rwlock_wrlock(ptr %l) {
entry:
  br label %again
again:
  %x = cmpxchg ptr %l, i32 0, i32 1073741824 acquire monotonic
  %ok = extractvalue { i32, i1 } %x, 1
  br i1 %ok, label %done, label %sleep
sleep:
  %s = extractvalue { i32, i1 } %x, 0
  call void @__olang_mac_wait(ptr %l, i32 %s, i32 0)
  br label %again
done:
  ret i32 0
}
define i32 @__olang_mac_rwlock_unlock(ptr %l) {
entry:
  %s = load atomic i32, ptr %l monotonic, align 4
  %writer = icmp eq i32 %s, 1073741824
  br i1 %writer, label %unwrite, label %unread
unwrite:
  store atomic i32 0, ptr %l release, align 4
  br label %wake
unread:
  %p = atomicrmw sub ptr %l, i32 1 release
  %last = icmp eq i32 %p, 1
  br i1 %last, label %wake, label %done
wake:
  call void @__olang_mac_wake(ptr %l, i1 true)
  br label %done
done:
  ret i32 0
}

; pthread_mutex_init and pthread_cond_init as std/runtime/macos/pthread.h names them: the word made zero, ready; and
; their destroy, which has nothing to give back
define i32 @__olang_mac_lock_init(ptr %l, ptr %attr) {
entry:
  store i64 0, ptr %l
  ret i32 0
}
define i32 @__olang_mac_lock_destroy(ptr %l) {
entry:
  ret i32 0
}
