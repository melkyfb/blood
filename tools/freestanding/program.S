.section .text.entry,"ax"
.global _start
_start:
    movabs $0x424c4f4f44, %rax
    cmp %rax, 0x402000
    jne invalid_data
    cmpq $0, 0x402008
    jne invalid_data
    incq 0x402008
    call blood_entry
    movzbl %al, %edi
    mov $1, %eax
    syscall
    ud2
invalid_data:
    mov $100, %edi
    mov $1, %eax
    syscall
.section .note.GNU-stack,"",@progbits
