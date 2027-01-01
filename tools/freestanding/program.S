.section .text.entry,"ax"
.global _start
_start:
    call blood_entry
    movzbl %al, %edi
    mov $1, %eax
    syscall
    ud2
.section .note.GNU-stack,"",@progbits
