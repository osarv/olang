/* B12g: pthread.h as olang's runtime gives it on macOS (std/runtime/darwin.ll): read in place of the SDK's by a C
   import of "pthread.h" in a build for aarch64-apple-darwin. Darwin's own mutex, condition variable and read-write
   lock are not ready when zero (each holds a signature its initializer writes), so here each is one word, zero when
   ready (as glibc's initializers are zero), locked and waited on by the runtime's functions over the kernel's address
   waits; a thread, its attributes and the rest are the SDK's own. */
#ifndef OLANG_MACOS_PTHREAD_H
#define OLANG_MACOS_PTHREAD_H

#include <time.h>
#include <sched.h>

typedef struct { unsigned int word; unsigned int unused; } pthread_mutex_t;
typedef struct { unsigned int word; unsigned int unused; } pthread_cond_t;
typedef struct { unsigned int word; unsigned int unused; } pthread_rwlock_t;
typedef struct { long sig; char opaque[56]; } pthread_attr_t;
typedef struct { int unused; } pthread_mutexattr_t;
typedef struct { int unused; } pthread_condattr_t;
typedef void *pthread_t;

int pthread_create(pthread_t *thread, const pthread_attr_t *attr, void *(*start)(void *), void *arg);
int pthread_join(pthread_t thread, void **result);
int pthread_detach(pthread_t thread);
pthread_t pthread_self(void);
int pthread_attr_init(pthread_attr_t *attr);
int pthread_attr_destroy(pthread_attr_t *attr);
int pthread_attr_setstacksize(pthread_attr_t *attr, unsigned long size);
int pthread_mutex_init(pthread_mutex_t *m, const pthread_mutexattr_t *attr) __asm("___olang_mac_lock_init");
int pthread_mutex_destroy(pthread_mutex_t *m) __asm("___olang_mac_lock_destroy");
int pthread_mutex_lock(pthread_mutex_t *m) __asm("___olang_mac_mutex_lock");
int pthread_mutex_unlock(pthread_mutex_t *m) __asm("___olang_mac_mutex_unlock");
int pthread_rwlock_rdlock(pthread_rwlock_t *l) __asm("___olang_mac_rwlock_rdlock");
int pthread_rwlock_wrlock(pthread_rwlock_t *l) __asm("___olang_mac_rwlock_wrlock");
int pthread_rwlock_unlock(pthread_rwlock_t *l) __asm("___olang_mac_rwlock_unlock");
int pthread_cond_init(pthread_cond_t *c, const pthread_condattr_t *attr) __asm("___olang_mac_lock_init");
int pthread_cond_destroy(pthread_cond_t *c) __asm("___olang_mac_lock_destroy");
int pthread_cond_wait(pthread_cond_t *c, pthread_mutex_t *m) __asm("___olang_mac_cond_wait");
int pthread_cond_timedwait(pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *deadline) __asm("___olang_mac_cond_timedwait");
int pthread_cond_broadcast(pthread_cond_t *c) __asm("___olang_mac_cond_broadcast");
int pthread_cond_signal(pthread_cond_t *c) __asm("___olang_mac_cond_signal");

#endif
