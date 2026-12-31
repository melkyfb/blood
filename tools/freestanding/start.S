.section .text.boot,"ax"
.global _start
_start:
    cli
    cld
    lea stack_top(%rip), %rsp
    call install_segments
    call install_exceptions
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
    .skip 32 * 16

.section .rodata
idtr:
    .word 32 * 16 - 1
    .quad idt

.section .text
install_exceptions:
    lea idt(%rip), %rdi
    lea vectors(%rip), %rax
    mov $32, %ecx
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
.rept 32
    pushq $vector
    jmp exception
    .balign 8
    .set vector, vector+1
.endr
exception:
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
