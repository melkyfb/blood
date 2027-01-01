; Trusted x86-64 primitives. Definitions are linked only after checking the
; live application's declarations against these exact SysV signatures.
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-none-elf"

; DX carries the port. The operand width selects AL, AX or EAX.
define zeroext i8 @bfs_x64_in8(i16 zeroext) #0 {
entry:
  %v = call i8 asm sideeffect "inb $1, $0", "={ax},{dx},~{memory}"(i16 %0)
  ret i8 %v
}

define void @bfs_x64_out8(i16 zeroext, i8 zeroext) #0 {
entry:
  call void asm sideeffect "outb $0, $1", "{ax},{dx},~{memory}"(i8 %1, i16 %0)
  ret void
}

define zeroext i16 @bfs_x64_in16(i16 zeroext) #0 {
entry:
  %v = call i16 asm sideeffect "inw $1, $0", "={ax},{dx},~{memory}"(i16 %0)
  ret i16 %v
}

define void @bfs_x64_out16(i16 zeroext, i16 zeroext) #0 {
entry:
  call void asm sideeffect "outw $0, $1", "{ax},{dx},~{memory}"(i16 %1, i16 %0)
  ret void
}

define i32 @bfs_x64_in32(i16 zeroext) #0 {
entry:
  %v = call i32 asm sideeffect "inl $1, $0", "={ax},{dx},~{memory}"(i16 %0)
  ret i32 %v
}

define void @bfs_x64_out32(i16 zeroext, i32) #0 {
entry:
  call void asm sideeffect "outl $0, $1", "{ax},{dx},~{memory}"(i32 %1, i16 %0)
  ret void
}

define void @bfs_x64_pause() #0 {
entry:
  call void asm sideeffect "pause", "~{memory}"()
  ret void
}

define void @bfs_x64_cli() #0 {
entry:
  call void asm sideeffect "cli", "~{memory}"()
  ret void
}

define void @bfs_x64_sti() #0 {
entry:
  call void asm sideeffect "sti", "~{memory}"()
  ret void
}

define void @bfs_x64_hlt() #0 {
entry:
  call void asm sideeffect "hlt", "~{memory}"()
  ret void
}

define void @bfs_x64_lfence() #0 {
entry:
  call void asm sideeffect "lfence", "~{memory}"()
  ret void
}

define void @bfs_x64_sfence() #0 {
entry:
  call void asm sideeffect "sfence", "~{memory}"()
  ret void
}

define void @bfs_x64_mfence() #0 {
entry:
  call void asm sideeffect "mfence", "~{memory}"()
  ret void
}

define i64 @bfs_x64_read_cr0() #0 {
entry:
  %v = call i64 asm sideeffect "movq %cr0, $0", "=r,~{memory}"()
  ret i64 %v
}

define i64 @bfs_x64_read_cr2() #0 {
entry:
  %v = call i64 asm sideeffect "movq %cr2, $0", "=r,~{memory}"()
  ret i64 %v
}

define i64 @bfs_x64_read_cr3() #0 {
entry:
  %v = call i64 asm sideeffect "movq %cr3, $0", "=r,~{memory}"()
  ret i64 %v
}

define i64 @bfs_x64_read_cr4() #0 {
entry:
  %v = call i64 asm sideeffect "movq %cr4, $0", "=r,~{memory}"()
  ret i64 %v
}

define void @bfs_x64_invlpg(i64) #0 {
entry:
  call void asm sideeffect "invlpg ($0)", "r,~{memory}"(i64 %0)
  ret void
}

define i32 @bfs_x64_cpuid_eax(i32, i32) #0 {
entry:
  %all = call { i32, i32, i32, i32 } asm sideeffect "cpuid", "={ax},={bx},={cx},={dx},{ax},{cx},~{memory}"(i32 %0, i32 %1)
  %v = extractvalue { i32, i32, i32, i32 } %all, 0
  ret i32 %v
}

define i32 @bfs_x64_cpuid_ebx(i32, i32) #0 {
entry:
  %all = call { i32, i32, i32, i32 } asm sideeffect "cpuid", "={ax},={bx},={cx},={dx},{ax},{cx},~{memory}"(i32 %0, i32 %1)
  %v = extractvalue { i32, i32, i32, i32 } %all, 1
  ret i32 %v
}

define i32 @bfs_x64_cpuid_ecx(i32, i32) #0 {
entry:
  %all = call { i32, i32, i32, i32 } asm sideeffect "cpuid", "={ax},={bx},={cx},={dx},{ax},{cx},~{memory}"(i32 %0, i32 %1)
  %v = extractvalue { i32, i32, i32, i32 } %all, 2
  ret i32 %v
}

define i32 @bfs_x64_cpuid_edx(i32, i32) #0 {
entry:
  %all = call { i32, i32, i32, i32 } asm sideeffect "cpuid", "={ax},={bx},={cx},={dx},{ax},{cx},~{memory}"(i32 %0, i32 %1)
  %v = extractvalue { i32, i32, i32, i32 } %all, 3
  ret i32 %v
}

define i64 @bfs_x64_rdtsc() #0 {
entry:
  %pair = call { i32, i32 } asm sideeffect "rdtsc", "={ax},={dx},~{memory}"()
  %lo = extractvalue { i32, i32 } %pair, 0
  %hi = extractvalue { i32, i32 } %pair, 1
  %low = zext i32 %lo to i64
  %high = zext i32 %hi to i64
  %upper = shl i64 %high, 32
  %v = or i64 %upper, %low
  ret i64 %v
}

declare void @llvm.trap()

define zeroext i8 @bfs_x64_mmio_read8(i64) #0 {
entry:
  %low = and i64 %0, 0
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  %v = load volatile i8, ptr %p, align 1
  ret i8 %v
}

define void @bfs_x64_mmio_write8(i64, i8 zeroext) #0 {
entry:
  %low = and i64 %0, 0
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  store volatile i8 %1, ptr %p, align 1
  ret void
}

define zeroext i16 @bfs_x64_mmio_read16(i64) #0 {
entry:
  %low = and i64 %0, 1
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  %v = load volatile i16, ptr %p, align 2
  ret i16 %v
}

define void @bfs_x64_mmio_write16(i64, i16 zeroext) #0 {
entry:
  %low = and i64 %0, 1
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  store volatile i16 %1, ptr %p, align 2
  ret void
}

define i32 @bfs_x64_mmio_read32(i64) #0 {
entry:
  %low = and i64 %0, 3
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  %v = load volatile i32, ptr %p, align 4
  ret i32 %v
}

define void @bfs_x64_mmio_write32(i64, i32) #0 {
entry:
  %low = and i64 %0, 3
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  store volatile i32 %1, ptr %p, align 4
  ret void
}

define i64 @bfs_x64_mmio_read64(i64) #0 {
entry:
  %low = and i64 %0, 7
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  %v = load volatile i64, ptr %p, align 8
  ret i64 %v
}

define void @bfs_x64_mmio_write64(i64, i64) #0 {
entry:
  %low = and i64 %0, 7
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %0, 0
  %valid = and i1 %aligned, %nonzero
  br i1 %valid, label %access, label %invalid
invalid:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %0 to ptr
  store volatile i64 %1, ptr %p, align 8
  ret void
}

attributes #0 = { alwaysinline nounwind noredzone }

define void @bfs_x64_breakpoint() #0 {
entry:
  call void asm sideeffect "int3", "~{memory}"()
  ret void
}

define zeroext i16 @bfs_x64_task_selector() #0 {
entry:
  %v = call i16 asm sideeffect "str $0", "=r,~{memory}"()
  ret i16 %v
}

@pit_ticks = external global i64

define i64 @bfs_x64_pit_ticks() #0 {
entry:
  %ticks = load volatile i64, ptr @pit_ticks, align 8
  ret i64 %ticks
}

define void @bfs_x64_wait_irq() #0 {
entry:
  call void asm sideeffect "sti; hlt; cli", "~{memory},~{flags}"()
  ret void
}

define i32 @bfs_x64_efer_low() #0 {
entry:
  %low = call i32 asm sideeffect "rdmsr", "={ax},{cx},~{dx},~{memory}"(i32 -1073741696)
  ret i32 %low
}

define i64 @bfs_x64_apic_base() #0 {
entry:
  %pair = call { i32, i32 } asm sideeffect "rdmsr", "={ax},={dx},{cx},~{memory}"(i32 27)
  %lo = extractvalue { i32, i32 } %pair, 0
  %hi = extractvalue { i32, i32 } %pair, 1
  %low = zext i32 %lo to i64
  %high = zext i32 %hi to i64
  %upper = shl i64 %high, 32
  %v = or i64 %upper, %low
  ret i64 %v
}

declare void @bfs_prepare_ap()
define void @bfs_x64_prepare_ap() #0 {
entry:
  call void @bfs_prepare_ap()
  ret void
}

define internal ptr @atomic_address(i64 %address) #0 {
entry:
  %low = and i64 %address, 7
  %aligned = icmp eq i64 %low, 0
  %nonzero = icmp ne i64 %address, 0
  %ok = and i1 %aligned, %nonzero
  br i1 %ok, label %access, label %bad
bad:
  call void @llvm.trap()
  unreachable
access:
  %p = inttoptr i64 %address to ptr
  ret ptr %p
}

define i64 @bfs_x64_acquire_load(i64) #0 {
entry:
  %p = call ptr @atomic_address(i64 %0)
  %v = load atomic i64, ptr %p acquire, align 8
  ret i64 %v
}

define void @bfs_x64_release_store(i64, i64) #0 {
entry:
  %p = call ptr @atomic_address(i64 %0)
  store atomic i64 %1, ptr %p release, align 8
  ret void
}

define i64 @bfs_x64_fetch_add(i64, i64) #0 {
entry:
  %p = call ptr @atomic_address(i64 %0)
  %v = atomicrmw add ptr %p, i64 %1 acq_rel
  ret i64 %v
}

define i64 @bfs_x64_try_lock(i64) #0 {
entry:
  %p = call ptr @atomic_address(i64 %0)
  %pair = cmpxchg ptr %p, i64 0, i64 1 acquire monotonic
  %old = extractvalue { i64, i1 } %pair, 0
  ret i64 %old
}

define i64 @bfs_x64_role() #0 {
entry:
  %v = call i64 asm sideeffect "movq %gs:16, $0", "=r,~{memory}"()
  ret i64 %v
}

define i64 @bfs_x64_result() #0 {
entry:
  %v = call i64 asm sideeffect "movq %gs:24, $0", "=r,~{memory}"()
  ret i64 %v
}

define void @bfs_x64_yield_task() #0 {
entry:
  call void asm sideeffect "int $$48", "~{memory}"()
  ret void
}

define void @bfs_x64_start_preemption() #0 {
entry:
  call void asm sideeffect "movq $$1, %gs:32; sti", "~{memory}"()
  ret void
}

define void @bfs_x64_stop_preemption() #0 {
entry:
  call void asm sideeffect "cli; movq $$0, %gs:32", "~{memory}"()
  ret void
}

define i64 @bfs_x64_local_ticks() #0 {
entry:
  %v = call i64 asm sideeffect "movq %gs:40, $0", "=r,~{memory}"()
  ret i64 %v
}

declare i64 @bfs_rearm()
define i64 @bfs_x64_rearm() #0 {
entry:
  %v = call i64 @bfs_rearm()
  ret i64 %v
}

declare i64 @bfs_private(i64, i64)
define i64 @bfs_x64_swap_private(i64, i64) #0 {
entry:
  %v = call i64 @bfs_private(i64 %0, i64 %1)
  ret i64 %v
}

declare i64 @bfs_user(i64)
define i64 @bfs_x64_user_probe(i64) #0 {
entry:
  %v = call i64 @bfs_user(i64 %0)
  ret i64 %v
}

declare i64 @bfs_program(i64)
define i64 @bfs_x64_program(i64) #0 {
entry:
  %v = call i64 @bfs_program(i64 %0)
  ret i64 %v
}
