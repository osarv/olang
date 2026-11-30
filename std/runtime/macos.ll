; olang's runtime, its macOS part (B12g): what Apple's C library, libSystem, does otherwise than glibc in what the
; runtime reaches. runtime.Macos makes the runtime filled in for aarch64 into the runtime for macOS: a function defined
; here replaces its namesake there (__olang_err, __errno_location), and the calls whose numbers or structures are
; glibc's go through a function here that translates them (sigaction, sigaltstack, sysconf, mmap, madvise, getrlimit,
; syscall). The facts (struct stat, struct dirent, jmp_buf, ...) are libSystem's own, runtime.FactMac.
;
; Locks: glibc's initial mutex, condition variable and read-write lock are all zero bytes, which is what the runtime's
; and std's zero values hold (std/sync, std/chan); libSystem's carry a signature word, and a lock without one is refused
; (EINVAL) rather than taken. Every call that takes or waits on one is therefore made through a function here
; (build.MacosIr renames them in every object), which first gives a lock still all zero its static initializer's
; signature - one compare-and-swap, so two threads meeting a new lock agree - and then calls libSystem's, named in
; quotes so the renaming leaves it alone.

declare i32 @"pthread_mutex_lock"(ptr)
declare i32 @"pthread_mutex_trylock"(ptr)
declare i32 @"pthread_cond_wait"(ptr, ptr)
declare i32 @"pthread_cond_timedwait"(ptr, ptr, ptr)
declare i32 @"pthread_cond_signal"(ptr)
declare i32 @"pthread_cond_broadcast"(ptr)
declare i32 @"pthread_rwlock_rdlock"(ptr)
declare i32 @"pthread_rwlock_wrlock"(ptr)
declare i32 @"pthread_rwlock_tryrdlock"(ptr)
declare i32 @"pthread_rwlock_trywrlock"(ptr)

; a lock still all zero given the signature sig: _PTHREAD_MUTEX_SIG_init 0x32AAABA7, _PTHREAD_COND_SIG_init
; 0x3CB0B1BB, _PTHREAD_RWLOCK_SIG_init 0x2DA8B3B4 - what PTHREAD_*_INITIALIZER holds, which libSystem initializes on
; first use
define internal void @__olang_mac_signed(ptr %lock, i64 %sig) alwaysinline {
entry:
  %old = load atomic i64, ptr %lock monotonic, align 8
  %zero = icmp eq i64 %old, 0
  br i1 %zero, label %sign, label %done
sign:
  %r = cmpxchg ptr %lock, i64 0, i64 %sig acq_rel monotonic
  br label %done
done:
  ret void
}

define i32 @__olang_mac_mutex_lock(ptr %m) {
entry:
  call void @__olang_mac_signed(ptr %m, i64 850045863)
  %r = call i32 @"pthread_mutex_lock"(ptr %m)
  ret i32 %r
}

define i32 @__olang_mac_mutex_trylock(ptr %m) {
entry:
  call void @__olang_mac_signed(ptr %m, i64 850045863)
  %r = call i32 @"pthread_mutex_trylock"(ptr %m)
  ret i32 %r
}

define i32 @__olang_mac_cond_wait(ptr %c, ptr %m) {
entry:
  call void @__olang_mac_signed(ptr %c, i64 1018212795)
  call void @__olang_mac_signed(ptr %m, i64 850045863)
  %r = call i32 @"pthread_cond_wait"(ptr %c, ptr %m)
  ret i32 %r
}

define i32 @__olang_mac_cond_timedwait(ptr %c, ptr %m, ptr %t) {
entry:
  call void @__olang_mac_signed(ptr %c, i64 1018212795)
  call void @__olang_mac_signed(ptr %m, i64 850045863)
  %r = call i32 @"pthread_cond_timedwait"(ptr %c, ptr %m, ptr %t)
  ret i32 %r
}

define i32 @__olang_mac_cond_signal(ptr %c) {
entry:
  call void @__olang_mac_signed(ptr %c, i64 1018212795)
  %r = call i32 @"pthread_cond_signal"(ptr %c)
  ret i32 %r
}

define i32 @__olang_mac_cond_broadcast(ptr %c) {
entry:
  call void @__olang_mac_signed(ptr %c, i64 1018212795)
  %r = call i32 @"pthread_cond_broadcast"(ptr %c)
  ret i32 %r
}

define i32 @__olang_mac_rwlock_rdlock(ptr %l) {
entry:
  call void @__olang_mac_signed(ptr %l, i64 766030772)
  %r = call i32 @"pthread_rwlock_rdlock"(ptr %l)
  ret i32 %r
}

define i32 @__olang_mac_rwlock_wrlock(ptr %l) {
entry:
  call void @__olang_mac_signed(ptr %l, i64 766030772)
  %r = call i32 @"pthread_rwlock_wrlock"(ptr %l)
  ret i32 %r
}

define i32 @__olang_mac_rwlock_tryrdlock(ptr %l) {
entry:
  call void @__olang_mac_signed(ptr %l, i64 766030772)
  %r = call i32 @"pthread_rwlock_tryrdlock"(ptr %l)
  ret i32 %r
}

define i32 @__olang_mac_rwlock_trywrlock(ptr %l) {
entry:
  call void @__olang_mac_signed(ptr %l, i64 766030772)
  %r = call i32 @"pthread_rwlock_trywrlock"(ptr %l)
  ret i32 %r
}

; errno: libSystem's __error, under glibc's name, which the runtime's own code calls
declare ptr @__error()
define ptr @__errno_location() {
entry:
  %p = call ptr @__error()
  ret ptr %p
}

; the class of the error errno holds, as the runtime's __olang_err gives it - with libSystem's numbers: ENOENT 2,
; EEXIST 17, EACCES 13, EPERM 1, ENOTDIR 20, EISDIR 21, ENOTEMPTY 66; ECONNREFUSED 61, EADDRINUSE 48, ETIMEDOUT 60,
; EAGAIN 35, ECONNRESET 54, ECONNABORTED 53, EPIPE 32, ENOTCONN 57, ENETUNREACH 51, EHOSTUNREACH 65, EADDRNOTAVAIL 49,
; EAFNOSUPPORT 47, EINTR 4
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
other:
  ret i32 0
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
}

; Linux's flags of sigaction, of mmap and of a signal stack, in libSystem's: SA_ONSTACK 0x08000000 -> 0x1, SA_RESTART
; 0x10000000 -> 0x2, SA_RESETHAND 0x80000000 -> 0x4, SA_NODEFER 0x40000000 -> 0x10, SA_SIGINFO 0x4 -> 0x40
define internal i32 @__olang_mac_saflags(i32 %f) {
entry:
  %a = and i32 %f, 134217728
  %a1 = icmp ne i32 %a, 0
  %b = and i32 %f, 268435456
  %b1 = icmp ne i32 %b, 0
  %c = and i32 %f, -2147483648
  %c1 = icmp ne i32 %c, 0
  %d = and i32 %f, 1073741824
  %d1 = icmp ne i32 %d, 0
  %e = and i32 %f, 4
  %e1 = icmp ne i32 %e, 0
  %ra = select i1 %a1, i32 1, i32 0
  %rb = select i1 %b1, i32 2, i32 0
  %rc = select i1 %c1, i32 4, i32 0
  %rd = select i1 %d1, i32 16, i32 0
  %re = select i1 %e1, i32 64, i32 0
  %r1 = or i32 %ra, %rb
  %r2 = or i32 %r1, %rc
  %r3 = or i32 %r2, %rd
  %r4 = or i32 %r3, %re
  ret i32 %r4
}

define internal i32 @__olang_mac_saflags_back(i32 %f) {
entry:
  %a = and i32 %f, 1
  %a1 = icmp ne i32 %a, 0
  %b = and i32 %f, 2
  %b1 = icmp ne i32 %b, 0
  %c = and i32 %f, 4
  %c1 = icmp ne i32 %c, 0
  %d = and i32 %f, 16
  %d1 = icmp ne i32 %d, 0
  %e = and i32 %f, 64
  %e1 = icmp ne i32 %e, 0
  %ra = select i1 %a1, i32 134217728, i32 0
  %rb = select i1 %b1, i32 268435456, i32 0
  %rc = select i1 %c1, i32 -2147483648, i32 0
  %rd = select i1 %d1, i32 1073741824, i32 0
  %re = select i1 %e1, i32 4, i32 0
  %r1 = or i32 %ra, %rb
  %r2 = or i32 %r1, %rc
  %r3 = or i32 %r2, %rd
  %r4 = or i32 %r3, %re
  ret i32 %r4
}

; sigaction taking and giving glibc's aarch64 layout (the handler at 0, the flags at 136, 152 bytes), the signals by
; Linux's numbers where they differ (SIGBUS 7 -> 10); libSystem's struct sigaction: the handler at 0, the mask at 8,
; the flags at 12
declare i32 @sigaction(i32, ptr, ptr)
define internal i32 @__olang_mac_sigaction(i32 %lsig, ptr %act, ptr %old) {
entry:
  %b = alloca [16 x i8], align 8
  %bo = alloca [16 x i8], align 8
  call void @llvm.memset.p0.i64(ptr %b, i8 0, i64 16, i1 false)
  call void @llvm.memset.p0.i64(ptr %bo, i8 0, i64 16, i1 false)
  %bus = icmp eq i32 %lsig, 7
  %sig = select i1 %bus, i32 10, i32 %lsig
  %has = icmp ne ptr %act, null
  br i1 %has, label %fill, label %call
fill:
  %h = load ptr, ptr %act
  store ptr %h, ptr %b
  %fp = getelementptr i8, ptr %act, i64 136
  %f = load i32, ptr %fp
  %mf = call i32 @__olang_mac_saflags(i32 %f)
  %mfp = getelementptr i8, ptr %b, i64 12
  store i32 %mf, ptr %mfp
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
  %lf = call i32 @__olang_mac_saflags_back(i32 %of)
  %olfp = getelementptr i8, ptr %old, i64 136
  store i32 %lf, ptr %olfp
  br label %done
done:
  ret i32 %r
}

; sigaltstack taking Linux's stack_t (the stack at 0, the flags at 8, the size at 16) - libSystem's has the size at 8
; and the flags at 16, and SS_DISABLE is 4 there, 2 on Linux
declare i32 @sigaltstack(ptr, ptr)
define internal i32 @__olang_mac_sigaltstack(ptr %ss, ptr %old) {
entry:
  %m = alloca [24 x i8], align 8
  call void @llvm.memset.p0.i64(ptr %m, i8 0, i64 24, i1 false)
  %sp = load ptr, ptr %ss
  store ptr %sp, ptr %m
  %lfp = getelementptr i8, ptr %ss, i64 8
  %lf = load i32, ptr %lfp
  %lzp = getelementptr i8, ptr %ss, i64 16
  %lz = load i64, ptr %lzp
  %mzp = getelementptr i8, ptr %m, i64 8
  store i64 %lz, ptr %mzp
  %off = icmp eq i32 %lf, 2
  %mf = select i1 %off, i32 4, i32 %lf
  %mfp = getelementptr i8, ptr %m, i64 16
  store i32 %mf, ptr %mfp
  %r = call i32 @sigaltstack(ptr %m, ptr null)
  ret i32 %r
}

; sysconf taking glibc's numbers for the names the runtime asks: _SC_PAGESIZE 30 -> 29, _SC_THREAD_STACK_MIN 75 -> 93,
; _SC_PHYS_PAGES 85 -> 200
declare i64 @sysconf(i32)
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

; mmap taking Linux's flags: MAP_ANONYMOUS 0x20 -> 0x1000, MAP_NORESERVE 0x4000 -> 0x40 (MAP_SHARED 1, MAP_PRIVATE 2
; and MAP_FIXED 0x10 are the same)
declare ptr @mmap(ptr, i64, i32, i32, i32, i64)
define internal ptr @__olang_mac_mmap(ptr %addr, i64 %len, i32 %prot, i32 %flags, i32 %fd, i64 %off) {
entry:
  %keep = and i32 %flags, 19
  %an = and i32 %flags, 32
  %an1 = icmp ne i32 %an, 0
  %nr = and i32 %flags, 16384
  %nr1 = icmp ne i32 %nr, 0
  %fa = select i1 %an1, i32 4096, i32 0
  %fn = select i1 %nr1, i32 64, i32 0
  %f1 = or i32 %keep, %fa
  %f2 = or i32 %f1, %fn
  %r = call ptr @mmap(ptr %addr, i64 %len, i32 %prot, i32 %f2, i32 %fd, i64 %off)
  ret ptr %r
}

; madvise as the runtime asks it: MADV_DONTDUMP 16 and MADV_DODUMP 17 have no counterpart (a core dump is not asked
; for), and MADV_DONTNEED 4 gives the pages back so that they read as zero when next touched - which libSystem's
; MADV_DONTNEED does not promise, so the range is mapped afresh, readable and writable; 104 does the same leaving it
; inaccessible (the scope sanitizer's quarantine, runtime.Macos)
define internal i32 @__olang_mac_madvise(ptr %p, i64 %len, i32 %advice) {
entry:
  %give = icmp eq i32 %advice, 4
  %none = icmp eq i32 %advice, 104
  %remap = or i1 %give, %none
  br i1 %remap, label %fresh, label %done
fresh:
  %prot = select i1 %none, i32 0, i32 3
  %r = call ptr @mmap(ptr %p, i64 %len, i32 %prot, i32 4114, i32 -1, i64 0) ; MAP_FIXED | MAP_PRIVATE | MAP_ANON
  %bad = icmp eq ptr %r, inttoptr (i64 -1 to ptr)
  %v = select i1 %bad, i32 -1, i32 0
  ret i32 %v
done:
  ret i32 0
}

; getrlimit taking Linux's RLIMIT_AS 9 (5 here); RLIMIT_STACK is 3 on both
declare i32 @getrlimit(i32, ptr)
define internal i32 @__olang_mac_getrlimit(i32 %res, ptr %lim) {
entry:
  %as = icmp eq i32 %res, 9
  %r1 = select i1 %as, i32 5, i32 %res
  %r = call i32 @getrlimit(i32 %r1, ptr %lim)
  ret i32 %r
}

; syscall: the Linux system calls the runtime makes (perf_event_open for a benchmark's instruction count) are not
; macOS's - each fails, ENOSYS
define internal i64 @__olang_mac_syscall(i64 %n, ...) {
entry:
  %p = call ptr @__error()
  store i32 78, ptr %p ; ENOSYS
  ret i64 -1
}
