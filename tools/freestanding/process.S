# Fixed application ABI. The kernel and user roots share supervisor code.
# GS+48 holds the saved kernel stack, +56 the PID, +72 the user RSP.
.section .text
.global bfs_program
bfs_program:
    mov $-1, %rax
    cmp $2, %rdi
    jb 9f
    pushfq
    cli
    push %rbx
    push %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    mov %cr3, %rax
    push %rax
    mov %gs:80, %rax
    pushq 4(%rax)
    mov %rdi, %gs:56
    mov $1, %eax
    cpuid
    shr $24, %ebx
    mov %rbx, %gs:112
    # Preserve the CPU's previous EFER, STAR, LSTAR and FMASK.
    .irp msr,0xc0000080,0xc0000081,0xc0000082,0xc0000084
        mov $\msr, %ecx
        rdmsr
        push %rdx
        push %rax
    .endr
    mov $0xc0000081, %ecx
    mov $0x00330008, %edx
    xor %eax, %eax
    wrmsr
    mov $0xc0000082, %ecx
    lea process_call(%rip), %rax
    xor %edx, %edx
    wrmsr
    mov $0xc0000084, %ecx
    mov $0x47700, %eax
    wrmsr
    mov $0xc0000080, %ecx
    rdmsr
    or $1, %eax
    wrmsr
    movq $0, %gs:96
    movq $2, %gs:104
    cmpq $1, %gs:16
    jne 1f
    movq $514, %gs:104
1:  mov %rsp, %gs:48
    mov %gs:80, %rax
    mov %rsp, 4(%rax)
    and $1, %edi
    mov 0x23108(,%rdi,8), %rdi
    test %rdi, %rdi
    jz invalid_return
    mov %rdi, %cr3
    mov $0x3b, %ax
    mov %ax, %ds
    mov %ax, %es
    pushq $0x3b
    pushq $0x402000
    pushq %gs:104
    pushq $0x43
    pushq $0x400000
    .irp reg,eax,ebx,ecx,edx,edi,esi,ebp,r8d,r9d,r10d,r11d,r12d,r13d,r14d,r15d
        xor %\reg, %\reg
    .endr
    swapgs
    iretq
9:  ret

process_call:
    swapgs
    mov %rsp, %gs:72
    mov %gs:48, %rsp
    cmp $10, %rax
    jb 2f
    cmp $17, %rax
    jbe vfs_call
2:
    cmp $8, %rax
    je message_io
    cmp $9, %rax
    je message_io
    cmp $5, %rax
    je current_cpu
    cmp $6, %rax
    je debug_write
    cmp $7, %rax
    je data_base
    cmp $4, %rax
    jne 1f
    mov %gs:96, %rax
    jmp process_return
1:  cmp $1, %rax
    je process_exit
    cmp $2, %rax
    je send_word
    cmp $3, %rax
    je receive_word
    test %rax, %rax
    jne unknown_call
    mov %gs:56, %rax
    jmp process_return
# One nonzero byte per inbox. The two slots are paired for this batch.
send_word:
    test %rdi, %rdi
    jz invalid_word
    cmp $255, %rdi
    ja invalid_word
    mov %gs:56, %r11
    and $1, %r11
    xor $1, %r11
    shl $5, %r11
    mov 0x23008(%r11), %rax
    dec %rax
    cmp $1, %rax
    ja missing_peer
    xor %eax, %eax
    lock cmpxchgq %rdi, 0x23018(%r11)
    je process_return
    mov $-11, %rax
    jmp process_return
receive_word:
    mov %gs:56, %r11
    and $1, %r11
    shl $5, %r11
    xor %eax, %eax
    xchgq %rax, 0x23018(%r11)
    jmp process_return
invalid_word:
    mov $-22, %rax
    jmp process_return
missing_peer:
    mov $-3, %rax
    jmp process_return
current_cpu:
    mov %gs:112, %rax
    jmp process_return
data_base:
    mov %cr3, %rax
    testb $1, 12304(%rax)
    jz bad_buffer
    mov $0x402000, %eax
    jmp process_return

# Require a present, user-writable data page. Subtract before comparing
# length so a wrapping user range can never pass.
check_buffer:
    mov %cr3, %r11
    mov 12304(%r11), %r11
    and $7, %r11d
    cmp $7, %r11d
    jne 1f
    cmp $0x402000, %rsi
    jb 1f
    cmp $0x403000, %rsi
    jae 1f
    mov $0x403000, %r11d
    sub %rsi, %r11
    cmp %rdx, %r11
    jb 1f
    clc
    ret
1:  stc
    ret
bad_buffer:
    mov $-14, %rax
    jmp process_return
debug_write:
    cmp $1, %rdi
    jne invalid_word
    call check_buffer
    jc bad_buffer
    xor %r11d, %r11d
1:  cmp %rdx, %r11
    je 2f
    mov (%rsi,%r11), %al
    outb %al, $0xe9
    inc %r11
    jmp 1b
2:  mov %rdx, %rax
    jmp process_return
unknown_call:
    mov $-38, %rax
process_return:
    cmp $0x400000, %rcx
    jb invalid_return
    cmp $0x401000, %rcx
    jae invalid_return
    cmpq $0x401000, %gs:72
    jb invalid_return
    cmpq $0x402000, %gs:72
    ja invalid_return
    mov %gs:104, %r11
    mov %gs:72, %rsp
    swapgs
    sysretq
invalid_return:
    mov $-1, %rdi
process_exit:
    .irp msr,0xc0000084,0xc0000082,0xc0000081,0xc0000080
        mov $\msr, %ecx
        pop %rax
        pop %rdx
        wrmsr
    .endr
    mov %gs:80, %rax
    popq 4(%rax)
    pop %rax
    mov %rax, %cr3
    mov $16, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov %rdi, %rax
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbp
    pop %rbx
    popfq
    ret
#include "messages.S"
#include "vfs.S"
