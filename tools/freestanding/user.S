# Single-CPU test only. Use a private IDT and privilege stack while the
# fixed user probe runs. No interrupt gate accepts a caller-supplied pointer.
.section .bss
.balign 16
user_idt:
    .skip 129 * 16
    .skip 4096
entry_top:
saved_kernel_sp:
    .skip 8
fault_step:
    .skip 8

.section .rodata
user_idtr:
    .word 129 * 16 - 1
    .quad user_idt

.section .text
.global bfs_user
bfs_user:
    xor %r8d, %r8d
    jmp enter_space
.global bfs_program
bfs_program:
    mov $1, %r8d
enter_space:
    mov $-1, %rax
    cmp $1, %rdi
    ja 1f
    cmpq $0, %gs:16
    jne 1f
    mov %cr3, %rdx
    cmp $0x1000, %rdx
    jne 1f
    pushfq
    cli
    push %rbx
    push %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    pushq tss+4(%rip)
    push %rdi
    mov %rsp, saved_kernel_sp(%rip)
    lea entry_top(%rip), %rax
    mov %rax, tss+4(%rip)
    movq $0, fault_step(%rip)
    cld
    lea idt(%rip), %rsi
    lea user_idt(%rip), %rdi
    mov $128, %ecx
    rep movsq
    lea user_idt+224(%rip), %rdi
    lea user_fault(%rip), %rax
    mov $0x8e, %dl
    call set_gate
    lea user_idt+2048(%rip), %rdi
    lea user_syscall(%rip), %rax
    mov $0xee, %dl
    call set_gate
    test %r8d, %r8d
    jz copy_probe
    lea user_idt+224(%rip), %rdi
    lea user_fail(%rip), %rax
    mov $0x8e, %dl
    call set_gate
    lea user_idt+2048(%rip), %rdi
    lea program_exit(%rip), %rax
    mov $0xee, %dl
    call set_gate
    jmp run_space
program_exit:
    cmp $1, %rax
    jne user_fail
    movzbl %dil, %eax
    jmp restore_kernel
copy_probe:
    lea user_code(%rip), %rsi
    mov $0x48000, %edi
    mov $(user_end-user_code), %ecx
    rep movsb
run_space:
    lidt user_idtr(%rip)
    mov (%rsp), %eax
    shl $14, %eax
    add $0x40000, %eax
    mov %rax, %cr3
    mov $0x33, %ax
    mov %ax, %ds
    mov %ax, %es
    pushq $0x33
    pushq $0x402000
    pushq $2
    pushq $0x2b
    pushq $0x400000
    xor %eax, %eax
    xor %ebx, %ebx
    xor %ecx, %ecx
    xor %edx, %edx
    xor %edi, %edi
    xor %esi, %esi
    xor %ebp, %ebp
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    xor %r11d, %r11d
    xor %r12d, %r12d
    xor %r13d, %r13d
    xor %r14d, %r14d
    xor %r15d, %r15d
    iretq
1:  ret

set_gate:
    mov %ax, (%rdi)
    movw $8, 2(%rdi)
    mov %dl, 5(%rdi)
    shr $16, %rax
    mov %ax, 6(%rdi)
    ret

# Accept only the exact expected probe, fault address and protection code.
user_fault:
    cmpq $0x2b, 16(%rsp)
    jne kernel_fault
    mov %cr2, %rax
    cmpq $0, fault_step(%rip)
    jne code_fault
    cmpq $5, (%rsp)
    jne user_fail
    cmpq $(0x400000+probe_read-user_code), 8(%rsp)
    jne user_fail
    cmp $0x200000, %rax
    jne user_fail
    movq $(0x400000+probe_write-user_code), 8(%rsp)
    jmp advance_probe
code_fault:
    cmpq $2, fault_step(%rip)
    je peer_fault
    cmpq $1, fault_step(%rip)
    jne user_fail
    cmpq $7, (%rsp)
    jne user_fail
    cmpq $(0x400000+probe_write-user_code), 8(%rsp)
    jne user_fail
    cmp $0x400000, %rax
    jne user_fail
    movq $(0x400000+probe_peer-user_code), 8(%rsp)
    jmp advance_probe
peer_fault:
    cmpq $2, fault_step(%rip)
    jne user_fail
    cmpq $5, (%rsp)
    jne user_fail
    cmpq $(0x400000+probe_peer-user_code), 8(%rsp)
    jne user_fail
    mov saved_kernel_sp(%rip), %rdx
    mov (%rdx), %rdx
    shl $12, %edx
    add %rdx, %rax
    cmp $0x4a000, %rax
    jne user_fail
    movq $(0x400000+probe_done-user_code), 8(%rsp)
advance_probe:
    incq fault_step(%rip)
    add $8, %rsp
    iretq
kernel_fault:
    pushq $14
    jmp fatal

# INT 0x80: 0 returns the space ID, 1 exits, others return -ENOSYS.
user_syscall:
    cmpq $0x2b, 8(%rsp)
    jne user_fail
    test %rax, %rax
    jz get_id
    cmp $1, %rax
    je leave_user
    mov $-38, %rax
    iretq
get_id:
    mov saved_kernel_sp(%rip), %rax
    mov (%rax), %rax
    iretq
leave_user:
    cmpq $3, fault_step(%rip)
    jne user_fail
    mov %rdi, %rax
    jmp restore_kernel
user_fail:
    mov $-1, %rax
restore_kernel:
    mov $0x1000, %edx
    mov %rdx, %cr3
    lidt idtr(%rip)
    mov $16, %dx
    mov %dx, %ds
    mov %dx, %es
    mov %dx, %ss
    mov saved_kernel_sp(%rip), %rsp
    add $8, %rsp
    popq tss+4(%rip)
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbp
    pop %rbx
    popfq
    ret

# Position-independent probe copied to the shared read-only executable page.
user_code:
    mov %cs, %ax
    cmp $0x2b, %ax
    jne bad_user
    xor %eax, %eax
    int $0x80
    push %rax
    mov $99, %eax
    int $0x80
    cmp $-38, %rax
    jne bad_user
    pop %rdi
    mov %rdi, %rbx
    shl $12, %rbx
    neg %rbx
    add $0x4a000, %rbx
    add 0x401000, %rdi
    incq 0x401000
probe_read:
    mov 0x200000, %rax
probe_write:
    movb $0, 0x400000
probe_peer:
    mov (%rbx), %rax
probe_done:
    mov $1, %eax
    int $0x80
bad_user:
    ud2
user_end:
