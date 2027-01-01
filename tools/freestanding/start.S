.section .text.boot,"ax"
.global _start
_start:
    cli
    cld
    lea stack_top(%rip), %rsp
    call install_segments
    call install_idt
    call enable_nx
    xor %edi, %edi
    call install_context
    call blood_entry
    outb %al, $0xe9
1:  hlt
    jmp 1b

.section .bss.stack,"aw",@nobits
.balign 16
.skip 16384
stack_top:
.section .note.GNU-stack,"",@progbits

# Replace the loader GDT with kernel-owned descriptors. The CPU writes
# the TSS busy bit, so the GDT must remain writable.
.section .data
.balign 16
gdt:
    .quad 0
    .quad 0x00af9b000000ffff
    .quad 0x00cf93000000ffff
task_descriptor:
    .quad 0x0000890000000067
    .quad 0
    .quad 0x00affb000000ffff  # User code, selector 0x2b
    .quad 0x00cff3000000ffff  # User data, selector 0x33
    .quad 0x00cff3000000ffff  # SYSRET SS, selector 0x3b
    .quad 0x00affb000000ffff  # SYSRET CS, selector 0x43
gdtr:
    .word gdtr-gdt-1
    .quad gdt

.section .bss
.balign 16
tss:
    .skip 104
.balign 16
    .skip 8192
fault_stack_top:

.section .text
install_segments:
    lea stack_top(%rip), %rax
    mov %rax, tss+4(%rip)        # RSP0
    lea fault_stack_top(%rip), %rax
    mov %rax, tss+36(%rip)       # IST1
    movw $104, tss+102(%rip)     # No I/O permission bitmap
    lea tss(%rip), %rax
    mov %ax, task_descriptor+2(%rip)
    shr $16, %rax
    mov %al, task_descriptor+4(%rip)
    mov %ah, task_descriptor+7(%rip)
    shr $16, %rax
    mov %eax, task_descriptor+8(%rip)
    lgdt gdtr(%rip)
    pushq $8
    lea 1f(%rip), %rax
    push %rax
    lretq
1:  mov $16, %ax
    mov %ax, %ss
    mov %ax, %ds
    mov %ax, %es
    mov $24, %ax
    ltr %ax
    ret

.section .bss
.balign 16
idt:
    .skip 64 * 16

.section .rodata
idtr:
    .word 64 * 16 - 1
    .quad idt

.section .text
install_idt:
    lea idt(%rip), %rdi
    lea vectors(%rip), %rax
    mov $64, %ecx
1:  mov %ax, (%rdi)
    movw $8, 2(%rdi)
    movw $0x8e00, 4(%rdi)       # Present, ring 0 interrupt gate
    mov %rax, %rdx
    shr $16, %rdx
    mov %dx, 6(%rdi)
    shr $16, %rdx
    mov %edx, 8(%rdi)
    movl $0, 12(%rdi)
    add $8, %rax
    add $16, %rdi
    loop 1b
    movb $1, idt+132(%rip)      # Double fault uses IST1
    lidt idtr(%rip)
    ret

# Each stub occupies eight bytes, including padding for short jumps.
.balign 8
vectors:
.set vector, 0
.rept 64
    pushq $vector
    jmp exception
    .balign 8
    .set vector, vector+1
.endr
exception:
    cmpq $63, (%rsp)
    je resume_context
    cmpq $49, (%rsp)
    je local_tick
    ja fatal
    cmpq $48, (%rsp)
    je switch_context
    cmpq $32, (%rsp)
    jae pic_irq
    cmpq $3, (%rsp)
    jne fatal
    add $8, %rsp
    iretq
fatal:
    # Only the vector is consumed. CPU error codes stay on the halted stack.
    mov $'!', %al
    outb %al, $0xe9
    pop %rax
    outb %al, $0xe9
1:  hlt
    jmp 1b

# Interrupt gates clear IF. Only IRQ0 is unmasked by the PIT sample.
# Other lines are acknowledged without servicing any device.
pic_irq:
    push %rax
    cmpq $32, 8(%rsp)
    jne 1f
    incq pit_ticks(%rip)
    cmpq $0, %gs:32
    je master_eoi
    # Acknowledge IRQ0 before changing stacks. Restore the interrupted RAX.
    mov $0x20, %al
    outb %al, $0x20
    pop %rax
    jmp switch_context
1:  cmpq $39, 8(%rsp)
    je check_irq7
    jb master_eoi
    cmpq $47, 8(%rsp)
    jne slave_eoi
    # A spurious IRQ15 still needs an EOI on the cascade line.
    mov $0x0b, %al
    outb %al, $0xa0
    inb $0xa0, %al
    test $0x80, %al
    jz master_eoi
slave_eoi:
    mov $0x20, %al
    outb %al, $0xa0
    jmp master_eoi
check_irq7:
    mov $0x0b, %al
    outb %al, $0x20
    inb $0x20, %al
    test $0x80, %al
    jz irq_return
master_eoi:
    mov $0x20, %al
    outb %al, $0x20
irq_return:
    pop %rax
    add $8, %rsp
    iretq

.section .bss
.balign 8
.global pit_ticks
pit_ticks:
    .skip 8

.section .text
enable_nx:
    mov $0x80000000, %eax
    cpuid
    cmp $0x80000001, %eax
    jb 1f
    mov $0x80000001, %eax
    cpuid
    test $0x100000, %edx
    jz 1f
    mov $0xc0000080, %ecx
    rdmsr
    or $0x800, %eax
    wrmsr
1:  ret

# Copy a position-independent SIPI entry to physical page 10 on demand.
.section .text
.global bfs_prepare_ap
bfs_prepare_ap:
    lea ap_start(%rip), %rsi
    mov $0xa000, %edi
    mov $(ap_end-ap_start), %ecx
    rep movsb
    mfence
    ret

.code16
ap_start:
    cli
    cld
    xor %ax, %ax
    mov %ax, %ds
    lgdtl 0xa000+(ap_gdtr-ap_start)
    mov $0x20, %eax
    mov %eax, %cr4
    mov $0x1000, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    rdmsr
    or $0x900, %eax
    wrmsr
    mov %cr0, %eax
    or $0x80000001, %eax
    mov %eax, %cr0
    ljmpl $8, $ap_long
ap_gdtr:
    .word gdtr-gdt-1
    .long gdt
ap_end:

.code64
ap_long:
    mov $16, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov $1, %eax
    cpuid
    shr $24, %ebx
    # Index by validated MADT order, never by a potentially sparse APIC ID.
    xor %ecx, %ecx
1:  cmp %bl, 0x5700(%rcx)
    je 2f
    inc %ecx
    cmp $64, %ecx
    jb 1b
3:  hlt
    jmp 3b
2:  lea 1(%rcx), %r8d
    imul $12288, %ecx, %ecx
    lea ap_slots(%rip), %rdi
    add %rcx, %rdi
    lea 12288(%rdi), %rsp
    # Per-CPU GDT at +0, GDTR at +192, TSS at +80, IST1 below +4096.
    lea gdt(%rip), %rsi
    mov $3, %ecx
    mov %rdi, %rbp
    rep movsq
    add $16, %rdi
    add $16, %rsi
    mov $4, %ecx
    rep movsq
    movw $71, 192(%rbp)
    mov %rbp, 194(%rbp)
    lea 80(%rbp), %rax
    mov %rsp, 4(%rax)
    lea 4096(%rbp), %rdx
    mov %rdx, 36(%rax)
    movw $104, 102(%rax)
    movw $103, 24(%rbp)
    mov %ax, 26(%rbp)
    shr $16, %rax
    mov %al, 28(%rbp)
    movb $0x89, 29(%rbp)
    mov %ah, 31(%rbp)
    shr $16, %rax
    mov %eax, 32(%rbp)
    lgdt 192(%rbp)
    mov $24, %ax
    ltr %ax
    lidt idtr(%rip)
    int3
    str %ax
    cmp $24, %ax
    jne 3b
    mov %r8d, %edi
    call install_context
    xor %ebp, %ebp
    movb $1, 0x5800(%rbx)
    # Shared test mailbox: start flag, spinlock, protected sum, completions.
wait_start:
    pause
    cmpq $1, 0x5900
    jne wait_start
    call blood_entry
    mov %al, 0x5800(%rbx)
1:  hlt
    jmp 1b

.section .bss
.balign 4096
ap_slots:
    .skip 64 * 12288

# GS-relative state lives below a private second stack on each processor.
# 0: stack top, 8: suspended RSP, 16: current role, 24: completion byte.
.section .bss
.balign 4096
contexts:
    .skip 65 * 4096

.section .text
install_context:
    lea contexts(%rip), %rax
    shl $12, %rdi
    add %rdi, %rax
    lea 4096(%rax), %rdx
    mov %rdx, (%rax)
    lea tss(%rip), %rdx
    test %rdi, %rdi
    jz 1f
    lea 80(%rbp), %rdx
1:  mov %rdx, 80(%rax)
    xor %edx, %edx
    mov $0xc0000101, %ecx
    wrmsr
    ret

# Vector 48 and timer entry both supply a vector followed by an IRET frame.
switch_context:
    cmpq $0, %gs:16
    jne save_context
    cmpq $0, %gs:24
    jne resume_context
save_context:
    push %rax
    push %rbx
    push %rcx
    push %rdx
    push %rsi
    push %rdi
    push %rbp
    push %r8
    push %r9
    push %r10
    push %r11
    push %r12
    push %r13
    push %r14
    push %r15

    mov %gs:8, %rax
    mov %rsp, %gs:8
    xorq $1, %gs:16
    test %rax, %rax
    jz first_dispatch
    mov %rax, %rsp
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %r11
    pop %r10
    pop %r9
    pop %r8
    pop %rbp
    pop %rdi
    pop %rsi
    pop %rdx
    pop %rcx
    pop %rbx
    pop %rax

resume_context:
    testb $3, 16(%rsp)
    jz 1f
    push %rax
    mov %gs:88, %rax
    mov %rax, %cr3
    pop %rax
    swapgs
1:  add $8, %rsp
    iretq
first_dispatch:
    mov %gs:0, %rsp
    cld
    cmpq $0, %gs:32
    je 1f
    sti
1:
    call blood_entry
    cli
    movzbl %al, %eax
    or $256, %eax
    mov %rax, %gs:24
    int $48
    ud2

# Local timer vector 49. Vector 63 is spurious and never needs an EOI.
local_tick:
    testb $3, 16(%rsp)
    jz kernel_tick
    # CPL3 used the TSS privilege stack. Recover the CPU-local kernel
    # base and the boot mapping before touching the APIC window.
    swapgs
    push %rax
    mov %cr3, %rax
    mov %rax, %gs:88
    mov $0x1000, %eax
    mov %rax, %cr3
    pop %rax
    incq %gs:96
    incq %gs:40
    movl $0, 0x8000b0
    jmp switch_context
kernel_tick:
    incq %gs:40
    movl $0, 0x8000b0
    cmpq $0, %gs:32
    jne switch_context
    jmp resume_context

# Recycle only a completed peer, from the primary with interrupts disabled.
.global bfs_rearm
bfs_rearm:
    xor %eax, %eax
    pushfq
    pop %rcx
    test $512, %ecx
    jne 1f
    cmpq $0, %gs:16
    jne 1f
    cmpq $0, %gs:24
    je 1f
    movq $0, %gs:8
    movq $0, %gs:24
    inc %eax
1:  ret

# Only select the two fixture roots. Restore the caller's CR3 before return.
.global bfs_private
bfs_private:
    mov $-1, %rax
    cmp $1, %rdi
    ja 1f
    shl $14, %edi
    add $0x40000, %edi
    mov %cr3, %rcx
    mov %rdi, %cr3
    mov 0x401000, %rax
    mov %rsi, 0x401000
    mov %rcx, %cr3
1:  ret

# The compiler assembles the Ring 3 fixture with the preprocessed startup.
#include "user.S"
#include "process.S"
