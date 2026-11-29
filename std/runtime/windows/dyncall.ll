; olang's runtime, the dynamic call's part on Windows (B12f): Windows has no libffi, so this part finds no C function by
; its name - std/ffi's Has is false and its Call fails with NotFound, as for a function that is not there. A program
; built for Windows that reads a program with olang's own front end (the compile-time evaluator's calls of the C math
; library, X8; interpret's externs) is refused those calls by name instead of linking libffi. The contract is
; dyncall.ll's.
declare void @llvm.trap() noreturn

define i32 @__olang_dyncall_check(ptr %name, ptr %kinds, i8 %ret) {
entry:
  ret i32 1
}

define i32 @__olang_dyncall_var_check(ptr %name, ptr %kinds, i8 %ret, i64 %fixed) {
entry:
  ret i32 1
}

; never reached: a caller asks __olang_dyncall_check first, which finds nothing
define i64 @__olang_dyncall(ptr %name, ptr %kinds, ptr %words, i8 %ret) {
entry:
  call void @llvm.trap()
  unreachable
}

define i64 @__olang_dyncall_var(ptr %name, ptr %kinds, ptr %words, i8 %ret, i64 %fixed) {
entry:
  call void @llvm.trap()
  unreachable
}
