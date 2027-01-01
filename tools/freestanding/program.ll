; Trusted x86-64 primitives. Definitions are linked only after checking the
; live application's declarations against these exact SysV signatures.
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-none-elf"

define i64 @user_call(i64, i64) #0 {
entry:
  %v = call i64 asm sideeffect "syscall", "={ax},{ax},{di},~{cx},~{r11},~{memory},~{flags}"(i64 %0, i64 %1)
  ret i64 %v
}
attributes #0 = { alwaysinline nounwind noredzone }

define i64 @user_io(i64, i64, i64, i64) #0 {
entry:
  %v = call i64 asm sideeffect "syscall", "={ax},{ax},{di},{si},{dx},~{cx},~{r11},~{memory},~{flags}"(i64 %0, i64 %1, i64 %2, i64 %3)
  ret i64 %v
}

define zeroext i8 @user_read(i64) #0 {
entry:
  %p = inttoptr i64 %0 to ptr
  %v = load volatile i8, ptr %p, align 1
  ret i8 %v
}

define void @user_write(i64, i8 zeroext) #0 {
entry:
  %p = inttoptr i64 %0 to ptr
  store volatile i8 %1, ptr %p, align 1
  ret void
}
