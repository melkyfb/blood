.section .text.entry,"ax"
.global _start
_start:
    movabs $0x424c4f4f44, %rax
    cmp %rax, 0x402000
    jne invalid_data
    cmpq $0, user_bss(%rip)
    jne invalid_data
    incq user_bss(%rip)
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

.section .data
.skip 248
.ascii "/rom/id"
.byte 0
.ascii "/tmp/log"
.ascii "/tmp/run/test"
.ascii "/disk/NOTE.TXT"
